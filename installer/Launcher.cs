// SPDX-License-Identifier: GPL-3.0-or-later
// Couchlight.exe: starts Couchlight.ps1 with the PowerShell 7 that ships next to it, without a console window.
// Built by installer/Build-Msi.ps1 with the C# compiler that comes with Windows (.NET Framework 4.x, C# 5).
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("Couchlight")]
[assembly: AssemblyProduct("Couchlight")]
[assembly: AssemblyDescription("Couchlight launcher")]
[assembly: AssemblyCompany("Couchlight contributors")]
[assembly: AssemblyCopyright("Copyright (C) 2026 Couchlight contributors. GPL-3.0-or-later.")]

static class Launcher
{
    // Windows that stay open: return at once. Anything else (stop, shutdown, resume, status...) is waited for,
    // so the installer can stop Couchlight before it replaces files.
    static readonly string[] Detached = { "ui", "run", "pair", "admin" };

    [STAThread]
    static int Main(string[] args)
    {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "Couchlight.ps1");
        string pwsh = FindPwsh(dir);
        if (pwsh == null || !File.Exists(script))
        {
            MessageBox.Show(
                "Couchlight is missing some of its files. Please reinstall Couchlight.\n\nCouchlight 缺少部分檔案，請重新安裝。",
                "Couchlight", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }

        if (args.Length == 0) args = new[] { "ui" };
        var cmd = new StringBuilder("-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File ");
        cmd.Append(Quote(script));
        foreach (string a in args) cmd.Append(' ').Append(Quote(a));

        var info = new ProcessStartInfo(pwsh, cmd.ToString());
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.WorkingDirectory = dir;
        Process p = Process.Start(info);
        if (Array.IndexOf(Detached, args[0].ToLowerInvariant()) >= 0) return 0;
        p.WaitForExit();
        return p.ExitCode;
    }

    static string FindPwsh(string dir)
    {
        string[] candidates = {
            Path.Combine(dir, @"pwsh\pwsh.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"PowerShell\7\pwsh.exe")
        };
        foreach (string c in candidates) if (File.Exists(c)) return c;
        return null;
    }

    // Quoting rules of CommandLineToArgvW, which .NET uses to split the command line.
    static string Quote(string s)
    {
        if (s.Length > 0 && s.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return s;
        var b = new StringBuilder("\"");
        int slashes = 0;
        foreach (char c in s)
        {
            if (c == '\\') { slashes++; continue; }
            if (c == '"') b.Append('\\', slashes * 2 + 1);
            else b.Append('\\', slashes);
            slashes = 0;
            b.Append(c);
        }
        b.Append('\\', slashes * 2).Append('"');
        return b.ToString();
    }
}
