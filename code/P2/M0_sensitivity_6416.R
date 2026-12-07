# Run one prior scenario, or regenerate summaries from all saved fits.
source("code/P2/M0_prepare.R")
source("code/P2/M0_functions.R")
source("code/P2/M0_matched.R")

out <- "outputs/P2/Sensitivity_6416"
main <- "outputs/P2/Matched_6416"
inputs <- readRDS(file.path(main, "inputs.rds"))
train_path <- "dev_subsample.csv"
holdout_path <- "comparison_sample.csv"
stopifnot(identical(unname(inputs$md5[c("training","holdout")]),
                    unname(tools::md5sum(c(train_path,holdout_path)))))
train <- m0_prepare(train_path, ids=inputs$training_ids)
holdout <- m0_prepare(holdout_path, ids=inputs$holdout_ids, recipe=train$recipe)
stopifnot(identical(train$recipe,inputs$recipe), identical(train$ids,inputs$training_ids),
          identical(holdout$ids,inputs$holdout_ids), length(train$ids)==6416L, length(holdout$ids)==3209L)

setup <- data.frame(scenario=c("main","beta_sd_x0.5","beta_sd_x2","sigma_scaled_inv_chi"),
                    beta_sd_multiplier=c(1,.5,2,1),
                    conditional_beta_variance=c(100,25,400,100),
                    precision_shape=c(.01,.01,.01,2),precision_rate=c(.01,.01,.01,1),
                    residual_prior=c(rep("Gamma(0.01, 0.01) on precision",3),"Scaled inverse chi (df 4, scale sqrt(0.5)) on sigma"))
weak_setup <- function(sigma_prior) {
  residual <- switch(sigma_prior, half_normal="Half-normal(0, 1) on sigma",
                     uniform="Uniform(0, 5) on sigma", stop("Unknown residual prior"))
  weak <- setup[NA_integer_, , drop=FALSE]
  rownames(weak) <- nrow(setup)+1L
  weak$scenario <- "weakly_informative"
  weak$residual_prior <- residual
  weak
}
posterior_path <- function(scenario) file.path(out,paste0("posterior_",scenario,".rds"))
dir.create(out,recursive=TRUE,showWarnings=FALSE)
args <- commandArgs(TRUE)
if (length(args) && args[1]!="summarize") {
  weak <- args[1]=="weakly_informative"
  i <- match(args[1],setup$scenario[-1])+1L
  stopifnot(weak || !is.na(i), weak || !"--uniform-sigma" %in% args)
  path <- posterior_path(args[1])
  if (file.exists(path)) stop("Posterior file already exists: ",path)
  smoke <- "--smoke" %in% args
  seed <- 42
  set.seed(seed)
  chains <- if (smoke) 2L else 4L
  iterations <- if (smoke) 500L else 12000L
  burn <- if (smoke) 100L else 2000L
  thin <- 5L
  if (weak) {
    sigma_prior <- if ("--uniform-sigma" %in% args) "uniform" else "half_normal"
    # Use the same JAGS GLM module as the team's designer-model fits.
    source("code/P2/M0_weak_prior.R")
    rjags::load.module("glm", quiet=TRUE)
    print(system.time(fit <- fit_m0_jags(train$y,train$X,n_chains=chains,
      n_iter=iterations,n_burn=burn,thin=thin,seed=seed,
      weak_prior_model=m0_weak_prior_model(sigma_prior))))
    if (!smoke) saveRDS(list(fit=fit,inputs=inputs,setup=weak_setup(sigma_prior),
      sigma_prior=sigma_prior,run=list(chains=chains,iterations=iterations,burn=burn,thin=thin,seed=seed)),path)
  } else {
    print(system.time(fit <- fit_m0_jags(train$y,train$X,v0=setup$conditional_beta_variance[i],
      n_chains=chains,n_iter=iterations,n_burn=burn,thin=thin,seed=seed,
      a0=setup$precision_shape[i],b0=setup$precision_rate[i])))
    if (!smoke) saveRDS(list(fit=fit, inputs=inputs, setup=setup[i,]),path)
  }
} else {
  source("code/common/pointwise_scores.R")
  fits <- list(main=readRDS(file.path(main,"posterior_jags.rds")))
  for (i in 2:nrow(setup)) {
    stored <- readRDS(posterior_path(setup$scenario[i]))
    original_setup <- stored$setup
    if (i<=3L && !all(c("precision_shape","precision_rate") %in% names(original_setup))) {
      original_setup$precision_shape <- .01
      original_setup$precision_rate <- .01
    }
    stopifnot(identical(stored$inputs,inputs),
              identical(original_setup[names(setup)],setup[i,]))
    fits[[setup$scenario[i]]] <- stored$fit
  }
  weak <- readRDS(posterior_path("weakly_informative"))
  stopifnot(identical(weak$inputs,inputs),identical(weak$setup,weak_setup(weak$sigma_prior)))
  setup <- rbind(setup,weak$setup)
  setup$intercept_prior <- c(rep("Normal(0, v0 * sigma^2) conditional on sigma",4),"Normal(6.5, 2^2)")
  setup$standardized_slope_prior <- c(rep("Normal(0, v0 * sigma^2) conditional on sigma",4),"Normal(0, 1)")
  fits$weakly_informative <- weak$fit
  diagnostics <- lapply(names(fits),function(s) {
    d <- m0_diagnostics(fits[[s]])
    data.frame(scenario=s,parameter=names(d$rhat),rhat=unname(d$rhat),
               ess=unname(d$ess[names(d$rhat)]))
  })
  d <- do.call(rbind,diagnostics)
  write.csv(d,file.path(out,"prior_sensitivity_convergence.csv"),row.names=FALSE)

  terms <- c(colnames(train$X),"sigma")
  results <- lapply(names(fits),function(s) {
    fit <- fits[[s]]
    values <- as.matrix(fit)
    values[,"sigma2"] <- sqrt(values[,"sigma2"])
    intervals <- apply(values,2,quantile,c(.025,.975))
    parameters <- data.frame(scenario=s,parameter=terms,posterior_mean=colMeans(values),
      lower95=intervals[1,],upper95=intervals[2,],row.names=NULL)
    train_ll <- m0_pointwise_loglik(m0_balanced_draws(fit,125L),train$y,train$X)
    holdout_ll <- m0_pointwise_loglik(m0_balanced_draws(fit,250L),holdout$y,holdout$X)
    list(parameters=parameters, scores=data.frame(scenario=s,WAIC=sum(pointwise_waic(train_ll)$point),
      holdout_ELPD=sum(log_mean_exp_cols(holdout_ll))))
  })
  parameters <- do.call(rbind,lapply(results,`[[`,"parameters"))
  scores <- do.call(rbind,lapply(results,`[[`,"scores"))
  parameters$mean_difference_from_main <- parameters$posterior_mean -
    parameters$posterior_mean[match(parameters$parameter,terms)]
  scores$delta_WAIC <- scores$WAIC - scores$WAIC[1]
  scores$delta_holdout_ELPD <- scores$holdout_ELPD - scores$holdout_ELPD[1]
  write.csv(setup,file.path(out,"prior_sensitivity_setup.csv"),row.names=FALSE)
  write.csv(parameters,file.path(out,"prior_sensitivity_parameter_summary.csv"),row.names=FALSE)
  write.csv(scores,file.path(out,"prior_sensitivity_summary.csv"),row.names=FALSE)
}
