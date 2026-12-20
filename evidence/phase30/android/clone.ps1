$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
if ((Split-Path -Leaf $PSScriptRoot) -ne "mobile30") {throw "Use tmp/mobile30 only"}
$src = (Resolve-Path -LiteralPath "..\mobile231\avd\Sorrel.avd").ProviderPath
if ((Get-Item -LiteralPath $src).LinkType) { throw "Unexpected AVD link" }
if ((Get-Content -LiteralPath "$src\config.ini") -notcontains "AvdId = Sorrel") {throw "Incorrect AVD"}
if (Get-NetTCPConnection -State Listen -LocalPort 5067,5596,5597,5594,5595 -ErrorAction SilentlyContinue) {throw "Ports not isolated"}
if (Test-Path -LiteralPath "avd") {throw "Use a fresh workspace"}
$dest = New-Item -ItemType Directory -Path "avd\Sorrel.avd"
foreach ($file in @("config.ini","version_num.cache","cache.img","cache.img.qcow2","userdata-qemu.img","userdata-qemu.img.qcow2")) {
 if ((Get-Item -LiteralPath "$src\$file").LinkType) { throw "Unexpected link" }
 Copy-Item -LiteralPath "$src\$file" -Destination $dest.FullName
}
(Get-Content -LiteralPath "..\mobile231\avd\Sorrel.ini") -replace "^path=.*$", "path=$($dest.FullName)" | Set-Content -Encoding ascii -LiteralPath "avd\Sorrel.ini"
