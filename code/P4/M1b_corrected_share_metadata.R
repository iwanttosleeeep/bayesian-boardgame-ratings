# Enrich ONLY the new 6416 shares; preserve numeric arrays and raw training MD5.
hashes<-read.csv("outputs/P4/rerun_audit/training_data_hashes.csv")
hash<-function(convention,field) {
 r<-hashes[hashes$file=="dev_subsample.csv"&hashes$convention==convention,,drop=FALSE]
 stopifnot(nrow(r)==1);r[[field]][1]
}
stopifnot(identical(hash("working_bytes","md5"),unname(tools::md5sum("dev_subsample.csv"))))
for(label in c("matched_baseline","external_sd")) {
 dir<-file.path("outputs/P4/ExternalSD_6416",label)
 path<-file.path(dir,"pointwise_loglik_share.rds");original<-readRDS(path)
 stopifnot(identical(original$train_md5,hash("working_bytes","md5")),
  identical(dim(original$loglik),c(500L,6416L)))
 backup<-file.path(dir,"pointwise_loglik_share_raw_export_local.rds")
 if(!file.exists(backup))stopifnot(file.copy(path,backup,overwrite=FALSE))
 original_export<-readRDS(backup)
 for(field in c("ids","draw_index","loglik","convention","train_md5","model","source_manifest"))
  stopifnot(identical(original[[field]],original_export[[field]]))
 payload<-original
 payload$train_sha256<-hash("working_bytes","sha256")
 payload$train_md5_git_lf<-hash("git_LF_bytes","md5")
 payload$train_sha256_git_lf<-hash("git_LF_bytes","sha256")
 payload$sampler<-"JAGS"
 payload$provenance<-list(model_label=label,fit_source_commit=hash("working_bytes","source_commit"),
  execution_dependencies="outputs/P4/rerun_audit/execution_dependencies.csv",
  note="train_md5 preserves exact working input bytes; train_md5_git_lf identifies the equivalent LF Git blob",
  selection="125 deterministic evenly spaced genuine retained rows per chain; no random selection seed",
  index_meaning="iteration is 1-based retained chain row, excluding adaptation/burn-in")
 saveRDS(payload,path,compress="gzip")
 stopifnot(identical(readRDS(path),payload))
 cat("PASS:",label,"share metadata enriched; numeric likelihood, IDs, real indices and raw MD5 unchanged\n")
}
