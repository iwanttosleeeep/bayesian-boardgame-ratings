# Run at repository root. Rebuild all model matrices from the corrected CSVs.
args <- commandArgs(TRUE)
out <- if (length(args)) args[1] else Sys.getenv("STAT6106_REFIT_DIR", "outputs/designer_correction")
if (length(list.files(out, pattern="^chain_[1-4][.]npz$", recursive=TRUE)))
  stop("This directory contains posterior chains. Prepare new designs in a fresh directory.")
dir.create(out, recursive=TRUE, showWarnings=FALSE)
source("code/P4/M1b_holdout_functions.R")
dev <- read.csv("dev_subsample.csv", fileEncoding="UTF-8", check.names=FALSE)
cmp <- read.csv("comparison_sample.csv", fileEncoding="UTF-8", check.names=FALSE)
stopifnot(!length(intersect(dev$id,cmp$id)))
sd <- read.csv("outputs/P5/M1a_Extended_ExternalSD/P5_SD_matched.csv")
dat <- dev[match(sd$id, dev$id), ]
stopifnot(identical(dat$id,sd$id), all(dat$users_rated==sd$n_2022),all(dat$average==sd$average_2022))
prep <- m1b_prepare(dat)
d <- prep$data
write.csv(data.frame(id=dat$id, y=d$y,n=d$n,sd=sd$sd_hist,known=d$known,
                     designer=d$designer, d$X,check.names=FALSE),
          file.path(out,"M1b_train.csv"),row.names=FALSE)
write.csv(data.frame(term=colnames(d$X),prior_sd=1/sqrt(d$beta_prec)),
          file.path(out,"M1b_terms.csv"),row.names=FALSE)
write.csv(data.frame(index=seq_along(prep$recipe$designers),name=prep$recipe$designers),
          file.path(out,"M1b_designers.csv"),row.names=FALSE)
hist <- read.csv("outputs/P5/P6_Full_Handoff/P6_all_21631_SD_matching_audit.csv")
ix <- match(cmp$id,hist$id)
stopifnot(!anyNA(ix))
hold <- cmp[hist$valid_sd[ix], ]
hold$sd_hist <- hist$sd_hist[match(hold$id,hist$id)]
h <- h_prepare(hold,prep$recipe)
stopifnot(nrow(dat)==6416L,nrow(hold)==3209L)
write.csv(data.frame(id=h$ids,y=hold$average,n=h$n,sd=h$sd_hist,known=h$known,
                     designer=h$designer_index,group=h$group,designer_name=hold$designer_id,
                     h$X,check.names=FALSE),file.path(out,"M1b_holdout.csv"),row.names=FALSE)
saveRDS(prep$recipe,file.path(out,"M1b_recipe.rds"))
# Frozen proposal tuning from the pre-correction release. Posterior targets use the new design.
tuning <- list.files("outputs/designer_correction",pattern="_initial_(center|cov)[.]csv$",full.names=TRUE)
stopifnot(length(tuning)==6, all(file.copy(tuning,out,overwrite=TRUE)))

full <- m1b_prepare(dev)
d <- full$data
write.csv(data.frame(id=dev$id,y=d$y,n=d$n,sd=NA_real_,known=d$known,
                     designer=d$designer,d$X,check.names=FALSE),
          file.path(out,"M1b_full_train.csv"),row.names=FALSE)
write.csv(data.frame(term=colnames(d$X),prior_sd=1/sqrt(d$beta_prec)),
          file.path(out,"M1b_full_terms.csv"),row.names=FALSE)
write.csv(data.frame(index=seq_along(full$recipe$designers),name=full$recipe$designers),
          file.path(out,"M1b_full_designers.csv"),row.names=FALSE)
stopifnot(file.copy("data_clean.csv", file.path(out,"data_clean.csv"), overwrite=TRUE))
status <- system2("Rscript", c("code/P3/01_prepare_data.R",shQuote(normalizePath(out))))
stopifnot(status==0L)
