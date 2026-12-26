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
