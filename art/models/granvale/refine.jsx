// Finishes the raw materials in Photoshop, with a light hand: a breath of brushwork, gentle relief and one shared warmth.
// refine.ps1 sets `RAW` (folder of raw pictures) and `OUT` (the map's textures folder) before running this.
// Every raw picture has a wrapped border of 128 pixels, cut off at the end, so the filters leave no seams.
app.displayDialogs = DialogModes.NO;
var units = app.preferences.rulerUnits; app.preferences.rulerUnits = Units.PIXELS;
var ORDER = ["plate", "corrugated", "rust", "iron", "planks", "wood", "brick", "plaster", "stone", "concrete", "canvas", "glass"];
// Size of the brush strokes, strength of the relief, and a color wash (red, green, blue, percent) for each material.
var TASTE = {plate: [1.5, 25, 135, 125, 110, 6], corrugated: [1.5, 25, 135, 125, 110, 6], rust: [2, 30, 130, 105, 85, 8], iron: [1.5, 25, 120, 115, 110, 6],
	planks: [1.5, 30, 140, 118, 95, 10], wood: [1.5, 30, 140, 118, 95, 10], brick: [2, 30, 140, 112, 95, 10], plaster: [2, 28, 150, 132, 108, 10],
	stone: [2, 30, 145, 130, 108, 10], concrete: [2, 28, 135, 125, 110, 8], canvas: [1.5, 25, 140, 130, 110, 8], glass: [1.5, 15, 110, 120, 120, 8]};
function oil(doc, stroke) { // The Oil Paint filter needs a graphics card; median is the fallback.
	try {
		var d = new ActionDescriptor();
		d.putBoolean(stringIDToTypeID("lightingOn"), false);
		d.putDouble(stringIDToTypeID("stylization"), stroke);
		d.putDouble(stringIDToTypeID("cleanliness"), 2.0);
		d.putDouble(stringIDToTypeID("brushScale"), 0.6);
		d.putDouble(stringIDToTypeID("microBrush"), 3.0);
		d.putInteger(stringIDToTypeID("lightDirection"), 60);
		d.putDouble(stringIDToTypeID("specularity"), 0.0);
		executeAction(stringIDToTypeID("oilPaint"), d, DialogModes.NO);
		return "oil";
	} catch (e) { doc.activeLayer.applyMedianNoise(stroke); return "median"; }
}
var report = [];
var sheet = app.documents.add(1024, 1024 * ORDER.length, 72, "granvale_grunge", NewDocumentMode.RGB, DocumentFill.WHITE);
for (var i = 0; i < ORDER.length; i++) {
	var taste = TASTE[ORDER[i]], doc = app.open(new File(RAW + "/" + ORDER[i] + ".png"));
	if (doc.activeLayer.isBackgroundLayer) doc.activeLayer.isBackgroundLayer = false;
	var paint = doc.activeLayer.duplicate(); doc.activeLayer = paint;
	report.push(ORDER[i] + ":" + oil(doc, taste[0])); paint.opacity = 38;
	doc.flatten();
	var relief = doc.activeLayer.duplicate(); doc.activeLayer = relief; relief.applyHighPass(3); relief.blendMode = BlendMode.OVERLAY; relief.opacity = taste[1];
	var broad = doc.artLayers[doc.artLayers.length - 1].duplicate(); doc.activeLayer = broad; broad.move(doc, ElementPlacement.PLACEATBEGINNING);
	broad.applyHighPass(60); broad.desaturate(); broad.invert(); broad.blendMode = BlendMode.SOFTLIGHT; broad.opacity = 22;
	var wash = doc.artLayers.add(); doc.activeLayer = wash; var tint = new SolidColor(); tint.rgb.red = taste[2]; tint.rgb.green = taste[3]; tint.rgb.blue = taste[4];
	doc.selection.selectAll(); doc.selection.fill(tint); doc.selection.deselect(); wash.blendMode = BlendMode.SOFTLIGHT; wash.opacity = taste[5];
	doc.flatten();
	doc.activeLayer.adjustCurves([[0, 6], [64, 62], [128, 129], [192, 195], [255, 250]]);
	doc.activeLayer.applyUnSharpMask(35, 0.7, 2);
	doc.crop([128, 128, 1152, 1152]);
	doc.selection.selectAll(); doc.selection.copy(); doc.close(SaveOptions.DONOTSAVECHANGES);
	app.activeDocument = sheet; var top = 1024 * i;
	sheet.selection.select([[0, top], [1024, top], [1024, top + 1024], [0, top + 1024]]); sheet.paste();
	var at = sheet.activeLayer.bounds; sheet.activeLayer.translate(0 - at[0].as("px"), top - at[1].as("px"));
}
sheet.flatten();
var how = new JPEGSaveOptions(); how.quality = 11; how.embedColorProfile = false; how.matte = MatteType.NONE;
sheet.saveAs(new File(OUT + "/grunge_color.jpg"), how, true, Extension.LOWERCASE);
sheet.resizeImage(UnitValue(512, "px"), UnitValue(512 * ORDER.length, "px")); how.quality = 8;
sheet.saveAs(new File(RAW + "/small.jpg"), how, true, Extension.LOWERCASE);
sheet.close(SaveOptions.DONOTSAVECHANGES);
var bumps = app.open(new File(RAW + "/bumps.png")); how.quality = 10; bumps.flatten();
bumps.saveAs(new File(OUT + "/grunge_bumps.jpg"), how, true, Extension.LOWERCASE); bumps.close(SaveOptions.DONOTSAVECHANGES);
app.preferences.rulerUnits = units;
report.join(" ");
