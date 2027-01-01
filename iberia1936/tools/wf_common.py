import numpy as np, json, os
from PIL import Image
from scipy import ndimage as ndi
SRC='/home/claude/src'; WORK='/home/claude/work'
_fit=json.load(open(f'{WORK}/fit2.json')); CX=np.array(_fit['cx']); CY=np.array(_fit['cy'])
def _f(lo,la):
    u=np.asarray(lo,float)-5.0; v=np.asarray(la,float)-47.0
    return np.stack([np.ones_like(u),u,v,u*u,u*v,v*v],-1)
def ll2px(lon,lat):
    A=_f(lon,lat); return A@CX, A@CY
# inverse: numeric via dense grid fit (cubic)
def _g(x,y):
    u=(np.asarray(x,float)-1800.)/1000.; v=(np.asarray(y,float)-3000.)/1000.
    return np.stack([np.ones_like(u),u,v,u*u,u*v,v*v,u**3,u*u*v,u*v*v,v**3],-1)
_LO,_LA=np.meshgrid(np.linspace(-9,16,60),np.linspace(36,58,60)); _px,_py=ll2px(_LO.ravel(),_LA.ravel())
_B=_g(_px,_py); _ILO=np.linalg.lstsq(_B,_LO.ravel(),rcond=None)[0]; _ILA=np.linalg.lstsq(_B,_LA.ravel(),rcond=None)[0]
def px2ll(x,y):
    B=_g(x,y); return B@_ILO, B@_ILA
def label_map(im,min_area=120):
    land=(np.abs(im-240).max(axis=2)<=6)
    lab,n=ndi.label(land)
    areas=ndi.sum(land,lab,range(1,n+1))
    keep=np.zeros(n+1,bool); keep[1:]=areas>=min_area
    lab=np.where(keep[lab],lab,0)
    sea=(np.abs(im-np.array([203,229,253])).max(axis=2)<=8)
    sea=ndi.binary_closing(sea,iterations=1)
    idx=ndi.distance_transform_edt(lab==0,return_distances=False,return_indices=True)
    full=lab[idx[0],idx[1]]
    d=ndi.distance_transform_edt(lab==0)
    full=np.where(sea&(d>1.5),0,full)
    ids=np.unique(full); ids=ids[ids>0]
    remap=np.zeros(full.max()+1,np.int32); remap[ids]=np.arange(1,len(ids)+1)
    return remap[full].astype(np.int32),len(ids)
