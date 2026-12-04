#synovial T/NK
scRNA=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Synovium_harmony1.rds")
T_NK=subset(scRNA,subset=cluster=='T/NK')
T_NK=FindVariableFeatures(T_NK, selection.method = "vst", nfeatures = 3000)
T_NK=ScaleData(T_NK)
T_NK <- RunPCA(T_NK, npcs=50, verbose=FALSE)
T_NK <- FindNeighbors(T_NK, dims = 1:20)
T_NK<- FindClusters(object =T_NK,resolution = 0.1)
T_NK <- RunUMAP(T_NK, reduction="pca", dims=1:20)
library(harmony)
T_NK <- RunHarmony(T_NK, group.by.vars="dataset", assay.use="PCA", max.iter.harmony = 20) 
T_NK <- FindNeighbors(T_NK, reduction="harmony", dims = 1:20)
T_NK <- FindClusters(T_NK, resolution = 0.1)
T_NK <- RunUMAP(T_NK, reduction="harmony", dims=1:20)
T_NK<- FindClusters(object =T_NK,resolution = c(seq(0,1,.1)))
saveRDS(T_NK, file = "/storage/data/dd33/arthritis/total_clu/T/Synovium/T_NK_harmony.rds")
library(clustree)
clustree(T_NK@meta.data, prefix = "RNA_snn_res.")#768,1245
suppressMessages(library(ROGUE))
suppressMessages(library(tidyverse))
rog1=rogue(T_NK@assays$RNA@data,labels=T_NK@meta.data[,match('RNA_snn_res.0.1',colnames(T_NK@meta.data))],samples=T_NK$dataset,platform="UMI",span=0.6)
rogue.boxplot(rog1)
#R(o/e)
sta1=matrix(NA,length(unique(T_NK$disease)),length(unique(T_NK@meta.data[,match('RNA_snn_res.0.1',colnames(T_NK@meta.data))])))
rownames(sta1)=unique(T_NK$disease)
colnames(sta1)=unique(T_NK@meta.data[,match('RNA_snn_res.0.1',colnames(T_NK@meta.data))])
for(i in 1:ncol(sta1)){
  for(j in 1:nrow(sta1)){
    sta1[j,i]=length(which(T_NK$disease[which(T_NK@meta.data[,match('RNA_snn_res.0.1',colnames(T_NK@meta.data))]==colnames(sta1)[i])]==rownames(sta1)[j]))
  }
}
sta1_chisq=chisq.test(sta1)#p-value < 2.2e-16
R.oe=(sta1_chisq$observed)/(sta1_chisq$expected)
#deg
T_NK_deg2=list()
uni=sort(unique(T_NK$RNA_snn_res.0.1))
for(i in 1:length(uni)){
  T_NK_deg2[[i]]=FindMarkers(T_NK,ident.1=uni[i],only.pos = T,logfc.threshold = 0.1,group.by = 'RNA_snn_res.0.1')
  print(i)
}
names(T_NK_deg2)=uni
save(T_NK_deg2,file = "/storage/data/dd33/arthritis/total_clu/T/Synovium/T_res_0.1_0.1.RData")
#AUCell
pat=read.table('/storage/data/dd33/arthritis/total_clu/T/Synovium/signature.txt',sep='\t',header=T)
pat1=list()
for(i in 1:ncol(pat)){
  pat1[[i]]=setdiff(pat[,i],'')
  names(pat1)[i]=colnames(pat)[i]
}
library(AUCell) 
library(clusterProfiler)
cells_rankings <- AUCell_buildRankings(T_NK@assays$RNA@data) 
cells_AUC <- AUCell_calcAUC(pat1, cells_rankings, aucMaxRank=nrow(cells_rankings)*0.1)
for(i in 1:nrow(cells_AUC)){
  T_NK<- AddMetaData(object = T_NK, metadata = getAUC(cells_AUC)[i,],col.name = rownames(cells_AUC)[i])
}
#NK
NK2_a=subset(T_NK,subset=RNA_snn_res.0.1=='4')#synovium
NK2_a=FindVariableFeatures(NK2_a, selection.method = "vst", nfeatures = 3000)
NK2_a=ScaleData(NK2_a)
NK2_a <- RunPCA(NK2_a, npcs=50, verbose=FALSE)
NK2_a <- FindNeighbors(NK2_a, dims = 1:20)
NK2_a<- FindClusters(object =NK2_a,resolution = 0.1)
NK2_a <- RunUMAP(NK2_a, reduction="pca", dims=1:20)
NK2_a <- RunHarmony(NK2_a, group.by.vars="dataset", assay.use="PCA", max.iter.harmony = 20) 
NK2_a <- FindNeighbors(NK2_a, reduction="harmony", dims = 1:20)
NK2_a <- FindClusters(NK2_a, resolution = 0.2)
NK2_a <- RunUMAP(NK2_a, reduction="harmony", dims=1:20)
VlnPlot(NK2_a, features = c('NCAM1','FCGR3A'), group.by = "RNA_snn_res.0.2",pt.size = 0, combine = FALSE)
a=as.character(NK2_a$RNA_snn_res.0.2)
a[which(a%in%c('1','3'))]='CD56+CD16-'
a[which(a%in%c('0','2'))]='CD56-CD16+'
a[which(a%in%'4')]='CD56-CD16-'
NK2_a$cluster1=a
saveRDS(NK2_a, file = "/storage/data/dd33/arthritis/total_clu/T/Synovium/NK.rds")
#cellchat
library(Seurat)
scRNA=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Synovium_harmony1.rds")
Mye=readRDS(file = "/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_harmony.rds")
T_NK=readRDS(file = "/storage/data/dd33/arthritis/total_clu/T/Synovium/T_NK_harmony.rds")
NK=readRDS(file = "/storage/data/dd33/arthritis/total_clu/T/Synovium/NK.rds")
nam1=match(c(names(T_NK$RNA_snn_res.0.1),names(Mye$RNA_snn_res.0.2)),names(scRNA$cluster))
a=scRNA$cluster
a[nam1]=c(paste('T/NK',T_NK$RNA_snn_res.0.1,sep='_'),paste('Mye',Mye$RNA_snn_res.0.2,sep='_'))
scRNA$cluster1=a
a[match(names(NK$cluster1),names(scRNA$cluster1))]=NK$cluster1
scRNA$cluster1=a
two=scRNA[,scRNA$cluster%in%c("T/NK","Myeloid")]
cel=names(table(two$cluster1))[-which(table(two$cluster1)<500)]
two=two[,which(two$cluster1%in%cel)]
data.input  <- two@assays$RNA@data
meta = data.frame(samples=two$orig.ident,dataset=two$dataset,disease=two$disease,labels=two$cluster1, row.names = names(two$cluster)) # create a dataframe consisting of the cell labels
cellchat <- createCellChat(object = data.input, meta = meta, group.by = "labels")
cellchat <- addMeta(cellchat, meta = meta)
cellchat <- setIdent(cellchat, ident.use = "labels") # set "labels" as default cell identity
levels(cellchat@idents) # show factor levels of the cell labels
groupSize <- as.numeric(table(cellchat@idents)) # number of cells in each cell group
CellChatDB <- CellChatDB.human # use CellChatDB.mouse if running on mouse data
showDatabaseCategory(CellChatDB)
dplyr::glimpse(CellChatDB$interaction)
CellChatDB.use <- CellChatDB
cellchat@DB <- CellChatDB.use
cellchat <- subsetData(cellchat) # This step is necessary even if using the whole database
future::plan("multisession", workers = 4) # do parallel
cellchat <- identifyOverExpressedGenes(cellchat)
cellchat <- identifyOverExpressedInteractions(cellchat)
options(future.globals.maxSize = 2 * 1024^3)
cellchat <- computeCommunProb(cellchat, type = "triMean")
cellchat <- filterCommunication(cellchat, min.cells = 10)
cellchat <- computeCommunProbPathway(cellchat)
cellchat <- aggregateNet(cellchat)
groupSize <- as.numeric(table(cellchat@idents))
par(mfrow = c(1,2), xpd=TRUE)
netVisual_circle(cellchat@net$count, vertex.weight = groupSize, weight.scale = T, label.edge= F, title.name = "Number of interactions")
netVisual_circle(cellchat@net$weight, vertex.weight = groupSize, weight.scale = T, label.edge= F, title.name = "Interaction weights/strength")
cellchat@netP$pathways#36
i=1
par(mfrow=c(1,1))
pathways.show <- cellchat@netP$pathways[i]
netVisual_aggregate(cellchat, signaling = pathways.show, layout = "circle")
print(i)
i=i+1#
cellchat <- netAnalysis_computeCentrality(cellchat, slot.name = "netP") # the slot 'netP' means the inferred intercellular comm
netAnalysis_signalingRole_scatter(cellchat, signaling = c("CD86"))#322,421
netVisual_bubble(cellchat, sources.use =c(1:2), targets.use = c(3:11), remove.isolate = FALSE)#647,604
netVisual_bubble(cellchat, sources.use =c(3:11), targets.use = c(1:2), remove.isolate = FALSE)
netVisual_bubble(cellchat, sources.use =8, targets.use = c(1:2,12:15), remove.isolate = FALSE)#800,383
netVisual_bubble(cellchat, sources.use =c(1:2,12:15), targets.use = 8, remove.isolate = FALSE)
save(cellchat,file = "/storage/data/dd33/arthritis/total_clu/T/Synovium/cellchat1/T_NK_Mye_500_cellchat.RData")
#bulk
load("F:/test/OA/arthritis scRNA/total_clu/T/Synovium/NK/NK_deg_0.1.RData")#NK_deg
load('F:/test/OA/arthritis scRNA/total_clu/Myeloid3/synovium/Syn_clu6_deg_0.1.Rdata')#deg
gen=setdiff(rownames(NK_deg[[2]])[which(NK_deg[[2]][,1]<0.05)],unique(c(rownames(deg[[2]])[which(deg[[2]][,1]<0.05)],
rownames(deg[[3]])[which(deg[[3]][,1]<0.05)],rownames(deg[[4]])[which(deg[[4]][,1]<0.05)],rownames(deg[[5]])[which(deg[[5]][,1]<0.05)],
rownames(deg[[6]])[which(deg[[6]][,1]<0.05)])))
gen=list(gen=gen)
library(GSVA)
library(ggplot2)
library(ggpubr)
exp=read.table('F:/test/OA/bulk/GSE89408_series_matrix.txt/tpm.txt',sep='\t',header=T)
cli=as.matrix(read.table('F:/test/OA/bulk/GSE89408_series_matrix.txt/cli.txt',sep='\t',header=T))
gsva_matrix<- gsva(as.matrix(exp), gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
sa1=colnames(exp)[grep('normal',colnames(exp))]
sa2=colnames(exp)[grep('OA_',colnames(exp))]
sa3=colnames(exp)[grep('RA_',colnames(exp))]
dat=data.frame(cluster=c(rep('Healthy',length(sa1)),rep('OA',length(sa2)),rep('RA',length(sa3))),Mye_5=gsva_matrix[1,match(c(sa1,sa2,sa3),colnames(gsva_matrix))])
exp=read.table('F:/test/OA/bulk/GSE225731_series_matrix.txt/tpm.txt',sep='\t',header=T)
cli=as.matrix(read.table('F:/test/OA/bulk/GSE225731_series_matrix.txt/cli.txt',sep='\t',header=T))
gsva_matrix<- gsva(as.matrix(exp), gen,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)