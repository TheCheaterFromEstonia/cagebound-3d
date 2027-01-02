"""Blender background build. Rigid, flat-shaded hair pieces in the CB_Head local frame."""
from pathlib import Path
import math, random, ast
from math import sin, cos, pi, exp, sqrt
from mathutils import Vector
import bpy, bmesh

root=Path(__file__).resolve().parents[1]
# Use the skull cross sections, without running crop.py or writing the rig.
src=(root/'models/crop.py').read_text(encoding="utf-8")
profile=ast.literal_eval(next(line.split('=',1)[1] for line in src.splitlines() if line.startswith('profile=')))
scene=bpy.data.scenes.new("Hair catalog")
bpy.context.window.scene=scene
def cranial(a,h):
    for l,r in zip(profile,profile[1:]):
        if l[0]<=h<=r[0]: break
    t=(h-l[0])/(r[0]-l[0])
    w,d,cy=[l[i]+(r[i]-l[i])*t for i in (1,2,3)]
    return Vector((w*sin(a),cy+d*cos(a),h))

def ring(rows):
    n=len(rows[0])
    start=len(verts)
    for row in rows:
        verts.extend(row)
    for j in range(len(rows)-1):
        for i in range(n):
            a=start+j*n+i
            b=start+j*n+(i+1)%n
            faces.append((a,b,b+n,a+n))
    faces.append(tuple(reversed(range(start,start+n))))
    faces.append(tuple(range(len(verts)-n,len(verts))))

def lock(pts,w,h,axis=(1,0,0),steps=7):
    a,b,c,d=map(Vector,pts)
    rows=[]
    for j in range(steps+1):
        t=j/steps
        u=1-t
        center=a*u**3+3*b*t*u*u+3*c*t*t*u+d*t**3
        tang=((b-a)*u*u+(c-b)*2*t*u+(d-c)*t*t).normalized()
        n=tang.cross(Vector(axis)).normalized()
        side=n.cross(tang)
        scale=.05+sin((.12+.88*t)*pi)**.62
        rows.append([center+scale*(side*w*cos(i*pi/3)+n*h*sin(i*pi/3)) for i in range(6)])
    ring(rows)

def ball(x,y,z,w,d,h):
    ring([[Vector((x+w*cos(t)*cos(a*pi/4),y+d*cos(t)*sin(a*pi/4),z+h*sin(t))) for a in range(8)] for t in [-1.52,-.76,0,.76,1.52]])

def build(k):
    random.seed(k)
    rows=[]
    for j in range(10):
        row=[]
        t=j/9
        for i in range(28):
            a=2*pi*i/28
            top=42+20*max(0,cos(a))**2
            if k in [6,8,11,13,16,19,21]: top-=15*(1-cos(a))
            h=top+(118.9-top)*t
            v=cranial(a,h)
            bulk={8:13,10:14,13:10,16:14,19:12,20:12}.get(k,4)
            pad=(3+bulk*sin(pi*t*.8))*(1-t**4)
            v+=Vector((sin(a)*pad,cos(a)*pad,t*(bulk+3)))
            if k==10: v.z+=22*sin(t*pi*.6)
            if k==17: v.z+=23*exp(-((v.x/30)**2))*t
            if k==12: v.z+=28*exp(-((v.x/22)**2))*t
            row.append(v)
        rows.append(row)
    ring(rows)
    if k in (6,8,13,19): # curtains, side part and surfer
        for sign in (-1,1):
            for i in range(9):
                y=84-i*19
                mid=0 if k!=13 else -32
                length={6:40,8:-1,13:44,19:21}[k]+i*2+random.randrange(-7,7)
                if k==19: length+=12*sin(i*3)
                z=117-y*y*.0045
                lock([(mid+sign*3,y-10,z-16),(mid+sign*18,y+12,z+38+random.randrange(-4,7)),(sign*97,y+5,z+15),(sign*(76+7*sin(i)),y-14+random.randrange(-13,10),length)],22,21,(0,1,0))
    if k in (7,9,11,15,17,21): # slick back, quiff, topknot, braids, hawk, mullet
        for i in range(-4,5):
            if k==17 and abs(i)>1: continue
            x=i*15
            fall=abs(i)**2*2.7
            lift=29 if k==9 else (9 if k==17 else -9)
            end=34 if k!=11 else 88
            curve=[(x,82-fall*.55,58),(x*1.14,109-fall,164-fall+lift),(x*1.24,-72,158-fall),(x*.95,-123+fall,end)]
            lock(curve,13 if k!=15 else 7,21 if k!=15 else 10)
            if k==15:
                # Keep the braid segments on the same curve as the strand.
                a,b,c,d=map(Vector,curve)
                for j in range(15):
                    t=(j+2)/19
                    u=1-t
                    p=a*u**3+3*b*t*u*u+3*c*t*t*u+d*t**3
                    ball(p.x+(-1)**j*2,p.y,p.z,6,9,10)
        if k==11:
            ball(0,-88,130,43,47,37)
            ball(0,-111,126,37,29,30)
        if k==21:
            for i in range(-5,6):
                x=i*14
                lock([(x,-82,60),(x,-132,34),(x,-122,-45),(x,-113+abs(x)*.39,-85+random.randrange(30))],14,18)
    if k in (10,16,20):
        if k==10:
            ring([[Vector((w*sin(i*pi/10),-10+d*cos(i*pi/10),z+random.uniform(-2,2))) for i in range(20)] for z,w,d in [(45,66,79),(88,82,100),(142,78,97),(151,64,76)]])
        else:
            for j in range(6):
                a0=(j+.2)*pi/12
                count=round(23*cos(a0))
                for i in range(count):
                    a=(i+.5*j)*2*pi/count
                    s=cos(a0)
                    z=36+101*sin(a0)
                    r=random.uniform(18,26) if k==16 else random.uniform(13,20)
                    ball(s*89*sin(a),s*108*cos(a)-11,z+random.randrange(-8,8),r,r,r)
    if k in (12,14,18,20):
        for i in range(-5,6):
            x=i*13
            if k==12:
                lock([(0,x,62),(1,x,124),(1,x-21,159),(1,x-29,163-abs(x)*.25+random.randint(-4,7))],17,20)
            elif k==18:
                lock([(x,53,102),(x+18,94,105),(x+7,96-abs(x)*.29,62),(x-10,98-abs(x)*.36,random.randint(18,47))],12,14)
            elif k==14:
                lock([(x,53,87),(x+6,91,92),(x+7,94-abs(x)*.31,70),(x+4,90-abs(x)*.32,random.randint(45,55))],11,9)
            else:
                lock([(x,42,98),(x-13,97,109),(x-18,102,71),(x-9,91-abs(x)*.31,random.randint(30,60))],13,16)
    name='Cut%02d'%k
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([v*.001 for v in verts],[],faces)
    mesh.update()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    assert not mesh.validate(),name
    scene.collection.objects.link(bpy.data.objects.new(name,mesh))

for k in range(6,22):
    verts,faces=[],[]
    build(k)
bpy.ops.export_scene.gltf(filepath=str(root/'haircuts.glb'),use_active_scene=True,export_animations=False)
print('Hair catalog:',len(scene.objects),'styles')
