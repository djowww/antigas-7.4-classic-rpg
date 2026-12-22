# Builds Antigas_update.exe (needs Visual Studio with the C++ tools).
# The game (modules/updater) copies it to the player's data folder and starts it there.
# -PublicKey is only for tests with a throwaway key; releases use the pinned key in the source.
param([Parameter(Mandatory = $true)][string]$OutputExe, [string]$PublicKey = '')
$ErrorActionPreference = 'Stop'
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio C++ tools not found.' }
$tmp = Join-Path $env:TEMP ('antigas-update-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
$define = ''
if ($PublicKey) {
    if ($PublicKey -notmatch '^[A-Za-z0-9+/=]+$') { throw 'Invalid public key.' }
    $define = "/DANTIGAS_RELEASE_KEY=\`"$PublicKey\`""
}
# Without the asInvoker manifest Windows takes a 32-bit .exe with "update" in the name for an
# installer and runs it as administrator (UAC prompt, and the game would reopen as administrator).
$cmd = "call `"$vs\VC\Auxiliary\Build\vcvarsamd64_x86.bat`" >nul && cd /d `"$tmp`" && cl /nologo /O2 /MT /W3 /EHsc /std:c++17 $define `"$PSScriptRoot\antigas_update.cpp`" /Fe:Antigas_update.exe /link /SUBSYSTEM:WINDOWS /MANIFEST:EMBED /MANIFESTUAC:level='asInvoker'"
[IO.File]::WriteAllText("$tmp\b.cmd", "@echo off`r`nchcp 65001 >nul`r`n$cmd`r`n", (New-Object Text.UTF8Encoding($false)))
& cmd /c "$tmp\b.cmd"
if ($LASTEXITCODE -ne 0) { throw 'Antigas_update build failed.' }
Copy-Item -Force "$tmp\Antigas_update.exe" $OutputExe
[IO.Directory]::Delete($tmp, $true)
Write-Output "Antigas_update.exe -> $OutputExe"
