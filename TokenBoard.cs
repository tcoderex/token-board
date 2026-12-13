using System;
using System.Drawing;
using System.IO;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

class TokenBoardForm : Form {
    private WebView2 webView;

    public TokenBoardForm() {
        Text = "TokenBoard";
        Width = 1220;
        Height = 820;
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Color.FromArgb(11, 15, 26);

        string icoPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "TokenBoard.ico");
        if (File.Exists(icoPath)) {
            Icon = new Icon(icoPath);
        }

        webView = new WebView2 { Dock = DockStyle.Fill };
        Controls.Add(webView);
        Load += OnLoad;
    }

    private async void OnLoad(object sender, EventArgs e) {
        string baseDir = AppDomain.CurrentDomain.BaseDirectory;
        string userData = Path.Combine(baseDir, ".tokenboard-profile");
        var env = await CoreWebView2Environment.CreateAsync(null, userData);
        await webView.EnsureCoreWebView2Async(env);
        string htmlPath = Path.Combine(baseDir, "index.html");
        webView.Source = new Uri(htmlPath);
    }

    [STAThread]
    static void Main() {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new TokenBoardForm());
    }
}
