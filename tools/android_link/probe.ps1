# Verify the production bridge with synthetic data in an isolated APK.
$ErrorActionPreference = "Stop"
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
$probe = "$root\tmp\link22"
$sample = "$probe\sample"
[System.IO.Directory]::CreateDirectory($sample) | Out-Null
Copy-Item -LiteralPath "$root\game\secure_link.gd","$root\game\icon.svg","$PSScriptRoot\probe.gd" -Destination $sample
$project = [System.IO.File]::ReadAllText("$root\game\project.godot")
$preset = [System.IO.File]::ReadAllText("$root\game\export_presets.cfg")
$pkg = 'org.mountaintraveler.snowgarden.phase2.linkprobe'
$preset = $preset -replace 'package/unique_name=".*"', ('package/unique_name="' + $pkg + '"')
$preset = $preset -replace 'package/name=".*"', 'package/name="Gateway bridge probe"'
$preset = $preset.Replace('architectures/armeabi-v7a=true','architectures/armeabi-v7a=false')
$preset = $preset.Replace('architectures/arm64-v8a=true','architectures/arm64-v8a=false')
$project = $project.Replace('SnowGardenPhase2','SnowGardenLinkProbe')
[System.IO.File]::WriteAllText("$sample\export_presets.cfg",$preset)
[System.IO.File]::WriteAllText("$sample\project.godot",$project)
[System.IO.File]::WriteAllText("$sample\main.tscn",@'
[gd_scene load_steps=2 format=3]

[ext_resource path="res://probe.gd" type="Script" id="1"]

[node name="LinkProbe" type="Node"]
script = ExtResource("1")
'@)
& "$PSScriptRoot\..\build.ps1" -Project $sample -Apk "$probe\probe.apk" -Probe
