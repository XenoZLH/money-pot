param(
    [string]$Compiler,
    [string]$RuntimeDir,
    [string]$Flutter = 'flutter'
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$flutterCommand = (Get-Command $Flutter -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$sdk = Split-Path -Parent (Split-Path -Parent $flutterCommand)
if (!$Compiler) {
    $command = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    $Compiler = if ($command) { $command.Source } else { Join-Path $env:LOCALAPPDATA 'Programs/Inno Setup 7/ISCC.exe' }
}
if (!$RuntimeDir) {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    $vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (!$vs) { throw 'Visual Studio C++ desktop tools were not found. Supply -RuntimeDir.' }
    $crt = Get-ChildItem (Join-Path $vs 'VC/Redist/MSVC') -Directory |
        Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' } |
        Sort-Object { [version]$_.Name } -Descending |
        ForEach-Object { Get-ChildItem -Path (Join-Path $_.FullName 'x64/Microsoft.VC*.CRT') -Directory } |
        Select-Object -First 1
    if (!$crt) { throw 'x64 C++ runtime not found. Supply -RuntimeDir.' }
    $RuntimeDir = $crt.FullName
}
$payload = Join-Path $root 'src/build/windows/x64/runner/Release'
$license = Join-Path $sdk 'bin/cache/artifacts/engine/windows-x64-release/license.windows_flutter.md'
$out = [IO.Directory]::CreateDirectory((Join-Path $root 'dist')).FullName
Push-Location (Join-Path $root 'src')
try {
    & $flutterCommand build windows --release --no-pub
    if ($LASTEXITCODE) { throw 'Flutter release build failed.' }
    & $Compiler "/DPayloadDir=$payload" "/DRuntimeDir=$RuntimeDir" "/DFlutterLicense=$license" "/O$out" (Join-Path $PSScriptRoot 'MoneyPot.iss')
    if ($LASTEXITCODE) { throw 'Inno Setup compilation failed.' }
} finally {
    Pop-Location
}
