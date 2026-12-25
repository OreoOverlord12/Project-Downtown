"""pictures of hands on guns from a few sides, to judge the holds"""
import bpy, numpy as np, math, sys
def scene(size=(640,480),samples=12):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.device='CPU'; sc.cycles.use_denoising=False; sc.render.resolution_x,sc.render.resolution_y=size; sc.render.threads_mode='FIXED'; sc.render.threads=2; sc.cycles.max_bounces=2
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.75,.8,.9,1); w.node_tree.nodes['Background'].inputs[1].default_value=.75
    l=bpy.data.lights.new('s','SUN'); l.energy=2.4; l.angle=.3; o=bpy.data.objects.new('s',l); o.rotation_euler=(math.radians(50),math.radians(-20),math.radians(30)); sc.collection.objects.link(o); return sc
def mat(c,r=.6): m=bpy.data.materials.new('m'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=r; return m
def add(P,T,c,smooth=False,r=.6):
    me=bpy.data.meshes.new('x'); me.from_pydata([(float(p[0]),float(-p[2]),float(p[1])) for p in P],[],[tuple(int(a) for a in t) for t in T]); me.update(); o=bpy.data.objects.new('x',me); bpy.context.scene.collection.objects.link(o); me.materials.append(mat(c,r))
    if smooth: me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    return o
def look(sc,mid,views,path,dist=.42,fov=34):
    """views: (yaw, pitch) in degrees; yaw 0 looks along the barrel from behind, 90 from the right side"""
    import cv2; cam=bpy.data.cameras.new('c'); cam.lens_unit='FOV'; cam.angle=math.radians(fov); cam.clip_start=.01; o=bpy.data.objects.new('c',cam); sc.collection.objects.link(o); sc.camera=o; out=[]
    import mathutils
    m=mathutils.Vector((mid[0],-mid[2],mid[1]))
    for i,(y,p) in enumerate(views):
        y,p=math.radians(y),math.radians(p); d=mathutils.Vector((math.sin(y)*math.cos(p),-math.cos(y)*math.cos(p),math.sin(p))); o.location=m+d*dist; o.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); sc.render.filepath='/tmp/gv.png'; bpy.ops.render.render(write_still=True); out.append(cv2.imread('/tmp/gv.png')[...,:3])
    return out
VIEWS=((0,25),(-60,20),(-110,5),(60,20),(110,5),(-90,-50))
