# Runs every step as a program of its own, so that one that hangs cannot stop the rest.
$dir = $PSScriptRoot
$out = Join-Path $dir 'test-result.txt'
$tmp = Join-Path $env:TEMP 'serial-test-step.txt'
$err = Join-Path $env:TEMP 'serial-test-error.txt'
$steps = @(
  @('Adapter suchen', 'port_tool.exe', 'list', 15),
  @('Haupttest', 'port_tool.exe', 'pair COM3 COM6', 90)
)
foreach ($s in '1','2','3','4','5','6','10','11','9','8a','8b','7b','7e','7f','7a','7c','7d','12') {
  $steps += ,@("Pruefung $s", 'win_check.exe', "COM3 COM6 $s", $(if ($s -like '7*') { 75 } else { 30 }))
}
Set-Content -Path $out -Value "== start $(Get-Date -Format s)" -Encoding ascii
Write-Host "Insgesamt $($steps.Count) Schritte, etwa 2 bis 4 Minuten. Was haengt, wird abgebrochen."
Write-Host ''
$n = 0
foreach ($step in $steps) {
  $n++
  $name, $exe, $arguments, $limit = $step
  Write-Host -NoNewline ("[{0}/{1}] {2} (hoechstens {3} s) ... " -f $n, $steps.Count, $name, $limit)
  $watch = [System.Diagnostics.Stopwatch]::StartNew()
  $note = ''
  try {
    $p = Start-Process -FilePath (Join-Path $dir $exe) -ArgumentList $arguments -NoNewWindow -PassThru -RedirectStandardOutput $tmp -RedirectStandardError $err
    $null = $p.Handle
    if ($p.WaitForExit($limit * 1000)) { $note = "exit $($p.ExitCode)" }
    else {
      $note = 'HUNG, killed'
      try { $p.Kill() } catch { $note += " (kill failed: $_)" }
      if (-not $p.WaitForExit(5000)) { $note += ', still there after 5 s' }
    }
  } catch { $note = "not started: $_" }
  $seconds = [math]::Round($watch.Elapsed.TotalSeconds, 1)
  Add-Content -Path $out -Value "== $exe $arguments : $note after $seconds s" -Encoding ascii
  foreach ($f in $tmp, $err) { if (Test-Path $f) { Get-Content $f -ErrorAction SilentlyContinue | Add-Content -Path $out -Encoding ascii; Remove-Item $f -ErrorAction SilentlyContinue } }
  if ($note -like 'HUNG*') { Write-Host "haengt, abgebrochen" } else { Write-Host "$seconds s" }
}
Add-Content -Path $out -Value "== end $(Get-Date -Format s)" -Encoding ascii
Write-Host ''
Write-Host 'FERTIG. Der Stick kann zurueck.'
