#processing
library(Seurat)
library(DoubletFinder)
library(magrittr)
library(lisi)
res=list()
dat_inf=read.table('/storage/data/dd33/arthritis/dat_inf.txt',sep='\t',header=T)
for(n in 1:nrow(dat_inf)){
    setwd(paste('/storage/data/dd33/arthritis/',dat_inf[n,1],sep=''))
    direc=list.files()
    samples_name = direc
    scRNAlist1 <- list()
    for(i in 1:length(direc)){
        counts <- Read10X(data.dir = direc[i])
        scRNAlist1[[i]] <- CreateSeuratObject(counts[[1]], project=samples_name[i], min.cells = 3)
        scRNAlist1[[i]] <- RenameCells(scRNAlist1[[i]], add.cell.id = samples_name[i])   
        if(T){    
            scRNAlist1[[i]][["percent.mt"]] <- PercentageFeatureSet(scRNAlist1[[i]], pattern = "^MT-") 
        }
    }
    names(scRNAlist1)=samples_name
    for(i in 1:length(direc)){
        scRNAlist1[[i]]=subset(scRNAlist1[[i]],subset =nFeature_RNA>as.numeric(dat_inf[n,2])&nFeature_RNA<as.numeric(dat_inf[n,3])&nCount_RNA>as.numeric(dat_inf[n,4])&nCount_RNA<as.numeric(dat_inf[n,5])&percent.mt<as.numeric(dat_inf[n,6]))
    }
    for(i in 1:length(direc)){
        scRNAlist1[[i]]=NormalizeData(scRNAlist1[[i]], normalization.method = "LogNormalize", scale.factor = 10000)
        scRNAlist1[[i]]=FindVariableFeatures(scRNAlist1[[i]], selection.method = "vst", nfeatures = 3000)
        scRNAlist1[[i]]=ScaleData(scRNAlist1[[i]])
        scRNAlist1[[i]] <- RunPCA(scRNAlist1[[i]], npcs = 50, verbose = FALSE)
        scRNAlist1[[i]] <- FindNeighbors(scRNAlist1[[i]], reduction = "pca", dims = 1:50)
        scRNAlist1[[i]] <- FindClusters(scRNAlist1[[i]], resolution = 0.5)
        scRNAlist1[[i]] <- RunUMAP(scRNAlist1[[i]], reduction = "pca", dims = 1:50)
        sweep.res.list_Combined <- paramSweep_v3(scRNAlist1[[i]], PCs = 1:50, sct = FALSE)
        sweep.stats_Combined <- summarizeSweep(sweep.res.list_Combined, GT = FALSE)
        bcmvn_Combined <- find.pK(sweep.stats_Combined)
        pK_bcmvn <- bcmvn_Combined$pK[which.max(bcmvn_Combined$BCmetric)] %>% as.character() %>% as.numeric()
        homotypic.prop <- modelHomotypic(scRNAlist1[[i]]@meta.data$seurat_clusters)          
        nExp_poi <- round(0.075*nrow(scRNAlist1[[i]]@meta.data))
        nExp_poi.adj <- round(nExp_poi*(1-homotypic.prop))
        scRNAlist1[[i]] <- doubletFinder_v3(scRNAlist1[[i]], PCs = 1:50, pN = 0.25, pK = pK_bcmvn,nExp = nExp_poi.adj, reuse.pANN =F, sct = F)
        scRNAlist1[[i]] <- scRNAlist1[[i]][,which(scRNAlist1[[i]]@meta.data[,grep('DF.classifications',colnames(scRNAlist1[[i]]@meta.data))]=='Singlet')]
        print(i)
    }
    if(length(direc)>1){
        scRNA <- merge(scRNAlist1[[1]], scRNAlist1[2:length(scRNAlist1)])
        scRNA=FindVariableFeatures(scRNA, selection.method = "vst", nfeatures = 3000)
        scRNA=ScaleData(scRNA)
        scRNA <- RunPCA(scRNA, npcs=50, verbose=FALSE)
        scRNA <- FindNeighbors(scRNA, dims = 1:20)
        scRNA <- FindClusters(scRNA, resolution = 0.5)
        scRNA <- RunUMAP(scRNA, reduction="pca", dims=1:20)
        umap_df1 <-scRNA@reductions$umap@cell.embeddings
        res1 <- compute_lisi(umap_df1, scRNA@meta.data, c('orig.ident'))
        scRNA <- RunHarmony(scRNA, group.by.vars="orig.ident", assay.use="PCA", max.iter.harmony = 20) 
        scRNA <- FindNeighbors(scRNA, reduction="harmony", dims = 1:20)
        scRNA <- FindClusters(scRNA, resolution = 0.5)
        scRNA <- RunUMAP(scRNA, reduction="harmony", dims=1:20)
        umap_df2 <-scRNA@reductions$umap@cell.embeddings
        res2 <- compute_lisi(umap_df2, scRNA@meta.data, c('orig.ident'))
        res[[n]]=data.frame(type=rep(c('merge','harmony'),c(nrow(res1),nrow(res2))),val=c(res1[,1],res2[,1]))
        names(res)[n]=dat_inf[n,1]
    }
    saveRDS(scRNA, file = paste('/storage/data/dd33/arthritis/qc/',dat_inf[n,1],'.rds',sep=''))
}
#GSE155527
counts_matrix <- read.table("/storage/data/dd33/arthritis/GSE155527/8Sample.NormalizedCounts.txt", header = TRUE, row.names = 1, stringsAsFactors = FALSE)
counts_matrix=counts_matrix[,grep('OA',colnames(counts_matrix))]
sc_data <- CreateSeuratObject(counts = counts_matrix, project = "SingleCellData")
sc_data=NormalizeData(sc_data, normalization.method = "LogNormalize", scale.factor = 10000)
sc_data=FindVariableFeatures(sc_data, selection.method = "vst", nfeatures = 3000)
sc_data=ScaleData(sc_data)
sc_data <- RunPCA(sc_data, npcs = 50, verbose = FALSE)
sc_data <- FindNeighbors(sc_data, reduction = "pca", dims = 1:20)
sc_data <- FindClusters(sc_data, resolution = 0.5)
sc_data <- RunUMAP(sc_data, reduction = "pca", dims = 1:20)
umap_df1 <-sc_data@reductions$umap@cell.embeddings
res1 <- compute_lisi(umap_df1, sc_data@meta.data, c('orig.ident'))
sc_data <- RunHarmony(sc_data, group.by.vars="orig.ident", assay.use="PCA", max.iter.harmony = 20) 
sc_data <- FindNeighbors(sc_data, reduction="harmony", dims = 1:20)
sc_data <- FindClusters(sc_data, resolution = 0.5)
sc_data <- RunUMAP(sc_data, reduction="harmony", dims=1:20)
umap_df2 <-sc_data@reductions$umap@cell.embeddings
res2 <- compute_lisi(umap_df2, sc_data@meta.data, c('orig.ident'))
saveRDS(sc_data, file = "/storage/data/dd33/arthritis/qc/GSE155527_synovium.rds")
#SCP469
setwd('/storage/data/dd33/arthritis')
direc='SCP469'
samples_name = direc
counts <- Read10X(data.dir = direc, gene.column=1)
scRNA <- CreateSeuratObject(counts, project=samples_name)
meta=read.table('SCP469_metaData.txt',sep='\t',header=T)
meta=meta[-1,]
meta=meta[c(which(meta[,3]=='oa'),which(meta[,3]=='ra')),]
whe=match(meta[,1],colnames(scRNA@assays$RNA))
scRNA$type=rep('other',ncol(scRNA@assays$RNA))
scRNA$type[whe]='D'
scRNA=subset(scRNA,subset=type=='D')
for(i in 1:ncol(meta)){
    scRNA <- AddMetaData(object = scRNA, metadata = meta[,i],col.name = colnames(meta)[i])
}
scRNA=NormalizeData(scRNA, normalization.method = "LogNormalize", scale.factor = 10000)
scRNA=FindVariableFeatures(scRNA, selection.method = "vst", nfeatures = 3000)
scRNA=ScaleData(scRNA)
scRNA <- RunPCA(scRNA, npcs=50, verbose=FALSE)
scRNA <- FindNeighbors(scRNA, dims = 1:20)
scRNA <- FindClusters(scRNA, resolution = 0.5)
scRNA <- RunUMAP(scRNA, reduction="pca", dims=1:20)
umap_df1 <-scRNA@reductions$umap@cell.embeddings
res1 <- compute_lisi(umap_df1, sc_data@meta.data, c('sampleID'))
scRNA <- RunHarmony(scRNA, group.by.vars="sampleID", assay.use="PCA", max.iter.harmony = 20) 
scRNA <- FindNeighbors(scRNA, reduction="harmony", dims = 1:20)
scRNA <- FindClusters(scRNA, resolution = 0.5)
scRNA <- RunUMAP(scRNA, reduction="harmony", dims=1:20)
umap_df2 <-sc_data@reductions$umap@cell.embeddings
res2 <- compute_lisi(umap_df2, sc_data@meta.data, c('sampleID'))
saveRDS(scRNA, file = "/storage/data/dd33/arthritis/qc/SCP469_synovium.rds")
#GSE159117
library(hdf5r)
dat=Read10X_h5('/storage/data/dd33/arthritis/GSM4819747_RA_filtered_feature_bc_matrix.h5')
dat=CreateSeuratObject(counts = dat, project = 'GSE159117')
dat=NormalizeData(dat, normalization.method = "LogNormalize", scale.factor = 10000)
dat=FindVariableFeatures(dat, selection.method = "vst", nfeatures = 3000)
dat=ScaleData(dat)
dat <- RunPCA(dat, npcs=50, verbose=FALSE)
dat <- FindNeighbors(dat, dims = 1:20)
dat <- FindClusters(dat, resolution = 0.5)
dat <- RunUMAP(dat, reduction="pca", dims=1:20)
saveRDS(dat, file = "/storage/data/dd33/arthritis/qc/GSE159117_PBMC.rds")
#GSE207633
library(hdf5r)
setwd('/storage/data/dd33/arthritis/GSE207633')
fil=fil1=list.files()
for(i in 1:length(fil)){
  fil1[i]=paste(strsplit(fil[i],split='_')[[1]][1:2],collapse='_')
}
scRNAlist=list()
for(i in 1:length(fil)){
  a=Read10X_h5(fil[i])
  scRNAlist[[i]]=CreateSeuratObject(counts = a, project = fil1[i], min.cells = 3)
  scRNAlist[[i]][["percent.mt"]] <- PercentageFeatureSet(scRNAlist[[i]], pattern = "^MT-") 
  scRNAlist[[i]]=subset(scRNAlist[[i]],subset = nFeature_RNA > 200&nFeature_RNA<6000&nCount_RNA <25000& percent.mt <20)
  scRNAlist[[i]]=NormalizeData(scRNAlist[[i]], normalization.method = "LogNormalize", scale.factor = 10000)
  scRNAlist[[i]]=FindVariableFeatures(scRNAlist[[i]], selection.method = "vst", nfeatures = 3000)
  scRNAlist[[i]]=ScaleData(scRNAlist[[i]])
  scRNAlist[[i]] <- RunPCA(scRNAlist[[i]], npcs = 50, verbose = FALSE)
  scRNAlist[[i]] <- FindNeighbors(scRNAlist[[i]], reduction = "pca", dims = 1:50)
  scRNAlist[[i]] <- FindClusters(scRNAlist[[i]], resolution = 0.5)
  scRNAlist[[i]] <- RunUMAP(scRNAlist[[i]], reduction = "pca", dims = 1:50)
  sweep.res.list_Combined <- paramSweep_v3(scRNAlist[[i]], PCs = 1:50, sct = FALSE)
  sweep.stats_Combined <- summarizeSweep(sweep.res.list_Combined, GT = FALSE)
  bcmvn_Combined <- find.pK(sweep.stats_Combined)
  pK_bcmvn <- bcmvn_Combined$pK[which.max(bcmvn_Combined$BCmetric)] %>% as.character() %>% as.numeric()
  homotypic.prop <- modelHomotypic(scRNAlist[[i]]@meta.data$seurat_clusters)
  nExp_poi <- round(0.075*nrow(scRNAlist[[i]]@meta.data))
  nExp_poi.adj <- round(nExp_poi*(1-homotypic.prop))
  scRNAlist[[i]] <- doubletFinder_v3(scRNAlist[[i]], PCs = 1:50, pN = 0.25, pK = pK_bcmvn,nExp = nExp_poi.adj, reuse.pANN =F, sct = F)
  scRNAlist[[i]] <- scRNAlist[[i]][,which(scRNAlist[[i]]@meta.data[,grep('DF.classifications',colnames(scRNAlist[[i]]@meta.data))]=='Singlet')]
  print(i)
}
scRNA <- merge(scRNAlist[[1]], scRNAlist[2:length(scRNAlist)])
scRNA=FindVariableFeatures(scRNA, selection.method = "vst", nfeatures = 3000)
scRNA=ScaleData(scRNA)
scRNA <- RunPCA(scRNA, npcs=50, verbose=FALSE)
scRNA <- FindNeighbors(scRNA, dims = 1:20)
scRNA <- FindClusters(scRNA, resolution = 0.5)
scRNA <- RunUMAP(scRNA, reduction="pca", dims=1:20)
umap_df1 <-scRNA@reductions$umap@cell.embeddings
res1 <- compute_lisi(umap_df1, sc_data@meta.data, c('orig.ident'))
scRNA <- RunHarmony(scRNA, group.by.vars="orig.ident", assay.use="PCA", max.iter.harmony = 20) 
scRNA <- FindNeighbors(scRNA, reduction="harmony", dims = 1:20)
scRNA <- FindClusters(scRNA, resolution = 0.5)
scRNA <- RunUMAP(scRNA, reduction="harmony", dims=1:20)
umap_df2 <-sc_data@reductions$umap@cell.embeddings
res2 <- compute_lisi(umap_df2, sc_data@meta.data, c('orig.ident'))
saveRDS(scRNA, file = "/storage/data/dd33/arthritis/qc/GSE207633_PBMC.rds")
####
#merge PB
setwd('/storage/data/dd33/arthritis/qc')
fils=list.files()
fils=fils[grep('_',fils)]
fil1=fils[grep('_PB',fils)]#PB
scRNAlist=list()
for(i in 1:length(fil1)){
scRNAlist[[i]]=readRDS(file = fil1[i])
scRNAlist[[i]]$dataset=strsplit(fil1[i],split = '.rd')[[1]][1]
print(fil1[i])
}
interge=intersect(rownames(scRNAlist[[1]]@assays$RNA@data),rownames(scRNAlist[[2]]@assays$RNA@data))
for(i in 3:length(scRNAlist)){
  interge=intersect(interge,rownames(scRNAlist[[i]]@assays$RNA@data))
}
for(i in 1:length(scRNAlist)){
  scRNAlist[[i]]@assays$RNA@data=scRNAlist[[i]]@assays$RNA@data[interge, ]
  scRNAlist[[i]]@assays$RNA@counts=scRNAlist[[i]]@assays$RNA@counts[interge, ]
  print(i)
}
scRNA <- merge(scRNAlist[[1]], scRNAlist[2:length(scRNAlist)])
scRNA=FindVariableFeatures(scRNA, selection.method = "vst", nfeatures = 3000)
scRNA=ScaleData(scRNA)
scRNA <- RunPCA(scRNA, npcs=50, verbose=FALSE)
scRNA <- FindNeighbors(scRNA, dims = 1:20)
scRNA <- FindClusters(scRNA, resolution = 0.5)
scRNA <- RunUMAP(scRNA, reduction="pca", dims=1:20)
scRNA <- RunHarmony(scRNA, group.by.vars="dataset", assay.use="PCA", max.iter.harmony = 20) 
scRNA <- FindNeighbors(scRNA, reduction="harmony", dims = 1:20)
scRNA <- FindClusters(scRNA, resolution = 0.5)
scRNA <- RunUMAP(scRNA, reduction="harmony", dims=1:20)
saveRDS(scRNA, file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/PB_harmony.rds")
###synovium
setwd('/storage/data/dd33/arthritis/qc')
fils=list.files()
fils=fils[grep('_',fils)]
fils=fils[grep('synoviu',fils)]
scRNAlist=list()
for(i in 1:length(fils)){
  scRNAlist[[i]]=readRDS(file = fils[i])
  scRNAlist[[i]]$dataset=strsplit(fils[i],split = '.rd')[[1]][1]
  print(fils[i])
}
names(scRNAlist)=fils
interge=intersect(rownames(scRNAlist[[1]]@assays$RNA@data),rownames(scRNAlist[[2]]@assays$RNA@data))
for(i in 3:length(scRNAlist)){
  interge=intersect(interge,rownames(scRNAlist[[i]]@assays$RNA@data))
}
for(i in 1:length(scRNAlist)){
  scRNAlist[[i]]@assays$RNA@data=scRNAlist[[i]]@assays$RNA@data[interge, ]
  scRNAlist[[i]]@assays$RNA@counts=scRNAlist[[i]]@assays$RNA@counts[interge, ]
  print(i)
}
scRNA <- merge(scRNAlist[[1]], scRNAlist[2:length(scRNAlist)])
scRNA=FindVariableFeatures(scRNA, selection.method = "vst", nfeatures = 3000)
scRNA=ScaleData(scRNA)
scRNA <- RunPCA(scRNA, npcs=50, verbose=FALSE)
scRNA <- FindNeighbors(scRNA, dims = 1:20)
scRNA <- FindClusters(scRNA, resolution = 0.5)
scRNA <- RunUMAP(scRNA, reduction="pca", dims=1:20)
scRNA <- RunHarmony(scRNA, group.by.vars="dataset", assay.use="PCA", max.iter.harmony = 20) 
scRNA <- FindNeighbors(scRNA, reduction="harmony", dims = 1:20)
scRNA <- FindClusters(scRNA, resolution = 0.5)
scRNA <- RunUMAP(scRNA, reduction="harmony", dims=1:20)
saveRDS(scRNA, file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Synovium_harmony1.rds")
#annotation PB
scRNA=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/PB_harmony.rds")
library(clustree)
scRNA<- FindClusters(object =scRNA,resolution = c(seq(0,1,.1)))
clustree(scRNA@meta.data, prefix = "RNA_snn_res.")
mar_T=c('CD4','CD8A','IL7R','CCR5','CD69','CD27','PTPRC','CCL5','CXCR4','CD3D')
mar_NK=c('NCAM1','FCGR3A')
mar_B=c('CD19','IGKC','IGHG3','IGHG1','CD79A','CD79B')
mar_Mye=c('CD163','CD14','ITGAX','CD86','ITGAM','FCGR1A')
mar_Stro=c('PDPN','THY1','PDGFRA','EGFR','MMP3','PLA2G2A','DCN','COL3A1','PRG4')
mar_Endo=c('CD34','PECAM1','MCAM','SELE','TM4SF1','VWF','ACKR1','FLT1')
DotPlot(scRNA, features =c(mar_T,mar_NK,mar_B,mar_Mye,mar_Stro,mar_Endo),cols = c('grey','#104e8b'), dot.scale = 8,col.min = 0,group.by = 'RNA_snn_res.0.1') +RotatedAxis()
a=as.character(scRNA$RNA_snn_res.0.1)
w1=which(a%in%c('0','1','4','6'))
w2=which(a%in%c('5','7','8','9'))
a[w1]='T/NK'
a[which(a=='3')]='B'
a[which(a=='2')]='Myeloid'
a[w2]='Other'
scRNA$cluster=a
a=scRNA$dataset
cli=as.matrix(read.table('/storage/data/dd33/arthritis/total_clu/Myeloid3/PB_sam.txt',sep='\t',header=T))
a1=a2=a3=rep(NA,length(a))
for(i in 1:nrow(cli)){
  w1=which(a==cli[i,1])
  a1[w1]=cli[i,2]#disease
  a2[w1]=as.numeric(cli[i,3])#age
  a3[w1]=cli[i,4]#gender
}
scRNA$disease=a1
scRNA$age=a2
scRNA$gender=a3
saveRDS(scRNA, file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/PB_harmony.rds")
deg=list()
uni=unique(scRNA$cluster)
for(i in 1:length(uni)){
  deg[[i]]=FindMarkers(scRNA,ident.1=uni[i],only.pos = T,logfc.threshold = 0.1,group.by = 'cluster')
  print(i)
}
names(deg)=uni
save(deg,file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/PB_clu4_deg_0.1.RData")
#annotation syno
scRNA1=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Synovium_harmony1.rds")
library(clustree)
scRNA1<- FindClusters(object =scRNA1,resolution = c(seq(0,1,.1)))
clustree(scRNA1@meta.data, prefix = "RNA_snn_res.")
mar_T=c('CD4','CD8A','IL7R','CCR5','CD69','CD27','PTPRC','CCL5','CXCR4','CD3D')
mar_NK=c('NCAM1','FCGR3A')
mar_B=c('CD19','IGKC','IGHG3','IGHG1','CD79A','CD79B')
mar_Mye=c('CD163','CD14','ITGAX','CD86','ITGAM','FCGR1A')
mar_Stro=c('PDPN','THY1','PDGFRA','EGFR','MMP3','PLA2G2A','DCN','COL3A1','PRG4')
mar_Endo=c('CD34','PECAM1','MCAM','SELE','TM4SF1','VWF','ACKR1','FLT1')
DotPlot(scRNA1, features =c(mar_T,mar_NK,mar_B,mar_Mye,mar_Stro,mar_Endo),cols = c('grey','#104e8b'), dot.scale = 8,col.min = 0,group.by = 'RNA_snn_res.0.1') +RotatedAxis()
a=as.character(scRNA1$RNA_snn_res.0.1)
w1=which(a%in%c('3','5','10','12'))
w2=which(a%in%c('1','14'))
w3=which(a%in%c('4','8'))
w4=which(a%in%c('0','2','9'))
w5=which(a%in%c('6','11','13','15'))
a[w1]='T/NK'
a[w2]='Myeloid'
a[w3]='Endothelial'
a[w4]='Stromal'
a[w5]='Other'
a[which(a=='7')]='B'
scRNA1$cluster=a
a=scRNA1$dataset
cli=as.matrix(read.table('/storage/data/dd33/arthritis/total_clu/Myeloid3/Synovium_sam.txt',sep='\t',header=T))
a1=a2=a3=rep(NA,length(a))
for(i in 1:nrow(cli)){
  w1=which(a==cli[i,1])
  a1[w1]=cli[i,2]#disease
  a2[w1]=as.numeric(cli[i,3])#age
  a3[w1]=cli[i,4]#gender
}
scRNA1$disease=a1
scRNA1$age=a2
scRNA1$gender=a3
saveRDS(scRNA1, file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Synovium_harmony1.rds")
deg=list()
uni=unique(scRNA1$cluster)
for(i in 1:length(uni)){
  deg[[i]]=FindMarkers(scRNA1,ident.1=uni[i],only.pos = T,logfc.threshold = 0.1,group.by = 'cluster')
  print(i)
}
names(deg)=uni
save(deg,file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Syn_clu6_deg_0.1.RData")