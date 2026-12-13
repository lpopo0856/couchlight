// SPDX-License-Identifier: MIT
using System;
using System.Runtime.InteropServices;

[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
// Unused COM slots preserve vtable order. Only Get and Id are callable.
interface EnumAudio
{
    void Reserved_a();
    void Get(int flow, int role, out AudioDevice dev);
}

[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface AudioDevice
{
    void Reserved_a();
    void Reserved_b();
    void Id([MarshalAs(UnmanagedType.LPWStr)] out string id);
}

public class LivingRoom
{
    public static string Endpoint(int role)
    {
        var e = (EnumAudio)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")));
        AudioDevice d = null;
        try
        {
            e.Get(0, role, out d);
            string id;
            d.Id(out id);
            return id;
        }
        finally
        {
            if (d != null)
                Marshal.ReleaseComObject(d);
            Marshal.ReleaseComObject(e);
        }
    }
}

