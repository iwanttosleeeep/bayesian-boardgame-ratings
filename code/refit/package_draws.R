a <- commandArgs(TRUE)
kind <- a[1]; model <- a[2]; tmp <- a[3]; out <- a[4]
read_values <- function(n) {
  f <- file(file.path(tmp,"matrix"),"rb"); on.exit(close(f))
  readBin(f,"double",n=n,size=8,endian="little")
}
if (kind=="rating") {
  ids <- scan(file.path(tmp,"ids"),quiet=TRUE)
  index <- scan(file.path(tmp,"ix"),quiet=TRUE)
  ll <- matrix(read_values(500L*length(ids)),500L,byrow=TRUE)
  colnames(ll) <- as.character(ids)
  stopifnot(all(is.finite(ll)),ncol(ll)==length(ids))
  obj <- list(ids=ids, loglik=ll, draw_index=data.frame(chain=rep(1:4,each=125),retained=rep(index,4)),
              model=model,sampler="independence Metropolis-Hastings",
              convention="Observed mean; theta integrated, named training effects conditioned, anonymous effects integrated",
              train_md5=unname(tools::md5sum("dev_subsample.csv")))
  saveRDS(obj,file.path(out,"pointwise_loglik_share.rds"),compress="gzip")
} else {
  labels <- readLines(file.path(tmp,"labels"))
  z <- matrix(read_values(6000L*length(labels)),nrow=6000,byrow=TRUE,dimnames=list(NULL,labels))
  nb <- any(labels=="r"); wide <- endsWith(model,"_wide")
  design <- readRDS(file.path(out,"M2_design.rds"))
  obj <- list(draws=z,chain=rep(1:4,each=1500),iteration=rep(500+3*(1:1500),4),
              family=if(nb) "negbin" else "poisson",label=sub("^M2_","",model),
              run=list(sampler="independence Metropolis-Hastings",chains=4,warmup=500,thin=3,kept_per_chain=1500),
              prior=list(alpha_mean=log(median(design$y)),alpha_sd=2,slope_sd=if(wide) 2 else 1,
                         r_shape=if(nb) if(wide) 1 else 2,r_rate=if(nb) .1),
              x_names=design$x_names)
  saveRDS(obj,file.path(out,paste0(model,"_posterior.rds")))
}
