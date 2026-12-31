"""Pictures of the shapes from several sides, joined by numpy. sheet(path, [(angle, size, centre, tilt)], (w, h))"""
import bpy, numpy as np, sys, os
def sheet(path, views, res=(520, 900)):
    from shapes import shot; keep = bpy.data.objects.get('YB_flat') or bpy.data.objects.new('YB_flat', bpy.data.cameras.new('YB_flat')); keep.data.type = 'ORTHO'
    s = bpy.data.scenes['YunaBattle']; s.collection.objects.link(keep) if keep.name not in s.collection.objects else None; s.camera = keep; out = []; t = os.path.join(bpy.app.tempdir, 'v.png')
    with bpy.context.temp_override(window=bpy.context.window_manager.windows[0], scene=s):
        for a, size, at, tilt in views:
            shot(t, a, size, at, res, tilt); i = bpy.data.images.load(t); p = np.empty(res[0] * res[1] * 4, np.float32); i.pixels.foreach_get(p); out.append(p.reshape(res[1], res[0], 4)); bpy.data.images.remove(i)
    p = np.hstack(out); i = bpy.data.images.new('sheet', p.shape[1], p.shape[0]); i.pixels.foreach_set(p.ravel()); i.filepath_raw = path; i.file_format = 'JPEG'; i.save(); bpy.data.images.remove(i)
