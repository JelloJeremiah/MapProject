"""Zeke's jumps, controlled and athletic as in an action game. Legs and body are leaps of real people (recordings/), from pushing off to touching down;
the arms are led by ARMS, because the real ones flail (the owner found that cartoonish). The last pose is held if the ground is further down.
when: run (moving fast), stand (anything slower) or walk (slower, but not standing still). length: seconds, a little less than the jump lasts on flat ground.
start, taken: which seconds of the recording. lean: degrees added to the back. arms: which of ARMS. chin: how far down neck and head look."""
KEEP_ARMS = .15      # how much of the real person's arms still shows: 0 is none, 1 is all of it
# (time from 0 to 1, (upper arm forward, out to the side, forearm forward, hand forward)) in degrees, hanging is 0. Elbows stay bent and close.
ARMS = {
 'drive': dict(     # one arm punches forward against the leading leg, the other drives back
    ahead=[(0, (38, 10, 118, 122)), (.35, (26, 16, 104, 108)), (.75, (6, 22, 68, 74)), (1, (-4, 22, 50, 56))],
    behind=[(0, (-34, 14, 38, 44)), (.35, (-44, 20, 26, 32)), (.75, (-28, 24, 32, 38)), (1, (-8, 22, 48, 54))]),
 'both': dict(      # both arms pull up a little and settle beside him
    ahead=[(0, (-26, 14, 22, 28)), (.35, (14, 18, 78, 84)), (.75, (4, 22, 58, 64)), (1, (-10, 20, 40, 46))],
    behind=[(0, (-30, 14, 16, 22)), (.35, (2, 20, 64, 70)), (.75, (-6, 24, 48, 54)), (1, (-14, 20, 36, 42))]),
}
JUMPS = {
 # ---- running
 'stride': dict(when='run', length=.72, recording='127_21', start=.58, taken=.50, arms='drive', lean=6),
 'long_leap': dict(when='run', length=.72, recording='49_04', start=1.29, taken=.50, arms='drive', lean=5),
 # ---- slower
 'hop': dict(when='stand', length=.66, recording='16_09', start=2.44, taken=.50, arms='both'),
}
