// Vagabond: cold steel corporate mark. Vector shapes, with the wear on layer masks.
var OUT = "C:/Users/Riley/Documents/GitHub/MapProject/art/logos/vagabond/block/";
var STEEL = [150, 160, 170], NIGHT = [12, 14, 17];
var WEAR = false, STREAKS = 0;           // chips and scratches; brushed streaks, 0 to 100
var SPECKS = 0.018, SCRATCHES = 0.007;   // share of the steel worn away
var BRUSHED = 55;                        // strength of the steel shading, 0 to 100
var WIDE = 3000, HIGH = 1000, S = 1.12, X0 = 161, Y0 = 276;
var c = charIDToTypeID, s = stringIDToTypeID, letters = [];

function put(list, op, x, k) {
  var o = [];
  for (var i = 0; i < k.length; i++) o.push([X0 + (k[i][0] + x) * S, Y0 + k[i][1] * S]);
  list.push({op: op, p: o});
}
function draw() {
  var x = 0, L = letters;
  var apex = [[78,0],[222,0],[300,400],[188,400],[177,330],[123,330],[112,400],[0,400]], eye = [[150,112],[169,244],[131,244]];
  put(L, 1, x, [[0,0],[114,0],[150,250],[186,0],[300,0],[222,400],[78,400]]); x += 237;
  put(L, 1, x, apex); put(L, 0, x, eye); x += 310;
  put(L, 1, x, [[48,0],[262,0],[262,100],[104,100],[104,300],[160,300],[160,176],[262,176],[262,352],[214,400],[48,400],[0,352],[0,48]]); x += 270;
  put(L, 1, x, apex); put(L, 0, x, eye); x += 314;
  put(L, 1, x, [[0,0],[222,0],[270,48],[270,174],[244,200],[270,226],[270,352],[222,400],[0,400]]);
  put(L, 0, x, [[104,98],[166,98],[166,152],[104,152]]); put(L, 0, x, [[104,248],[166,248],[166,302],[104,302]]); x += 286;
  // O: eight-sided ring with a plain four-point compass star
  function oct(r, q) { return [[200-q,200-r],[200+q,200-r],[200+r,200-q],[200+r,200+q],[200+q,200+r],[200-q,200+r],[200-r,200+q],[200-r,200-q]]; }
  put(L, 1, x, oct(200, 104)); put(L, 0, x, oct(116, 60));
  var st = [];
  for (var i = 0; i < 8; i++) { var r = i % 2 ? 28 : 88, t = i * Math.PI / 4; st.push([200 + Math.sin(t) * r, 200 - Math.cos(t) * r]); }
  put(L, 1, x, st); x += 414;
  put(L, 1, x, [[0,0],[112,0],[172,190],[172,0],[276,0],[276,400],[164,400],[104,210],[104,400],[0,400]]); x += 290;
  put(L, 1, x, [[0,0],[222,0],[270,48],[270,352],[222,400],[0,400]]);
  put(L, 0, x, [[104,100],[166,100],[166,300],[104,300]]);
}
function rgb(v) { var k = new SolidColor(); k.rgb.red = v[0]; k.rgb.green = v[1]; k.rgb.blue = v[2]; return k; }
function colorDesc(v) { var f = new ActionDescriptor(), k = new ActionDescriptor(); k.putDouble(c("Rd  "), v[0]); k.putDouble(c("Grn "), v[1]); k.putDouble(c("Bl  "), v[2]); f.putObject(c("Clr "), c("RGBC"), k); return f; }
function shape(d, list, color, name) {
  var arr = [];
  for (var i = 0; i < list.length; i++) {
    var sp = new SubPathInfo(), e = []; sp.closed = true; sp.operation = list[i].op ? ShapeOperation.SHAPEADD : ShapeOperation.SHAPESUBTRACT;
    for (var j = 0; j < list[i].p.length; j++) { var p = new PathPointInfo(); p.kind = PointKind.CORNERPOINT; p.anchor = p.leftDirection = p.rightDirection = list[i].p[j]; e.push(p); }
    sp.entireSubPath = e; arr.push(sp);
  }
  var path = d.pathItems.add(name, arr); path.select();
  var a = new ActionDescriptor(), r = new ActionReference(), l = new ActionDescriptor();
  r.putClass(s("contentLayer")); a.putReference(c("null"), r); l.putObject(c("Type"), s("solidColorLayer"), colorDesc(color)); a.putObject(c("Usng"), s("contentLayer"), l);
  executeAction(c("Mk  "), a, DialogModes.NO); d.activeLayer.name = name; path.remove();
  return d.activeLayer;
}
function recolor(d, layer, v) {
  d.activeLayer = layer; var a = new ActionDescriptor(), r = new ActionReference();
  r.putEnumerated(s("contentLayer"), c("Ordn"), c("Trgt")); a.putReference(c("null"), r); a.putObject(c("T   "), s("solidColorLayer"), colorDesc(v)); executeAction(c("setd"), a, DialogModes.NO);
}
// Turn the darkest share of the picture black and the rest white.
function wear(g, share) {
  var h = g.histogram, all = 0, sum = 0, i;
  for (i = 0; i < 256; i++) all += h[i];
  for (i = 0; i < 256; i++) { sum += h[i]; if (sum >= all * share) break; }
  g.activeLayer.threshold(Math.max(1, Math.min(255, i + 1)));
}
function noise(g, blur, angle, reach, cloud) {
  var l = g.artLayers.add(); g.selection.selectAll(); g.selection.fill(rgb([128,128,128])); g.selection.deselect();
  l.applyAddNoise(120, NoiseDistribution.GAUSSIAN, true);
  if (reach) l.applyMotionBlur(angle, reach);
  l.applyGaussianBlur(blur); l.autoContrast();
  var k = g.artLayers.add(); g.selection.selectAll(); g.selection.fill(rgb([128,128,128])); g.selection.deselect();
  k.applyClouds(); k.autoContrast(); k.opacity = cloud; k.merge();
}
function grunge(d) {
  var g = app.documents.add(WIDE, HIGH, 72, "Vagabond wear", NewDocumentMode.RGB, DocumentFill.WHITE);
  noise(g, 2.2, 0, 0, 52); wear(g, SPECKS); g.activeLayer.name = "a";
  g.activeLayer.visible = false;
  noise(g, 0.8, 14, 320, 35); wear(g, SCRATCHES);
  g.activeLayer.blendMode = BlendMode.MULTIPLY; g.artLayers.getByName("a").visible = true;
  g.flatten(); g.activeLayer.applyGaussianBlur(0.6);
  g.channels[0].duplicate(d); g.close(SaveOptions.DONOTSAVECHANGES);
  app.activeDocument = d; var ch = d.channels[d.channels.length - 1]; ch.name = "Wear"; return ch;
}
function mask(d, layer, ch) {
  d.activeLayer = layer; d.selection.load(ch);
  var a = new ActionDescriptor(), r = new ActionReference(); a.putClass(c("Nw  "), c("Chnl")); r.putEnumerated(c("Chnl"), c("Chnl"), c("Msk ")); a.putReference(c("At  "), r); a.putEnumerated(c("Usng"), c("UsrM"), c("RvlS"));
  executeAction(c("Mk  "), a, DialogModes.NO); d.selection.deselect();
}
function maskOn(d, layer, on) {
  d.activeLayer = layer; var a = new ActionDescriptor(), r = new ActionReference(), t = new ActionDescriptor();
  r.putEnumerated(c("Lyr "), c("Ordn"), c("Trgt")); a.putReference(c("null"), r); t.putBoolean(c("UsrM"), on); a.putObject(c("T   "), c("Lyr "), t); executeAction(c("setd"), a, DialogModes.NO);
}
// Brushed steel: fine level streaks, brighter along the top and dark toward the foot.
function brushed(d, over) {
  var g = app.documents.add(WIDE, HIGH, 72, "Vagabond wear", NewDocumentMode.RGB, DocumentFill.WHITE), top = Y0, tall = 400 * S;
  for (var y = 0; y < HIGH; y += 8) {
    var f = Math.max(0, Math.min(1, (y - top) / tall)), v = Math.round(172 - 84 * f);
    g.selection.select([[0,y],[WIDE,y],[WIDE,y+8],[0,y+8]]); g.selection.fill(rgb([v,v,v]));
  }
  g.selection.deselect(); g.activeLayer.applyGaussianBlur(8);
  var n = g.artLayers.add(); g.selection.selectAll(); g.selection.fill(rgb([128,128,128])); g.selection.deselect();
  n.applyAddNoise(160, NoiseDistribution.GAUSSIAN, true); n.applyMotionBlur(0, 260); n.autoContrast();
  n.blendMode = BlendMode.SOFTLIGHT; n.opacity = STREAKS; n.visible = STREAKS > 0; g.flatten();
  var t = g.activeLayer.duplicate(d, ElementPlacement.PLACEATBEGINNING); g.close(SaveOptions.DONOTSAVECHANGES);
  app.activeDocument = d; t.move(over, ElementPlacement.PLACEBEFORE); t.name = "Steel shading";
  t.grouped = true; t.blendMode = BlendMode.HARDLIGHT; t.opacity = BRUSHED; return t;
}
function build() {
  var units = app.preferences.rulerUnits, fg = app.foregroundColor, bk = app.backgroundColor;
  app.preferences.rulerUnits = Units.PIXELS;
  try {
    app.foregroundColor = rgb([0,0,0]); app.backgroundColor = rgb([255,255,255]);
    var d = app.documents.add(WIDE, HIGH, 72, "Vagabond Logo", NewDocumentMode.RGB, DocumentFill.WHITE);
    d.selection.selectAll(); d.selection.fill(rgb(NIGHT)); d.selection.deselect();
    var bg = d.activeLayer; draw();
    var L = shape(d, letters, STEEL, "Vagabond");
    if (WEAR) { var ch = grunge(d); mask(d, L, ch); ch.remove(); } var B = brushed(d, L); d.activeLayer = L;
    d.saveAs(new File(OUT + "vagabond_logo.psd"), new PhotoshopSaveOptions(), true, Extension.LOWERCASE);
    var o = new PNGSaveOptions(); o.compression = 9;
    function save(n) { d.saveAs(new File(OUT + "vagabond_" + n + ".png"), o, true, Extension.LOWERCASE); }
    save("on_black");
    bg.visible = false; save("steel_transparent");
    B.visible = false; recolor(d, L, NIGHT); save("flat_dark_transparent");
    recolor(d, L, STEEL); if (WEAR) maskOn(d, L, false); save("flat_steel_transparent");
    d.close(SaveOptions.DONOTSAVECHANGES); app.open(new File(OUT + "vagabond_logo.psd"));
  } finally { app.preferences.rulerUnits = units; app.foregroundColor = fg; app.backgroundColor = bk; }
}
build();
