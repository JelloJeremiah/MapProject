"""The Spindlejaw's moves: Stand, Walk, Run, Shriek and Strike. Run after build.py (see there).
Walking, it goes like a giraffe or a harvestman: one stilt at a time, hind foot before front foot on each side, with the body
swinging over whichever legs carry it and the head held level. Running, diagonal pairs of legs stab forward together.
Legs are worked out from the foot up, so a foot on the ground stays where it is while the body moves over it."""
import math
import bpy
from mathutils import Matrix, Quaternion, Vector

NAME = "Spindlejaw"
# --- Taste ---
# For each gait: metres per second at which nothing slides (the same as `walk_pace` and `run_pace` in spindlejaw.tscn), frames for
# one round at 30 a second, the share of a round each foot is on the ground, how high feet swing, how far the body sinks, and
# when each leg steps (front left, front right, hind left, hind right).
WALK = dict(speed=1.3, frames=48, grounded=0.70, lift=0.55, sink=0.16, bob=0.045, roll=2.6, nod=2.0, late=(0.25, 0.75, 0.0, 0.5))
RUN = dict(speed=4.0, frames=24, grounded=0.40, lift=0.75, sink=0.42, bob=0.09, roll=2.0, nod=7.0, late=(0.0, 0.5, 0.56, 0.06))
STAND_FRAMES = 240
SHRIEK_FRAMES = 90
STRIKE_FRAMES = 60

scene = bpy.data.scenes[NAME]
rig = next(o for o in scene.objects if o.type == "ARMATURE")
bones = rig.data.bones
rest = {b.name: b.matrix_local.copy() for b in bones}
heads = {b.name: b.head_local.copy() for b in bones}
tails = {b.name: b.tail_local.copy() for b in bones}
parent = {b.name: b.parent.name if b.parent else None for b in bones}
order = [b.name for b in bones]
TAU = math.tau
FEET = [tails["leg_%d_3" % n] for n in range(4)]


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def bump(x, start, top, stay, end):
    return smooth(start, top, x) * (1 - smooth(stay, end, x))


def turn(x=0.0, y=0.0, z=0.0):
    """Nodding down, rolling and looking aside, in degrees."""
    return Quaternion((0, 0, 1), math.radians(z)) @ Quaternion((0, 1, 0), math.radians(y)) @ Quaternion((1, 0, 0), math.radians(x))


def frame(way, across):
    way = way.normalized()
    across = (across - way * across.dot(way)).normalized()
    return Matrix((way, across, way.cross(across))).transposed()


def aligned(old_head, new_head, old_way, new_way, old_across, new_across):
    spin = frame(new_way, new_across) @ frame(old_way, old_across).transposed()
    return Matrix.Translation(new_head) @ spin.to_4x4() @ Matrix.Translation(-old_head)


def pose(move, body, turns, feet):
    """move and body place the hull. turns gives extra turns by bone name. feet are where the four tips go, and how far each foot folds."""
    placed = {"root": Matrix.Identity(4)}
    middle = heads["body"]
    placed["body"] = Matrix.Translation(middle + move) @ body.to_matrix().to_4x4() @ Matrix.Translation(-middle)
    for name in order:
        if name in placed or name.startswith("leg_"):
            continue
        at = heads[name]
        placed[name] = placed[parent[name]] @ Matrix.Translation(at) @ turns.get(name, Quaternion()).to_matrix().to_4x4() @ Matrix.Translation(-at)
    for n in range(4):
        a, b, c = ("leg_%d_%d" % (n, part) for part in (1, 2, 3))
        hip, knee, ankle, tip = heads[a], heads[b], heads[c], tails[c]
        goal, fold = feet[n]
        root = placed["body"] @ hip
        # The foot leans toward the hip as the leg stretches, and hangs back while it swings.
        lean = (goal - tip) - (root - hip)
        stilt = (ankle - tip) + Vector((-lean.x, -lean.y, 0)) * 0.22 + Vector((0, 0.45 * fold, 0))
        joint = goal + stilt.normalized() * (ankle - tip).length
        upper, lower = (knee - hip).length, (ankle - knee).length
        line = joint - root
        far = min(max(line.length, abs(upper - lower) + 0.05), (upper + lower) * 0.998)
        joint_here = root + line.normalized() * far
        along = (upper * upper - lower * lower + far * far) / (2 * far)
        high = math.sqrt(max(upper * upper - along * along, 0.0))
        side = 1 if hip.x > 0 else -1
        pole = Vector((side * 0.35, (0.10 if hip.y > 0 else -0.10), 1.0))
        pole = (pole - line.normalized() * pole.dot(line.normalized())).normalized()
        bent = root + line.normalized() * along + pole * high
        old_across = (knee - hip).cross(ankle - knee)
        new_across = (bent - root).cross(joint_here - bent)
        placed[a] = aligned(hip, root, knee - hip, bent - root, old_across, new_across)
        placed[b] = aligned(knee, bent, ankle - knee, joint_here - bent, old_across, new_across)
        placed[c] = aligned(ankle, joint_here, tip - ankle, goal - joint_here, old_across, new_across)
        global worst
        worst = max(worst, (joint - joint_here).length)
    return {name: rest[name].inverted() @ placed[parent[name]].inverted() @ placed[name] @ rest[name] for name in order if parent[name]}


worst = 0.0  # How far any foot missed its place, in metres.


def record(title, frames, describe):
    global worst
    worst = 0.0
    old = bpy.data.actions.get(NAME + " " + title)
    if old:
        bpy.data.actions.remove(old)
    action = bpy.data.actions.new(NAME + " " + title)
    rig.animation_data_create()
    rig.animation_data.action = action
    before = {}
    for number in range(frames + 1):
        for name, matrix in pose(*describe(number / frames)).items():
            bone = rig.pose.bones[name]
            bone.rotation_mode = "QUATERNION"
            spot, spin, _ = matrix.decompose()
            if name in before:
                spin.make_compatible(before[name])
            before[name] = spin
            bone.rotation_quaternion = spin
            bone.keyframe_insert("rotation_quaternion", frame=number)
            if name == "body":
                bone.location = spot
                bone.keyframe_insert("location", frame=number)
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = title
    track.strips.new(title, 0, action)
    track.mute = True
    print(title, frames, "frames, feet off by at most %.3f m" % worst)


def small_life(a, open_jaw=0.0, busy=1.0):
    """The things that never keep still: jaw, tusks, arms and crowns. a runs around once a round."""
    chatter = math.sin(a * 9) * 1.4 * busy
    turns = {"jaw": turn(4.0 + 3.0 * math.sin(a * 2) + chatter + open_jaw)}
    for n, side in ((0, -1), (1, 1)):  # Blender's front turns left and right around.
        own = n * 1.7
        turns["tusk_%d" % n] = turn(3 * math.sin(a * 2 + own), 0, side * (3 + 5 * math.sin(a * 3 + own)))
        turns["arm_%d_1" % n] = turn(8 * math.sin(a * 2 + own), 5 * math.sin(a + own))
        turns["arm_%d_2" % n] = turn(-10 + 12 * math.sin(a * 2 + own + 0.8))
        turns["arm_%d_3" % n] = turn(14 * math.sin(a * 3 + own + 1.6))
        turns["ring_%d" % n] = turn(3.5 * math.sin(a * 2 - 0.6 * n), 2.5 * math.sin(a + n))
    return turns


def stand(p):
    """Waiting: slow breath, a head that searches without eyes, a tilt as if listening, and a foot that feels for a better place."""
    a = p * TAU
    look = bump(p, 0.06, 0.16, 0.30, 0.42) - bump(p, 0.52, 0.62, 0.76, 0.90)
    listen = bump(p, 0.18, 0.21, 0.29, 0.34) + bump(p, 0.64, 0.67, 0.74, 0.80)
    turns = small_life(a, 9 * bump(p, 0.44, 0.48, 0.50, 0.55), 0.6 + 0.8 * listen)
    turns["neck"] = turn(3 * math.sin(a * 2 + 1) - 5 * listen, 0, 11 * look)
    turns["head"] = turn(4 * math.sin(a * 2 + 0.4) - 3 * listen, 13 * listen * (1 if look > 0 else -1), 13 * look)
    feet = []
    for n in range(4):
        lifted = bump(p, *((0.40, 0.44, 0.45, 0.50) if n == 0 else (0.90, 0.94, 0.95, 0.99) if n == 3 else (2, 3, 4, 5)))
        feet.append((FEET[n] + Vector((0, -0.10 * lifted, 0.24 * lifted)), 0.6 * lifted))
    move = Vector((0.07 * math.sin(a), 0.03 * math.sin(a * 2), -0.14 + 0.045 * math.sin(a * 2)))
    return move, turn(1.5 * math.sin(a * 2 - 0.7), 1.8 * math.sin(a), 2.5 * look), turns, feet


def gait(g):
    travel = g["speed"] * g["frames"] / 30.0
    stride = travel * g["grounded"]
    running = g is RUN

    def describe(p):
        a = p * TAU
        feet = []
        for n in range(4):
            q = (p - g["late"][n]) % 1.0
            swing = 0.0
            if q < g["grounded"]:
                y, z = (q / g["grounded"] - 0.5) * stride, 0.0
            else:
                s = (q - g["grounded"]) / (1 - g["grounded"])
                swing = math.sin(math.pi * s)
                y = (0.5 - smooth(0.0, 0.92, s)) * stride
                z = g["lift"] * math.sin(math.pi * s ** 0.85) ** 1.2  # Up quickly, then a slow, feeling descent.
            inward = -0.16 if FEET[n].x > 0 else 0.16  # Feet come in under the body when it goes somewhere.
            back = -0.06 if n < 2 else -0.14
            feet.append((FEET[n] + Vector((inward, y + back, z)), swing * (0.9 if running else 0.7)))
        turns = small_life(a, 7 if running else 0)
        lean = math.sin(a + 1.1)
        nod = math.sin(a * 2 + 0.7)
        move = Vector(((0.03 if running else 0.09) * lean, 0.05 * nod, -g["sink"] + g["bob"] * math.sin(a * 2 - 0.5)))
        body = turn(g["nod"] + 1.5 * nod, g["roll"] * lean, (2.0 if running else 2.8) * math.sin(a + 0.3))
        # The head undoes what the body does, a little late, as birds and big cats do.
        turns["neck"] = turn(-g["nod"] * 0.5 - 1.6 * math.sin(a * 2 + 0.3), -g["roll"] * 0.4 * lean, -2.0 * math.sin(a + 0.1))
        turns["head"] = turn(-g["nod"] * 0.5 + 2.4 * math.sin(a * 2 - 0.5), -g["roll"] * 0.4 * lean, 3.0 * math.sin(a - 0.6))
        if running:  # The arms are tucked up against the chest.
            for n in (0, 1):
                turns["arm_%d_1" % n] = turn(-24 + 5 * math.sin(a * 2 + n))
                turns["arm_%d_2" % n] = turn(-34 + 5 * math.sin(a * 2 + n + 1))
        return move, body, turns, feet
    return describe


def blend(first, second, share):
    """Between two poses: used to begin and end single moves in the first pose of Stand."""
    turns = {name: first[2].get(name, Quaternion()).slerp(second[2].get(name, Quaternion()), share) for name in set(first[2]) | set(second[2])}
    return first[0].lerp(second[0], share), first[1].slerp(second[1], share), turns, [(a[0].lerp(b[0], share), a[1] + (b[1] - a[1]) * share) for a, b in zip(first[3], second[3])]


def shriek(p):
    """Sinks down, then rises to its full height with the head thrown up, jaws wide and the crowns raised."""
    gather, out = bump(p, 0.0, 0.18, 0.20, 0.32), bump(p, 0.22, 0.34, 0.72, 0.97)
    shake = math.sin(p * SHRIEK_FRAMES * 1.3) * bump(p, 0.32, 0.38, 0.66, 0.78)
    sweep = math.sin((p - 0.34) * 11) * bump(p, 0.34, 0.42, 0.66, 0.80)
    move = Vector((0.015 * shake, 0.10 * gather + 0.18 * out, -0.45 * gather + 0.22 * out))
    turns = {"neck": turn(16 * gather - 24 * out, 0, 9 * sweep), "head": turn(12 * gather - 20 * out + 1.5 * shake, 7 * sweep, 9 * sweep),
             "jaw": turn(-4 * gather + 40 * out + 3 * shake), "ring_0": turn(-9 * gather + 13 * out + 2 * shake), "ring_1": turn(-6 * gather + 11 * out - 2 * shake)}
    for n, side in ((0, -1), (1, 1)):
        turns["tusk_%d" % n] = turn(-10 * out, 0, -side * 26 * out + side * 8 * gather)
        turns["arm_%d_1" % n] = turn(-30 * out, side * 30 * out)
        turns["arm_%d_2" % n] = turn(28 * out + 5 * shake)
        turns["arm_%d_3" % n] = turn(-24 * out)
    return blend(stand(0.0), (move, turn(7 * gather - 11 * out, 1.0 * shake), turns, [(f.copy(), 0.0) for f in FEET]), max(gather, out, bump(p, 0.0, 0.18, 0.72, 0.97)))


def strike(p):
    """Rears up on its hind legs, stabs both front stilts down, and snaps with the whole head."""
    rear, stab = bump(p, 0.04, 0.32, 0.38, 0.50), bump(p, 0.40, 0.50, 0.70, 0.95)
    snap = bump(p, 0.50, 0.56, 0.68, 0.86)
    gape = bump(p, 0.12, 0.36, 0.50, 0.565)
    move = Vector((0, 0.42 * rear - 0.55 * stab, 0.16 * rear - 0.50 * stab))
    turns = {"neck": turn(-14 * rear + 14 * stab), "head": turn(-10 * rear + 8 * stab + 9 * snap), "jaw": turn(40 * gape), "ring_0": turn(8 * rear - 8 * stab), "ring_1": turn(6 * rear - 6 * stab)}
    for n, side in ((0, -1), (1, 1)):
        turns["tusk_%d" % n] = turn(0, 0, -side * 24 * gape + side * 14 * snap)
        turns["arm_%d_1" % n] = turn(-24 * rear + 10 * stab)
        turns["arm_%d_2" % n] = turn(20 * rear - 20 * stab)
    feet = []
    for n, foot in enumerate(FEET):
        if n > 1:
            feet.append((foot.copy(), 0.0))
            continue
        side = 1 if foot.x > 0 else -1
        late = 0.04 * n
        up = bump(p, 0.06 + late, 0.30, 0.40, 0.50 + late)
        home = bump(p, 0.72 + late, 0.80, 0.80, 0.90 + late)  # A small step back to where it stood.
        ahead = smooth(0.38, 0.50 + late, p) * (1 - smooth(0.72 + late, 0.90 + late, p))
        feet.append((foot + Vector((-side * (0.35 * up + 0.75 * ahead), -0.45 * up - 0.60 * ahead, 1.45 * up + 0.25 * home)), 0.3 * up))
    return blend(stand(0.0), (move, turn(-15 * rear + 12 * stab), turns, feet), bump(p, 0.0, 0.10, 0.90, 1.0))


if rig.animation_data:
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
record("Stand", STAND_FRAMES, stand)
record("Walk", WALK["frames"], gait(WALK))
record("Run", RUN["frames"], gait(RUN))
record("Shriek", SHRIEK_FRAMES, shriek)
record("Strike", STRIKE_FRAMES, strike)
