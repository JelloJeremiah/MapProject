"""Makes movement from a written description with Kimodo (NVIDIA), as BVH files laid out like the Carnegie Mellon recordings,
so that everything that reads those (mocap.py, make_moves.py) reads these too. Realistic people only, no monsters.
Kimodo is installed outside the project, in <home>/Kimodo; KIMODO names another place. Meta's Llama 3 must be approved on Hugging Face.
<home>/Kimodo/env/Scripts/python.exe tools/motion_kit/describe.py <folder> "wave:4:A person waves with the right hand." "sit:6:A person ..."
Each is name:seconds:description. Three takes of each are made (TAKES), saved as <name>_1.bvh and so on.
The text model needs 16 GB at once, more than most computers have free. Here its layers pass through the graphics card one by one,
which needs about 2 GB. Descriptions read once are kept in <home>/Kimodo/work/read, so trying more takes of one is quick."""
import glob, hashlib, json, os, sys, time
import numpy as np
os.environ.setdefault('HF_HUB_OFFLINE', '1'); os.environ.setdefault('LOCAL_CACHE', 'true')
HOME = os.environ.get('KIMODO', os.path.expanduser('~/Kimodo')); sys.path.insert(0, HOME + '/kimodo')
import torch
TAKES, STEPS, SEED = 3, 100, 1        # Kimodo's own clean-up of sliding feet needs a compiler and is left out: Recorded.hold_feet in make_moves.py plants them
LLAMA, FIRST, SECOND = 'meta-llama/Meta-Llama-3-8B-Instruct', 'McGill-NLP/LLM2Vec-Meta-Llama-3-8B-Instruct-mntp', 'McGill-NLP/LLM2Vec-Meta-Llama-3-8B-Instruct-mntp-supervised'

class Reader:
    """Llama 3 with its two add-ons (LLM2Vec), giving the same numbers as Kimodo's own loader."""
    def __init__(self, base, first, second, name=LLAMA, device='cuda'):
        from safetensors import safe_open
        from transformers import AutoConfig, AutoTokenizer
        from kimodo.model.llm2vec.llm2vec import LLM2Vec
        from kimodo.model.llm2vec.models.bidirectional_llama import LlamaBiModel, LlamaRotaryEmbedding
        self.dev = device; self.where = {}
        for f in sorted(glob.glob(base + '/*.safetensors')):
            s = safe_open(f, 'pt', device=device); self.where.update({k.removeprefix('model.'): s for k in s.keys()})
        self.pre = 'model.' if any('model.layers.0.' in k for k in next(iter(self.where.values())).keys()) else ''
        self.add = [(safe_open(d + '/adapter_model.safetensors', 'pt', device=device), (lambda c: c['lora_alpha'] / c['r'])(json.load(open(d + '/adapter_config.json')))) for d in (first, second)]
        config = AutoConfig.from_pretrained(base); config._name_or_path = name; config.use_cache = False
        with torch.device('meta'): m = LlamaBiModel(config)
        m = m.to(torch.bfloat16); m.rotary_emb = LlamaRotaryEmbedding(config=config).to(device)
        m.embed_tokens.load_state_dict({'weight': self.get('embed_tokens.weight')}, assign=True); m.norm.load_state_dict({'weight': self.get('norm.weight')}, assign=True)
        self.now = {}
        for i, layer in enumerate(m.layers):
            layer.register_forward_pre_hook(lambda l, a, i=i: self.bring(l, i)); layer.register_forward_hook(lambda l, a, o: self.drop(l))
            for n, part in layer.named_modules():
                if isinstance(part, torch.nn.Linear): part.register_forward_hook(lambda p, a, o, n=n: self.extra(n, a[0], o))
        tok = AutoTokenizer.from_pretrained(first); tok.pad_token = tok.eos_token; tok.padding_side = 'left'
        self.model = LLM2Vec(m.eval(), tok); self.model.to = lambda *_: self.model
    def get(self, k): return self.where[k].get_tensor(self.pre + k).to(torch.bfloat16)
    def bring(self, layer, i):
        sd = {k: self.get(f'layers.{i}.{k}') for k in layer.state_dict()}; self.now = {}
        for n in {k.removesuffix('.weight') for k in sd if '_proj' in k}:
            a, b = [[f.get_tensor(f'base_model.model.layers.{i}.{n}.lora_{x}.weight') for x in 'AB'] for f, _ in self.add]
            sd[n + '.weight'] += ((a[1].float() @ a[0].float()) * self.add[0][1]).to(torch.bfloat16); self.now[n] = b
        layer.load_state_dict(sd, assign=True)
    def drop(self, layer): layer.to('meta'); self.now = {}
    def extra(self, n, x, out): A, B = self.now[n]; return (out + (x.to(A.dtype) @ A.T @ B.T) * self.add[1][1]).to(out.dtype)
    @torch.no_grad()
    def __call__(self, texts): return self.model.encode(list(texts), batch_size=1, show_progress_bar=False, device=self.dev).float().cpu()

class Read:
    """Stands in for Kimodo's text model, with descriptions that were read beforehand."""
    def __init__(self, known): self.known = known
    def to(self, _): return self
    def eval(self): return self
    def get_device(self): return 'cuda'
    def __call__(self, t):
        one = isinstance(t, str); e = torch.stack([self.known[x] for x in ([t] if one else t)])[:, None].to('cuda'); return (e[0], 1) if one else (e, [1] * len(e))

def folder(repo):
    from huggingface_hub import snapshot_download
    return snapshot_download(repo, local_files_only=True, ignore_patterns=['original/*'])      # original/ is a second copy of Llama nobody needs
def read(texts):
    keep = HOME + '/work/read/'; os.makedirs(keep, exist_ok=True); file = lambda t: keep + hashlib.sha1(t.encode()).hexdigest() + '.pt'
    new = [t for t in dict.fromkeys(texts) if not os.path.exists(file(t))]
    if new:
        r = Reader(folder(LLAMA), folder(FIRST), folder(SECOND))
        for t, e in zip(new, r(new)): torch.save(e.clone(), file(t))
        del r; torch.cuda.empty_cache()
    return {t: torch.load(file(t)) for t in texts}

# Names in the Carnegie Mellon files, their parents and the same joints in Kimodo's skeleton.
JOINTS = [('Hips', None, 'Hips')] + [j for s in ('Left', 'Right') for j in ((s + 'UpLeg', 'Hips', s + 'Leg'), (s + 'Leg', s + 'UpLeg', s + 'Shin'), (s + 'Foot', s + 'Leg', s + 'Foot'), (s + 'ToeBase', s + 'Foot', s + 'ToeBase'))] + [
    ('LowerBack', 'Hips', 'Spine1'), ('Spine', 'LowerBack', 'Spine2'), ('Spine1', 'Spine', 'Chest'), ('Neck', 'Spine1', 'Neck1'), ('Neck1', 'Neck', 'Neck2'), ('Head', 'Neck1', 'Head')] + [
    j for s in ('Left', 'Right') for j in ((s + 'Shoulder', 'Spine1', s + 'Shoulder'), (s + 'Arm', s + 'Shoulder', s + 'Arm'), (s + 'ForeArm', s + 'Arm', s + 'ForeArm'), (s + 'Hand', s + 'ForeArm', s + 'Hand'))]
def write(path, places, turns, rest, names, fps):
    """places: frames x joints x 3 in metres, turns: how far each joint is turned from the T-pose. The first frame is the T-pose, as in the recordings."""
    at = {n: names.index(k) for n, _, k in JOINTS}; up = {n: p for n, p, _ in JOINTS}; kids = {n: [m for m, p, _ in JOINTS if p == n] for n in up}; out, order = ['HIERARCHY'], []
    def tell(n, d):
        t = '\t' * d; o = rest[at[n]] - (rest[at[up[n]]] if up[n] else rest[at[n]]); order.append(n)
        out.extend([t + ('JOINT ' if up[n] else 'ROOT ') + n, t + '{', t + '\tOFFSET %.5f %.5f %.5f' % tuple(o * 100), t + ('\tCHANNELS 3' if up[n] else '\tCHANNELS 6 Xposition Yposition Zposition') + ' Zrotation Yrotation Xrotation'])
        for k in kids[n]: tell(k, d + 1)
        if not kids[n]: out.extend([t + '\tEnd Site', t + '\t{', t + '\t\tOFFSET 0 0 0', t + '\t}'])
        out.append(t + '}')
    tell('Hips', 0); T = len(places); rows = [places[:, at['Hips']] * 100]
    for n in order:
        g = turns[:, at[n]]; r = g if not up[n] else np.swapaxes(turns[:, at[up[n]]], -1, -2) @ g
        rows.append(np.degrees(np.stack([np.arctan2(r[:, 1, 0], r[:, 0, 0]), np.arcsin(np.clip(-r[:, 2, 0], -1, 1)), np.arctan2(r[:, 2, 1], r[:, 2, 2])], 1)))
    rows = np.concatenate(rows, 1); first = np.zeros((1, rows.shape[1])); first[0, 1] = rest[at['Hips']][1] * 100; rows = np.concatenate([first, rows])
    out += ['MOTION', 'Frames: %d' % (T + 1), 'Frame Time: %.7f' % (1 / fps)] + [' '.join('%.4f' % v for v in r) for r in rows]; open(path, 'w').write('\n'.join(out) + '\n')

def main(out, *wishes):
    from kimodo import load_model
    os.makedirs(out, exist_ok=True); wishes = [w.split(':', 2) for w in wishes]; t = time.time(); known = read([w[2] for w in wishes] + ['']); print('read in %.0f s' % (time.time() - t), flush=True)
    m = load_model('Kimodo-SOMA-RP-v1.2', device='cuda', text_encoder=Read(known)); k = m.skeleton; k = getattr(k, 'somaskel77', k); names = list(k.bone_order_names); rest = k.neutral_joints.cpu().numpy(); rest = rest - [0, rest[:, 1].min(), 0]
    for name, seconds, text in wishes:
        t = time.time(); torch.manual_seed(SEED); np.random.seed(SEED); made = m([text] * TAKES, [round(float(seconds) * m.fps)] * TAKES, num_denoising_steps=STEPS, post_processing=False, progress_bar=lambda x: x); num = lambda x: x.cpu().numpy() if torch.is_tensor(x) else np.asarray(x)
        P, G = num(made['posed_joints']), num(made['global_rot_mats'])
        for i in range(TAKES): write(f'{out}/{name}_{i + 1}.bvh', P[i], G[i], rest, names, m.fps)
        print('%s: %d takes in %.0f s, graphics memory %.1f GB' % (name, TAKES, time.time() - t, torch.cuda.max_memory_allocated() / 1e9), flush=True)
if __name__ == '__main__': main(*sys.argv[1:])
