# Reads the words in a picture with the text reader that is part of Windows, offline. PictureWords runs this.
# Small words are easily missed at one size, so the picture is read at several, and without the thick brackets of game rules for sizes below 0. Each line of the result is one word:
# which size, which line of text there, then left, top, width and height in pixels of the picture, and the word.
param([string]$Picture, [string]$Result, [string]$Sizes = "0.75,1,1.5,2")
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics, ContentType = WindowsRuntime]
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Wait-For($what, $type) { $task = $asTask.MakeGenericMethod($type).Invoke($null, @($what)); $task.Wait(); $task.Result }

$english = [Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]::new("en-US")
$reader = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($english)
if ($null -eq $reader) { $reader = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages() }
if ($null -eq $reader) { exit 3 }
Add-Type -TypeDefinition @"
public static class Brackets {
	// Paints over every solid mark that is as tall and narrow as a thick bracket: the reader trips over those.
	public static void Erase(byte[] of, int wide, int tall, double by) {
		var seen = new bool[wide * tall];
		var todo = new System.Collections.Generic.Stack<int>();
		var mark = new System.Collections.Generic.List<int>();
		int plain = Light(of, wide, tall);
		for (int start = 0; start < seen.Length; start++) {
			if (seen[start] || !Ink(of, start, plain)) continue;
			int left = wide, right = 0, top = tall, bottom = 0;
			mark.Clear(); todo.Push(start); seen[start] = true;
			while (todo.Count > 0) {
				int at = todo.Pop(), x = at % wide, y = at / wide;
				mark.Add(at);
				left = System.Math.Min(left, x); right = System.Math.Max(right, x); top = System.Math.Min(top, y); bottom = System.Math.Max(bottom, y);
				if (x > 0) Look(of, seen, todo, at - 1, plain);
				if (x < wide - 1) Look(of, seen, todo, at + 1, plain);
				if (y > 0) Look(of, seen, todo, at - wide, plain);
				if (y < tall - 1) Look(of, seen, todo, at + wide, plain);
			}
			double high = (bottom - top + 1) / by, broad = (right - left + 1) / by;
			if (high < 30 || high > 46 || broad < 4 || broad > 20) continue;
			foreach (int at in mark)
				for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
					int spot = at + y * wide + x;
					if (spot < 0 || spot >= seen.Length) continue;
					for (int c = 0; c < 3; c++) of[spot * 4 + c] = (byte)plain;
				}
		}
	}
	static void Look(byte[] of, bool[] seen, System.Collections.Generic.Stack<int> todo, int at, int plain) {
		if (!seen[at] && Ink(of, at, plain)) { seen[at] = true; todo.Push(at); }
	}
	static bool Ink(byte[] of, int at, int plain) { return System.Math.Abs((of[at * 4] + of[at * 4 + 1] + of[at * 4 + 2]) / 3 - plain) > 60; }
	static int Light(byte[] of, int wide, int tall) { // The most common brightness is the paper.
		var count = new int[256];
		for (int i = 0; i < wide * tall; i += 7) count[(of[i * 4] + of[i * 4 + 1] + of[i * 4 + 2]) / 3]++;
		int most = 0;
		for (int i = 0; i < 256; i++) if (count[i] > count[most]) most = i;
		return most;
	}
}
"@
$file = Wait-For ([Windows.Storage.StorageFile]::GetFileFromPathAsync($Picture)) ([Windows.Storage.StorageFile])
$stream = Wait-For ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
$decoder = Wait-For ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
$wide = $decoder.PixelWidth
$tall = $decoder.PixelHeight
$slice = 1600 # A long picture is read in slices that overlap, so no line is cut in two everywhere.
$overlap = 160

$culture = [Globalization.CultureInfo]::InvariantCulture
$readings = @()
foreach ($size in ($Sizes -split ",")) {
	$by = [math]::Abs([double]::Parse($size, $culture))
	for ($top = 0; $top -eq 0 -or $top + $overlap -lt $tall; $top += $slice - $overlap) {
		$how = [Windows.Graphics.Imaging.BitmapTransform, Windows.Graphics, ContentType = WindowsRuntime]::new()
		$how.ScaledWidth = [uint32][math]::Round($wide * $by)
		$how.ScaledHeight = [uint32][math]::Round($tall * $by)
		$how.InterpolationMode = [Windows.Graphics.Imaging.BitmapInterpolationMode]::Fant
		$part = [Windows.Graphics.Imaging.BitmapBounds]::new()
		$part.X = 0
		$part.Y = [uint32][math]::Round($top * $by)
		$part.Width = $how.ScaledWidth
		$part.Height = [uint32][math]::Min([math]::Round($slice * $by), $how.ScaledHeight - $part.Y)
		$how.Bounds = $part
		$bitmap = Wait-For ($decoder.GetSoftwareBitmapAsync([Windows.Graphics.Imaging.BitmapPixelFormat]::Bgra8, [Windows.Graphics.Imaging.BitmapAlphaMode]::Premultiplied, $how,
				[Windows.Graphics.Imaging.ExifOrientationMode]::IgnoreExifOrientation, [Windows.Graphics.Imaging.ColorManagementMode]::DoNotColorManage)) ([Windows.Graphics.Imaging.SoftwareBitmap])
		if ($size.StartsWith("-")) {
			$bytes = New-Object byte[] (4 * $bitmap.PixelWidth * $bitmap.PixelHeight)
			$buffer = [System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions]::AsBuffer($bytes)
			$bitmap.CopyToBuffer($buffer)
			[Brackets]::Erase($bytes, $bitmap.PixelWidth, $bitmap.PixelHeight, $by)
			$bitmap.CopyFromBuffer($buffer)
		}
		$readings += , @($size, $by, $top, (Wait-For ($reader.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])))
	}
}
$words = New-Object Collections.Generic.List[string]
$line = 0
foreach ($one in $readings) {
	foreach ($found in $one[3].Lines) {
		$line += 1
		foreach ($word in $found.Words) {
			$box = $word.BoundingRect
			$y = $box.Y / $one[1] + $one[2]
			$middle = $y + $box.Height / $one[1] / 2
			# What lies in the overlap belongs to one slice only.
			if (($one[2] -gt 0 -and $middle -lt $one[2] + $overlap / 2) -or ($one[2] + $slice -lt $tall -and $middle -ge $one[2] + $slice - $overlap / 2)) { continue }
			$words.Add([string]::Format($culture, "{0}`t{1}`t{2:0.#}`t{3:0.#}`t{4:0.#}`t{5:0.#}`t{6}", $one[0], $line, $box.X / $one[1], $y, $box.Width / $one[1], $box.Height / $one[1], $word.Text))
		}
	}
}
[IO.File]::WriteAllLines($Result, $words, (New-Object Text.UTF8Encoding $false))
