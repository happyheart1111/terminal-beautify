// conhost-acrylic —— 老式 conhost (cmd / Windows PowerShell 5.1) 亚克力窗口后台守卫
//
// 用途: 仅让控制台窗口"背景"半透明 + 高斯模糊 (DWM 亚克力), 文字与边框保持完全不透明。
// 实现: 利用 SetWindowCompositionAttribute (attr 19) + ACCENT_POLICY{ AccentState=4, AccentFlags=0 }
//       (AccentFlags=0 → 不绘制亚克力灰色描边)。
//
// 用法:
//   conhost-acrylic.exe [-pid N] [-state N] [-tint AABBGGRR] [-watch] [-log path]
//     -pid N   : 附加到指定进程的控制台 (默认: 附加自身继承的控制台)
//     -state N : 0=关闭, 3=模糊(无 tint), 4=亚克力模糊+tint (默认 4)
//     -tint    : GradientColor (AABBGGRR), 默认 0xA0282834 = 63% 不透明 One Dark 底色
//     -watch   : 后台守卫模式:
//                · 先应用初始模糊;
//                · 用 WinEventHook(EVENT_SYSTEM_MOVESIZESTART/END) 检测拖动——
//                  拖动开始瞬间关闭模糊(鼠标光标实时跟随窗口, 不卡顿), 结束瞬间恢复;
//                · 拖动中(_inDrag)即使停顿也绝不复用模糊, 避免闪烁;
//                · ~100ms 轮询作兜底(程序化移动 SetWindowPos 不触发 hook, 或 hook 失败);
//                · 控制台窗口关闭后自动退出;
//                · FreeConsole 脱离控制台, 不影响 exit 命令。
//   -log path : 追加诊断日志(仅调试用, 正常使用不要带)。
//
// 编译(不需要 VS, 机器上装了 .NET Framework 即可):
//   Add-Type -TypeDefinition (Get-Content .\src\conhost-acrylic.cs -Raw) `
//            -OutputAssembly "$env:USERPROFILE\conhost-acrylic.exe" -OutputType ConsoleApplication

using System;
using System.Runtime.InteropServices;
using System.Globalization;

public static class AcrylicProg
{
    [DllImport("kernel32.dll")] static extern bool FreeConsole();
    [DllImport("kernel32.dll")] static extern bool AttachConsole(uint dwProcessId);
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] static extern int SetWindowCompositionAttribute(IntPtr hwnd, ref WCA_DATA data);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint eventMin, uint eventMax, IntPtr hmodWinEventProc, WinEventDelegate pfn, uint idProcess, uint idThread, uint dwFlags);
    [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr hWinEventHook);
    [DllImport("user32.dll")] static extern bool GetMessage(out MSG lpMsg, IntPtr hWnd, uint wMsgFilterMin, uint wMsgFilterMax);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG lpMsg);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessage(ref MSG lpMsg);
    [DllImport("user32.dll")] static extern IntPtr SetTimer(IntPtr hWnd, IntPtr nIDEvent, uint uElapse, IntPtr lpTimerFunc);
    [DllImport("user32.dll")] static extern bool KillTimer(IntPtr hWnd, IntPtr uIDEvent);

    [StructLayout(LayoutKind.Sequential)] struct ACCENT_POLICY { public int AccentState; public int AccentFlags; public int GradientColor; public int AnimationId; }
    [StructLayout(LayoutKind.Sequential)] struct WCA_DATA { public int Attribute; public IntPtr Data; public int SizeOfData; }
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam; public IntPtr lParam; public uint time; public int ptX; public int ptY; }
    delegate void WinEventDelegate(IntPtr hWinEventHook, uint eventType, IntPtr hwnd, int idObject, int idChild, uint dwEventThread, uint dwmsEventTime);

    const uint EVENT_SYSTEM_MOVESIZESTART = 0x000A;
    const uint EVENT_SYSTEM_MOVESIZEEND   = 0x000B;
    const uint WINEVENT_OUTOFCONTEXT      = 0x0000;

    static IntPtr _h;
    static int _state = 4;
    static uint _tint = 0xA0282834u;
    static WinEventDelegate _hookCb;
    static IntPtr _hook;
    static bool _blurOn = true;
    static bool _inDrag = false;      // 拖动模态中: 禁止 poll 提前恢复模糊
    static RECT _last;
    static int _stable = 0;
    static string _logPath;

    static void Log(string msg)
    {
        if (_logPath == null) return;
        try { System.IO.File.AppendAllText(_logPath, DateTime.Now.ToString("HH:mm:ss.fff") + "  " + msg + Environment.NewLine); } catch { }
    }

    static void Apply(IntPtr h, int state, uint tint)
    {
        // AccentFlags=0: 不绘制亚克力描边(去掉窗口周围的灰色边框)
        ACCENT_POLICY ap = new ACCENT_POLICY { AccentState = state, AccentFlags = 0, GradientColor = unchecked((int)tint), AnimationId = 0 };
        int sz = Marshal.SizeOf(ap);
        IntPtr pbuf = Marshal.AllocHGlobal(sz);
        Marshal.StructureToPtr(ap, pbuf, false);
        WCA_DATA d = new WCA_DATA { Attribute = 19, Data = pbuf, SizeOfData = sz };
        try { SetWindowCompositionAttribute(h, ref d); } finally { Marshal.FreeHGlobal(pbuf); }
    }

    static void OnWinEvent(IntPtr hook, uint evt, IntPtr hwnd, int idObj, int idChild, uint thread, uint time)
    {
        if (hwnd != _h) return;
        if (evt == EVENT_SYSTEM_MOVESIZESTART) { Log("EVENT MOVESIZESTART"); _inDrag = true; BlurOff(); _stable = 0; }
        else if (evt == EVENT_SYSTEM_MOVESIZEEND) { Log("EVENT MOVESIZEEND"); _inDrag = false; BlurOn(); }
    }

    static void BlurOff() { if (!_blurOn) return; Log("BlurOff"); Apply(_h, 0, 0); _blurOn = false; }
    static void BlurOn()  { if (_blurOn) return;  Log("BlurOn"); Apply(_h, _state, _tint); _blurOn = true; _stable = 0; }

    static void PollTick()
    {
        if (!IsWindow(_h)) return;
        RECT cur;
        if (!GetWindowRect(_h, out cur)) return;
        bool moved = (cur.Left != _last.Left || cur.Top != _last.Top || cur.Right != _last.Right || cur.Bottom != _last.Bottom);
        if (moved) { _stable = 0; BlurOff(); }
        else if (!_blurOn && !_inDrag)          // 拖动模态中绝不恢复, 等 MOVESIZEEND
        {
            if (++_stable >= 4) BlurOn();       // 停稳 ~400ms → 兜底恢复
        }
        _last = cur;
    }

    public static void Main(string[] args)
    {
        uint pid = 0;
        bool watch = false;
        for (int i = 0; i < args.Length; i++)
        {
            if (args[i] == "-pid" && i + 1 < args.Length) { uint.TryParse(args[++i], out pid); }
            else if (args[i] == "-state" && i + 1 < args.Length) { int.TryParse(args[++i], out _state); }
            else if (args[i] == "-tint" && i + 1 < args.Length) { uint.TryParse(args[++i], NumberStyles.HexNumber, null, out _tint); }
            else if (args[i] == "-watch") { watch = true; }
            else if (args[i] == "-log" && i + 1 < args.Length) { _logPath = args[++i]; }
        }
        if (pid > 0) { FreeConsole(); AttachConsole(pid); }
        _h = GetConsoleWindow();
        if (_h == IntPtr.Zero) return;
        Log("started hwnd=" + _h.ToInt64() + " watch=" + watch + " state=" + _state);

        if (!watch) { Apply(_h, _state, _tint); Log("applied state=" + _state); return; }

        Apply(_h, _state, _tint);
        Log("initial blur on");
        FreeConsole();
        if (!GetWindowRect(_h, out _last)) return;

        _hookCb = new WinEventDelegate(OnWinEvent);
        _hook = SetWinEventHook(EVENT_SYSTEM_MOVESIZESTART, EVENT_SYSTEM_MOVESIZEEND, IntPtr.Zero, _hookCb, 0, 0, WINEVENT_OUTOFCONTEXT);
        Log("hook=" + (_hook == IntPtr.Zero ? "FAILED" : "OK 0x" + _hook.ToInt64().ToString("X")));

        if (_hook != IntPtr.Zero)
        {
            SetTimer(IntPtr.Zero, new IntPtr(1), 100, IntPtr.Zero);
            MSG msg;
            while (GetMessage(out msg, IntPtr.Zero, 0, 0))
            {
                PollTick();
                if (!IsWindow(_h)) { Log("window closed, exiting"); break; }
                TranslateMessage(ref msg);
                DispatchMessage(ref msg);
            }
            KillTimer(IntPtr.Zero, new IntPtr(1));
            UnhookWinEvent(_hook);
            _hook = IntPtr.Zero;
            Log("exiting");
        }
        else
        {
            Log("fallback to poll-only");
            while (IsWindow(_h)) { PollTick(); System.Threading.Thread.Sleep(80); }
        }
    }
}