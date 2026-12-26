# Sends only: B5 01 00 (plain status, as before), B5 01 01 and B5 01 02. Rest of each command is zeros.
Add-Type -TypeDefinition @"
using System; using System.IO; using System.Threading; using System.Collections.Generic; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class HidDev {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool WriteFile(SafeFileHandle h,byte[] b,int n,out int w,IntPtr o);
  static readonly List<string> Got = new List<string>();
  public static string[] Run(string path) {
    List<string> res = new List<string>();
    SafeFileHandle r = CreateFile(path, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    SafeFileHandle w = CreateFile(path, 0x40000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (r.IsInvalid || w.IsInvalid) { res.Add("ERROR cannot open channel"); return res.ToArray(); }
    Thread t = new Thread(delegate() { try { FileStream fs = new FileStream(r, FileAccess.Read, 8, false); byte[] b = new byte[8];
      while (true) { int n = fs.Read(b, 0, 8); if (n <= 0) break; lock (Got) Got.Add(BitConverter.ToString(b, 0, n)); } } catch { } });
    t.IsBackground = true; t.Start(); Thread.Sleep(200);
    for (int round = 1; round <= 5; round++) for (byte v = 0; v <= 2; v++) {
      lock (Got) Got.Clear();
      int n; bool ok = WriteFile(w, new byte[] { 0xB5, 1, v, 0, 0, 0, 0, 0 }, 8, out n, IntPtr.Zero); Thread.Sleep(400);
      lock (Got) res.Add(DateTime.Now.ToString("HH:mm:ss.fff") + "," + round + ",B5-01-0" + v + "," + (ok ? "sent" : "SEND FAILED") + "," + (Got.Count == 0 ? "no answer" : string.Join(" | ", Got.ToArray())));
    }
    return res.ToArray();
  }
}
"@
$d = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'HID\VID_1EA7&PID_0169&MI_02&COL01\*' } | Select-Object -First 1
if (-not $d) { 'receiver not found'; [Environment]::Exit(1) }
$rows = [HidDev]::Run('\\?\' + ($d.InstanceId -replace '\\', '#') + '#{4d1e55b2-f16f-11cf-88cb-001111000030}')
$rows | Out-File (Join-Path (Join-Path $PSScriptRoot '..\data') ("status-variants-{0:HHmmss}.csv" -f (Get-Date))) -Encoding ascii
$rows
[Environment]::Exit(0)
