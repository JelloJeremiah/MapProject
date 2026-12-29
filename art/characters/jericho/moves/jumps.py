"""Jericho's jumps: leaps of real people (recordings/), from pushing off to touching down. The last pose is held if the ground is further down.
when: run (moving fast), stand (anything slower) or walk (slower, but not standing still). length: seconds, a little less than the jump lasts on flat ground.
start, taken: which seconds of the recording. Optional: lean, degrees added to the back; arms, how much wider the arms go than the real person's (below 1 is less);
chin, how far down neck and head look."""
JUMPS = {
 # ---- running
 'long_leap': dict(when='run', length=.72, recording='49_04', start=1.29, taken=.50, arms=.9),
 'stride': dict(when='run', length=.72, recording='127_21', start=.58, taken=.50),
 'hurdle': dict(when='run', length=.72, recording='127_25', start=.50, taken=.60),
 # ---- slower
 'hop': dict(when='stand', length=.66, recording='16_09', start=2.44, taken=.50, arms=1.2),
 'swing': dict(when='walk', length=.66, recording='91_41', start=2.19, taken=.42, arms=.7, lean=-6),
}
