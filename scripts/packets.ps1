# Polls the receiver's memory dump (B5 05) and tallies the radio messages seen at 70-77.
# Key codes are masked as KK in memory, before anything is printed or saved.
param([Parameter(Mandatory=$true)][string]$Label, [int]$Seconds = 30)
Add-Type -TypeDefinition @"
using System; using System.IO; using System.Threading; using System.Collections.Generic; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class HidPkt {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool WriteFile(SafeFileHandle h,byte[] b,int n,out int w,IntPtr o);
  static readonly object G = new object();
  static byte[] mem = new byte[256]; static int seen = 0; static bool done = false;
  public static string[] Run(string path, int seconds) {
    List<string> res = new List<string>();
    SafeFileHandle r = CreateFile(path, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    SafeFileHandle w = CreateFile(path, 0x40000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (r.IsInvalid || w.IsInvalid) { res.Add("ERROR cannot open channel"); return res.ToArray(); }
    Thread t = new Thread(delegate() {
      try { FileStream fs = new FileStream(r, FileAccess.Read, 8, false); byte[] b = new byte[8];
        while (true) { int n = fs.Read(b, 0, 8); if (n <= 0) break;
          if (n == 8 && b[1] == 5 && b[3] == 4 && b[2] <= 252) lock (G) { Array.Copy(b, 4, mem, b[2], 4); seen++; if (b[2] == 0xFC) done = true; } }
      } catch { } });
    t.IsBackground = true; t.Start(); Thread.Sleep(200);
    SortedDictionary<string,int> tally = new SortedDictionary<string,int>(); Dictionary<string,HashSet<byte>> ctr = new Dictionary<string,HashSet<byte>>();
    int start = Environment.TickCount, dumps = 0;
    while (Environment.TickCount - start < seconds * 1000) {
      lock (G) { seen = 0; done = false; }
      int n; WriteFile(w, new byte[] { 0xB5, 5, 0, 0, 0, 0, 0, 0 }, 8, out n, IntPtr.Zero);
      int s = Environment.TickCount; while (Environment.TickCount - s < 1000) { lock (G) if (done) break; Thread.Sleep(3); }
      lock (G) { if (seen != 64) continue; dumps++;
        string k = mem[0x71].ToString("X2");
        for (int i = 0x72; i <= 0x77; i++) k += "-" + ((mem[0x71] == 0x43 || mem[0x71] == 0x1B || mem[i] == 0) ? mem[i].ToString("X2") : "KK");
        int c; tally.TryGetValue(k, out c); tally[k] = c + 1;
        if (!ctr.ContainsKey(k)) ctr[k] = new HashSet<byte>(); ctr[k].Add(mem[0x70]); }
    }
    res.Add("complete dumps: " + dumps);
    foreach (KeyValuePair<string,int> e in tally) res.Add(e.Key + "   seen " + e.Value + "x, different counters: " + ctr[e.Key].Count);
    return res.ToArray();
  }
}
"@
$d = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'HID\VID_1EA7&PID_0169&MI_02&COL01\*' } | Select-Object -First 1
if (-not $d) { 'receiver not found'; [Environment]::Exit(1) }
$path = '\\?\' + ($d.InstanceId -replace '\\', '#') + '#{4d1e55b2-f16f-11cf-88cb-001111000030}'
$rows = [HidPkt]::Run($path, $Seconds)
$rows | Out-File (Join-Path (Join-Path $PSScriptRoot '..\data') ("packets-{0}-{1:HHmmss}.txt" -f ($Label -replace '[^\w-]', '_'), (Get-Date))) -Encoding ascii
$rows
[Environment]::Exit(0)
