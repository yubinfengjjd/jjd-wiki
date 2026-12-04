###SpottedPy
cell_abundance sce coordinates gsva_matrix#same as Cell2location
dat=list()
for(i in 1:length(sce)){
    dat[[i]] <- data.frame(CNBP = logNormCounts(sce[[i]])['CNBP', ],C1QB = logNormCounts(sce[[i]])['C1QB', ],
    ANXA1 = logNormCounts(sce[[i]])['ANXA1', ],FPR3 = logNormCounts(sce[[i]])['FPR3', ])
    dat[[i]]$CNBP_C1QB <- sqrt(dat[[i]]$CNBP * dat[[i]]$C1QB)#CNBP-C1QB
    dat[[i]]$ANXA1_FPR3 <- sqrt(dat[[i]]$ANXA1 * dat[[i]]$FPR3)#ANXA1-FPR3
    dat[[i]]$GLUCOSE_METABOLISM=gsva_matrix[[i]][1,]
    dat[[i]]$PYRUVATE_METABOLISM=gsva_matrix[[i]][2,]
    ####MHC2 etc.
    dat[[i]]$CD56h_CD16=coordinates[[i]][,2]
    dat[[i]]$CD56_CD16h=coordinates[[i]][,3]
    dat[[i]]$Mye_0=coordinates[[i]][,6]
    dat[[i]]$Mye_1=coordinates[[i]][,7]
    dat[[i]]$Mye_2=coordinates[[i]][,8]
    dat[[i]]$Mye_3=coordinates[[i]][,9]
    dat[[i]]$Mye_4=coordinates[[i]][,10]
    dat[[i]]$Mye_5=coordinates[[i]][,11]
    dat[[i]]$Mye_6=coordinates[[i]][,12]
    dat[[i]]$Mye_7=coordinates[[i]][,13]
    dat[[i]]$Mye_8=coordinates[[i]][,14]
    dat[[i]]$Mye_9=coordinates[[i]][,15]
    write.table(dat[[i]],paste('/storage/data/dd33/arthritis/total_clu/ST/hotspot/',names(sce)[i],'_info.txt',sep=''),sep='\t',quote=F)
}
###
###python
import scanpy as sc
import markupsafe
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import os
adata = sc.read_10x_mtx('/storage/data/dd33/arthritis/total_clu/ST/hotspot/SDY2213/RA6B/filtered_feature_bc_matrix', var_names='gene_symbols',cache=True)
#RA3A RA3B RA6A
#读取位置信息
all=pd.read_csv('/storage/data/dd33/arthritis/total_clu/ST/hotspot/SDY2213/RA6B/tissue_positions_list.csv', delimiter = ',',header=None,index_col=0)
all = all[all.iloc[:, 0] == 1]
inter=set(all.index)&set(adata.obs_names)
import anndata as ad
adata = adata[adata.obs_names.isin(inter)].copy()
all=all[all.index.isin(inter)]
all = all.reindex(adata.obs_names)
adata.obs=all
adata.obs.columns=['in tissue','array_row','array_col','image_row','image_col']
info=pd.read_csv('/storage/data/dd33/arthritis/total_clu/ST/hotspot/RA6B_info.txt', delimiter = '\t',index_col=0)
info = info.reindex(adata.obs_names)
keys = info.columns.tolist()
for k in keys:
    adata.obs[k] = info[k]
adata.obs['batch'] = '1'
import scanpy as sc
import anndata as ad
import os
import numpy as np
import sys
import os 
import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt
import squidpy as sq
from tqdm import tqdm
Mye_labels=[c for c in info.columns if "Mye_" in c]
sig_labels=[c for c in info.columns if "Mye_" not in c]
from sklearn.preprocessing import MinMaxScaler
scaler = MinMaxScaler()
for col in Mye_labels:
    adata.obs[[col]] = scaler.fit_transform(adata.obs[[col]])
for col in sig_labels:
    adata.obs[[col]] = scaler.fit_transform(adata.obs[[col]])
import sys
sys.path.append("/storage/data/dd33/tools/hotspot/spottedpy/spottedPy")
import importlib.util
file_path = '/storage/data/dd33/tools/hotspot/spottedpy/spottedPy/spottedpy.py'
spec = importlib.util.spec_from_file_location("spottedpy", file_path)
spottedpy = importlib.util.module_from_spec(spec)
sys.modules["spottedpy"] = spottedpy
spec.loader.exec_module(spottedpy)
spatial_coords = adata.obs.iloc[:,[3,4]].to_numpy()
adata.obsm['spatial']=spatial_coords
for i in tqdm(Mye_labels):
    adata=spottedpy.create_hotspots(adata,column_name=i,neighbours_parameters=8,relative_to_batch=True)
for i in tqdm(sig_labels):
    adata=spottedpy.create_hotspots(adata,column_name=i,neighbours_parameters=8,relative_to_batch=True)
Mye_labels_hotspots=Mye_labels.copy()
for i in range(0,len(Mye_labels)):
    Mye_labels_hotspots[i]=Mye_labels[i]+'_hot'
sig_labels_hotspots=sig_labels.copy()
for i in range(0,len(sig_labels)):
    sig_labels_hotspots[i]=sig_labels[i]+'_hot'
Mye5_hotspots=['Mye_5_hot','Mye_5_cold']
distances1=spottedpy.calculateDistances(adata,primary_variables=Mye5_hotspots,comparison_variables=sig_labels_hotspots,empty_hotspot_default_to_max_distance=False,split_by_slide_in_batch=False,hotspot_number=True)
distances1.to_csv('/storage/data/dd33/arthritis/total_clu/ST/hotspot/SDY2213/RA6B.txt', sep='\t', index=False)