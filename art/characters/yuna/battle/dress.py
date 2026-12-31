"""Materials, bones, poses and light for the battle form. Colours come from each piece; edges are worn a little brighter."""
import bpy, math, numpy as np
from mathutils import Vector as V, Matrix as M
from form import PARTS, hexa, unit
SC = lambda: bpy.data.scenes['YunaBattle']
def material(kind):
    m = bpy.data.materials.get('YB_' + kind) or bpy.data.materials.new('YB_' + kind); m.use_nodes = True; N, L = m.node_tree.nodes, m.node_tree.links; N.clear(); out = N.new('ShaderNodeOutputMaterial'); info = N.new('ShaderNodeObjectInfo')
    if kind == 'glow': e = N.new('ShaderNodeEmission'); e.inputs['Strength'].default_value = 1.7; L.new(info.outputs['Color'], e.inputs['Color']); L.new(e.outputs[0], out.inputs[0]); return m
    if kind == 'glass':      # tinted glass nobody can see through: a deep colour under a clear, polished skin
        b = N.new('ShaderNodeBsdfPrincipled'); L.new(b.outputs[0], out.inputs[0]); L.new(info.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .16; b.inputs['IOR'].default_value = 1.6; b.inputs['Coat Weight'].default_value = 1; b.inputs['Coat Roughness'].default_value = .03; return m
    b = N.new('ShaderNodeBsdfPrincipled'); L.new(b.outputs[0], out.inputs[0]); metal, rough = dict(metal=(.75, .36), paint=(.12, .52), mark=(0, .7), dark=(.6, .45), rubber=(0, .55), leather=(0, .75), steel=(1, .16))[kind]; b.inputs['Metallic'].default_value = metal
    tc = N.new('ShaderNodeTexCoord'); n = N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 26; n.inputs['Detail'].default_value = 9; n.inputs['Roughness'].default_value = .68; L.new(tc.outputs['Object'], n.inputs['Vector'])
    fine = N.new('ShaderNodeTexNoise'); fine.inputs['Scale'].default_value = 140; fine.inputs['Detail'].default_value = 5; L.new(tc.outputs['Object'], fine.inputs['Vector'])
    def math_(op, a, c, d=None):
        q = N.new('ShaderNodeMath'); q.operation = op
        for i, x in enumerate((a, c, d)):
            if x is None: continue
            if isinstance(x, (int, float)): q.inputs[i].default_value = x
            else: L.new(x, q.inputs[i])
        return q.outputs[0]
    def ramp(x, a, c): r = N.new('ShaderNodeMapRange'); r.inputs[1].default_value = a; r.inputs[2].default_value = c; L.new(x, r.inputs[0]); return r.outputs[0]
    L.new(math_('ADD', math_('MULTIPLY', n.outputs[0], .34), rough - .17), b.inputs['Roughness'])
    edge = N.new('ShaderNodeAttribute'); edge.attribute_name = 'edge'; ao = N.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = .035
    worn = math_('MULTIPLY', edge.outputs['Fac'], ramp(n.outputs[0], .42, .62)); dirt = ramp(n.outputs[0], .60, .30)
    def mixc(f, a, c, how='MIX'): q = N.new('ShaderNodeMix'); q.data_type = 'RGBA'; q.blend_type = how; (L.new(f, q.inputs[0]) if not isinstance(f, (int, float)) else setattr(q.inputs[0], 'default_value', f)); L.new(a, q.inputs[6]) if not isinstance(a, tuple) else setattr(q.inputs[6], 'default_value', a); L.new(c, q.inputs[7]) if not isinstance(c, tuple) else setattr(q.inputs[7], 'default_value', c); return q.outputs[2]
    if kind == 'paint':      # rubbed through to bare metal in flecks, with grime running down and settling in patches
        sep = N.new('ShaderNodeMapping'); sep.inputs['Scale'].default_value = (60, 60, 5); L.new(tc.outputs['Object'], sep.inputs[0]); run = N.new('ShaderNodeTexNoise'); run.inputs['Scale'].default_value = 1; run.inputs['Detail'].default_value = 4; L.new(sep.outputs[0], run.inputs['Vector']); big = N.new('ShaderNodeTexNoise'); big.inputs['Scale'].default_value = 9; big.inputs['Detail'].default_value = 6; L.new(tc.outputs['Object'], big.inputs['Vector']); ch = N.new('ShaderNodeTexNoise'); ch.inputs['Scale'].default_value = 70; ch.inputs['Detail'].default_value = 7; ch.inputs['Roughness'].default_value = .75; L.new(tc.outputs['Object'], ch.inputs['Vector'])
        flecks = math_('MULTIPLY', ramp(ch.outputs[0], .60, .615), ramp(big.outputs[0], .46, .56)); grime = math_('ADD', math_('MULTIPLY', ramp(run.outputs[0], .52, .72), .55), math_('MULTIPLY', ramp(big.outputs[0], .50, .30), .55))
        near = N.new('ShaderNodeAmbientOcclusion'); near.inputs['Distance'].default_value = .012; close = math_('SUBTRACT', 1, ramp(near.outputs['AO'], .45, .95)); base = mixc(math_('MINIMUM', math_('ADD', math_('MULTIPLY', grime, .62), math_('MULTIPLY', close, .55)), 1), info.outputs['Color'], (.33, .30, .27, 1), 'MULTIPLY'); base = mixc(flecks, base, (.055, .058, .065, 1))
    else: base = info.outputs['Color']
    col = mixc(math_('MULTIPLY', dirt, .45), base, (.42, .42, .45, 1), 'MULTIPLY'); col = mixc(math_('MULTIPLY', worn, .55), col, (.50, .53, .57, 1)); shade = math_('SUBTRACT', 1, ramp(ao.outputs['AO'], .25, .85)); col = mixc(math_('MULTIPLY', shade, .8), col, (.10, .10, .13, 1), 'MULTIPLY'); L.new(col, b.inputs['Base Color'])
    bump = N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = .05; bump.inputs['Distance'].default_value = .002; L.new(fine.outputs[0], bump.inputs['Height']); L.new(bump.outputs[0], b.inputs['Normal']); return m
def dress():
    rig = bpy.data.objects['YunaRig']; mats = {k: material(k) for k in ('paint', 'mark', 'metal', 'dark', 'rubber', 'leather', 'steel', 'glow', 'glass')}
    for o, w in PARTS:
        p = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', p); p = p.reshape(-1, 3); W = {o['bone']: np.ones(len(p))} if o['bone'] else {k: np.broadcast_to(v, len(p)) for k, v in w(p).items()}; o.vertex_groups.clear()
        for k, v in W.items():
            g = o.vertex_groups.new(name=k)
            if v.min() == v.max(): g.add(list(range(len(p))), float(v[0]), 'REPLACE') if v[0] > .004 else None
            else: [g.add([int(i)], float(v[i]), 'REPLACE') for i in np.nonzero(v > .004)[0]]
        o.modifiers.clear(); a = o.modifiers.new('Armature', 'ARMATURE'); a.object = rig; o.data.materials.clear(); o.data.materials.append(mats[o['kind']]); o.color = (*[x ** 2.2 for x in hexa(o['colour'])], 1)
def frame(d, f): d = V(d).normalized(); f = V(f); f = (f - d * f.dot(d)).normalized(); return M((d, f, d.cross(f))).transposed()
def rot(x=0, y=0, z=0): return M.Rotation(math.radians(z), 3, 'Z') @ M.Rotation(math.radians(y), 3, 'Y') @ M.Rotation(math.radians(x), 3, 'X')
class Pose:
    """Turns are absolute, in the world; a bone without one follows its parent. Legs and arms reach for a place."""
    def __init__(s): s.rig = bpy.data.objects['YunaRig']; s.R, s.goal, s.hips, s.curl, s.local = {}, {}, V((0, 0, 0)), {}, {}
    def limb(s, a, b, c, target, pole): s.goal[a] = (b, c, V(target), V(pole))
    def apply(s):
        rest = {b.name: b.matrix_local.copy() for b in s.rig.data.bones}; H = {k: m.translation for k, m in rest.items()}; R, at, pose = {}, {}, {}; fixed = {}
        for b in s.rig.data.bones:      # parents come first
            n = b.name; p = b.parent.name if b.parent else None; at[n] = (at[p] + R[p] @ (H[n] - H[p])) if p else H[n].copy()
            if n == 'pelvis': at[n] = at[n] + s.hips
            R[n] = s.R[n].copy() if n in s.R else fixed[n] if n in fixed else R[p].copy() if p else M.Identity(3)
            if n in s.local: R[n] = R[n] @ s.local[n]
            if n in s.goal:
                kn, en, T, pole = s.goal[n]; l1, l2 = (H[kn] - H[n]).length, (H[en] - H[kn]).length; d = T - at[n]; L = min(d.length, (l1 + l2) * .998); d.normalize(); q = (pole - d * pole.dot(d)).normalized(); x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); knee = at[n] + d * x + q * math.sqrt(max(l1 * l1 - x * x, 0)); front = V((0, -1, 0)); leg = 'thigh' in n
                f = q if leg else (knee - at[n]).cross(at[n] + d * L - knee).normalized()      # an elbow opens to the front
                if leg: r1 = frame(knee - at[n], f) @ frame(H[kn] - H[n], front).inverted(); r2 = frame(at[n] + d * L - knee, f) @ frame(H[en] - H[kn], front).inverted()
                else: back = V((0, 1, 0)); r1 = frame(knee - at[n], q) @ frame(H[kn] - H[n], back).inverted(); r2 = frame(at[n] + d * L - knee, q) @ frame(H[en] - H[kn], back).inverted()
                R[n] = r1; fixed[kn] = r2
            if n in s.curl: ax, ang = s.curl[n]; R[n] = R[p] @ M.Rotation(math.radians(ang), 3, ax)
            pose[n] = M.Translation(at[n]) @ (R[n] @ rest[n].to_3x3()).to_4x4()
        for b in s.rig.data.bones: n = b.name; p = b.parent.name if b.parent else None; pb = s.rig.pose.bones[n]; pb.rotation_mode = 'QUATERNION'; pb.matrix_basis = (((pose[p] @ rest[p].inverted()) if p else M()) @ rest[n]).inverted() @ pose[n]
        s.at, s.got = at, R; return s
    def sword(s, way, edge): import form; s.R['hand_r'] = frame(way, edge) @ frame(*form.SWORD).inverted()
    def fingers(s, side, angles, thumb=(10, 15, 20), spread=0):
        b = s.rig.data.bones; g = lambda n: V(b[f'{n}_{side}'].head_local); ax = (g('index_01') - g('pinky_01')).normalized(); u = (g('middle_01') - g('hand')).normalized(); down = V((-1 if side == 'l' else 1, 0, 0)); ax = ax if ax.cross(u).dot(down) > 0 else -ax
        for f in ('index', 'middle', 'ring', 'pinky'):
            t = 0
            for i in range(3): s.curl[f'{f}_0{i + 1}_{side}'] = (ax, angles[i] * (1 + (.12 if f in ('ring', 'pinky') else 0)))
        d = (g('thumb_02') - g('thumb_01')).normalized(); tx = d.cross(u * (1.2 if thumb[0] > 20 else .4) + down * .8).normalized()
        for i in range(3): s.curl[f'thumb_0{i + 1}_{side}'] = (tx, thumb[i])
def light(ground=True, dark=True):
    s = SC(); w = bpy.data.worlds.get('YB') or bpy.data.worlds.new('YB'); s.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[0].default_value = (.36, .40, .44, 1); bg.inputs[1].default_value = .8
    c = bpy.data.collections.get('YunaLight') or bpy.data.collections.new('YunaLight')
    if c.name not in s.collection.children: s.collection.children.link(c)
    [bpy.data.objects.remove(o) for o in list(c.objects)]
    for n, at, size, power, col in (('key', (-2.2, -2.6, 3.2), 1.6, 135, (1, .97, .92)), ('rim', (2.4, 2.6, 2.6), 1.2, 330, (.92, .95, 1)), ('rim2', (-2.8, 2.2, 1.6), 1., 170, (.85, .92, 1)), ('fill', (2.6, -2.4, 1.2), 2.5, 80, (.8, .88, 1))):
        l = bpy.data.lights.new('YB_' + n, 'AREA'); l.size = size; l.energy = power; l.color = col; o = bpy.data.objects.new('YB_' + n, l); o.location = at; o.rotation_euler = (V(at) - V((0, 0, .9))).to_track_quat('Z', 'Y').to_euler(); c.objects.link(o)
    # a floor that runs up into the wall behind, in fog grey
    me = bpy.data.meshes.new('YB_floor'); P = [(y, z) for y, z in ((-9, 0), (3, 0), (4.5, .25), (5.6, 1.1), (6, 2.6), (6, 9))]; me.from_pydata([(x, y, z) for y, z in P for x in (-14, 14)], [], [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(len(P) - 1)]); me.shade_smooth(); f = bpy.data.objects.new('YB_floor', me); c.objects.link(f); m = bpy.data.materials.get('YB_floor') or bpy.data.materials.new('YB_floor'); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (.17, .18, .195, 1); b.inputs['Roughness'].default_value = .8; me.materials.append(m)
def picture(path, eye, at, lens=70, res=(1200, 1500), samples=64):
    s = SC(); s.render.engine = 'BLENDER_EEVEE'; s.eevee.taa_render_samples = samples; s.eevee.use_raytracing = True; s.view_settings.view_transform = 'Khronos PBR Neutral'; s.view_settings.look = 'None'; s.view_settings.exposure = 0
    cam = bpy.data.objects.get('YB_cam') or bpy.data.objects.new('YB_cam', bpy.data.cameras.new('YB_cam'))
    if cam.name not in s.collection.objects: s.collection.objects.link(cam)
    s.camera = cam; cam.data.type = 'PERSP'; cam.data.lens = lens; cam.location = eye; cam.rotation_euler = (V(eye) - V(at)).to_track_quat('Z', 'Y').to_euler(); s.render.resolution_x, s.render.resolution_y = res; s.render.filepath = path; s.render.image_settings.file_format = 'PNG'
    with bpy.context.temp_override(window=bpy.context.window_manager.windows[0], scene=s): bpy.ops.render.render(write_still=True)
def ready():
    """Standing before the first step: weight low, head down, sword held off to the side."""
    p = Pose(); p.hips = V((0, .02, -.055)); p.R['pelvis'] = rot(x=4, z=-14); p.R['spine_01'] = rot(x=6, z=-10); p.R['spine_02'] = rot(x=10, z=-6); p.R['spine_03'] = rot(x=12, z=-2); p.R['neck_01'] = rot(x=16, z=4); p.R['Head'] = rot(x=12, z=12)
    p.limb('thigh_l', 'calf_l', 'foot_l', (.17, -.16, .115), (.35, -1, 0)); p.R['foot_l'] = rot(z=22); p.limb('thigh_r', 'calf_r', 'foot_r', (-.17, .20, .125), (-.5, -1, 0)); p.R['foot_r'] = rot(z=-34)
    p.limb('upperarm_l', 'lowerarm_l', 'hand_l', (.30, -.10, .92), (.6, .8, 0)); p.fingers('l', (22, 34, 26)); p.limb('upperarm_r', 'lowerarm_r', 'hand_r', (-.40, .02, .90), (-.6, .8, 0)); p.fingers('r', (62, 74, 40), (48, 42, 36)); return p.apply()
def lunge():
    """In the middle of a dash: low over the front knee, the back leg still driving, the sword trailing her."""
    p = Pose(); p.hips = V((0, .02, -.25)); p.R['pelvis'] = rot(x=26, z=22); p.R['spine_01'] = rot(x=32, z=14); p.R['spine_02'] = rot(x=38, z=2); p.R['spine_03'] = rot(x=42, z=-8); p.R['neck_01'] = rot(x=26, z=2); p.R['Head'] = rot(x=8, z=10)
    p.limb('thigh_l', 'calf_l', 'foot_l', (.13, -.40, .115), (.22, -1, .3)); p.R['foot_l'] = rot(z=8); p.limb('thigh_r', 'calf_r', 'foot_r', (-.20, .66, .19), (-.3, -1, -.3)); p.R['foot_r'] = rot(x=46, z=-16); p.R['ball_r'] = rot(x=4, z=-16)
    p.limb('upperarm_l', 'lowerarm_l', 'hand_l', (.52, .12, .92), (.3, .6, .5)); p.fingers('l', (14, 24, 18), (24, 20, 14)); p.limb('upperarm_r', 'lowerarm_r', 'hand_r', (-.50, -.10, .80), (-.4, .8, .3)); p.fingers('r', (62, 74, 40), (48, 42, 36)); p.sword((-.92, .22, -.20), (-.1, -.1, -1)); return p.apply()
def glow(colour):
    for o, _ in PARTS:
        if o['kind'] == 'glow': o.color = (*[x ** 2.2 for x in hexa(colour)], 1)
def turn(angle):      # the pieces and the skeleton have to turn together
    for o in [bpy.data.objects['YunaRig']] + [o for o, _ in PARTS]: o.rotation_mode = 'XYZ'; o.rotation_euler = (0, 0, math.radians(angle))
def sheet(D):
    """Every picture of the design sheet, into the folder D. sheet.py joins them."""
    turn(0); lunge(); picture(D + '/hero.png', (1.75, -4.1, .72), (-.24, -.02, .76), 66, (2000, 1660), 96)
    ready()
    for n, a in (('front', 8), ('side', -82), ('back', 165)): turn(a); picture(D + f'/{n}.png', (0, -5.2, 1.0), (0, 0, .87), 88, (900, 1300), 64)
    turn(48); picture(D + '/face.png', (.05, -2.4, 1.42), (.05, 0, 1.36), 135, (900, 1100), 96)
    turn(-75); picture(D + '/detail.png', (0, -2.4, 1.42), (0, 0, 1.36), 135, (900, 1100), 96); turn(0); lunge()
def keep(path):
    """A Blender file of her own, without touching the file that is open."""
    bpy.data.libraries.write(path, {SC()}, fake_user=True, compress=True)
