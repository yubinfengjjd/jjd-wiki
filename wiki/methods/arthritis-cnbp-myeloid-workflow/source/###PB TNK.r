###PB T/NK
library(Seurat)
scRNA=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/PB_harmony.rds")
T_NK=subset(scRNA,subset=cluster=='T/NK')#PB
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
saveRDS(T_NK, file = "/storage/data/dd33/arthritis/total_clu/T/PB/T_NK_harmony.rds")
library(clustree)
clustree(T_NK@meta.data, prefix = "RNA_snn_res.")
suppressMessages(library(ROGUE))
suppressMessages(library(tidyverse))
num=matrix(NA,1,10)
colnames(num)=colnames(T_NK@meta.data)[grep('RNA_snn_res',colnames(T_NK@meta.data))][-2]
for(i in 1:ncol(num)){
  rog1=rogue(T_NK@assays$RNA@data,labels=T_NK@meta.data[,match(colnames(num)[i],colnames(T_NK@meta.data))],samples=T_NK$dataset,platform="UMI",span=0.6)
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
plot(c(0,colnames(num)[order(colnames(num))]),c(0,num[order(colnames(num))]),type="b",xlab="resolution",ylab="Dataset number (ROGUE<0.9)",col="blue")#328,555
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
T_NK_deg1=list()
uni=sort(unique(T_NK$RNA_snn_res.0.1))
for(i in 1:length(uni)){
  T_NK_deg1[[i]]=FindMarkers(T_NK,ident.1=uni[i],only.pos = T,logfc.threshold = 0.1,group.by = 'RNA_snn_res.0.1')
  print(i)
}
names(T_NK_deg1)=uni
save(T_NK_deg1,file = "/storage/data/dd33/arthritis/total_clu/T/PB/T_res_0.1_0.1.RData")
#NK
NK1=subset(T_NK,subset=RNA_snn_res.0.1=='3')#PB
NK1=FindVariableFeatures(NK1, selection.method = "vst", nfeatures = 3000)
NK1=ScaleData(NK1)
NK1 <- RunPCA(NK1, npcs=50, verbose=FALSE)
NK1 <- FindNeighbors(NK1, dims = 1:20)
NK1<- FindClusters(object =NK1,resolution = 0.1)
NK1 <- RunUMAP(NK1, reduction="pca", dims=1:20)
NK1 <- RunHarmony(NK1, group.by.vars="dataset", assay.use="PCA", max.iter.harmony = 20) 
NK1 <- FindNeighbors(NK1, reduction="harmony", dims = 1:20)
NK1 <- FindClusters(NK1, resolution = 0.2)
NK1 <- RunUMAP(NK1, reduction="harmony", dims=1:20)
DotPlot(NK1,features=c('NCAM1','FCGR3A'),cols=c("#f0f9ff","#6c8cc3"),col.min=0)+ RotatedAxis()
a=as.character(NK1$RNA_snn_res.0.2)
a[which(a%in%c('3'))]='CD56+CD16-'
a[which(a%in%c('0','1','2','5','6'))]='CD56-CD16+'
a[which(a%in%'4')]='CD56-CD16-'
NK1$cluster1=a
save(NK1,file = "/storage/data/dd33/arthritis/total_clu/T/PB/NK.RData")