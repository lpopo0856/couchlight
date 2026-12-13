// SPDX-License-Identifier: MIT
using System;
using System.Runtime.InteropServices;

// Windows 11 internal audio policy ABI. Vtable slots include IInspectable.
public static class Route
{
    [DllImport("combase.dll", CharSet = CharSet.Unicode)]
    static extern int WindowsCreateString(string s, int len, out IntPtr h);
    [DllImport("combase.dll")]
    static extern int WindowsDeleteString(IntPtr h);
    [DllImport("combase.dll")]
    static extern IntPtr WindowsGetStringRawBuffer(IntPtr h, out int n);
    [DllImport("combase.dll")]
    static extern int RoGetActivationFactory(IntPtr h, ref Guid id, out IntPtr p);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate int Getter(IntPtr obj, int pid, int flow, int role, out IntPtr h);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate int Setter(IntPtr obj, int pid, int flow, int role, IntPtr h);
    static IntPtr H(string s)
    {
        if (String.IsNullOrEmpty(s))
            return IntPtr.Zero;
        IntPtr h;
        Marshal.ThrowExceptionForHR(WindowsCreateString(s, s.Length, out h));
        return h;
    }

    static IntPtr Factory()
    {
        IntPtr h = H("Windows.Media.Internal.AudioPolicyConfig"), p;
        try
        {
            var id = new Guid("ab3d4648-e242-459f-b02f-541c70306324");
            Marshal.ThrowExceptionForHR(RoGetActivationFactory(h, ref id, out p));
            return p;
        }
        finally
        {
            WindowsDeleteString(h);
        }
    }

    public static string Get(int pid, int role)
    {
        var p = Factory();
        IntPtr h = IntPtr.Zero;
        try
        {
            var g = (Getter)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(p), 26 * IntPtr.Size), typeof(Getter));
            int hr = g(p, pid, 0, role, out h);
            if (hr == unchecked((int)0x80070490))
                return "";
            Marshal.ThrowExceptionForHR(hr);
            if (h == IntPtr.Zero)
                return "";
            int n;
            IntPtr s = WindowsGetStringRawBuffer(h, out n);
            return Marshal.PtrToStringUni(s, n);
        }
        finally
        {
            WindowsDeleteString(h);
            Marshal.Release(p);
        }
    }

    public static void Set(int pid, int role, string value)
    {
        var p = Factory();
        IntPtr h = H(value);
        try
        {
            var f = (Setter)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(p), 25 * IntPtr.Size), typeof(Setter));
            Marshal.ThrowExceptionForHR(f(p, pid, 0, role, h));
        }
        finally
        {
            WindowsDeleteString(h);
            Marshal.Release(p);
        }
    }
}
