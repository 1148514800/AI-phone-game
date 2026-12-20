param([switch]$Closed)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $PSScriptRoot
if ((Split-Path -Leaf $PSScriptRoot) -ne 'mobile40' -or (Split-Path -Leaf (Split-Path -Parent $PSScriptRoot)) -ne 'tmp') { throw 'Need tmp/mobile40' }
$ports=5073,5602,5603
$listeners=@(Get-NetTCPConnection -State Listen | Where-Object {$_.LocalPort -in $ports})
$log=@(Get-Date -Format o)
if ($Closed) {
    if ($listeners.Count) { throw 'Dedicated ports still bound' }
    $log+='TCP listeners closed on 5073, 5602, 5603'
} else {
    foreach($port in $ports) {
        $bound=@($listeners | Where-Object {$_.LocalPort -eq $port})
        if (-not $bound.Count) {throw "Missing expected listener $port"}
        foreach($row in $bound) {
            if ($row.LocalAddress -notin @('127.0.0.1','::1')) {throw 'Listener is not on loopback'}
            $process=(Get-Process -Id $row.OwningProcess).ProcessName
            if ($port -eq 5073 -and $process -ne 'adb') {throw 'Unexpected ADB listener'}
            if ($port -ne 5073 -and $process -notmatch '^(qemu-system-x86_64.*|emulator)$') {throw 'Unexpected emulator listener'}
            $log+="$process listens on $($row.LocalAddress) port $port"
        }
    }
    foreach($owner in @($listeners | Select-Object -ExpandProperty OwningProcess -Unique)) {
        $connections=@(Get-NetTCPConnection -OwningProcess $owner -State Established -ErrorAction SilentlyContinue)
        $external=@($connections | Where-Object {$_.RemoteAddress -notin @('127.0.0.1','::1','::ffff:127.0.0.1')})
        $name=(Get-Process -Id $owner).ProcessName
        $log+="$name sampled TCP established = $($connections.Count), non-loopback = $($external.Count)"
        if ($external.Count) {throw 'Unexpected external connection'}
    }
    $launch=(Get-Content -LiteralPath '.\avd\Sorrel.avd\emu-launch-params.txt') -join ' '
    if (-not $launch.Contains('-avd Sorrel -network-user-mode-options restrict=on -dns-server 127.0.0.1 -no-snapshot')) { throw 'Unexpected launch parameters' }
    $log+=$launch.Substring($launch.IndexOf('-avd Sorrel'))
}
$log | Add-Content -Encoding ascii -LiteralPath '.\ports.txt'
$log
