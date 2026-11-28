# Dev helper: run the game (headless or windowed) and print only errors/warnings + our log lines.
#   powershell -File tools\run_check.ps1                 # headless, ~7 s
#   powershell -File tools\run_check.ps1 -Autotest       # windowed bot match with screenshots
param([switch]$Autotest, [int]$Frames = 400)
$g = 'C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$root = Split-Path -Parent $PSScriptRoot
$log = Join-Path $env:TEMP 'rb_run.log'
if ($Autotest) {
    & $g --path $root -- --autotest --shots *> $log
} else {
    & $g --headless --path $root --quit-after $Frames *> $log
}
$lines = Get-Content $log
$out = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    if ($l -match 'ERROR|WARNING') {
        $end = [Math]::Min($i + 3, $lines.Count - 1)
        $out.Add((($lines[$i..$end] -join ' ') -replace '\s+', ' '))
    } elseif ($l -match '^\[(match|autotest)\]') {
        $out.Add($l)
    }
}
$out | Select-Object -Unique | Select-Object -First 80
"log lines: $($lines.Count)"
