# Adds the race war mode (prototype) to a folder of the Windows package
# "Antigas v4" (the one with Antigas.exe and the folder files).
#
# Use a COPY of the package: the mode changes every character of that server
# (race, group and look). Your usual local test stays as it is.
#
#   powershell -ExecutionPolicy Bypass -File tools\racewar\install-windows.ps1 -Game "C:\Jogos\Antigas-RaceWar"
#
# Run it from the folder of this branch (the downloaded zip, extracted). It can
# run again after an update of the branch: it replaces what it added before.
# What it does: copies data\custom\racewar, data\monster\racewar and the client
# module game_racewar, and adds the lines of the mode to monsters.xml,
# creaturescripts.xml, globalevents.xml, talkactions.xml, groups.xml and
# custom\init.lua of the package. A copy of the data folder is kept first in
# files\server\data-before-racewar.
param(
	[Parameter(Mandatory = $true)][string]$Game
)
$ErrorActionPreference = 'Stop'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$game = (Resolve-Path $Game).Path
$server = Join-Path $game 'files\server\data'
$client = Join-Path $game 'files\client\modules'

foreach ($path in @((Join-Path $server 'custom\init.lua'), (Join-Path $server 'monster\monsters.xml'), $client)) {
	if (-not (Test-Path -LiteralPath $path)) {
		throw "This is not the folder of the Antigas v4 package (missing $path). Point -Game to the folder that has Antigas.exe."
	}
}
foreach ($path in @('data\custom\racewar\lib.lua', 'data\monster\racewar\troll.xml', 'client\modules\game_racewar\racewar.lua')) {
	if (-not (Test-Path -LiteralPath (Join-Path $repo $path))) {
		throw "Run this script from the folder of the racewar-prototipo branch (missing $path)."
	}
}
if (Get-Process -Name 'tfs' -ErrorAction SilentlyContinue) {
	throw 'The server is running. Press Stop in Antigas.exe (or close it) and run this script again.'
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
$pattern = 'racewar|Race war'

$backup = Join-Path $game 'files\server\data-before-racewar'
if (-not (Test-Path -LiteralPath $backup)) {
	Write-Host "Copy of the data folder: $backup"
	Copy-Item -LiteralPath $server -Destination $backup -Recurse
}

function Copy-Folder([string]$from, [string]$to) {
	if (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Recurse -Force }
	Copy-Item -LiteralPath $from -Destination $to -Recurse
}
Copy-Folder (Join-Path $repo 'data\custom\racewar') (Join-Path $server 'custom\racewar')
Copy-Folder (Join-Path $repo 'data\monster\racewar') (Join-Path $server 'monster\racewar')
Copy-Folder (Join-Path $repo 'client\modules\game_racewar') (Join-Path $client 'game_racewar')

# Lines of the mode in a file of the branch, put in the same file of the
# package before its closing tag (or at the end, for init.lua). Lines that an
# earlier run added are taken out first.
function Add-Lines([string]$relative, [string]$closing) {
	$source = [IO.File]::ReadAllLines((Join-Path $repo "data\$relative"), $utf8) | Where-Object { $_ -match $pattern }
	if (-not $source) { throw "No race war lines in the branch file data\$relative." }
	$target = Join-Path $server $relative
	$lines = [Collections.Generic.List[string]]::new()
	foreach ($line in [IO.File]::ReadAllLines($target, $utf8)) {
		if ($line -notmatch $pattern) { $lines.Add($line) }
	}
	if ($closing) {
		$index = -1
		for ($i = $lines.Count - 1; $i -ge 0; $i--) {
			if ($lines[$i].Trim() -eq $closing) { $index = $i; break }
		}
		if ($index -lt 0) { throw "$closing not found in $target." }
		$lines.InsertRange($index, [string[]]$source)
	} else {
		$lines.Add('')
		$lines.AddRange([string[]]$source)
	}
	[IO.File]::WriteAllLines($target, $lines, $utf8)
	Write-Host "Updated $relative"
}
Add-Lines 'monster\monsters.xml' '</monsters>'
Add-Lines 'creaturescripts\creaturescripts.xml' '</creaturescripts>'
Add-Lines 'globalevents\globalevents.xml' '</globalevents>'
Add-Lines 'talkactions\talkactions.xml' '</talkactions>'
Add-Lines 'XML\groups.xml' '</groups>'
Add-Lines 'custom\init.lua' ''

Write-Host ''
Write-Host 'Race war mode installed. Open Antigas.exe, log in with 2 / 2 and pick a race.'
Write-Host 'To turn it off: data\custom\racewar\config.lua, enabled = false (see docs\racewar.md).'
