param([switch]$Closed)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $PSScriptRoot
if ((Split-Path -Leaf $PSScriptRoot) -ne 'mobile32' -or (Split-Path -Leaf (Split-Path -Parent $PSScriptRoot)) -ne 'tmp') { throw 'Need tmp/mobile32' }
$ports=5071,5600,5601
$listeners=@(Get-NetTCPConnection -State Listen | Where-Object {$_.LocalPort -in $ports})
$log=@(Get-Date -Format o)
if ($Closed) {
    if ($listeners.Count) { throw 'Dedicated ports still bound' }
    $log+='TCP listeners closed on 5071, 5600, 5601'
} else {
    foreach($port in $ports) {
        $bound=@($listeners | Where-Object {$_.LocalPort -eq $port})
        if (-not $bound.Count) {throw "Missing expected listener $port"}
        foreach($row in $bound) {
            if ($row.LocalAddress -notin @('127.0.0.1','::1')) {throw 'Listener is not on loopback'}
            $process=(Get-Process -Id $row.OwningProcess).ProcessName
            if ($port -eq 5071 -and $process -ne 'adb') {throw 'Unexpected ADB listener'}
            if ($port -ne 5071 -and $process -notmatch '^(qemu-system-x86_64.*|emulator)$') {throw 'Unexpected emulator listener'}
            $log+="$process listens on $($row.LocalAddress) port $port"
        }
    }
    $launch=(Get-Content -LiteralPath '.\avd\Sorrel.avd\emu-launch-params.txt') -join ' '
    if (-not $launch.Contains('-avd Sorrel -network-user-mode-options restrict=on -dns-server 127.0.0.1 -no-snapshot')) { throw 'Unexpected launch parameters' }
    $log+=$launch.Substring($launch.IndexOf('-avd Sorrel'))
}
$log | Add-Content -Encoding ascii -LiteralPath '.\ports.txt'
$log
