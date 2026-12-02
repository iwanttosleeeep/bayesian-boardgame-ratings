# Simulate in survival-probability space to retain the left truncation even for
# very small tail probabilities. Inputs contain 50 retained draws per chain.
a <- commandArgs(TRUE)
d <- readRDS(file.path(a[1],"outputs/P3/M2_design.rds"))
par <- as.matrix(read.csv(a[3],header=FALSE))
X <- cbind(1,d$X,d$age)
statistics <- function(y) c(exact_30=mean(y==30), band_30_39=mean(y<=39),
  at_least_1000=mean(y>=1000), at_least_10000=mean(y>=10000), at_least_50000=mean(y>=50000),
  variance_mean_ratio=var(y)/mean(y), median=median(y),
  q90=unname(quantile(y,.9)), q99=unname(quantile(y,.99)), maximum=max(y))
nb <- a[2]=="M2_NB"
set.seed(if (nb) 610622 else 610623)
games <- apply(par,1,function(z) {
  mu <- exp(drop(X %*% z[seq_len(ncol(X))]))
  lu <- log(runif(length(mu)))
  if (nb) {
    r <- exp(tail(z,1))
    lp <- pnbinom(29,size=r,mu=mu,lower.tail=FALSE,log.p=TRUE)
    y <- qnbinom(lu+lp,size=r,mu=mu,lower.tail=FALSE,log.p=TRUE)
  } else {
    lp <- ppois(29,mu,lower.tail=FALSE,log.p=TRUE)
    y <- qpois(lu+lp,mu,lower.tail=FALSE,log.p=TRUE)
  }
  stopifnot(all(is.finite(y)), all(y>=30))
  y
})
sim <- apply(games,2,statistics)
if (length(a)>=4) saveRDS(t(games),a[4],compress="gzip")
tab <- data.frame(statistic=rownames(sim),observed=statistics(d$y),predictive_mean=rowMeans(sim),
                  predictive_q025=apply(sim,1,quantile,.025),predictive_q975=apply(sim,1,quantile,.975))
write.csv(tab,file.path(a[1],a[2],"count_ppc.csv"),row.names=FALSE)
