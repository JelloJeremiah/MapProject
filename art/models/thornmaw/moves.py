"""The Thornmaw's moves: Stand, Walk, Roar and Bite. Run after build.py (see there).
Tendrils are pulled into place from their tips, so a tip on the ground stays where it is while the body moves over it."""
import math
import bpy
from mathutils import Matrix, Quaternion, Vector

# --- Taste ---
WALK_SPEED = 1.2      # Metres per second at which no tendril slides. Keep `walk_pace` in thornmaw.tscn the same.
WALK_FRAMES = 42      # One full round of steps, at 30 frames per second.
ON_GROUND = 0.64      # Share of the round each tendril spends on the ground.
STEP_HEIGHT = 0.24
STAND_FRAMES = 120
ROAR_FRAMES = 81
BITE_FRAMES = 45

scene = bpy.data.scenes["Thornmaw"]
rig = next(o for o in scene.objects if o.type == "ARMATURE")
rest = {b.name: b.matrix_local.copy() for b in rig.data.bones}
parent = {b.name: b.parent.name if b.parent else None for b in rig.data.bones}
order = [b.name for b in rig.data.bones]
heads = {b.name: b.head_local.copy() for b in rig.data.bones}
tails = {b.name: b.tail_local.copy() for b in rig.data.bones}
JAWS = sum(1 for n in order if n.startswith("jaw_") and n.endswith("_1"))
TENDRILS = sum(1 for n in order if n.startswith("tendril_") and n.endswith("_1"))
LINKS = sum(1 for n in order if n.startswith("tendril_0_"))
TAU = math.tau
mouth = sum((heads["jaw_%d_1" % j] for j in range(JAWS)), Vector()) / JAWS


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def bump(x, start, top, stay, end):
    return smooth(start, top, x) * (1 - smooth(stay, end, x))


def pull(points, root, tip):
    """Lays a chain from root to tip without stretching it, starting from a guess."""
    lengths = [(b - a).length for a, b in zip(points, points[1:])]
    points = [p.copy() for p in points]
    for _ in range(14):
        points[-1] = tip.copy()
        for i in range(len(points) - 2, -1, -1):
            points[i] = points[i + 1] + (points[i] - points[i + 1]).normalized() * lengths[i]
        points[0] = root.copy()
        for i in range(1, len(points)):
            points[i] = points[i - 1] + (points[i] - points[i - 1]).normalized() * lengths[i - 1]
    return points


def pose(body_move, body_turn, jaws, arms, tips, sway):
    """Where every bone is. jaws and arms give angles, tips says how far each tendril's tip moved from its place."""
    turns, spot = {}, None
    lift = Matrix.Translation(heads["body"] + body_move) @ body_turn.to_matrix().to_4x4() @ Matrix.Translation(-heads["body"])
    spot = lift @ rest["body"]
    basis = {"body": rest["body"].inverted() @ spot}

    def bend(name, axis, angle):
        frame = rest[name].to_3x3()
        basis[name] = (frame.inverted() @ Matrix.Rotation(angle, 3, axis) @ frame).to_4x4()

    for j in range(JAWS):
        for part in (1, 2):
            name = "jaw_%d_%d" % (j, part)
            way = (tails[name] - heads[name]).normalized()
            out = heads["jaw_%d_1" % j] - mouth
            bend(name, way.cross(out).normalized(), jaws(j, part))
    for a in range(4):
        side = 1 if heads["arm_%d_1" % a].x > 0 else -1
        raised, swung, bent, grip = arms(a, side)
        first, second, third = ("arm_%d_%d" % (a, p) for p in (1, 2, 3))
        frame = rest[first].to_3x3()
        both = Matrix.Rotation(swung, 3, "X") @ Matrix.Rotation(-raised * side, 3, "Y")
        basis[first] = (frame.inverted() @ both @ frame).to_4x4()
        bend(second, Vector((1, 0, 0)), bent)
        bend(third, Vector((1, 0, 0)), grip)
    for t in range(TENDRILS):
        names = ["tendril_%d_%d" % (t, p + 1) for p in range(LINKS)]
        old = [heads[names[0]]] + [tails[n] for n in names]
        root = lift @ old[0]
        shift = tips(t)
        guess = []
        for i, point in enumerate(old):
            share = i / LINKS
            guess.append(point + (root - old[0]) * (1 - share) + shift * share + sway(t, share) * math.sin(math.pi * share))
        new = pull(guess, root, old[-1] + shift)
        above, above_rest = spot, rest["body"]
        for i, name in enumerate(names):
            turn = (old[i + 1] - old[i]).rotation_difference(new[i + 1] - new[i])
            target = Matrix.Translation(new[i]) @ turn.to_matrix().to_4x4() @ rest[name].to_3x3().to_4x4()
            basis[name] = (above @ above_rest.inverted() @ rest[name]).inverted() @ target
            above, above_rest = target, rest[name]
    return basis


def record(title, frames, step, describe):
    old = bpy.data.actions.get("Thornmaw " + title)
    if old:
        bpy.data.actions.remove(old)
    action = bpy.data.actions.new("Thornmaw " + title)
    rig.animation_data_create()
    rig.animation_data.action = action
    before = {}
    for frame in range(0, frames + 1, step):
        for name, matrix in pose(*describe(frame / frames)).items():
            bone = rig.pose.bones[name]
            bone.rotation_mode = "QUATERNION"
            place, turn, _ = matrix.decompose()
            if name in before:
                turn.make_compatible(before[name])
            before[name] = turn
            bone.rotation_quaternion = turn
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            if name == "body":
                bone.location = place
                bone.keyframe_insert("location", frame=frame)
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = title
    track.strips.new(title, 0, action)
    track.mute = True


def turned(x, y, z):
    """Nodding, rolling and turning, in degrees."""
    return Quaternion((0, 0, 1), math.radians(z)) @ Quaternion((0, 1, 0), math.radians(y)) @ Quaternion((1, 0, 0), math.radians(x))


def ways(t):
    return t * 2.399, (1 if t % 2 else -1)  # A number of its own for each tendril, and its side.


def stand(p):
    a = p * TAU
    breath = math.sin(a * 2)

    def jaws(j, part):
        return math.radians((-13 if part == 1 else -5) + 5.0 * math.sin(a * 2 + j * 1.3) + 2.5 * math.sin(a * 3 + j * 2.1))

    def arms(n, side):
        return 0.05 * math.sin(a + n * 1.7), 0.07 * math.sin(a + n * 2.3), 0.10 * math.sin(a * 2 + n), 0.22 * math.sin(a * 2 + n * 1.4 + 0.6)

    def sway(t, share):
        own, side = ways(t)
        return Vector((0.07 * math.sin(a + own + share * 3), 0.09 * math.sin(a * 2 + own - share * 4), 0))
    return Vector((0.03 * math.sin(a), 0, 0.035 * breath)), turned(1.6 * math.sin(a * 2 - 0.7), 1.2 * math.sin(a), 2.0 * math.sin(a + 0.5)), jaws, arms, lambda t: Vector(), sway


def walk(p):
    a = p * TAU
    stride = WALK_SPEED * WALK_FRAMES / 30.0 * ON_GROUND

    def tips(t):
        side = t % 2
        q = (p + (t // 2) * 0.22 + side * 0.45) % 1.0
        if q < ON_GROUND:
            return Vector((0, (q / ON_GROUND - 0.5) * stride, 0))  # Forward is -Y.
        s = (q - ON_GROUND) / (1 - ON_GROUND)
        eased = s - math.sin(s * TAU) / TAU * 0.6
        return Vector((0, (0.5 - eased) * stride, STEP_HEIGHT * math.sin(math.pi * s)))

    def jaws(j, part):
        return math.radians((-16 if part == 1 else -8) + 4 * math.sin(a * 2 + j * 1.1))

    def arms(n, side):
        return 0.10 + 0.05 * math.sin(a * 2 + n), 0.20 * math.sin(a + (0 if side > 0 else math.pi) + (n // 2) * 1.6), 0.16 * math.sin(a + (0 if side > 0 else math.pi) + 0.8), 0.15 * math.sin(a * 2 + n)

    def sway(t, share):
        own, _ = ways(t)
        return Vector((0.05 * math.sin(a + own), 0.06 * math.sin(a + own - share * 4), 0))
    return Vector((0.05 * math.sin(a), 0, 0.03 * math.sin(a * 2) - 0.03)), turned(1.5 * math.sin(a * 2 + 0.6) + 2, 2.6 * math.sin(a), 2.5 * math.sin(a + 1.0)), jaws, arms, tips, sway


def roar(p):
    a = p * TAU
    gather = bump(p, 0.0, 0.14, 0.16, 0.30)
    out = bump(p, 0.18, 0.32, 0.70, 0.98)
    shake = math.sin(p * ROAR_FRAMES * 1.25) * out
    start = stand(0.0)

    def jaws(j, part):
        base = start[2](j, part) * (1 - out)
        return base - math.radians(12) * gather + out * math.radians((24 if part == 1 else 20) + 5 * math.sin(p * ROAR_FRAMES * 0.9 + j * 2))

    def arms(n, side):
        calm = start[3](n, side)
        wild = (0.75, -0.55 if n < 2 else 0.35, -0.55 + 0.1 * shake, -0.5)
        return tuple(c * (1 - out) + w * out + (0.12 * gather if i == 2 else 0) for i, (c, w) in enumerate(zip(calm, wild)))

    def sway(t, share):
        return start[5](t, share) * (1 - out) + Vector((0.12 * math.sin(a * 3 + t) * out, 0.10 * math.sin(a * 2 + t * 2) * out, 0))
    move = start[0].lerp(Vector((0, 0.10, 0.20)), out) + Vector((0, 0.12, -0.20)) * gather + Vector((0.012 * shake, 0, 0))
    turn = start[1].slerp(turned(-17 + 1.2 * shake, 1.5 * shake, 7 * math.sin(p * 13) * out), out) @ turned(9 * gather, 0, 0)
    return move, turn, jaws, arms, lambda t: Vector(), sway


def bite(p):
    gather = bump(p, 0.0, 0.26, 0.30, 0.42)
    lunge = bump(p, 0.30, 0.44, 0.52, 0.95)
    snap = bump(p, 0.42, 0.47, 0.60, 0.90)
    start = stand(0.0)

    def jaws(j, part):
        return start[2](j, part) * (1 - gather) + math.radians(26) * gather - math.radians(24 if part == 1 else 16) * snap

    def arms(n, side):
        calm = start[3](n, side)
        return calm[0] + 0.35 * gather - 0.1 * lunge, calm[1] - (0.6 if n < 2 else 0.2) * lunge + 0.25 * gather, calm[2] - 0.5 * lunge, calm[3] + 0.4 * lunge - 0.3 * gather

    return start[0] + Vector((0, 0.32, 0.12)) * gather + Vector((0, -0.75, -0.18)) * lunge, start[1] @ turned(-9 * gather + 13 * lunge, 0, 0), jaws, arms, lambda t: Vector(), start[5]


if rig.animation_data:
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
record("Stand", STAND_FRAMES, 4, stand)
record("Walk", WALK_FRAMES, 2, walk)
record("Roar", ROAR_FRAMES, 3, roar)
record("Bite", BITE_FRAMES, 3, bite)
print("moves:", [t.name for t in rig.animation_data.nla_tracks])
