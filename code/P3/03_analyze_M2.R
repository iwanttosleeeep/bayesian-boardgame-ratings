# Render from the authoritative corrected tables and saved MH chains.
args <- commandArgs(TRUE)
if(length(args)) setwd(args[1])
posts <- lapply(c("Poisson","NB"),function(n)readRDS(paste0("outputs/P3/M2_",n,"_posterior.rds")))
names(posts) <- c("Poisson","NB")
for(label in names(posts)){
  tab <- read.csv(paste0("tables/P3/M2_",label,"_PPC.csv"))
  png(paste0("figures/P3/M2_",label,"_ppc_summary.png"),width=2200,height=1500,res=300)
  par(mfrow=c(1,2),mar=c(7,4.5,3,1))
  for(ix in list(1:5,match(c("median","q90","q99","maximum"),tab$statistic))){
    z <- tab[ix,]
    counts <- ix[1]>5
    plot(seq_len(nrow(z)),z$observed,xaxt="n",pch=19,xlab="",ylab=if(counts) "Ratings" else "Proportion",
         ylim=range(c(z$observed,z$predictive_q025,z$predictive_q975)),log=if(counts)"y" else "")
    axis(1,seq_along(ix),gsub("_"," ",z$statistic),las=2,cex.axis=.75)
    segments(seq_along(ix)+.08,z$predictive_q025,seq_along(ix)+.08,z$predictive_q975,col="steelblue")
    points(seq_along(ix)+.08,z$predictive_mean,pch=4,col="steelblue")
    legend("topleft",c("Observed","Replicated mean and 95% interval"),pch=c(19,4),col=c("black","steelblue"),bty="n",cex=.65)
  }
  dev.off()
}
nb <- read.csv("tables/P3/M2_NB_effects.csv")
selected <- nb[nb$term %in% c("z_log_play", "z_minplayers", "z_maxplayers",
                              "z_minage", "z_game_age", "multi_designer"), ]
significant <- nb[nb$q025 * nb$q975 > 0, ]
top <- significant[order(-abs(significant$posterior_mean)), ][1:6, ]
forest <- unique(rbind(selected, top))
forest <- forest[order(forest$posterior_mean), ]
png("figures/P3/M2_NB_effects_forest.png", width = 2800, height = 1900, res = 300)
par(mar = c(5, 15, 3, 1))
plot(forest$posterior_mean, seq_len(nrow(forest)), pch = 19, yaxt = "n", ylab = "",
     xlim = range(c(forest$q025, forest$q975, 0)),
     xlab = "Log rate ratio with 95% credible interval", main = "NB feature associations")
axis(2, seq_len(nrow(forest)), forest$label, las = 1, cex.axis = 0.7)
arrows(forest$q025, seq_len(nrow(forest)), forest$q975, seq_len(nrow(forest)),
       angle = 90, code = 3, length = 0.03)
abline(v = 0, lty = 2)
dev.off()

for (label in names(posts)) {
  post <- posts[[label]]
  pars <- c("alpha", "delta", if (label == "NB") "r")
  png(paste0("figures/P3/M2_", label, "_trace.png"), width = 2200, height = 1500, res = 300)
  par(mfrow = c(length(pars), 1), mar = c(3, 4, 2, 1))
  for (p in pars) {
    plot(NA, xlim = range(post$iteration), ylim = range(post$draws[, p]),
         xlab = "Saved iteration", ylab = p, main = paste(label, p))
    for (chain in 1:4) {
      use <- post$chain == chain
      lines(post$iteration[use], post$draws[use, p], col = chain)
    }
  }
  dev.off()
}
