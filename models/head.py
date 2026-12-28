"""Build the Striker head in millimetres, relative to the neck attachment."""
import bpy, math, pathlib, random
from math import sin,cos,pi,exp,sqrt
from mathutils import Vector
out=pathlib.Path(__file__).parent
scene=bpy.data.scenes.new('Cagebound | Craniofacial study')
bpy.context.window.scene=scene
parts=[]
def finish(name, rgb, rough=.66):
 m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.roughness=rough
 m.use_nodes=True;bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*rgb,1);bs.inputs['Roughness'].default_value=rough
 return m
skin=finish("Dermis",(.52,.245,.146))
lip=finish("Vermilion",(.30,.11,.08))
lash=finish("Crease",(.044,.014,.009))
hair=finish("Crop",(.019,.011,.008),.9)
brow=finish("Brow",(.04,.023,.013))
eye=finish("Sclera",(.75,.655,.566),.38)
iris=finish("Iris",(.065,.037,.018),.25)
black=finish("Pupil",(.004,.003,.003),.2)
shine=finish('Highlight',(.95,.92,.89),.15)
ear=finish('Concha',(.30,.098,.064))
def shape(name,v,faces,mat):
 mesh=bpy.data.meshes.new(name);mesh.from_pydata([Vector(x)*.001 for x in v],[],faces);mesh.update()
 ob=bpy.data.objects.new(name,mesh);scene.collection.objects.link(ob);mesh.materials.append(mat)
 for p in mesh.polygons:p.use_smooth=True
 parts.append(ob)
def grid(name,fn,n,m,mat,wrap=False):
 vs=[];faces=[]
 for j in range(m+1):
  for i in range(n):
   vs.append(fn(i/(n if wrap else n-1),j/m))
   if j and (wrap or i<n-1):
    a=(j-1)*n+i;b=(j-1)*n+(i+1)%n;faces.append((a,a+n,b+n,b))
 shape(name,vs,faces,mat)
def oval(name,c,r,mat,slant=0,n=24):
 def pt(u,v):
  a=u*2*pi;t=(v-.5)*pi
  x=r[0]*sin(a)*cos(t)
  return c[0]+x,c[1]+r[1]*cos(a)*cos(t),c[2]+r[2]*sin(t)+x*slant
 grid(name,pt,n,14,mat,True)
def G(d,w):return exp(-(d/w)**2)
profile=[(-127,1,1,54),(-123,25,29,53),(-113,44,55,32),(-98,59,73,14),(-83,68,82,6),(-58,70,91,0),(-32,75,99,-6),(-10,78,101,-7),(12,78,107,-8),(35,79,107,-10),(58,77,102,-11),(76,73,95,-12),(94,60,78,-14),(108,39,56,-14),(117,14,24,-15),(119,0,0,-15)]
def skull(a,h):
 for l,r in zip(profile,profile[1:]):
  if l[0]<=h<=r[0]:break
 t=(h-l[0])/(r[0]-l[0])
 w,d,cy=[l[i]+(r[i]-l[i])*t for i in (1,2,3)]
 x=w*sin(a);y=cy+d*cos(a);q=abs(x)
 if cos(a)>0:
  y+=cos(a)**.67*(9*G(q-46,23)*G(h+29,18)-7*G(q-32,18)*G(h+9,10)+7*G(q-30,24)*G(h-4-.12*q,8)+7*G(q,35)*G(h+66,20)+9*G(q,27)*G(h+105,13)+19*G(q,10)*G(h+20,29)+22*G(q,13)*G(h+40,11)+12*G(q-12,7)*G(h+44,7)-4*G(q,5)*G(h+57,8))
 return x,y,h
def depth(x,h):
 a=0.;lo=-pi/2;hi=pi/2
 for i in range(14):
  a=(lo+hi)*.5
  if skull(a,h)[0]<x:lo=a
  else:hi=a
 return skull(a,h)[1]
grid('Face',lambda u,v: skull(2*pi*u,-127+246*v),160,146,skin,True)
def cap(u,v):
 a=2*pi*u
 start=-34+52*G(abs(sin(a))-1,.16)+90*min(1,max(0,cos(a))*1.36)**2.4-3*cos(6*a)+2*cos(12*a)
 h=start+(119-start)*v
 x,y,z=skull(a,h)
 fuzz=1.5+1.4*abs(sin(a*41+v*5))+.55*cos(a*89)
 return x+sin(a)*fuzz*(1-v),y+cos(a)*fuzz*(1-v),z+v*8
grid('Fade',cap,192,42,hair,True)
for s in [-1,1]:
 oval('Helix',(s*76,-3,-23),(13,17,29),skin,s*.26)
 oval('Concha',(s*87,-1,-22),(3,11,18),ear)
 oval('Ear fold',(s*89,2,-23),(1.8,5,11),skin)
 oval('Tragus',(s*86,9,-29),(4,5,7),skin)
 oval('Nostril',(s*10,depth(10,-48)-.5,-48),(4.1,2.4,1.9),lash,-s*.2)
 def strip(name,x1,x2,center,half,relief,mat):
  def pt(u,v):
   x=x1+(x2-x1)*u;h=center(u)+half(u)*(2*v-1);y=depth(x,h)+.45+relief*sin(pi*v)*sin(pi*u)
   return x*s,y,h
  grid(name,pt,40,9,mat)
 strip('Eyebrow',11,58,lambda u:-.2+6*sin(u*pi*.82)+u*1.6,lambda u:3.1*(1-u*.8)+.45,1.8,brow)
 strip('Lash line',15,48,lambda u:-10+3*u,lambda u:5*sin(pi*u)**.7,1.9,lash)
 strip('Eye',16,47,lambda u:-10.3+3*u,lambda u:3.65*sin(pi*u)**.8,2.4,eye)
 strip('Lower lid',16,49,lambda u:-11+3*u-5*sin(pi*u),lambda u:1.55*sin(pi*u),2,skin)
 strip('Upper lid',14,50,lambda u:-9+3*u+5*sin(pi*u),lambda u:1.5*sin(pi*u),1.7,skin)
 y=depth(31,-9)
 oval('Iris',(s*30,y+2.55,-9),(4.6,1.7,4.0),iris)
 oval('Pupil',(s*30,y+4,-9),(2.4,1.0,2.5),black)
 oval('Catchlight',(s*30+1,y+5,-7.7),(.72,.5,.75),shine,n=10)
 strip('Top lip',0,26,lambda u:-68+1.3*G(u-.23,.22)-u*2,lambda u:3.5*(1-u**2),3.7,lip)
 strip('Bottom lip',0,24,lambda u:-75+4*u,lambda u:4*(1-u**2),4,lip)
 strip('Mouth',0,26,lambda u:-71+.85*sin(u*pi),lambda u:.84,2,lash)
def beard(u,v):
 a=(u-.5)*pi*1.07
 h=-125+(38+78*abs(sin(a))**4+11*G(abs(a)-.62,.35))*v
 x,y,z=skull(a,h);return x+1.25*sin(a),y+1.25*cos(a),z
grid('Jaw stubble',beard,98,36,brow)
for s in [-1,1]:
 strip('Moustache',0,30,lambda u:-58-10*u**2,lambda u:3+1.4*sin(u*pi),1.2,brow)
 strip('Eyelid fold',16,47,lambda u:-7+3*u+5*sin(pi*u),lambda u:.4*sin(pi*u),1,ear)

for ob in parts:ob.select_set(True)
bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
ob=bpy.context.object;ob.name='CB_Head'
for m in ob.data.materials:m.use_backface_culling=False
bpy.ops.wm.save_as_mainfile(filepath=str(out/'FighterHead.blend'))
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.light='STUDIO';scene.display.shading.color_type='MATERIAL'
scene.render.resolution_x=480;scene.render.resolution_y=480;scene.render.resolution_percentage=100
cam=bpy.data.objects.new('Review',bpy.data.cameras.new('Review'));scene.collection.objects.link(cam);scene.camera=cam
for name,pos in [('headfront',(0,.48,0)),('headside',(.48,0,0)),('headgame',(-.4,.28,.05))]:
 cam.location=pos;cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.filepath=str(out/(name+'.png'));bpy.ops.render.render(write_still=True)
print('triangles',len(ob.data.loop_triangles))
