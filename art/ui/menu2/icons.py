import sys; sys.path.insert(0,'.')
from pix import *
import math, mathutils
V=mathutils.Vector
only=sys.argv[sys.argv.index('--')+2:]
S=bpy.context.scene
def reset():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def mat(c,rough=.42,metal=0.,emit=0):
    m=bpy.data.materials.new('m'); m.use_nodes=True; n=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
    c=[((x/255)**2.2) for x in c]+[1]; n.inputs['Base Color'].default_value=c; n.inputs['Roughness'].default_value=rough; n.inputs['Metallic'].default_value=metal
    if emit: n.inputs['Emission Color'].default_value=c; n.inputs['Emission Strength'].default_value=emit
    return m
def fin(o,m,bev=0,seg=4,smooth=True):
    o.data.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=seg; b.limit_method='ANGLE'
    if smooth:
        for p in o.data.polygons: p.use_smooth=True
    return o
def box(size,loc,m,bev=.08,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot); o=bpy.context.object; o.scale=size; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); return fin(o,m,bev)
def ball(r,loc,m,sc=(1,1,1),rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,location=loc,segments=48,ring_count=24,rotation=rot); o=bpy.context.object; o.scale=sc; return fin(o,m)
def cyl(r,h,loc,m,rot=(0,0,0),bev=.04,r2=None):
    bpy.ops.mesh.primitive_cone_add(radius1=r,radius2=r if r2 is None else r2,depth=h,location=loc,rotation=rot,vertices=48); return fin(bpy.context.object,m,bev)
def ring(R,r,loc,m,rot=(0,0,0),sc=(1,1,1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,location=loc,rotation=rot,major_segments=64,minor_segments=20); o=bpy.context.object; o.scale=sc; return fin(o,m)
def limb(a,b,r,m,r2=None):
    a,b=V(a),V(b); d=b-a; q=d.to_track_quat('Z','Y').to_euler(); cyl(r,d.length,(a+b)/2,m,q,.02,r2); ball(r,a,m); ball(r2 or r,b,m)
def poly(pts,depth,loc,m,bev=.06,rot=(math.pi/2,0,0)):
    c=bpy.data.curves.new('c','CURVE'); c.dimensions='2D'; c.fill_mode='BOTH'; c.extrude=depth/2; c.bevel_depth=bev; c.bevel_resolution=4
    s=c.splines.new('POLY'); s.points.add(len(pts)-1)
    for i,p in enumerate(pts): s.points[i].co=(p[0],p[1],0,1)
    s.use_cyclic_u=True; o=bpy.data.objects.new('c',c); o.location=loc; o.rotation_euler=rot; bpy.context.collection.objects.link(o); c.materials.append(m); return o
def star(n,R,r,a0=90): return [((R if i%2==0 else r)*math.cos(math.radians(a0+i*180/n)),(R if i%2==0 else r)*math.sin(math.radians(a0+i*180/n))) for i in range(2*n)]
def setup():
    for loc,e,size,col in (((-3,-5,5),420,3,(1,.97,.92)),((5,-3,1),150,4,(.75,.85,1)),((0,4,5),260,3,(1,1,1))):
        l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=size; l.color=col; o=bpy.data.objects.new('l',l); o.location=loc; o.rotation_euler=(V((0,0,0))-V(loc)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o)
    w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; bg=next(x for x in w.node_tree.nodes if x.type=='BACKGROUND'); bg.inputs[0].default_value=(.8,.85,1,1); bg.inputs[1].default_value=.55
def shoot(name,view=(0.25,-1,.22),scale=2.6,center=(0,0,0)):
    setup(); c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=scale; o=bpy.data.objects.new('c',c); d=V(view).normalized(); o.location=V(center)+d*12; o.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o); S.camera=o
    S.render.engine='CYCLES'; S.cycles.samples=40; S.cycles.use_denoising=True; S.render.film_transparent=True; S.render.resolution_x=S.render.resolution_y=512; S.render.image_settings.file_format='PNG'; S.render.image_settings.color_mode='RGBA'
    try: S.view_settings.view_transform='Standard'
    except TypeError: pass
    p=os.path.abspath('icons/_r.png'); S.render.filepath=p; bpy.ops.render.render(write_still=True); a=load(p); os.remove(p)
    # the thick black contour of the whole set
    a=crop(a,.3,0); a=np.pad(a,((18,18),(18,18),(0,0))); m=a[...,3]; n=13; d=np.zeros_like(m)
    for k in range(40):
        t=k/40*2*math.pi; d=np.maximum(d,np.roll(np.roll(m,round(n*math.sin(t)),0),round(n*math.cos(t)),1))
    d=np.maximum(d,m); rgb=a[...,:3]*m[...,None]; rgb=(rgb-.5)*1.08+.5; o=np.zeros_like(a); o[...,:3]=np.clip(rgb,0,1)*(m[...,None])/np.maximum(d[...,None],1e-3); o[...,3]=d
    h,w=o.shape[:2]; s=max(h,w); q=np.zeros((s,s,4),np.float32); q[(s-h)//2:(s-h)//2+h,(s-w)//2:(s-w)//2+w]=o; save(resize(q,256,256),'icons/'+name+'.png'); reset(); print('icon',name)
SKIN=(150,96,62); WHITE=(238,236,228); JEAN=(44,70,120); GOLD=(255,188,30); RED=(214,34,38); INK=(34,36,44); STEEL=(160,170,186); GREEN=(44,190,84); BLUE=(36,92,220)
def fighter(top,skin,legs,hl,hr,kl=None,kr=None,fl=(.28,0,-1.35),fr=(-.34,.1,-1.35),lean=0,glove=None,hood=None,big=1.,shoes=(30,30,36)):
    s=mat(skin,.55); t=mat(top,.6); j=mat(legs,.7); g=mat(glove,.35) if glove else s; sh=mat(shoes,.4)
    hip=V((0,0,-.38)); chest=V((lean,-.04,.28))
    limb(hip,chest,.27*big,t,.34*big); limb(chest+V((-.3*big,0,.1)),chest+V((.3*big,0,.1)),.17*big,t); ball(.31,chest+V((.02+lean*.3,-.06,.72)),s,(1,1,1.08)); limb(chest,chest+V((0,0,.5)),.13,s)
    if hood: ball(.37,chest+V((lean*.3,.06,.74)),t,(1,1,1.1))
    for side,h,e in ((1,hl,None),(-1,hr,None)):
        sho=chest+V((.38*big*side,-.02,.12)); h=V(h); mid=(sho+h)/2+V((.16*side,0,-.2)); limb(sho,mid,.14*big,t if hood else s,.12*big); limb(mid,h,.12*big,t if hood else s,.1*big); ball((.2 if glove else .15)*big,h,g)
    for side,f,k in ((1,fl,kl),(-1,fr,kr)):
        f=V(f); p=hip+V((.16*side,0,0)); k=V(k) if k else (p+f)/2+V((.05*side,-.16,.04)); limb(p,k,.19*big,j,.16*big); limb(k,f,.16*big,j,.13*big); ball(.17*big,f+V((0,-.07,-.04)),sh,(1,1.5,.75))
def I(name):
    def deco(fn):
        if not only or name in only: reset(); kw=fn() or {}; shoot(name,**kw)
        return fn
    return deco
F=dict(view=(.55,-1,.12),scale=3.7,center=(0,0,-.1))
@I('Street')
def _(): fighter(WHITE,SKIN,JEAN,(.42,-.62,.42),(-.12,-.5,.5)); return F
@I('Boxer')
def _(): fighter((196,30,34),SKIN,(26,28,36),(.2,-1.0,.62),(-.18,-.42,.78),glove=RED,lean=.06); return F
@I('Kicker')
def _(): fighter((30,32,40),(214,160,118),(200,40,40),(.46,-.4,.5),(-.3,-.3,.55),kl=(.5,-.45,.02),fl=(1.25,-.6,.5),lean=-.22); return dict(view=(.1,-1,.1),scale=3.8,center=(.2,0,-.1))
@I('Bruiser')
def _(): fighter((60,66,50),(120,74,48),(50,46,42),(.75,-.42,.1),(-.75,-.42,.1),big=1.28,fl=(.45,0,-1.35),fr=(-.45,.05,-1.35)); return dict(view=(.15,-1,.1),scale=3.9,center=(0,0,-.1))
@I('Ghost')
def _(): fighter((96,60,170),(24,18,36),(40,30,66),(.35,-.75,.2),(-.4,-.55,.7),hood=True,lean=.12); return F
@I('PerkPower')
def _():
    r=mat(RED,.3); ball(.72,(0,0,.3),r,(1,.85,1)); ball(.5,(-.1,-.42,.12),r,(1.15,.7,1)); ball(.28,(.62,-.35,.15),r,(.8,1,1.6),(0,.35,0)); cyl(.46,.5,(0,0,-.62),mat(WHITE,.5)); cyl(.49,.14,(0,0,-.5),mat(GOLD,.3,.4))
@I('PerkCrit')
def _(): poly(star(8,1.05,.6),.25,(0,.1,0),mat((255,120,16),.35)); poly(star(5,.7,.31),.3,(0,-.22,0),mat((255,220,60),.3))
@I('PerkKnock')
def _():
    s=mat((46,50,62),.4); box((.62,.6,.95),(-.25,0,.3),s,.16); box((1.35,.62,.5),(.1,0,-.35),s,.2); box((1.5,.7,.17),(.1,0,-.68),mat(WHITE,.5),.06); 
    for i in range(3): box((.5,.08,.08),(-.02+i*.12,-.34,.1-i*.16),mat(WHITE),.03,(0,.5,0))
    poly(star(7,.42,.2),.16,(.9,-.3,.35),mat((255,200,40),.3))
def shield(k): return [(x*k,y*k) for x,y in [(0,1),(.45,.86),(.85,.8),(.85,.1),(.62,-.45),(.3,-.8),(0,-1),(-.3,-.8),(-.62,-.45),(-.85,.1),(-.85,.8),(-.45,.86)]]
@I('PerkGuard')
def _(): poly(shield(1),.25,(0,.1,0),mat(STEEL,.3,.5)); poly(shield(.76),.3,(0,-.1,0),mat(BLUE,.35)); poly(star(5,.4,.17),.2,(0,-.36,.05),mat(WHITE,.3))
def heart(k): return [(k*.0625*16*math.sin(t)**3,k*.0625*(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))) for t in [i/40*2*math.pi for i in range(40)]]
@I('PerkSurvive')
def _(): r=mat(RED,.25); [ball(.52,(x,0,.3),r,(1,.75,1)) for x in (-.43,.43)]; poly([(-.8,.02),(-.5,.1),(0,.35),(.5,.1),(.8,.02),(.0,-.92)],.4,(0,0,0),r,.07); poly([(-.62,-.04),(-.22,-.04),(-.08,.34),(.12,-.36),(.24,-.04),(.62,-.04),(.62,.08),(.16,.08),(.1,-.08),(-.08,.66),(-.3,.08),(-.62,.08)],.1,(0,-.42,0),mat(WHITE,.4),.02)
@I('PerkRecover')
def _(): box((1.8,.7,1.3),(0,0,-.1),mat(RED,.35),.16); ring(.34,.09,(0,0,.62),mat(INK,.4),(math.pi/2,0,0)); poly([(-.15,.48),(.15,.48),(.15,.15),(.48,.15),(.48,-.15),(.15,-.15),(.15,-.48),(-.15,-.48),(-.15,-.15),(-.48,-.15),(-.48,.15),(-.15,.15)],.1,(0,-.38,-.1),mat(WHITE),.03)
@I('Knuckles')
def _():
    g=mat(GOLD,.22,.85)
    for i in range(4): ring(.26,.11,(-.72+i*.48,0,.22-.05*abs(i-1.5)),g,(math.pi/2,0,0),(1,1,1.5))
    box((1.8,.24,.3),(0,0,-.3),g,.12); [box((.2,.2,.4),(x,0,-.16),g,.06) for x in (-.72,0,.72)]; return dict(view=(.3,-1,.35),scale=2.8)
@I('Bat')
def _():
    w=mat((214,150,84),.35); cyl(.13,1.1,(0,0,-.75),mat(INK,.6),r2=.13); cyl(.13,.7,(0,0,.1),w,r2=.24); cyl(.24,.9,(0,0,.88),w,r2=.28); ball(.28,(0,0,1.33),w,(1,1,.5)); ball(.2,(0,0,-1.32),w,(1,1,.5))
    for i in range(4): cyl(.14,.05,(0,0,-.4-i*.2),mat(WHITE))
    for o in bpy.data.objects: pass
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
    for o in list(bpy.data.objects):
        if o!=e: o.parent=e
    e.rotation_euler=(0,math.radians(38),0); return dict(view=(0,-1,.05),scale=3.2)
@I('crown')
def _():
    g=mat(GOLD,.22,.7); pts=[(-.9,-.55),(.9,-.55),(1.02,.5),(.5,.02),(0,.85),(-.5,.02),(-1.02,.5)]; poly(pts,.35,(0,0,0),g,.08)
    for x,z in ((-1.02,.6),(0,.96),(1.02,.6)): ball(.15,(x,0,z),g)
    for x,c in ((-.5,RED),(0,BLUE),(.5,RED)): ball(.15,(x,-.28,-.28),mat(c,.15),(1,.6,1))
    return dict(view=(0,-1,.1))
def bill(x,y,z,r=0,n=1):
    for i in range(n):
        box((1.15,.62,.16),(x,y,z+i*.18),mat((58,178,84),.5),.03,(0,0,r)); 
        box((.3,.66,.175),(x,y,z+i*.18),mat((255,206,60),.5),.02,(0,0,r))
CV=dict(view=(.55,-1,.75),scale=2.4)
@I('cash1')
def _(): bill(0,0,-.1,.1,2); return CV
@I('cash2')
def _(): bill(-.25,.25,-.3,.15,3); bill(.35,-.45,-.3,-.2,2); return dict(view=(.55,-1,.75),scale=2.8)
@I('cash3')
def _(): bill(-.5,.4,-.4,.1,4); bill(.6,.2,-.4,-.15,3); bill(0,-.5,-.4,.05,3); return dict(view=(.55,-1,.75),scale=3.3)
@I('cash4')
def _():
    for x,y,n,r in ((-1,.5,4,.1),(0,.6,6,0),(1,.4,5,-.1),(-.5,-.3,3,.2),(.6,-.4,3,-.2),(0,-1,1,.4)): bill(x,y,-.6,r,n)
    return dict(view=(.55,-1,.75),scale=4.2)
@I('dice')
def _():
    box((1.4,1.4,1.4),(0,0,0),mat(RED,.25),.2); w=mat(WHITE,.4)
    for x,z in ((-.36,.36),(.36,-.36),(0,0),(.36,.36),(-.36,-.36)): ball(.15,(x,-.69,z),w,(1,.3,1))
    for x,y in ((-.36,.36),(.36,-.36),(0,0)): ball(.15,(x,y,.69),w,(1,1,.3))
    for y,z in ((-.36,.36),(.36,-.36)): ball(.15,(.69,y,z),w,(.3,1,1))
    return dict(view=(.6,-1,.55),scale=2.9)
@I('belt')
def _():
    g=mat(GOLD,.22,.7); l=mat((60,30,24),.5); box((2.5,.14,.62),(0,.1,0),l,.06); box((.95,.2,1.15),(0,-.05,0),g,.12); ring(.4,.06,(0,-.18,0),g,(math.pi/2,0,0)); poly(star(5,.32,.14),.1,(0,-.2,0),mat((255,240,170),.2,.5),.03)
    for x in (-.82,.82): box((.48,.18,.8),(x,-.02,0),g,.1); ball(.13,(x,-.14,0),mat(RED,.15),(1,.6,1))
    return dict(view=(0,-1,.08),scale=2.9)
@I('fire')
def _():
    f=lambda k:[(x*k,y*k) for x,y in [(0,-1),(.45,-.9),(.78,-.5),(.75,0),(.5,.35),(.42,.1),(.22,.6),(-.08,1.15),(-.12,.65),(-.4,.3),(-.5,.5),(-.75,.05),(-.78,-.45),(-.48,-.88)]]
    poly(f(1),.25,(0,.1,0),mat((255,92,16),.4,0,.4),.1); poly(f(.6),.25,(0,-.18,-.33),mat((255,206,50),.4,0,.5),.07); return dict(view=(0,-1,.05))
@I('calendar')
def _():
    box((1.6,.3,1.5),(0,0,-.1),mat(WHITE,.5),.1); box((1.62,.34,.46),(0,0,.5),mat(RED,.35),.1)
    for x in (-.45,.45): ring(.15,.06,(x,0,.8),mat(STEEL,.3,.6),(0,math.pi/2,0))
    poly(star(5,.42,.18),.12,(0,-.2,-.28),mat(GOLD,.3),.03)
@I('ticket')
def _():
    poly([(-1.1,-.55),(1.1,-.55),(1.1,-.2),(.95,0),(1.1,.2),(1.1,.55),(-1.1,.55),(-1.1,.2),(-.95,0),(-1.1,-.2)],.12,(0,0,0),mat(GOLD,.35),.05,(math.pi/2,-.2,0)); poly(star(5,.34,.15),.1,(0,-.14,0),mat(RED,.35),.03)
    return dict(view=(0,-1,.05))
@I('trophy')
def _():
    g=mat(GOLD,.22,.7); cyl(.35,.95,(0,0,.4),g,r2=.65); ball(.36,(0,0,-.05),g); cyl(.12,.5,(0,0,-.45),g); cyl(.45,.22,(0,0,-.75),mat(INK,.4))
    for x in (-.7,.7): ring(.28,.08,(x,0,.45),g,(math.pi/2,0,0))
    poly(star(5,.28,.12),.1,(0,-.6,.45),mat((255,244,190),.2),.02)
@I('gift')
def _():
    box((1.5,1.5,1.1),(0,0,-.25),mat(RED,.35),.08); box((1.64,1.64,.34),(0,0,.4),mat((236,50,52),.35),.08); g=mat(GOLD,.3); box((.34,1.7,1.14),(0,0,-.25),g,.03); box((1.7,.34,1.14),(0,0,-.25),g,.03); box((.36,1.72,.37),(0,0,.4),g,.03); box((1.72,.36,.37),(0,0,.4),g,.03)
    for x in (-.32,.32): ring(.26,.11,(x,0,.82),g,(math.pi/2,0,0),(1.2,.9,1))
    ball(.17,(0,0,.7),g); return dict(view=(.6,-1,.45),scale=3)
import glob
sheet(sorted(glob.glob('icons/*.png')),sys.argv[sys.argv.index('--')+1],220,7)
