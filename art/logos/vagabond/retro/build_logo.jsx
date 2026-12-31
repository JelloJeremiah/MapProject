// Builds the Vagabond logo as one editable vector shape in Photoshop.
// Shapes are painted in order: B adds ink, W cuts ink away.
var INK = [217, 74, 24];
var OUT = "C:/Users/Riley/Documents/GitHub/MapProject/art/logos/vagabond/retro/";
var SOLDIER = false;   // true puts the soldier with the rifle back above the name
var subs = [];

function P(a, l, r) { return {a: a, l: l || a, r: r || a}; }
// Smooth curve through knots; a third value of 1 makes a sharp corner.
function smooth(k) {
  var n = k.length, o = [];
  for (var i = 0; i < n; i++) {
    var p = k[(i + n - 1) % n], c = k[i], q = k[(i + 1) % n], a = [c[0], c[1]];
    if (c[2]) { o.push(P(a)); continue; }
    var tx = q[0] - p[0], ty = q[1] - p[1], tl = Math.sqrt(tx * tx + ty * ty) || 1;
    var d1 = Math.sqrt(Math.pow(c[0] - p[0], 2) + Math.pow(c[1] - p[1], 2)) * 0.33;
    var d2 = Math.sqrt(Math.pow(c[0] - q[0], 2) + Math.pow(c[1] - q[1], 2)) * 0.33;
    o.push(P(a, [a[0] - tx / tl * d1, a[1] - ty / tl * d1], [a[0] + tx / tl * d2, a[1] + ty / tl * d2]));
  }
  return o;
}
function add(op, pts) { subs.push({op: op, p: pts}); }
function B(k) { add("B", smooth(k)); }
function W(k) { add("W", smooth(k)); }
function poly(op, k) { var o = []; for (var i = 0; i < k.length; i++) o.push(P(k[i])); add(op, o); }
function grow(k, d) {
  var n = k.length, area = 0, o = [], i;
  for (i = 0; i < n; i++) { var u = k[i], v = k[(i + 1) % n]; area += u[0] * v[1] - v[0] * u[1]; }
  if (area < 0) d = -d;
  for (i = 0; i < n; i++) {
    var p = k[(i + n - 1) % n], c = k[i], q = k[(i + 1) % n];
    var ax = c[0] - p[0], ay = c[1] - p[1], bx = q[0] - c[0], by = q[1] - c[1];
    var al = Math.sqrt(ax * ax + ay * ay), bl = Math.sqrt(bx * bx + by * by);
    var n1 = [ay / al, -ax / al], n2 = [by / bl, -bx / bl];
    var m = [n1[0] + n2[0], n1[1] + n2[1]], dot = 1 + n1[0] * n2[0] + n1[1] * n2[1];
    if (dot < 0.45) dot = 0.45;
    o.push([c[0] + m[0] / dot * d, c[1] + m[1] / dot * d, c[2]]);
  }
  return o;
}
function cut(k, g) { W(grow(k, g || 15)); B(k); }      // ink with a clean gap around it
function line(op, k, w) {                               // brush line, w = width at each knot
  var a = [], b = [], n = k.length;
  for (var i = 0; i < n; i++) {
    var p = k[Math.max(0, i - 1)], q = k[Math.min(n - 1, i + 1)];
    var x = q[0] - p[0], y = q[1] - p[1], l = Math.sqrt(x * x + y * y), e = (i == 0 || i == n - 1) ? 1 : 0;
    a.push([k[i][0] - y / l * w[i] / 2, k[i][1] + x / l * w[i] / 2, e]);
    b.unshift([k[i][0] + y / l * w[i] / 2, k[i][1] - x / l * w[i] / 2, e]);
  }
  add(op, smooth(a.concat(b)));
}
function rr(op, x, y, w, h, tl, tr, br, bl) {           // box with its own radius per corner
  var K = 0.4477, o = [], X = x + w, Y = y + h;
  function c(r, p1, h1, h2, p2, s) { if (r) { o.push(P(p1, p1, h1)); o.push(P(p2, h2, p2)); } else o.push(P(s)); }
  c(tl, [x, y + tl], [x, y + tl * K], [x + tl * K, y], [x + tl, y], [x, y]);
  c(tr, [X - tr, y], [X - tr * K, y], [X, y + tr * K], [X, y + tr], [X, y]);
  c(br, [X, Y - br], [X, Y - br * K], [X - br * K, Y], [X - br, Y], [X, Y]);
  c(bl, [x + bl, Y], [x + bl * K, Y], [x, Y - bl * K], [x, Y - bl], [x, Y]);
  add(op, o);
}
function disc(op, x, y, r) { rr(op, x - r, y - r, 2 * r, 2 * r, r, r, r, r); }

function figure() {
  poly("B", [[900,1000],[1000,1000],[1000,1100],[900,1100]]); // Photoshop needs ink first, or the background fills in
  // scarf tails in the wind
  cut([[1240,830],[1090,745],[980,640],[850,560],[720,575],[590,520,1],[625,600,1],[570,640,1],[720,675],[850,665],[960,760],[1100,870],[1230,920]]);
  cut([[1250,790],[1130,690],[1040,560],[920,450],[780,430],[640,340,1],[665,430,1],[600,455,1],[760,535],[890,560],[980,670],[1100,800],[1230,870]]);
  line("W", [[1130,745],[1020,610],[900,505],[770,485]], [12,14,10,1]);
  // pack and bedroll
  cut([[440,1290,1],[450,1130],[520,990],[640,850],[760,790],[900,830],[1000,900],[800,1290,1]]);
  line("W", [[500,1100],[610,1130],[720,1210]], [14,14,14]);
  line("W", [[610,900],[720,960],[800,1050]], [14,14,14]);
  disc("W", 690, 770, 135); disc("B", 690, 770, 120); var sp = [], sw = [];
  for (var a = 0; a <= 20; a++) { var th = a * Math.PI / 5 + 0.5, rad = 14 + a * 4.6; sp.push([690 + Math.cos(th) * rad, 770 + Math.sin(th) * rad]); sw.push(a == 0 ? 6 : 15); }
  sp.push([690 + Math.cos(13.7) * 128, 770 + Math.sin(13.7) * 128]); sw.push(15);
  line("W", sp, sw);
  // far arm, reaching to the fore-end
  cut([[1330,900],[1460,930],[1580,1040],[1700,1220],[1720,1330,1],[1590,1340,1],[1500,1240],[1370,1150]]);
  line("W", [[1590,1110],[1545,1150],[1525,1200]], [16,9,1]);
  // coat
  cut([[620,1300,1],[660,1170],[760,1010],[890,880],[1040,810],[1200,800],[1360,880],[1420,1000],[1400,1130],[1370,1300,1]]);
  line("W", [[1400,1010],[1330,1090],[1290,1210],[1285,1300]], [1,13,15,15]);
  // near arm
  cut([[970,880],[1090,850],[1190,900],[1210,1000],[1140,1090],[1040,1165,1],[1130,1215],[1200,1270,1],[1130,1370,1],[970,1340],[800,1310,1],[705,1225,1],[745,1105],[850,975]]);
  line("W", [[1062,1150],[960,1195],[860,1180]], [16,13,1]);
  line("W", [[1000,1130],[930,1130],[870,1105]], [12,8,1]);
  line("W", [[850,1270],[900,1235],[960,1235]], [1,10,1]);
  line("W", [[1150,905],[1050,960],[950,1060]], [1,15,1]);
  line("W", [[715,1218],[800,1195],[870,1215]], [14,10,1]);
  // head, scarf, hat
  cut([[1270,590,1],[1600,600,1],[1612,660],[1600,710],[1640,800],[1500,860],[1330,840],[1265,720]]);
  W([[1405,800,1],[1425,715],[1475,672,1],[1640,672,1],[1640,810,1]]);
  B([[1470,692,1],[1540,703],[1600,722,1],[1575,742],[1530,742],[1492,722]]);
  cut([[1220,800],[1310,762],[1440,792],[1540,782],[1622,742,1],[1660,780],[1702,832,1],[1672,862,1],[1680,935,1],[1610,1000],[1500,1055],[1370,1050],[1250,985],[1185,880]], 14);
  line("W", [[1702,800],[1540,845],[1390,862],[1265,820]], [14,15,14,1]);
  line("W", [[1690,890],[1555,945],[1410,950],[1260,880]], [15,16,15,1]);
  line("W", [[1560,995],[1460,1010],[1360,985]], [1,13,1]);
  cut([[1268,560],[1275,450],[1350,385],[1440,392],[1530,375],[1600,440],[1622,560],[1440,590]]);
  line("W", [[1350,400],[1375,440],[1440,455]], [12,9,1]);
  cut([[1090,665,1],[1210,575],[1270,525],[1440,560],[1615,530],[1700,590],[1815,700,1],[1690,655],[1560,628],[1400,625],[1240,640]], 13);
  // rifle
  var g = [[230,1335,1],[270,1315,1],[620,1300,1],[900,1285,1],[1000,1275,1],[1440,1275,1],[1470,1292,1],[1900,1300,1],[1905,1322,1],[2060,1322,1],[2075,1275,1],[2098,1275,1],[2102,1322,1],[2150,1322,1],[2150,1310,1],[2250,1310,1],[2250,1362,1],[2150,1362,1],[2150,1350,1],[1905,1350,1],[1890,1385,1],[1480,1392,1],[1380,1392,1],[1400,1500,1],[1275,1512,1],[1240,1392,1],[1130,1390,1],[1080,1500,1],[1000,1490,1],[1025,1390,1],[900,1385,1],[640,1420,1],[270,1490,1],[238,1480,1]];
  cut(g, 16);
  poly("W", [[292,1300],[306,1300],[312,1500],[298,1500]]);
  for (var i = 0; i < 3; i++) poly("W", [[1770 + i * 38,1318],[1788 + i * 38,1318],[1782 + i * 38,1368],[1764 + i * 38,1368]]);
  poly("W", [[1236,1300],[1420,1300],[1420,1314],[1236,1314]]);
  // scope
  poly("W", [[1205,1238],[1490,1238],[1490,1275],[1205,1275]]);
  cut([[1215,1195,1],[1290,1205,1],[1400,1205,1],[1480,1188,1],[1480,1256,1],[1400,1242,1],[1290,1242,1],[1215,1250,1]], 13);
  poly("B", [[1300,1240],[1325,1240],[1325,1280],[1300,1280]]); poly("B", [[1370,1240],[1395,1240],[1395,1280],[1370,1280]]);
  // gloves
  cut([[1055,1290,1],[1165,1256,1],[1212,1285],[1230,1338,1],[1208,1350,1],[1216,1388,1],[1186,1402,1],[1170,1438,1],[1085,1452],[1032,1410,1],[1036,1345]], 13);
  line("W", [[1232,1345],[1150,1350],[1095,1370]], [12,11,1]); line("W", [[1215,1396],[1130,1398],[1085,1412]], [12,10,1]);
  cut([[1572,1300,1],[1640,1258],[1728,1266,1],[1750,1330],[1742,1405,1],[1700,1434],[1612,1436,1],[1556,1385,1]], 13);
  line("W", [[1625,1268],[1630,1320],[1610,1370]], [12,11,1]); line("W", [[1668,1262],[1675,1320],[1660,1385]], [12,11,1]); line("W", [[1710,1270],[1716,1325],[1704,1385]], [12,11,1]);
}

function word() {
  var from = subs.length, x = 0, G = 16;
  function at(k) { var o = []; for (var i = 0; i < k.length; i++) o.push([k[i][0] + x, k[i][1]]); return o; }
  function A() { poly("B", at([[92,0],[208,0],[300,380],[190,380],[180,322],[120,322],[110,380],[0,380]])); poly("W", at([[150,115],[170,242],[130,242]])); }
  poly("B", at([[0,0],[112,0],[150,235],[188,0],[300,0],[208,380],[92,380]])); x += 300 - 92 + G + 4;
  A(); x += 300 + G - 8;
  rr("B", x, 0, 255, 380, 85, 85, 85, 85); rr("W", x + 102, 92, 52, 196, 26, 26, 26, 26); poly("W", at([[128,135],[260,135],[260,190],[128,190]])); x += 255 + G - 8;
  A(); x += 300 + G;
  rr("B", x, 0, 245, 205, 0, 85, 60, 0); rr("B", x, 175, 258, 205, 0, 60, 90, 0); rr("W", x + 102, 82, 48, 62, 0, 28, 28, 0); rr("W", x + 102, 232, 54, 66, 0, 30, 30, 0); x += 258 + G;
  var r = 212, cx = x + r, cy = 190; x += 2 * r + G;
  var oAt = subs.length; disc("B", cx, cy, r);
  var s = []; for (var i = 0; i < 16; i++) { var q = (i % 4 == 0) ? 182 : (i % 4 == 2 ? 92 : 44), t = i * Math.PI / 8; s.push([cx + Math.sin(t) * q, cy - Math.cos(t) * q]); }
  poly("W", s); var oEnd = subs.length;
  var nx = x;
  poly("B", at([[0,0],[112,0],[162,165],[162,0],[264,0],[264,380],[152,380],[102,226],[102,380],[0,380]])); x += 264 + G;
  rr("B", x, 0, 262, 380, 0, 120, 120, 0); rr("W", x + 102, 92, 56, 131, 0, 30, 0, 0); x += 262;
  var ys = [222, 272, 322];
  for (i = 0; i < 3; i++) poly("W", [[nx - 6, ys[i]], [x + 40, ys[i]], [x + 40, ys[i] + 17], [nx - 6, ys[i] + 17]]);
  var S = 2020 / (x + 76), X0 = 190, Y0 = 1560, SK = 0.2;
  function place(p, k) { return [X0 + (p[0] + (380 - p[1]) * k) * S, Y0 + p[1] * S]; }
  for (i = from; i < subs.length; i++) for (var j = 0; j < subs[i].p.length; j++) {
    var p = subs[i].p[j];
    if (i >= oAt && i < oEnd) { p.a = [p.a[0] + 38, p.a[1]]; p.l = [p.l[0] + 38, p.l[1]]; p.r = [p.r[0] + 38, p.r[1]]; subs[i].p[j] = P(place(p.a, 0), place(p.l, 0), place(p.r, 0)); }
    else subs[i].p[j] = P(place(p.a, SK), place(p.l, SK), place(p.r, SK));
  }
}

function build() {
  var units = app.preferences.rulerUnits; app.preferences.rulerUnits = Units.PIXELS;
  try {
    var d = app.documents.add(2400, SOLDIER ? 2400 : 800, 72, "Vagabond Logo", NewDocumentMode.RGB, DocumentFill.WHITE);
    if (SOLDIER) figure();
    word();
    var mx = SOLDIER ? -40 : -22, my = SOLDIER ? 84 : -1319;
    for (var m = 0; m < subs.length; m++) for (var n = 0; n < subs[m].p.length; n++) {   // centre it on the canvas
      var z = subs[m].p[n]; subs[m].p[n] = P([z.a[0] + mx, z.a[1] + my], [z.l[0] + mx, z.l[1] + my], [z.r[0] + mx, z.r[1] + my]);
    }
    var arr = [];
    for (var i = 0; i < subs.length; i++) {
      var sp = new SubPathInfo(), e = [];
      sp.closed = true; sp.operation = subs[i].op == "B" ? ShapeOperation.SHAPEADD : ShapeOperation.SHAPESUBTRACT;
      for (var j = 0; j < subs[i].p.length; j++) { var q = subs[i].p[j], pp = new PathPointInfo(); pp.kind = PointKind.CORNERPOINT; pp.anchor = q.a; pp.leftDirection = q.r; pp.rightDirection = q.l; e.push(pp); }
      sp.entireSubPath = e; arr.push(sp);
    }
    var path = d.pathItems.add("Vagabond", arr); path.select();
    var c = charIDToTypeID, s = stringIDToTypeID;
    var a = new ActionDescriptor(), ref = new ActionReference(); ref.putClass(s("contentLayer")); a.putReference(c("null"), ref);
    var l = new ActionDescriptor(), f = new ActionDescriptor(), col = new ActionDescriptor();
    col.putDouble(c("Rd  "), INK[0]); col.putDouble(c("Grn "), INK[1]); col.putDouble(c("Bl  "), INK[2]);
    f.putObject(c("Clr "), c("RGBC"), col); l.putObject(c("Type"), s("solidColorLayer"), f); a.putObject(c("Usng"), s("contentLayer"), l);
    executeAction(c("Mk  "), a, DialogModes.NO);
    d.activeLayer.name = "Vagabond (double-click to recolor)";
    path.remove();
    d.saveAs(new File(OUT + "vagabond_logo.psd"), new PhotoshopSaveOptions(), true, Extension.LOWERCASE);
    var o = new PNGSaveOptions(); o.compression = 9;
    d.saveAs(new File(OUT + "vagabond_on_white.png"), o, true, Extension.LOWERCASE);
    // see-through copies in three colors
    var logo = d.activeLayer, bg = d.layers[d.layers.length - 1];
    bg.visible = false;
    var kinds = [["orange", INK], ["black", [0, 0, 0]], ["white", [255, 255, 255]]];
    for (i = 0; i < 3; i++) {
      var sa = new ActionDescriptor(), sr = new ActionReference(), sf = new ActionDescriptor(), sc = new ActionDescriptor();
      sr.putEnumerated(s("contentLayer"), c("Ordn"), c("Trgt")); sa.putReference(c("null"), sr);
      sc.putDouble(c("Rd  "), kinds[i][1][0]); sc.putDouble(c("Grn "), kinds[i][1][1]); sc.putDouble(c("Bl  "), kinds[i][1][2]);
      sf.putObject(c("Clr "), c("RGBC"), sc); sa.putObject(c("T   "), s("solidColorLayer"), sf);
      executeAction(c("setd"), sa, DialogModes.NO);
      d.saveAs(new File(OUT + "vagabond_" + kinds[i][0] + ".png"), o, true, Extension.LOWERCASE);
    }
    d.close(SaveOptions.DONOTSAVECHANGES);
    app.open(new File(OUT + "vagabond_logo.psd"));
  } finally { app.preferences.rulerUnits = units; }
  return "ok " + subs.length;
}
build();
