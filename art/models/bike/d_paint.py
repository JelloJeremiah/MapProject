"""Worn paint, metal, rubber and leather, all worked out from the shape itself: chips on edges, dirt in corners, dust near the road."""
from kit import *

def look(name, color, metal=0, rough=.5, under=None, chips=0, rust=0, dust=.5, vary=.25, grime=.6, bump=.15, scratch=0, grain=70, coat=0, second=None):
    m = mat(name); m.use_nodes = True; T = m.node_tree; T.nodes.clear(); N, L = T.nodes, T.links
    def n(k, **s):
        x = N.new("ShaderNode" + k)
        for a, b in s.items(): setattr(x, a, b)
        return x
    def val(s): return s if isinstance(s, (int, float)) else None
    def M(op, a, b=0, c=0, clamp=False):
        x = n("Math", operation=op, use_clamp=clamp)
        for i, s in enumerate((a, b, c)):
            if val(s) is None: L.new(s, x.inputs[i])
            else: x.inputs[i].default_value = s
        return x.outputs[0]
    def step(s, a, b):
        x = n("MapRange", interpolation_type="SMOOTHSTEP"); L.new(s, x.inputs[0]); x.inputs[1].default_value, x.inputs[2].default_value = a, b; return x.outputs[0]
    def mix(f, a, b):
        x = n("Mix", data_type="RGBA"); A, B = x.inputs[6], x.inputs[7]
        for s, i in ((f, x.inputs[0]), (a, A), (b, B)):
            if isinstance(s, tuple): i.default_value = (*s, 1)
            elif isinstance(s, (int, float)): i.default_value = s
            else: L.new(s, i)
        return x.outputs[2]
    co = n("TexCoord").outputs["Object"]; geo = n("NewGeometry")
    def noise(scale, detail=5, r=.6, stretch=None):
        x = n("TexNoise"); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = detail; x.inputs["Roughness"].default_value = r; src = co
        if stretch: g = n("Mapping"); g.inputs["Scale"].default_value = stretch; g.inputs["Rotation"].default_value = (.3, .5, .2); L.new(co, g.inputs[0]); src = g.outputs[0]
        L.new(src, x.inputs["Vector"]); return x.outputs[0]
    big, mid, fine = noise(5), noise(22), noise(grain, 6)
    bev = n("Bevel", samples=6); bev.inputs[0].default_value = .0035; d = n("VectorMath", operation="DOT_PRODUCT"); L.new(bev.outputs[0], d.inputs[0]); L.new(geo.outputs["Normal"], d.inputs[1]); edge = step(M("SUBTRACT", 1, d.outputs["Value"]), .006, .10)
    ao = n("AmbientOcclusion", samples=6); ao.inputs["Distance"].default_value = .035; dirt = M("MULTIPLY", M("SUBTRACT", 1, ao.outputs["AO"]), M("ADD", .5, mid))
    xyz = n("SeparateXYZ"); L.new(co, xyz.inputs[0]); nz = n("SeparateXYZ"); L.new(geo.outputs["Normal"], nz.inputs[0])
    # hand-mixed color: broad patches of warmer and darker paint
    c = mix(step(big, .35, .68), tuple(x * (1 - vary) for x in color), tuple(min(1, x * (1 + vary * .8) + .012 * vary) for x in color))
    if second: c = mix(M("MULTIPLY", step(mid, .5, .72), .7), c, second)
    met, rg = metal, M("ADD", rough - .12, M("MULTIPLY", mid, .24)); hgt = M("MULTIPLY", fine, .25)
    if rust:
        r = step(M("ADD", M("ADD", M("MULTIPLY", big, .55), M("MULTIPLY", mid, .45)), M("ADD", M("MULTIPLY", edge, .10), M("MULTIPLY", dirt, .13))), .74 - rust * .2, .80 - rust * .2)
        c = mix(M("MULTIPLY", r, .92), c, mix(fine, (.075, .026, .012), (.33, .125, .04))); met = M("MULTIPLY", M("SUBTRACT", 1, r), metal); rg = M("MAXIMUM", rg, M("MULTIPLY", r, .85)); hgt = M("ADD", hgt, M("MULTIPLY", r, M("MULTIPLY", fine, .6)))
    if chips:
        k = M("ADD", M("MULTIPLY", edge, .30), M("ADD", M("MULTIPLY", mid, .55), M("MULTIPLY", fine, .45))); low = M("MULTIPLY", step(xyz.outputs[2], .75, .2), .04)
        chip = step(M("ADD", k, low), .80 - chips * .2, .815 - chips * .2); halo = step(M("ADD", k, low), .765 - chips * .2, .81 - chips * .2)
        c = mix(M("MULTIPLY", halo, .75), c, (.17, .07, .03)); c = mix(chip, c, under or (.30, .28, .26)); met = M("ADD", M("MULTIPLY", chip, .75), M("MULTIPLY", M("SUBTRACT", 1, chip), met)); rg = M("ADD", M("MULTIPLY", chip, .42), M("MULTIPLY", M("SUBTRACT", 1, chip), rg)); hgt = M("SUBTRACT", hgt, M("MULTIPLY", chip, .5))
    if scratch:
        s = step(noise(30, 3, .5, (1, 1, 26)), .66, .72); s2 = step(noise(26, 3, .5, (22, 1.2, 1)), .67, .73); s = M("MULTIPLY", M("MAXIMUM", s, s2), scratch * .55); c = mix(s, c, tuple(min(1, x * 1.7 + .07) for x in color)); rg = M("ADD", rg, M("MULTIPLY", s, .2))
    c = mix(M("MULTIPLY", step(dirt, .28, .95), grime), c, (.028, .021, .016)); rg = M("ADD", rg, M("MULTIPLY", dirt, .25 * grime))
    # road dust: thick low down, thin on anything facing up
    low = step(xyz.outputs[2], .62, .06); up = M("MULTIPLY", step(nz.outputs[2], .55, 1), .28); du = M("MULTIPLY", M("MULTIPLY", M("ADD", low, up), step(M("ADD", M("MULTIPLY", mid, .6), M("MULTIPLY", fine, .4)), .30, .72)), dust, clamp=True)
    c = mix(du, c, (.27, .195, .12)); rg = M("MAXIMUM", rg, M("MULTIPLY", du, .92)); met = M("MULTIPLY", met, M("SUBTRACT", 1, du))
    P = n("BsdfPrincipled"); L.new(c, P.inputs["Base Color"])
    for s, k in ((met, "Metallic"), (rg, "Roughness")):
        if val(s) is None: L.new(s, P.inputs[k])
        else: P.inputs[k].default_value = s
    if coat: P.inputs["Coat Weight"].default_value = coat; P.inputs["Coat Roughness"].default_value = .22
    B = n("Bump"); B.inputs["Strength"].default_value = bump; B.inputs["Distance"].default_value = .0012; L.new(hgt, B.inputs["Height"]); L.new(B.outputs[0], P.inputs["Normal"])
    L.new(P.outputs[0], n("OutputMaterial").inputs[0]); m.diffuse_color = (*color, 1)

BLUE = (.022, .085, .105)
look("paint", BLUE, 0, .40, chips=.96, rust=.64, dust=.6, vary=.38, scratch=.8, coat=.15, under=(.30, .27, .24))
look("cream", (.46, .36, .21), 0, .52, chips=.92, rust=.62, dust=.6, vary=.24, scratch=.6)
look("frame", (.022, .023, .025), 0, .48, chips=.90, rust=.62, dust=.7, scratch=.5)
look("black", (.018, .018, .019), .1, .55, chips=.75, rust=.55, dust=.5)
look("chrome", (.60, .57, .53), 1, .22, rust=.62, dust=.5, vary=.15, scratch=.7, bump=.08)
look("steel", (.32, .30, .28), 1, .44, rust=.78, dust=.6, bump=.2)
look("alloy", (.38, .36, .33), 1, .52, rust=.35, dust=.5, vary=.3, grime=1, bump=.14, second=(.17, .135, .10))
look("polished", (.50, .475, .43), 1, .34, dust=.45, vary=.22, grime=1, scratch=.9, bump=.06, second=(.30, .26, .21))
look("exhaust", (.46, .39, .31), 1, .34, rust=.78, dust=.45, vary=.35, scratch=.6, bump=.12, second=(.21, .11, .065))
look("brass", (.46, .29, .10), 1, .38, dust=.4, vary=.3, grime=.9, scratch=.4, second=(.13, .085, .045))
look("chainsteel", (.13, .115, .10), 1, .42, rust=.7, dust=.4)
look("tire", (.026, .025, .025), 0, .82, dust=.65, vary=.25, bump=.3, grain=110); look("rubber", (.022, .021, .021), 0, .68, dust=.45, bump=.15)
look("leather", (.135, .055, .024), 0, .52, dust=.35, vary=.38, scratch=.8, bump=.4, grain=230, second=(.25, .125, .062)); look("strap", (.07, .030, .015), 0, .55, dust=.3, vary=.3, scratch=.6, bump=.4, grain=200)
look("canvas", (.27, .22, .13), 0, .9, dust=.5, vary=.3, grime=.9); look("dial", (.014, .015, .016), 0, .5, dust=0, grime=0); look("red", (.33, .010, .006), 0, .16, dust=.15, grime=.2, coat=.5)
look("mirror", (.72, .74, .75), 1, .04, dust=.12, grime=.2, vary=.03, bump=0)
for nm, tint, alpha in (("glass", (.88, .87, .78), .30), ("clear", (.9, .92, .9), .03)):   # see-through covers
    m = mat(nm); m.use_nodes = True; T = m.node_tree; T.nodes.clear(); a = T.nodes.new("ShaderNodeBsdfTransparent"); b = T.nodes.new("ShaderNodeBsdfPrincipled"); b.inputs["Base Color"].default_value = (*tint, 1); b.inputs["Roughness"].default_value = .1; x = T.nodes.new("ShaderNodeMixShader"); x.inputs[0].default_value = alpha; o = T.nodes.new("ShaderNodeOutputMaterial")
    T.links.new(a.outputs[0], x.inputs[1]); T.links.new(b.outputs[0], x.inputs[2]); T.links.new(x.outputs[0], o.inputs[0]); m.diffuse_color = (*tint, 1)
bpy.ops.wm.save_as_mainfile(filepath=r"C:/MapProject/art/models/bike/bike.blend", copy=False)
result["saved"] = bpy.data.filepath
