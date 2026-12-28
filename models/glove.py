"""Original 4 oz training glove. Coordinates are expressed in the wrist frame in metres."""
import bpy, math, pathlib
from mathutils import Vector
from math import sin,cos,pi
out=pathlib.Path(__file__).parent
scene=bpy.data.scenes.new("Cagebound | MMA glove")
bpy.context.window.scene=scene
parts=[]
def finish(name, rgb, rough):
 m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.roughness=rough
 return m
hide=finish('Leather',(.012,.014,.021),.45)
edge=finish('Welt',(.049,.052,.06),.58)
stit=finish('Stitch',(.29,.27,.25),.8)
logo=finish('Bone',(.87,.86,.81),.65)
flesh=finish('Skin',(.51,.265,.14),.65)
def point(x,y,z):return Vector((x,-z,y))
def shaped(name,center,extent,m,p=.62,rot=0,tilt=0):
 def power(a):return math.copysign(abs(a)**p,a)
 verts=[];faces=[];segs=32;steps=18
 for i in range(steps+1):
  lat=-pi/2+pi*i/steps
  for j in range(segs):
   a=2*pi*j/segs
   x=extent[0]*power(cos(lat)*cos(a));y=extent[1]*power(sin(lat));z=extent[2]*power(cos(lat)*sin(a))
   x,y=x*cos(tilt)-y*sin(tilt),x*sin(tilt)+y*cos(tilt)
   y,z=y*cos(rot)-z*sin(rot),y*sin(rot)+z*cos(rot)
   verts.append((point(*center)+point(x,y,z))*.001)
   if i:
    k=(i-1)*segs+j;l=(i-1)*segs+(j+1)%segs
    faces.append((k,k+segs,l+segs,l))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
 ob=bpy.data.objects.new(name,mesh);scene.collection.objects.link(ob);ob.data.materials.append(m)
 for poly in mesh.polygons:poly.use_smooth=True
 parts.append(ob)
shaped('Palm',(0,49,-2),(46,56,31),flesh,.84)
shaped('Wrist closure',(0,4,0),(48,26,43),hide,.76)
shaped('Hook and loop strap',(0,4,36),(38,19,9),edge,.38)
for h in [-15,22]:shaped('Wrist seam',(0,h,1),(48.5,1.3,43),edge,.87)
shaped('Dorsal padding',(0,61,23),(54,53,22),hide,.59,.08)
shaped('Rolled knuckle welt',(0,101,12),(58.7,30,38),edge,.67,-.23)
shaped('Curved knuckle pad',(0,102,12),(58,35,42),hide,.68,-.24)
for i in range(4):
 x=(i-1.5)*25; short=[1,0,3,9][i]
 shaped('Finger loop',(x,94-short,-20),(13.1,21,17),hide,.71,.3)
 shaped('Rolled piping',(x,80-short,-27),(13.2,3,13),edge,.83,.3)
 shaped('Finger joint',(x,74-short,-32),(12,14,12),flesh,.84,.32)
 shaped('Curled fingertip',(x,64-short,-24),(11,11,11),flesh,.84,.76)
shaped('Thumb pad',(-43,46,-18),(17,34,19),hide,.74,-.46,.36)
shaped('Thumb joint',(-35,60,-40),(15,26,13),flesh,.86,-.35,-.84)
shaped('Thumb tip',(-19,71,-47),(15,11,11),flesh,.91)
for s in [-1,1]:
 for j in range(9):shaped('Stitch',(s*35,34+5*j,42+.32*j),(.58,1.65,.62),stit,.76)
for x in [-12,0,12]:shaped('Strike mark',(x,94,55.5),(3.5,11,1.9),logo,.32,-.06,-.32)
for ob in parts:ob.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
ob=bpy.context.object;ob.name='CB_MMA_04'
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.remove_doubles(threshold=.00001);bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Glove_v2.blend'))
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.light='STUDIO';scene.display.shading.color_type='MATERIAL'
scene.render.resolution_x=480;scene.render.resolution_y=480;scene.render.resolution_percentage=100
cam=bpy.data.objects.new('Review',bpy.data.cameras.new('Review'));scene.collection.objects.link(cam);scene.camera=cam
for name,pos in [('front',(0,-.48,.06)),('side',(-.48,0,.06)),('game',(-.31,-.34,.175)),('palm',(.11,.45,.10))]:
 cam.location=pos;cam.rotation_euler=(Vector((0,0,.057))-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.filepath=str(out/(name+'.png'));bpy.ops.render.render(write_still=True)
print('triangles',len(ob.data.loop_triangles))

