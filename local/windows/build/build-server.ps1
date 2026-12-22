# Builds tfs.exe for Windows from the sources of this repository.
# Needs Visual Studio (C++ workload), CMake and Ninja in PATH, and a vcpkg with:
#   vcpkg install boost-asio boost-filesystem boost-date-time boost-signals2 pugixml libmariadb luajit gmp --triplet x64-windows-static
# windows.patch is applied to a copy: src/ stays as the Linux server uses it.
param(
    [Parameter(Mandatory)][string]$Vcpkg,
    [Parameter(Mandatory)][string]$BuildDir,
    [int]$Jobs = 4
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..\..')).Path
$BuildDir = [IO.Path]::GetFullPath($BuildDir)
$tree = Join-Path $BuildDir 'tree'
$out = Join-Path $BuildDir 'out'
if (Test-Path -LiteralPath $tree) { throw "Already exists: $tree. Use a new build folder." }
New-Item -ItemType Directory -Force -Path $tree | Out-Null
Copy-Item -LiteralPath (Join-Path $repo 'src') -Destination $tree -Recurse
# The patch has LF line endings; a checkout with autocrlf has CRLF sources.
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $tree 'src') -File) {
    $text = [IO.File]::ReadAllText($file.FullName)
    if ($text.Contains("`r`n")) { [IO.File]::WriteAllText($file.FullName, $text.Replace("`r`n", "`n")) }
}
$patch = Join-Path $BuildDir 'windows.patch'
[IO.File]::WriteAllText($patch, [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'windows.patch')).Replace("`r`n", "`n"))
$env:GIT_CEILING_DIRECTORIES = $BuildDir
Push-Location -LiteralPath $tree
try {
    & git -c core.autocrlf=false apply -p1 $patch
    if ($LASTEXITCODE -ne 0) { throw 'windows.patch does not apply to these sources.' }
} finally { Pop-Location }

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio with the C++ workload not found.' }
$cmd = Join-Path $BuildDir 'build.cmd'
@"
@echo off
call "$vs\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cmake -S "$PSScriptRoot" -B "$out" -G Ninja -DCMAKE_BUILD_TYPE=Release "-DTFS_ROOT=$($tree.Replace('\','/'))" "-DCMAKE_TOOLCHAIN_FILE=$Vcpkg\scripts\buildsystems\vcpkg.cmake" -DVCPKG_TARGET_TRIPLET=x64-windows-static || exit /b 1
cmake --build "$out" -j $Jobs
"@ | Set-Content -LiteralPath $cmd -Encoding Default
& cmd /c $cmd
if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }
Write-Host "OK: $out\tfs.exe"