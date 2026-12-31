# Adds what Windows noticed about the graphics card to a report. Used by "Find the crash.bat".
param([string]$Report, [string]$Since, [string]$Ended)
Start-Sleep -Seconds 2 # Windows writes these down a moment later.
$start = [datetime]::ParseExact($Since, 'yyyy-MM-dd_HH-mm-ss', [Globalization.CultureInfo]::InvariantCulture)
$lines = @('', "REPORT the game ended with code $Ended (0 is normal)")
# Two separate questions, so that one without an answer does not hide the other.
$found = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Display'; StartTime = $start } -ErrorAction SilentlyContinue)
$found += @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Windows Error Reporting'; StartTime = $start } -ErrorAction SilentlyContinue |
	Where-Object { $_.Message -match 'LiveKernelEvent' })
$found = @($found | Where-Object { $_ })
if ($found.Count -eq 0) { $lines += 'REPORT Windows noted no graphics card trouble' }
foreach ($one in $found) {
	# Only the kind of trouble and its codes, never file paths, which hold the name of the person.
	$codes = ($one.Message -split "`n" | Where-Object { $_ -match '^\s*(P\d+:|Event Name:)' -and $_ -notmatch '\\' } | ForEach-Object { $_.Trim() }) -join ', '
	$lines += "REPORT Windows: $($one.TimeCreated.ToString('HH:mm:ss')) $($one.ProviderName) event $($one.Id) $codes"
}
$lines | Out-File -FilePath $Report -Append -Encoding utf8
$lines | Where-Object { $_ } | ForEach-Object { Write-Host $_ }
