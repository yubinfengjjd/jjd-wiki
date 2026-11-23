###PB myeloid
scRNA=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/PB_harmony.rds")
Mye=subset(scRNA,subset=cluster=='Myeloid')#PB
Mye=FindVariableFeatures(Mye, selection.method = "vst", nfeatures = 3000)
Mye=ScaleData(Mye)
Mye <- RunPCA(Mye, npcs=50, verbose=FALSE)
Mye <- FindNeighbors(Mye, dims = 1:20)
Mye<- FindClusters(object =Mye,resolution = 0.1)
Mye <- RunUMAP(Mye, reduction="pca", dims=1:20)
Mye <- RunHarmony(Mye, group.by.vars="dataset", assay.use="PCA", max.iter.harmony = 20) 
Mye <- FindNeighbors(Mye, reduction="harmony", dims = 1:20)
Mye <- FindClusters(Mye, resolution = 0.1)
Mye <- RunUMAP(Mye, reduction="harmony", dims=1:20)
saveRDS(Mye, file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Mye_harmony.rds")
Mye<- FindClusters(object =Mye,resolution = c(seq(0,1,.1)))
library(clustree)
clustree(Mye@meta.data, prefix = "RNA_snn_res.")
suppressMessages(library(ROGUE))
suppressMessages(library(tidyverse))
num=matrix(NA,1,10)
colnames(num)=colnames(Mye@meta.data)[grep('RNA_snn_res',colnames(Mye@meta.data))][-2]
for(i in 1:ncol(num)){
  rog1=rogue(Mye@assays$RNA@data,labels=Mye@meta.data[,match(colnames(num)[i],colnames(Mye@meta.data))],samples=Mye$dataset,platform="UMI",span=0.6)
  w=0
  for(j in 1:ncol(rog1)){
    a=length(which(rog1[,j]<0.9))
    w=sum(w,a)
  }
  num[1,i]=w
  print(colnames(num)[i])
}
for(i in 1:ncol(num)){
  colnames(num)[i]=strsplit(colnames(num)[i],split = 'res.')[[1]][2]
}
Mye$clu=as.character(Mye$RNA_snn_res.0.1)
sta1=matrix(NA,length(unique(Mye$disease)),length(unique(Mye$clu)))
rownames(sta1)=unique(Mye$disease)
colnames(sta1)=unique(Mye$clu)
for(i in 1:ncol(sta1)){
    for(j in 1:nrow(sta1)){
      sta1[j,i]=length(which(Mye$disease[which(Mye$clu==colnames(sta1)[i])]==rownames(sta1)[j]))
    }
}
sta1_chisq=chisq.test(sta1)
R.oe=(sta1_chisq$observed)/(sta1_chisq$expected)
dis_deg=list()
uni=unique(Mye$clu)
for(i in 1:length(uni)){
  dis_deg[[i]]=FindMarkers(Mye,ident.1=uni[i],only.pos = T,logfc.threshold = 0.1,group.by = 'clu')
  print(i)
}
names(dis_deg)=uni
save(dis_deg,file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Mye3_1/res0.1_0.1.RData")
mp=as.matrix(read.table('/storage/data/dd33/arthritis/total_clu/path.txt',sep='\t',header=F))
mp1=list()
for(i in 1:nrow(mp)){
  a=mp[i,-c(1:2)]
  mp1[[i]]=a[-which(a=='')]
  names(mp1)[i]=mp[i,1]
}
library(AUCell) 
library(clusterProfiler)
cells_rankings <- AUCell_buildRankings(Mye@assays$RNA@data) 
cells_AUC <- AUCell_calcAUC(mp1, cells_rankings, aucMaxRank=nrow(cells_rankings)*0.1)
for(i in 1:nrow(getAUC(cells_AUC))){
  Mye<- AddMetaData(object = Mye, metadata = getAUC(cells_AUC)[i,],col.name =rownames(getAUC(cells_AUC))[i])
}
#PB divided into arthritis TNF healthy
sam_per=matrix(NA,length(unique(Mye$clu)),length(unique(Mye$orig.ident)))
rownames(sam_per)=unique(Mye$clu)
colnames(sam_per)=unique(Mye$orig.ident)
for(i in 1:ncol(sam_per)){
  w1=which(Mye$orig.ident==colnames(sam_per)[i])
  for(j in 1:nrow(sam_per)){
    w2=which(Mye$clu==rownames(sam_per)[j])
    sam_per[j,i]=length(intersect(w1,w2))/length(w1)
  }
}
sta=rep(NA,ncol(sam_per))
for(i in 1:ncol(sam_per)){
  sta[i]=unique(Mye$disease[which(Mye$orig.ident==colnames(sam_per)[i])])
}
library(ggplot2)
library(ggpubr)
a1=rep(rownames(sam_per),each=ncol(sam_per))
a2=rep(sta,nrow(sam_per))
a3=NULL
for(i in 1:nrow(sam_per)){
  a3=c(a3,sam_per[i,])
}
dat=data.frame(cluster=a1,disease=a2,per=a3)
i=3
  dat1=dat[which(dat$cluster==i),]
  dat1$disease[-which(dat1$disease%in%c('Healthy','TNF'))]='Arthritis'
  dat1$disease=factor(dat1$disease,levels=c('Healthy','TNF','Arthritis'))
  ggplot(dat1,aes(x = disease,y = per))+geom_boxplot(aes(fill = disease),alpha = 0.7,outlier.colour = NA)+
    geom_jitter(aes(color = disease),size=1)+
    theme_bw()+theme(panel.grid = element_blank())+
    geom_signif(test = "wilcox.test",comparisons = list(c("Healthy", "Arthritis"),c('TNF','Arthritis'),c("TNF", "Healthy")),
    y_position=c(0.1,0.07,0.05))+
    labs(y = "percentage", x = '',title=paste('PB',i,sep='_')
)
###cytotrace2
exp=as.matrix(GetAssayData(Mye, assay = 'RNA',slot = "data"))
exp=cbind(rownames(exp),exp)
exp=rbind(colnames(exp),exp)
exp[1,1]=''
write.table(exp,'/storage/data/dd33/arthritis/total_clu/Myeloid3/cytotrace2/exp.txt',sep='\t',quote = F,row.names = F,col.names = F)
anno=as.matrix(Mye@meta.data[,c(11,124,114)])
anno=rbind(colnames(anno),anno)
anno=cbind(rownames(anno),anno)
anno[1,1]=''
write.table(anno,'/storage/data/dd33/arthritis/total_clu/Myeloid3/cytotrace2/anno.txt',sep='\t',quote = F,row.names = F,col.names = F)
#linux
cd /storage/data/dd33/arthritis/total_clu/Myeloid3/cytotrace2
cytotrace2 --input-path /storage/data/dd33/arthritis/total_clu/Myeloid3/cytotrace2/exp.txt \
   --annotation-path /storage/data/dd33/arthritis/total_clu/Myeloid3/cytotrace2/anno.txt  --species human
#GSEA
load('/storage/data/dd33/arthritis/total_clu/Myeloid3/Mye3_1/res0.1_0.1.RData')#dis_deg
deg=dis_deg
Mye_deg1=list()
for(i in 1:length(deg)){
  Mye_deg1[[i]]=deg[[i]][which(deg[[i]]$p_val<0.05),]
  Mye_deg1[[i]]=Mye_deg1[[i]][order(Mye_deg1[[i]]$avg_log2FC,decreasing=T),]
  Mye_deg1[[i]]=Mye_deg1[[i]][which(Mye_deg1[[i]]$pct.1-Mye_deg1[[i]]$pct.2>0),]
}
names(Mye_deg1)=names(deg)
Mye_deg2=list()
for(i in 1:length(Mye_deg1)){
  Mye_deg2[[i]]=Mye_deg1[[i]][,2]
  names(Mye_deg2[[i]])=rownames(Mye_deg1[[i]])
}
names(Mye_deg2)=names(Mye_deg1)
mp=as.matrix(read.table('/storage/data/dd33/arthritis/total_clu/path1.txt',sep='\t',header=F))
mp1=list()
for(i in 1:nrow(mp)){
  a=mp[i,-c(1:2)]
  mp1[[i]]=a[-which(a=='')]
  names(mp1)[i]=mp[i,1]
}
library(clusterProfiler)
gsea_re=list()
for(i in 1:length(Mye_deg2)){
  if(length(intersect(names(Mye_deg2[[i]]),mp1[,2]))>0){
    gsea_re[[i]]=GSEA(Mye_deg2[[i]],TERM2GENE = mp1,minGSSize = 3,maxGSSize = 500,pvalueCutoff = 1,pAdjustMethod = "BH",seed = 456)
    print(i)
  }
}
names(gsea_re)=names(Mye_deg2)
library(GseaVis)
gsea_re1=gsea_re[[which(names(gsea_re)=='3')]]
geneSetID=c('HALLMARK_INFLAMMATORY_RESPONSE','GOBP_INFLAMMATORY_RESPONSE')
gseaNb(gsea_re1,geneSetID=geneSetID,addPval=T,pCol="steelblue",pHjust = 0,termWidth=100,rmPrefix=F,legend.position = c(0.7,0.8),
       nesDigit = 4, pDigit = 4,pvalX = 0.05,pvalY = 0.05,subPlot = 2)
###
###dorothea TF
library(dorothea)
dorothea_regulon_human <- get(data("dorothea_hs", package = "dorothea"))
regulon <- dorothea_regulon_human
Mye=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Mye3_1/Mye_harmony.rds")##PB
Mye <- run_viper(Mye, regulon,options = list(method = "scale", minsize = 4, eset.filter = FALSE, cores = 1, verbose = FALSE))
save(Mye,file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Mye3_1/dorothea/Mye_a.RData")
###
###similarity
Mye=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Mye3_1/Mye_harmony.rds")
load("/storage/data/dd33/arthritis/total_clu/Myeloid3/Mye3_1/res0.1_0.1.RData")#dis_deg
gen=NULL
for(i in 1:length(dis_deg)){
  gen=c(gen,rownames(dis_deg[[i]])[order(dis_deg[[i]][,2],decreasing=T)[1:20]])
}
gen=unique(gen)
dat=matrix(NA,length(gen),length(dis_deg))
rownames(dat)=gen
colnames(dat)=names(dis_deg)
for(i in 1:nrow(dat)){
  w=which(rownames(Mye@assays$RNA@data)==gen[i])
  for(j in 1:ncol(dat)){
    w1=which(Mye$clu==names(dis_deg)[j])
    dat[i,j]=mean(Mye@assays$RNA@data[w,w1])
  }
  print(i)
}
df <- as.data.frame(t(dat))
z <- matrix(NA,length(dis_deg),length(dis_deg))
for (i in 1:length(dis_deg)){ 
  for (j in 1:length(dis_deg)){   
    a = cor(df[,i],df[,j],method="pearson")   
    z[i,j]=(1-a)/2 
  }
}
colnames(z) <- colnames(df)
rownames(z) <- colnames(df)
test <- z
test <- test[-1,]
for (i in 1:(length(dis_deg)-1)){ 
  for (j in (i+1):length(dis_deg)){   
    test[i,j]= NA 
  }
}
sf <- dist(mat,method = "euclidean")
number <- numeric()
for (i in 1:(length(dis_deg)-1)){ 
  number[i] <- ((((length(dis_deg)-1)+length(dis_deg)-i+1)*(i-1))/2)
}
for (i in 1:(length(dis_deg)-1)){ 
  for (j in i:(length(dis_deg)-1)){   
    sf[((((length(dis_deg)-1)+length(dis_deg)-i+1)*(i-1))/2)+j+1-i]= test[j,i] 
  }
}
mydatatest<-hclust(sf)
###CNBP+ sig
Mye=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Mye3_1/Mye_harmony.rds")##PB
a=as.character(Mye$clu)
a[which(a=='0')]='C0 OAZ1+'
a[which(a=='1')]='C1 S100A10+'
a[which(a=='2')]='C2 FCGR3A+'
a[which(a=='3')]='C3 CNBP+'
a[which(a=='4')]='C4 RNASEK+'
a[which(a=='5')]='C5 CXCR2+'
a[which(a=='6')]='C6 ALDH2+'
a[which(a=='7')]='C7 S100P+'
a[which(a=='8')]='C8 CCDC50+'
a[which(a=='9')]='C9 BANK1+'
Mye$clu1=a
library(AUCell) 
library(Seurat)
load("/storage/data/dd33/arthritis/total_clu/Myeloid3/PB_clu4_deg_0.1.RData")#deg
for(n in 1:length(deg)){
  deg[[n]]=deg[[n]][which(deg[[n]][,2]>=0.3),]#0.1 0.2
}
dat=unique(Mye$dataset)
Mye2=list()
for(i in 1:length(dat)){
  Mye1=subset(Mye,subset=dataset!=dat[i])
  Mye2[[i]]=subset(Mye,subset=dataset==dat[i])
  cnb=FindMarkers(Mye1,ident.1="C3 CNBP+",only.pos = T,logfc.threshold = 0.3,group.by = 'clu1')
  cnb=rownames(cnb)[which(cnb[,1]<0.05)]
  cnb=setdiff(cnb,unique(c(rownames(deg[[1]])[which(deg[[1]][,1]<0.05)],rownames(deg[[3]])[which(deg[[3]][,1]<0.05)],
                           rownames(deg[[4]])[which(deg[[4]][,1]<0.05)])))
  gen=list(gen=cnb)
  cells_rankings <- AUCell_buildRankings(Mye2[[i]]@assays$RNA@data) 
  cells_AUC <- AUCell_calcAUC(gen, cells_rankings, aucMaxRank=nrow(cells_rankings)*0.1)
  Mye2[[i]]<- AddMetaData(object = Mye2[[i]], metadata = getAUC(cells_AUC)[1,],col.name = 'Mye_3')
  names(Mye2)[i]=dat[i]
  print(i)
}
library(dplyr)
library(pROC)    
library(PRROC)   
library(ggplot2)
p_roc=p_pr=auc_roc=auprc=list()
for(n1 in 1:length(Mye2)){
  obj <- Mye2[[n1]]
  df <- data.frame(cell = names(obj$Mye_3),score = as.numeric(obj$Mye_3),clu1  = as.character(obj$clu1),stringsAsFactors = FALSE)
  df$label <- ifelse(df$clu1 == "C3 CNBP+", 1, 0)  # 1=CNBP+, 0=others
  roc_obj <- pROC::roc(response = df$label, predictor = df$score, quiet = TRUE, direction = "<")
  auc_roc[[n1]] <- as.numeric(pROC::auc(roc_obj))
  roc_df <- data.frame(fpr = 1 - roc_obj$specificities,tpr = roc_obj$sensitivities)
  p_roc[[n1]] <- ggplot(roc_df, aes(x = fpr, y = tpr)) +
    geom_path(linewidth = 1) +
    geom_abline(slope = 1, intercept = 0, linetype = 2) +
    coord_equal() +
    theme_classic(base_size = 12) +
    labs(title=names(Mye2)[n1],subtitle = sprintf("ROC: CNBP+ vs others (AUC = %.3f)", auc_roc[[n1]]),
         x = "False Positive Rate (1 - Specificity)",
         y = "True Positive Rate (Sensitivity)"
    )
  pos_scores <- df$score[df$label == 1]
  neg_scores <- df$score[df$label == 0]
  pr_obj <- PRROC::pr.curve(scores.class0 = pos_scores,scores.class1 = neg_scores,curve = TRUE)
  auprc[[n1]] <- pr_obj$auc.integral
  pr_df <- data.frame(recall = pr_obj$curve[, 1],precision = pr_obj$curve[, 2])
  pos_rate <- length(which(df$label == 1)) / length(df$label)
  p_pr[[n1]] <- ggplot(pr_df, aes(x = recall, y = precision)) +geom_path(linewidth = 1) + 
    geom_hline(aes(yintercept=pos_rate))+annotate("text",x = 1, y = pos_rate,label = sprintf("Prevalence = %.3f", pos_rate),
    vjust = -0.5,hjust = 1,size = 3.5)+ theme_classic(base_size = 12) +labs(title=names(Mye2)[n1],
    subtitle  = sprintf("PR: CNBP+ vs others (AUPRC = %.3f)", auprc[[n1]]),x = "Recall",y = "Precision")
  print(n1)
}
library(patchwork)
wrap_plots(p_roc[1:10],nrow=2) 
wrap_plots(p_pr[1:10],nrow=2)
###bulk
setwd('F:/test/OA/arthritis scRNA/total_clu/Myeloid3/bulk/PB/raw exp')
fils=list.files()
fil1=fils[grep('_exp',fils)]
fil2=fils[grep('_cli',fils)]
exp=cli=list()
for(i in 1:length(fils)){
    exp[[i]]=as.matrix(read.table(fil1[i],sep='\t',header=T))
    cli[[i]]=as.matrix(read.table(fil2[i],sep='\t',header=T))
    print(i)
}
names(exp)=names(cli)=fils
load('F:/test/OA/arthritis scRNA/total_clu/Myeloid3/Myeloid/Mye3_1/res0.1_0.1.RData')#dis_deg
load("F:/test/OA/arthritis scRNA/total_clu/Myeloid3/Myeloid/PB_clu4_deg_0.1.RData")#deg
gen=setdiff(rownames(dis_deg[[1]])[which(dis_deg[[1]][,1]<0.05)],unique(c(rownames(deg[[1]])[which(deg[[1]][,1]<0.05)],
rownames(deg[[3]])[which(deg[[3]][,1]<0.05)],rownames(deg[[4]])[which(deg[[4]][,1]<0.05)])))
gen=list(gen=gen)
n=1# 1-5
inter=intersect(gen[[1]],rownames(exp[[n]]))
dat_p=matrix(NA,length(inter),2)
rownames(dat_p)=inter
colnames(dat_p)=c('estimate','pvalue')
sa1=colnames(cli[[n]])[which(cli[[n]][3,]=='Control')]
sa2=colnames(cli[[n]])[which(cli[[n]][3,]=='Disease')]
for(i in 1:length(inter)){
    data=data.frame(gene_expression=exp[[n]][which(rownames(exp[[n]])==inter[i]),match(c(sa1,sa2),colnames(exp[[n]]))],disease_status=rep(c(0,1),c(length(sa1),length(sa2))))
    if(sum(data[,1])!=0){
        model <- glm(disease_status ~ gene_expression, data = data, family =binomial)
        dat_p[i,1]=summary(model)$coefficients[2,1]
        dat_p[i,2]=summary(model)$coefficients[2,4]
    }
}
dat[[n]]=dat_p[intersect(which(dat_p[,2]<0.05),which(dat_p[,1]>0)),]
names(dat)[n]=fil1[n]
n=n+1