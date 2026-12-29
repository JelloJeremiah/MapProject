"""Pictures of the Sandveil from work/sandveil.blend, without the game: work/look.png.
blender -b work/sandveil.blend -P look.py -- [front side back picture head headside ...]      picture is posed like the reference; angles such as 45 work too"""
import bpy, sys, math, os, numpy as np
from mathutils import Matrix, Vector
H = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); want = sys.argv[sys.argv.index('--') + 1:] or ['front', 'side', 'back', 'picture']; s = bpy.context.scene; arm = next(o for o in s.objects if o.type == 'ARMATURE'); arm.data.pose_position = 'POSE'
for b in arm.pose.bones: b.matrix_basis = Matrix()
def turn(bone, axis, deg): b = arm.pose.bones[bone]; at = Matrix.Translation(b.head); b.matrix = at @ Matrix.Rotation(math.radians(deg), 4, axis) @ at.inverted() @ b.matrix; bpy.context.view_layer.update()
def as_drawn():
    turn('upperarm_l', 'Y', 12); turn('upperarm_l', 'X', -12); turn('lowerarm_l', 'X', -22); turn('lowerarm_l', 'Y', 14); turn('hand_l', 'X', 10); turn('upperarm_r', 'Y', -34); turn('upperarm_r', 'X', 14); turn('lowerarm_r', 'X', -22)
    turn('thigh_r', 'X', -16); turn('calf_r', 'X', 6); turn('thigh_r', 'Y', 6); turn('thigh_l', 'X', 14); turn('calf_l', 'X', 26); turn('thigh_l', 'Y', -5); turn('Head', 'Z', -6)
cam = bpy.data.objects.new('look', bpy.data.cameras.new('look')); s.collection.objects.link(cam); s.camera = cam; s.render.engine = 'BLENDER_WORKBENCH'; d = s.display.shading; d.light = 'FLAT'; d.color_type = 'TEXTURE'; d.show_object_outline = True; d.show_cavity = False; d.background_type = 'VIEWPORT'; d.background_color = (1, 1, 1); s.view_settings.view_transform = 'Standard'; s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = 560, 860, 100; row = []
for w in want:
    z, size, tilt, a = 1.0, 2.05, 4, dict(front=0, side=-90, back=180, picture=4, head=0, headside=-60, headback=150, legs=0).get(w.split(':')[0]); a = float(w.split(':')[0]) if a is None else a
    if w == 'picture': as_drawn(); tilt = -8
    if w.startswith('head') or w.endswith(':top'): z, size, tilt = 1.55, .85, -3
    if w == 'legs' or w.endswith(':low'): z, size = .45, 1.1
    a, t = math.radians(a), math.radians(tilt); v = Vector((math.sin(a) * math.cos(t), -math.cos(a) * math.cos(t), math.sin(t)))
    if w == 'picture': cam.data.type = 'PERSP'; cam.data.angle = math.radians(26); cam.location = Vector((-.03, 0, .98)) + v * 4.4
    else: cam.data.type = 'ORTHO'; cam.data.ortho_scale = size; cam.location = Vector((0, 0, z)) + v * 5
    cam.rotation_euler = v.to_track_quat('Z', 'Y').to_euler(); s.render.filepath = H + '/work/_l.png'; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(H + '/work/_l.png', check_existing=False); p = np.empty(560 * 860 * 4, np.float32); im.pixels.foreach_get(p); row.append(p.reshape(860, 560, 4)); bpy.data.images.remove(im)
if 'picture' in want:
    im = bpy.data.images.load(H + '/reference.jpg'); w0, h0 = im.size; p = np.empty(w0 * h0 * 4, np.float32); im.pixels.foreach_get(p); p = p.reshape(h0, w0, 4); k = np.ones((860, 560, 4), np.float32); yy, xx = (np.arange(860) / 860 * h0).astype(int), (np.arange(558) / 558 * w0).astype(int); k[:, :558] = p[yy][:, xx]; row.append(k)
a = np.concatenate(row, 1); im = bpy.data.images.new('sheet', a.shape[1], a.shape[0]); im.pixels.foreach_set(a.ravel()); im.filepath_raw = H + '/work/look.png'; im.file_format = 'PNG'; im.save()
