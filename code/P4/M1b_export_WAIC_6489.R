# Export ONLY saved original-prior baseline likelihood rows; never fits a model.
# Run from repo root after preparing source_checksums.csv (see handoff README).
# Locate the checkout from Rscript, source(), RStudio or an explicit root.
.launch_dir <- getwd()
.repo_hints <- c(Sys.getenv("BOARDGAME_REPO_ROOT", unset=""),
  vapply(rev(sys.frames()), function(f) if (is.null(f$ofile)) "" else dirname(f$ofile), ""),
  dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value=TRUE))), .launch_dir)
if (requireNamespace("rstudioapi", quietly=TRUE) && rstudioapi::isAvailable())
  .repo_hints <- c(.repo_hints, dirname(rstudioapi::getActiveDocumentContext()$path))
.repo_helper <- NULL
for (.start in unique(.repo_hints[nzchar(.repo_hints)])) {
  .p <- normalizePath(.start, winslash="/", mustWork=FALSE)
  repeat {
    .candidate <- file.path(.p, "code", "repo_paths.R")
    if (file.exists(.candidate)) { .repo_helper <- .candidate; break }
    .parent <- dirname(.p); if (identical(.parent,.p)) break; .p <- .parent
  }
  if (!is.null(.repo_helper)) break
}
if (is.null(.repo_helper)) stop("Cannot locate code/repo_paths.R; use a full checkout or set BOARDGAME_REPO_ROOT.")
source(.repo_helper, local=TRUE)
share <- repo_path("outputs/P4/M1b_WAIC_6489/pointwise_loglik_share.rds")
repo_check_paths(c(share,repo_path("outputs/P4/M1b_WAIC_6489/train_game_ids.csv")))
if ("--regenerate" %in% commandArgs(TRUE)) {
  setwd(.repo_root)
  stopifnot(system2("python3",c("code/refit/publish.py","ratings"))==0)
}
z <- readRDS(share)
ids <- read.csv(repo_path("dev_subsample.csv"))$id
stopifnot(identical(z$model,"M1b_full_baseline"),identical(dim(z$loglik),c(500L,length(ids))),
          identical(colnames(z$loglik),as.character(ids)),all(is.finite(z$loglik)),
          identical(z$train_md5,unname(tools::md5sum(repo_path("dev_subsample.csv")))))
cat("Verified corrected full-development likelihood export.\n")
