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
    const int PathSize = 72, ModeSize = 64;

    [DllImport("user32.dll")]
    static extern int GetDisplayConfigBufferSizes(uint flags, out uint paths, out uint modes);
    [DllImport("user32.dll")]
    static extern int QueryDisplayConfig(uint flags, ref uint paths, [Out] byte[] pathArray, ref uint modes, [Out] byte[] modeArray, IntPtr topology);
    [DllImport("user32.dll")]
    static extern int SetDisplayConfig(uint paths, byte[] pathArray, uint modes, byte[] modeArray, uint flags);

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
}
