"""Blender -b --factory-startup --python-exit-code 1 -P models/legs.py

Build the editable lower limb skin in the bind pose used by lower_body.gd.
Dimensions in mm, +Y toward toes, hip at origin. Only the new scene is exported.
"""
import bpy
import bmesh
from math import cos, sin, exp, pi, copysign
from pathlib import Path

root = Path(__file__).resolve().parents[1]
scene = bpy.data.scenes.new("Cagebound | Lower limbs")
bpy.context.window.scene = scene
arm = bpy.data.armatures.new("Striker lower")
rig = bpy.data.objects.new("Lower",arm)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
sides = [(-1,'.L'),(1,'.R')]
for sign, suffix in sides:
    parent = None
    for name,height,end,reach in [('thigh',0,442,0),('calf',442,852,0),('foot',852,896,178)]:
        bone = arm.edit_bones.new(name+suffix)
        bone.head = (.098*sign,0,-height*.001)
        bone.tail = (.098*sign,reach*.001,-end*.001)
        bone.parent = parent
        bone.use_connect = parent is not None
        parent = bone
bpy.ops.object.mode_set(mode='OBJECT')

# Asymmetric cross sections. Height down from hip, inner and outer radii,
# anterior and posterior depth, offset to outside, fraction on the shin.
profile = [
    (145,81,82,91,89,0,0),(176,87,87,97,93,0,0),
    (204,89,91,100,94,0,0),(239,85,91,96,88,1,0),
    (278,78,87,88,81,2,0),(310,74,78,82,73,3,0),
    (343,70,68,73,65,3,0),(367,67,61,67,57,1,0),
    (389,58,56,62,47,0,.03),(408,52,54,60,45,0,.13),
    (425,55,54,64,44,0,.31),(441,55,54,63,42,0,.5),
    (457,52,52,57,41,0,.7),(471,48,49,53,43,1,.87),
    (489,46,49,51,50,2,.98),(512,48,53,49,60,3,1),
    (541,55,58,48,77,2,1),(568,58,57,46,81,0,1),
    (595,58,54,43,81,-1,1),(619,55,50,41,76,-2,1),
    (646,50,46,39,69,-2,1),(683,42,40,36,56,-1,1),
    (722,32,34,32,44,0,1),(760,28,30,30,38,1,1),
    (785,27,28,29,36,1,1),(801,29,29,30,36,1,1)
]
verts, polygons, weights, colors = [], [], [], []
nails = set()
N = 40

def g(x,center,width):
    return exp(-((x-center)/width)**2)

def ring(row, previous=None):
    if previous:
        assert len(row)==len(previous)
        for k in range(len(row)):
            polygons.append((previous[k-1],previous[k],row[k],row[k-1]))
    return row

def curve(t,power):
    return copysign(abs(t)**power,t)

for side,tag in sides:
    def vertex(x,y,z,shin=1,foot=1,shade=1):
        # z relative to ankle. Mirrored geometry keeps both halluces medial.
        verts.append(((98+x)*side*.001,y*.001,(z-852)*.001))
        weights.append((tag,1-shin,shin-foot,foot))
        colors.append((shade,shade,shade,1))
        return len(verts)-1

    last = None
    for h,inside,outside,front,back,offset,shin in profile:
        row = []
        for j in range(N):
            a = 2*pi*j/N
            c,f = cos(a),sin(a)
            x = offset+c*(outside if c>0 else inside)
            y = f*(front if f>0 else back)
            # Lateralis peaks nearer the hip than the inner teardrop.
            lateral = g(c,.77,.39)*g(h,281,62)
            medial = g(c,-.68,.37)*g(h,363,36)
            rectus = g(c,.07,.35)*g(h,275,79)
            cap = g(c,0,.49)*g(h,436,23)
            ridge = g(c,-.21,.23)*g(h,575,116)
            relief = max(f,0)*(11*lateral+14*medial+9*rectus+11*cap+6*ridge)
            # Offset heads of gastrocnemius, flatten the shin and narrow the tendon.
            relief += max(-f,0)*(7*g(h,591,55)*g(c,-.52,.38)
                                  +6*g(h,555,47)*g(c,.53,.42))
            relief += 5*g(h,755,55)*max(-f,0)**10
            x += relief*c
            y += relief*f
            shade = 1-.08*g(h,466,12)*max(0,f)**4-.07*g(h,435,23)*max(0,-f)**2
            shade -= .055*max(f,0)*g(h,330,60)*g(c,-.4,.15)
            shade -= .13*g(h,167,31)
            shade -= .10*g(h,303,79)*g(c,.46+.001*(h-312),.14)*max(f,0)
            shade -= .08*g(h,363,55)*g(c,-.38+.002*(h-358),.14)*max(f,0)
            shade -= .095*g(h,461,18)*g(abs(c),.5,.29)*max(f,0)
            shade -= .085*g(h,557,72)*g(c,.43,.16)*max(f,0)
            shade -= .065*g(h,591,51)*g(c,.1,.18)*max(-f,0)
            shade -= .09*g(h,660+34*c,45)*max(-f,0)
            row.append(vertex(x,y,852-h,shin,0,shade))
        last = ring(row,last)
    # Turn successive loops around the heel into the instep. Each pair of
    # y,z values defines dorsal and plantar limits in the sagittal plane.
    for width,shift,fy,fz,by,bz,blend,arch in [
        (31,0,32,40,-37,37,.05,0),(34,0,34,30,-40,26,.17,0),
        (34,0,36,20,-45,15,.35,0),(31,0,40,13,-53,4,.63,0),
        (32,0,46,8,-61,-11,.86,0),(35,0,53,7,-66,-27,.96,0),
        (37,1,61,3,-58,-40,1,0),(38,2,69,1,-37,-45,1,0),
        (39,3,76,-1,-7,-45,1,1),(40,4,82,-3,26,-44,1,7),
        (42,5,89,-6,55,-43,1,14),(46,4,98,-10,79,-43,1,11),
        (50,2,108,-11,99,-44,1,5),(54,-1,119,-12,118,-44,1,1),
        (55,-2,128,-13,128,-44,1,0)
    ]:
        row = []
        for j in range(N):
            a = 2*pi*j/N
            c,f = cos(a),sin(a)
            q = (curve(f,.70 if blend==1 else 1)+1)/2
            x = shift+width*c
            y = by+(fy-by)*q
            z = bz+(fz-bz)*q
            # Inner ankle higher, outside ankle lower. Medial arch and tendons.
            x += c**7*5*g(z,17-6*c,10)*g(y,-4,18)
            z += arch*g(c,-.46,.65)*(1-q)
            z += q*g(y,103,34)*(1.7*g(c,-.46,.1)+1.4*g(c,.08,.08))
            y -= max(0,c)*max(0,y-90)*.22
            row.append(vertex(x,y,z,foot=blend,shade=1-.12*(1-q)*blend))
        last = ring(row,last)

    # A shared web between adjacent toes. Two semicircles of twenty
    # edges each, split at the same four vertices above and below.
    limits = [0,5,8,11,14,20]
    borders = [51,35,17,-3,-24,-55]
    webs = [131,140,149,154,158,158]
    row = []
    for j in range(N):
        idx = min(j,N-j)
        k = next(i for i in range(5) if limits[i+1]>=idx)
        t = (idx-limits[k])/(limits[k+1]-limits[k])
        x = borders[k]*(1-t)+borders[k+1]*t
        y = webs[k]*(1-t)+webs[k+1]*t
        z = -29+curve(sin(pi*idx/20),.46)*(13 if j<20 else -15)
        row.append(vertex(x,y,z,shade=.88 if j>=20 else .96))
    ring(row,last)

    # Little toe to big toe. Adjacent toe roots share the vertical web edge.
    for toe,(start,end) in enumerate(zip(limits,limits[1:])):
        last = row[start:end+1]+[row[-j] for j in range(min(end,19),max(start,1)-1,-1)]
        x0 = (borders[toe]+borders[toe+1])/2
        y0 = (webs[toe]+webs[toe+1])/2
        length = [158,169,180,192,200][toe]-y0
        radius = [8.1,9.0,9.95,10.55,15.2][toe]
        for t,r in [(.10,1.05),(.25,1.01),(.40,.97),(.49,.99),(.57,.98),(.69,1),(.80,.98),(.92,.84),(1,.39)]:
            nxt = []
            for j in range(len(last)):
                a = 2*pi*(j+(.5 if start else 0))/len(last)
                c,f = cos(a),sin(a)
                x = x0+radius*c*r+t*[-3,-1.7,-.7,.3,1.8][toe]
                y = y0+length*t
                depth = (radius*.61+4.4)*r
                z = -44+radius*.61+4.4+depth*curve(f,.77)+1.3*g(t,.38,.16)
                z += max(0,y-178)*.29
                shade = .98-.21*g(t,.12,.17)-.11*g(t,.49,.064)-.12*abs(c)**4
                if f>.54 and .57<=t<1:
                    z += .9
                    shade += .12 if t>.57 else .07
                nxt.append(vertex(x,y,z,shade=shade))
            # Nail beds are part of the toe surface. Select top-facing quads
            # before subdivision so they follow the same skin, even in a kick.
            if .69 <= t <= .92:
                for k in range(len(nxt)):
                    a = 2*pi*(k-(.5 if start==0 else 0))/len(nxt)
                    if sin(a)>.78:
                        nails.add(len(polygons)+k)
            last = ring(nxt,last)
        polygons.append(tuple(last))

mesh = bpy.data.meshes.new("Legs")
mesh.from_pydata(verts,[],polygons)
for mat in ["LegSkin","Nails"]:
    mesh.materials.append(bpy.data.materials.new(mat))
for index in nails:
    mesh.polygons[index].material_index = 1
assert not mesh.validate()
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
assert sum(e.is_boundary for e in bm.edges)==2*N
assert all(e.is_boundary or e.is_manifold for e in bm.edges)
bm.to_mesh(mesh)
bm.free()
for face in mesh.polygons:
    face.use_smooth = True
colors_attr = mesh.color_attributes.new(name="Relief",type='FLOAT_COLOR',domain='POINT')
for i,col in enumerate(colors):
    colors_attr.data[i].color = col
obj = bpy.data.objects.new("Legs",mesh)
scene.collection.objects.link(obj)
obj.parent = rig
groups = {b.name:obj.vertex_groups.new(name=b.name) for b in arm.bones}
for i,(suffix,*influences) in enumerate(weights):
    for name,w in zip(('thigh','calf','foot'),influences):
        if w>0:
            groups[name+suffix].add([i],w,'REPLACE')
sub = obj.modifiers.new("Anatomical smoothing",'SUBSURF')
sub.levels = sub.render_levels = 1
obj.modifiers.new("Striker",'ARMATURE').object = rig
obj.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active=obj
bpy.ops.wm.save_as_mainfile(filepath=str(root/'models/Lower.blend'),copy=True)
bpy.ops.object.modifier_apply(modifier=sub.name)
# Subdivision can leave unit weights one floating point step above 1.
for v in mesh.vertices:
    total = sum(g.weight for g in v.groups)
    assert abs(total-1)<1e-5
    for group in v.groups:
        group.weight /= total
assert not mesh.validate(verbose=True)
print("Legs",len(mesh.vertices),len(mesh.polygons),"faces")
bpy.ops.export_scene.gltf(filepath=str(root/'legs.glb'),use_selection=True,use_active_scene=True,
                          export_vertex_color="ACTIVE",export_animations=False,export_yup=True)
