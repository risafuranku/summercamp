"""Render props side by side to one PNG for review, with the shade baked into their corners,
each at its own scale in a cell of its own.

    blender --background --factory-startup --python tools/blender/preview_props.py -- <out.png> [prop ...]
"""
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_props as B  # noqa: E402
import propkit as K  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
only = args[1:]
K.reset_scene()
m = B.M()
names = [n for n in B.PROPS if not only or n in only]
cols = min(6, len(names))
rows = (len(names) + cols - 1) // cols
CELL = 1.3


def shaded(mat):
    """The baked shade multiplied into a material, as the game's shader has it."""
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    sock = bsdf.inputs["Base Color"]
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    if sock.links:
        nt.links.new(sock.links[0].from_socket, mix.inputs["A"])
    else:
        mix.inputs["A"].default_value = sock.default_value
    col = nt.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    nt.links.new(col.outputs["Color"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], sock)


for i, name in enumerate(names):
    obj = K.join(name, B.PROPS[name](m))
    K.bake(obj, floor=name not in B.LOOSE)
    d = obj.dimensions
    k = 1.0 / max(d.x, d.y, d.z)
    obj.scale = (k, k, k)
    obj.location = ((i % cols) * CELL, 0, (rows - 1 - i // cols) * CELL * 1.05)
    print("PROP %s %.3f x %.3f x %.3f, %d faces" % (name, d.x, d.y, d.z, len(obj.data.polygons)))
for mat in bpy.data.materials:
    if mat.use_nodes:
        shaded(mat)

cx = (cols - 1) * CELL * 0.5
cz = (rows - 1) * CELL * 1.05 * 0.5 + 0.35
scene = bpy.context.scene
cam_data = bpy.data.cameras.new("cam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = max(cols * CELL, rows * CELL * 1.05 * 1.3) + 0.2
cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
cam.location = (cx - 3.4, -9.0, cz + 6.2)
target = bpy.data.objects.new("target", None)
target.location = (cx, 0, cz)
scene.collection.objects.link(target)
track = cam.constraints.new("TRACK_TO")
track.target = target
track.track_axis = "TRACK_NEGATIVE_Z"
track.up_axis = "UP_Y"
scene.camera = cam
sun = bpy.data.lights.new("sun", "SUN")
sun.energy = 2.6
sun.use_shadow = False
sun_obj = bpy.data.objects.new("sun", sun)
sun_obj.rotation_euler = (0.8, -0.35, -0.5)
scene.collection.objects.link(sun_obj)
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.3, 0.33, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
scene.world = world
scene.view_settings.view_transform = "Standard"
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1600
scene.render.resolution_y = min(1600, int(1600 * (rows * CELL * 1.05 * 1.12 + 0.2) / cam_data.ortho_scale))
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
print("PREVIEW " + out)
