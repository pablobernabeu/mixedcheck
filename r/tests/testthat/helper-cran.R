# Whether skip_on_cran() would skip at this point, for the tests that do less
# on CRAN in place of skipping. testthat decides, so that these tests follow
# its rule in every version, including the simulation of CRAN in an
# interactive session by local_on_cran().
skips_on_cran <- function() {
  tryCatch({
    skip_on_cran()
    FALSE
  }, skip = function(e) TRUE)
}
