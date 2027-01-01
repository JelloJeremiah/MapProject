# Setting up the character kit

Run `python tools/character_kit/make.py check` to see what is missing. If something is installed in another place, write `tools/character_kit/paths.json` (it stays on this computer):

```json
{"blender": "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe", "comfyui": "E:/ComfyUI_windows_portable", "opencv": "E:/opencv"}
```

## Needed by everyone
- **Blender 5.2 or newer**, free: https://www.blender.org or on Steam.
- **Python 3 with OpenCV and NumPy**: `pip install opencv-python numpy`.
- **A plain face.** The kit replaces every sculpted face with a properly built one. Make it once:
  1. Install **VRoid Studio**, free: https://vroid.com/en/studio
  2. Create a new model (a male or a female one; its face is the starting point for everyone you make). Leave the face as it is, or adjust it to taste. Hair and clothes do not matter.
  3. Export it as VRM 0.0, without reducing polygons or materials.
  4. Put the file in `tools/character_kit/base/`, as the only model there. To change it later, delete everything in that folder except `.gitignore` first.

  Read VRoid Studio's terms before sharing or selling what you make. The plain face is not part of this project, so it is never uploaded.

## Needed only for sculpting: an NVIDIA graphics card with 8 GB or more
Characters made on one of the finished bodies, the usual way, do not need this (see `BASES.md` in the `new-character` skill).

Someone without one can have a friend run the `sculpt` step.
1. **ComfyUI**, the portable Windows version for NVIDIA: https://github.com/comfyanonymous/ComfyUI/releases. Unpack it anywhere with 20 GB free.
2. In its template list, open the **TRELLIS.2** image-to-3D template and let it download its models (about 8.5 GB). The kit expects these file names:
   - `diffusion_models/trellis_2_int8_convrot.safetensors`
   - `vae/trellis_2_shape_vae_bf16.safetensors`
   - `vae/trellis_2_texture_vae_bf16.safetensors`
   - `clip_vision/dino_v3_vit_l.safetensors`

The kit starts ComfyUI by itself and closes it afterward.
