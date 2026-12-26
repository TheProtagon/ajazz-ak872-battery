# WARNING: B5 2F was removed on 2026-12-26. It changed receiver memory 05@02 (08 to 00) and typing stopped until a replug and battery change.
# Sends B5 21, 22, 24, 25, 26, 27, 28 once each (all zeros after the command), reading memory (B5 05, B5 02) before and after.
# Stops as soon as a normally stable memory value changes or the receiver stops answering.
param([switch]$AcceptRisk)
if (-not $AcceptRisk) {
  'Not run. These are unknown commands. A related one, B5 2F, stopped a keyboard from working until it was reset.'
  'Read docs/protocol.md first. To run it anyway, add -AcceptRisk.'
  exit 1
}
Add-Type -TypeDefinition @"
using System; using System.IO; using System.Threading; using System.Collections.Generic; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class HidGap {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool WriteFile(SafeFileHandle h,byte[] b,int n,out int w,IntPtr o);
  static readonly List<byte[]> Got = new List<byte[]>(); static SafeFileHandle w;
  public static bool Open(string path) {
    SafeFileHandle r = CreateFile(path, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero); w = CreateFile(path, 0x40000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (r.IsInvalid || w.IsInvalid) return false;
    Thread t = new Thread(delegate() { try { FileStream fs = new FileStream(r, FileAccess.Read, 8, false); byte[] b = new byte[8];
      while (true) { int n = fs.Read(b, 0, 8); if (n <= 0) break; if (n == 8) lock (Got) Got.Add((byte[])b.Clone()); } } catch { } });
    t.IsBackground = true; t.Start(); Thread.Sleep(200); return true;
  }
  static byte[][] Ask(byte cmd, int ms) {
    lock (Got) Got.Clear(); int n;
    if (!WriteFile(w, new byte[] { 0xB5, cmd, 0, 0, 0, 0, 0, 0 }, 8, out n, IntPtr.Zero)) return null;
    Thread.Sleep(ms); lock (Got) return Got.ToArray();
  }
  public static string Send(byte cmd, int ms) {
    byte[][] a = Ask(cmd, ms); if (a == null) return "SEND FAILED"; if (a.Length == 0) return "no answer";
    List<string> s = new List<string>(); foreach (byte[] b in a) s.Add(BitConverter.ToString(b)); return string.Join(" | ", s.ToArray());
  }
  public static int[] Dump(byte bank) {
    for (int tries = 0; tries < 3; tries++) { byte[][] a = Ask(bank, 220); if (a == null) return null; int[] m = new int[256]; int c = 0;
      foreach (byte[] b in a) if (b[1] == bank && b[3] == 4 && b[2] <= 252) { for (int i = 0; i < 4; i++) m[b[2] + i] = b[4 + i]; c++; }
      if (c == 64) return m; }
    return null;
  }
}
"@
$d = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'HID\VID_1EA7&PID_0169&MI_02&COL01\*' } | Select-Object -First 1
if (-not $d) { 'receiver not found'; [Environment]::Exit(1) }
if (-not [HidGap]::Open('\\?\' + ($d.InstanceId -replace '\\', '#') + '#{4d1e55b2-f16f-11cf-88cb-001111000030}')) { 'cannot open channel'; [Environment]::Exit(1) }
$log = New-Object Collections.Generic.List[string]
function Say($s) { $log.Add("$(Get-Date -Format HH:mm:ss.fff)  $s"); $log[$log.Count - 1] }
function Finish($code) { $log | Out-File (Join-Path (Join-Path $PSScriptRoot '..\data') ("gap-commands-{0:HHmmss}.txt" -f (Get-Date))) -Encoding ascii; [Environment]::Exit($code) }
# Addresses already seen changing by themselves in earlier recordings (radio buffer, timers, working memory)
$moves = @(0x01,0x15,0x1B,0x1D,0x28,0x2A,0x2B,0x43,0x65,0x9C,0xDB) + (0x70..0x7A) + (0xE0..0xFF)
$base5 = [HidGap]::Dump(5); $base2 = [HidGap]::Dump(2)
if ($null -eq $base5 -or $null -eq $base2) { Say 'could not read a baseline, nothing sent'; Finish 1 }
foreach ($i in 1..4) { $x = [HidGap]::Dump(5); if ($null -eq $x) { Say 'baseline read failed, nothing sent'; Finish 1 }; foreach ($a in 0..255) { if ($x[$a] -ne $base5[$a] -and $a -notin $moves) { $moves += $a } } }
$known = @{}; foreach ($c in 0x20,0x23,0x29,0x2A,0x2B) { $known[$c] = [HidGap]::Send($c, 150) }
Say ("baseline ok: watching {0} stable addresses in bank 05 and 256 in bank 02" -f (256 - @($moves | Where-Object { $_ -le 255 } | Select-Object -Unique).Count))
foreach ($c in 0x21,0x22,0x24,0x25,0x26,0x27,0x28) {
  $r = [HidGap]::Send($c, 400); Say ("B5 {0:X2}  ->  {1}" -f $c, $r)
  $m5 = [HidGap]::Dump(5); $m2 = [HidGap]::Dump(2)
  if ($null -eq $m5 -or $null -eq $m2) { Say '  STOP: receiver no longer answers memory reads'; Finish 2 }
  $diff = @(0..255 | Where-Object { $_ -notin $moves -and $m5[$_] -ne $base5[$_] } | ForEach-Object { "05@{0:X2} {1:X2}->{2:X2}" -f $_, $base5[$_], $m5[$_] }) + @(0..255 | Where-Object { $m2[$_] -ne $base2[$_] } | ForEach-Object { "02@{0:X2} {1:X2}->{2:X2}" -f $_, $base2[$_], $m2[$_] })
  if ($diff.Count) { Say ("  STOP: stable memory changed: " + ($diff -join ', ')); Finish 3 } else { Say '  memory unchanged' }
}
foreach ($c in 0x20,0x23,0x29,0x2A,0x2B) { $now = [HidGap]::Send($c, 150); Say ("check B5 {0:X2}: {1}  {2}" -f $c, $now, $(if ($now -eq $known[$c]) { 'same as before' } else { "was $($known[$c])" })) }
Finish 0
