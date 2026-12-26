# WARNING: NOT MASKED. Recordings from this script can contain what you type. Only tap Shift while it runs,
# and run analysis/clean.py before sharing them.
# Saves every answer the 1EA7:0169 receiver gives to the commands documented by
# ksanjeev284/acer-popgo-companion (docs/PROTOCOL_MAP.md). Payload is always zeros. Sends nothing else.
param([Parameter(Mandatory=$true)][string]$Label, [int]$Passes = 3)
Add-Type -TypeDefinition @"
using System; using System.IO; using System.Threading; using System.Collections.Generic; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class HidSnap {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool WriteFile(SafeFileHandle h,byte[] b,int n,out int w,IntPtr o);
  static readonly List<string> Got = new List<string>();
  static int last = 0;
  public static string[] Run(string path, int[] cmds, int passes) {
    List<string> res = new List<string>();
    SafeFileHandle r = CreateFile(path, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    SafeFileHandle w = CreateFile(path, 0x40000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (r.IsInvalid || w.IsInvalid) { res.Add("ERROR cannot open channel"); return res.ToArray(); }
    Thread t = new Thread(delegate() {
      try {
        FileStream fs = new FileStream(r, FileAccess.Read, 8, false); byte[] b = new byte[8];
        while (true) { int n = fs.Read(b, 0, 8); if (n <= 0) break; lock (Got) { Got.Add(BitConverter.ToString(b, 0, n)); last = Environment.TickCount; } }
      } catch { }
    });
    t.IsBackground = true; t.Start(); Thread.Sleep(200);
    for (int p = 1; p <= passes; p++) foreach (int c in cmds) {
      lock (Got) { Got.Clear(); }
      int n; bool ok = WriteFile(w, new byte[] { 0xB5, (byte)c, 0, 0, 0, 0, 0, 0 }, 8, out n, IntPtr.Zero);
      int start = Environment.TickCount; last = start;
      while (Environment.TickCount - start < 2500 && Environment.TickCount - last < 350) Thread.Sleep(10);
      lock (Got) {
        if (!ok) res.Add(p + "," + c.ToString("X2") + ",write failed");
        else if (Got.Count == 0) res.Add(p + "," + c.ToString("X2") + ",no answer");
        foreach (string s in Got) res.Add(p + "," + c.ToString("X2") + "," + s);
      }
    }
    return res.ToArray();
  }
}
"@
$d = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'HID\VID_1EA7&PID_0169&MI_02&COL01\*' } | Select-Object -First 1
if (-not $d) { 'receiver not found'; [Environment]::Exit(1) }
$path = '\\?\' + ($d.InstanceId -replace '\\', '#') + '#{4d1e55b2-f16f-11cf-88cb-001111000030}'
$rows = [HidSnap]::Run($path, @(0x01,0x04,0x20,0x23,0x29,0x2A,0x2B,0x02,0x05), $Passes)
$file = Join-Path (Join-Path $PSScriptRoot '..\data') ("snap-{0}-{1:HHmmss}.csv" -f ($Label -replace '[^\w-]', '_'), (Get-Date))
$rows | Out-File $file -Encoding ascii
"saved $file ($($rows.Count) rows)"
[Environment]::Exit(0)
