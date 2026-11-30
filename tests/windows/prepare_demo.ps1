$ErrorActionPreference = 'Stop'
$demoDir = Join-Path ([IO.Path]::GetTempPath()) 'MoneyPot-feature-demo'
[void][IO.Directory]::CreateDirectory($demoDir)
$book = Join-Path $demoDir 'ledger.json'
if (-not (Test-Path -LiteralPath $book)) {
    [IO.File]::Copy((Join-Path $PSScriptRoot '../fixtures/savings-demo.json'), $book)
}
Write-Host "Demo ledger: $book"
