#requires -Version 5.1
<#
Use the CC0 asset tree cited in docs/ninja.md. This is a developer-only
repack step. Godot can directly import the game/actors and game/audio files.
#>
param([string]$PackRoot = (Join-Path $PSScriptRoot "../tmp/art/cc0/Assets/NinjaAdventure"))
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$PackRoot = (Resolve-Path -LiteralPath $PackRoot).Path
if (-not (Select-String -Path (Join-Path $PackRoot "LICENSE.txt") -Pattern "CC0 1.0 Universal" -SimpleMatch)) {
    throw "Expected Ninja Adventure CC0 asset pack."
}
$Actors = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "../game/actors"))
$Audio = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "../game/audio"))
New-Item -ItemType Directory -Force -Path $Actors, $Audio | Out-Null

function Write-ActorAtlas([string]$Source, [string]$Name, [int[]]$Frames) {
    # Repack unscaled source cells in the common animation layout, preserving RGBA.
    $Folder = Join-Path $PackRoot "Actor/$Source"
    $Original = [Drawing.Bitmap]::FromFile((Join-Path $Folder "SpriteSheet.png"))
    $Atlas = [Drawing.Bitmap]::new(64,96)
    try {
        if ($Original.Width -ne 64 -or $Frames.Count -ne 24) { throw "Frame layout changed for $Name" }
        for ($i = 0; $i -lt 24; $i++) {
            $sx = ($Frames[$i] % 4) * 16
            $sy = [int][Math]::Floor($Frames[$i] / 4) * 16
            $dx = ($i % 4) * 16
            $dy = [int][Math]::Floor($i / 4) * 16
            for ($y=0; $y -lt 16; $y++) {
                for ($x=0; $x -lt 16; $x++) {
                    $Atlas.SetPixel($dx+$x, $dy+$y, $Original.GetPixel($sx+$x,$sy+$y))
                }
            }
        }
        $Atlas.Save((Join-Path $Actors "$Name.png"), [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $Atlas.Dispose()
        $Original.Dispose()
    }
    if ($Source.StartsWith("Characters/")) {
        Copy-Item -LiteralPath (Join-Path $Folder "Faceset.png") -Destination (Join-Path $Actors "${Name}_face.png")
    }
}

# Rows idle, step A, step B, strike, leap, down. Columns S, N, W, E.
$HeroFrames = 0,1,2,3, 4,5,6,7, 12,13,14,15, 16,17,18,19, 20,21,22,23, 24,24,24,24
Write-ActorAtlas "Characters/Hunter" "hero" $HeroFrames
Write-ActorAtlas "Characters/SorcererOrange" "xia" $HeroFrames
Write-ActorAtlas "Characters/Princess" "mi" $HeroFrames
Write-ActorAtlas "Characters/BlueSamurai" "wu" $HeroFrames
Write-ActorAtlas "Characters/Villager3" "shi" $HeroFrames
Write-ActorAtlas "Characters/Woman" "tao" $HeroFrames
Write-ActorAtlas "Monsters/KappaRed" "boar" @(0,8,4,12, 1,9,5,13, 3,11,7,15, 2,10,6,14, 1,9,5,13, 0,8,4,12)
Write-ActorAtlas "Monsters/HeartGreen" "thorn" @(0,8,4,12, 1,9,5,13, 3,11,7,15, 2,10,6,14, 1,9,5,13, 0,8,4,12)

Copy-Item -LiteralPath (Join-Path $PackRoot "Musics/4 - Village.ogg") -Destination (Join-Path $Audio "village.ogg")
Copy-Item -LiteralPath (Join-Path $PackRoot "Musics/13 - Mystical.ogg") -Destination (Join-Path $Audio "trail.ogg")
# Bounded gain per clip, keeping peaks below -5 dBFS and short action feedback around -20 dB RMS.
function Write-SoundClip([string]$Source, [string]$Name, [int]$Gain) {
    & ffmpeg -hide_banner -loglevel error -y -i (Join-Path $PackRoot "Sounds/$Source.wav") -af "volume=${Gain}dB" -map_metadata -1 -ac 1 -ar 44100 -c:a pcm_s16le (Join-Path $Audio "$Name.wav")
    if ($LASTEXITCODE -ne 0) { throw "Unable to process $Name" }
}
Write-SoundClip "Game/Sword2" "sword" -12
Write-SoundClip "Game/Hit" "hit" -8
Write-SoundClip "Game/Hit5" "dodge" -3
Write-SoundClip "Game/Magic2" "water" 0
Write-SoundClip "Game/Magic1" "ice" 2
Write-SoundClip "Game/Success3" "success" -1
Write-SoundClip "Game/Gold1" "collect" 4
Write-SoundClip "Game/Alert" "alert" 4
Write-SoundClip "Game/PowerUp1" "heal" -6
Write-SoundClip "Menu/Menu3" "click" 0
