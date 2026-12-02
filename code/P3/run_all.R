# Publish the completed corrected chains and render the count-model figures.
a <- commandArgs(TRUE)
if (length(a)) setwd(a[1])
if (length(a)>1 && a[2]!="saved") stop("The final release uses saved draws. See code/refit/run.sh for an isolated refit.")
stopifnot(system2("python3",c("code/refit/publish.py","counts"))==0)
stopifnot(system2("Rscript","code/P3/03_analyze_M2.R")==0)
