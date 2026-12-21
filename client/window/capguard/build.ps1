# Builds the 32-bit capguard DLL (needs Visual Studio with the C++ tools).
# The output must be called dbghelp.dll and sit next to Antigas_gl.exe.
param([Parameter(Mandatory = $true)][string]$OutputDll)
$ErrorActionPreference = 'Stop'
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio C++ tools not found.' }
$dumpbin = (Get-ChildItem "$vs\VC\Tools\MSVC\*\bin\Hostx64\x86\dumpbin.exe" | Select-Object -Last 1).FullName
$tmp = Join-Path $env:TEMP ('capguard-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null

# One forwarding stub per function exported by the 32-bit Windows dbghelp.dll.
$names = & $dumpbin /nologo /exports "$env:WINDIR\SysWOW64\dbghelp.dll" | ForEach-Object {
    if ($_ -match '^\s+\d+\s+[0-9A-F]+\s+(?:[0-9A-F]{8}\s+)?([A-Za-z_]\w*)(\s|$)') { $matches[1] }
} | Sort-Object -Unique -CaseSensitive
if ($names.Count -lt 100) { throw "Only $($names.Count) dbghelp exports found." }
$inc = New-Object Text.StringBuilder; $def = New-Object Text.StringBuilder
[void]$def.AppendLine('LIBRARY dbghelp'); [void]$def.AppendLine('EXPORTS')
$i = 0
foreach ($n in $names) {
    [void]$inc.AppendLine("static FARPROC p$i; static const char n$i[] = `"$n`"; extern `"C`" __declspec(naked) void f$i() { __asm { cmp p$i, 0 } __asm { jne go } __asm { pushad } __asm { push offset n$i } __asm { call capguard_resolve } __asm { add esp, 4 } __asm { mov p$i, eax } __asm { popad } __asm { go: jmp p$i } }")
    [void]$def.AppendLine("  $n=f$i")
    $i++
}
[IO.File]::WriteAllText("$tmp\exports.inc", $inc.ToString())
[IO.File]::WriteAllText("$tmp\capguard.def", $def.ToString())
$cmd = "call `"$vs\VC\Auxiliary\Build\vcvarsamd64_x86.bat`" >nul && cd /d `"$tmp`" && cl /nologo /O2 /MT /W3 /LD /I `"$tmp`" `"$PSScriptRoot\capguard.cpp`" /Fe:dbghelp.dll /link /DEF:capguard.def user32.lib ws2_32.lib"
[IO.File]::WriteAllText("$tmp\b.cmd", "@echo off`r`nchcp 65001 >nul`r`n$cmd`r`n", (New-Object Text.UTF8Encoding($false)))
& cmd /c "$tmp\b.cmd"
if ($LASTEXITCODE -ne 0) { throw 'capguard build failed.' }
Copy-Item -Force "$tmp\dbghelp.dll" $OutputDll
[IO.Directory]::Delete($tmp, $true)
Write-Output "capguard: $($names.Count) functions forwarded -> $OutputDll"