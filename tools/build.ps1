[CmdletBinding()]
param(
    [string] $Project,
    [string] $Apk,
    [string] $ToolRoot,
    [switch] $Prepare,
    [switch] $Probe,
    [switch] $Personal,
    [switch] $WindowsTrial,
    [switch] $Stock
)
$ErrorActionPreference = 'Stop'
if (!$Project) { $Project = "$PSScriptRoot\..\game" }
if (!$ToolRoot) { $ToolRoot = "$PSScriptRoot\..\tmp\android" }
if ($WindowsTrial) {
    if (!$env:MT_EXPECTED_CERT_SHA256 -or !$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH -or $Probe) {
        throw 'Select an existing pinned Windows keystore for the trial release.'
    }
    if (!$Apk) {
        $flavour = if ($Personal) { '-Standalone' } else { '' }
        $Apk = "$PSScriptRoot\..\dist\Phase6.0-RC\MountainTraveler-Phase6.0-RC$flavour-Windows.apk"
    }
}
if (!$Apk -and $Personal) { $Apk = "$PSScriptRoot\..\dist\Phase6.0-RC\MountainTraveler-Phase6.0-RC-Standalone.apk" }
if (!$Apk) { $Apk = "$PSScriptRoot\..\dist\Phase6.0-RC\MountainTraveler-Phase6.0-RC.apk" }
if ($Prepare) {
    [IO.Directory]::CreateDirectory($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ToolRoot)) | Out-Null
}
$ToolRoot = (Resolve-Path -LiteralPath $ToolRoot).Path
$Project = (Resolve-Path -LiteralPath $Project).Path
$Apk = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Apk)
$godot = "$ToolRoot\engine\Godot_v4.5.1-stable_win64_console.exe"
$java = "$ToolRoot\jdk\bin"
$tools = "$ToolRoot\sdk\build-tools\35.0.0"
$key = "$ToolRoot\debug.keystore"

# Windows x64, opt-in downloads. Never write the user's global editor settings.
function Get-PlaytestArchive($name, $url, $digest) {
    $file = Join-Path $ToolRoot $name
    if (!(Test-Path -LiteralPath $file)) {
        & curl.exe --fail --location --retry 2 --silent --show-error --output "$file.part" $url
        if ($LASTEXITCODE) { throw "Download failed: $url" }
        Move-Item -LiteralPath "$file.part" -Destination $file
    }
    $alg = if ($digest.Length -eq 128) { 'SHA512' } else { 'SHA256' }
    if ((Get-FileHash -LiteralPath $file -Algorithm $alg).Hash -ne $digest) {
        throw "Digest mismatch: $file"
    }
    return $file
}

if ($Prepare) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $godotUrl = 'https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/Godot_v4.5.1-stable'
    $google = 'https://dl.google.com/android/repository'
    $temurin = 'https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.21.1%2B2/OpenJDK17U-jdk_x64_windows_hotspot_17.0.21.1_2.zip'
    $packages = @(
        @('godot.zip', "${godotUrl}_win64.exe.zip", 'AB84DF90EAD5A888530FAAABE744A27678EF7635068883900174FAE37F7FC6178D033B551D88963C7DC2466580915A582BBC79ACA97C19085900655761F56A27', '.', 'engine'),
        @('jdk.zip', $temurin, 'EAFBA0944F777ABDC74D5AAD16049C9B5A1275B6CE99E2939BA9F7F3E6F08C87', 'jdk-17.0.21.1+2', 'jdk'),
        @('build-tools_r35_windows.zip', "$google/build-tools_r35_windows.zip", '5753C679A1B90BCF6FBC9945A2CE39DFB9E74F1DF0831A1E1866AE5B594326F0', 'android-15', 'sdk\build-tools\35.0.0'),
        @('platform-tools_r37.0.4-win.zip', "$google/platform-tools_r37.0.4-win.zip", '03970B47FA3FA4115287C1ED1A47226BBEE4D7AF467ABF42B31DDCDBAC02722A', 'platform-tools', 'sdk\platform-tools'),
        @('platform-35_r02.zip', "$google/platform-35_r02.zip", '0988CACAD01B38A18A47BAC14A0695F246BC76C1B06C0EEB8EB0DC825AB0C8E0', 'android-35', 'sdk\platforms\android-35')
    )
    foreach ($package in $packages) {
        $name, $url, $hash, $entry, $target = $package
        $dest = Join-Path $ToolRoot $target
        if (Test-Path -LiteralPath $dest) { continue }
        $zip = Get-PlaytestArchive $name $url $hash
        $staging = "$ToolRoot\unpack-$name-$PID"
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $staging)
        [IO.Directory]::CreateDirectory((Split-Path -Parent $dest)) | Out-Null
        if ($entry -ne '.') { $staging = Join-Path $staging $entry }
        [IO.Directory]::Move($staging, $dest)
    }
    $data = "$ToolRoot\engine\editor_data"
    $tpl = "$data\export_templates\4.5.1.stable"
    [IO.Directory]::CreateDirectory($tpl) | Out-Null
    $zip = Get-PlaytestArchive 'templates.zip' "${godotUrl}_export_templates.tpz" '8A65C73541184FBCF1A7AFEDB37C9C15ED0F3BABDAAFE36FF47CCC515548AC84BC7563BA5B94C253E6085B121AC608B7E03D35DFC0B2C8C690A646A8755B57E5'
    $archive = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        foreach ($apkName in 'android_debug.apk','android_release.apk') {
            [IO.Compression.ZipFileExtensions]::ExtractToFile($archive.GetEntry("templates/$apkName"), "$tpl\$apkName", $true)
        }
    } finally { $archive.Dispose() }
    if (!(Test-Path -LiteralPath "$ToolRoot\engine\_sc_")) {
        New-Item -ItemType File -Path "$ToolRoot\engine\_sc_" | Out-Null
    }
    $base = $ToolRoot.Replace('\','/')
    $settings = "$data\editor_settings-4.5.tres"
    if (!(Test-Path -LiteralPath $settings)) {
        $content = @"
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/shutdown_adb_on_exit = false
export/android/java_sdk_path = "$base/jdk"
export/android/android_sdk_path = "$base/sdk"
export/android/debug_keystore = "$base/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
"@
        [IO.File]::WriteAllText($settings, $content)
    }
}
if (!(Test-Path -LiteralPath "$ToolRoot\engine\_sc_")) {
    throw 'Use a self-contained Godot 4.5.1 kit. See docs/android.md.'
}
$aliasName = 'androiddebugkey'
$keyPassword = 'android'
if ($env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH -or $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER -or $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD) {
    if (!$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH -or !$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER -or !$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD) {
        throw 'Provide the full signing configuration.'
    }
    $key = (Resolve-Path -LiteralPath $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH).Path
    if (!(Test-Path -LiteralPath $key -PathType Leaf)) { throw 'Missing keystore.' }
    $aliasName = $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER
    $keyPassword = $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
} elseif (!(Test-Path -LiteralPath $key)) {
    & "$java\keytool.exe" -genkeypair -keystore $key -alias androiddebugkey -storepass android -keypass android -keyalg RSA -keysize 2048 -dname "CN=Android Debug,O=Android,C=US" -validity 9000
    if ($LASTEXITCODE) { throw 'Cannot create local playtest key.' }
}

# Preserve the caller's process environment. Use an optimized release template
# signed with this workstation's development key, never a store credential.
$vars = @{
    JAVA_HOME = "$ToolRoot\jdk"
    ANDROID_HOME = "$ToolRoot\sdk"
    ANDROID_SDK_ROOT = "$ToolRoot\sdk"
    GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $key.Replace('\', '/')
    GODOT_ANDROID_KEYSTORE_RELEASE_USER = $aliasName
    GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $keyPassword
}
$prev = @{}
foreach ($name in $vars.Keys) {
    $prev[$name] = [Environment]::GetEnvironmentVariable($name)
    [Environment]::SetEnvironmentVariable($name, $vars[$name])
}
try {
    if (!$Stock) {
        $Project = & python "$PSScriptRoot\compat.py" $Project $ToolRoot
        if ($LASTEXITCODE -or !(Test-Path -LiteralPath "$Project\project.godot")) {
            throw 'Preparing the x86_64 GLES shader variant failed.'
        }
    }
    $linkArgs = @('prepare', $Project, $ToolRoot)
    if ($WindowsTrial) { $linkArgs += '--windows-trial' }
    if ($Personal) { $linkArgs += '--personal' }
    if ($Stock) { $linkArgs += '--stock' }
    $Project = & python "$PSScriptRoot\link_build.py" @linkArgs
    if ($LASTEXITCODE -or !(Test-Path -LiteralPath "$Project\project.godot")) {
        throw 'Preparing the embedded Android Keystore bridge failed.'
    }
    $dir = Split-Path -Parent $Apk
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    $tmp = "$ToolRoot\build-$([guid]::NewGuid()).apk"
    & $godot --headless --path $Project --import
    if ($LASTEXITCODE) { throw 'Godot import failed.' }
    & $godot --headless --path $Project --export-release Android $tmp
    if ($LASTEXITCODE -or !(Test-Path -LiteralPath $tmp)) { throw 'Godot export failed.' }
    & python "$PSScriptRoot\link_build.py" verify $tmp
    if ($LASTEXITCODE) { throw 'Android Keystore bridge missing.' }
    & python "$PSScriptRoot\signature.py" "$java\java.exe" "$tools\lib\apksigner.jar" $tmp
    if ($LASTEXITCODE) { throw 'APK signature verification failed.' }
    & "$tools\zipalign.exe" -c -P 16 4 $tmp
    if ($LASTEXITCODE) { throw 'APK alignment check failed.' }
    $badging = & "$tools\aapt.exe" dump badging $tmp
    $expectedPackage = 'org.mountaintraveler.snowgarden.phase2'
    if ($Personal) { $expectedPackage = 'org.mountaintraveler.snowgarden.personal' }
    if ($WindowsTrial) { $expectedPackage += '.windows' }
    if ($Probe) { $expectedPackage += '.linkprobe' }
    if ($LASTEXITCODE -or !($badging -match ("package: name='" + [regex]::Escape($expectedPackage) + "'")) -or
        !($badging -match "uses-permission: name='android\.permission\.INTERNET'") -or
        !($badging -match $(if ($Probe) { 'native-code:.*x86_64' } else { 'native-code:.*arm64-v8a' })) -or ($badging -match 'application-debuggable')) {
        throw 'Unexpected APK manifest or missing arm64 ABI.'
    }
    $badging | Where-Object { $_ -match '^(package:|sdkVersion:|targetSdkVersion:|uses-permission:|native-code:|launchable-activity:|uses-gl-es:)' }
    $manifest = & "$tools\aapt.exe" dump xmltree $tmp AndroidManifest.xml
    if ($LASTEXITCODE -or !($manifest -match 'android:screenOrientation.*\)0x0$')) {
        throw 'Expected landscape orientation.'
    }
    $manifest | Where-Object { $_ -match 'android:(glEsVersion|screenOrientation|allowBackup)' }
    Move-Item -LiteralPath $tmp -Destination $Apk -Force
    Get-FileHash -LiteralPath $Apk -Algorithm SHA256 | Format-List
} finally {
    foreach ($name in $prev.Keys) {
        [Environment]::SetEnvironmentVariable($name, $prev[$name])
    }
}
