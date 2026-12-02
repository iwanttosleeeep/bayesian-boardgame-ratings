# Matrices on disk are four consecutive chain blocks, each in R column-major order.
args <- commandArgs(TRUE)
dims <- as.integer(args[2:4])
parameters <- readLines(args[5], encoding="UTF-8")
con <- file(args[1],"rb")
z <- array(readBin(con,"double",n=prod(dims),size=8,endian="little"), dims)
close(con)
summaries <- lapply(seq_along(parameters), function(j) {
  x <- z[,j,]
  qs <- quantile(x,c(.025,.5,.975),names=FALSE)
  data.frame(parameter=parameters[j],mean=mean(x),sd=sd(as.vector(x)),lower95=qs[1],
             median=qs[2],upper95=qs[3],rhat=posterior::rhat(x),
             bulk_ess=posterior::ess_bulk(x),tail_ess=posterior::ess_tail(x),
             mcse_mean=posterior::mcse_mean(x))
})
write.csv(do.call(rbind,summaries),args[6],row.names=FALSE,fileEncoding="UTF-8")
