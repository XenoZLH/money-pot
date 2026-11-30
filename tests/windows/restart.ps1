# Run from a PowerShell with Flutter on PATH. Each phase starts a new desktop process.
$ErrorActionPreference = 'Stop'
$originalDir = $env:MONEY_POT_DATA_DIR
$originalPhase = $env:MONEY_POT_TEST_PHASE
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('money-pot-restart-' + [guid]::NewGuid().ToString('N'))
$env:MONEY_POT_DATA_DIR = $testDir
[void][IO.Directory]::CreateDirectory($testDir)
$fixture = @{version=1;assets=@(@{id='a1';source='测试银行';kind='活期';product='';archivedOn=$null});balances=@(@{assetId='a1';date='2024-10-01';cents=1234567})}
[IO.File]::WriteAllText((Join-Path $testDir 'ledger.json'),($fixture | ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
Push-Location (Join-Path $PSScriptRoot '../../src')
try {
    foreach ($phase in 'write','reopen') {
        $env:MONEY_POT_TEST_PHASE = $phase
        Write-Host "Windows restart test ($phase) in $testDir"
        flutter drive --no-pub -d windows --no-keep-app-running --target ../tests/windows/driver_app.dart --driver ../tests/windows/restart_driver.dart
        if ($LASTEXITCODE -ne 0) { throw "Windows $phase phase failed" }
        $data = Get-Content -Encoding UTF8 -Raw -LiteralPath (Join-Path $testDir 'ledger.json') | ConvertFrom-Json
        if ($data.assets.Count -ne 2 -or $data.balances.Count -ne 3) { throw 'Unexpected persisted asset/record count' }
        if ($data.version -ne 3 -or $data.updates.Count -ne 6 -or $data.goals.Count -ne 2 -or $data.goals[0].achieved -ne '2024-10-02') { throw 'Missing migration or audit events' }
    }
} finally {
    $env:MONEY_POT_DATA_DIR = $originalDir
    $env:MONEY_POT_TEST_PHASE = $originalPhase
    try {
        # Flutter drive uses the normal debug output folder. Restore the user's launcher.
        flutter build windows --debug --no-pub --target lib/main.dart
        if ($LASTEXITCODE -ne 0) { throw 'Failed to rebuild the normal app entrypoint' }
    } finally {
        Pop-Location
    }
}
