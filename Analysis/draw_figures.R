# Run from the project root after Analysis/run_models.R.
models <- read.csv("Output/models.csv")
treaties <- read.csv("Data/treaties.csv")
cols <- c("#235979", "#A14929")
start_figure <- function(filename, height) {
  png(file.path("Output", filename), width = 7.0, height = height,
      units = "in", res = 270, type = getOption("bitmapType"), pointsize = 11, bg = "white")
}
# Show both outcomes for each focal predictor, whether or not its interval covers 1.
rows <- subset(models, method == "Firth_profile_OR" &
                 ((spec == "full" & term == "x_prior") |
                  (spec == "icb_plus" & term == "trigger10")))
rows <- rows[order(rows$term != "x_prior", rows$outcome), ]
stopifnot(nrow(rows) == 4)
start_figure("figure_1_estimates.png", 2.85)
par(mar = c(3.25, 0.65, 0.2, 0.55), family = "sans", xaxs = "i", yaxs = "i")
plot.new()
plot.window(xlim = c(-4.6, 1.72), ylim = c(0.5,6.6))
ticks <- c(0.03,0.1,0.3,1,3,10,30)
segments(log10(ticks), 0.57, log10(ticks), 6.0, col = "#E3E7E8", lwd = 0.6)
segments(0,0.57,0,6.04,lty = 2, col = "#5D6467")
ys <- c(5.15,4.22,2.17,1.24)
text(-4.5, c(6.12,3.12), c("Previous bilateral cooperation", "Client triggered an earlier crisis"),
     adj=0, font=2, cex=.90)
text(-4.48,ys,rep(c("Defense conditions", "Intervention discretion"), 2),adj=0,cex=.89)
for (i in seq_len(nrow(rows))) {
  col <- cols[1+(i%%2==0)]
  segments(log10(rows$lo[i]),ys[i],log10(rows$hi[i]),ys[i],col=col,lwd=2.1)
  points(log10(rows$estimate[i]),ys[i],pch=if(i%%2==1) 16 else 17,cex=1.13,col=col)
}
axis(1, at=log10(ticks), labels=c(".03",".1",".3","1","3","10","30"),
     pos=.5, cex.axis=.78, tck=-.025, mgp=c(3,.52,0), col="#7B8589")
mtext("Adjusted odds ratio (log scale)",side=1,line=2.15,at=.02,cex=.88)
dev.off()

z <- subset(treaties, !is.na(trigger10))
start_figure("figure_2_conditions.png", 2.75)
par(mar = c(2.9,.7,1.25,1.1), family="sans", xaxs="i", yaxs="i")
plot.new()
plot.window(xlim=c(-57,74),ylim=c(.4,3.7))
ticks <- c(0,20,40,60)
segments(ticks,.5,ticks,3.37,col="#E2E6E8",lwd=.75)
vars <- c("cond_adversary","cond_geography","cond_unprovoked")
text(-56,3:1,c("Opponent or opponent type","Location","Client did not provoke"),adj=0,cex=.9)
for(j in 1:2){
 sub <- subset(z, trigger10 == j-1L)
 n <- nrow(sub)
 value <- colSums(sub[vars])
 y <- 3:1 + if (j==1) -.14 else .14
 points(100*value/n,y,pch=c(16,17)[j],col=cols[j],cex=1.05)
 text(100*value/n+2.1,y,paste0(value,"/",n),adj=0,cex=.74,col=cols[j])
}
legend(x=-56,y=4.01,legend=c("No named client trigger","Named client trigger"),horiz=TRUE,
       col=cols,pch=c(16,17),bty="n",cex=.84,xpd=NA)
axis(1,at=ticks,pos=.4,cex.axis=.83,tck=-.025,mgp=c(2,.5,0),col="#7B8589")
mtext("Agreements with the clause (%)",1,line=1.95,at=25,cex=.88)
dev.off()
