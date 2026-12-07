import sys; sys.path.insert(0,'.')
from pix import *
def clean(a):
    r,g,b=a[...,0],a[...,1],a[...,2]
    m=(g>r+.03)&(g>b+.03); a[m,:3]=0
    return crop(a)
def hsvish(a): mx=a[...,:3].max(-1); mn=a[...,:3].min(-1); return mx,mx-mn
def tint(a,m,dark,mid,light):
    # the brightness of the pixels in m onto a three-colour ramp
    v=a[...,:3].max(-1); v=np.clip(v,0,1)[...,None]; d,c,l=[np.array(x,np.float32)/255 for x in (dark,mid,light)]
    t=np.where(v<.6,d+(c-d)*(v/.6),c+(l-c)*((v-.6)/.4)); a[...,:3]=np.where(m[...,None],t,a[...,:3])
def soft(m,n=2):
    m=m.astype(np.float32)
    for _ in range(n): p=np.pad(m,1,mode='edge'); m=(p[:-2,1:-1]+p[2:,1:-1]+p[1:-1,:-2]+p[1:-1,2:]+p[1:-1,1:-1])/5
    return m
def glow(h,w,cx,cy,rx,ry):
    y,x=np.mgrid[0:h,0:w]; return np.exp(-(((x/w-cx)/rx)**2+((y/h-cy)/ry)**2))
# ---- the window: lighter stone, the wall a little lighter
w=clean(load('raw/window.png')); H,W=w.shape[:2]
y,x=np.mgrid[0:H,0:W]; inner=(x>125)&(x<W-125)&(y>105)&(y<H-105)
k=np.where(inner,1.25,1.75)[...,None]; k=_ax(_ax(k,H,0),W,1) if False else k
w[...,:3]=np.where(inner[...,None],w[...,:3]*1.25+.012,w[...,:3]*1.6+np.where(w[...,:3].max(-1,keepdims=True)>.06,.02,0))
g=w[...,:3].mean(-1,keepdims=True); w[...,:3]=g+(w[...,:3]-g)*.55   # less blue, more charcoal
w[...,3]=np.clip(w[...,3]*1.2,0,1); save(resize(w,1024,round(1024*H/W)),'out/window.png'); print('window',W,H)
# ---- brick cards
b=clean(load('raw/card_brick.png')); H,W=b.shape[:2]; print('brick',W,H)
IN=(118,118+30,W-122,H-118)
def brickmask(a): r,g,bl=a[...,0],a[...,1],a[...,2]; return (r>g*1.5)&(r>bl*1.5)&(r>.16)
M=brickmask(b)
y,x=np.mgrid[0:H,0:W]
def interior(a,kind,x0,y0,x1,y1):
    h,w_=y1-y0,x1-x0; yy,xx=np.mgrid[0:h,0:w_]; u,v=xx/w_,yy/h
    edge=np.clip(np.minimum.reduce([xx,w_-xx,yy,h-yy])/60,0,1)[...,None]**.7
    if kind=='slate': c=np.array([.135,.165,.235])+glow(h,w_,.5,.42,.45,.4)[...,None]*np.array([.12,.14,.2])
    elif kind=='velvet':
        f=.5+.5*np.sin(u*44+.5*np.sin(u*13)+v*.8); f=(f**1.6)[...,None]
        c=np.array([.16,.06,.36])+f*np.array([.2,.1,.42]); c=c*(.75+.4*glow(h,w_,.5,.4,.5,.5)[...,None])
    elif kind=='crimson': c=np.array([.17,.02,.035])+glow(h,w_,.5,.42,.45,.42)[...,None]*np.array([.42,.06,.05])
    elif kind=='night': c=np.array([.06,.05,.065])+glow(h,w_,.5,.42,.42,.4)[...,None]*np.array([.36,.04,.03])
    elif kind=='quilt':
        s=52.; q=np.minimum(np.abs(((xx+yy)/s)%1-.5),np.abs(((xx-yy)/s)%1-.5)); q=np.clip(q*9,0,1)[...,None]
        c=(np.array([.2,.03,.045])+glow(h,w_,.27,.5,.35,.6)[...,None]*np.array([.22,.04,.04]))*(.7+.3*q)
    c=c*(.35+.65*edge); a[y0:y1,x0:x1,:3]=c
    return a
def inside(a,kind,keep):
    # paint the panel, then put the frame's own pixels (its stones and their black gaps) back over it
    h,w_=a.shape[:2]; src=a.copy(); x0,y0,x1,y1=keep; interior(a,kind,x0,y0,x1,y1); return a
box=(130,132,W-132,H-133)
def brick(dark,mid,light,kind,name,star=True):
    a=b.copy(); tint(a,M,dark,mid,light); inside(a,kind,box); return a
red=brick((40,12,10),(150,58,44),(226,120,92),'slate','brick')
save(resize(red,512,round(512*H/W)),'out/card_common.png')
steel=brick((20,24,32),(92,104,122),(176,188,204),'night','steel'); save(resize(steel,512,round(512*H/W)),'out/card_steel.png')
gold=brick((60,28,2),(212,132,14),(255,214,96),'velvet','gold'); save(resize(gold,512,round(512*H/W)),'out/card_epic.png')
# ---- wide cards: more bricks in the middle of the top and the bottom row
def wide(a,kind,ratio=1.80):
    ex=int(H*ratio)-W; n=max(1,round(ex/245)); cw=ex//n; ex=cw*n; o=np.zeros((H,W+ex,4),np.float32)
    def seg(ya,yb,ja,jb):
        o[ya:yb,:jb]=a[ya:yb,:jb]; t=resize(a[ya:yb,ja:jb],cw,yb-ya)
        for i in range(n): o[ya:yb,jb+i*cw:jb+(i+1)*cw]=t
        o[ya:yb,jb+ex:]=a[ya:yb,jb:]
    seg(0,H//2,367,613) ; seg(H//2,H,378,601)
    interior(o,kind,box[0],box[1],box[2]+ex,box[3]); return o
# (the joints are found, not guessed: the darkest columns of the top and the bottom row near the middle)
def joints(row):
    s=b[row-25:row+25,:,:3].max(-1).mean(0); c=[i for i in range(200,W-200) if s[i]<.12 and s[i]==s[max(0,i-40):i+40].min()]; return c
print('joints',joints(60),joints(H-70))
for nm,c,kind in (('wide_gold',gold,'quilt'),('wide_steel',steel,'night'),('wide_common',red,'slate')):
    o=wide(c,kind); save(resize(o,round(512*o.shape[1]/H),512),'out/card_'+nm+'.png'); print(nm,o.shape)
# ---- ropes: rare as it is, legendary in red and gold
r=clean(load('raw/card_rope.png')); h2,w2=r.shape[:2]; print('rope',w2,h2)
save(resize(r,512,round(512*h2/w2)),'out/card_rare.png')
l=r.copy(); R,G,B=l[...,0],l[...,1],l[...,2]; blue=(B>R*1.35)&(B>.2); white=(l[...,:3].min(-1)>.42); redp=(R>B*1.6)&(R>.25)
yy,xx=np.mgrid[0:h2,0:w2]; bx=int(w2*.125); by=int(h2*.105); inn=(xx>bx)&(xx<w2-bx)&(yy>by)&(yy<h2-by)
tint(l,blue&~inn,(44,4,8),(196,26,30),(255,120,96)); tint(l,white&~inn,(120,70,6),(236,170,34),(255,240,160))
interior(l,'crimson',bx+6,by+10,w2-bx-6,h2-by-6); save(resize(l,512,round(512*h2/w2)),'out/card_legendary.png')
# ---- buttons
p=clean(load('raw/btn_blue.png')); h3,w3=p.shape[:2]; print('btn',w3,h3)
R,G,B=p[...,0],p[...,1],p[...,2]; face=(B>R*1.3)&(B>.12); metal=~face&(p[...,:3].min(-1)>.2)
def button(name,ramp,met=None):
    a=p.copy()
    if ramp:
        v=np.clip(B,0,1); t=a.copy(); tint(t,face,*ramp); a=t
    if met: tint(a,metal,*met)
    save(resize(a,512,round(512*h3/w3)),'out/btn_'+name+'.png'); return a
GOLDM=((96,52,4),(232,166,34),(255,240,160)); DARKM=((26,28,34),(92,96,108),(170,176,190))
button('blue',None); button('green',((6,60,28),(28,150,66),(96,222,120)),GOLDM); button('gold',((52,32,6),(134,94,22),(206,156,52)),DARKM)
button('bright',((120,66,4),(240,164,20),(255,222,110)),DARKM)
button('grey',((34,38,48),(88,96,112),(150,160,178)),DARKM); rb=button('red',((90,6,10),(206,34,36),(255,104,92)),DARKM)
c=h3//2+int(h3*.04); sq=np.concatenate([rb[:,:c],rb[:,-c:]],1); save(resize(sq,256,round(256*h3/sq.shape[1])),'out/btn_x.png')
import glob
sheet(sorted(glob.glob('out/*.png')),sys.argv[-1],340,5)
