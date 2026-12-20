$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$env:TEMP = "$pwd"; $env:TMP = "$pwd"
$tools = (Resolve-Path '..\android').ProviderPath
$env:ANDROID_HOME="$tools\sdk"
$env:ANDROID_SDK_ROOT="$tools\sdk"
$env:ANDROID_USER_HOME="$pwd"
$env:ANDROID_AVD_HOME="$pwd\avd"
$env:ANDROID_EMULATOR_HOME="$pwd"
$env:ANDROID_ADB_SERVER_PORT="5069"
$env:ADB_SERVER_SOCKET="tcp:localhost:5069"
$env:ANDROID_EMULATOR_USE_SYSTEM_LIBS='1'
$env:PATH="$tools\sdk\platform-tools;$env:PATH"
$env:ANDROID_I_WANT_MY_TCG="yes"
if(Get-NetTCPConnection -State Listen -LocalPort 5069,5598,5599 -ErrorAction SilentlyContinue){throw 'ports not isolated'}
$env:ANDROID_AVD_HOME=(Resolve-Path $env:ANDROID_AVD_HOME).ProviderPath
$avd = Join-Path $env:ANDROID_AVD_HOME 'Sorrel.avd'
if ((Get-Content -LiteralPath "$env:ANDROID_AVD_HOME\Sorrel.ini") -notcontains "path=$avd") {throw 'unexpected AVD path'}
if((Get-Content -LiteralPath "$avd\config.ini") -notcontains 'AvdId = Sorrel') {throw 'unexpected AVD name'}
if((Get-Item -LiteralPath $avd).LinkType) { throw 'unexpected AVD link' }
& "$tools\sdk\platform-tools\adb.exe" -P 5069 --one-device emulator-5598 start-server
$emu=Start-Process -FilePath "$tools\sdk32\emulator\emulator.exe" -ArgumentList "-avd Sorrel -network-user-mode-options restrict=on -dns-server 127.0.0.1 -no-snapshot -no-window -no-audio -no-boot-anim -gpu swiftshader_indirect -feature -Vulkan -feature GLESDynamicVersion -accel off -cores 1 -port 5598" -WindowStyle Hidden -RedirectStandardOutput "$pwd\emu.stdout" -RedirectStandardError "$pwd\emu.stderr" -PassThru

$emu.Id | Set-Content -Encoding ascii -LiteralPath '.\emu.pid'
