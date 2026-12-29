"""One sheet of a new outfit in the poses that make clothes poke through, before any baking: work/check_poses.png. Opens work/outfit.blend (bake.py -- layout).
blender -b --factory-startup work/outfit.blend -P pose_look.py -- <work folder>"""
import bpy, sys, math, numpy as np
from mathutils import Matrix, Vector
W = sys.argv[sys.argv.index('--') + 1]; s = bpy.context.scene; arm = next(o for o in s.objects if o.type == 'ARMATURE'); arm.data.pose_position = 'POSE'
SHOW = [o for o in s.objects if o.type == 'MESH' and (o.name.endswith('_new') or o.name in ('Face', 'Hair', 'Neck'))]
for o in s.objects:
    o.hide_render = o not in SHOW
    if o in SHOW:
        o.hide_set(False); m = next((q for q in o.modifiers if q.type == 'ARMATURE'), None) or o.modifiers.new('Armature', 'ARMATURE'); m.object = arm; m.show_render = m.show_viewport = True
def tints(o):      # each piece in its own plain colour
    if 'tint' in o.data.attributes: o.data.color_attributes.active_color = o.data.color_attributes['tint']; o.data.color_attributes.render_color_index = o.data.color_attributes.active_color_index
for o in SHOW: tints(o)
def turn(bone, axis, degrees):      # about an axis of the world: x her left, y her back, z up
    b = arm.pose.bones[bone]; at = Matrix.Translation(b.head); b.matrix = at @ Matrix.Rotation(math.radians(degrees), 4, axis) @ at.inverted() @ b.matrix; bpy.context.view_layer.update()
def both(name, axis, l, r): turn(name + '_l', axis, l); turn(name + '_r', axis, r)
POSES = dict(
    down=lambda: both('upperarm', 'Y', 32, -32),
    hip=lambda: (turn('upperarm_l', 'Z', 35), turn('lowerarm_l', 'Y', 95), turn('upperarm_r', 'Y', -32)),
    reach=lambda: (both('upperarm', 'Y', -45, 45), both('upperarm', 'Z', -75, 75)),
    run=lambda: (turn('spine_02', 'X', 12), both('upperarm', 'Y', 30, -30), both('upperarm', 'X', -45, 40), turn('thigh_l', 'X', -65), turn('calf_l', 'X', 70), turn('thigh_r', 'X', 25)))
# better: how this character really stands and runs, saved from the game by tests/save_poses.gd
import os, json
REAL = os.path.dirname(W) + '/poses.json'
def real(bones):
    C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); now = {}
    for b in arm.pose.bones:
        rest, up = b.bone.matrix_local, b.parent; usual = now[up.name] @ up.bone.matrix_local.inverted() @ rest if up else rest
        if b.name in bones: q = bones[b.name]; now[b.name] = C @ Matrix((q[0:4], q[4:8], q[8:12], (0, 0, 0, 1))) @ C.inverted() @ rest
        else: now[b.name] = usual
        b.matrix_basis = usual.inverted() @ now[b.name]
    bpy.context.view_layer.update()
if os.path.exists(REAL):
    saved = json.load(open(REAL)); POSES = {**{k: (lambda q=q: real(q)) for k, q in saved.items() if k in ('stand_0', 'run_0', 'run_1', 'run_2', 'run_3')}, 'reach': POSES['reach']}
cam = bpy.data.objects.new('look', bpy.data.cameras.new('look')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; s.render.engine = 'BLENDER_WORKBENCH'; d = s.display.shading; d.light = 'STUDIO'; d.color_type = 'VERTEX'; d.show_cavity = True; d.background_type = 'VIEWPORT'; d.background_color = (.42, .46, .5); s.view_settings.view_transform = 'Standard'; s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = 440, 480, 100; rows = []
for name, pose in POSES.items():
    for b in arm.pose.bones: b.matrix_basis = Matrix()
    bpy.context.view_layer.update(); pose(); row = []
    for angle, tilt, z, size in ((-42, 6, 1.24, .50), (0, 8, 1.2, .72), (55, 12, 1.2, .72), (-125, 20, 1.2, .72), (90, 0, .8, 1.2)):
        a, t = math.radians(angle), math.radians(tilt); v = Vector((math.sin(a) * math.cos(t), -math.cos(a) * math.cos(t), math.sin(t))); cam.location = Vector((0, 0, z)) + v * 5; cam.rotation_euler = v.to_track_quat('Z', 'Y').to_euler(); cam.data.ortho_scale = size; s.render.filepath = W + '/_pose.png'; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(W + '/_pose.png', check_existing=False); p = np.empty(440 * 480 * 4, np.float32); im.pixels.foreach_get(p); row.append(p.reshape(480, 440, 4)); bpy.data.images.remove(im)
    rows.append(np.concatenate(row, 1))
a = np.concatenate(rows[::-1]); im = bpy.data.images.new('sheet', a.shape[1], a.shape[0]); im.pixels.foreach_set(a.ravel()); im.filepath_raw = W + '/check_poses.png'; im.file_format = 'PNG'; im.save()
