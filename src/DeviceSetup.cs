// SPDX-License-Identifier: GPL-3.0-or-later
// Creates a root-enumerated device and installs its driver, the way "devcon install <inf> <hwid>" does.
// Used for Virtual Display Driver, which ships as a driver package without an installer. Needs administrator rights.
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

public static class DeviceSetup
{
    const int DIF_REGISTERDEVICE = 0x19;
    const int DIF_REMOVE = 0x05;
    const int DICD_GENERATE_ID = 0x1;
    const int SPDRP_HARDWAREID = 0x1;
    const uint INSTALLFLAG_FORCE = 0x1;

    [StructLayout(LayoutKind.Sequential)]
    struct SP_DEVINFO_DATA { public int cbSize; public Guid ClassGuid; public int DevInst; public IntPtr Reserved; }

    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool SetupDiGetINFClass(string infName, out Guid classGuid, StringBuilder className, int size, out int required);
    [DllImport("setupapi.dll", SetLastError = true)]
    static extern IntPtr SetupDiCreateDeviceInfoList(ref Guid classGuid, IntPtr hwnd);
    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool SetupDiCreateDeviceInfo(IntPtr set, string name, ref Guid classGuid, string description, IntPtr hwnd, int flags, ref SP_DEVINFO_DATA data);
    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool SetupDiSetDeviceRegistryProperty(IntPtr set, ref SP_DEVINFO_DATA data, int property, byte[] buffer, int size);
    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiCallClassInstaller(int function, IntPtr set, ref SP_DEVINFO_DATA data);
    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool SetupDiGetDeviceInstanceId(IntPtr set, ref SP_DEVINFO_DATA data, StringBuilder id, int size, out int required);
    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiDestroyDeviceInfoList(IntPtr set);
    [DllImport("newdev.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool UpdateDriverForPlugAndPlayDevices(IntPtr hwnd, string hardwareId, string infPath, uint flags, out bool rebootRequired);

    // Returns the new device's instance ID (for example ROOT\DISPLAY\0001).
    public static string CreateRootDevice(string infPath, string hardwareId, out bool rebootRequired)
    {
        rebootRequired = false;
        Guid classGuid;
        var className = new StringBuilder(256);
        int required;
        if (!SetupDiGetINFClass(infPath, out classGuid, className, className.Capacity, out required)) throw new Win32Exception();
        IntPtr set = SetupDiCreateDeviceInfoList(ref classGuid, IntPtr.Zero);
        if (set == new IntPtr(-1)) throw new Win32Exception();
        try
        {
            var data = new SP_DEVINFO_DATA();
            data.cbSize = Marshal.SizeOf(typeof(SP_DEVINFO_DATA));
            if (!SetupDiCreateDeviceInfo(set, className.ToString(), ref classGuid, null, IntPtr.Zero, DICD_GENERATE_ID, ref data)) throw new Win32Exception();
            byte[] ids = Encoding.Unicode.GetBytes(hardwareId + "\0\0");
            if (!SetupDiSetDeviceRegistryProperty(set, ref data, SPDRP_HARDWAREID, ids, ids.Length)) throw new Win32Exception();
            if (!SetupDiCallClassInstaller(DIF_REGISTERDEVICE, set, ref data)) throw new Win32Exception();
            var id = new StringBuilder(512);
            if (!SetupDiGetDeviceInstanceId(set, ref data, id, id.Capacity, out required)) throw new Win32Exception();
            if (!UpdateDriverForPlugAndPlayDevices(IntPtr.Zero, hardwareId, infPath, INSTALLFLAG_FORCE, out rebootRequired))
            {
                int error = Marshal.GetLastWin32Error();
                SetupDiCallClassInstaller(DIF_REMOVE, set, ref data);   // do not leave a device without a driver
                throw new Win32Exception(error);
            }
            return id.ToString();
        }
        finally { SetupDiDestroyDeviceInfoList(set); }
    }
}
