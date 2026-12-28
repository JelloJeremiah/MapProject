# Runs refine.jsx in the Photoshop that is already open. It touches only its own pictures.
# .\refine.ps1 <folder of raw pictures from textures.py>
param([Parameter(Mandatory)][string]$Raw)
$out = (Resolve-Path "$PSScriptRoot\..\..\..\maps\granvale\textures").Path.Replace('\', '/')
$raw = (Resolve-Path $Raw).Path.Replace('\', '/')
$photoshop = [Runtime.InteropServices.Marshal]::GetActiveObject('Photoshop.Application')
$script = Get-Content "$PSScriptRoot\refine.jsx" -Raw -Encoding UTF8
$photoshop.DoJavaScript("var RAW = '$raw', OUT = '$out';`n$script")
