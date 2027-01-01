"""Run blender -b models/Striker.blend --python-exit-code 1 -P models/athlete.py.
Upper body in millimetres. Original bone parenting, scale and pivots are retained.
The continuous lower-body skin is generated separately by tools/lower_body.mjs.
"""
import bpy
from pathlib import Path
from math import sin, cos, exp, pi, tanh

root = Path(__file__).resolve().parents[1]
rig = bpy.context.scene.objects["Striker"]
assert rig.type == 'ARMATURE' and len(rig.data.bones) == 15

# Longitudinal position, half width, depth. +Y in Blender faces -Z in Godot.
profiles = {
    'torso': [(0,157,110),(75,159,108),(125,148,103),(175,144,99),
              (230,151,104),(280,166,113),(335,192,122),(385,211,129),
              (430,220,132),(475,226,119),(504,207,105),(536,152,90),
              (570,92,76),(595,72,70),(635,65,66),(680,60,62)],
    'arm': [(-65,20,20),(-45,64,61),(0,91,86),(46,93,89),(86,84,81),
            (126,73,71),(179,71,75),(213,65,69),(266,51,51),(308,45,46),
            (342,29,30),(355,6,6)],
    'forearm': [(-33,23,20),(0,46,46),(36,57,56),(77,60,59),
                (123,54,49),(177,43,38),(234,34,32),(279,34,32)]
}

def bell(x, center, spread):
    return exp(-((x-center)/spread)**2)

def section(rows, i, t, k):
    # Hermite interpolation with tangents in the actual vertical spacing.
    def slope(j):
        a,b = rows[max(j-1,0)], rows[min(j+1,len(rows)-1)]
        return (b[k]-a[k])/(b[0]-a[0])
    a,b = rows[i:i+2]
    return (a[k]+(b[k]-a[k])*t*t*(3-2*t)
            +(b[0]-a[0])*t*(1-t)*((1-t)*slope(i)-t*slope(i+1)))

def contour(name, h, w, d, a):
    c,s = cos(a),sin(a)
    x,y = w*c,d*s
    u = abs(x)
    g = lambda z,r: bell(h,z,r)
    if name == 'torso':
        front,back = max(s,0),max(-s,0)
        # Paired pecs, lower fold and curved collarbone.
        relief = 27*bell(u,89,82)*g(419+0.12*u,55)
        relief -= 6*bell(u,80,87)*g(368+.0009*(u-75)**2,11)
        relief -= 5*bell(u,0,13)*g(421,62)
        relief += 5*g(497+.09*u,10)*bell(u,92,79)
        # Abdominal columns taper towards the waistband. Stagger the tendons.
        z = h+4*tanh(x/12)+.0027*(u-31)**2
        relief += bell(u,46,39)*sum(v*bell(z,p,r) for p,r,v in
                                   [(150,41,12),(218,31,15),(277,30,16),(333,26,15)])
        relief -= 3*bell(u,0,9)*g(257,102)
        relief += 8*bell(u,113,28)*g(222+.56*(u-90),73)
        relief += 4*bell(u,142,36)*sum(g(p+.6*(u-135),16) for p in (298,332,366))
        y += front**1.5*relief
        y -= back**1.5*(13*bell(u,107,61)*g(410,85)+8*bell(u,39,26)*g(263,114)-5*bell(u,0,12)*g(373,135))
        x *= 1+.038*g(345,71)*back
        y -= max(0,h-580)*.21
    else:
        # In the arm solver local +Z faces the inside of the elbow.
        flex,ext = max(-s,0),max(s,0)
        if name == 'arm':
            y += 12*ext**2*g(151,79)-14*flex**2*g(185,58)
            x *= 1+.08*g(60,47)-.046*g(127,23)+.045*g(205,46)
            y += 5*g(304,24)
        else:
            x *= 1+.072*g(94-24*s,55)
            y -= 6*flex*g(74,49)
    return x*.001,y*.001,h*.001

bpy.ops.object.select_all(action='DESELECT')
rig.select_set(True)
for name,rows in profiles.items():
    count = 80 if name=='torso' else 48
    verts,faces = [],[]
    for i in range(len(rows)-1):
        steps = max(3,round((rows[i+1][0]-rows[i][0])/7))
        for j in range(steps+int(i==len(rows)-2)):
            dim = [section(rows,i,j/steps,k) for k in range(3)]
            start = len(verts)
            for q in range(count):
                verts.append(contour(name,*dim,2*pi*q/count))
                if start:
                    a,b = start+q,start+(q+1)%count
                    faces.append((a-count,b-count,b,a))
    faces.extend([tuple(reversed(range(count))),tuple(range(len(verts)-count,len(verts)))])
    assert all(abs(y)<.19 for x,y,z in verts)
    mesh = bpy.data.meshes.new("Athlete_"+name)
    mesh.from_pydata(verts,[],faces)
    assert not mesh.validate()
    for poly in mesh.polygons:
        poly.use_smooth = len(poly.vertices)==4
    mesh.update()
    targets = [o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.split('.')[0]==name and o.parent==rig]
    assert len(targets)==(1 if name=='torso' else 2)
    if name == 'torso':
        # Soft occlusion in the sternum, lower pec fold and tendinous grooves.
        ao = mesh.color_attributes.new(name="Relief",type='FLOAT_COLOR',domain='POINT')
        for index,(x,y,z) in enumerate(verts):
            u,h = abs(x)*1000,z*1000
            front = min(1,max(0,y/.085))
            column = bell(u,43,53)
            t = h+4*tanh(x/.012)+.0027*(u-31)**2
            shade = .21*bell(u,86,87)*bell(h,367+.0009*(u-75)**2,16)
            shade += .16*bell(u,0,13)*bell(h,401,80)
            shade += .095*bell(u,0,10)*bell(h,248,118)
            shade += .095*column*sum(bell(t,p,11) for p in (185,247,306))
            shade += .081*bell(u,85+.12*(h-240),20)*bell(h,243,92)
            tone = 1-front*shade*.85
            ao.data[index].color = (tone,tone,tone,1)
    mesh.materials.append(targets[0].data.materials[0])
    for ob in targets:
        ob.data = mesh
        ob.select_set(True)
    print(name,len(verts),[o.parent_bone for o in targets])

bpy.ops.wm.save_as_mainfile(filepath=str(root/'models/Athlete.blend'),copy=True)
bpy.ops.export_scene.gltf(filepath=str(root/'athlete.glb'),use_selection=True,use_active_scene=True,
                          export_vertex_color="ACTIVE",export_animations=False,export_yup=True)
