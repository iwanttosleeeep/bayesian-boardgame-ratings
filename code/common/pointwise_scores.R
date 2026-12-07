# Scores for matrices with posterior draws in rows and held games in columns.
log_mean_exp_cols <- function(ll) {
  stopifnot(is.matrix(ll), nrow(ll)>1L, all(is.finite(ll)))
  center <- apply(ll,2,max)
  center + log(colMeans(exp(sweep(ll,2,center,"-"))))
}

pointwise_waic <- function(ll) {
  lppd <- log_mean_exp_cols(ll)
  penalty <- apply(ll,2,var)
  list(lppd=lppd,penalty=penalty,point=-2*(lppd-penalty))
}
