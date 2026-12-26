# WARNING: NOT MASKED. Recordings from this script can contain what you type. Only tap Shift while it runs,
# and run analysis/clean.py before sharing them.
# Fast recorder for the receiver's radio buffer. The ONLY command it can send is B5 05 70 08 00 00 00 00 (a read).
# NOT masked when saving: only tap Shift while it runs. -NoSave prints counts only, no contents.
param([Parameter(Mandatory=$true)][string]$Label, [int]$Seconds = 60, [switch]$NoSave)
Add-Type -TypeDefinition @"
using System; using System.IO; using System.Threading; using System.Diagnostics; using System.Collections.Generic; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class HidFast {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool WriteFile(SafeFileHandle h,byte[] b,int n,out int w,IntPtr o);
  static readonly byte[] ASK = new byte[] { 0xB5, 0x05, 0x70, 0x08, 0, 0, 0, 0 };
  static readonly object G = new object(); static readonly AutoResetEvent Ready = new AutoResetEvent(false);
  static readonly byte[] buf = new byte[8]; static int got = 0; static int unasked = 0;
  static readonly SortedDictionary<string,int> frames = new SortedDictionary<string,int>();
  static readonly List<string> rows = new List<string>(); static readonly Stopwatch sw = new Stopwatch();
  static string T() { return sw.Elapsed.TotalSeconds.ToString("0.0000", System.Globalization.CultureInfo.InvariantCulture); }
  public static string Run(string path, int seconds, string file) {
    SafeFileHandle r = CreateFile(path, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    SafeFileHandle w = CreateFile(path, 0x40000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (r.IsInvalid || w.IsInvalid) return "ERROR cannot open channel";
    sw.Start();
    Thread t = new Thread(delegate() {
      try { FileStream fs = new FileStream(r, FileAccess.Read, 8, false); byte[] b = new byte[8];
        while (true) { int n = fs.Read(b, 0, 8); if (n <= 0) break;
          lock (G) {
            if (n == 8 && b[1] == 5) {
              string k = "address " + b[2].ToString("X2") + " length " + b[3]; int c; frames.TryGetValue(k, out c); frames[k] = c + 1;
              if (b[2] == 0x70 || b[2] == 0x74) { Array.Copy(b, 4, buf, b[2] - 0x70, 4); got |= b[2] == 0x70 ? 1 : 2; if (got == 3) Ready.Set(); }
            } else { unasked++; rows.Add(T() + ",unasked," + BitConverter.ToString(b, 0, n)); }
          } }
      } catch { } });
    t.IsBackground = true; t.Priority = ThreadPriority.AboveNormal; t.Start(); Thread.Sleep(200);
    int reads = 0, timeouts = 0, fails = 0; double start = sw.Elapsed.TotalSeconds, last = start, worst = 0;
    while (sw.Elapsed.TotalSeconds - start < seconds) {
      lock (G) { got = 0; } Ready.Reset();
      int n; if (!WriteFile(w, ASK, 8, out n, IntPtr.Zero)) { fails++; if (fails > 20) break; Thread.Sleep(5); continue; }
      if (!Ready.WaitOne(100)) { timeouts++; continue; }
      lock (G) { rows.Add(T() + ",read," + BitConverter.ToString(buf)); }
      reads++; double now = sw.Elapsed.TotalSeconds; if (now - last > worst) worst = now - last; last = now;
    }
    double span = sw.Elapsed.TotalSeconds - start; Thread.Sleep(150);
    lock (G) {
      if (file != null) File.WriteAllLines(file, rows.ToArray());
      string s = "reads: " + reads + " (" + (reads / span).ToString("0") + " per second, longest gap " + (worst * 1000).ToString("0") + " ms), timeouts: " + timeouts + ", failed sends: " + fails + ", unasked: " + unasked;
      int shown = 0; foreach (KeyValuePair<string,int> e in frames) if (shown++ < 12) s += "\r\n  " + e.Key + ": " + e.Value;
      return s + "\r\n  different addresses answered: " + frames.Count + (file != null ? "\r\nsaved " + file : "\r\nnothing saved");
    }
  }
}
"@
$d = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'HID\VID_1EA7&PID_0169&MI_02&COL01\*' } | Select-Object -First 1
if (-not $d) { 'receiver not found'; [Environment]::Exit(1) }
$path = '\\?\' + ($d.InstanceId -replace '\\', '#') + '#{4d1e55b2-f16f-11cf-88cb-001111000030}'
$file = if ($NoSave) { [NullString]::Value } else { Join-Path (Join-Path $PSScriptRoot '..\data') ("fast-{0}-{1:HHmmss}.csv" -f ($Label -replace '[^\w-]', '_'), (Get-Date)) }
"$(Get-Date -Format HH:mm:ss) recording for $Seconds seconds"
[HidFast]::Run($path, $Seconds, $file)
[Environment]::Exit(0)
