# Head-to-Head self-test on one machine: a host and a client window, bots on both cats,
# the client's bot driving through the network. Prints both logs, filtered.
#   powershell -File tools\net_test.ps1
$g = 'C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$root = Split-Path -Parent $PSScriptRoot
$hlog = Join-Path $env:TEMP 'rb_host.log'
$clog = Join-Path $env:TEMP 'rb_client.log'
$h = Start-Process -FilePath $g -ArgumentList @('--path', $root, '--position', '0,40', '--', '--autotest', '--autohost', '--shots') -RedirectStandardOutput $hlog -RedirectStandardError "$hlog.err" -PassThru
Start-Sleep -Seconds 4
$c = Start-Process -FilePath $g -ArgumentList @('--path', $root, '--position', '640,80', '--', '--autotest', '--autojoin', '--shots') -RedirectStandardOutput $clog -RedirectStandardError "$clog.err" -PassThru
$h.WaitForExit(260000) | Out-Null
$c.WaitForExit(30000) | Out-Null
foreach ($p in @($h, $c)) { if (-not $p.HasExited) { $p.Kill() } }
foreach ($pair in @(@('HOST', $hlog), @('CLIENT', $clog))) {
    "===== $($pair[0])"
    $lines = @(Get-Content $pair[1] -ErrorAction SilentlyContinue) + @(Get-Content "$($pair[1]).err" -ErrorAction SilentlyContinue)
    $lines | Where-Object { $_ -match '^\[(net|match|autotest)\]|ERROR|SCRIPT' } | Select-Object -Unique -First 60
}
