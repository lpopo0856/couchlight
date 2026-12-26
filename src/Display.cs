// SPDX-License-Identifier: GPL-3.0-or-later
using System;
using System.Runtime.InteropServices;

// Snapshot and restore of the active Windows display topology (CCD API).
// Used only as a safety net when Sunshine disappears while the virtual display is active.
public static class DisplayLayout
{
    const uint QDC_ONLY_ACTIVE_PATHS = 0x2;
    const uint SDC_USE_SUPPLIED_DISPLAY_CONFIG = 0x20;
    const uint SDC_VALIDATE = 0x40;
    const uint SDC_APPLY = 0x80;
    const uint SDC_SAVE_TO_DATABASE = 0x200;
    const uint SDC_ALLOW_CHANGES = 0x400;
    const int PathSize = 72, ModeSize = 64;

    [DllImport("user32.dll")]
    static extern int GetDisplayConfigBufferSizes(uint flags, out uint paths, out uint modes);
    [DllImport("user32.dll")]
    static extern int QueryDisplayConfig(uint flags, ref uint paths, [Out] byte[] pathArray, ref uint modes, [Out] byte[] modeArray, IntPtr topology);
    [DllImport("user32.dll")]
    static extern int SetDisplayConfig(uint paths, byte[] pathArray, uint modes, byte[] modeArray, uint flags);
    [DllImport("user32.dll")]
    static extern int DisplayConfigGetDeviceInfo(ref TargetName request);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode, Pack = 4)] // 420 bytes, as Windows expects
    struct TargetName
    {
        public uint type, size;
        public long adapter;
        public uint id, flags, technology;
        public ushort manufacturer, product;
        public uint connector;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)]
        public string name;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string path;
    }

    public static int Capture(out byte[] paths, out byte[] modes)
    {
        paths = null;
        modes = null;
        uint p, m;
        int r = GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, out p, out m);
        if (r != 0)
            return r;
        var a = new byte[p * PathSize];
        var b = new byte[m * ModeSize];
        r = QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, ref p, a, ref m, b, IntPtr.Zero);
        if (r != 0)
            return r;
        Array.Resize(ref a, (int)p * PathSize);
        Array.Resize(ref b, (int)m * ModeSize);
        paths = a;
        modes = b;
        return 0;
    }

    // apply=false only validates. Returns a Win32 error code, 0 on success.
    public static int Restore(byte[] paths, byte[] modes, bool apply)
    {
        if (paths == null || modes == null || paths.Length == 0 || paths.Length % PathSize != 0 || modes.Length % ModeSize != 0)
            return 87;
        uint flags = SDC_USE_SUPPLIED_DISPLAY_CONFIG | (apply ? SDC_APPLY | SDC_SAVE_TO_DATABASE : SDC_VALIDATE);
        return SetDisplayConfig((uint)(paths.Length / PathSize), paths, (uint)(modes.Length / ModeSize), modes, flags);
    }

    // Turns off only the monitor with this EDID code and leaves the others on. The saved snapshot may be stale; it is only
    // read to find the previous main screen. Returns a Win32 error code: 1168 = not active, 4317 = it is the only screen.
    public static int TurnOff(string code, byte[] savedPaths, byte[] savedModes)
    {
        byte[] paths, modes;
        int r = Capture(out paths, out modes);
        if (r != 0)
            return r;
        int hit = -1;
        for (int i = 0; i < paths.Length / PathSize; i++)
        {
            var t = new TargetName();
            t.type = 2; // DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME
            t.size = (uint)Marshal.SizeOf(typeof(TargetName));
            t.adapter = BitConverter.ToInt64(paths, i * PathSize + 20);
            t.id = BitConverter.ToUInt32(paths, i * PathSize + 28);
            if (DisplayConfigGetDeviceInfo(ref t) == 0 && t.path != null && t.path.IndexOf("#" + code + "#", StringComparison.OrdinalIgnoreCase) >= 0)
                hit = i;
        }
        if (hit < 0)
            return 1168;
        paths = RemovePath(paths, modes, hit, MainTarget(savedPaths, savedModes));
        if (paths.Length == 0)
            return 4317;
        return SetDisplayConfig((uint)(paths.Length / PathSize), paths, (uint)(modes.Length / ModeSize), modes,
            SDC_USE_SUPPLIED_DISPLAY_CONFIG | SDC_APPLY | SDC_SAVE_TO_DATABASE | SDC_ALLOW_CHANGES);
    }

    // Offset of the source mode (desktop position) a path uses, or -1.
    static int SourceMode(byte[] paths, byte[] modes, int path)
    {
        long at = (long)BitConverter.ToUInt32(paths, path * PathSize + 12) * ModeSize;
        return at + ModeSize <= modes.Length && BitConverter.ToUInt32(modes, (int)at) == 1 ? (int)at : -1;
    }

    // Target id of the main screen (the one at 0,0) in a layout, or null.
    public static uint? MainTarget(byte[] paths, byte[] modes)
    {
        if (paths == null || modes == null || paths.Length % PathSize != 0 || modes.Length % ModeSize != 0)
            return null;
        for (int i = 0; i < paths.Length / PathSize; i++)
        {
            int s = SourceMode(paths, modes, i);
            if (s >= 0 && BitConverter.ToInt64(modes, s + 28) == 0)
                return BitConverter.ToUInt32(paths, i * PathSize + 28);
        }
        return null;
    }

    // Returns the paths without one of them. Windows needs a main screen at 0,0, so the desktop positions in modes are
    // shifted to put the preferred target there, or else the remaining screen closest to it.
    public static byte[] RemovePath(byte[] paths, byte[] modes, int index, uint? main)
    {
        var rest = new byte[paths.Length - PathSize];
        Buffer.BlockCopy(paths, 0, rest, 0, index * PathSize);
        Buffer.BlockCopy(paths, (index + 1) * PathSize, rest, index * PathSize, rest.Length - index * PathSize);
        int dx = 0, dy = 0;
        long best = long.MaxValue;
        for (int i = 0; i < rest.Length / PathSize; i++)
        {
            int s = SourceMode(rest, modes, i);
            if (s < 0)
                continue;
            int x = BitConverter.ToInt32(modes, s + 28), y = BitConverter.ToInt32(modes, s + 32);
            long distance = main == BitConverter.ToUInt32(rest, i * PathSize + 28) ? -1 : Math.Abs((long)x) + Math.Abs((long)y);
            if (distance < best)
            {
                best = distance;
                dx = x;
                dy = y;
            }
        }
        for (int m = 0; m < modes.Length; m += ModeSize)
        {
            if (BitConverter.ToUInt32(modes, m) != 1)
                continue;
            BitConverter.GetBytes(BitConverter.ToInt32(modes, m + 28) - dx).CopyTo(modes, m + 28);
            BitConverter.GetBytes(BitConverter.ToInt32(modes, m + 32) - dy).CopyTo(modes, m + 32);
        }
        return rest;
    }
}
