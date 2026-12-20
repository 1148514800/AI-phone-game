$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$tools = (Resolve-Path '..\android').ProviderPath
$env:ANDROID_HOME="$tools\sdk"
$env:ANDROID_SDK_ROOT="$tools\sdk"
$env:ANDROID_USER_HOME="$pwd"
$env:ANDROID_AVD_HOME="$pwd\avd"
$env:ANDROID_EMULATOR_HOME="$pwd"
$env:ANDROID_ADB_SERVER_PORT="5063"
$env:ADB_SERVER_SOCKET="tcp:localhost:5063"
$env:ANDROID_EMULATOR_USE_SYSTEM_LIBS='1'
$env:PATH="$tools\sdk\platform-tools;$env:PATH"
$env:ANDROID_I_WANT_MY_TCG="yes"
if(Get-NetTCPConnection -State Listen -LocalPort 5063,5594,5595 -ErrorAction SilentlyContinue){throw 'ports not isolated'}
if(-not(Test-Path '.\avd\Sorrel.avd\config.ini')){
  New-Item -ItemType Directory '.\avd\Sorrel.avd' -Force | Out-Null
  "avd.ini.encoding=UTF-8","path=$pwd\avd\Sorrel.avd","path.rel=avd\Sorrel.avd","target=android-24" | Set-Content -Encoding ASCII '.\avd\Sorrel.ini'
  (Get-Content "$tools\userdata\avd\Light.avd\config.ini") -replace 'Light','Sorrel' -replace 'lcd.height = 854','lcd.height = 768' -replace 'lcd.width = 480','lcd.width = 432' -replace 'density = 240','density = 200' |Set-Content -Encoding ASCII '.\avd\Sorrel.avd\config.ini'
}
& "$tools\sdk\platform-tools\adb.exe" -P 5063 start-server
$emu=Start-Process -FilePath "$tools\sdk32\emulator\emulator.exe" -ArgumentList "-avd Sorrel -no-snapshot -no-window -no-audio -no-boot-anim -gpu swiftshader_indirect -feature -Vulkan -feature GLESDynamicVersion -accel off -cores 1 -port 5594" -WindowStyle Hidden -RedirectStandardOutput "$pwd\emu.stdout" -RedirectStandardError "$pwd\emu.stderr" -PassThru

$emu.Id | Set-Content -Encoding ascii -LiteralPath '.\emu.pid'
