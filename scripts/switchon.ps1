# WARNING: NOT MASKED. Recordings from this script can contain what you type. Only tap Shift while it runs,
# and run analysis/clean.py before sharing them.
# Records the receiver's whole readable memory (B5 05) over and over, with timestamps, to catch the switch-on moment.
# NOT masked: only tap Shift while it runs. Sends no other command. -NoSave only measures speed.
param([Parameter(Mandatory=$true)][string]$Label, [int]$Seconds = 60, [switch]$NoSave)
Add-Type -TypeDefinition @"
using System; using System.IO; using System.Threading; using System.Collections.Generic; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class HidRec {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool WriteFile(SafeFileHandle h,byte[] b,int n,out int w,IntPtr o);
  static readonly object G = new object();
  static byte[] mem = new byte[256]; static int seen = 0; static bool done = false;
  static List<string> rows = new List<string>();
  static string Now() { return DateTime.Now.ToString("HH:mm:ss.fff"); }
  public static string Run(string path, int seconds, string file) {
    SafeFileHandle r = CreateFile(path, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    SafeFileHandle w = CreateFile(path, 0x40000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (r.IsInvalid || w.IsInvalid) return "ERROR cannot open channel";
    int other = 0, dumps = 0, partial = 0;
    Thread t = new Thread(delegate() {
      try { FileStream fs = new FileStream(r, FileAccess.Read, 8, false); byte[] b = new byte[8];
        while (true) { int n = fs.Read(b, 0, 8); if (n <= 0) break;
          lock (G) {
            if (n == 8 && b[1] == 5 && b[3] == 4 && b[2] <= 252) { Array.Copy(b, 4, mem, b[2], 4); seen++; if (b[2] == 0xFC) done = true; }
            else { other++; rows.Add(Now() + ",unasked," + BitConverter.ToString(b, 0, n)); }
          } }
      } catch { } });
    t.IsBackground = true; t.Start(); Thread.Sleep(200);
    int start = Environment.TickCount;
    while (Environment.TickCount - start < seconds * 1000) {
      lock (G) { seen = 0; done = false; }
      int n; WriteFile(w, new byte[] { 0xB5, 5, 0, 0, 0, 0, 0, 0 }, 8, out n, IntPtr.Zero);
      int s = Environment.TickCount; while (Environment.TickCount - s < 1000) { lock (G) if (done) break; Thread.Sleep(2); }
      lock (G) { if (seen == 64) dumps++; else partial++; rows.Add(Now() + "," + (seen == 64 ? "dump" : "partial") + "," + BitConverter.ToString(mem)); }
    }
    lock (G) { if (file != null) File.WriteAllLines(file, rows.ToArray()); }
    return "complete dumps: " + dumps + ", partial: " + partial + ", unasked messages: " + other + (file != null ? ", saved " + file : ", nothing saved");
  }
}
"@
$d = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'HID\VID_1EA7&PID_0169&MI_02&COL01\*' } | Select-Object -First 1
if (-not $d) { 'receiver not found'; [Environment]::Exit(1) }
$path = '\\?\' + ($d.InstanceId -replace '\\', '#') + '#{4d1e55b2-f16f-11cf-88cb-001111000030}'
$file = if ($NoSave) { [NullString]::Value } else { Join-Path (Join-Path $PSScriptRoot '..\data') ("switchon-{0}-{1:HHmmss}.csv" -f ($Label -replace '[^\w-]', '_'), (Get-Date)) }
"$(Get-Date -Format HH:mm:ss) recording for $Seconds seconds"
[HidRec]::Run($path, $Seconds, $file)
[Environment]::Exit(0)
