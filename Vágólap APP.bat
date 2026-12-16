@echo off
rem ============================================================
rem  Vagolap elozmeny - clipboard history (batch + PowerShell)
rem  macOS-stilusu megjelenes, elemek torlese kuka ikonnal
rem  Inditas: dupla kattintas a vagolap.bat fajlra
rem ============================================================
start "" powershell -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -Command "iex (((Get-Content -Raw -Encoding UTF8 -LiteralPath '%~f0') -split ('#'+'-PS-'+'#'))[1])"
exit /b
#-PS-#
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

Add-Type -Namespace Native -Name Theme -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("uxtheme.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int SetWindowTheme(System.IntPtr hWnd, string appName, string idList);
'@

# ---- Beallitasok ----
$MaxItems = 50
$WinWidth = 300
$WinHeight = 500
$PollMs = 400
$TitleHeight = 28
$ItemHeight = 28
$TrashWidth = 32
$Radius = 12
$BorderColor = [System.Drawing.Color]::FromArgb(88, 88, 88)
$BgColor     = [System.Drawing.Color]::FromArgb(64, 64, 64)
$SelColor    = [System.Drawing.Color]::FromArgb(78, 78, 78)
$TitleBg     = [System.Drawing.Color]::FromArgb(45, 43, 42)
$TitleFg     = [System.Drawing.Color]::FromArgb(130, 130, 130)
$LineColor   = [System.Drawing.Color]::FromArgb(62, 60, 59)
$FgColor     = [System.Drawing.Color]::White
$DotOff      = [System.Drawing.Color]::FromArgb(92, 92, 90)
$DotRed      = [System.Drawing.Color]::FromArgb(255, 95, 87)
$DotYellow   = [System.Drawing.Color]::FromArgb(254, 188, 46)
$TrashColor  = [System.Drawing.Color]::FromArgb(140, 140, 138)
# ---------------------

$history = New-Object System.Collections.Generic.List[string]
$script:last = $null
$script:tipKey = ''
$script:hover = $false
$script:dragging = $false
$script:dragStart = [System.Drawing.Point]::Empty
$script:formStart = [System.Drawing.Point]::Empty
$script:titleText = 'Vágólap'
$ret = [string][char]0x21B5

function Enable-DoubleBuffer($ctl) {
    $flags = [System.Reflection.BindingFlags]'Instance,NonPublic'
    $ctl.GetType().GetProperty('DoubleBuffered', $flags).SetValue($ctl, $true, $null)
}

function New-RoundPath($w, $h, $r) {
    $d = $r * 2
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc(0, 0, $d, $d, 180, 90)
    $p.AddArc($w - $d, 0, $d, $d, 270, 90)
    $p.AddArc($w - $d, $h - $d, $d, $d, 0, 90)
    $p.AddArc(0, $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}

function New-PtF($x, $y) {
    return (New-Object System.Drawing.PointF([single]$x, [single]$y))
}

# Kuka ikon rajzolasa a ($cx, $cy) kozeppont koruli teruletre
function Draw-Trash($g, $cx, $cy, $color) {
    $old = $g.SmoothingMode
    $g.SmoothingMode = 'AntiAlias'
    $pen = New-Object System.Drawing.Pen($color, 1.4)
    $pen.StartCap = 'Round'
    $pen.EndCap = 'Round'
    $pen.LineJoin = 'Round'
    # fedo
    $g.DrawLine($pen, (New-PtF ($cx - 6) ($cy - 3.5)), (New-PtF ($cx + 6) ($cy - 3.5)))
    # fogantyu
    $handle = [System.Drawing.PointF[]]@(
        (New-PtF ($cx - 2) ($cy - 3.5)),
        (New-PtF ($cx - 2) ($cy - 6)),
        (New-PtF ($cx + 2) ($cy - 6)),
        (New-PtF ($cx + 2) ($cy - 3.5))
    )
    $g.DrawLines($pen, $handle)
    # test
    $body = [System.Drawing.PointF[]]@(
        (New-PtF ($cx - 4.5) ($cy - 1.5)),
        (New-PtF ($cx + 4.5) ($cy - 1.5)),
        (New-PtF ($cx + 3.5) ($cy + 6)),
        (New-PtF ($cx - 3.5) ($cy + 6))
    )
    $g.DrawPolygon($pen, $body)
    # belso vonalak
    $g.DrawLine($pen, (New-PtF ($cx - 1.5) ($cy + 0.5)), (New-PtF ($cx - 1.5) ($cy + 4)))
    $g.DrawLine($pen, (New-PtF ($cx + 1.5) ($cy + 0.5)), (New-PtF ($cx + 1.5) ($cy + 4)))
    $pen.Dispose()
    $g.SmoothingMode = $old
}

# ---- Ablak (keret nelkuli, lekerekitett) ----
$form = New-Object System.Windows.Forms.Form
$form.Text = 'Vágólap'
$form.FormBorderStyle = 'None'
$form.StartPosition = 'Manual'
$form.Location = New-Object System.Drawing.Point(20, 20)
$form.Size = New-Object System.Drawing.Size($WinWidth, $WinHeight)
$form.TopMost = $false
$form.ShowInTaskbar = $true
$form.Padding = New-Object System.Windows.Forms.Padding(1)
$form.BackColor = $BorderColor
$form.ForeColor = $FgColor
$path = New-RoundPath $WinWidth $WinHeight $Radius
$form.Region = New-Object System.Drawing.Region($path)

# ---- Lista ----
$lb = New-Object System.Windows.Forms.ListBox
$lb.Dock = 'Fill'
$lb.BorderStyle = 'None'
$lb.IntegralHeight = $false
$lb.DrawMode = 'OwnerDrawFixed'
$lb.ItemHeight = $ItemHeight
$lb.BackColor = $BgColor
$lb.ForeColor = $FgColor
$lb.Font = New-Object System.Drawing.Font('Segoe UI', 10)
Enable-DoubleBuffer $lb

$lb.Add_DrawItem({
    param($s, $e)
    if ($e.Index -lt 0) { return }
    $sel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0)
    if ($sel) { $c = $SelColor } else { $c = $BgColor }
    $br = New-Object System.Drawing.SolidBrush($c)
    $e.Graphics.FillRectangle($br, $e.Bounds)
    $br.Dispose()
    # szoveg (a jobb oldalon helyet hagyunk a kuka ikonnak)
    $rect = New-Object System.Drawing.Rectangle(($e.Bounds.X + 18), $e.Bounds.Y, ($e.Bounds.Width - 18 - $TrashWidth), $e.Bounds.Height)
    $fl = [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, [string]$lb.Items[$e.Index], $lb.Font, $rect, $FgColor, $fl)
    # kuka ikon
    $cx = $e.Bounds.Right - ($TrashWidth / 2) - 2
    $cy = $e.Bounds.Y + ($e.Bounds.Height / 2)
    Draw-Trash $e.Graphics $cx $cy $TrashColor
})

# ---- Cimsor (macOS "forgalmi lampak") ----
$title = New-Object System.Windows.Forms.Panel
$title.Dock = 'Top'
$title.Height = $TitleHeight
$title.BackColor = $TitleBg
Enable-DoubleBuffer $title

$dotD = 12
$dotY = [int](($TitleHeight - $dotD) / 2)
$dotXs = @(10, 28)
$groupRect = New-Object System.Drawing.Rectangle(6, 0, 40, $TitleHeight)

$title.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $g.SmoothingMode = 'AntiAlias'
    $cols = @($DotOff, $DotOff)
    if ($script:hover) { $cols = @($DotRed, $DotYellow) }
    for ($k = 0; $k -lt 2; $k++) {
        $b = New-Object System.Drawing.SolidBrush($cols[$k])
        $g.FillEllipse($b, $dotXs[$k], $dotY, $dotD, $dotD)
        $b.Dispose()
    }
    $fl = [System.Windows.Forms.TextFormatFlags]::HorizontalCenter -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter
    $tr = New-Object System.Drawing.Rectangle(0, 0, $title.Width, $title.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($g, $script:titleText, $title.Font, $tr, $TitleFg, $fl)
    $pen = New-Object System.Drawing.Pen($LineColor)
    $g.DrawLine($pen, 0, $title.Height - 1, $title.Width, $title.Height - 1)
    $pen.Dispose()
})
$title.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

$title.Add_MouseDown({
    param($s, $e)
    if ($e.Button -ne 'Left') { return }
    if ($groupRect.Contains($e.Location)) {
        # melyik gombra kattintottak
        for ($k = 0; $k -lt 2; $k++) {
            $r = New-Object System.Drawing.Rectangle($dotXs[$k], $dotY, $dotD, $dotD)
            if ($r.Contains($e.Location)) {
                if ($k -eq 0) { $form.Close() }
                elseif ($k -eq 1) { $form.WindowState = 'Minimized' }
                return
            }
        }
        return
    }
    $script:dragging = $true
    $script:dragStart = [System.Windows.Forms.Cursor]::Position
    $script:formStart = $form.Location
})
$title.Add_MouseMove({
    param($s, $e)
    $h = $groupRect.Contains($e.Location)
    if ($h -ne $script:hover) { $script:hover = $h; $title.Invalidate() }
    if ($script:dragging) {
        $p = [System.Windows.Forms.Cursor]::Position
        $form.Location = New-Object System.Drawing.Point(($script:formStart.X + $p.X - $script:dragStart.X), ($script:formStart.Y + $p.Y - $script:dragStart.Y))
    }
})
$title.Add_MouseUp({ $script:dragging = $false })
$title.Add_MouseLeave({ if ($script:hover) { $script:hover = $false; $title.Invalidate() } })

# A kitolto (Fill) elemet adjuk hozza eloszor, a felso savot utana
$form.Controls.Add($lb)
$form.Controls.Add($title)

# Sotet gorgetosav (Windows 10/11)
$form.Add_Shown({
    try { [void][Native.Theme]::SetWindowTheme($lb.Handle, 'DarkMode_Explorer', $null) } catch {}
})

$tip = New-Object System.Windows.Forms.ToolTip
$tip.InitialDelay = 400

$titleTimer = New-Object System.Windows.Forms.Timer
$titleTimer.Interval = 1000
$titleTimer.Add_Tick({
    $titleTimer.Stop()
    $script:titleText = 'Vágólap'
    $title.Invalidate()
})

# Lista ujrarajzolasa; $sel = kijelolt elem, $top = felso lathato elem
function Update-List {
    param([int]$sel = 0, [int]$top = 0)
    $lb.BeginUpdate()
    $lb.Items.Clear()
    foreach ($t in $history) {
        [void]$lb.Items.Add(($t -replace '\r?\n', $ret))
    }
    if ($lb.Items.Count -gt 0) {
        if ($sel -lt 0) { $sel = 0 }
        if ($sel -ge $lb.Items.Count) { $sel = $lb.Items.Count - 1 }
        $lb.SelectedIndex = $sel
        if ($top -lt 0) { $top = 0 }
        if ($top -ge $lb.Items.Count) { $top = $lb.Items.Count - 1 }
        $lb.TopIndex = $top
    }
    $lb.EndUpdate()
}

# Az adott pont a kuka ikon teruleten van-e
function Test-TrashZone($x) {
    return ($x -ge ($lb.ClientSize.Width - $TrashWidth))
}

# Kattintas: kuka ikon -> elem torlese; egyebkent az elem visszakerul a vagolapra
$lb.Add_MouseDown({
    param($s, $e)
    if ($e.Button -ne 'Left') { return }
    $i = $lb.IndexFromPoint($e.Location)
    if ($i -lt 0 -or $i -ge $history.Count) { return }

    if (Test-TrashZone $e.X) {
        # torles
        $top = $lb.TopIndex
        $history.RemoveAt($i)
        $script:tipKey = ''
        $tip.SetToolTip($lb, '')
        Update-List $i $top
        return
    }

    try {
        $script:last = $history[$i]
        [System.Windows.Forms.Clipboard]::SetText($history[$i])
        $lb.SelectedIndex = $i
        $script:titleText = 'vágólapra másolva'
        $title.Invalidate()
        $titleTimer.Stop()
        $titleTimer.Start()
    } catch {}
})

# Teljes szoveg megjelenitese tooltipben (a kuka felett nincs tooltip)
$lb.Add_MouseMove({
    param($s, $e)
    $i = $lb.IndexFromPoint($e.Location)
    $onItem = ($i -ge 0 -and $i -lt $history.Count -and $e.Y -lt ($lb.ItemHeight * ($lb.Items.Count - $lb.TopIndex)))
    $onTrash = ($onItem -and (Test-TrashZone $e.X))

    # kurzor (nem rajzol ujra semmit)
    if ($onTrash) { $lb.Cursor = [System.Windows.Forms.Cursors]::Hand }
    else { $lb.Cursor = [System.Windows.Forms.Cursors]::Default }

    # tooltip
    if ($onTrash) { $key = "$i|t" } elseif ($onItem) { $key = "$i|i" } else { $key = '-1' }
    if ($key -ne $script:tipKey) {
        $script:tipKey = $key
        if ($onTrash) {
            $tip.SetToolTip($lb, '')
        } elseif ($onItem) {
            $tip.SetToolTip($lb, $history[$i])
        } else {
            $tip.SetToolTip($lb, '')
        }
    }
})

$lb.Add_MouseLeave({
    $lb.Cursor = [System.Windows.Forms.Cursors]::Default
})

# Vagolap figyeles
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = $PollMs
$timer.Add_Tick({
    try {
        if ([System.Windows.Forms.Clipboard]::ContainsText()) {
            $t = [System.Windows.Forms.Clipboard]::GetText()
            if ($t -ne $script:last) {
                $script:last = $t
                if ($t.Trim().Length -gt 0 -and -not $history.Contains($t)) {
                    $history.Insert(0, $t)
                    if ($history.Count -gt $MaxItems) {
                        $history.RemoveAt($history.Count - 1)
                    }
                    Update-List
                }
            }
        }
    } catch {}
})
$timer.Start()

[void]$form.ShowDialog()
$timer.Stop()
$titleTimer.Stop()
