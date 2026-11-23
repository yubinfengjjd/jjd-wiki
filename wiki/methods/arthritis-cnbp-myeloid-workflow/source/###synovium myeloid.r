###synovium myeloid
scRNA=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Synovium_harmony1.rds")
Mye=subset(scRNA,subset=cluster=='Myeloid')
Mye=FindVariableFeatures(Mye, selection.method = "vst", nfeatures = 3000)
Mye=ScaleData(Mye)
Mye <- RunPCA(Mye, npcs=50, verbose=FALSE)
Mye <- FindNeighbors(Mye, dims = 1:20)
Mye<- FindClusters(object =Mye,resolution = 0.1)
Mye <- RunUMAP(Mye, reduction="pca", dims=1:20)
library(harmony)
Mye <- RunHarmony(Mye, group.by.vars="dataset", assay.use="PCA", max.iter.harmony = 20) 
Mye <- FindNeighbors(Mye, reduction="harmony", dims = 1:20)
Mye <- FindClusters(Mye, resolution = 0.1)
Mye<- FindClusters(object =Mye,resolution = c(seq(0,1,.1)))
Mye <- RunUMAP(Mye, reduction="harmony", dims=1:20)
library(clustree)
clustree(Mye@meta.data, prefix = "RNA_snn_res.")
saveRDS(Mye, file = "/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_harmony.rds")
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
plot(c(0,colnames(num)[order(colnames(num))]),c(0,num[order(colnames(num))]),type="b",xlab="resolution",ylab="Dataset number (ROGUE<0.9)",col="blue")
Mye$cluster1=paste('Mye',Mye$RNA_snn_res.0.2,sep = '_')
Mye_deg2=list()
uni=unique(Mye$cluster1)
for(i in 1:length(uni)){
  Mye_deg2[[i]]=FindMarkers(Mye,ident.1=uni[i],only.pos = T,logfc.threshold = 0.1,group.by = 'cluster1')
}
names(Mye_deg2)=uni
save(Mye_deg2,file = "/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_0.2_0.1.RData")
mp=as.matrix(read.table('/storage/data/dd33/arthritis/total_clu/path2.txt',sep='\t',header=F))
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
###similarity
load("/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_0.2_0.1.RData")#Mye_deg2
dis_deg=Mye_deg2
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
    w1=which(Mye$cluster1==names(dis_deg)[j])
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
###dorothea TF
library(dorothea)
dorothea_regulon_human <- get(data("dorothea_hs", package = "dorothea"))
regulon <- dorothea_regulon_human
Mye=readRDS(file = "/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_harmony.rds")
Mye <- run_viper(Mye, regulon,options = list(method = "scale", minsize = 4, eset.filter = FALSE, cores = 1, verbose = FALSE))
save(Mye,file = "/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/dorothea/Mye_a.RData")
###dorothea NES
library(dorothea)
library(viper)
data("dorothea_hs", package = "dorothea")
dorothea_regulon_human <- dorothea_hs
Mye1 <- readRDS("/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_harmony.rds")
expr_mat <- as.matrix(GetAssayData(Mye1, slot = "data"))
regulon_list <- split(dorothea_regulon_human, dorothea_regulon_human$tf)
regulon_viper <- lapply(regulon_list, function(df) {
  list(tfmode = setNames(df$mor, df$target),likelihood = rep(1, nrow(df)))
})
viper_nes <- viper(expr_mat, regulon_viper,method = "none",minsize = 4, verbose = FALSE)
save(viper_nes,file='/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/dorothea/viper_nes.RData')
kruskal.test(Mye1$RNA_snn_res.0.2,as.numeric(viper_nes["MYC", ]))$p.value
###metabolism&MYC target
load("/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_0.2_0.1.RData")#Mye_deg2
gen=rownames(Mye_deg2[[1]])[which(Mye_deg2[[1]][,1]<0.05)]
deg=gen
mp=as.matrix(read.table('/storage/data/dd33/arthritis/total_clu/path2.txt',sep='\t',header=F))
mp1=list()
for(i in 1:nrow(mp)){
  a=mp[i,-c(1:2)]
  mp1[[i]]=a[-which(a=='')]
  names(mp1)[i]=mp[i,1]
}
nam=c('REACTOME_GLUCOSE_METABOLISM','KEGG_PYRUVATE_METABOLISM')
gen1=list()
for(i in 1:length(nam)){
  gen1[[i]]=intersect(deg,pat1[[match(nam[i],names(pat1))]])
  names(gen1)[i]=nam[i]
}
library(dorothea)
dorothea_regulon_human <- get(data("dorothea_hs", package = "dorothea"))
regulon <- dorothea_regulon_human
myc_target_genes <- regulon$target[which(regulon$tf=='MYC')]
pat_up=matrix(NA,2,3)
  rownames(pat_up)=nam
  colnames(pat_up)=c('p','number','gene')
  for(j in 1:length(gen1)){
    inter=intersect(gen1[[j]],myc_target_genes)
    bkg1=rownames(Mye1)
    pat_up[j,1]=phyper(length(inter)-1,length(gen1[[j]]),length(setdiff(bkg1,gen1[[j]])),length(myc_target_genes),lower.tail=F)
    pat_up[j,2]=length(inter)
    if(length(inter)>0){
        pat_up[j,3]=paste(inter,collapse=',')
    }
}
###cytotrace2
exp=as.data.frame(GetAssayData(Mye, assay = 'RNA',slot = "data"))
exp=cbind(rownames(exp),exp)
exp=rbind(colnames(exp),exp)
exp[1,1]=''
exp[1,]=gsub('\\.','',exp[1,])
write.table(exp,'/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/cytotrace2/exp.txt',sep='\t',quote = F,row.names = F,col.names = F)
anno=as.matrix(Mye@meta.data[,c(74,14,11)])
anno=rbind(colnames(anno),anno)
anno=cbind(rownames(anno),anno)
anno[1,1]=''
anno[,1]=gsub('\\.','',anno[,1])
write.table(anno,'/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/cytotrace2/anno.txt',sep='\t',quote = F,row.names = F,col.names = F)
#linux
conda activate cytotrace2-py
cd /storage/data/dd33/arthritis/total_clu/synovium/Myeloid/cytotrace2
cytotrace2 \
   --input-path /storage/data/dd33/arthritis/total_clu/synovium/Myeloid/cytotrace2/exp.txt \
   --annotation-path /storage/data/dd33/arthritis/total_clu/synovium/Myeloid/cytotrace2/anno.txt \
   --species human
#monocle3
library(monocle3)
library(Seurat)
Mye=readRDS(file = "/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_harmony.rds")#synovium
data <- GetAssayData(Mye, assay = 'RNA', slot = 'counts')
cell_metadata <- Mye@meta.data
gene_annotation <- data.frame(gene_short_name = rownames(data))
rownames(gene_annotation) <- rownames(data)
cds <- new_cell_data_set(data,cell_metadata = cell_metadata,gene_metadata = gene_annotation)
cds <- preprocess_cds(cds, num_dim = 50)
cds <- reduce_dimension(cds, preprocess_method = "PCA")
p1 <- plot_cells(cds, reduction_method="UMAP", color_cells_by="RNA_snn_res.0.2") + ggtitle('cds.umap')
cds.embed <- cds@int_colData$reducedDims$UMAP
int.embed <- Embeddings(Mye, reduction = "umap")
int.embed <- int.embed[rownames(cds.embed),]
cds@int_colData$reducedDims$UMAP <- int.embed
p2 <- plot_cells(cds, reduction_method="UMAP", color_cells_by="RNA_snn_res.0.2") + ggtitle('int.umap')
cds <- cluster_cells(cds)
cds <- learn_graph(cds)
p = plot_cells(cds, label_groups_by_cluster = FALSE, label_leaves = FALSE, label_branch_points = FALSE)
cds <- order_cells(cds)
p + geom_vline(xintercept = seq(-1,0,0.25)) + geom_hline(yintercept = seq(3,5,0.25))
embed <- data.frame(Embeddings(Mye, reduction = "umap"))
embed <- subset(embed, UMAP_1 > -1 & UMAP_1 < -0.5 & UMAP_2 > 4 & UMAP_2 < 4.5)
root.cell <- rownames(embed)
cds <- order_cells(cds, root_cells = root.cell)
plot_cells(cds, color_cells_by = "pseudotime", label_cell_groups = FALSE, label_leaves = FALSE,  label_branch_points = FALSE)+
  scale_color_gradient2(low = "#04428c",mid='#8AB2C8', high = "#E6F9AE",midpoint = 5)
save(cds,file='/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/cytotrace2/cds.RData')
###CNBP+ sig
Mye=readRDS(file = "/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_harmony.rds")
library(AUCell) 
library(Seurat)
load('/storage/data/dd33/arthritis/total_clu/synovium/Syn_clu6_deg_0.1.RData')#deg
for(n in 1:length(deg)){
  deg[[n]]=deg[[n]][which(deg[[n]][,2]>=0.3),]#0.1 0.2
}
dat=unique(Mye$dataset)
Mye2=list()
for(i in 1:length(dat)){
  Mye1=subset(Mye,subset=dataset!=dat[i])
  Mye2[[i]]=subset(Mye,subset=dataset==dat[i])
  cnb=FindMarkers(Mye1,ident.1=5,only.pos = T,logfc.threshold = 0.3,group.by = 'RNA_snn_res.0.2')
  cnb=rownames(cnb)[which(cnb[,1]<0.05)]
  cnb=setdiff(cnb,unique(c(rownames(deg[[1]])[which(deg[[1]][,1]<0.05)],rownames(deg[[3]])[which(deg[[3]][,1]<0.05)],
  rownames(deg[[4]])[which(deg[[4]][,1]<0.05)],rownames(deg[[5]])[which(deg[[5]][,1]<0.05)],rownames(deg[[6]])[which(deg[[6]][,1]<0.05)])))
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
p_roc=auc_roc=auprc=pr_df=pos_rate=list()
for(n1 in 1:length(Mye2)){
  obj <- Mye2[[n1]]
  df <- data.frame(cell = names(obj$Mye_3),score = as.numeric(obj$Mye_3),clu1  = as.character(obj$RNA_snn_res.0.2),stringsAsFactors = FALSE)
  df$label <- ifelse(df$clu1 == "5", 1, 0)  # 1=CNBP+, 0=others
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
  pr_df[[n1]] <- data.frame(recall = pr_obj$curve[, 1],precision = pr_obj$curve[, 2])
  pos_rate[[n1]] <- length(which(df$label == 1)) / length(df$label)
  print(n1)
}
###bulk
load('F:/test/OA/arthritis scRNA/total_clu/Myeloid3/synovium/Syn_clu6_deg_0.1.Rdata')#deg
load('F:/test/OA/arthritis scRNA/total_clu/Myeloid3/synovium/Myeloid/Mye_0.2_0.1.Rdata')#Mye_deg2
gen=setdiff(rownames(Mye_deg2[[1]])[which(Mye_deg2[[1]][,1]<0.05)],unique(c(rownames(deg[[1]])[which(deg[[1]][,1]<0.05)],
rownames(deg[[3]])[which(deg[[3]][,1]<0.05)],rownames(deg[[4]])[which(deg[[4]][,1]<0.05)],rownames(deg[[5]])[which(deg[[5]][,1]<0.05)],
rownames(deg[[6]])[which(deg[[6]][,1]<0.05)])))
gen=list(gen=gen)
library(GSVA)
library(ggplot2)
library(ggpubr)
#GSE89408
exp=read.table('F:/test/OA/bulk/GSE89408_series_matrix.txt/tpm.txt',sep='\t',header=T)
cli=as.matrix(read.table('F:/test/OA/bulk/GSE89408_series_matrix.txt/cli.txt',sep='\t',header=T))
for(i in 1:ncol(exp)){
  colnames(exp)[i]=strsplit(colnames(exp)[i],split='tissue_')[[1]][2]
}
gsva_matrix<- gsva(as.matrix(exp), gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
for(i in 1:ncol(cli)){
  colnames(cli)[i]=strsplit(colnames(cli)[i],split='tissue.')[[1]][2]
}
sa1=colnames(cli)[which(cli[11,]=='disease: Normal')]
sa2=colnames(cli)[which(cli[11,]=='disease: Osteoarthritis')]
sa3=colnames(cli)[grep('disease: Rheumatoid arthritis',cli[11,])]
dat=data.frame(cluster=c(rep('Healthy',length(sa1)),rep('OA',length(sa2)),rep('RA',length(sa3))),Mye_5=gsva_matrix[1,match(c(sa1,sa2,sa3),colnames(gsva_matrix))])
#GSE55235
exp=read.table('F:/test/OA/bulk/GSE55235_series_matrix.txt/exp.txt',sep='\t',header=T)
gpl=read.table('F:/test/gpl/GPL96-57554.txt',sep='\t',header=T,na.strings = "",fill=TRUE,comment.char="",quote="")
gpl=na.omit(gpl[,c(1,11)])
gpl=gpl[-grep('///',gpl[,2]),]
exp[,1]=gpl[match(exp[,1],gpl[,1]),2]
exp=na.omit(exp)
exp=aggregate(.~ID_REF,mean,data=exp)
rownames(exp)=exp[,1]
exp=as.matrix(exp[,-1])
gsva_matrix<- gsva(exp, gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
cli=as.matrix(read.table('F:/test/OA/bulk/GSE55235_series_matrix.txt/cli.txt',sep='\t',header=T))
sa1=cli[1,which(cli[9,]=='disease state: healthy control')]
sa2=cli[1,c(which(cli[9,]=='disease state: osteoarthritis'),which(cli[9,]=='disease state: synovial tissue isolated from osteoarthritic joint'))]
sa3=cli[1,which(cli[9,]=='disease state: rheumatoid arthritis')]
dat=data.frame(cluster=c(rep('Healthy',length(sa1)),rep('OA',length(sa2)),rep('RA',length(sa3))),Mye_5=gsva_matrix[1,match(c(sa1,sa2,sa3),colnames(gsva_matrix))])
#GSE46750
exp=read.table('F:/test/OA/bulk/GSE46750_series_matrix.txt/exp.txt',sep='\t',header=T)
cli=as.matrix(read.table('F:/test/OA/bulk/GSE46750_series_matrix.txt/cli.txt',sep='\t',header=T))
gsva_matrix<- gsva(as.matrix(exp), gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
sa1=colnames(cli)[which(cli[6,]=="cultured cells from synovial membrane normal/reactive")]
sa2=colnames(cli)[which(cli[6,]=="cultured cells from synovial membrane, inflammatory")]
dat=data.frame(cluster=c(rep('normal/reactive',length(sa1)),rep('inflammatory',length(sa2))),Mye_5=gsva_matrix[1,match(c(sa1,sa2),colnames(gsva_matrix))],
path=rep('Mye5',(length(sa1)+length(sa2))))
#GSE82107
exp=read.table('F:/test/OA/bulk/GSE82107_series_matrix.txt/exp.txt',sep='\t',header=T)
cli=as.matrix(read.table('F:/test/OA/bulk/GSE82107_series_matrix.txt/cli.txt',sep='\t',header=T))
gsva_matrix<- gsva(as.matrix(exp), gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
sa1=colnames(cli)[which(cli[8,]=="disease state: Healthy control")]
sa2=colnames(cli)[which(cli[8,]=="disease state: Osteoarthritis")]
dat=data.frame(cluster=c(rep('Healthy',length(sa1)),rep('OA',length(sa2))),Mye_5=gsva_matrix[1,match(c(sa1,sa2),colnames(gsva_matrix))],
path=rep('Mye5',(length(sa1)+length(sa2))))
#GSE225731
exp=read.table('F:/test/OA/bulk/GSE225731_series_matrix.txt/tpm.txt',sep='\t',header=T)
cli=as.matrix(read.table('F:/test/OA/bulk/GSE225731_series_matrix.txt/cli.txt',sep='\t',header=T))
library(GSVA)
gsva_matrix<- gsva(as.matrix(exp), gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
rownames(cli)=rep(NA,nrow(cli))
for(i in c(11,15:18,20:33)){
    rownames(cli)[i]=strsplit(cli[i,1],split=': ')[[1]][1]
    for(j in 1:ncol(cli)){
        cli[i,j]=strsplit(cli[i,j],split=': ')[[1]][2]
    }
}
cli=cli[,match(colnames(gsva_matrix),colnames(cli))]
clu=c('TJC28','SJC28','VASM','DAS28CRP')
w=c(20,21,23,26)
dat=data.frame(TJC28=as.numeric(cli[w[1],]),SJC28=as.numeric(cli[w[2],]),VASM=as.numeric(cli[w[3],]),DAS28CRP=as.numeric(cli[w[4],]),
 Mye_5=gsva_matrix[1,],sex=cli[12,],age=as.numeric(cli[18,]))
model=list()
for(i in 1:length(w)){
  dat1=data.frame(score=dat[,i],Mye_5=gsva_matrix[1,],sex=cli[12,],age=as.numeric(cli[18,]))
  model[[i]] <- lm(score ~ Mye_5 + age + sex, data = dat1)
  names(model)[i]=clu[i]
  print(i)
}
library(dplyr)
library(purrr)
library(broom)
library(ggplot2)
library(forcats)
res_mye5 <- imap_dfr(model, function(fit, nm) {
  td <- broom::tidy(fit, conf.int = TRUE) %>%filter(term == "Mye_5") %>%mutate(outcome = nm)
  gl <- broom::glance(fit)
  td %>%mutate(n = stats::nobs(fit),r2 = gl$r.squared,adj_r2 = gl$adj.r.squared,f_p = gl$p.value)
})
res_mye5 <- res_mye5 %>%mutate(p_adj_BH = p.adjust(p.value, method = "BH"),p_adj_bonf = p.adjust(p.value, method = "bonferroni"),
    sig_BH = case_when(p_adj_BH < 0.001 ~ "***",p_adj_BH < 0.01  ~ "**",p_adj_BH < 0.05  ~ "*",p_adj_BH < 0.1   ~ ".",TRUE ~ ""))
plot_df <- res_mye5 %>%mutate(outcome = fct_reorder(outcome, estimate))
ggplot(plot_df, aes(x = estimate, y = outcome)) +geom_vline(xintercept = 0, linetype = 2) +geom_errorbarh(aes(xmin = conf.low, xmax = conf.high), height = 0.18) +
  geom_point(aes(shape = p_adj_BH < 0.05), size = 3) +scale_shape_manual(values = c(`TRUE` = 16, `FALSE` = 1), guide = "none") +geom_text(
    aes(label = sprintf("P=%.3g, FDR=%.3g %s", p.value, p_adj_BH, sig_BH)),hjust = -0.05, size = 3.5) +labs(x = "Effect of Mye_5 (beta, 95% CI)",
    y = NULL,title = "GSE225731 (adjusted for age + sex)") +theme_classic() +coord_cartesian(clip = "off") +theme(plot.margin = margin(5.5, 80, 5.5, 5.5))
p=NULL
clu=c('TJC28','SJC28','VASM','DAS28CRP')
w=c(20,21,23,26)
for(i in 1:4){
    dat=data.frame(pat=as.numeric(cli[w[i],]),Mye_5=gsva_matrix[1,])
    a=cor.test(dat$pat,dat$Mye_5,method='spearman')$p.value
    p=c(p,a)
}
#E-MTAB-11611
setwd('F:/test/OA/bulk/E-MTAB-11611')
cli=read.table('E-MTAB-11611.sdrf.txt',sep='\t',header=T)
cli=unique(cli[,c(8:10,14:16,20:22,26,30:31,35,39:42,69)])
tpm=read.table('tpm.txt',sep='\t',header=T)
exp_bl=tpm[,na.omit(match(cli[,ncol(cli)],colnames(tpm)))]
cli_bl=cli[match(colnames(exp_bl),cli[,ncol(cli)]),]
gsva_matrix<- gsva(as.matrix(exp_bl), gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
clu=c('ESR','CRP')
dat=data.frame(ESR=as.numeric(cli_bl[,12]),CRP=as.numeric(cli_bl[,13]),Mye_5=gsva_matrix[1,],sex=cli_bl[,4],age=as.numeric(cli_bl[,3]))
model=list()
for(i in 1:2){
  dat1=data.frame(score=dat[,i],Mye_5=gsva_matrix[1,],sex=dat$sex,age=dat$age)
  model[[i]] <- lm(score ~ Mye_5 + age + sex, data = dat1)
  names(model)[i]=clu[i]
  print(i)
}
res_mye5 <- imap_dfr(model, function(fit, nm) {
  td <- broom::tidy(fit, conf.int = TRUE) %>%
    filter(term == "Mye_5") %>%
    mutate(outcome = nm)

  gl <- broom::glance(fit)
  td %>%
    mutate(
      n = stats::nobs(fit),
      r2 = gl$r.squared,
      adj_r2 = gl$adj.r.squared,
      f_p = gl$p.value
    )
})
res_mye5 <- res_mye5 %>%
  mutate(
    p_adj_BH = p.adjust(p.value, method = "BH"),
    p_adj_bonf = p.adjust(p.value, method = "bonferroni"),
    sig_BH = case_when(
      p_adj_BH < 0.001 ~ "***",
      p_adj_BH < 0.01  ~ "**",
      p_adj_BH < 0.05  ~ "*",
      p_adj_BH < 0.1   ~ ".",
      TRUE ~ ""
    )
)
plot_df <- res_mye5 %>%
  mutate(outcome = fct_reorder(outcome, estimate))
ggplot(plot_df, aes(x = estimate, y = outcome)) +
  geom_vline(xintercept = 0, linetype = 2) +
  geom_errorbarh(aes(xmin = conf.low, xmax = conf.high), height = 0.18) +
  geom_point(aes(shape = p_adj_BH < 0.05), size = 3) +
  scale_shape_manual(values = c(`TRUE` = 16, `FALSE` = 1), guide = "none") +
  geom_text(
    aes(
      label = sprintf("P=%.3g, FDR=%.3g %s", p.value, p_adj_BH, sig_BH)
    ),
    hjust = -0.05, size = 3.5
  ) +
  labs(
    x = "Effect of Mye_5 (beta, 95% CI)",
    y = NULL,
    title = "E-MTAB-11611 (adjusted for age + sex)"
) +theme_classic() +coord_cartesian(clip = "off") +theme(plot.margin = margin(5.5, 80, 5.5, 5.5))
p=NULL
w=c(12,13)
for(i in 1:2){
    dat=data.frame(pat=as.numeric(cli_bl[,w[i]]),Mye_5=gsva_matrix[1,])
    a=cor.test(dat$pat,dat$Mye_5,method='spearman')$p.value
    p=c(p,a)
}
#E-MTAB-6141
setwd('F:/test/OA/bulk/E-MTAB-6141')
cli=read.table('E-MTAB-6141.sdrf.txt',sep='\t',header=T)
cli=unique(cli[,c(6,10:26,49)])
tpm=read.table('tpm.txt',sep='\t',header=T)
cli_sy=cli[which(cli[,5]=='synovium'),]
exp_sy=tpm[,na.omit(match(cli_sy[,ncol(cli_sy)],colnames(tpm)))]
cli_sy=cli_sy[match(colnames(exp_sy),cli_sy[,ncol(cli_sy)]),]
gsva_matrix<- gsva(as.matrix(exp_sy), gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
clu=c('ESR','inflammatory')
dat=data.frame(ESR=as.numeric(cli_sy[,8]),inflammatory=as.numeric(cli_sy[,17]),Mye_5=gsva_matrix[1,],sex=cli_sy[,2],age=as.numeric(cli_sy[,1]))
model=list()
for(i in 1:2){
  dat1=data.frame(score=dat[,i],Mye_5=gsva_matrix[1,],sex=dat$sex,age=dat$age)
  model[[i]] <- lm(score ~ Mye_5 + age + sex, data = dat1)
  names(model)[i]=clu[i]
  print(i)
}
res_mye5 <- imap_dfr(model, function(fit, nm) {
  td <- broom::tidy(fit, conf.int = TRUE) %>%
    filter(term == "Mye_5") %>%
    mutate(outcome = nm)

  gl <- broom::glance(fit)
  td %>%
    mutate(
      n = stats::nobs(fit),
      r2 = gl$r.squared,
      adj_r2 = gl$adj.r.squared,
      f_p = gl$p.value
    )
})
res_mye5 <- res_mye5 %>%
  mutate(
    p_adj_BH = p.adjust(p.value, method = "BH"),
    p_adj_bonf = p.adjust(p.value, method = "bonferroni"),
    sig_BH = case_when(
      p_adj_BH < 0.001 ~ "***",
      p_adj_BH < 0.01  ~ "**",
      p_adj_BH < 0.05  ~ "*",
      p_adj_BH < 0.1   ~ ".",
      TRUE ~ ""
    )
)
plot_df <- res_mye5 %>%
  mutate(outcome = fct_reorder(outcome, estimate))
ggplot(plot_df, aes(x = estimate, y = outcome)) +
  geom_vline(xintercept = 0, linetype = 2) +
  geom_errorbarh(aes(xmin = conf.low, xmax = conf.high), height = 0.18) +
  geom_point(aes(shape = p_adj_BH < 0.05), size = 3) +
  scale_shape_manual(values = c(`TRUE` = 16, `FALSE` = 1), guide = "none") +
  geom_text(
    aes(
      label = sprintf("P=%.3g, FDR=%.3g %s", p.value, p_adj_BH, sig_BH)
    ),
    hjust = -0.05, size = 3.5
  ) +
  labs(
    x = "Effect of Mye_5 (beta, 95% CI)",
    y = NULL,
    title = "E-MTAB-6141 (adjusted for age + sex)"
) +theme_classic() +coord_cartesian(clip = "off") +theme(plot.margin = margin(5.5, 80, 5.5, 5.5))
p=NULL
w=c(8,17)
for(i in 1:2){
    dat=data.frame(pat=as.numeric(cli_sy[,w[i]]),Mye_5=gsva_matrix[1,])
    a=cor.test(dat$pat,dat$Mye_5,method='spearman')$p.value
    p=c(p,a)
}
###E-MTAB-8322    GSE243917   GSE134420
scRNA=readRDS(file = "/storage/data/dd33/arthritis/qc/E-MTAB-8322.rds")
library(AUCell) 
library(clusterProfiler)
cells_rankings <- AUCell_buildRankings(scRNA@assays$RNA@data) 
cells_AUC <- AUCell_calcAUC(gen, cells_rankings, aucMaxRank=nrow(cells_rankings)*0.1)
#cells_AUC <- AUCell_calcAUC(path2, cells_rankings, aucMaxRank=nrow(cells_rankings)*0.1)
scRNA<- AddMetaData(object = scRNA, metadata = getAUC(cells_AUC)[1,],col.name = 'Mye_5')