# Forward-only prior simulation with the original JAGS model graphs.
library(rjags)
source("code/common/model_source.R")
source("code/P2/M0_prepare.R")
source("code/P2/M0_functions.R")
source("code/P4/M1b_sd_inference.R")

train <- read.csv("outputs/P5/M1a_Extended_ExternalSD/P5_SD_matched.csv")
dev <- read.csv("dev_subsample.csv",fileEncoding="UTF-8",check.names=FALSE)
matched <- dev[match(train$id,dev$id),]
stopifnot(identical(matched$id,train$id),all(matched$average==train$average_2022),
          all(matched$users_rated==train$n_2022),nrow(train)==6416L)
m0 <- m0_prepare("dev_subsample.csv",ids=train$id)
m1b <- m1b_prepare(matched)$data
external <- m1b
external$v_obs <- train$sd_hist^2/train$n_2022
m2 <- readRDS("outputs/P3/M2_design.rds")
clean <- read.csv("data_clean.csv",check.names=FALSE)
ix <- match(m2$id,clean$id)
stopifnot(!anyNA(ix),all(m2$y==clean$users_rated[ix]),
          all(m2$X[,"multi_designer"]==clean$multi_designer[ix]))

extended_model <- model_declarations("code/P5/03_M1a_Extended_ExternalSD.R","model_D_calibrated")[[1L]]
nb_lines <- model_declarations("code/P3/02_fit_M2.R","model_lines",
  list(family="negbin",beta_precision=1,r_shape=2))[[1L]]
# JAGS draws the count parameters from the original prior declarations.
# Its direct truncated draw overflowed in the smoke test, so reuse the
# existing count PPC's log-survival inversion verbatim for observation draws.
nb_priors <- paste(c(nb_lines[1L],nb_lines[seq.int(which(nb_lines=="  }")[1L]+1L,length(nb_lines))]),collapse="\n")
nb_predictive <- function(reps,seed) {
  design <- cbind(1,m2$X,m2$age)
  graph <- jags.model(textConnection(nb_priors),data=list(K=ncol(m2$X),alpha_mean=log(median(m2$y))),
    n.adapt=0L,quiet=TRUE,inits=list(.RNG.name="base::Mersenne-Twister",.RNG.seed=seed))
  draws <- as.matrix(coda.samples(graph,c("alpha","beta","delta","r"),n.iter=reps,progress.bar="none"))
  par <- cbind(draws[,c("alpha",paste0("beta[",seq_len(ncol(m2$X)),"]"),"delta")],log(draws[,"r"]))
  set.seed(seed)
  model_declarations("code/refit/count_ppc.R","games",list(par=par,X=design,nb=TRUE))[[1L]]
}
specs <- list(
  M0=list(model=m0_jags_model(), data=list(n=nrow(train),p=ncol(m0$X),X=m0$X,v0=100,a0=.01,b0=.01),
          observed=m0$y),
  M1a_Extended=list(model=extended_model,
    data=list(N=nrow(train),x=log(train$n_2022)-mean(log(train$n_2022)),v_obs=external$v_obs),
    observed=m0$y),
  M1b_Baseline=list(model=sd_model(FALSE), data=m1b, observed=m0$y),
  M1b_ExternalSD=list(model=sd_model(TRUE), data=external, observed=m0$y),
  M2_NB=list(observed=m2$y))
source("code/P2/M0_weak_prior.R")
weak_fit <- "outputs/P2/Sensitivity_6416/posterior_weakly_informative.rds"
sigma_prior <- if (file.exists(weak_fit)) readRDS(weak_fit)$sigma_prior else "half_normal"
specs$M0_weakly_informative <- list(model=m0_weak_prior_model(sigma_prior),
  data=specs$M0$data[c("n","p","X")],observed=m0$y)
args <- commandArgs(TRUE)
smoke <- "--smoke" %in% args
only <- setdiff(args,"--smoke")
if (length(only)) stopifnot(length(only)==1L,only %in% names(specs))
names_run <- if (length(only)) only else names(specs)

out <- "figures/prior_predictive"
if (!smoke) dir.create(out,recursive=TRUE,showWarnings=FALSE)

summary_rows <- lapply(names_run,function(name) {
  spec <- specs[[name]]
  spec$data$y <- NULL
  if (name=="M1b_ExternalSD") spec$data$n <- NULL
  count <- name=="M2_NB"
  reps <- if (smoke) 2L else if (count) 50L else 200L
  seed <- 610620L+match(name,names(specs))
  tm <- system.time(if (count) {
    samples <- nb_predictive(reps,seed)
  } else {
    graph <- jags.model(textConnection(spec$model),data=spec$data,n.adapt=0L,quiet=TRUE,
      inits=list(.RNG.name="base::Mersenne-Twister",.RNG.seed=seed))
    samples <- jags.samples(graph,"y",n.iter=reps,progress.bar="none")$y
  })
  print(c(model=name,elapsed=tm[["elapsed"]]))
  observed <- spec$observed
  stopifnot(dim(samples)[1L]==length(observed),dim(samples)[2L]==reps,all(is.finite(samples)))
  simulated <- as.numeric(samples)
  if (count) stopifnot(all(simulated>=30),all(simulated==floor(simulated)))
  if (smoke) return(NULL)

  probs <- c(.025,.25,.50,.75,.975)
  q <- function(v) unname(quantile(v,probs))
  transform <- if (count) log10 else function(x) asinh(x-6.4)
  observed_plot <- transform(observed)
  prior_plot <- transform(simulated)
  prior_cdf <- ecdf(prior_plot)
  observed_cdf <- ecdf(observed_plot)
  bounds <- range(quantile(prior_plot,c(.001,.999)),observed_plot)
  zoom <- if (count) range(observed_plot) else transform(c(1,10))
  png(file.path(out,paste0(name,".png")),width=1800,height=830,res=160)
  par(mfrow=c(1,2),mar=c(5,4,3,1.5),oma=c(0,0,2,0))
  for (panel in c("Prior predictive range","Observed rating scale")) {
    full <- panel=="Prior predictive range"
    limits <- if (full) bounds else zoom
    grid <- seq(limits[1L],limits[2L],length.out=600)
    ticks <- pretty(limits,n=5)
    units <- if (count) 10^ticks else 6.4+sinh(ticks)
    plot(grid,prior_cdf(grid),type="n",xaxt="n",xlab="",ylab="Cumulative share",
         ylim=c(0,1),main=if (full) panel else if (count) "Observed count range" else panel)
    axis(1,at=ticks,labels=format(units,digits=2,trim=TRUE))
    mtext(if (count) "Ratings per game (log scale)" else "Game average (asinh scale)",side=1,line=3)
    abline(h=seq(0,1,by=.25),col="#e3e6e8")
    lines(grid,prior_cdf(grid),lwd=3,col="#276c90")
    lines(grid,observed_cdf(grid),lwd=3,col="#bd5c32")
    if (full) legend("bottomright",c("Prior predictive","Observed"),col=c("#276c90","#bd5c32"),
                       lwd=3,bty="n",cex=.84)
  }
  mtext(gsub("_"," ",name,fixed=TRUE),outer=TRUE,font=2,cex=1.2)
  dev.off()
  data.frame(model=name,scale=if (count) "rating_count" else "average_rating",
    games=length(observed),replicates=reps,probability=probs,observed_quantile=q(observed),
    simulated_quantile=q(simulated),share_outside_1_to_10=if (count) NA_real_ else mean(simulated<1 | simulated>10))
})
if (!smoke) {
  name <- if (length(only)) paste0(only,"_summary.csv") else "prior_predictive_summary.csv"
  write.csv(do.call(rbind,summary_rows),file.path(out,name),row.names=FALSE)
}
