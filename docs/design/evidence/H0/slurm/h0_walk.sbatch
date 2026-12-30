#!/bin/bash
# H0: time the stopping-rule walk on H1 cells with the suite's derivatives and a restart by the
# second optimiser at every rung (scripts/time_walk.R), so that H1 can be re-costed
# (03-execution-plan.md, H0, The gate). Runs in the H0 image with the H0 library, on top of which
# mixedcheck is installed at the commit given. Reads only simulated data.
#
# Three steps, chosen by STEP. Copy this file to ~/mixedcheck-h0 on ARC, where logs/ exists, and
# submit from there; COMMIT must be pushed to GitHub. Task t always runs cells t, t + 32 and so on,
# so a failed task can be resubmitted alone with --array=t.
#   COMMIT=<full SHA of the commit to time>
#   jid=$(sbatch --parsable --job-name=mixedcheck-h0-walk-install \
#         --export=ALL,STEP=install,COMMIT=$COMMIT h0_walk.sbatch)
#   jid=$(sbatch --parsable --job-name=mixedcheck-h0-walk --array=1-32 \
#         --dependency=afterok:${jid%%;*} --export=ALL,STEP=walk,COMMIT=$COMMIT h0_walk.sbatch)
#   sbatch --job-name=mixedcheck-h0-walk-collect --dependency=afterany:${jid%%;*} \
#         --export=ALL,STEP=collect,COMMIT=$COMMIT h0_walk.sbatch
#
# Sizing: one cell of the 32 per array task, 10 replicates each. In the development container,
# a forced walk of the largest cell (D2, 96 subjects by 64 items, 5,518 rows) took 69 s per
# replicate with lme4 2.1-0, and H0 found ARC's Cascade Lake cores up to 1.7 times slower per fit
# than the earlier machine, so the largest task should take about 20 minutes and the whole array
# about 2 CPU-hours. The limit of 2 hours per task leaves a margin of about six. Peak memory in H0
# stayed below 0.7 GB per fit (README.md, Memory classes), and the plan's identifiability check
# of the largest cell holds Z with 640 columns, so 4 GB per task is ample.
#SBATCH --clusters=htc
#SBATCH --account=educ-intract
#SBATCH --partition=short
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=02:00:00
#SBATCH --output=logs/%x-%j.out

set -euo pipefail
: "${STEP:?set STEP to install, walk or collect}"
: "${COMMIT:?set COMMIT to the full SHA of the mixedcheck commit to time}"

# DATA is the project's data directory, which ARC sets for each account.
H0=${DATA:?}/mixedcheck-h0
export APPTAINER_CACHEDIR=$H0/cache/apptainer
export APPTAINER_TMPDIR=$H0/tmp/apptainer
export XDG_CACHE_HOME=$H0/cache/xdg
export R_USER_CACHE_DIR=$H0/cache/R
export TMPDIR=$H0/tmp/job-${SLURM_JOB_ID:-manual}-${SLURM_ARRAY_TASK_ID:-0}
mkdir -p "$APPTAINER_CACHEDIR" "$APPTAINER_TMPDIR" "$XDG_CACHE_HOME" "$R_USER_CACHE_DIR" \
         "$TMPDIR" "$H0/home"

DIGEST=sha256:1ca5bfbc810a4e176d74e05267a670e84de86b23a4a5791fa06862bfa35369ba
SIF=$H0/images/rocker-r-ver-4.6.2-${DIGEST:7:12}.sif
SNAP=2026-11-20
SHORT=${COMMIT:0:12}
SRC=$H0/src/mixedcheck-$SHORT
LIB=$H0/lib/mixedcheck-$SHORT
OUT=$H0/results/walk-$SHORT
export R_LIBS=$LIB:$H0/lib/R-4.6.2-p3m-$SNAP
export R_LIBS_USER=$R_LIBS
export LC_ALL=C.UTF-8
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 FLEXIBLAS_NUM_THREADS=1
export MIXEDCHECK_COMMIT=$COMMIT
run() { apptainer exec --home "$H0/home" --bind "$H0" "$SIF" "$@"; }

echo "== $STEP on $(hostname) $(grep -m1 'model name' /proc/cpuinfo | sed 's/.*: //') $(date -Is)"
case "$STEP" in
  install)
    # The source is fetched at the commit on the host and installed inside the image, so that
    # the package is built with the image's R against the H0 library, which holds every Import
    # of mixedcheck (cli, jsonlite, Matrix, utf8) and lme4 2.1-0.
    if [ ! -d "$SRC/.git" ]; then
      git init -q "$SRC"
      git -C "$SRC" remote add origin https://github.com/pablobernabeu/mixedcheck.git
    fi
    git -C "$SRC" fetch -q --depth 1 origin "$COMMIT"
    git -C "$SRC" checkout -q --detach FETCH_HEAD
    test "$(git -C "$SRC" rev-parse HEAD)" = "$COMMIT"
    rm -rf "$LIB" && mkdir -p "$LIB"
    run R CMD INSTALL --no-docs --no-html --library="$LIB" "$SRC/r"
    run Rscript --vanilla -e 'library(mixedcheck); library(lme4); cat("mixedcheck", format(packageVersion("mixedcheck")), "lme4", format(packageVersion("lme4")), "\n"); stopifnot(packageVersion("lme4") >= "2.1-0", is.function(utils::getFromNamespace("plan_walk", "mixedcheck")))'
    ;;
  walk)
    : "${SLURM_ARRAY_TASK_ID:?submit the walk step as an array}"
    mkdir -p "$OUT"
    run Rscript --vanilla "$SRC/docs/design/evidence/H0/scripts/time_walk.R" \
        "$OUT" "$SLURM_ARRAY_TASK_ID" 32 10
    ;;
  collect)
    run Rscript --vanilla "$SRC/docs/design/evidence/H0/scripts/summarise_walk.R" "$OUT"
    # The resources of every task of the array, for the runs table of README.md.
    sacct --clusters=htc --name=mixedcheck-h0-walk,mixedcheck-h0-walk-install -S "$(date -d '-7 days' +%F)" \
          --format=JobID,JobName,NodeList,Elapsed,AllocCPUS,MaxRSS,State -P > "$OUT/sacct.txt" || true
    ls -l "$OUT"
    ;;
  *)
    echo "unknown STEP $STEP" >&2
    exit 1
    ;;
esac
rm -rf "$TMPDIR"
echo "== done $(date -Is)"
