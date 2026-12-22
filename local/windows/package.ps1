# Builds the Windows package without Docker: server, portable MariaDB and client in one zip.
#   -ServerExe   tfs.exe made by build/build-server.ps1
#   -ClientZip   Tibia74-Local-Client.zip made by local/package-client.py
#   -MariaDbZip  mariadb-11.4.x-winx64.zip from https://mariadb.org/download/
#   -Vcpkg       vcpkg used in the build, for the licenses of the libraries inside tfs.exe
# data/, config.lua and schema.sql come from the last commit, never from the working folder.
param(
    [Parameter(Mandatory)][string]$ServerExe,
    [Parameter(Mandatory)][string]$ClientZip,
    [Parameter(Mandatory)][string]$MariaDbZip,
    [Parameter(Mandatory)][string]$Vcpkg,
    [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw "Already exists: $Output" }
$work = $Output + '.work'
if (Test-Path -LiteralPath $work) { throw "Already exists: $work" }
# What the player sees: Antigas.exe, README.txt and Editors. The rest is in files.
$top = Join-Path $work 'Antigas'
$root = Join-Path $top 'files'
$utf8 = New-Object Text.UTF8Encoding($false)
New-Item -ItemType Directory -Force -Path "$root\server", "$root\licenses", "$top\Editors" | Out-Null

# Server
$archive = Join-Path $work 'repo.zip'
& git -C $repo -c core.autocrlf=false archive --format=zip -o $archive HEAD data tools/editors local/config.lua local/schema.sql LICENSE docs/NOTICE.md
if ($LASTEXITCODE -ne 0) { throw 'git archive failed.' }
[IO.Compression.ZipFile]::ExtractToDirectory($archive, "$work\repo")
Move-Item -LiteralPath "$work\repo\data" -Destination "$root\server\data"
Move-Item -LiteralPath "$work\repo\local\schema.sql" -Destination "$root\server\schema.sql"
Move-Item -LiteralPath "$work\repo\LICENSE" -Destination "$root\licenses\Antigas-LICENSE.txt"
Move-Item -LiteralPath "$work\repo\docs\NOTICE.md" -Destination "$root\licenses\Antigas-NOTICE.md"
Copy-Item -LiteralPath $ServerExe -Destination "$root\server\tfs.exe"
# local/config.lua with the values of this package; the lines after the
# "Container-only" comment belong to Docker.
$config = [IO.File]::ReadAllText("$work\repo\local\config.lua").Replace("`r`n", "`n")
$cut = $config.IndexOf('-- Container-only')
if ($cut -lt 0) { throw 'local/config.lua changed: Container-only comment not found.' }
$config = $config.Substring(0, $cut).TrimEnd() + "`n"
foreach ($change in @(
        @('mysqlPort = 3306', 'mysqlPort = 3317'),
        @('bindOnlyGlobalAddress = false', 'bindOnlyGlobalAddress = true'),
        @('defaultPriority = "high"', 'defaultPriority = "above-normal"'),
        @("-- Example only. Set real values in config.lua on your own server.`n-- Never commit database credentials or the private RSA key.`n", "-- Local server of this package: it only answers on this computer.`n"))) {
    if (-not $config.Contains($change[0])) { throw "local/config.lua changed: $($change[0])" }
    $config = $config.Replace($change[0], $change[1])
}
[IO.File]::WriteAllText("$root\server\config.lua", $config, $utf8)

# Client
[IO.Compression.ZipFile]::ExtractToDirectory($ClientZip, "$root\client")
Remove-Item -LiteralPath "$root\client\LEIA-ME-LOCAL.txt", "$root\client\.local-client-complete"
$init = [IO.File]::ReadAllText("$root\client\init.lua")
foreach ($text in 'ANTIGAS_RSA_PUBLIC_KEY = "LOCAL_KEY_CONFIGURED_BY_START_SCRIPT"', '"127.0.0.1:7171:772"', 'updater = ""') {
    if (-not $init.Contains($text)) { throw "This is not the local client: $text" }
}

# Map Editor and Item Editor. The editor looks for data/ three folders above its exe, so it
# goes inside server/ and edits the map and the items the server loads.
New-Item -ItemType Directory -Force -Path "$root\server\tools" | Out-Null
Move-Item -LiteralPath "$work\repo\tools\editors" -Destination "$root\server\tools\editors"
$editors = "$root\server\tools\editors"
foreach ($file in "$editors\map-editor\rme-default.cfg", "$editors\map-editor\README.md", "$editors\README.md") {
    $text = [IO.File]::ReadAllText($file)
    if (-not $text.Contains('local/client/data/things/772')) { throw "The sprite folder changed: $file" }
    $text = $text.Replace('../../../local/client/', '../../../../client/').Replace('local/client/data/things/772', 'client/data/things/772')
    [IO.File]::WriteAllText($file, $text, $utf8)
}

# Database: only what runs, creates and stops it
[IO.Compression.ZipFile]::ExtractToDirectory($MariaDbZip, "$work\mariadb")
$maria = (Get-ChildItem -LiteralPath "$work\mariadb" -Directory)[0].FullName
New-Item -ItemType Directory -Force -Path "$root\mariadb\bin" | Out-Null
foreach ($name in 'mariadbd.exe', 'mariadb.exe', 'mariadb-admin.exe', 'mariadb-dump.exe', 'mariadb-install-db.exe', 'mysqld.exe') { # mariadb-install-db runs mysqld.exe
    Copy-Item -LiteralPath "$maria\bin\$name" -Destination "$root\mariadb\bin"
}
Copy-Item -Path "$maria\bin\*.dll" -Destination "$root\mariadb\bin"
Copy-Item -LiteralPath "$maria\share" -Destination "$root\mariadb\share" -Recurse
Get-ChildItem -LiteralPath "$root\mariadb\share" -Recurse -File | Where-Object { $_.Extension -in '.jar', '.pdb' } | Remove-Item
foreach ($name in 'COPYING', 'CREDITS', 'README.md', 'THIRDPARTY') { Copy-Item -LiteralPath "$maria\$name" -Destination "$root\mariadb" }

# Licenses of the libraries inside tfs.exe
foreach ($library in 'boost-asio', 'gmp', 'libmariadb', 'luajit', 'openssl', 'pugixml', 'zlib') {
    $license = Join-Path $Vcpkg "installed\x64-windows-static\share\$library\copyright"
    if (Test-Path -LiteralPath $license) { Copy-Item -LiteralPath $license -Destination "$root\licenses\$library.txt" }
}

# Server panel, built with the C# compiler that comes with Windows; Panel.xaml goes inside it and
# PanelText.cs has the Portuguese texts
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
& "$framework\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/lib:$framework\WPF" /r:PresentationFramework.dll /r:PresentationCore.dll /r:WindowsBase.dll /r:System.Xaml.dll /r:System.Numerics.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll "/resource:$PSScriptRoot\Panel.xaml,Panel.xaml" "/win32icon:$repo\local\launcher\tibia74.ico" "/out:$top\Antigas.exe" "$PSScriptRoot\Tibia74LocalWin.cs" "$PSScriptRoot\PanelText.cs"
if ($LASTEXITCODE -ne 0) { throw 'The panel did not compile.' }
& "$framework\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/win32icon:$repo\local\launcher\tibia74.ico" "/out:$top\Editors\Map Editor.exe" "$PSScriptRoot\MapEditor.cs"
if ($LASTEXITCODE -ne 0) { throw 'The Map Editor starter did not compile.' }
[IO.File]::WriteAllText("$top\README.txt", [IO.File]::ReadAllText("$PSScriptRoot\README.txt").Replace("`r`n", "`n").Replace("`n", "`r`n"), $utf8)

foreach ($required in 'mariadb\share\mariadb_system_tables.sql', 'mariadb\share\english\errmsg.sys', 'server\data\world\map.otbm', 'client\data\things\772\Tibia.spr', 'client\vcruntime140.dll', 'client\dbghelp.dll', 'server\tools\editors\map-editor\Antigas Map Editor.exe', 'server\tools\editors\item-editor\index.html') {
    if (-not (Test-Path -LiteralPath (Join-Path $root $required))) { throw "Missing in the package: $required" }
}
# Nothing of the maintainer's computer may go in the package.
$bad = Get-ChildItem -LiteralPath $top -Recurse -File | Where-Object { $_.Name -match '^(rsa\.txt|id_rsa.*|config\.otml|rme\.cfg|.*\.session)$' -or $_.Extension -in '.log', '.key', '.pem', '.bak', '.pdb' }
if ($bad) { throw "Files that cannot go in the package: $($bad.FullName -join ', ')" }

$zip = [IO.Compression.ZipFile]::Open($Output, 'Create')
try {
    foreach ($file in Get-ChildItem -LiteralPath $top -Recurse -File -Force | Sort-Object FullName) {
        # Empty files stay uncompressed: Expand-Archive of Windows PowerShell 5.1
        # writes the deflate stream of an empty file as its content.
        $level = if ($file.Length -eq 0) { 'NoCompression' } else { 'Optimal' }
        $name = $file.FullName.Substring($work.Length + 1).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $name, $level)
    }
} finally { $zip.Dispose() }
Write-Host ('{0}  {1}  {2} bytes' -f (Get-FileHash -LiteralPath $Output -Algorithm SHA256).Hash.ToLower(), $Output, (Get-Item -LiteralPath $Output).Length)
