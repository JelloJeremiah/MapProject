"""The Thornmaw's moves: Stand, Walk, Run, Roar and Bite. Run after build.py (see there).
Its crawl borrows from real animals. An octopus has no shared beat: arms step when they must, and push by stretching out behind
the body. A brittle star rows with its front pair, both at once. So long tendrils take one long step while short ones take two
quick ones, a ripple of steps runs from back to front, and in a run the two front arms claw the ground and drag the hull along.
Tendrils are pulled into place from their tips, so a tip on the ground stays where it is while the body moves over it."""
import math
import bpy
from mathutils import Matrix, Quaternion, Vector

# --- Taste ---
# For each gait: metres per second at which nothing slides (the same as `walk_pace` and `run_pace` in thornmaw.tscn), frames for
# one full round at 30 a second, the share of a step spent on the ground, how high tips swing, and how far the body sinks.
WALK = dict(speed=1.2, frames=48, grounded=0.62, lift=0.30, sink=0.24, surge=0.05, nod=3.0, weave=3.0)
RUN = dict(speed=3.0, frames=30, grounded=0.44, lift=0.42, sink=0.40, surge=0.10, nod=8.0, weave=4.5)
RIPPLE = 0.27         # How much later a tendril steps for each metre it stands farther forward, in rounds.
UNEVEN = 0.16         # How far tendrils stray from the ripple.
STAND_FRAMES = 252    # Long, so nobody notices it repeat.
STAND_SINK = 0.13     # It never stands tall at rest, but hangs low, ready to go.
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


def pull(points, root, tip, real):
    """Lays a chain from root to tip without stretching it, starting from a guess. `real` is the chain at rest, for its true lengths."""
    lengths = [(b - a).length for a, b in zip(real, real[1:])]
    points = [p.copy() for p in points]
    for _ in range(14):
        points[-1] = tip.copy()
        for i in range(len(points) - 2, -1, -1):
            points[i] = points[i + 1] + (points[i] - points[i + 1]).normalized() * lengths[i]
        points[0] = root.copy()
        for i in range(1, len(points)):
            points[i] = points[i - 1] + (points[i] - points[i - 1]).normalized() * lengths[i - 1]
    return points


def pose(body_move, body_turn, jaws, arms, tips, sway, claws=None):
    """Where every bone is. jaws and arms give angles, tips says how far each tendril's tip moved from its place.
    claws(arm) may give a spot in the world for an arm's tip instead of angles, and how far its elbow is raised."""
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
    def lay(names, old, new):
        """Puts a chain of bones along new points."""
        above, above_rest = spot, rest["body"]
        for i, name in enumerate(names):
            turn = (old[i + 1] - old[i]).rotation_difference(new[i + 1] - new[i])
            target = Matrix.Translation(new[i]) @ turn.to_matrix().to_4x4() @ rest[name].to_3x3().to_4x4()
            basis[name] = (above @ above_rest.inverted() @ rest[name]).inverted() @ target
            above, above_rest = target, rest[name]

    for a in range(4):
        side = 1 if heads["arm_%d_1" % a].x > 0 else -1
        held = claws(a, side) if claws else None
        if held:
            names = ["arm_%d_%d" % (a, p) for p in (1, 2, 3)]
            old = [heads[names[0]]] + [tails[n] for n in names]
            root = lift @ old[0]
            goal, raised = held
            guess = [root, root.lerp(goal, 0.35) + Vector((0.25 * side, 0, raised)), root.lerp(goal, 0.8) + Vector((0.12 * side, 0, raised * 0.7)), goal]
            lay(names, old, pull(guess, root, goal, old))
            continue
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
        new = pull(guess, root, old[-1] + shift, old)
        lay(names, old, new)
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
    """Waiting: it breathes, leans from side to side, looks about, snaps at nothing, and gropes with one tendril after another."""
    a = p * TAU
    breath = math.sin(a * 3)
    look = bump(p, 0.08, 0.17, 0.30, 0.42) - 0.85 * bump(p, 0.55, 0.62, 0.78, 0.90)
    snap = bump(p, 0.455, 0.470, 0.474, 0.490) + 0.8 * bump(p, 0.492, 0.505, 0.509, 0.535)
    taste = bump(p, 0.62, 0.68, 0.74, 0.82)  # The jaws spread to smell the air.

    def jaws(j, part):
        calm = (-14 if part == 1 else -6) + 4.0 * math.sin(a * 3 - 0.5 + j * 0.5) + 1.8 * math.sin(a * 5 + j * 2.1)
        return math.radians(calm - (11 if part == 1 else 8) * snap + (10 + 4 * math.sin(a * 9 + j * 1.9)) * taste)

    def arms(n, side):
        own = n * 1.9
        flex = bump((p + n * 0.27) % 1.0, 0.10, 0.16, 0.20, 0.30)  # Each claw closes slowly in its turn.
        return (0.10 + 0.07 * math.sin(a * 2 + own), 0.06 + 0.11 * math.sin(a + own) - 0.10 * look * side,
                0.05 + 0.13 * math.sin(a * 2 + own + 0.7) - 0.22 * flex, 0.18 * math.sin(a * 3 + own) + 0.35 * flex)

    def groping(t):
        s = ((p - t * 0.381) % 1.0) / 0.13
        return s if s < 1.0 and t % 3 else 0.0

    def tips(t):
        s = groping(t)
        side = 1 if t % 2 == 0 else -1
        up = math.sin(math.pi * s) ** 2
        return Vector((side * 0.14 * up, -0.16 * math.sin(math.pi * s) * math.sin(TAU * s) - 0.10 * up, 0.26 * up))

    def sway(t, share):
        own, _ = ways(t)
        side = 1 if t % 2 == 0 else -1
        up = math.sin(math.pi * groping(t))
        return Vector((side * (0.10 + 0.10 * up) + 0.05 * math.sin(a + own + share * 3), 0.06 * math.sin(a * 2 + own - share * 4), 0.08 + 0.12 * up))
    move = Vector((0.07 * math.sin(a) + 0.03 * look, 0.04 * math.sin(a * 2 + 1) - 0.07 * snap - 0.05 * taste, -STAND_SINK + 0.045 * breath + 0.03 * taste))
    turn = turned(2.0 * math.sin(a * 3 - 0.8) - 4.0 * taste + 3.0 * snap, 2.2 * math.sin(a) + 2.0 * look, 9.0 * look + 1.2 * math.sin(a * 2 + 0.5))
    return move, turn, jaws, arms, tips, sway


def crawl(gait):
    """A way of getting along, as a function of the time in one round (0 to 1)."""
    travel = gait["speed"] * gait["frames"] / 30.0  # Metres in one round.
    running = gait is RUN

    def step(q, grounded, stride, lift):
        """Where a tip is: how far back from the middle of its step, and how high. Forward is -Y."""
        q %= 1.0
        if q < grounded:
            return (q / grounded - 0.5) * stride, 0.0, 0.0
        s = (q - grounded) / (1 - grounded)
        far = smooth(0.0, 0.82, s) * 1.09 - 0.09 * smooth(0.82, 1.0, s)  # Reaches a little too far, feels, and settles.
        return (0.5 - far) * stride, lift * math.sin(math.pi * s ** 0.8) ** 0.9, math.sin(math.pi * s)

    feet = []
    for t in range(TENDRILS):
        root, tip = heads["tendril_%d_1" % t], tails["tendril_%d_%d" % (t, LINKS)]
        length = sum((tails["tendril_%d_%d" % (t, i + 1)] - heads["tendril_%d_%d" % (t, i + 1)]).length for i in range(LINKS))
        rounds = 1 if length > 1.9 else 2
        stride = travel / rounds * gait["grounded"]
        middle = tip.y + (root.y - tip.y) * 0.45 + 0.06  # A little behind its root, so it pushes more than it pulls.
        high = root.z - gait["sink"] - tip.z + 0.06
        room = math.sqrt(max((length * 0.985) ** 2 - high ** 2 - (tip.x - root.x) ** 2, 0.01)) - stride * 0.5 - gait["surge"] - 0.09
        middle = min(max(middle, root.y - max(room, 0.0)), root.y + max(room, 0.0))
        stray = UNEVEN * math.sin(t * 2.399 * 3.1)
        feet.append((rounds, stride, middle - tip.y, RIPPLE * tip.y * rounds + (t % 2) * 0.5 + stray))

    def describe(p):
        a = p * TAU

        def tips(t):
            rounds, stride, back, late = feet[t]
            y, z, swing = step(p * rounds + late, gait["grounded"], stride, gait["lift"] * (1.0 if rounds == 1 else 0.65))
            out = 0.13 * swing * (1 if tails["tendril_%d_%d" % (t, LINKS)].x > 0 else -1)
            return Vector((out, back + y, z))

        def sway(t, share):
            rounds, _, _, late = feet[t]
            q = (p * rounds + late) % 1.0
            swing = math.sin(math.pi * max(q - gait["grounded"], 0.0) / (1 - gait["grounded"]))
            side = 1 if t % 2 == 0 else -1
            # In the air it curls up and outward from the root, so the tip peels off last and lands last.
            return Vector((side * (0.10 + 0.20 * swing), 0.10 * swing * math.sin(share * 5.0) + 0.03 * math.sin(a * rounds + t), 0.10 + 0.26 * swing))

        def jaws(j, part):
            gape = 7 if running else 4
            return math.radians((-9 if running else -15) + (0 if part == 1 else 6) + gape * math.sin(a * 2 + j * 1.1) + 3 * math.sin(a * 3 + j * 2.3))

        def arms(n, side):
            if running:  # The back pair is held close and trails.
                return 0.28 + 0.06 * math.sin(a * 2 + n), 0.42 + 0.10 * math.sin(a * 2 + side), 0.30 + 0.12 * math.sin(a * 2 + 0.9 + side), 0.25 + 0.2 * math.sin(a * 2 + n)
            turn = a + (0 if side > 0 else math.pi) + (n // 2) * 1.6
            return 0.16 + 0.10 * math.sin(turn + 1.2), -0.12 + 0.30 * math.sin(turn), -0.10 + 0.24 * math.sin(turn + 0.8), 0.22 * math.sin(turn + 1.7)

        def claws(n, side):
            if not running or n > 1:
                return None
            y, z, swing = step(p + 0.60 + (0.05 if side > 0 else 0.0), gait["grounded"], travel * gait["grounded"], 0.62)
            return Vector((side * (0.86 + 0.22 * swing), -1.02 + y, 0.05 + z)), 0.55 + 0.25 * swing

        # The body glides on the ripple, and lunges whenever the front pair pulls.
        pull_now = math.sin(a + 1.0) if running else math.sin(a * 2 + 0.6)
        move = Vector((0.06 * math.sin(a), -gait["surge"] * pull_now, -gait["sink"] + 0.035 * math.sin(a * 2 + 1.9) + (0.04 * math.sin(a + 2.4) if running else 0)))
        turn = turned(gait["nod"] + (3.2 if running else 1.6) * math.sin(a + 2.2 if running else a * 2 + 2.2), (3.0 if running else 2.6) * math.sin(a + 0.4), gait["weave"] * math.sin(a + 1.0))
        return move, turn, jaws, arms, tips, sway, claws
    return describe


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
record("Stand", STAND_FRAMES, 3, stand)
record("Walk", WALK["frames"], 1, crawl(WALK))
record("Run", RUN["frames"], 1, crawl(RUN))
record("Roar", ROAR_FRAMES, 3, roar)
record("Bite", BITE_FRAMES, 3, bite)
print("moves:", [t.name for t in rig.animation_data.nla_tracks])
