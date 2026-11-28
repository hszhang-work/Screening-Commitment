# Figures for the expanded paper. Run from the project root after the analyses.
dir.create("Output", showWarnings = FALSE)
navy <- "#235979"
rust <- "#9B4528"
gray <- "#626A70"
color <- c(gray, navy)
start <- function(name, height) {
  png(file.path("Output", name), width = 7, height = height, units = "in",
      res = 300, type = getOption("bitmapType"), pointsize = 10, bg = "white")
}
controls <- read.csv("Output/control_ladder.csv")
blocks <- c("geography","budget","regime","distance")
titles <- c("Geography","Patron spending","Joint democracy","Distance")
panel <- function(d, panel_title, axis_at, render_labels) {
  d <- d[d$block %in% blocks, ]
  xbounds <- log10(range(axis_at))
  plot.new()
  plot.window(xlim = xbounds, ylim = c(.45,4.8), xaxs = "i", yaxs = "i")
  abline(v = log10(axis_at), col = "#E4E6E7", lwd = .8)
  abline(v = 0, col = "#777C81", lty = 2)
  for (j in seq_along(blocks)) {
    u <- d[d$block == blocks[j], ]
    stopifnot(nrow(u) == 2)
    for(k in 1:2) {
      f <- u[u$variant == c("same_rows_base","expanded")[k], ]
      y <- 5 - j + c(.12,-.12)[k]
      segments(log10(f$lo), y, log10(f$hi), y, col = color[k], lwd = 1.5)
      points(log10(f$estimate), y, col = color[k], bg = "white", pch = c(21,16)[k], cex = .86)
    }
    axis(2, at = 5-j, labels = if (render_labels) paste0(titles[j],"  (",u$n[1],")") else paste0("n = ",u$n[1]),
         lwd = 0, las = 1, cex.axis = .83, mgp = c(2,.3,0))
  }
  axis(1,at=log10(axis_at), labels=format(axis_at,trim=TRUE,scientific=FALSE,drop0trailing=TRUE),
       mgp=c(2,.4,0),tck=-.028,cex.axis=.78)
  mtext(panel_title, side=3, line=.2, cex=.82, font=2)
}
start("figure_controls.png",3.53)
layout(matrix(c(1,2),1),widths=c(1.13,1))
par(oma=c(3,0,1.2,0), mar=c(1.45,7.6,1.1,.7),family="sans")
panel(subset(controls,sample=="historical" & outcome=="y2_discretion" & term=="x_prior"),
      "Prior tie and discretion",c(.01,.1,1,10),TRUE)
par(mar=c(1.45,3.5,1.1,1.55))
panel(subset(controls,sample=="icb" & outcome=="y1_conditions" & term=="trigger10"),
      "Crisis trigger and scope",c(1,3,10,30,100,300),FALSE)
mtext("Odds ratio (log scale)",side=1,outer=TRUE,line=0,cex=.83)
par(fig=c(0,1,0,1), new=TRUE,mar=rep(0,4),oma=rep(0,4))
plot.new()
legend("bottom", inset=.002, legend=c("Before adding the control block","After adding the control block"),
       col=color,pch=c(21,16),pt.bg="white",horiz=TRUE,bty="n",cex=.77)
dev.off()

# On a common risk-difference scale, compare models among the same set of signatories.
lp <- read.csv("Output/models.csv")
post <- read.csv("Output/hierarchical_standardized.csv")
spec <- c("full","icb_plus","icb_plus")
outcome <- c("y2_discretion","y1_conditions","y2_discretion")
term <- c("x_prior","trigger10","trigger10")
labels <- c("Prior tie and discretion","Crisis trigger and scope","Crisis trigger and discretion")
start("figure_probability.png",3.55)
par(mar=c(4.2,11.1,1.95,1.1),family="sans",xaxs="i",yaxs="i")
plot.new()
plot.window(xlim=c(-30,76),ylim=c(.55,3.9))
ticks <- seq(-20,60,20)
abline(v=ticks,col="#E2E5E6",lwd=.8)
abline(v=0,lty=2,col="#697376")
for (i in seq_along(term)) {
  f <- lp[lp$spec==spec[i] & lp$outcome==outcome[i] & lp$term==term[i] &
            lp$method=="LPM_CR1_patron_pp", ]
  h <- post[post$sample==spec[i] & post$outcome==outcome[i] & post$term==term[i] &
              post$prior=="reference" & post$quantity=="risk_difference", ]
  stopifnot(nrow(f)==1,nrow(h)==1)
  y <- (4-i) + c(.12,-.12)
  segments(c(f$lo,100*h$low),y,c(f$hi,100*h$high),y,col=c(navy,rust),lwd=1.85)
  points(c(f$estimate,100*h$median),y,pch=c(16,17),col=c(navy,rust),cex=1)
}
axis(2,at=3:1,labels=labels,las=1,lwd=0,cex.axis=.86,mgp=c(2,.62,0))
axis(1,at=ticks,tck=-.035,cex.axis=.83,mgp=c(2,.5,0))
mtext("Adjusted difference in probability (percentage points)",side=1,line=2,cex=.9)
legend(-29,3.93, legend=c("Linear probability model","Bayesian patron model"),horiz=TRUE,
       xpd=NA,bty="n",cex=.84,pch=c(16,17),col=c(navy,rust))
dev.off()

d <- subset(read.csv("Data/treaties.csv"),!is.na(trigger10))
d$europe <- with(d,year>=1945 & year<=1949 & patron_cow>=200 & patron_cow<=399 &
                    client_cow>=200 & client_cow<=399)
start("figure_region.png",3.15)
par(mar=c(3.9,8.45,1.5,1.1),family="sans",xaxs="i",yaxs="i")
plot.new()
plot.window(xlim=c(0,113),ylim=c(.4,2.87))
ticks <- seq(0,100,25)
abline(v=ticks,col="#E5E7E8",lwd=.8)
for (i in 1:2) {
  s <- d[d$europe==(i==1), ]
  g <- split(s$y1_conditions,s$trigger10)
  value <- 100*vapply(g,mean,numeric(1))
  y <- (3-i)+c(-.13,.13)
  points(value,y,pch=c(16,17),col=c(navy,rust),cex=1.1)
  text(value+2.5,y,paste0(vapply(g,sum,numeric(1)),"/",lengths(g)),adj=0,cex=.83,col=c(navy,rust))
}
axis(2,at=2:1,labels=c("Europe, 1945–49","Other agreements"),las=1,lwd=0,cex.axis=.9,mgp=c(2,.55,0))
axis(1,at=ticks,tck=-.035,cex.axis=.83,mgp=c(2,.5,0))
mtext("Treaties with a defense condition (%)",side=1,line=1.95,cex=.9)
legend(0,2.88,legend=c("No named client trigger","Named client trigger"),horiz=TRUE,
       xpd=NA,bty="n",cex=.86,pch=c(16,17),col=c(navy,rust))
dev.off()
