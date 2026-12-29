"""Makes every sound in sounds/ from the downloaded pack in assets/Sounds, plus the ones the pack lacks:
thunder, the motorcycle, creaking doors, sparks, steam, a train, a heartbeat and flying armor are worked out here from scratch.
Run it with Blender, which brings what it needs to read and write sound:
    blender -b --factory-startup --python tools/sound_kit/make_sounds.py            (everything)
    blender -b --factory-startup --python tools/sound_kit/make_sounds.py -- thunder engine   (only those folders)
Then import with Godot. Everything is random but seeded, so a second run gives the same sounds.
"""
import glob, os, re, shutil, sys
import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
PACK = os.path.join(ROOT, 'assets', 'Sounds')
OUT = os.path.join(ROOT, 'sounds')
RATE = 48000
ONLY = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []

# --- Taste -------------------------------------------------------------------------------------------------

BED_LEVEL = -26.0        # Loudness of every loop, in dB. The game sets how loud each is heard.
SHOT_LEVEL = -17.0       # Loudness of the loudest moment in a typical short sound.
MOST = 10                # Most versions of one short sound to keep.

# Name in the game: recording. They all loop.
BEDS = {
    'wind': 'Ambiance_Wind_Calm_Loop', 'wind_trees': 'Ambiance_Wind_Forest_Loop',
    'rain': 'Ambiance_Rain_Calm_Loop', 'rain_strong': 'Ambiance_Rain_Strong_Loop', 'rain_leaves': 'Rain_Calm_Leaves_Loop',
    'birds': 'Ambiance_Forest_Birds_Loop', 'meadow': 'Meadow_Birds_Flies_Calm_Loop',
    'night': 'Ambiance_Night_Loop', 'cicadas': 'Ambiance_Cicadas_Loop',
    'cave': 'Ambiance_Cave_Dark_Loop', 'cave_deep': 'Ambiance_Cave_Deep_Loop', 'drips': 'Ambiance_Cave_Drips_Loop',
    'sea': 'Nature_Essentials_NOX_SOUND/Ambiance_Sea_Loop', 'stream': 'Ambiance_Stream_Calm_Loop', 'river': 'Ambiance_River_Moderate_Loop',
    'fall': 'Nature_Essentials_NOX_SOUND/Ambiance_Waterfall_Calm_Loop', 'fall_strong': 'Ambiance_Waterfall_Strong_Loop',
    'fire_small': 'Firecamp_Small_Loop', 'fire': 'Firecamp_Medium_Loop', 'fire_big': 'Ambiance_Fire_Big_Loop',
    'eerie': 'Drone_Hum_Eerie_Loop', 'machines': 'Scifi_Bunker_Loop',
    'neon': 'Neon_Light_Loop_Mono_Elektrousi_01', 'neon_low': 'Neon_Light_Loop_Mono_Elektrousi_02', 'current': 'Electric_Box_Loop_Mono_Elektrousi_01',
    'rolling': 'Truck_Drive_Dirty_Ground_Exterior_Loop',
}
MONO = {'fire_small', 'fire', 'fire_big', 'neon', 'neon_low', 'current', 'rolling', 'fall', 'fall_strong', 'stream', 'river'}   # Heard from one place.

GROUNDS = {'grass': 'Grass', 'dirt': 'DirtyGround', 'gravel': 'Gravel', 'leaves': 'Leaves', 'metal': 'Metal', 'mud': 'Mud',
           'rock': 'Rock', 'sand': 'Sand', 'snow': 'Snow', 'tile': 'Tile', 'water': 'Water', 'wood': 'Wood'}
VOICES = {'female_1': ('Female', 'V1'), 'female_2': ('Female', 'V2'), 'male_1': ('Male', 'V1'), 'male_2': ('Male', 'V2')}
SAYS = {'jump': r'_Jump_', 'land': r'_Land_', 'breath': r'_Breath_(Mouth_)?(Moderate|Gasp)', 'hello': r'_(Nod|Reflexion_Mouth_Open)_',
        'laugh': r'_Laugh_Short_', 'idle': r'_(Sigh|Reflexion_Mouth_Close|Throat_Cleaning)_'}

# --- Helpers -----------------------------------------------------------------------------------------------

def db(x): return 10 ** (x / 20)
def rms(x): return float(np.sqrt(np.mean(x ** 2)) + 1e-9)
def files(pattern): return sorted(f.replace('\\', '/') for f in glob.glob(PACK + '/**/*.wav', recursive=True) if re.search(pattern, f.replace('\\', '/')))

def load(path, mono=False):
    sound = aud.Sound.file(path)
    if sound.specs[0] != RATE:
        sound = sound.resample(RATE, 3)
    data = np.array(sound.data(), dtype=np.float64)
    data = data.reshape(len(data), -1)
    return data.mean(1, keepdims=True) if mono else data

def band(x, low, high, soft=0.5):
    """Keeps what lies between two pitches (Hz), with gentle edges. Works around the loop, so loops stay seamless."""
    spectrum = np.fft.rfft(x, axis=0)
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / RATE), 0.01)
    keep = 1 / (1 + (low / f) ** (2 / soft)) / (1 + (f / high) ** (2 / soft)) if low > 0 else 1 / (1 + (f / high) ** (2 / soft))
    return np.fft.irfft(spectrum * keep[:, None] if x.ndim > 1 else spectrum * keep, len(x), axis=0)

def ring(x, pitches):
    """Lets a sound ring through a body: [(Hz, seconds, strength), ...]."""
    out = np.zeros(len(x))
    size = 2 ** int(np.ceil(np.log2(len(x) + RATE)))
    X = np.fft.rfft(x, size)
    for hz, long, strong in pitches:
        t = np.arange(int(min(long * 7, 1.0) * RATE)) / RATE
        out += np.fft.irfft(X * np.fft.rfft(np.exp(-t / long) * np.sin(2 * np.pi * hz * t), size), size)[:len(x)] * strong
    return out

def tidy(x):
    """Cuts silence from both ends of a short sound, with a soft start and end."""
    loud = np.abs(x).max(1)
    on = np.nonzero(loud > max(loud.max() * 0.012, 1e-5))[0]
    x = x[max(on[0] - 96, 0):on[-1] + 480].copy()
    fade_in, fade_out = min(96, len(x) // 4), min(1400, len(x) // 3)
    x[:fade_in] *= np.linspace(0, 1, fade_in)[:, None]
    x[-fade_out:] *= (np.linspace(1, 0, fade_out) ** 2)[:, None]
    return x

def punch(x):
    """Loudness of the loudest 50 ms."""
    n = int(RATE * 0.05)
    power = np.convolve((x ** 2).mean(1), np.ones(n) / n, 'same') if len(x) > n else np.array([np.mean(x ** 2)])
    return float(np.sqrt(power.max()) + 1e-9)

def save(x, folder, name, quality=112000):
    x = np.asarray(x, dtype=np.float64).reshape(len(x), -1)
    top = np.abs(x).max()
    if top > 0.89:                       # Rounds off the few highest peaks, rather than making everything quieter.
        x = np.where(np.abs(x) > 0.6, np.sign(x) * (0.6 + 0.29 * np.tanh((np.abs(x) - 0.6) / 0.29)), x)
    os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    path = os.path.join(OUT, folder, name + '.ogg')
    channels = x.shape[1]
    sound = aud.Sound.buffer(np.ascontiguousarray(x, dtype=np.float32), RATE)
    sound.write(path, RATE, channels, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, quality if channels == 2 else quality * 3 // 4)

def save_bed(x, name): save(x * db(BED_LEVEL) / rms(x), 'beds', name)

def save_set(sounds, folder, level=SHOT_LEVEL):
    """Versions of one sound. All get nearer to the same loudness, but keep a little of their own difference."""
    sounds = [tidy(s.reshape(len(s), -1)) for s in sounds]
    usual = np.median([punch(s) for s in sounds])
    for i, s in enumerate(sounds):
        s = s * (usual / punch(s)) ** 0.7 * db(level) / usual
        save(s, folder, '%02d' % (i + 1))

def spread(some, most):
    """An even pick, so every variety in a long list is heard."""
    return some if len(some) <= most else [some[int(i * len(some) / most)] for i in range(most)]

def wanted(folder):
    if ONLY and folder.split('/')[0] not in ONLY:
        return False
    if folder != 'beds':
        shutil.rmtree(os.path.join(OUT, folder), ignore_errors=True)
    print('making', folder, flush=True)
    return True

# --- Recordings --------------------------------------------------------------------------------------------

def make_beds():
    for name, pattern in BEDS.items():
        found = files(pattern)
        assert found, 'nothing for ' + name
        x = load(found[0], name in MONO)
        x = x - x.mean(0)
        if name in ('neon', 'neon_low', 'current'): x = band(x, 60, 5000)
        if name == 'machines': x = band(x, 25, 2500)
        if name == 'rolling': x = band(x, 90, 9000)
        save_bed(x, name)

def make_steps():
    for name, theirs in GROUNDS.items():
        inside = '/Footsteps_%s/' % theirs
        everything = [f for f in files(re.escape(inside)) if '/Foley' not in f]
        for way, pattern in {'walk': r'_Walk', 'run': r'_Run', 'jump': r'_Jump_Start|_Start_', 'land': r'_Land_\d'}.items():
            found = [f for f in everything if re.search(pattern, f.split('/')[-1])]
            if found:
                save_set([load(f, True) for f in spread(found, MOST if way in ('walk', 'run') else 6)], 'steps/%s_%s' % (name, way))
    save_set([load(f, True) for f in files('/Foley_Grass/')], 'steps/swish')

def make_voices():
    for name, (who, which) in VOICES.items():
        for what, pattern in SAYS.items():
            found = [f for f in files('Voice_%s_%s' % (who, which)) if re.search(pattern, f) and 'Shocked' not in f and 'Frozen' not in f]
            sounds = [load(f, True) for f in found]
            sounds = [s for s in sounds if len(s) < RATE * 9]
            if sounds:
                save_set(spread(sounds, 8), 'voices/%s_%s' % (name, what))

def make_work():
    clink = files(r'Truck_Seat_Belt|Truck_Buttons_Interior_Mono_(03|04|08|09)|Car_Seat_Belt')
    save_set([band(load(f, True), 250, 15000) for f in spread(clink, 12)], 'work/clink')
    save_set([load(f, True) for f in files(r'Car_Hand_Brake')], 'work/ratchet')
    save_set([load(f, True) for f in files(r'Truck_Trunk_Closing_Mono|Car_Trunk_Close_Impact')], 'work/clunk')
    save_set([load(f, True) for f in files(r'Truck_Body_Movement')], 'work/creak')
    save_set([load(f, True)[:int(RATE * 2.2)] for f in files(r'Cloth_(Coat|Winter)|Backpack')], 'work/cloth')

# --- Made from nothing -------------------------------------------------------------------------------------

def bolt(rng, near, long):
    """Thunder as it really comes about: a crooked channel kilometres long, every bit of it bangs at once,
    and the bangs arrive one after another. Two ears hear it slightly differently."""
    steps = 900
    way = np.cumsum(rng.normal(0, 1, (steps, 3)) * [9, 9, 3] + [rng.normal(0, 1.5), rng.normal(0, 1.5), 5.5], 0)
    way += np.cumsum(np.cumsum(rng.normal(0, 0.35, (steps, 3)) * [1, 1, 0.2], 0) * 0.03, 0)
    way[:, 0] += near
    pieces = [(way, 1.0)]
    for _ in range(rng.integers(3, 6)):                 # Side branches.
        start = way[rng.integers(80, steps - 80)]
        n = rng.integers(100, 300)
        pieces.append((start + np.cumsum(rng.normal(0, 1, (n, 3)) * [10, 10, 4] + rng.normal(0, 5, 3) * [1, 1, 0.3], 0), rng.uniform(0.3, 0.6)))
    count = int(RATE * long)
    out = np.zeros((count, 2))
    strokes = [(0.0, 1.0)] + [(rng.uniform(0.05, 0.4), rng.uniform(0.3, 0.7)) for _ in range(rng.integers(1, 3))]
    t0 = min(np.linalg.norm(p, axis=1).min() for p, _ in pieces) / 340
    for ear in range(2):
        clicks = {k: np.zeros(count) for k in range(5)} # Nearer bits are sharper: air swallows high notes on the way.
        for points, strength in pieces:
            far = np.linalg.norm(points - [0, 14 * ear, 0], axis=1)
            loud = strength * rng.gamma(0.7, 1.0, len(points)) / far * near
            for after, share in strokes:
                at = ((far / 340 - t0 + after) * RATE).astype(int)
                ok = at < count
                layer = np.clip(np.log2(np.maximum(far / 350, 1)) * 1.6, 0, 4).astype(int)
                for k in range(5):
                    use = ok & (layer == k)
                    np.add.at(clicks[k], at[use], loud[use] * share)
        for k, high in enumerate([5000, 1700, 750, 380, 200]):
            n = int(RATE * (0.006 + 0.007 * k))         # One bang: up, down, and up again.
            wave = np.linspace(1, -1, n) * np.hanning(n) ** 0.3
            size = 2 ** int(np.ceil(np.log2(count + n)))
            out[:, ear] += band(np.fft.irfft(np.fft.rfft(clicks[k], size) * np.fft.rfft(wave, size), size)[:count], 22, high)
    t = np.arange(count) / RATE
    air = rng.normal(0, 1, (count, 2))
    body = np.convolve(np.abs(out).mean(1), np.ones(6000) / 6000, 'same')
    out += band(air, 25, 260) * body[:, None] * 3.5     # Echo from the hills and clouds.
    late = np.roll(out[:, ::-1], int(RATE * 0.31), 0); late[:int(RATE * 0.31)] = 0
    out += band(late, 20, 240) * 0.5
    out *= (np.minimum(1, (long - t) / (long * 0.55)) ** 1.4)[:, None]
    # Evens it out a little, so the long roll after the crack can still be heard.
    level = np.sqrt(np.convolve((out ** 2).mean(1), np.ones(9600) / 9600, 'same')) + 1e-9
    return out * ((level / level.max() + 0.03) ** -0.35)[:, None]

def make_thunder():
    rng = np.random.default_rng(11)
    save_set([bolt(rng, 420, 11) for _ in range(5)], 'thunder/near', -11)
    save_set([bolt(rng, 1500, 13) for _ in range(5)], 'thunder/far', -14)

def make_engine():
    """A big V-twin: two bangs close together, then a wait. Each loop holds many turns, all slightly different."""
    for name, rpm, open_ in [('idle', 850, .25), ('low', 1700, .5), ('middle', 2900, .75), ('high', 4300, 1.0)]:
        rng = np.random.default_rng(rpm)
        turn = 120 / rpm                                 # Seconds for both cylinders to fire once.
        turns = int(round(6 / turn))
        count = int(round(turns * turn * RATE))
        bangs, valves = np.zeros(count), np.zeros(count)
        loose = 0.02 if name == 'idle' else 0.006
        for i in range(turns):
            for part, strong in ((0, 1.0), (315 / 720, 0.86)):
                at = int((i + part + rng.normal(0, loose)) * turn * RATE) % count
                n = int(RATE * 0.011)
                shape = np.exp(-np.arange(n) / (RATE * 0.0028)) * (1 + rng.normal(0, 0.5, n) * open_)
                bangs[(at + np.arange(n)) % count] += shape * strong * (1 + rng.normal(0, 0.09))
            for tick in range(4):
                at = int((i + tick / 4 + rng.normal(0, 0.004)) * turn * RATE) % count
                valves[at] += rng.uniform(0.5, 1)
        def around(x, pitches): return ring(np.tile(x, 3), pitches)[count:2 * count]
        pipe = around(bangs, [(74, .03, 1.0), (128, .022, .9), (235, .012, .7), (430, .007, .5 + .3 * open_), (900, .004, .35 * open_)])
        metal = around(valves, [(1900, .003, 1), (3300, .002, .8), (5200, .0015, .5)])
        breath = band(rng.normal(0, 1, count), 200, 2600) * (0.35 + around(bangs, [(20, .02, 1)]).clip(0) / 60)
        x = np.tanh(pipe / rms(pipe) * (0.6 + open_ * 0.5)) + metal / rms(metal) * 0.06 + breath / rms(breath) * (0.05 + 0.1 * open_)
        x = band(x, 34, 7000)
        save((x * db(-20) / rms(x)), 'engine', name)
    start = load(files('Start_Engine_Exterior')[0], True)
    save_set([start], 'engine/start', -15)
    save_set([load(files('Stop_Engine_Exterior')[0], True)], 'engine/stop', -22)
    rng = np.random.default_rng(5)
    count = RATE * 7
    skid = band(rng.normal(0, 1, count), 300, 5200) * (0.6 + 0.4 * np.abs(band(rng.normal(0, 1, count), 3, 25)) / 0.03).clip(0, 1.6)
    save(skid * db(-22) / rms(skid), 'engine', 'skid')

def creak(rng, long, slow, fast, body):
    """Wood that sticks and slips against its hinge: tiny jerks, quicker as the door moves quicker."""
    count = int(RATE * long)
    t = np.linspace(0, 1, count)
    pace = slow + (fast - slow) * np.sin(np.pi * t ** 0.8) ** 1.5
    pace *= 1 + 0.25 * np.interp(t, np.linspace(0, 1, 14), rng.normal(0, 1, 14))
    phase = np.cumsum(pace.clip(6)) / RATE
    jerks = np.zeros(count)
    where = np.nonzero(np.diff(np.floor(phase + 0.18 * np.interp(t, np.linspace(0, 1, 300), rng.normal(0, 1, 300)))) > 0)[0]
    jerks[where] = rng.gamma(4, .25, len(where))
    grain = np.interp(t, np.linspace(0, 1, 20), rng.uniform(0.15, 1, 20)) * np.sin(np.pi * t) ** 0.5
    x = ring(jerks * grain, [(h * body, d, a) for h, d, a in ((310, .006, .7), (640, .007, 1), (1130, .005, .8), (1900, .003, .5), (3100, .002, .25))])
    return x / np.abs(x).max()

def place(out, x, at, loud):
    n = int(at * RATE); m = min(len(x), len(out) - n)
    out[n:n + m] += x[:m] * loud

def make_doors():
    rng = np.random.default_rng(21)
    real = load(files('Door_Wood_Open')[0], True)[:, 0]; real /= np.abs(real).max()
    latches = [load(f, True)[:, 0] for f in spread(files(r'Truck_Seat_Belt|Truck_Buttons_Interior_Mono_(05|06|10|15)'), 6)]
    thuds = [load(f, True)[:, 0] for f in spread(files(r'Footsteps_Wood_Jump/.*Land'), 4) + files(r'Truck_Trunk_Closing_Mono_0[2-4]')]
    low = lambda x, slower: np.interp(np.arange(0, len(x), slower), np.arange(len(x)), x)
    opens, closes = [], []
    for i in range(6):
        latch = low(latches[i], rng.uniform(.62, .8)); latch /= np.abs(latch).max()
        out = np.zeros(int(RATE * 1.5))
        place(out, low(real, rng.uniform(.88, 1.08)), 0, .8)
        place(out, latch, 0, .22)
        place(out, creak(rng, rng.uniform(.65, 1.0), rng.uniform(14, 26), rng.uniform(55, 120), rng.uniform(.8, 1.2)), rng.uniform(.15, .3), rng.uniform(.13, .3))
        opens.append(out[:, None])
        out = np.zeros(int(RATE * 1.7))
        place(out, creak(rng, rng.uniform(.5, .75), rng.uniform(14, 26), rng.uniform(50, 110), rng.uniform(.8, 1.2)), .05, rng.uniform(.1, .22))
        thud = band(low(thuds[i % len(thuds)], rng.uniform(.6, .75)), 45, 2600); thud /= np.abs(thud).max()
        place(out, thud, .84, .9)                        # The door reaches its frame after 0.9 seconds.
        place(out, latch, .89, .3)
        closes.append(out[:, None])
    save_set(opens, 'doors/open'); save_set(closes, 'doors/close')

def make_things():
    rng = np.random.default_rng(31)
    sparks = []
    for _ in range(6):
        x = np.zeros(int(RATE * rng.uniform(.35, .8)))
        for burst in range(rng.integers(2, 5)):
            at, n = rng.integers(0, len(x) * 3 // 4), rng.integers(1200, 6000)
            n = min(n, len(x) - at)
            x[at:at + n] += rng.normal(0, 1, n) * np.exp(-np.linspace(0, 5, n)) * (np.sin(2 * np.pi * 100 * np.arange(n) / RATE) > rng.uniform(-.3, .5)) * rng.uniform(.4, 1)
        sparks.append(band(x, 900, 12000)[:, None])
    save_set(sparks, 'things/spark', -20)
    count = RATE * 11
    hiss = band(rng.normal(0, 1, count), 1400, 8000) * (1 + .25 * band(rng.normal(0, 1, count), 0, 2.5) / 0.012).clip(.4, 1.8)
    save_bed(hiss, 'steam')
    beats = []
    for _ in range(4):
        n = int(RATE * .5); t = np.arange(n) / RATE
        x = np.sin(2 * np.pi * (38 * t + 1.1 * (1 - np.exp(-t * 28)))) * np.exp(-t * rng.uniform(9, 12)) * (1 - np.exp(-t * 180))
        beats.append((x + band(rng.normal(0, 1, n), 40, 190) * np.exp(-t * 16) * 1.4)[:, None])
    save_set(beats, 'things/heartbeat', -14)
    train = load(files('Truck_Drive_Exterior_Loop_Stereo_01')[0], True)[:, 0]
    count = len(train)
    train = band(train, 30, 1800) / rms(train) * .7 + band(rng.normal(0, 1, count), 28, 140) * 5
    clack = load(files('Truck_Trunk_Closing_Mono_02')[0], True)[:, 0]; clack = clack / rms(clack[:RATE // 4])
    beat = count / 8
    for i in range(8):                                   # Wheels over the joints of the rails: ta-tam, ta-tam.
        for part, loud in ((0, .8), (.17, 1), (.5, .6), (.67, .75)):
            at = int((i + part) * beat); n = min(len(clack), RATE)
            train[(at + np.arange(n)) % count] += clack[:n] * loud * rng.uniform(.6, .9) * .8
    save_bed(train, 'train')

def make_suit():
    """Armor that flies in and locks on (scripts/suit_up.gd), a blast of light, a visor, and a sword drawn from its sheath."""
    rng = np.random.default_rng(47); noise = lambda n: rng.normal(0, 1, n); T = lambda long: np.arange(int(RATE * long)) / RATE; norm = lambda x: x / np.abs(x).max()
    def sweep(t, a, b, bend=1.): f = a * (b / a) ** ((t / t[-1]) ** bend); return np.sin(2 * np.pi * np.cumsum(f) / RATE)
    def clank(size, long=.5):      # a hard knock, ringing through a plate, and the bolt behind it
        t = T(long); hit = noise(len(t)) * np.exp(-t * 900); x = ring(hit, [(h * size, d, a) for h, d, a in ((190, .05, 1.6), (430, .045, 1), (905, .035, .8), (1730, .028, .55), (2890, .020, .4), (4700, .012, .25))]); out = norm(x)
        place(out, norm(band(noise(int(RATE * .03)) * np.exp(-T(.03) * 260), 1500, 9000)), rng.uniform(.035, .06), .5); return out + norm(np.sin(2 * np.pi * (75 * t + 1.2 * (1 - np.exp(-t * 40)))) * np.exp(-t * 26)) * .8
    save_set([clank(rng.uniform(.8, 1.3))[:, None] for _ in range(8)], 'suit/lock', -15)
    def rush():
        t = T(rng.uniform(.35, .5)); u = t / t[-1]; x = band(noise(len(t)), 300, 2600) * np.sin(np.pi * u ** 1.6) ** 2; return (norm(x) + .25 * sweep(t, 240, 620) * np.sin(np.pi * u) ** 2)[:, None]
    save_set([rush() for _ in range(5)], 'suit/rush', -22)
    def charge():
        t = T(.95); u = t / t[-1]; x = sum(sweep(t, f * k, f * 3.2 * k, 1.4) / k for k in (1, 2.01, 3.02) for f in (rng.uniform(68, 74),)); return ((norm(x) * .7 + norm(band(noise(len(t)), 900, 6000)) * .5 * u ** 2 + .3 * sweep(t, 700, 2600, 1.7) * u ** 2) * u ** 1.5 * np.clip((1 - u) * 30, 0, 1))[:, None]
    save_set([charge() for _ in range(4)], 'suit/charge', -17)
    def burst():
        t = T(1.7); low = np.sin(2 * np.pi * (34 * t + 3.2 * (1 - np.exp(-t * 14)))) * np.exp(-t * 3.4); air = band(noise(len(t)), 120, 5000) * np.exp(-t * 7); glass = ring(noise(len(t)) * (rng.random(len(t)) > .9985) * np.exp(-t * 2.6), [(rng.uniform(1800, 6500), rng.uniform(.05, .14), 1) for _ in range(9)]); return (norm(low) + norm(air) * .8 + norm(glass) * .32)[:, None]
    save_set([burst() for _ in range(4)], 'suit/burst', -11)
    def visor():
        t = T(.75); u = t / t[-1]; slide = band(noise(len(t)), 1200, 7000) * np.sin(np.pi * np.clip(u / .62, 0, 1)) ** .7; motor = np.sign(sweep(t, 150, 310)) * (u < .62) * .12; out = norm(slide) * .35 + band(motor, 200, 2400); place(out, clank(1.7, .28), .47, .9); place(out, norm(band(noise(int(RATE * .2)) * np.exp(-T(.2) * 16), 2500, 11000)), .52, .3); return out[:, None]
    save_set([visor() for _ in range(4)], 'suit/visor', -16)
    def draw():
        t = T(1.5); u = np.clip(t / .24, 0, 1); scrape = band(noise(len(t)), 2200, 11000) * np.where(t < .24, .3 + u, 0) * (.7 + .3 * np.sin(2 * np.pi * 95 * t)); k = rng.uniform(.93, 1.07); bell = sum(a * np.sin(2 * np.pi * h * k * t) * np.exp(-t * d) for h, a, d in ((1890, .6, 4), (3170, 1, 3.4), (3190, .8, 3.1), (5230, .5, 5), (7410, .3, 7))) * np.clip((t - .16) * 14, 0, 1); return (norm(scrape) * .6 + norm(bell) * .42)[:, None]
    save_set([draw() for _ in range(4)], 'suit/draw', -17)

for folder, make in {'suit': make_suit, 'beds': make_beds, 'steps': make_steps, 'voices': make_voices, 'work': make_work, 'thunder': make_thunder,
                     'engine': make_engine, 'doors': make_doors, 'things': make_things}.items():
    if wanted(folder):
        make()
total = [os.path.join(r, f) for r, _, fs in os.walk(OUT) for f in fs if f.endswith('.ogg')]
print('%d sounds, %.1f MB' % (len(total), sum(map(os.path.getsize, total)) / 1e6))
