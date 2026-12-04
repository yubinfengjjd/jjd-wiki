###Cell2location
#R
scRNA=readRDS(file = "/storage/data/dd33/arthritis/total_clu/Myeloid3/Synovium_harmony1.rds")
Mye=readRDS(file = "/storage/data/dd33/arthritis/total_clu/synovium/Myeloid/Mye_harmony.rds")#synovium
T_NK=readRDS(file = "/storage/data/dd33/arthritis/total_clu/T/Synovium/T_NK_harmony.rds")#synovium
NK=readRDS(file = "/storage/data/dd33/arthritis/total_clu/T/Synovium/NK.rds")
nam1=match(c(names(T_NK$RNA_snn_res.0.1),names(Mye$RNA_snn_res.0.2)),names(scRNA$cluster))
a=scRNA$cluster
a[nam1]=c(paste('T/NK',T_NK$RNA_snn_res.0.1,sep='_'),paste('Mye',Mye$RNA_snn_res.0.2,sep='_'))
scRNA$cluster1=a
a[match(names(NK$cluster1),names(scRNA$cluster1))]=NK$cluster1
scRNA$cluster1=a
library(Seurat)
expr_matrix <- GetAssayData(scRNA, assay = "RNA", slot = "counts")
sparse_matrix <- as(expr_matrix, "dgCMatrix")
Matrix::writeMM(sparse_matrix, file = "/storage/data/dd33/arthritis/total_clu/ST/SDY2213/scRNA/matrix.mtx")
library(org.Hs.eg.db)
library("clusterProfiler")
gene.df <- bitr(rownames(sparse_matrix), fromType = "SYMBOL",toType = "ENSEMBL",OrgDb = org.Hs.eg.db)
head(gene.df)
dat1=matrix(NA,nrow(sparse_matrix),2)
dat1[,1]=rownames(sparse_matrix)
for(i in 1:nrow(dat1)){
  a=na.omit(which(gene.df[,1]==dat1[i,1]))
  if(length(a)==1){
    dat1[i,2]=gene.df[a,2]
  }
  print(i)
}
write.table(data.frame(Barcode = colnames(sparse_matrix)),
            file = "/storage/data/dd33/arthritis/total_clu/ST/SDY2213/scRNA/barcodes.tsv",
            sep = "\t", row.names = FALSE, col.names = FALSE, quote = FALSE)
colnames(dat1)=c('Symbol','ENSEMBL')
write.table(dat1,'/storage/data/dd33/arthritis/total_clu/ST/SDY2213/var.txt',sep='\t',row.names = F,col.names = T,quote = F)
a=cbind(rownames(scRNA@meta.data),scRNA@meta.data)
colnames(a)[1]='barcodes'
a$cluster1=gsub('T/NK','T',a$cluster1)
write.table(a,'/storage/data/dd33/arthritis/total_clu/ST/SDY2213/obs.txt',sep='\t',row.names = F,col.names = T,quote = F)
w=which(is.na(dat1[,2])==TRUE)
Matrix::writeMM(sparse_matrix[-w,], file = "/storage/data/dd33/arthritis/total_clu/ST/SDY2213/scRNA/matrix.mtx")
write.table(dat1[-w,],'/storage/data/dd33/arthritis/total_clu/ST/SDY2213/var.txt',sep='\t',row.names = F,col.names = T,quote = F)
write.table(data.frame(ID=dat1[-w,2],Gene = rownames(sparse_matrix)[-w],Type='Gene Expression'),
            file = "/storage/data/dd33/arthritis/total_clu/ST/SDY2213/scRNA/features.tsv",
            sep = "\t", row.names = FALSE, col.names = FALSE, quote = FALSE)
#linux
cd /storage/data/dd33/arthritis/total_clu/ST/SDY2213
#python
import scanpy as sc
import os
import pandas as pd
os.getcwd()
sp_data_folder = '/storage/data/dd33/arthritis/total_clu/ST/SDY2213'
adata = sc.read_10x_mtx(
    os.path.join(sp_data_folder, 'scRNA'), 
    var_names='gene_symbols',
    cache=True
)
import pandas as pd
import anndata as ad
import scanpy as sc
adata = sc.read_h5ad('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/cache/sc.h5ad')
obs_df = pd.read_csv('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/var.txt', sep='\t', index_col=0)  
var_df = pd.read_csv('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/obs.txt', sep='\t', index_col=0)  
adata.obs = obs_df
adata.var = var_df
print(adata.obs['ENSEMBL'])
import numpy as np
print(np.min(adata.X))
adata.var['cluster1'].unique()
adata.write('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/sc.h5ad')

cd /storage/data/dd33/arthritis/total_clu/ST/SDY2213/RA6B #RA3A RA3B RA6A GSM7146857 GSM7146858
python
import scanpy as sc
import os
import pandas as pd
os.getcwd()
sp_data_folder = '/storage/data/dd33/arthritis/ST/SDY2213/RA6B'
adata = sc.read_10x_mtx(
    os.path.join(sp_data_folder, 'filtered_feature_bc_matrix'), 
    var_names='gene_symbols',
    cache=True
)
spatial_coords = pd.read_csv(os.path.join(sp_data_folder, 'spatial/tissue_positions_list.csv'),header=None)
spatial_coords.columns = ['barcode', 'col1', 'col2', 'col3', 'x', 'y']
adata.obsm['spatial'] = spatial_coords[['x', 'y']].values
from matplotlib import image
img = image.imread(os.path.join(sp_data_folder, 'spatial/tissue_hires_image.png'))
adata.uns['spatial'] = {'image': img}
adata.write('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/RA6B/filtered_feature_bc_matrix.h5ad')

conda activate cell2loc_env
python
import scanpy as sc
import numpy as np
import matplotlib.pyplot as plt
import matplotlib as mpl
import cell2location
from matplotlib import rcParams
rcParams['pdf.fonttype'] = 42 
sp_data_folder = '/storage/data/dd33/arthritis/total_clu/ST/SDY2213/RA6B/'
adata_vis = sc.read_h5ad('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/RA6B/filtered_feature_bc_matrix.h5ad')
adata_vis.obs['sample'] = list(adata_vis.uns['spatial'].keys())[0]
adata_vis.var['SYMBOL'] = adata_vis.var_names
adata_vis.var.set_index('gene_ids', drop=True, inplace=True)
adata_vis.var['MT_gene'] = [gene.startswith('MT-') for gene in adata_vis.var['SYMBOL']]
adata_vis.obsm['MT'] = adata_vis[:, adata_vis.var['MT_gene'].values].X.toarray()
adata_vis = adata_vis[:, ~adata_vis.var['MT_gene'].values]

import anndata
adata_ref = anndata.read_h5ad('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/sc.h5ad')
print(adata_ref)
print(np.min(adata_ref.X))
print(np.min(adata_vis.X))
adata_ref=adata_ref.T
print(adata_ref)

adata_ref.var['SYMBOL'] = adata_ref.var.index
adata_ref.var.set_index('ENSEMBL', drop=True, inplace=True)

from cell2location.utils.filtering import filter_genes
selected = filter_genes(adata_ref, cell_count_cutoff=5, cell_percentage_cutoff2=0.03, nonz_mean_cutoff=1.12)
adata_ref = adata_ref[:, selected].copy()
cell2location.models.RegressionModel.setup_anndata(adata=adata_ref,
                        batch_key='dataset',
                        labels_key='cluster1',
                        categorical_covariate_keys=['disease']
                       )
from cell2location.models import RegressionModel
mod = RegressionModel(adata_ref)
mod.view_anndata_setup()
print(np.min(adata_vis.X))
print(np.min(adata_ref.X))
adata_ref = mod.export_posterior(
    adata_ref, sample_kwargs={'num_samples': 1000, 'batch_size': 2500, 'use_gpu': False}
)
# Save model
#ref_run_name = '/storage/data/dd33/arthritis/total_clu/ST/SDY2213/reference_signatures/'
#mod.save(f"{ref_run_name}", overwrite=True)
#adata_file = f"{ref_run_name}/sc.h5ad"
#adata_ref.write(adata_file)
#adata_file
#adata_file = f"{ref_run_name}/sc.h5ad"
#adata_ref = sc.read_h5ad(adata_file)
mod = cell2location.models.RegressionModel.load(f"{ref_run_name}", adata_ref)
#mod.plot_QC()
#plt.savefig(results_folder+'02-mod.plot_QC.png')  # 保存为PNG格式
# export estimated expression in each cluster
if 'means_per_cluster_mu_fg' in adata_ref.varm.keys():
    inf_aver = adata_ref.varm['means_per_cluster_mu_fg'][[f'means_per_cluster_mu_fg_{i}'
                            for i in adata_ref.uns['mod']['factor_names']]].copy()
else:
    inf_aver = adata_ref.var[[f'means_per_cluster_mu_fg_{i}'
                            for i in adata_ref.uns['mod']['factor_names']]].copy()
                            
inf_aver.columns = adata_ref.uns['mod']['factor_names']
inf_aver.iloc[0:12, 0:12]
# find shared genes and subset both anndata and reference signatures
intersect = np.intersect1d(adata_vis.var_names, inf_aver.index)
adata_vis = adata_vis[:, intersect].copy()
inf_aver = inf_aver.loc[intersect, :].copy()
# prepare anndata for cell2location model
cell2location.models.Cell2location.setup_anndata(adata=adata_vis, batch_key="sample")
# create and train the model
mod = cell2location.models.Cell2location(
    adata_vis, cell_state_df=inf_aver,
    # the expected average cell abundance: tissue-dependent
    # hyper-prior which can be estimated from paired histology:
    N_cells_per_location=30,
    # hyperparameter controlling normalisation of
    # within-experiment variation in RNA detection:
    detection_alpha=20
)
mod.view_anndata_setup()
mod.train(max_epochs=3000,
          # train using full data (batch_size=None)
          batch_size=None,
          # use all data points in training because
          # we need to estimate cell abundance at all locations
          train_size=1,
          # use_gpu=True,
          use_gpu=False,
         )
# In this section, we export the estimated cell abundance (summary of the posterior distribution).
adata_vis = mod.export_posterior(
    adata_vis, sample_kwargs={'num_samples': 1000,'batch_size': mod.adata.n_obs,'accelerator': 'cpu'}
)
# Save model
run_name = '/storage/data/dd33/arthritis/total_clu/ST/SDY2213/RA6B/'
mod.save(f"{run_name}", overwrite=True)
mod = cell2location.models.Cell2location.load(f"{run_name}", adata_vis)
# Save anndata object with results
adata_file = f"{run_name}/sp.h5ad"
adata_vis.write(adata_file)
adata_file
adata_file = f"{run_name}/sp.h5ad"
adata_vis = sc.read_h5ad(adata_file)
mod = cell2location.models.Cell2location.load(f"{run_name}", adata_vis)
adata_vis.obsm['q05_cell_abundance_w_sf']
# add 5% quantile, representing confident cell abundance, 'at least this amount is present',
# to adata.obs with nice names for plotting
adata_vis.obs[adata_vis.uns['mod']['factor_names']] = adata_vis.obsm['q05_cell_abundance_w_sf']
adata_vis.obsm['q05_cell_abundance_w_sf'].columns
####
#R
library(rhdf5)
sam=c('RA3A','RA3B','RA6A','RA6B','GSM7146857','GSM7146858')
cell_abundance=list()
for(i in 1:length(sam)){
    h5file <- H5Fopen(paste('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/',sam[i],'/sp.h5ad',sep=''))
    factor_names <- h5file$uns$mod$factor_names
    cell_abundance[[i]] <- h5read(h5file, "/obsm/q05_cell_abundance_w_sf", all = TRUE)
}
library(BayesSpace)
sce=list()
for(i in 1:length(sam)){
    sce[[i]]=readVisium(paste('/storage/data/dd33/arthritis/total_clu/ST/SDY2213/',sam[i],sep=''))
}
coordinates=list()
for(i in 1:length(sam)){
    w=match(rownames(as.matrix(colData(sce[[i]]))),cell_abundance[[i]][[1]])
    a=NULL
    coordinates[[i]]=matrix(NA,length(w),24)
    for(j in 1:(length(names(cell_abundance[[i]]))-1)){
        a=c(a,strsplit(names(cell_abundance[[i]])[j+1],split='sf_')[[1]][2])
        coordinates[[i]][,j]=cell_abundance[[i]][[j+1]][w]
    }
    colnames(coordinates[[i]])=c(a,'row','col')
    coordinates[[i]][,23:24]=as.matrix(colData(sce[[i]])[, c("row", "col")])
    rownames(coordinates[[i]])=rownames(as.matrix(colData(sce[[i]])))
    names(coordinates)[i]=names(sce)[i]
}
library(scater)
for(i in 1:length(sce)){
  set.seed(1314)
  sce[[i]] <- logNormCounts(sce[[i]])
}
library(GSVA)
exp=list()
for(i in 1:length(sce)){
    exp[[i]]=as.matrix(sce[[i]]@assays@data$logcounts)
}
mp=as.matrix(read.table('F:/test/OA/ST/path2.txt',sep='\t',header=F))
mp1=list()
for(i in 1:nrow(mp)){
  a=mp[i,-c(1:2)]
  mp1[[i]]=a[-which(a=='')]
  names(mp1)[i]=mp[i,1]
}
gsva_matrix=list()
for(i in 1:length(sce)){
  #mp1=list(T_NK=c('IL32','CCL5','CD52','CXCR4','PTPRC'))
  mp1=mp1
  gsva_matrix[[i]]<- gsva(as.matrix(exp[[i]]), mp1,method='ssgsea',kcdf='Gaussian',abs.ranking=TRUE)
}
dat=list()
for(i in 1:length(sce)){
    dat[[i]] <- data.frame(CNBP = logNormCounts(sce[[i]])['CNBP', ],CD68 = logNormCounts(sce[[i]])['CD68', ],
    ANXA1 = logNormCounts(sce[[i]])['ANXA1', ],FPR3 = logNormCounts(sce[[i]])['FPR3', ],
    CD86 = logNormCounts(sce[[i]])['CD86', ],CD28 = logNormCounts(sce[[i]])['CD28', ])
    dat[[i]]$CNBP_CD68 <- sqrt(dat[[i]]$CNBP * dat[[i]]$CD68)#CNBP-CD68
    dat[[i]]$ANXA1_FPR3 <- sqrt(dat[[i]]$ANXA1 * dat[[i]]$FPR3)#ANXA1-FPR3
    #dat[[i]]$T_NK <- gsva_matrix[[i]][1,]
    dat[[i]]$CD86_CD28 <- sqrt(dat[[i]]$CD86 * dat[[i]]$CD28)#CD86-CD28
    dat[[i]]$row=coordinates[[i]][,23]
    dat[[i]]$col=coordinates[[i]][,24]
}
w1=grep('Mye',colnames(coordinates[[1]]))
w2=c(grep('T_',colnames(coordinates[[1]])),grep('CD56',colnames(coordinates[[1]])))
Mye_nod=T_nod=list()
for(i in 1:length(sce)){
  su1=su2=NULL
  for(j in 1:nrow(coordinates[[i]])){
    su1=c(su1,sum(coordinates[[i]][j,w1]))
    su2=c(su2,sum(coordinates[[i]][j,w2]))
  }
  Mye_nod[[i]]=which(su1>mean(su1))
  T_nod[[i]]=which(su2>mean(su2))
}
M5_n=T3_n=CD56_n=list()
for(i in 1:length(sce)){
  a=NULL
  for(j in 1:length((Mye_nod[[i]]))){
    mea=mean(coordinates[[i]][Mye_nod[[i]],which(colnames(coordinates[[1]])=='Mye_5')])
    if(coordinates[[i]][Mye_nod[[i]][j],which(colnames(coordinates[[1]])=='Mye_5')]>mea){
      a=c(a,Mye_nod[[i]][j])
    }
  }
  M5_n[[i]]=a
  a=NULL
  for(j in 1:length((T_nod[[i]]))){
    mea=mean(coordinates[[i]][T_nod[[i]],which(colnames(coordinates[[1]])=='T_3')])
    if(coordinates[[i]][T_nod[[i]][j],which(colnames(coordinates[[1]])=='T_3')]>mea){
      a=c(a,T_nod[[i]][j])
    }
  }
  T3_n[[i]]=a
  a=NULL
  for(j in 1:length((T_nod[[i]]))){
    mea=mean(coordinates[[i]][T_nod[[i]],which(colnames(coordinates[[1]])=='CD56+CD16-')])
    if(coordinates[[i]][T_nod[[i]][j],which(colnames(coordinates[[1]])=='CD56+CD16-')]>mea){
      a=c(a,T_nod[[i]][j])
    }
  }
  CD56_n[[i]]=a
}
Mo_n=list()
for(i in 1:length(sce)){
  a=setdiff(Mye_nod[[i]],M5_n[[i]])
  Mo_n[[i]]=a
}
To_n=list()
for(i in 1:length(sce)){
  a=setdiff(T_nod[[i]],CD56_n[[i]])
  To_n[[i]]=a
}
names(M5_n)=names(T3_n)=names(CD56_n)=names(Mo_n)=names(To_n)=names(coordinates)
Two_n=Twoo_n=list()
for(i in 1:length(M5_n)){
  Two_n[[i]]=intersect(CD56_n[[i]],M5_n[[i]])
  Twoo_n[[i]]=intersect(Mye_nod[[i]],T_nod[[i]])
  Twoo_n[[i]]=setdiff(Twoo_n[[i]],Two_n[[i]])
  #Two_n[[i]]=intersect(CD56_n[[i]],T3_n[[i]])
  #Twoo_n[[i]]=intersect(Mye_nod[[i]],T_nod[[i]])
  #Twoo_n[[i]]=setdiff(Twoo_n[[i]],Two_n[[i]])
}
Cnbp_mye=T_NK=cd86=list()
library(ggplot2)
library(ggpubr)
for(i in 1:length(M5_n)){
  #a1=dat[[i]]$CNBP_CD68[M5_n[[i]]]
  #a2=dat[[i]]$CNBP_CD68[Mo_n[[i]]]
  #dat1=data.frame(val=c(a1,a2),type=rep(c('CNBP+','Other myeloid'),c(length(a1),length(a2))))
  #dat1$type <- factor(dat1$type, levels = c("CNBP+", "Other myeloid"))
  #Cnbp_mye[[i]]=ggplot(dat1, aes(x = type, y = val,fill=type)) +geom_boxplot(width = 0.6, outlier.shape = NA) +labs(x = NULL, y = "CNBP_CD68",
  #title=names(M5_n)[i]) +theme_classic(base_size = 12)+stat_compare_means(aes(group = type),method = "wilcox.test",label = "p.format")
  #a1=dat[[i]]$T_NK[M5_n[[i]]]
  #a2=dat[[i]]$T_NK[T_nod[[i]]]
  #dat1=data.frame(val=c(a1,a2),type=rep(c('CNBP+','T_NK'),c(length(a1),length(a2))))
  #dat1$type <- factor(dat1$type, levels = c("CNBP+", "T_NK"))
  #T_NK[[i]]=ggplot(dat1, aes(x = type, y = val,fill=type)) +geom_boxplot(width = 0.6, outlier.shape = NA) +labs(x = NULL, y = "T_NK",
  #title=names(M5_n)[i]) +theme_classic(base_size = 12)+stat_compare_means(aes(group = type),method = "wilcox.test",label = "p.format")
  a1=dat[[i]]$CD86_CD28[Two_n[[i]]]
  a2=dat[[i]]$CD86_CD28[Twoo_n[[i]]]
  dat1=data.frame(val=c(a1,a2),type=rep(c('CNBP+RGS10','T_NK'),c(length(a1),length(a2))))
  dat1$type <- factor(dat1$type, levels = c("CNBP+RGS10", "T_NK"))
  cd86[[i]]=ggplot(dat1, aes(x = type, y = val,fill=type)) +geom_boxplot(width = 0.6, outlier.shape = NA) +labs(x = NULL, y = "CD86_CD28",
  title=names(M5_n)[i]) +theme_classic(base_size = 12)+stat_compare_means(aes(group = type),method = "wilcox.test",label = "p.format")
}
#permutation
dat1=list()
for(i in 1:length(dat)){
    dat1[[i]]=dat[[i]][c(Two_n[[i]],Twoo_n[[i]],setdiff(c(1:nrow(dat[[i]])),c(Two_n[[i]],Twoo_n[[i]]))),]
    dat1[[i]]$type=c(rep(c('CD56_Mye5','Mye_NK','other'),c(length(Two_n[[i]]),length(Twoo_n[[i]]),length(setdiff(c(1:nrow(dat[[i]])),c(Two_n[[i]],
    Twoo_n[[i]]))))))
}
len=rep(NA,length(dat))
mea_per=list()
mea_dif=NULL
for(i in 1:length(len)){
    set.seed(123)
    a1=NULL
    perm_types <- replicate(1000,sample(dat1[[i]]$type, replace = FALSE),simplify = FALSE)
    mea_dif=c(mea_dif,mean(dat1[[i]]$ANXA1_FPR3[which(dat1[[i]]$type=='CD56_Mye5')])-mean(dat1[[i]]$ANXA1_FPR3[which(dat1[[i]]$type=='Mye_NK')]))
    for(n in 1:length(perm_types)){
        typ=perm_types[[n]]
        a=mean(dat1[[i]]$ANXA1_FPR3[which(typ=='CD56_Mye5')])-mean(dat1[[i]]$ANXA1_FPR3[which(typ=='Mye_NK')])
        a1=c(a1,a)
    }
    mea_per[[i]]=a1
    #len[i]=length(which(mea_per>mea_dif))
    print(i)
    names(mea_per[[i]])=names(mea_dif)[i]=names(dat)[i]
}
plo=list()
df <- data.frame(value = mea_per[[i]])
plo[[i]]=ggplot(df, aes(x = value)) +geom_histogram(bins = 30) +theme_classic(base_size = 12) +labs(x = "permutation difference", y = "Frequency", 
  title = names(mea_dif)[i])+geom_vline(xintercept = mea_dif[i], color = "red", linetype = "dashed", size = 1)+annotate("text",x =mea_dif[i], 
  y = 5,label = sprintf("Difference = %.3f", mea_dif[i]),vjust = -0.5,hjust = 1,size = 3.5)