"""Build the editable segmented base mannequin and bake the same geometry for Godot."""
import bpy, math, json, pathlib
from mathutils import Vector
from math import sin,cos,pi,exp
base=pathlib.Path(__file__).parent
scene=bpy.data.scenes.new("Cagebound | Welterweight")
bpy.context.window.scene=scene
parts={}
materials={}
for key,rgb in dict(skin=(.47,.21,.115),cloth=(.015,.026,.06),glove=(.008,.009,.014),tape=(.01,.22,.85),hair=(.03,.016,.01)).items():
 m=bpy.data.materials.new(key);m.diffuse_color=(*rgb,1);materials[key]=m
arm=bpy.data.armatures.new("Striker")
rig=bpy.data.objects.new("Striker",arm)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode='EDIT')
def bone(name,a,b,parent=None):
 e=arm.edit_bones.new(name);e.head=a;e.tail=b
 if parent:e.parent=arm.edit_bones[parent]
bone("hips",(0,0,.89),(0,0,1.04))
bone("spine",(0,0,1.04),(0,0,1.47),"hips")
bone("head",(0,0,1.47),(0,0,1.8),"spine")
limbs=[]
for s in [-1,1]:
 tag='.L' if s<0 else '.R'
 for label,origin,end,parent in [
 ('arm',(.201*s,0,1.43),(.491*s,0,1.31),'spine'),
 ('forearm',(.491*s,0,1.31),(.753*s,-.067,1.31),'arm'+tag),
 ('hand',(.753*s,-.067,1.31),(.87*s,-.09,1.31),'forearm'+tag),
 ('thigh',(.098*s,0,.89),(.12*s,-.055,.454),'hips'),
 ('calf',(.12*s,-.055,.454),(.125*s,0,.06),'thigh'+tag),
 ('foot',(.125*s,0,.06),(.125*s,-.19,.04),'calf'+tag)]:
  bone(label+tag,origin,end,parent);limbs.append((label,tag,origin,end))
bpy.ops.object.mode_set(mode='OBJECT')
def part(name,profile,mat,org,bn,direction=(0,0,1)):
 n=32;vs=[];faces=[]
 for i,(h,w,d,off) in enumerate(profile):
  for j in range(n):
   a=2*pi*j/n;x=w*cos(a);y=d*sin(a)+off
   if name=='torso':
    y-=max(-sin(a),0)**3*(.021*exp(-((h-.42)/.07)**2-((abs(x)-.098)/.083)**2)+.009*exp(-((h-.22)/.14)**2-((abs(x)-.049)/.05)**2)*(.6+.4*cos(75*h)))
   vs.append((x,y,h))
   if i:
    k=(i-1)*n+j;l=(i-1)*n+(j+1)%n;faces.append((k,l,l+n,k+n))
 faces.extend([tuple(reversed(range(n))),tuple(range(len(vs)-n,len(vs)))])
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(vs,[],faces);mesh.update()
 ob=bpy.data.objects.new(name,mesh);scene.collection.objects.link(ob)
 ob.location=org;ob.rotation_euler=Vector(direction).to_track_quat('Z','Y').to_euler() if tuple(direction)!=(0,0,1) else (0,0,0)
 ob.data.materials.append(materials[mat])
 for p in mesh.polygons:p.use_smooth=True
 bpy.context.view_layer.update()
 mx=ob.matrix_world.copy();ob.parent=rig;ob.parent_type='BONE';ob.parent_bone=bn;ob.matrix_world=mx
 if name not in parts:
  mesh.calc_loop_triangles()
  parts[name]=dict(v=[[round(x,6),round(z,6),round(-y,6)] for x,y,z in vs],n=[[round(v.normal.x,6),round(v.normal.z,6),round(-v.normal.y,6)] for v in mesh.vertices],i=[j for tri in mesh.loop_triangles for j in reversed(tri.vertices)])
def prof(rows):return [tuple(x*.001 for x in (list(r)+[0])[:4]) for r in rows]
part('torso',prof([(0,157,110),(75,159,108),(125,148,103),(190,146,101),(260,161,111),(325,192,122),(380,207,129),(422,215,131),(470,219,118),(505,206,105),(535,159,91),(560,106,82),(580,76,71),(631,65,66,-12),(680,60,62,-21)]),'skin',(0,0,.935),'spine')
part('waist',prof([(-82,155,116),(-45,181,142),(10,192,146),(68,177,128),(121,167,119)]),'cloth',(0,0,.89),'hips')
part('band',prof([(85,176,129),(126,171,122)]),'tape',(0,0,.89),'hips')
part('skull',prof([(-126,41,58,-34),(-92,68,79,-19),(-42,87,96,-10),(10,91,104),(69,84,95),(99,64,76),(117,31,42),(121,4,8)]),'skin',(0,-.038,1.65),'head')
part('hair',prof([(50,92,105),(92,78,91),(120,45,57),(128,8,16)]),'hair',(0,-.038,1.65),'head')
rows={
'arm':[(-65,20,20),(-45,61,57),(0,85,79),(62,83,80),(109,71,68),(158,67,73),(195,65,72),(255,51,55),(307,45,47),(343,30,30),(355,6,6)],
'forearm':[(-33,23,20),(0,47,45),(55,57,58),(108,54,51),(170,43,40),(240,34,32),(279,34,32)],
'hand':[(-22,43,42),(21,54,56),(69,67,63),(106,62,54),(127,43,44),(136,16,20)],
'thigh':[(-44,66,79),(20,95,104),(124,95,101),(187,88,96),(247,82,84),(350,62,70),(430,55,59),(466,46,46),(487,11,11)],
'calf':[(-40,33,37),(0,56,59),(68,57,65),(122,63,74),(157,61,70),(221,48,55),(316,33,38),(398,32,39),(425,24,29)],
'foot':[(-55,18,21),(-29,36,39),(18,40,44),(77,43,35),(136,53,27),(178,49,22),(197,24,13)]}
for label,tag,a,b in limbs:
 d=Vector(b)-Vector(a)
 part(label,prof(rows[label]),'glove' if label=='hand' else 'skin',a,label+tag,d)
 if label=='thigh':
  part('trunks',prof([(-37,94,105),(50,104,121),(120,106,120),(186,105,114)]),'cloth',a,label+tag,d)
  part('hem',prof([(163,107,119),(188,107,117)]),'tape',a,label+tag,d)
 if label=='forearm':part('tape',prof([(211,44,43),(270,45,43)]),'tape',a,label+tag,d)
(base.parent/'striker.json').write_text(json.dumps(parts,separators=(',',':')))
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(base/'Striker.blend'))
print("STRIKER",len(arm.bones),len(parts),len(scene.objects))
