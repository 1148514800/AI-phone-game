$ErrorActionPreference="Stop"
Set-Location $PSScriptRoot
if (Get-NetTCPConnection -State Listen -LocalPort 19822 -ErrorAction SilentlyContinue) {throw "Loopback port busy"}
$proc=Start-Process -FilePath "..\gateway\.venv\Scripts\python.exe" -ArgumentList "-B -X utf8 -u mock.py" -PassThru -WindowStyle Hidden -RedirectStandardOutput "$pwd\mock.txt" -RedirectStandardError "$pwd\mock.err"
$proc.Id | Set-Content -Encoding ascii -LiteralPath "mock.pid"
