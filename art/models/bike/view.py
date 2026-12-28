"""Quick looks through the open Blender. Set SHOTS before running."""
from kit import *
import os
S = bpy.context.scene; cam = bpy.data.objects.get("Eye")
if not cam: cam = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye")); S.collection.objects.link(cam)
S.camera = cam; S.render.engine = "BLENDER_WORKBENCH"; h = S.display.shading; h.light = "STUDIO"; h.color_type = "MATERIAL"; h.show_cavity = True; h.cavity_type = "BOTH"; h.show_shadows = False
if not S.world: S.world = bpy.data.worlds.new("World")
for n, c in dict(tire=(.05, .05, .055), rubber=(.06, .06, .065), black=(.03, .03, .03), frame=(.07, .075, .08), chrome=(.6, .62, .64), steel=(.42, .42, .42), alloy=(.5, .49, .46), brass=(.5, .38, .18), paint=(.32, .06, .045), leather=(.17, .085, .045), glass=(.7, .72, .68), red=(.5, .03, .02), amber=(.7, .28, .02), cream=(.62, .54, .38), polished=(.62,.6,.55), exhaust=(.55,.5,.44), chainsteel=(.2,.18,.16), strap=(.1,.05,.03), dial=(.05,.05,.05), clear=(.4,.4,.4), mirror=(.75,.78,.8), canvas=(.3, .27, .17), rust=(.3, .13, .06)).items(): mat(n).diffuse_color = (*c, 1)
S.view_settings.view_transform = "Standard"; S.render.resolution_x, S.render.resolution_y = 900, 620; S.render.film_transparent = False
for n, at, look, lens in SHOTS:
    cam.location = at; cam.data.lens = lens; cam.data.clip_start = .01; cam.rotation_euler = (V(look) - V(at)).to_track_quat("-Z", "Y").to_euler()
    S.render.filepath = f"{OUT}/{n}.png"; bpy.ops.render.render(write_still=True)
