"""Run in Blender. Builds only the architecture outside the live 4.55 m cage."""
from math import sin, cos, tan, pi
from pathlib import Path
import bpy
from mathutils import Vector, Matrix

def export_hall(root, level, name):
    old=bpy.context.window.scene
    scene=bpy.data.scenes.new(name)
    mesh=bpy.data.meshes.new(name)
    hall=bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(hall)
    verts,faces,slots=[],[],[]
    palette=['101522','425266','654735','21434e','763c34','11141f','ffad56','d1e4ff','30caff','a173ff','ff374d','ffb837','406087']
    materials=[]
    try:
        bpy.context.window.scene=scene
        for i,col in enumerate(palette):
            mat=bpy.data.materials.new(name+str(i))
            materials.append(mat)
            mat.use_nodes=True
            shader=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            rgba=tuple((int(col[k:k+2],16)/255)**2.2 for k in (0,2,4))+(1.,)
            shader.inputs['Base Color'].default_value=rgba
            shader.inputs['Roughness'].default_value=.78
            if i>=6:
                shader.inputs['Emission Color'].default_value=rgba
                shader.inputs['Emission Strength'].default_value=.45 if i==12 else 1.4
            mesh.materials.append(mat)
        def box(x,y,z,w,d,h,slot,tilt=0):
            start=len(verts)
            rot=Matrix.Rotation(angle,3,'Z')
            local=Matrix.Rotation(tilt,3,'Y')
            center=Vector((x,y,z))
            for a,b,c in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]:
                verts.append(rot@(center+local@Vector((a*w/2,b*d/2,c*h/2))))
            for face in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:
                faces.append(tuple(start+k for k in face))
                slots.append(slot)
        angle=0
        box(0,0,-.8,36,36,.12,0)
        # Dockside hall. Brick piers, plank bleachers, clerestory windows and bolted roof trusses.
        if level==0:
            for i in range(4):
                angle=i*pi/2
                box(0,9.5,2.4,19.2,.22,6.4,4)
                box(0,9.34,.32,19,.12,2.2,3)
                for j in range(-2,3):
                    x=j*3.7
                    box(x-1.82,9.08,2.45,.24,.46,6.4,1)
                    box(x,9.29,2.85,3.21,.1,1.96,0)
                    for k in range(5):
                        for row in range(3):
                            box(x+(k-2)*.61,9.21,2.84+(row-1)*.605,.566,.04,.55,12 if (j+k+row)%6 else 3)
                    box(x,8.85,4.2,2.22,.14,.075,6)
                    for side in (-1,1):
                        box(x+side*1.05,8.8,4.9,1.8,.15,.13,1,side*.73)
                    for k in range(3):
                        box(x,9.03,1.48+k*.072,3.5,.12,.026,2)
                for k in range(4):
                    box(0,7.15+k*.5,-.35+k*.24,13.2,.48,.19,2)
                box(0,8.77,5.48,19,.23,.22,1)
                box(0,8.77,4.32,19,.16,.13,1)
            for x in range(-8,9,4):
                box(x,0,5.32,.19,18.3,.28,1)
                for y in [-4,0,4]:
                    box(x,y,5.04,.24,2.7,.1,7)
        else:
            count=16 if level==1 else 32
            r=10.4 if level==1 else 14.2
            span=2*r*tan(pi/count)
            for i in range(count):
                angle=i*2*pi/count
                box(0,r+.12,2.7,span+.18,.26,7.,0)
                if level==1:
                    # Northstar exhibition pavilion with angled blue lighting fins.
                    box(0,r-.25,2.4,span*.92,.28,4.9,3)
                    for sign in (-1,1):
                        for k in range(3):
                            box(sign*(.52+k*.39),r-.48,2.58,.16,.16,2.9,8 if k==0 else 1,sign*.28)
                    box(0,r-.7,3.94,1.74,.19,.09,7)
                    box(0,r-.3,1.53,span,.17,.12,9)
                    box(0,r-1,4.9,span,.65,.36,1)
                else:
                    # Apex upper suites, double LED fascia, hanging crown and gold pylons.
                    for z in [2.78,4.96]:
                        box(0,r-.64,z,span,1.24,.49,5)
                        box(0,r-1.27,z,span*.9,.05,.14,10 if i%4 else 11)
                        box(0,r-1.28,z+.21,span,.05,.033,11)
                    box(0,r-.19,3.88,span*.92,.35,1.4,12 if i%3 else 3)
                    for x in [-.84,0,.84]:
                        box(x,r-.46,3.85,.075,.28,1.58,0)
                    box(0,6.9,5.64,span*.5,.74,.72,0)
                    for z in [5.26,6.02]:
                        box(0,6.54,z,span*.47,.11,.08,11)
                    for side in [-1,1]:
                        box(side*.23,6.5,5.62,.11,.07,.66,10,side*.52)
                    if i%4==0:
                        box(0,12.4,2.72,.38,.42,6.5,1)
                        box(0,12.17,2.72,.11,.03,6.44,11)
                for j in [0,1]:
                    radius=7.6+level*1.25+j*.68
                    box(0,radius,.35+level*.24+j*.65,span*radius/r,.63,.4,0)
        mesh.from_pydata(verts,[],faces)
        mesh.polygons.foreach_set('material_index',slots)
        mesh.update()
        assert not mesh.validate()
        out=root/(name+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(out),use_active_scene=True,export_animations=False,export_cameras=False,export_lights=False)
        print(name,len(verts),out.stat().st_size)
    finally:
        bpy.context.window.scene=old
        bpy.data.objects.remove(hall,do_unlink=True)
        bpy.data.scenes.remove(scene)
        bpy.data.meshes.remove(mesh)
        for mat in materials:
            if not mat.users: bpy.data.materials.remove(mat)

for level,name in enumerate(('harbor_hall','northstar_pavilion','apex_dome')):
    export_hall(Path(__file__).resolve().parents[1],level,name)
