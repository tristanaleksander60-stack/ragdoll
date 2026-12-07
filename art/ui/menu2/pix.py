# small picture tools (Blender's own Python has numpy): blender -b -P script.py
import bpy, numpy as np, os
def load(p):
    im=bpy.data.images.load(os.path.abspath(p)); im.colorspace_settings.name='Non-Color'; im.alpha_mode='CHANNEL_PACKED'
    w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
    return a.reshape(h,w,4)[::-1].copy()
def save(a,p):
    h,w=a.shape[:2]; im=bpy.data.images.new('o',w,h,alpha=True); im.colorspace_settings.name='Non-Color'; im.alpha_mode='CHANNEL_PACKED'
    im.pixels.foreach_set(np.clip(a,0,1)[::-1].astype(np.float32).ravel()); im.filepath_raw=os.path.abspath(p); im.file_format='PNG'; im.save(); bpy.data.images.remove(im)
def bbox(a,t=0.5):
    m=a[...,3]>t; y=np.where(m.any(1))[0]; x=np.where(m.any(0))[0]; return x[0],y[0],x[-1]+1,y[-1]+1
def crop(a,t=0.5,pad=2):
    x0,y0,x1,y1=bbox(a,t); return a[max(0,y0-pad):y1+pad,max(0,x0-pad):x1+pad]
def _ax(a,n,axis):
    m=a.shape[axis]; a=np.moveaxis(a,axis,0)
    if n<m:
        c=np.concatenate([np.zeros_like(a[:1],dtype=np.float64),np.cumsum(a.astype(np.float64),0)]); e=np.linspace(0,m,n+1); i=np.floor(e).astype(int); f=(e-i).reshape(-1,*[1]*(a.ndim-1)); j=np.minimum(i+1,m)
        v=c[i]*(1-f)+c[j]*f; r=(v[1:]-v[:-1])/(m/n)
    else:
        e=(np.arange(n)+.5)*m/n-.5; e=np.clip(e,0,m-1); i=np.floor(e).astype(int); j=np.minimum(i+1,m-1); f=(e-i).reshape(-1,*[1]*(a.ndim-1)); r=a[i]*(1-f)+a[j]*f
    return np.moveaxis(r.astype(np.float32),0,axis)
def resize(a,w,h):
    b=a.copy(); b[...,:3]*=b[...,3:]; b=_ax(_ax(b,h,0),w,1); al=np.maximum(b[...,3:],1e-4); b[...,:3]=np.where(b[...,3:]>1e-3,b[...,:3]/al,0); return b
def over(dst,src,x,y):
    h,w=src.shape[:2]; d=dst[y:y+h,x:x+w]; s=src[:d.shape[0],:d.shape[1]]; a=s[...,3:]; oa=a+d[...,3:]*(1-a)
    d[...,:3]=(s[...,:3]*a+d[...,:3]*d[...,3:]*(1-a))/np.maximum(oa,1e-4); d[...,3:]=oa
def sheet(paths,out,cell=256,cols=6,bg=(.35,.4,.5)):
    n=len(paths); rows=(n+cols-1)//cols; o=np.ones((rows*cell,cols*cell,4),np.float32); o[...,:3]=bg
    for i,p in enumerate(paths):
        a=load(p) if isinstance(p,str) else p; h,w=a.shape[:2]; k=(cell-8)/max(h,w); a=resize(a,max(1,int(w*k)),max(1,int(h*k)))
        over(o,a,(i%cols)*cell+(cell-a.shape[1])//2,(i//cols)*cell+(cell-a.shape[0])//2)
    save(o,out)
