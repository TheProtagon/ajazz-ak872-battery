# Note: this logs volume, media and system keys, but not normal typing.
# Read-only listener for the 1EA7:0169 receiver. Never sends anything to it.
# Skips the keyboard and mouse collections, so no keystrokes are logged.
param([int]$Seconds = 300)
Add-Type -TypeDefinition @"
using System; using System.IO; using System.Threading; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class HidListen {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
  static readonly object Gate = new object();
  static string logPath;
  public static int Count = 0;
  public static void Log(string s) {
    string line = DateTime.Now.ToString("HH:mm:ss.fff") + "  " + s;
    lock (Gate) { Console.WriteLine(line); Console.Out.Flush(); File.AppendAllText(logPath, line + Environment.NewLine); }
  }
  public static void Init(string p) { logPath = p; }
  public static bool Start(string name, string path, int len) {
    SafeFileHandle h = CreateFile(path, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (h.IsInvalid) { Log("CANNOT OPEN " + name + " error " + Marshal.GetLastWin32Error()); return false; }
    Log("listening on " + name);
    Thread t = new Thread(delegate() {
      try {
        FileStream fs = new FileStream(h, FileAccess.Read, len, false);
        byte[] b = new byte[len];
        while (true) {
          int n = fs.Read(b, 0, len);
          if (n <= 0) break;
          Interlocked.Increment(ref Count);
          Log(name + "  " + BitConverter.ToString(b, 0, n));
        }
        Log(name + " closed");
      } catch (Exception e) { Log(name + " stopped: " + e.Message); }
    });
    t.IsBackground = true; t.Start();
    return true;
  }
}
"@
$log = Join-Path (Join-Path $PSScriptRoot '..\data') ("capture-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
[HidListen]::Init($log)
$channels = @(
  @('MI_02&COL01', 'vendor-B5', 8),
  @('MI_01&COL02', 'media',     3),
  @('MI_01&COL03', 'system',    2),
  @('MI_01&COL04', 'extra-04',  2)
)
$opened = 0
foreach ($c in $channels) {
  $d = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like "HID\VID_1EA7&PID_0169&$($c[0])\*" } | Select-Object -First 1
  if (-not $d) { [HidListen]::Log("NOT FOUND $($c[1])"); continue }
  $path = '\\?\' + ($d.InstanceId -replace '\\', '#') + '#{4d1e55b2-f16f-11cf-88cb-001111000030}'
  if ([HidListen]::Start($c[1], $path, $c[2])) { $opened++ }
}
if ($opened -eq 0) { [HidListen]::Log('No channels opened'); [Environment]::Exit(1) }
Start-Sleep -Seconds $Seconds
[HidListen]::Log("done: $([HidListen]::Count) reports on $opened channels")
[Environment]::Exit(0)
