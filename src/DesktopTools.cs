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
}

