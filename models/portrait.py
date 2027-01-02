"""Blender 5 background build of a rigid head in Striker's head-local frame.

Run with --background --factory-startup --python models/portrait.py
for a clay study, then append -- --export for the runtime mesh.
The original head, hair and skeleton files remain untouched.
"""
import ast
import sys
from math import cos, exp, pi, sin, sqrt
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
# Preserve the exact upper skull under the existing fade and hair catalog.
lines = (ROOT / 'models/crop.py').read_text(encoding='utf-8').splitlines()
skull = ast.literal_eval(next(row.split('=', 1)[1] for row in lines if row.startswith('profile=')))
# Height, half width, depth radius, forward offset in millimetres.
sections = [
    (-119, 0, 0, 66), (-117, 18, 19, 65), (-112, 31, 32, 60),
    (-104, 43, 50, 41), (-95, 54, 62, 29), (-83, 62, 74, 18),
    (-70, 65, 83, 10), (-50, 69, 92, 1), (-34, 73, 99, -5),
    (-19, 76, 103, -8), (0, 77, 105, -9), (12, 78, 107, -10),
] + [row for row in skull if row[0] >= 35]


def ramp(a, b, x):
    u = min(1., max(0., (x-a)/(b-a)))
    return u*u*(3.-2.*u)


def weight(d, w):
    return exp(-(d/w)**2)


def sample(rows, z, smooth):
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        if z <= b[0]:
            break
    dz = b[0]-a[0]
    t = (z-a[0])/dz
    if not smooth:
        return [a[j]+(b[j]-a[j])*t for j in (1, 2, 3)]
    p, q = rows[max(0, i-1)], rows[min(i+2, len(rows)-1)]
    def hermite(j):
        m0 = dz*(b[j]-p[j])/(b[0]-p[0])
        m1 = dz*(q[j]-a[j])/(q[0]-a[0])
        return a[j]+t*(m0+t*(3*(b[j]-a[j])-2*m0-m1+t*(2*(a[j]-b[j])+m0+m1)))
    return [hermite(j) for j in (1, 2, 3)]


def relief(x, z):
    """Continuous orbital rim, lid rolls, malar pad, nose, lips and chin."""
    q = abs(x)
    u = (q-32.)/16.
    a = z + 9. - 1.15*u
    arch = max(0., 1.-u*u)
    v = z+67.5 + 2.4*(q/28.)**2 - .5*weight(q-7., 4.)
    def g(cx, cz, w, h):
        return weight(q-cx, w)*weight(z-cz, h)
    # Round off the corners of the orbit and seat the eyes beneath the brow.
    y = -10.0*g(32, -8, 24, 14) + 4.5*g(30, 6, 27, 8)
    y += 4.7*weight(u, .94)*weight(a, 6.2)
    y += 1.3*arch*weight(a-4.1*arch, 1.7)
    y += 1.4*arch*weight(a+4.0*arch, 2.)
    y -= 1.1*g(30, -18, 16, 3.)
    y += 7.0*g(48, -27, 22, 17) - 2.4*g(52, -53, 17, 18)
    y += 2.7*g(58, -75, 16, 19)
    # Bridge, tip, wings, alar grooves and columella.
    y += 11.*g(0, -23, 10, 24) + 13.*g(0, -39, 12.5, 11)
    y += 8.6*g(12.5, -42, 6.5, 6.6) + 3.5*g(0, -46, 4., 7.)
    y -= 2.4*g(18, -44, 3, 7) + 2.9*g(9.5, -46.6, 4., 2.2)
    y += 1.7*g(5, -54, 2.8, 6) - 1.4*g(0, -55, 3., 6)
    # Mouth corners fade back into the cheeks without intersecting lip shells.
    y += 7.4*g(0, -63, 31, 21) - 2.0*g(27, -69, 5, 6)
    y -= 0.8*weight(q-18.+(z+47)*.44, 3.3)*weight(z+54., 13.)
    y += weight(q, 22.)*(2.7*weight(v-3., 3.5)+3.1*weight(v+4.5, 4.5)-1.4*weight(v, 1.4))
    y -= 3.0*g(0, -81, 19, 5)
    y += 4.8*g(0, -99, 26, 13) - 1.1*g(0, -99, 5, 5)
    return y


def head(a, z):
    s, c = sin(a), cos(a)
    w, d, offset = sample(sections, z, True)
    old = sample(skull, z, False)
    blend = ramp(-60, -34, z)*(1-ramp(-.36, .12, c)) + ramp(13, 35, z)*ramp(-.36, .12, c)
    w, d, offset = [v + (o-v)*blend for v, o in zip((w, d, offset), old)]
    # A wider mandible and a distinct angle underneath the ear.
    jaw = weight(z+83, 23)
    x = s*w*(1.+.21*c*c*jaw)
    y = offset+c*d
    if c > 0:
        y += relief(x, z)*ramp(0, .54, c)*ramp(-119, -107, z)
    y += 2.0*ramp(-.35, -.93, c)*ramp(-61,-37,z)*(1-ramp(-22,5,z))
    z -= 8.*ramp(-.1,-.8,c)*weight(z+65.,22.)
    return (x, y, z)


def auricle(side, a, r):
    # Closed, rolled helix with an inset concha and a thicker lower lobe.
    z = -21 + r*30*sin(a)
    y = -4 + 16*r*cos(a)*(1+.18*sin(a)) - .19*(z+21)
    x = 76.2+.11*(z+21)-.21*y+6.3*weight(r-.78, .15)+3.2*weight(r-.51, .14)
    x += 1.8*weight(z+41, 7) - 18*r**12 - 2.5*weight(z+45, 6)
    return (side*x, y, z)


vertices, faces, masks = [], [], []


def band(rings, ear=False):
    first = len(vertices)
    count = len(rings[0])
    for j, ring in enumerate(rings):
        for i, point in enumerate(ring):
            vertices.append(Vector(point)*.001)
            masks.append((float(ear), j/(len(rings)-1)))
            if j:
                a = first + (j-1)*count+i
                b = first + (j-1)*count+(i+1)%count
                faces.append((a, a+count, b+count, b))
    faces.append(tuple(range(first, first+count)))
    faces.append(tuple(reversed(range(len(vertices)-count, len(vertices)))))


# Concentrate samples on the features, using a coarser rear cranium.
angles = [pi*(2*i/176-1)-.61*sin(pi*(2*i/176-1)) for i in range(176)]
levels = [-118.8] + list(range(-117, -85, 2)) + list(range(-85, 17)) + list(range(17, 119, 2)) + [118.9]
band([[head(a, z) for a in angles] for z in levels])
for sign in (-1, 1):
    band([[auricle(sign, 2*pi*i/40, max(.015, j/16)) for i in range(40)] for j in range(17)], True)

scene = bpy.data.scenes.new("Cagebound Portrait")
bpy.context.window.scene = scene
mesh = bpy.data.meshes.new("CB_Portrait")
mesh.from_pydata(vertices, [], faces)
mesh.update()
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold for e in bm.edges)
bm.to_mesh(mesh)
bm.free()
assert not mesh.validate()
for poly in mesh.polygons:
    poly.use_smooth = True
uv = mesh.uv_layers.new(name='Ear')
for loop in mesh.loops:
    uv.data[loop.index].uv = masks[loop.vertex_index]
mat = bpy.data.materials.new("Dermis")
mat.diffuse_color = (.46, .28, .17, 1.)
mat.roughness = .8
mesh.materials.append(mat)
obj = bpy.data.objects.new("CB_Portrait", mesh)
scene.collection.objects.link(obj)
print("Closed head and ears:", len(vertices), "vertices")
if '--export' in sys.argv:
    bpy.ops.export_scene.gltf(filepath=str(ROOT/'portrait.glb'), use_active_scene=True,
                             export_cameras=False, export_lights=False, export_animations=False)
else:
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'MATERIAL'
    scene.render.resolution_x = scene.render.resolution_y = 500
    scene.render.resolution_percentage = 100
    cam = bpy.data.objects.new("Study", bpy.data.cameras.new("Study"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    for name, pos in [('front', (0,.48,0)), ('angle', (.34,.39,.04)), ('side', (.48,0,0))]:
        cam.location = pos
        cam.rotation_euler = (-cam.location).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath = str(ROOT/'dist'/('clay-'+name+'.png'))
        bpy.ops.render.render(write_still=True)
