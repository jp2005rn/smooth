param([string]$Exe, [string]$Only = 'all')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class M {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr e);
  [DllImport("user32.dll")] public static extern bool IsHungAppWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int n);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  delegate bool E(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(E e, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
  public static System.Collections.Generic.List<IntPtr> Of(uint pid) { var o = new System.Collections.Generic.List<IntPtr>(); EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) o.Add(h); return true; }, IntPtr.Zero); return o; }
  public static string Dump(string part) { var o = new System.Text.StringBuilder(); EnumWindows((h, l) => { var c = new System.Text.StringBuilder(200); var t = new System.Text.StringBuilder(200); GetClassName(h, c, 200); GetWindowText(h, t, 200);
    if (t.ToString().Contains(part)) { uint p; GetWindowThreadProcessId(h, out p); int k; DwmGetWindowAttribute(h, 14, out k, 4); o.AppendLine("  window " + h + " class=" + c + " title=" + t + " pid=" + p + " visible=" + IsWindowVisible(h) + " cloaked=" + k + " hung=" + IsHungAppWindow(h)); } return true; }, IntPtr.Zero); return o.ToString(); }
}
'@
mkdir shots, apps -Force | Out-Null
$src = @'
using System; using System.Drawing; using System.Threading; using System.Windows.Forms; using System.Runtime.InteropServices;
class P { static byte[][] hold;
  [STAThread] static void Main(string[] a) { int mb = int.Parse(a[1]); hold = new byte[mb / 100][]; for (int i = 0; i < hold.Length; i++) hold[i] = new byte[100 << 20];
    if (a[0] == "none") { Thread.Sleep(-1); }
    var f = new Form { Text = a[2], StartPosition = FormStartPosition.Manual, Location = new Point(40, 40), Size = new Size(300, 160) };
    var g = new Form { Text = a[2] + " two", StartPosition = FormStartPosition.Manual, Location = new Point(380, 40), Size = new Size(300, 160) };
    if (a[0] == "hang") { var t = new System.Windows.Forms.Timer { Interval = 2500 }; t.Tick += (s, e) => Thread.Sleep(-1); t.Start(); }
    if (a[0] == "ask") { f.FormClosing += (s, e) => { e.Cancel = true; f.Text = a[2] + " unsaved"; }; }
    else g.Show();
    Application.Run(f); } }
'@
foreach ($n in 'plainapp', 'hangapp', 'ghostapp', 'askapp', 'nodeapp') { Add-Type -TypeDefinition $src -ReferencedAssemblies System.Windows.Forms, System.Drawing -OutputType WindowsApplication -OutputAssembly "$PWD\apps\$n.exe" }
$script:n = 0
function Shot($w) { $script:n++; $b = [Windows.Forms.SystemInformation]::VirtualScreen; $i = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($i); $g.CopyFromScreen($b.X, $b.Y, 0, 0, $i.Size); $i.Save("$PWD\shots\$('{0:00}' -f $script:n)-$w.png"); $g.Dispose(); $i.Dispose() }
$home2 = "$PWD\data"; mkdir $home2 -Force | Out-Null
[IO.File]::WriteAllText("$home2\config.toml", "[general]`nwelcomed = true`nupdates = false`n[bar]`nmiddle_click_closes = true`norder = [`"memory`", `"pill`", `"apps`"]`n")
$env:SMOOTH_HOME = $home2
$sm = Start-Process $Exe '--try' -PassThru; Start-Sleep 8
if ($sm.HasExited) { throw "smooth ended: $($sm.ExitCode)" }
# Only the windows of Smooth: one that hangs would keep a search from the root waiting.
function All { foreach ($h in [M]::Of($sm.Id)) { try { [Windows.Automation.AutomationElement]::FromHandle($h).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_ } } catch {} } }
function Named($rx) { foreach ($t in 1..12) { $e = All | Where-Object { $_.Current.Name -match $rx } | Select-Object -First 1; if ($e) { return $e }; Start-Sleep -Milliseconds 500 }; $null }
function Click($e, $down, $up) { if (-not $e) { '  (nothing to click)'; return }; $r = $e.Current.BoundingRectangle; $x = [int]($r.X + $r.Width / 2); $y = [int]($r.Y + $r.Height / 2); [M]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 400; [M]::mouse_event($down, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 80; [M]::mouse_event($up, 0, 0, 0, [UIntPtr]::Zero) }
function Middle($e) { Click $e 0x20 0x40 }
function Left($e) { Click $e 2 4 }
function Fore { $h = [M]::GetForegroundWindow(); $p = 0; [M]::GetWindowThreadProcessId($h, [ref]$p) | Out-Null; "  front: $h $((Get-Process -Id $p -ErrorAction SilentlyContinue).Name) hung=$([M]::IsHungAppWindow($h))" }
function Open2 { [bool](All | Where-Object { $_.Current.Name -match '^(plainapp|hangapp|ghostapp|askapp|Takes the most memory)$' }) }
function Panel { if (-not (All | Where-Object { $_.Current.Name -eq 'Takes the most memory' -or $_.Current.Name -match '^(plainapp|hangapp|ghostapp|askapp)$' })) { Left (Named '^Memory,'); [M]::SetCursorPos(900, 300) | Out-Null; Start-Sleep 4 } }
$bad = 0
function Check($ok, $what) { if ($ok) { "PASS $what" } else { "FAIL $what"; $script:bad++ } }
function Start2($n, $how, $mb) { Start-Process "$PWD\apps\$n.exe" @($how, $mb, "$n-window") -PassThru }
try {
  # Does a panel stay open while a program that hangs is in front?
  $f = Start2 hangapp hang 1600; Start-Sleep 12
  foreach ($t in 1..3) { Fore; Left (Named '^Memory,'); Start-Sleep -Milliseconds 700; Fore; Shot "focus-$t-early"; Start-Sleep 3; Fore; "  try ${t}: panel open=$(Open2)"; Shot "focus-$t-late" }
  $f.Kill(); Start-Sleep 2
  if (Open2) { Left (Named '^Memory,'); Start-Sleep 2 }
  # And with another program in front?
  $f = Start2 hangapp hang 1600; Start-Sleep 12; $o = Start2 askapp plain 100; Start-Sleep 3
  foreach ($t in 1..2) { Fore; Left (Named '^Memory,'); Start-Sleep 4; Fore; "  behind, try ${t}: panel open=$(Open2)"; Shot "behind-$t"; if (Open2) { break } }
  $f.Kill(); $o.Kill(); Start-Sleep 2
  if (Open2) { Left (Named '^Memory,'); Start-Sleep 2 }
  if ($Only -eq 'all') {
  'names:'; All | ForEach-Object { "  [$($_.Current.Name)] $($_.Current.BoundingRectangle)" }
  $plain = Start2 plainapp plain 1500; $node = Start2 nodeapp none 1400; $ask = Start2 askapp ask 1300; Start-Sleep 4
  Panel; Shot panel
  'panel:'; All | ForEach-Object { "  [$($_.Current.Name)]" }
  Check (-not (All | Where-Object { $_.Current.Name -match 'nodeapp' })) 'a program without a window has no place to click'
  $row = Named '^plainapp$'; Check ($null -ne $row) 'a program with windows has one'
  if ($row) { $q = $row.Current.BoundingRectangle; [M]::SetCursorPos([int]($q.X + 60), [int]($q.Y + 12)) | Out-Null; Start-Sleep 1; Shot hover }
  Left $row; Start-Sleep 2; $plain.Refresh(); Check (-not $plain.HasExited) 'the left button does nothing'
  Middle (Named '^plainapp$'); $null = $plain.WaitForExit(8000); Check $plain.HasExited 'the middle button closes both windows'
  Middle (Named '^askapp$'); Start-Sleep 7; $ask.Refresh(); Check (-not $ask.HasExited) 'one that asks to save is left alone'
  Check (-not (All | Where-Object { $_.Current.Name -match 'End task' })) '... and there is no talk of ending it'; Shot ask
  $ask.Kill()
  $hang = Start2 hangapp hang 1600; Start-Sleep 12; $other = Start2 plainapp plain 100; Start-Sleep 3
  [M]::Dump('hangapp'); Panel
  Middle (Named '^hangapp$'); Start-Sleep 2; Shot hung; $hang.Refresh(); Check (-not $hang.HasExited) 'one that hangs is not ended by the click'
  $end = Named 'End task'; Check ($null -ne $end) '... but there is a question'
  if ($end) { Left (Named 'Cancel'); Start-Sleep 1; $hang.Refresh(); Check (-not $hang.HasExited) 'Cancel leaves it'
    Panel; Middle (Named '^hangapp$'); Start-Sleep 2; Left (Named 'End task'); $null = $hang.WaitForExit(5000); Check $hang.HasExited 'End task ends it' }
  if (-not $hang.HasExited) { $hang.Kill() }; $other.Kill(); Start-Sleep 1
  # Somebody clicks into the hanging window, and Windows puts a ghost in its place.
  $ghost = Start2 ghostapp hang 1600; Start-Sleep 4; 1..6 | ForEach-Object { [M]::SetCursorPos(150, 120) | Out-Null; [M]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [M]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 2 }
  [M]::Dump('ghostapp'); Shot ghost; $other = Start2 plainapp plain 100; Start-Sleep 3; Panel; Shot ghost-panel
  $g = Named '^ghostapp$'; Check ($null -ne $g) 'a ghost still has its line'
  if ($g) { Middle $g; Start-Sleep 2; $e = Named 'End task'; Check ($null -ne $e) '... and its question'; Shot ghost-question; if ($e) { Left $e; $null = $ghost.WaitForExit(5000); Check $ghost.HasExited 'and it ends' } }
  if (-not $ghost.HasExited) { $ghost.Kill() }; $other.Kill()
  }
  $sm.Refresh(); Check (-not $sm.HasExited) 'smooth is still there'
} finally { Shot end; Start-Process $Exe '--quit' -Wait; Get-Process plainapp, hangapp, ghostapp, askapp, nodeapp -ErrorAction SilentlyContinue | Stop-Process -Force; if (Test-Path "$home2\crash.txt") { Get-Content "$home2\crash.txt" } }
if ($bad) { throw "$bad failed" }
