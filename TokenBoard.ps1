#requires -version 5.1
<#
  TokenBoard launcher - opens the board as a Chromium app window and pins it
  above every other window (Windows 10/11). No installs, no downloads.

  Usage:
    TokenBoard.vbs                       (silent, recommended)
    TokenBoard.bat                       (same, from a console)
    powershell -ExecutionPolicy Bypass -File TokenBoard.ps1 -Width 430 -Height 740
    powershell -ExecutionPolicy Bypass -File TokenBoard.ps1 -NoTopmost
    powershell -ExecutionPolicy Bypass -File TokenBoard.ps1 -Untopmost
    powershell -ExecutionPolicy Bypass -File TokenBoard.ps1 -Close
#>
[CmdletBinding()]
param(
    [int]$Width = 430,
    [int]$Height = 740,
    [switch]$NoTopmost,
    [switch]$Untopmost,
    [switch]$Close
)

$ErrorActionPreference = 'Stop'

Add-Type -Namespace TokenBoard -Name Native -MemberDefinition @'
[DllImport("user32.dll", SetLastError = true)]
public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

[DllImport("user32.dll")]
public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

[DllImport("user32.dll")]
public static extern bool IsWindow(IntPtr hWnd);

[DllImport("user32.dll")]
public static extern bool IsWindowVisible(IntPtr hWnd);

[DllImport("user32.dll")]
public static extern bool IsIconic(IntPtr hWnd);

[DllImport("user32.dll")]
public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

[DllImport("user32.dll")]
public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

[DllImport("user32.dll")]
public static extern int GetWindowLong(IntPtr hWnd, int nIndex);

[DllImport("user32.dll")]
public static extern bool SetProcessDPIAware();

[DllImport("user32.dll")]
public static extern uint GetDpiForSystem();

[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern int GetWindowTextLength(IntPtr hWnd);

[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern int GetWindowText(IntPtr hWnd, System.Text.StringBuilder text, int count);

[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern int GetClassName(IntPtr hWnd, System.Text.StringBuilder name, int count);

[DllImport("user32.dll")]
public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

[StructLayout(LayoutKind.Sequential)]
public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
'@

# Real screen pixels: without this Windows scales every coordinate twice on
# 125%/150% displays and the widget lands in a random place.
try { [void][TokenBoard.Native]::SetProcessDPIAware() } catch { }

$dpiScale = 1.0
try {
    $systemDpi = [TokenBoard.Native]::GetDpiForSystem()
    if ($systemDpi -ge 96) { $dpiScale = $systemDpi / 96.0 }
} catch { $dpiScale = 1.0 }

Add-Type -AssemblyName System.Windows.Forms

$HWND_TOPMOST   = [IntPtr](-1)
$HWND_NOTOPMOST = [IntPtr](-2)
$SWP_NOSIZE     = 0x0001
$SWP_NOMOVE     = 0x0002
$SWP_NOACTIVATE = 0x0010
$SWP_SHOWWINDOW = 0x0040
$WM_CLOSE       = 0x0010
$WS_EX_TOPMOST  = 0x0008

$stateDir = Join-Path $env:LOCALAPPDATA 'TokenBoard'
$profileDir = Join-Path $stateDir 'profile'
$rectFile = Join-Path $stateDir 'window.json'
$pinFile = Join-Path $stateDir 'pinned.txt'
if (-not (Test-Path -LiteralPath $stateDir)) {
    New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
}

# Chromium exposes several titled top-level windows per process; Process.MainWindowHandle
# often returns a tiny hidden helper. Enumerate, keep only Edge/Chrome windows whose title
# is exactly "TokenBoard" (an Explorer folder can carry the same name).
function Get-AppWindow {
    param([switch]$IncludeIconic)

    $script:enumHits = New-Object 'System.Collections.Generic.List[IntPtr]'
    $callback = [TokenBoard.Native+EnumWindowsProc] {
        param([IntPtr]$hWnd, [IntPtr]$lParam)
        if (-not [TokenBoard.Native]::IsWindowVisible($hWnd)) { return $true }
        $len = [TokenBoard.Native]::GetWindowTextLength($hWnd)
        if ($len -le 0) { return $true }
        $title = New-Object System.Text.StringBuilder ($len + 1)
        [void][TokenBoard.Native]::GetWindowText($hWnd, $title, $title.Capacity)
        if ($title.ToString() -ne 'TokenBoard') { return $true }
        $cls = New-Object System.Text.StringBuilder 128
        [void][TokenBoard.Native]::GetClassName($hWnd, $cls, 128)
        if ($cls.ToString() -ne 'Chrome_WidgetWin_1') { return $true }
        [void]$script:enumHits.Add($hWnd)
        return $true
    }
    [void][TokenBoard.Native]::EnumWindows($callback, [IntPtr]::Zero)

    $best = $null
    $bestArea = 0
    $iconicHit = $null
    foreach ($handle in $script:enumHits) {
        $rect = New-Object TokenBoard.Native+RECT
        if (-not [TokenBoard.Native]::GetWindowRect($handle, [ref]$rect)) { continue }
        if ([TokenBoard.Native]::IsIconic($handle)) {
            if (-not $iconicHit) {
                $iconicHit = [pscustomobject]@{ Handle = $handle; Rect = $rect; Iconic = $true }
            }
            continue
        }
        $w = $rect.Right - $rect.Left
        $h = $rect.Bottom - $rect.Top
        if ($w -lt 250 -or $h -lt 250) { continue }        # helper / placeholder window
        $area = $w * $h
        if ($area -gt $bestArea) {
            $bestArea = $area
            $best = [pscustomobject]@{ Handle = $handle; Rect = $rect; Iconic = $false }
        }
    }
    if (-not $best -and $IncludeIconic) { return $iconicHit }
    return $best
}

function Find-Edge {
    $candidates = @(
        (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
        (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\Application\msedge.exe')
    )
    foreach ($path in $candidates) {
        if ($path -and (Test-Path -LiteralPath $path)) { return $path }
    }
    $appPath = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe' -ErrorAction SilentlyContinue).'(default)'
    if ($appPath -and (Test-Path -LiteralPath $appPath)) { return $appPath }
    throw 'Microsoft Edge was not found. Install Edge or open index.html manually in any browser.'
}

function Set-Pinned([bool]$value) {
    Set-Content -LiteralPath $pinFile -Value $(if ($value) { '1' } else { '0' }) -Encoding ASCII
}

function Set-Topmost([IntPtr]$handle, [bool]$value) {
    $after = if ($value) { $HWND_TOPMOST } else { $HWND_NOTOPMOST }
    [void][TokenBoard.Native]::SetWindowPos($handle, $after, 0, 0, 0, 0, ($SWP_NOMOVE -bor $SWP_NOSIZE -bor $SWP_NOACTIVATE))
}

function Get-SavedRect {
    if (-not (Test-Path -LiteralPath $rectFile)) { return $null }
    try {
        $data = (Get-Content -LiteralPath $rectFile -Raw) | ConvertFrom-Json
        if ($null -eq $data -or -not $data.PSObject.Properties['V'] -or [int]$data.V -ne 2) { return $null }
        if ([int]$data.W -lt 300 -or [int]$data.H -lt 300) { return $null }
        return [pscustomobject]@{ X = [int]$data.X; Y = [int]$data.Y; W = [int]$data.W; H = [int]$data.H }
    } catch {
        return $null
    }
}

function Get-WindowRect([IntPtr]$handle) {
    $r = New-Object TokenBoard.Native+RECT
    if ([TokenBoard.Native]::GetWindowRect($handle, [ref]$r)) { return $r }
    return $null
}

function Save-Rect([TokenBoard.Native+RECT]$r) {
    $w = [int]($r.Right - $r.Left)
    $h = [int]($r.Bottom - $r.Top)
    # Never remember minimized or half-built rects.
    if ($w -lt 300 -or $h -lt 300 -or $r.Left -lt -10000 -or $r.Top -lt -10000) { return }
    $data = [pscustomobject]@{ V = 2; X = $r.Left; Y = $r.Top; W = $w; H = $h }
    ($data | ConvertTo-Json -Compress) | Set-Content -LiteralPath $rectFile -Encoding ASCII
}

function Place-Window([IntPtr]$handle) {
    if ([TokenBoard.Native]::IsIconic($handle)) { [void][TokenBoard.Native]::ShowWindow($handle, 9) }
    $after = if ($pinned) { $HWND_TOPMOST } else { $HWND_NOTOPMOST }
    [void][TokenBoard.Native]::SetWindowPos($handle, $after, $winX, $winY, $winW, $winH, ($SWP_NOACTIVATE -bor $SWP_SHOWWINDOW))
}

# --- control an already running board ----------------------------------------
$existing = Get-AppWindow -IncludeIconic
if ($Close) {
    if ($existing) {
        [void][TokenBoard.Native]::PostMessage($existing.Handle, $WM_CLOSE, [IntPtr]::Zero, [IntPtr]::Zero)
        Write-Host 'TokenBoard closed.'
    } else {
        Write-Host 'TokenBoard is not running.'
    }
    return
}
if ($Untopmost) {
    Set-Pinned $false
    if ($existing) { Set-Topmost $existing.Handle $false }
    Write-Host 'TokenBoard unpinned (normal window).'
    return
}

# --- geometry (saved size/position wins) -------------------------------------
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$maxW = [Math]::Max(320, $area.Width - 48)
$maxH = [Math]::Max(360, $area.Height - 48)
$saved = Get-SavedRect

$winW = [int][Math]::Min($(if ($saved) { $saved.W } else { [int][Math]::Round($Width * $dpiScale) }), $maxW)
$winH = [int][Math]::Min($(if ($saved) { $saved.H } else { [int][Math]::Round($Height * $dpiScale) }), $maxH)
$winX = if ($saved) { [int]$saved.X } else { $area.Right - $winW - 24 }
$winY = if ($saved) { [int]$saved.Y } else { $area.Top + 24 }

# Keep the board on screen after monitor/taskbar changes.
if ($winX -lt ($area.Left - 8) -or ($winX + $winW) -gt ($area.Right + 8)) { $winX = $area.Right - $winW - 24 }
if ($winY -lt ($area.Top - 8) -or ($winY + $winH) -gt ($area.Bottom + 8)) { $winY = $area.Top + 24 }
if ($winX -lt $area.Left) { $winX = $area.Left }
if ($winY -lt $area.Top) { $winY = $area.Top }

$pinned = -not $NoTopmost
Set-Pinned $pinned

if ($existing) {
    if ($existing.Iconic) { [void][TokenBoard.Native]::ShowWindow($existing.Handle, 9) }
    Set-Topmost $existing.Handle $pinned
    Write-Host 'TokenBoard is already running - re-pinned.'
    return
}

# --- launch ------------------------------------------------------------------
$edge = Find-Edge
$html = Join-Path $PSScriptRoot 'index.html'
if (-not (Test-Path -LiteralPath $html)) { throw "index.html is missing next to this script ($html)." }
$uri = ([System.Uri]$html).AbsoluteUri

$edgeArgs = @(
    "--app=`"$uri`"",
    "--user-data-dir=`"$profileDir`"",
    '--no-first-run',
    '--no-default-browser-check',
    '--disable-sync',
    '--disable-extensions',
    '--disable-features=Translate,msEdgeTranslate',
    "--window-size=$winW,$winH",
    "--window-position=$winX,$winY"
)
Start-Process -FilePath $edge -ArgumentList $edgeArgs | Out-Null

# --- find + settle the window ------------------------------------------------
$deadline = (Get-Date).AddSeconds(30)
$found = $null
while ((Get-Date) -lt $deadline) {
    Start-Sleep -Milliseconds 400
    $found = Get-AppWindow -IncludeIconic
    if ($found) { break }
}
if (-not $found) { throw 'The TokenBoard window did not appear. Open index.html in Edge manually.' }

$hwnd = $found.Handle
$settleUntil = (Get-Date).AddSeconds(6)
while ((Get-Date) -lt $settleUntil) {
    $current = Get-AppWindow -IncludeIconic
    if ($current) { $hwnd = $current.Handle; $rect = $current.Rect } else { $rect = Get-WindowRect $hwnd }
    if ($rect) {
        $w = $rect.Right - $rect.Left
        $h = $rect.Bottom - $rect.Top
        if ($w -ge 300 -and $h -ge 300 -and
            [Math]::Abs($rect.Left - $winX) -le 2 -and
            [Math]::Abs($rect.Top - $winY) -le 2 -and
            [Math]::Abs($w - $winW) -le 2 -and
            [Math]::Abs($h - $winH) -le 2) { break }
    }
    Place-Window $hwnd
    Start-Sleep -Milliseconds 500
}

$finalRect = Get-WindowRect $hwnd
if ($finalRect) { Save-Rect $finalRect }

# --- keep it floating --------------------------------------------------------
$lastKey = ''
while ([TokenBoard.Native]::IsWindow($hwnd)) {
    $current = Get-AppWindow -IncludeIconic
    if ($current) { $hwnd = $current.Handle }
    $rect = Get-WindowRect $hwnd
    if ($rect) {
        $key = "$($rect.Left),$($rect.Top),$($rect.Right),$($rect.Bottom)"
        if ($key -ne $lastKey) {
            $lastKey = $key
            Save-Rect $rect
        }
    }
    $isPinned = ((Get-Content -LiteralPath $pinFile -Raw -ErrorAction SilentlyContinue) -match '1')
    if (-not [TokenBoard.Native]::IsIconic($hwnd)) {
        $isTopmost = (([TokenBoard.Native]::GetWindowLong($hwnd, -20) -band $WS_EX_TOPMOST) -ne 0)
        if ($isPinned -and -not $isTopmost) { Set-Topmost $hwnd $true }
        elseif (-not $isPinned -and $isTopmost) { Set-Topmost $hwnd $false }
    }
    Start-Sleep -Seconds 2
}


