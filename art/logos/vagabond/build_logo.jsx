// Vagabond: cold steel corporate mark. Vector shapes, with the wear on layer masks.
var OUT = "C:/Users/Riley/Documents/GitHub/MapProject/art/logos/vagabond/";
var STEEL = [188, 198, 207], NIGHT = [12, 14, 17];
var WEAR = false, STREAKS = 0;           // chips and scratches; brushed streaks, 0 to 100
var SPECKS = 0.018, SCRATCHES = 0.007;   // share of the steel worn away
var BRUSHED = 22;                        // strength of the steel shading, 0 to 100
var WIDE = 3000, HIGH = 1000, S = 1.22, X0 = 156, Y0 = 256, SLANT = 0.2;
var c = charIDToTypeID, s = stringIDToTypeID, letters = [];

// Corners are [x, y] or [x, y, radius]. Letters lean by SLANT; pass 0 for upright shapes.
function put(op, x, k, lean) {
  if (lean === undefined) lean = SLANT;
  var o = [], n = k.length;
  function T(p) { return [X0 + (p[0] + x + (400 - p[1]) * lean) * S, Y0 + p[1] * S]; }
  function add(a, into, out) { o.push({a: T(a), i: T(into), o: T(out)}); }
  for (var i = 0; i < n; i++) {
    var p = k[(i + n - 1) % n], v = k[i], q = k[(i + 1) % n], r = v[2];
    if (!r) { add(v, v, v); continue; }
    var pl = Math.sqrt(Math.pow(p[0]-v[0],2) + Math.pow(p[1]-v[1],2)), ql = Math.sqrt(Math.pow(q[0]-v[0],2) + Math.pow(q[1]-v[1],2));
    var a = [v[0] + (p[0]-v[0]) / pl * r, v[1] + (p[1]-v[1]) / pl * r], b = [v[0] + (q[0]-v[0]) / ql * r, v[1] + (q[1]-v[1]) / ql * r], h = 0.5523;
    add(a, a, [a[0] + (v[0]-a[0]) * h, a[1] + (v[1]-a[1]) * h]); add(b, [b[0] + (v[0]-b[0]) * h, b[1] + (v[1]-b[1]) * h], b);
  }
  letters.push({op: op, p: o});
}
// Every letter is 250 wide and 400 high with strokes about 94 thick, and GAP apart.
var GAP = 34, LINES = [0], LINE = 14;   // speed lines, 60 apart; [0] leaves only the middle one
function draw() {
  var x = 0, W = 250;
  function A() { put(1, x, [[112,0],[250,0],[250,400],[156,400],[156,320],[124,320],[98,400],[0,400]]); put(0, x, [[156,104],[156,236],[114,236]]); }
  put(1, x, [[0,0],[96,0],[104,262],[154,0],[250,0],[150,400],[30,400]]); x += W - 104 + GAP;
  A(); x += W + GAP - 6;
  put(1, x, [[0,0,96],[250,0],[250,400,96],[0,400,60]]); put(0, x, [[94,92,28],[280,92],[280,182],[152,182],[152,308],[94,308,18]]); x += W + GAP - 14;
  A(); x += W + GAP;
  put(1, x, [[0,0],[240,0,80],[240,206,56],[0,206]]); put(1, x, [[0,190],[250,190,56],[250,400,96],[0,400]]);
  put(0, x, [[94,90],[150,90,20],[150,152,20],[94,152]]); put(0, x, [[94,240],[156,240,22],[156,310,22],[94,310]]); x += W + GAP;
  var o = x;
  put(1, x, [[0,0,118],[250,0,118],[250,400,118],[0,400,118]]);
  put(0, x, [[125,40],[161,164],[222,200],[161,236],[125,360],[89,236],[28,200],[89,164]]); x += W + GAP;
  put(1, x, [[0,0],[106,0],[156,200],[156,0],[250,0],[250,400],[144,400],[94,200],[94,400],[0,400]]); x += W + GAP;
  put(1, x, [[0,0],[250,0,118],[250,400,118],[0,400]]); put(0, x, [[94,92],[156,92,24],[156,308,24],[94,308]]);
  for (var i = 0; i < LINES.length; i++) { var m = 200 + LINES[i] * 60, from = LINES[i] ? 135 : 190; put(0, o, [[from, m - LINE / 2],[900, m - LINE / 2],[900, m + LINE / 2],[from, m + LINE / 2]]); }
}
function rgb(v) { var k = new SolidColor(); k.rgb.red = v[0]; k.rgb.green = v[1]; k.rgb.blue = v[2]; return k; }
function colorDesc(v) { var f = new ActionDescriptor(), k = new ActionDescriptor(); k.putDouble(c("Rd  "), v[0]); k.putDouble(c("Grn "), v[1]); k.putDouble(c("Bl  "), v[2]); f.putObject(c("Clr "), c("RGBC"), k); return f; }
function shape(d, list, color, name) {
  var arr = [];
  for (var i = 0; i < list.length; i++) {
    var sp = new SubPathInfo(), e = []; sp.closed = true; sp.operation = list[i].op ? ShapeOperation.SHAPEADD : ShapeOperation.SHAPESUBTRACT;
    for (var j = 0; j < list[i].p.length; j++) { var p = new PathPointInfo(); p.kind = PointKind.CORNERPOINT; var q = list[i].p[j]; p.anchor = q.a; p.leftDirection = q.o; p.rightDirection = q.i; e.push(p); }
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
