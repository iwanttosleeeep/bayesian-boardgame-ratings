# Time the team's existing JAGS workers on the complete matched design.
suppressPackageStartupMessages(library(rjags))
source("code/P4/M1b_sd_inference.R")
args <- commandArgs(TRUE)
stopifnot(length(args) == 2L, args[1] %in% c("baseline","external"))
external <- args[1] == "external"
out <- args[2]
dir.create(out, recursive=TRUE, showWarnings=FALSE)
dev <- read.csv("dev_subsample.csv", fileEncoding="UTF-8", check.names=FALSE)
sd <- read.csv("outputs/P5/M1a_Extended_ExternalSD/P5_SD_matched.csv")
dat <- dev[match(sd$id,dev$id), ]
stopifnot(identical(dat$id,sd$id), nrow(dat)==6416L,
          identical(dat$average,sd$average_2022), identical(dat$users_rated,sd$n_2022))
prep <- m1b_prepare(dat)
if (external) prep$data$v_obs <- sd$sd_hist^2 / dat$users_rated
iterations <- 100L
job <- list(data=prep$data,model=sd_model(external),out=normalizePath(out),
            seeds=(if (external) 611300L else 611200L)+1:2,
            adapt=50L,burn=25L,initial=NULL,glm=TRUE)
time <- lapply(1:2,function(i) {
  warmup <- m1b_worker_init(job,i)
  sampled <- m1b_worker_batch(iterations)
  stopifnot(sampled$retained==iterations,
            all(is.finite(readRDS(file.path(out,paste0("chain_",i,".rds")))$draws)))
  data.frame(model=args[1],chain=i,iterations=iterations,
             warmup_seconds=warmup$warmup_seconds,sample_seconds=sampled$sample_batch_seconds)
})
write.csv(do.call(rbind,time),file.path(out,"timing.csv"),row.names=FALSE)
