using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Threading;

class TokenBoardApp {
    static readonly int Port = 47821;
    static string BaseDir = AppDomain.CurrentDomain.BaseDirectory;

    static string MimeType(string ext) {
        switch (ext.ToLowerInvariant()) {
            case ".html": return "text/html; charset=utf-8";
            case ".js": return "application/javascript; charset=utf-8";
            case ".css": return "text/css; charset=utf-8";
            case ".json":
            case ".webmanifest": return "application/manifest+json; charset=utf-8";
            case ".png": return "image/png";
            case ".svg": return "image/svg+xml";
            case ".ico": return "image/x-icon";
            default: return "application/octet-stream";
        }
    }

    static string FindBrowser() {
        string[] paths = {
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "Google\\Chrome\\Application\\chrome.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), "Google\\Chrome\\Application\\chrome.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Google\\Chrome\\Application\\chrome.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), "Microsoft\\Edge\\Application\\msedge.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "Microsoft\\Edge\\Application\\msedge.exe")
        };
        foreach (string p in paths) {
            if (File.Exists(p)) return p;
        }
        return null;
    }

    [STAThread]
    static void Main() {
        string url = "http://127.0.0.1:" + Port + "/index.html";
        HttpListener listener = null;
        bool startedServer = false;

        try {
            listener = new HttpListener();
            listener.Prefixes.Add("http://127.0.0.1:" + Port + "/");
            listener.Start();
            startedServer = true;

            Thread serverThread = new Thread(() => {
                while (listener.IsListening) {
                    try {
                        HttpListenerContext ctx = listener.GetContext();
                        string rel = ctx.Request.Url.AbsolutePath.TrimStart('/');
                        if (string.IsNullOrEmpty(rel)) rel = "index.html";
                        string filePath = Path.GetFullPath(Path.Combine(BaseDir, rel));
                        if (!filePath.StartsWith(BaseDir, StringComparison.OrdinalIgnoreCase) || !File.Exists(filePath)) {
                            ctx.Response.StatusCode = 404;
                            ctx.Response.Close();
                            continue;
                        }
                        byte[] data = File.ReadAllBytes(filePath);
                        ctx.Response.ContentType = MimeType(Path.GetExtension(filePath));
                        ctx.Response.ContentLength64 = data.Length;
                        ctx.Response.OutputStream.Write(data, 0, data.Length);
                        ctx.Response.Close();
                    } catch { }
                }
            });
            serverThread.IsBackground = true;
            serverThread.Start();
        } catch {
            // Port already in use (another instance is serving it)
        }

        string browser = FindBrowser();
        Process proc = null;
        if (browser != null) {
            proc = Process.Start(new ProcessStartInfo {
                FileName = browser,
                Arguments = "--app=" + url,
                UseShellExecute = false
            });
        } else {
            Process.Start(new ProcessStartInfo { FileName = url, UseShellExecute = true });
        }

        if (startedServer && proc != null) {
            proc.WaitForExit();
            try { listener.Stop(); } catch { }
        }
    }
}
