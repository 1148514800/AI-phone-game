$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
if ((Split-Path -Leaf $PSScriptRoot) -ne 'mobile31' -or (Split-Path -Leaf (Split-Path -Parent $PSScriptRoot)) -ne 'tmp') { throw 'Need tmp/mobile31' }
$src=(Resolve-Path -LiteralPath '..\mobile30\avd').ProviderPath
if ((Get-Item -LiteralPath $src).LinkType) { throw 'AVD link' }
foreach ($entry in (Get-ChildItem -LiteralPath $src -Force -Recurse)) {
 if ($entry.LinkType) { throw 'Unexpected AVD link' }
}
if ((Get-Content -LiteralPath "$src\Sorrel.avd\config.ini") -notcontains 'AvdId = Sorrel') {throw 'Wrong emulator'}
if (Get-NetTCPConnection -State Listen -LocalPort 5067,5596,5597,5069,5598,5599 -ErrorAction SilentlyContinue) {throw 'Ports occupied'}
if (Test-Path -LiteralPath 'avd') {throw 'Require a fresh workspace'}
foreach ($file in 'cache.img','userdata-qemu.img') {
 $stream=[System.IO.File]::OpenRead("$src\Sorrel.avd\$file.qcow2")
 try {
  $buf=New-Object byte[] 320
  if ($stream.Read($buf,0,$buf.Length) -ne $buf.Length) { throw 'Short qcow header' }
  if ([BitConverter]::ToString($buf,8,8) -ne '00-00-00-00-00-00-01-18' -or [BitConverter]::ToString($buf,16,3) -ne '00-00-00' -or $buf[19] -ne $file.Length -or [System.Text.Encoding]::ASCII.GetString($buf,280,$file.Length) -ne $file) { throw 'Non-local qcow base' }
 } finally { $stream.Dispose() }
}
Copy-Item -LiteralPath $src -Destination "$PSScriptRoot\avd" -Recurse -Force
foreach ($file in 'avd\Sorrel.ini','avd\Sorrel.avd\hardware-qemu.ini','avd\Sorrel.avd\emu-launch-params.txt') {
 $data=[System.IO.File]::ReadAllText("$PSScriptRoot\$file")
 [System.IO.File]::WriteAllText("$PSScriptRoot\$file",$data.Replace('\mobile30','\mobile31').Replace('5596','5598'))
}
Copy-Item -LiteralPath '..\mobile30\emu-update-last-check.ini' -Destination '.\emu-update-last-check.ini'
