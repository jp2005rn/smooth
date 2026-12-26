param([string]$Exe)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
. .\.github\native.ps1
mkdir shots -Force | Out-Null
foreach ($v in @('dark', 'dark', 'en', 'Bar', 'Middle-click'), @('light', 'light', 'en', 'Bar', 'Middle-click'), @('pl', 'dark', 'pl', 'Pasek', 'Zamykaj')) {
  $env:SMOOTH_HOME = "$PWD\s-$($v[0])"; mkdir $env:SMOOTH_HOME | Out-Null
  [IO.File]::WriteAllText("$env:SMOOTH_HOME\config.toml", "[general]`nwelcomed = true`nupdates = false`nlanguage = `"$($v[2])`"`n[look]`ntheme = `"$($v[1])`"`n[bar]`nmiddle_click_closes = true`n")
  $sm = Start-Process $Exe '--try' -PassThru; Start-Sleep 6; Start-Process $Exe -Wait; Start-Sleep 3
  function All { foreach ($h in [M]::Of($sm.Id)) { try { [Windows.Automation.AutomationElement]::FromHandle($h).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_ } } catch {} } }
  $tab = All | Where-Object { $_.Current.Name -eq $v[3] } | Select-Object -First 1
  if ($tab) { $r = $tab.Current.BoundingRectangle; [M]::SetCursorPos([int]($r.X + 60), [int]($r.Y + 15)) | Out-Null; Start-Sleep 1; [M]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [M]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 2 } else { 'no tab' }
  [M]::SetCursorPos(620, 420) | Out-Null
  foreach ($i in 1..25) { [M]::mouse_event(0x800, 0, 0, [uint32]4294967176, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60 }
  Start-Sleep 2
  All | Where-Object { $_.Current.Name -match $v[4] } | ForEach-Object { "  $($v[0]): $($_.Current.Name) $($_.Current.BoundingRectangle)" }
  $b = [Windows.Forms.SystemInformation]::VirtualScreen; $i = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($i); $g.CopyFromScreen(0, 0, 0, 0, $i.Size); $i.Save("$PWD\shots\settings-$($v[0]).png")
  Start-Process $Exe '--quit' -Wait; Start-Sleep 1
}
