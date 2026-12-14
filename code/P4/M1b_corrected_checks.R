# Fresh all-parameter diagnostic recomputation and draw-index density checks.
# This never fits or changes chains and never calls the original diagnostic helper.
source("code/P4/M1b_prepare.R")
dev<-read.csv("dev_subsample.csv",fileEncoding="UTF-8",check.names=FALSE)
runs<-c("ExternalSD_6416/matched_baseline","ExternalSD_6416/external_sd",
 "baseline_development","sensitivity_s_upper6")
result<-list()
for(label in runs) {
 path<-file.path("outputs/P4",label);input<-readRDS(file.path(path,"inputs.rds"))
 # Full training originally consumes dev directly. Re-indexing even the same
 # complete rows changes automatic row names to explicit matrix dimnames in R.
 # Reproduce the actual input construction; keep strict identical() checks.
 dat<-if(identical(input$prep$ids,dev$id))dev else dev[match(input$prep$ids,dev$id),,drop=FALSE]
 rebuilt<-m1b_prepare(dat)
 stopifnot(identical(rebuilt$ids,input$prep$ids),identical(rebuilt$recipe,input$prep$recipe),
  identical(rebuilt$data$X,input$prep$data$X),identical(rebuilt$data$known,input$prep$data$known),
  identical(rebuilt$data$designer,input$prep$data$designer))
 chains<-lapply(1:4,function(k) {
  record<-readRDS(file.path(path,paste0("chain_",k,".rds")))
  stopifnot(record$chain==k,record$seed==input$seeds[k],
   ".RNG.state" %in% names(record$state),record$retained==nrow(record$draws));record$draws
 })
 config<-readRDS(file.path(path,"run_settings.rds"))
 stopifnot(identical(config$seeds,input$seeds),all(vapply(chains,function(z)
  identical(colnames(z),colnames(chains[[1]])),TRUE)))
 write.csv(data.frame(chain=1:4,seed=config$seeds,adapt=config$adapt,burn=config$burn,
  retained=vapply(chains,nrow,0L),retained_row_start=1L,
  retained_row_end=vapply(chains,nrow,0L),batch=config$batch,glm=config$glm),
  file.path(path,"chain_configuration.csv"),row.names=FALSE)
 recipe<-input$prep$recipe
 write.csv(data.frame(variable=names(recipe$medians),median=recipe$medians,
  center=recipe$center,scale=recipe$scale),file.path(path,"numeric_preprocessing.csv"),row.names=FALSE)
 write.csv(data.frame(term=recipe$dropped_constants),file.path(path,"dropped_constant_columns.csv"),row.names=FALSE)
 write.csv(data.frame(variable=recipe$missing_numeric),file.path(path,"numeric_missing_indicators.csv"),row.names=FALSE)
 saved<-read.csv(file.path(path,"diagnostics.csv"))
 errs<-numeric(nrow(saved));allpass<-TRUE
 for(j in seq_len(nrow(saved))) {
  variable<-saved$parameter[j]
  column<-function(z) {
   if(variable %in% colnames(z))return(z[,variable])
   switch(variable,total_latent_sd=sqrt(z[,"tau"]^2+z[,"sigma_d"]^2),
    designer_variance_fraction=z[,"sigma_d"]^2/(z[,"tau"]^2+z[,"sigma_d"]^2),
    pseudo_votes=z[,"s"]^2/z[,"tau"]^2,stop("Unknown saved variable: ",variable))
  }
  x<-do.call(cbind,lapply(chains,column))
  fresh<-c(mean=mean(x),rhat=posterior::rhat(x),ess_bulk=posterior::ess_bulk(x),
   ess_tail=posterior::ess_tail(x),mcse_mean=posterior::mcse_mean(x))
  ratio<-fresh["mcse_mean"]/stats::sd(as.vector(x))
  pass<-fresh["rhat"]<=1.01&fresh["ess_bulk"]>=400&fresh["ess_tail"]>=400&ratio<=.05
  errs[j]<-max(abs(fresh-as.numeric(saved[j,names(fresh)])),abs(ratio-saved$mcse_mean_over_sd[j]))
  stopifnot(isTRUE(pass==saved$pass[j]),all(is.finite(fresh)),errs[j]<1e-8)
  allpass<-allpass&pass
 }
 stopifnot(allpass)
 llerror<-0
 sharefile<-file.path(path,"pointwise_loglik_share.rds")
 if(file.exists(sharefile)) {
  share<-readRDS(sharefile);d<-input$prep$data
  stopifnot(identical(share$ids,input$prep$ids),identical(dim(share$loglik),c(500L,6416L)),
   !anyDuplicated(share$draw_index),all(is.finite(share$loglik)))
  for(row in c(1,125,126,250,251,375,376,500)) {
   z<-chains[[share$draw_index$chain[row]]][share$draw_index$iteration[row],]
   mu<-as.numeric(z["alpha"]+d$X%*%z[paste0("beta[",seq_len(d$P),"]")])+
    d$known*z[paste0("u[",d$designer,"]")]
   noise<-if(!is.null(d$v_obs))d$v_obs else z["s"]^2/d$n
   variance<-z["tau"]^2+(1-d$known)*z["sigma_d"]^2+noise
   direct<--.5*(log(2*pi*variance)+(d$y-mu)^2/variance)
   llerror<-max(llerror,max(abs(direct-share$loglik[row,])))
  }
  stopifnot(llerror<1e-10)
 }
 result[[label]]<-data.frame(model=label,parameters=nrow(saved),all_thresholds_pass=allpass,
  max_recomputed_diagnostic_error=max(errs),max_independent_shared_loglik_error=llerror)
 cat("PASS",label,"all",nrow(saved),"parameters and fresh corrected recipe checked\n");flush.console()
 rm(chains);gc()
}
write.csv(do.call(rbind,result),"outputs/P4/rerun_audit/independent_checks.csv",row.names=FALSE)
