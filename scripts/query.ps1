# Asks the 1EA7:0169 receiver for its status: B5 01 00.. -> B5 01 01 <percent> ..
# Protocol from battery-hub (hs6209.js) and ksanjeev284/acer-popgo-companion. Sends no other command.
Add-Type -TypeDefinition @"
using System; using System.IO; using System.Threading; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class HidAsk {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool WriteFile(SafeFileHandle h,byte[] b,int n,out int w,IntPtr o);
  [DllImport("hid.dll",SetLastError=true)]
  static extern bool HidD_SetOutputReport(SafeFileHandle h,byte[] b,int n);
  static void Say(string s) { Console.WriteLine(DateTime.Now.ToString("HH:mm:ss.fff") + "  " + s); Console.Out.Flush(); }
  public static int Run(string path) {
    SafeFileHandle r = CreateFile(path, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    SafeFileHandle w = CreateFile(path, 0x40000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
    if (r.IsInvalid || w.IsInvalid) { Say("cannot open channel"); return 1; }
    Thread t = new Thread(delegate() {
      try {
        FileStream fs = new FileStream(r, FileAccess.Read, 8, false);
        byte[] b = new byte[8];
        while (true) {
          int n = fs.Read(b, 0, 8); if (n <= 0) break;
          string note = "";
          if (b[1] == 1) note = "   <-- STATUS ANSWER, level byte = " + (b[3] & 0x7f);
          Say("got   " + BitConverter.ToString(b, 0, n) + note);
        }
      } catch (Exception e) { Say("read stopped: " + e.Message); }
    });
    t.IsBackground = true; t.Start(); Thread.Sleep(300);
    byte[] q = new byte[] { 0xB5, 1, 0, 0, 0, 0, 0, 0 };
    for (int i = 0; i < 3; i++) {
      int n; bool ok = WriteFile(w, q, 8, out n, IntPtr.Zero); int e = Marshal.GetLastWin32Error();
      Say("asked (write)   ok=" + ok + (ok ? "" : " error " + e)); Thread.Sleep(700);
    }
    for (int i = 0; i < 3; i++) {
      bool ok = HidD_SetOutputReport(w, q, 8); int e = Marshal.GetLastWin32Error();
      Say("asked (control) ok=" + ok + (ok ? "" : " error " + e)); Thread.Sleep(1000);
    }
    return 0;
  }
}
"@
$d = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'HID\VID_1EA7&PID_0169&MI_02&COL01\*' } | Select-Object -First 1
if (-not $d) { 'receiver not found'; [Environment]::Exit(1) }
$path = '\\?\' + ($d.InstanceId -replace '\\', '#') + '#{4d1e55b2-f16f-11cf-88cb-001111000030}'
[Environment]::Exit([HidAsk]::Run($path))
