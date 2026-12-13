// SPDX-License-Identifier: GPL-3.0-or-later
// Built-in window for Sunshine's admin page (https://localhost:47990).
// Signs in with the saved Basic credentials, trusts only Sunshine's own certificate,
// and sends every other address to the default browser. Needs the WebView2 SDK DLLs.
using System;
using System.Diagnostics;
using System.Drawing;
using System.Security.Cryptography.X509Certificates;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

public sealed class SunshineAdminWindow : Form {
    readonly Uri origin;
    readonly string user, password;
    readonly byte[] pinned;
    readonly WebView2 view;
    public string LastError;
    public event EventHandler PageLoaded;

    public SunshineAdminWindow(string url, string user, string password, string certPemPath, string userDataFolder, string title) {
        origin = new Uri(url);
        this.user = user; this.password = password;
        pinned = X509Certificate2.CreateFromPem(System.IO.File.ReadAllText(certPemPath)).RawData;
        Text = title;
        ClientSize = new Size(1200, 820);
        StartPosition = FormStartPosition.CenterScreen;
        view = new WebView2 { Dock = DockStyle.Fill };
        view.CreationProperties = new CoreWebView2CreationProperties { UserDataFolder = userDataFolder };
        view.CoreWebView2InitializationCompleted += OnReady;
        Controls.Add(view);
        view.Source = origin;
    }

    bool SameOrigin(string address) {
        Uri u;
        return Uri.TryCreate(address, UriKind.Absolute, out u) && u.Scheme == origin.Scheme
            && string.Equals(u.Host, origin.Host, StringComparison.OrdinalIgnoreCase) && u.Port == origin.Port;
    }

    static void OpenOutside(string address) {
        Uri u;
        if (Uri.TryCreate(address, UriKind.Absolute, out u) && (u.Scheme == Uri.UriSchemeHttps || u.Scheme == Uri.UriSchemeHttp))
            Process.Start(new ProcessStartInfo(u.AbsoluteUri) { UseShellExecute = true });
    }

    void OnReady(object sender, CoreWebView2InitializationCompletedEventArgs e) {
        if (!e.IsSuccess) { LastError = e.InitializationException.Message; Close(); return; }
        var core = view.CoreWebView2;
        core.Settings.IsPasswordAutosaveEnabled = false;
        core.Settings.IsGeneralAutofillEnabled = false;
        core.BasicAuthenticationRequested += (s, a) => {
            if (SameOrigin(a.Uri)) { a.Response.UserName = user; a.Response.Password = password; }
            else a.Cancel = true;
        };
        core.ServerCertificateErrorDetected += (s, a) => {
            bool ok = SameOrigin(a.RequestUri) && Matches(a.ServerCertificate.ToX509Certificate2().RawData);
            a.Action = ok ? CoreWebView2ServerCertificateErrorAction.AlwaysAllow : CoreWebView2ServerCertificateErrorAction.Cancel;
        };
        core.NavigationStarting += (s, a) => {
            if (!SameOrigin(a.Uri)) { a.Cancel = true; OpenOutside(a.Uri); }
        };
        core.NewWindowRequested += (s, a) => {
            a.Handled = true;
            if (SameOrigin(a.Uri)) core.Navigate(a.Uri); else OpenOutside(a.Uri);
        };
        core.NavigationCompleted += (s, a) => {
            LastError = a.IsSuccess ? null : a.WebErrorStatus.ToString();
            var h = PageLoaded; if (h != null) h(this, EventArgs.Empty);
        };
    }

    bool Matches(byte[] raw) {
        if (raw.Length != pinned.Length) return false;
        for (int i = 0; i < raw.Length; i++) if (raw[i] != pinned[i]) return false;
        return true;
    }

    // For tests: runs a script in the page and returns its JSON result through the callback.
    public async void Evaluate(string script, Action<string> done) {
        try { done(await view.CoreWebView2.ExecuteScriptAsync(script)); } catch (Exception ex) { done("error: " + ex.Message); }
    }
}
