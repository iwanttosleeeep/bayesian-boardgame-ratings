# Load the original runner's definitions and invoke its unmodified fit_chain.
# Usage: Rscript code/P3/M2_timing.R SCRATCH poisson 1 1 2 1 base 1
original <- parse("code/P3/02_fit_M2.R")
runner <- new.env()
start <- which(vapply(original, function(expr) identical(expr, quote(start <- Sys.time())), logical(1)))
stopifnot(length(start)==1L)
for (expr in as.list(original)[seq_len(start-1L)]) eval(expr, runner)
timings <- lapply(1:2, function(chain) {
  secs <- system.time(sample <- runner$fit_chain(chain))[["elapsed"]]
  stopifnot(nrow(sample)==runner$n_iter / runner$thin, all(is.finite(sample)))
  data.frame(model=runner$label,chain=chain,adapt=runner$n_adapt,burn=runner$n_burn,
             iterations=runner$n_iter,elapsed_seconds=secs)
})
write.csv(do.call(rbind,timings),file.path("tables/P3",paste0(runner$stem,"_smoke_timing.csv")),row.names=FALSE)
