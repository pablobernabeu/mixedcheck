#!/bin/bash
cd <workdir>/B/sim
while ! grep -q ALLDONE out/sim1_large.log 2>/dev/null; do sleep 10; done
mkdir -p out/rerun
seed=1000
for beta in 0 0.25; do
  for tau in 0 0.1 0.2 0.4; do
    seed=$((seed+1))
    if [ "$beta" = "0" ]; then n=1000; else n=600; fi
    Rscript sim1_stopping_rules.R 24 16 $tau $beta $n $seed out/rerun/sim1_S24_I16_tau${tau}_b${beta}.csv >> out/sim1_rerun.log 2>&1
  done
done
echo ALLDONE >> out/sim1_rerun.log
