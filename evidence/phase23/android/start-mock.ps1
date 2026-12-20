$ErrorActionPreference="Stop"
Set-Location $PSScriptRoot
if (Get-NetTCPConnection -State Listen -LocalPort 19823 -ErrorAction SilentlyContinue) {throw "Loopback port busy"}
if (Test-Path -LiteralPath mock.txt) {throw "Use a fresh output directory"}
Get-ChildItem Env:MT_* | ForEach-Object {[Environment]::SetEnvironmentVariable($_.Name, $null, "Process")}
$proc=Start-Process -FilePath "..\gateway\.venv\Scripts\python.exe" -ArgumentList "-B -X utf8 -u mock.py" -PassThru -WindowStyle Hidden -RedirectStandardOutput "$pwd\mock.txt" -RedirectStandardError "$pwd\mock.err"
$proc.Id | Set-Content -Encoding ascii -LiteralPath "mock.pid"
