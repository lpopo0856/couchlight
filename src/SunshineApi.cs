// SPDX-License-Identifier: GPL-3.0-or-later
// Minimal client for Sunshine's local admin API (https://localhost:47990).
// Trusts only Sunshine's own certificate (config\credentials\cacert.pem), never other certificates.
using System;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Security.Cryptography.X509Certificates;
using System.Text;

public sealed class SunshineApiResult {
    public int Status;
    public string Body;
}

public static class SunshineApi {
    public static SunshineApiResult Send(string method, string baseUrl, string path, string user, string password, string caPemPath, string json, int timeoutSeconds) {
        byte[] pinned = X509Certificate2.CreateFromPem(System.IO.File.ReadAllText(caPemPath)).RawData;
        var handler = new HttpClientHandler();
        handler.ServerCertificateCustomValidationCallback = (request, cert, chain, errors) => {
            if (cert == null) return false;
            byte[] raw = cert.RawData;
            if (raw.Length != pinned.Length) return false;
            for (int i = 0; i < raw.Length; i++) if (raw[i] != pinned[i]) return false;
            return true;
        };
        using (handler)
        using (var client = new HttpClient(handler)) {
            client.Timeout = TimeSpan.FromSeconds(timeoutSeconds);
            var message = new HttpRequestMessage(new HttpMethod(method), baseUrl.TrimEnd('/') + path);
            string token = Convert.ToBase64String(Encoding.UTF8.GetBytes(user + ":" + password));
            message.Headers.Authorization = new AuthenticationHeaderValue("Basic", token);
            // No Origin/Referer: Sunshine treats this as a non-browser client (no CSRF token needed).
            if (json != null) message.Content = new StringContent(json, Encoding.UTF8, "application/json");
            using (var response = client.Send(message)) {
                return new SunshineApiResult {
                    Status = (int)response.StatusCode,
                    Body = response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
                };
            }
        }
    }
}
