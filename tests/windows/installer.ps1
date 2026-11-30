# Run in a non-elevated 64-bit PowerShell on a desktop without an installed copy.
param(
    [string]$ZipExe,
    [string]$BaselineSetup,
    [Parameter(Mandatory)][string]$UpdateSetup
)
$ErrorActionPreference = 'Stop'
if ($ZipExe) { $ZipExe = (Resolve-Path -LiteralPath $ZipExe).Path }
if ($BaselineSetup) { $BaselineSetup = (Resolve-Path -LiteralPath $BaselineSetup).Path }
$UpdateSetup = (Resolve-Path -LiteralPath $UpdateSetup).Path
$identity = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if ($identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -or ![Environment]::Is64BitProcess) {
    throw 'This test requires a non-elevated 64-bit process.'
}
$reg = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{7B9E7535-3D5B-4F03-8C76-31FC10049060}_is1'
$installDir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\MoneyPot'
$menu = Join-Path ([Environment]::GetFolderPath('Programs')) '存钱罐.lnk'
$desktop = Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) '存钱罐.lnk'
foreach ($item in @($installDir, $reg, $menu, $desktop)) {
    if (Test-Path -LiteralPath $item) { throw "Existing installation or shortcut, stopping before testing: $item" }
}
Add-Type -AssemblyName Accessibility
if (!('LedgerWindow' -as [type])) {
    Add-Type -Path (Join-Path $PSScriptRoot 'LedgerWindow.cs') -ReferencedAssemblies ([Accessibility.IAccessible].Assembly.Location) -CompilerOptions '/nowarn:1701'
}

function Get-SetupVersion($path) {
    $v = (Get-Item -LiteralPath $path).VersionInfo
    return [version]::new($v.FileMajorPart, $v.FileMinorPart, $v.FileBuildPart)
}
$newVersion = Get-SetupVersion $UpdateSetup
if ($BaselineSetup) {
    $oldVersion = Get-SetupVersion $BaselineSetup
    if ($newVersion -le $oldVersion) { throw 'The upgrade must have a newer version.' }
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$stage = Join-Path $tempRoot ('money-pot-setup-test-' + [guid]::NewGuid().ToString('N'))
$bookDir = Join-Path $stage 'MoneyPot'
[void][IO.Directory]::CreateDirectory($bookDir)
$primary = Join-Path $bookDir 'ledger.json'
$previous = Join-Path $bookDir 'ledger.previous.json'
$book = @{
    version=2
    assets=@(@{id='a1';source='测试银行';kind='活期';product='';archivedOn=$null})
    balances=@(@{assetId='a1';date='2024-01-01';cents=12345})
    sources=@(@{name='测试银行';date='2024-01-01';active=$true})
    updates=@(@{date='2024-01-01';savedAt='2024-01-01T05:00:00.000Z';changes=@('初始余额 123.45')})
}
$utf8 = [Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText($previous, ($book | ConvertTo-Json -Depth 8), $utf8)
$book.balances += @{assetId='a1';date='2024-02-01';cents=987654}
$book.updates += @{date='2024-02-01';savedAt='2024-02-02T06:30:00.000Z';changes=@('核对余额 9876.54')}
[IO.File]::WriteAllText($primary, ($book | ConvertTo-Json -Depth 8), $utf8)
$original = (Get-FileHash -LiteralPath $primary).Hash
$originalPrevious = (Get-FileHash -LiteralPath $previous).Hash

function Assert-Book($phase) {
    if ((Get-FileHash -LiteralPath $primary).Hash -ne $original -or
        (Get-FileHash -LiteralPath $previous).Hash -ne $originalPrevious) {
        throw "$phase changed the ledger or its previous copy"
    }
    Write-Host "$phase verified both file hashes"
}
function Open-Book($path) {
    # Exercise the default LocalAppData\MoneyPot lookup in a disposable profile.
    $info = [Diagnostics.ProcessStartInfo]::new($path)
    $info.UseShellExecute = $false
    $info.EnvironmentVariables.Remove('MONEY_POT_DATA_DIR')
    $info.EnvironmentVariables['LOCALAPPDATA'] = $stage
    $info.WorkingDirectory = Split-Path -Parent $path
    $app = [Diagnostics.Process]::Start($info)
    try {
        $until = [datetime]::UtcNow.AddSeconds(30)
        $found = $false
        while ([datetime]::UtcNow -lt $until -and !$found) {
            Start-Sleep -Milliseconds 300
            $app.Refresh()
            if ($app.HasExited) { throw "App exited during launch: $path" }
            if ($app.MainWindowHandle -ne 0) {
                $found = [LedgerWindow]::Contains($app.MainWindowHandle, '¥9,876.54')
            }
        }
        if (!$found) { throw "Expected total missing from the app window: $path" }
    } finally {
        if (!$app.HasExited) {
            [void]$app.CloseMainWindow()
            if (!$app.WaitForExit(10000)) { throw 'The test window did not close.' }
        }
        $app.Dispose()
    }
}
function Run-Setup($path, [string[]]$options) {
    $p = Start-Process -FilePath $path -ArgumentList (@('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/SP-') + $options) -WindowStyle Hidden -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "Installer exit $($p.ExitCode): $path" }
}
function Test-Installed($version) {
    $entry = Get-ItemProperty -LiteralPath $reg
    $exe = Join-Path $installDir 'money_pot.exe'
    if ($entry.DisplayVersion -ne $version.ToString() -or $entry.InstallLocation.TrimEnd('\') -ne $installDir -or
        (Get-SetupVersion $exe) -ne $version) { throw 'Unexpected HKCU installation or executable version.' }
    foreach ($link in @($menu,$desktop)) {
        $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
        if ($shortcut.TargetPath -ne $exe -or !(Test-Path -LiteralPath $link)) { throw "Invalid shortcut: $link" }
    }
    Open-Book $exe
    if ($version -eq $newVersion) {
        $expected = Join-Path $PSScriptRoot '../../LICENSE'
        if ((Get-FileHash -LiteralPath (Join-Path $installDir 'LICENSE')).Hash -ne (Get-FileHash -LiteralPath $expected).Hash) {
            throw 'Installed project license differs from the source license.'
        }
    }
    Assert-Book "Installed $version"
}
function Uninstall-TestCopy {
    $entry = Get-ItemProperty -LiteralPath $reg
    $uninstaller = $entry.UninstallString.Trim('"')
    if ((Split-Path -Parent $uninstaller) -ne $installDir) { throw 'Unexpected uninstall location.' }
    Run-Setup $uninstaller @()
    foreach ($item in @($installDir, $reg, $menu, $desktop)) {
        if (Test-Path -LiteralPath $item) { throw "Uninstall left $item" }
    }
    Assert-Book 'Uninstalled'
}

try {
    if ($ZipExe) {
        Open-Book $ZipExe
        Assert-Book 'ZIP'
    }
    if ($BaselineSetup) {
        Run-Setup $BaselineSetup @('/TASKS=desktopicon')
        Test-Installed $oldVersion
        Run-Setup $UpdateSetup @()
        Test-Installed $newVersion
        Uninstall-TestCopy
    }

    # A fresh install of the distributed installer picks up the same ZIP ledger.
    Run-Setup $UpdateSetup @('/TASKS=desktopicon')
    Test-Installed $newVersion
    Uninstall-TestCopy
    if ($ZipExe) {
        Open-Book $ZipExe
        Assert-Book 'ZIP after uninstall'
    }
} finally {
    if (Test-Path -LiteralPath $reg) { Uninstall-TestCopy }
    $resolved = (Resolve-Path -LiteralPath $stage).Path
    if ($resolved -eq $stage -and (Split-Path -Parent $resolved) -eq $tempRoot.TrimEnd('\') -and
        (Split-Path -Leaf $resolved) -match '^money-pot-setup-test-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
