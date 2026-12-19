$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$tools = (Resolve-Path '..\android').ProviderPath
$env:ANDROID_HOME="$tools\sdk"
$env:ANDROID_SDK_ROOT="$tools\sdk"
$env:ANDROID_USER_HOME="$pwd"
$env:ANDROID_AVD_HOME="$pwd\avd"
$env:ANDROID_EMULATOR_HOME="$pwd"
$env:ANDROID_ADB_SERVER_PORT="5060"
$env:ADB_SERVER_SOCKET="tcp:localhost:5060"
$env:ANDROID_EMULATOR_USE_SYSTEM_LIBS='1'
$env:PATH="$tools\sdk\platform-tools;$env:PATH"
$env:ANDROID_I_WANT_MY_TCG="yes"
if(Get-NetTCPConnection -State Listen -LocalPort 5060,5590,5591 -ErrorAction SilentlyContinue){throw 'ports not isolated'}
if(-not(Test-Path '.\avd\Spruce.avd\config.ini')){
  New-Item -ItemType Directory '.\avd\Spruce.avd' -Force | Out-Null
  "avd.ini.encoding=UTF-8","path=$pwd\avd\Spruce.avd","path.rel=avd\Spruce.avd","target=android-24" | Set-Content -Encoding ASCII '.\avd\Spruce.ini'
  (Get-Content "$tools\userdata\avd\Light.avd\config.ini") -replace 'Light','Spruce' -replace 'lcd.height = 854','lcd.height = 768' -replace 'lcd.width = 480','lcd.width = 432' -replace 'density = 240','density = 200' |Set-Content -Encoding ASCII '.\avd\Spruce.avd\config.ini'
}
& "$tools\sdk\platform-tools\adb.exe" -P 5060 start-server
$emu=Start-Process -FilePath "$tools\sdk32\emulator\emulator.exe" -ArgumentList "-avd Spruce -no-snapshot -no-window -no-audio -no-boot-anim -gpu swiftshader_indirect -feature -Vulkan -feature GLESDynamicVersion -accel off -cores 1 -port 5590" -WindowStyle Hidden -RedirectStandardOutput "$pwd\emu.stdout" -RedirectStandardError "$pwd\emu.stderr" -PassThru

$emu.Id | Set-Content -Encoding ascii -LiteralPath '.\emu.pid'
