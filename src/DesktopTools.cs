// SPDX-License-Identifier: MIT
using System;
using System.Runtime.InteropServices;

[ComImport, Guid("f8679f50-850a-41cf-9c72-430f290290c8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
// Preserve COM slot order. Unused methods are placeholders and must never be invoked.
interface Policy
{
    void Reserved_a();
    void Reserved_b();
    void Reserved_c();
    void Reserved_d();
    void Reserved_e();
    void Reserved_f();
    void Reserved_g();
    void Reserved_h();
    void Reserved_i();
    void Reserved_j();
    void SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string id, int role);
}

public static class DesktopTools
{
    public static void Default(string id, int role)
    {
        var obj = (Policy)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("870af99c-171d-4f9e-af0d-e63df40c2bc9")));
        try
        {
            obj.SetDefaultEndpoint(id, role);
        }
        finally
        {
            Marshal.ReleaseComObject(obj);
        }
    }

    [DllImport("user32.dll")]
    public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")]
    public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")]
    public static extern bool SetWindowPos(IntPtr h, IntPtr z, int x, int y, int w, int height, int flags);
    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr h, out Rect r);
    public struct Rect
    {
        public int l, t, r, b;
    }
}

public static class MonitorMap
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct Dev
    {
        public int size;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string name;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string label;
        public int flag;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string id;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string key;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplayDevices(string s, int i, ref Dev d, int flags);
    public static string Info(string name)
    {
        var d = new Dev();
        d.size = Marshal.SizeOf(typeof(Dev));
        return EnumDisplayDevices(name, 0, ref d, 1) ? d.id : "";
    }
}

public static class VScreen
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct Info
    {
        public int size;
        public DesktopTools.Rect area, work;
        public uint flags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string name;
    }

    delegate bool Callback(IntPtr m, IntPtr dc, IntPtr rect, IntPtr data);
    [DllImport("user32.dll")]
    static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr rect, Callback cb, IntPtr data);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool GetMonitorInfo(IntPtr m, ref Info i);
    public static Info[] List()
    {
        var result = new System.Collections.Generic.List<Info>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate (IntPtr m, IntPtr dc, IntPtr rect, IntPtr data)
        {
            Info i = new Info();
            i.size = Marshal.SizeOf(typeof(Info));
            if (GetMonitorInfo(m, ref i))
            {
                result.Add(i);
            }

            return true;
        }, IntPtr.Zero);
        return result.ToArray();
    }
}

public static class FocusCheck
{
    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")]
    public static extern bool ShowWindowAsync(IntPtr h, int cmd);

    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    public static uint ForegroundProcessId() { uint pid; GetWindowThreadProcessId(GetForegroundWindow(), out pid); return pid; }
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint from, uint to, bool attach);
    [DllImport("user32.dll")] static extern uint SendInput(uint count, Input[] inputs, int size);

    [StructLayout(LayoutKind.Sequential)]
    struct Input { public uint type; public MouseInput mi; }
    [StructLayout(LayoutKind.Sequential)]
    struct MouseInput { public int dx, dy; public uint data, flags, time; public IntPtr extra; }

    // Windows only lets the process that received the last input take the foreground.
    // A background watcher first injects a zero-distance mouse move (no visible effect), then,
    // if that is not enough, joins the foreground thread's input queue for the switch.
    public static bool Force(IntPtr h)
    {
        if (GetForegroundWindow() == h) return true;
        var move = new Input[] { new Input { type = 0, mi = new MouseInput { flags = 0x0001 } } };
        SendInput(1, move, Marshal.SizeOf(typeof(Input)));
        if (SetForegroundWindow(h) && GetForegroundWindow() == h) return true;
        uint self = GetCurrentThreadId();
        uint fg = GetWindowThreadProcessId(GetForegroundWindow(), IntPtr.Zero);
        bool joined = fg != 0 && fg != self && AttachThreadInput(self, fg, true);
        try { BringWindowToTop(h); SetForegroundWindow(h); }
        finally { if (joined) AttachThreadInput(self, fg, false); }
        return GetForegroundWindow() == h;
    }
}

