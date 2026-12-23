# claude-multi-desktop for Windows: run several Claude Desktop accounts side by side on one PC.
# Every account keeps its own sign-in and chats; Claude Code in every account shares one %USERPROFILE%\.claude.
# Windows port of https://github.com/jackson-cmd/claude-multi-desktop  -  MIT License  -  not affiliated with Anthropic
# Runs on Windows PowerShell 5.1 (built in) and PowerShell 7.
Set-StrictMode -Version 1
$ErrorActionPreference = 'Stop'

$VERSION = '0.2.0'
$SUPPORT = $env:APPDATA
$DEFAULT_DIR = Join-Path $SUPPORT 'Claude'
$APPS_DIR = if ($env:CMD_APPS_DIR) { $env:CMD_APPS_DIR } else { Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs' }
$ICONS_DIR = Join-Path $env:LOCALAPPDATA 'claude-multi-desktop\icons'
$CLAUDE_HOME = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
# The packaged (MSIX) Claude Desktop lives in a WindowsApps folder whose name changes with every update; this alias
# does not. Windows redirects what a packaged app writes under AppData into the package, where uninstalling Claude
# deletes it, so accounts for the packaged Claude are kept outside AppData.
$FAMILY = 'Claude_pzs8sxrjxfjjc'
$ALIAS = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\claude-desktop.exe'
$PACKAGED_ROOT = Join-Path $env:USERPROFILE '.claude-multi-desktop'
$PACKAGE_ROAMING = Join-Path $env:LOCALAPPDATA "Packages\$FAMILY\LocalCache\Roaming"
$MARKER = 'claude-multi-desktop launcher'
$PALETTE = '3B6FD8', '2E9D6A', '7A5AE0', '1F9AA8', 'D2504B', 'C98A12', 'C8508A', '5C6470'

function Die([string]$m) { [Console]::Error.WriteLine("claude-multi-desktop: $m"); exit 1 }
function Say([string]$m) { [Console]::Out.WriteLine($m) }

function Show-Usage {
  Say @'
claude-multi-desktop: run several Claude Desktop accounts side by side on one Windows PC.

Usage:
  claude-multi-desktop add NAME [--icon ICON] [--color HEX]
                                    Make a launcher "Claude NAME" with its own sign-in
  claude-multi-desktop add NAME --default
                                    Make a launcher for the account you already use
  claude-multi-desktop icon NAME [--icon ICON] [--color HEX]
                                    Give a launcher a new icon or colour
  claude-multi-desktop rename NAME NEW
                                    Rename a launcher; its sign-in and chats stay
  claude-multi-desktop list         Show your launchers and which are open
  claude-multi-desktop open NAME    Open that account's window
  claude-multi-desktop quit NAME... | --all [--force]
                                    Quit Claude in those accounts, or in every account (do this
                                    before you update Claude Desktop); --force ends any that stay open
  claude-multi-desktop doctor [--fix]
                                    Check every launcher; --fix repairs launchers whose claude.exe
                                    has moved, and finds account folders that lost their launcher
  claude-multi-desktop peers        Show Claude Code sessions running in every account
  claude-multi-desktop remove NAME [--delete-data]
  claude-multi-desktop version | help

ICON is one of:
  letter          a coloured square with the first letter of the name (the default)
  claude          your own Claude icon with a coloured letter badge, drawn on this PC
  C:\path\image   any picture (PNG, JPEG, BMP, GIF, ICO, ...)

Launchers go to your Start menu (set CMD_APPS_DIR to change it). Each new account keeps its
sign-in and chats in its own folder (list shows where). Claude Code in every account reads the same
%USERPROFILE%\.claude, so skills, CLAUDE.md, memory and MCP servers are shared and sessions
in different accounts can message each other.

Unofficial; not affiliated with Anthropic. For legitimate use only, with accounts you are entitled
to use. Do not use it to get around usage limits or to share accounts.
'@
}

# --- Claude Desktop and names ---------------------------------------------------------------------

function Test-Claude([string]$p) { [bool]$p -and (Test-Path -LiteralPath $p -PathType Leaf) }

function Find-Claude {
  $c = @($env:CLAUDE_APP, $ALIAS, (Join-Path $env:LOCALAPPDATA 'AnthropicClaude\claude.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Claude\claude.exe'))
  if ($env:ProgramFiles) { $c += Join-Path $env:ProgramFiles 'Claude\claude.exe' }
  foreach ($p in $c) { if (Test-Claude $p) { return (Resolve-Path -LiteralPath $p).ProviderPath } }
  return $null
}

$NOT_FOUND = '(claude.exe) not found: no installed Claude app, and nothing in %LOCALAPPDATA%\AnthropicClaude or Program Files (set CLAUDE_APP=C:\path\to\claude.exe)'

function Need-Claude {
  $c = Find-Claude
  if (-not $c) { Die "Claude Desktop $NOT_FOUND" }
  $c
}

function Test-Packaged { (Norm (Find-Claude)) -eq (Norm $ALIAS) }

# Where the account Claude opens by itself keeps its data. The packaged Claude moved it more than once.
function Get-DefaultDirs { @((Join-Path $env:LOCALAPPDATA "Claude-Data\$FAMILY"), (Join-Path $PACKAGE_ROAMING 'Claude'), $DEFAULT_DIR) }
function Get-DefaultDir {
  if (Test-Packaged) { foreach ($d in Get-DefaultDirs) { if (Test-Path -LiteralPath $d -PathType Container) { return $d } } }
  $DEFAULT_DIR
}
function Test-DefaultDir([string]$d) { [bool]$d -and @(Get-DefaultDirs | Where-Object { (Norm $_) -eq (Norm $d) }).Count -gt 0 }

# The folder of account NAME: an existing one, so adding a removed launcher again brings its sign-in back, or a new one.
function Get-AccountDir([string]$n) {
  $old = Join-Path $SUPPORT "Claude-$n"; $new = Join-Path $PACKAGED_ROOT "Claude-$n"
  $order = if (Test-Packaged) { $new, $old } else { $old, $new }
  foreach ($d in $order) { if (Test-Path -LiteralPath $d) { return $d } }
  $order[0]
}

# Where Windows really put files the packaged Claude wrote to a folder in %APPDATA% (nothing for any other folder).
function Get-PackageCopy([string]$d) {
  if ((Norm $d).StartsWith((Norm $SUPPORT) + '\')) { Join-Path $PACKAGE_ROAMING $d.Substring($SUPPORT.TrimEnd('\').Length + 1) }
}

function Get-AccountFolders {
  foreach ($root in $SUPPORT, $PACKAGED_ROOT) {
    Get-ChildItem -LiteralPath $root -Directory -Filter 'Claude-*' -ErrorAction SilentlyContinue |
      Where-Object { $_.Name -ne 'Claude-NativeHost' }   # Claude's own folder for its browser extension
  }
}

function Check-Name([string]$n) {
  if ($n -cnotmatch '^[A-Za-z0-9][A-Za-z0-9 _-]{0,29}$') {
    Die "name must be 1-30 letters, digits, spaces, '-' or '_', starting with a letter or digit: '$n'"
  }
  if ($n -match '[- ]?3p$') { Die "names ending in '3p' clash with folders Claude Desktop creates itself" }
  if ($n -eq 'NativeHost') { Die "'NativeHost' is a folder Claude Desktop uses itself" }
  if ($n.EndsWith(' ')) { Die 'name must not end with a space' }
}

function Lnk-Path([string]$n) { Join-Path $APPS_DIR "Claude $n.lnk" }
function Slug([string]$n) { ($n.ToLowerInvariant() -replace '[^a-z0-9]', '-').TrimEnd('-') }
function Norm([string]$p) {
  if (-not $p) { return '' }
  try { $p = [IO.Path]::GetFullPath($p) } catch { }
  $p.TrimEnd('\').ToLowerInvariant()
}
function Show-Path([string]$p) {
  foreach ($v in 'APPDATA', 'LOCALAPPDATA', 'USERPROFILE') {
    $root = [Environment]::GetEnvironmentVariable($v)
    if ($p -and $root -and $p.StartsWith("$root\", [StringComparison]::OrdinalIgnoreCase)) { return "%$v%" + $p.Substring($root.Length) }
  }
  $p
}
function Default-Color([string]$n) {
  $h = 0; foreach ($b in [Text.Encoding]::UTF8.GetBytes($n)) { $h = ($h * 31 + $b) % 1000003 }
  $PALETTE[$h % $PALETTE.Count]
}
function Check-Color([string]$c) { if ($c -notmatch '^[0-9A-Fa-f]{6}$') { Die '--color takes a hex colour such as 3B6FD8' } }

# --- Launchers (.lnk shortcuts) -------------------------------------------------------------------
# A launcher is a shortcut to claude.exe with --user-data-dir. Its Description holds the marker, the icon
# style and the colour, so the shortcut is the only record this tool keeps. The default account gets no
# --user-data-dir: Claude then opens its own folder, wherever this version keeps it.

$script:WSH = $null
function Shortcut([string]$lnk) {
  if (-not $script:WSH) { $script:WSH = New-Object -ComObject WScript.Shell }
  $script:WSH.CreateShortcut($lnk)
}

function Test-Ours([string]$lnk) {
  (Test-Path -LiteralPath $lnk -PathType Leaf) -and ([string](Shortcut $lnk).Description).StartsWith($MARKER)
}

function Read-Launcher([string]$lnk) {
  $l = Shortcut $lnk
  $dir = $null; $style = 'letter'; $color = $null
  if ($l.Arguments -match '--user-data-dir="([^"]*)"') { $dir = $Matches[1] }
  if ($l.Description -match 'icon=(\w+)') { $style = $Matches[1] }
  if ($l.Description -match 'color=([0-9A-Fa-f]{6})') { $color = $Matches[1] }
  $pinned = Test-DefaultDir $dir   # made by 0.1.0, which named the default folder
  if ($pinned -or (-not $dir -and $l.Description -match 'account=default')) { $dir = Get-DefaultDir }
  $name = [IO.Path]::GetFileNameWithoutExtension($lnk).Substring(7)
  if (-not $color) { $color = Default-Color $name }
  New-Object PSObject -Property @{
    Path = $lnk; Name = $name; Target = $l.TargetPath; Dir = $dir; PinnedDefault = $pinned
    Style = $style; Color = $color; Icon = ($l.IconLocation -replace ',-?\d+$', '')
  }
}

function Write-Launcher([string]$lnk, [string]$target, [string]$dir, [string]$style, [string]$color, [string]$icon) {
  $l = Shortcut $lnk
  $l.TargetPath = $target
  $isDefault = Test-DefaultDir $dir
  $l.Arguments = if ($isDefault) { '' } else { "--user-data-dir=`"$dir`"" }
  $l.WorkingDirectory = Split-Path -Parent $target
  $l.Description = "$MARKER | icon=$style | color=$color$(if ($isDefault) { ' | account=default' })"
  if ($icon) { $l.IconLocation = "$icon,0" }
  $l.Save()
}

function Get-Launchers {
  if (-not (Test-Path -LiteralPath $APPS_DIR -PathType Container)) { return }
  Get-ChildItem -LiteralPath $APPS_DIR -Filter 'Claude *.lnk' -File | Sort-Object Name |
    Where-Object { Test-Ours $_.FullName } | ForEach-Object { $_.FullName }
}

function Need-Ours([string]$n) {
  $lnk = Lnk-Path $n
  if (-not (Test-Ours $lnk)) { Die "no launcher made by this tool at '$lnk'" }
  $lnk
}

# --- Icons ----------------------------------------------------------------------------------------
# Only the picture you choose or the claude.exe on this PC is read; this tool ships no Anthropic artwork.

# The largest picture in an .ico file. PNG frames are decoded here: Windows PowerShell 5.1 runs .NET Framework in a
# compatibility mode whose Icon class refuses them ("Requested range extends past the end of the array").
function Read-IconBitmap([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $best = 0; $bw = 0
  for ($i = 0; $i -lt [BitConverter]::ToUInt16($b, 4); $i++) {
    $w = [int]$b[6 + 16 * $i]; if ($w -eq 0) { $w = 256 }
    if ($w -gt $bw) { $bw = $w; $best = $i }
  }
  $len = [BitConverter]::ToInt32($b, 6 + 16 * $best + 8); $off = [BitConverter]::ToInt32($b, 6 + 16 * $best + 12)
  if ($b[$off] -eq 0x89 -and $b[$off + 1] -eq 0x50) {   # \x89PNG
    $img = [System.Drawing.Image]::FromStream((New-Object IO.MemoryStream -ArgumentList $b, $off, $len))
    return (New-Object System.Drawing.Bitmap -ArgumentList $img)
  }
  (New-Object System.Drawing.Icon -ArgumentList $path, $bw, $bw).ToBitmap()
}

function Get-ClaudeBitmap([string]$exe) {
  if ((Norm $exe) -eq (Norm $ALIAS)) {   # the alias itself has no icon
    try {
      $assets = Join-Path (Get-AppxPackage -Name Claude | Select-Object -First 1).InstallLocation 'assets'
      return (New-Object System.Drawing.Bitmap -ArgumentList (Join-Path $assets 'Square44x44Logo.targetsize-256_altform-unplated.png'))
    } catch { }
  }
  $ico = Join-Path (Split-Path -Parent $exe) 'app.ico'   # Squirrel installs keep the app icon here at full size
  if (Test-Path -LiteralPath $ico) { try { return (Read-IconBitmap $ico) } catch { } }
  try {   # the 256 px icon inside claude.exe; ExtractAssociatedIcon below only gives 32 px
    if (-not ('CmdShellIcon' -as [type])) {
      Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class CmdShellIcon {
  [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
  public static extern int SHDefExtractIcon(string file, int index, uint flags, out IntPtr large, out IntPtr small, uint sizes);
}
'@
    }
    $large = [IntPtr]::Zero; $small = [IntPtr]::Zero
    if ([CmdShellIcon]::SHDefExtractIcon($exe, 0, 0, [ref]$large, [ref]$small, 256 + (16 -shl 16)) -eq 0 -and $large -ne [IntPtr]::Zero) {
      $bmp = [System.Drawing.Icon]::FromHandle($large).ToBitmap()
      if ($bmp.Width -ge 128) { return $bmp }
    }
  } catch { }
  $i = [System.Drawing.Icon]::ExtractAssociatedIcon($exe)
  if ($i) { return $i.ToBitmap() }
  $null
}

function New-RoundRect([single]$x, [single]$y, [single]$w, [single]$r) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = 2 * $r
  $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
  $p.AddArc($x + $w - $d, $y + $w - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $w - $d, $d, $d, 90, 90)
  $p.CloseFigure(); $p
}

function Draw-Letter($g, [string]$letter, [single]$size, [single]$cx, [single]$cy) {
  $font = New-Object System.Drawing.Font -ArgumentList 'Segoe UI', $size, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
  $fmt = New-Object System.Drawing.StringFormat
  $fmt.Alignment = 'Center'; $fmt.LineAlignment = 'Center'
  $rect = New-Object System.Drawing.RectangleF -ArgumentList ($cx - $size), ($cy - $size), (2 * $size), (2 * $size)
  $g.DrawString($letter, $font, [System.Drawing.Brushes]::White, $rect, $fmt)
}

# Draw STYLE (letter, claude or image) at 256, 48, 32 and 16 px and write them as one .ico (PNG entries).
function Make-Icon([string]$style, [string]$letter, [string]$hex, [string]$src) {
  Add-Type -AssemblyName System.Drawing
  $n = [Convert]::ToInt32($hex, 16)
  $color = [System.Drawing.Color]::FromArgb(255, ($n -shr 16) -band 255, ($n -shr 8) -band 255, $n -band 255)
  $picture = $null
  if ($style -eq 'claude') { $picture = Get-ClaudeBitmap $src }
  if ($style -eq 'image') { $picture = [System.Drawing.Image]::FromFile($src) }
  if ($style -ne 'letter' -and -not $picture) { return $null }
  $sizes = 256, 48, 32, 16
  $pngs = @()
  foreach ($s in $sizes) {
    $bmp = New-Object System.Drawing.Bitmap -ArgumentList $s, $s
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'
    $g.PixelOffsetMode = 'HighQuality'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $brush = New-Object System.Drawing.SolidBrush -ArgumentList $color
    if ($style -eq 'letter') {
      $m = [single]($s * 0.04)
      $g.FillPath($brush, (New-RoundRect $m $m ($s - 2 * $m) ([single]($s * 0.2))))
      Draw-Letter $g $letter ([single]($s * 0.56)) ([single]($s / 2)) ([single]($s * 0.52))
    } else {
      $fit = if ($style -eq 'claude') { $s } else { $s * 0.92 }
      $scale = $fit / [Math]::Max($picture.Width, $picture.Height)
      $dw = $picture.Width * $scale; $dh = $picture.Height * $scale
      $g.DrawImage($picture, [single](($s - $dw) / 2), [single](($s - $dh) / 2), [single]$dw, [single]$dh)
      if ($style -eq 'claude') { # a letter badge in the lower right corner, so each account is easy to tell apart
        $g.FillEllipse([System.Drawing.Brushes]::White, [single]($s * 0.53), [single]($s * 0.53), [single]($s * 0.45), [single]($s * 0.45))
        $g.FillEllipse($brush, [single]($s * 0.55), [single]($s * 0.55), [single]($s * 0.41), [single]($s * 0.41))
        Draw-Letter $g $letter ([single]($s * 0.27)) ([single]($s * 0.755)) ([single]($s * 0.77))
      }
    }
    $g.Dispose()
    $ms = New-Object IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    $pngs += , $ms.ToArray()
  }
  if ($picture) { $picture.Dispose() }
  $out = New-Object IO.MemoryStream
  $w = New-Object IO.BinaryWriter -ArgumentList $out
  $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$pngs.Count)
  $offset = 6 + 16 * $pngs.Count
  for ($i = 0; $i -lt $pngs.Count; $i++) {
    $w.Write([byte]($sizes[$i] % 256)); $w.Write([byte]($sizes[$i] % 256)); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$pngs[$i].Length); $w.Write([uint32]$offset)
    $offset += $pngs[$i].Length
  }
  foreach ($p in $pngs) { $w.Write([byte[]]$p) }
  $w.Flush()
  , $out.ToArray()
}

# Draw the icon and save it under a name that changes with its content, so Explorer's icon cache never shows
# an old one. Returns the .ico path, or nothing (with a note) when no icon could be drawn.
function Draw-Icon([string]$name, [string]$style, [string]$color, [string]$pic) {
  $letter = $name.Substring(0, 1).ToUpperInvariant()
  $src = $pic
  if ($style -eq 'claude') {
    $src = Find-Claude
    if (-not $src) { Say 'note: claude.exe not found, so the icon is a coloured letter'; return (Draw-Icon $name 'letter' $color '') }
  }
  $bytes = $null
  try { $bytes = Make-Icon $style $letter $color $src } catch { $bytes = $null }
  if (-not $bytes -and $style -eq 'claude') { Say 'note: could not read the Claude icon, so the icon is a coloured letter'; return (Draw-Icon $name 'letter' $color '') }
  if (-not $bytes) { Say 'note: could not draw an icon; the launcher works without one'; return $null }
  $sha = New-Object Security.Cryptography.SHA1Managed
  $hash = ([BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '').Substring(0, 8).ToLowerInvariant()
  New-Item -ItemType Directory -Force -Path $ICONS_DIR | Out-Null
  $path = Join-Path $ICONS_DIR "$(Slug $name)-$hash.ico"
  [IO.File]::WriteAllBytes($path, $bytes)
  $path
}

function Remove-OldIcon([string]$old, [string]$new) {
  if ($old -and $old -ne $new -and (Norm $old).StartsWith((Norm $ICONS_DIR) + '\') -and (Test-Path -LiteralPath $old)) {
    Remove-Item -LiteralPath $old -Force
  }
}

# --icon VALUE -> @(STYLE, PICTURE); a picture is checked before anything is created.
function Parse-Icon([string]$v) {
  if ($v -eq 'letter' -or $v -eq 'claude') { return @($v, '') }
  if (-not $v) { Die '--icon takes letter, claude or the path of a picture' }
  if (-not (Test-Path -LiteralPath $v -PathType Leaf)) { Die "--icon: no such picture '$v' (or use letter or claude)" }
  $full = (Resolve-Path -LiteralPath $v).ProviderPath
  try { Add-Type -AssemblyName System.Drawing; ([System.Drawing.Image]::FromFile($full)).Dispose() }
  catch { Die "--icon: '$v' is not a picture Windows can read" }
  @('image', $full)
}

# --- Processes ------------------------------------------------------------------------------------

function Get-DataDirArg([string]$cmd) {
  if ($cmd -match '"--user-data-dir=([^"]*)"') { return $Matches[1] }
  if ($cmd -match '--user-data-dir="([^"]*)"') { return $Matches[1] }
  if ($cmd -match '--user-data-dir=(\S+)') { return $Matches[1] }
  $null
}

# The packaged Claude runs from ...\WindowsApps\Claude_VERSION_..., on whichever drive Windows put it. CMD_PACKAGE_DIR
# is for the tests: it limits this to their stand-in, so they can never close the real Claude.
function Test-PackagedExe([string]$exe) {
  if ($exe -notmatch ('\\windowsapps\\claude_[^\\]+__' + $FAMILY.Split('_')[1] + '\\app\\claude\.exe$')) { return $false }
  if ($env:CMD_PACKAGE_DIR) { return $exe.StartsWith((Norm $env:CMD_PACKAGE_DIR) + '\') }
  Test-Path -LiteralPath $ALIAS
}

# Main Claude Desktop processes (helpers carry --type= and close with their main process). Only claude.exe files
# inside a Claude Desktop folder count, so the Claude Code CLI (also claude.exe) is never mistaken for an account.
function Get-ClaudeProcs {
  $roots = @(@(Find-Claude) + @(Get-Launchers | ForEach-Object { (Shortcut $_).TargetPath }) |
      Where-Object { $_ } | ForEach-Object { (Norm (Split-Path -Parent $_)) + '\' } | Sort-Object -Unique)
  @(Get-CimInstance Win32_Process -Filter "Name='claude.exe'" | Where-Object {
      $exe = Norm $_.ExecutablePath
      $_.CommandLine -and $_.CommandLine -notmatch '\s"?--type=' -and $exe -and
      (@($roots | Where-Object { $exe.StartsWith($_) }).Count -gt 0 -or (Test-PackagedExe $exe))
    })
}

function Get-AccountPids([string]$dir, $procs) {
  $want = Norm $dir
  $isDefault = Test-DefaultDir $dir
  foreach ($p in @($procs)) {
    if (-not $p) { continue }   # an empty result arrives as $null
    $d = Get-DataDirArg $p.CommandLine
    # The default account also runs when Claude is opened the normal way, with no flag at all.
    if (($d -and (Norm $d) -eq $want) -or ($isDefault -and (-not $d -or (Test-DefaultDir $d)))) { [int]$p.ProcessId }
  }
}

function Has-Window([int]$i) { $p = Get-Process -Id $i -ErrorAction SilentlyContinue; [bool]$p -and $p.MainWindowHandle -ne [IntPtr]::Zero }
function Still-Running($pids) { foreach ($i in @($pids)) { if ($i -and (Get-Process -Id $i -ErrorAction SilentlyContinue)) { $i } } }

# --- Commands -------------------------------------------------------------------------------------

function Cmd-Add([string[]]$a) {
  $name = ''; $default = $false; $color = ''; $icon = 'letter'; $pic = ''
  for ($i = 0; $i -lt $a.Count; $i++) {
    $x = $a[$i]
    if ($x -eq '--default') { $default = $true }
    elseif ($x -eq '--color') { $i++; $color = [string]$a[$i] }
    elseif ($x -eq '--icon') { $i++; $r = Parse-Icon ([string]$a[$i]); $icon = $r[0]; $pic = $r[1] }
    elseif ($x -eq '-h' -or $x -eq '--help') { Show-Usage; return }
    elseif ($x.StartsWith('-')) { Die "unknown option: $x" }
    elseif ($name) { Die 'one name at a time (quote names with spaces)' }
    else { $name = $x }
  }
  if (-not $name) { Die 'usage: claude-multi-desktop add NAME [--default] [--icon ICON] [--color HEX]' }
  Check-Name $name
  $claude = Need-Claude
  $color = $color.TrimStart('#')
  if (-not $color) { $color = Default-Color $name }
  Check-Color $color

  $lnk = Lnk-Path $name
  if (Test-Path -LiteralPath $lnk) { Die "'$lnk' already exists (remove it first)" }
  $dir = if ($default) { Get-DefaultDir } else { Get-AccountDir $name }
  foreach ($o in @(Get-Launchers)) {
    if ((Norm (Read-Launcher $o).Dir) -eq (Norm $dir)) { Die "'$o' already opens that account" }
  }
  New-Item -ItemType Directory -Force -Path $APPS_DIR | Out-Null
  if (-not $default) { New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dir) | Out-Null }
  $ico = Draw-Icon $name $icon $color $pic
  Write-Launcher $lnk $claude $dir $icon $color $ico

  Say "Created  $lnk"
  Say "Account  $(Show-Path $dir)"
  if ($default) { Say 'This launcher opens the account you already use, even while other accounts are open.' }
  else {
    Say "Next: claude-multi-desktop open `"$name`"   (or find `"Claude $name`" in Start) and sign in with the other account."
    Say 'Sign in there with "Continue with email", and open the emailed link on your phone: it shows a code to type into that window.'
    Say 'Google sign-in does not work here: Windows sends its "Open Claude" link to your main account.'
  }
}

function Cmd-Icon([string[]]$a) {
  $name = ''; $icon = ''; $pic = ''; $color = ''
  for ($i = 0; $i -lt $a.Count; $i++) {
    $x = $a[$i]
    if ($x -eq '--color') { $i++; $color = [string]$a[$i] }
    elseif ($x -eq '--icon') { $i++; $r = Parse-Icon ([string]$a[$i]); $icon = $r[0]; $pic = $r[1] }
    elseif ($x.StartsWith('-')) { Die "unknown option: $x" }
    elseif ($name) { Die 'one name at a time (quote names with spaces)' }
    else { $name = $x }
  }
  if (-not $name -or (-not $icon -and -not $color)) {
    Die 'usage: claude-multi-desktop icon NAME [--icon letter|claude|C:\path\to\image] [--color HEX]'
  }
  $lnk = Need-Ours $name
  $r = Read-Launcher $lnk
  $color = $color.TrimStart('#'); if ($color) { Check-Color $color } else { $color = $r.Color }
  if (-not $icon) {
    if ($r.Style -eq 'image') { Die 'a picture icon has no colour; use --icon letter or --icon claude with --color' }
    $icon = $r.Style
  }
  $ico = Draw-Icon $r.Name $icon $color $pic
  Write-Launcher $lnk $r.Target $r.Dir $icon $color $ico
  Remove-OldIcon $r.Icon $ico
  Say "New icon for $lnk"
  Say 'If a pinned taskbar or Start tile still shows the old one, unpin the launcher and pin it again.'
}

function Cmd-Rename([string[]]$a) {
  if ($a.Count -ne 2) { Die 'usage: claude-multi-desktop rename NAME NEW-NAME' }
  $old = $a[0]; $new = $a[1]
  Check-Name $new
  $from = Lnk-Path $old; $to = Lnk-Path $new
  if (-not (Test-Ours $from)) { Die "no launcher made by this tool at '$from'" }
  if ($from -ceq $to) { Die 'the new name is the same as the old one' }
  if ((Test-Path -LiteralPath $to) -and $old -ne $new) { Die "'$to' already exists" }   # -ne ignores case: a case change is fine
  $r = Read-Launcher $from
  Move-Item -LiteralPath $from -Destination "$to.tmp-rename"   # two steps, so a change of case also works
  Move-Item -LiteralPath "$to.tmp-rename" -Destination $to
  $ico = $r.Icon
  if ($r.Style -ne 'image') { $ico = Draw-Icon $new $r.Style $r.Color '' }
  Write-Launcher $to $r.Target $r.Dir $r.Style $r.Color $ico
  Remove-OldIcon $r.Icon $ico
  Say "Renamed  $from"
  Say "     to  $to"
  Say "Account  $(Show-Path $r.Dir) (unchanged, so its sign-in and chats are kept)"
  Say 'If the old launcher was pinned to the taskbar or Start, pin the new one.'
}

function Cmd-List([string[]]$a) {
  $ls = @(Get-Launchers)
  if ($a.Count -gt 0 -and $a[0] -eq '--names') { foreach ($l in $ls) { Say (Read-Launcher $l).Name }; return }
  $procs = Get-ClaudeProcs
  Say ('{0,-22} {1,-6} {2}' -f 'LAUNCHER', 'STATE', 'ACCOUNT FOLDER')
  $broken = $false
  foreach ($l in $ls) {
    $r = Read-Launcher $l
    if (@(Get-AccountPids $r.Dir $procs).Count -gt 0) { $state = 'open' }
    elseif (-not (Test-Claude $r.Target)) { $state = 'broken'; $broken = $true }
    else { $state = '-' }
    Say ('{0,-22} {1,-6} {2}' -f "Claude $($r.Name)", $state, (Show-Path $r.Dir))
  }
  if ($ls.Count -eq 0) { Say '(no launchers yet: claude-multi-desktop add Work)' }
  if ($broken) { Say 'A broken launcher opens a claude.exe that is no longer there. Repair it: claude-multi-desktop doctor --fix' }
}

function Cmd-Open([string[]]$a) {
  if ($a.Count -lt 1) { Die 'usage: claude-multi-desktop open NAME' }
  $lnk = Lnk-Path $a[0]
  if (-not (Test-Path -LiteralPath $lnk)) { Die "no launcher named '$($a[0])' (see: claude-multi-desktop list)" }
  Start-Process -FilePath $lnk
}

# Ask Claude in one account, several, or every account to quit (as closing its window does), and wait until each has
# closed. Quit every account before updating Claude Desktop: the update may not install while another account is open.
function Cmd-Quit([string[]]$a) {
  $all = $false; $force = $false; $names = @()
  foreach ($x in $a) {
    if ($x -eq '--all' -or $x -eq '-a') { $all = $true }
    elseif ($x -eq '--force') { $force = $true }
    elseif ($x.StartsWith('-')) { Die "unknown option: $x" }
    else { $names += $x }
  }
  $secs = 20
  if ($env:CMD_QUIT_WAIT) {
    if ($env:CMD_QUIT_WAIT -notmatch '^\d+$') { Die 'CMD_QUIT_WAIT must be a number of seconds' }
    $secs = [int]$env:CMD_QUIT_WAIT
  }
  $targets = @()
  if ($all -and $names.Count -eq 0) {
    foreach ($l in @(Get-Launchers)) { $r = Read-Launcher $l; $targets += New-Object PSObject -Property @{ Label = "Claude $($r.Name)"; Dir = $r.Dir } }
    # Claude opened the normal way uses the default folder, whether or not a launcher points at it.
    if (-not @($targets | Where-Object { Test-DefaultDir $_.Dir }).Count) {
      $targets += New-Object PSObject -Property @{ Label = 'Claude (default account)'; Dir = (Get-DefaultDir) }
    }
  } elseif (-not $all -and $names.Count -gt 0) {
    foreach ($n in $names) {
      $lnk = Lnk-Path $n
      if (-not (Test-Ours $lnk)) { Die "no launcher named '$n' (see: claude-multi-desktop list)" }
      $targets += New-Object PSObject -Property @{ Label = "Claude $n"; Dir = (Read-Launcher $lnk).Dir }
    }
  } else { Die 'usage: claude-multi-desktop quit NAME...   or   claude-multi-desktop quit --all' }

  # taskkill without /F sends WM_CLOSE: Claude saves its state and closes its windows, as clicking X does.
  $procs = Get-ClaudeProcs; $every = @()
  foreach ($t in $targets) {
    $t | Add-Member -NotePropertyName Pids -NotePropertyValue @(Get-AccountPids $t.Dir $procs)
    foreach ($p in $t.Pids) { & cmd.exe /c "taskkill /PID $p >nul 2>&1" }
    $every += $t.Pids
  }
  # Claude Desktop on Windows hides to the tray when its window closes and keeps running. A process that is still
  # alive with no visible window is in the tray, not asking anything, so waiting longer is pointless.
  $start = Get-Date; $deadline = $start.AddSeconds($secs)
  while ((Get-Date) -lt $deadline) {
    $alive = @(Still-Running $every)
    if ($alive.Count -eq 0) { break }
    if (((Get-Date) - $start).TotalSeconds -ge 3 -and @($alive | Where-Object { Has-Window $_ }).Count -eq 0) { break }
    Start-Sleep -Milliseconds 200
  }

  $alive = @(Still-Running $every); $closed = $false; $stuck = $false
  foreach ($t in $targets) {
    if ($t.Pids.Count -eq 0) { if (-not $all) { Say "Not open $($t.Label)" }; continue }
    $left = @($t.Pids | Where-Object { $alive -contains $_ })
    if ($left.Count -eq 0) { $closed = $true; Say "Quit     $($t.Label)" }
    elseif (@($left | Where-Object { Has-Window $_ }).Count -eq 0) {   # its window closed; it only sits in the tray
      foreach ($p in $left) { Stop-Process -Id $p -Force -ErrorAction SilentlyContinue }
      $closed = $true; Say "Quit     $($t.Label) (its window closed; ended it in the tray)"
    } elseif ($force) {
      foreach ($p in $left) { Stop-Process -Id $p -Force -ErrorAction SilentlyContinue }
      $closed = $true; Say "Forced   $($t.Label): ended after ${secs}s"
    } else { $stuck = $true; Say "Running  $($t.Label): still open after ${secs}s" }
  }
  if ($all -and -not $closed -and -not $stuck) { Say 'No Claude window was open.' }
  if ($stuck) { Die 'a window may be asking you something (unsaved work, a running task); answer it and run quit again, or add --force' }
}

function Report([string]$k, [string]$m) { Say ('  {0,-7} {1}' -f $k, $m) }

# Check every launcher and what it relies on. With --fix, repair what is safe to repair: a launcher whose claude.exe
# has moved is pointed at the claude.exe found now, a missing icon is drawn again. Account folders are never changed.
function Cmd-Doctor([string[]]$a) {
  $fix = $false
  if ($a.Count -gt 0) { if ($a[0] -eq '--fix') { $fix = $true } else { Die 'usage: claude-multi-desktop doctor [--fix]' } }
  $problems = 0; $fixable = $false; $fixed = 0; $seen = @{}

  $claude = Find-Claude
  if ($claude) { Report 'ok' "Claude Desktop at $claude" }
  else { $problems++; Report 'PROBLEM' "Claude Desktop $NOT_FOUND" }
  if (Test-Path -LiteralPath $CLAUDE_HOME -PathType Container) { Report 'ok' "Claude Code settings at $CLAUDE_HOME, shared by every account" }
  else { Report 'note' "no $CLAUDE_HOME yet; Claude Code makes it the first time it runs" }

  foreach ($l in @(Get-Launchers)) {
    $r = Read-Launcher $l; $label = "Claude $($r.Name)"; $issues = $false
    if (-not $r.Dir -or -not $r.Target) {
      $problems++; Report 'PROBLEM' "${label}: the launcher is damaged; remove it and add it again (its account folder is kept)"; continue
    }
    if (-not (Test-Claude $r.Target)) {
      $issues = $true
      if ($fix -and $claude) {
        Write-Launcher $l $claude $r.Dir $r.Style $r.Color ''; $fixed++
        Report 'fixed' "${label}: opened $($r.Target), which is gone; now opens $claude"
      } else {
        $problems++; if ($claude) { $fixable = $true }
        Report 'PROBLEM' "${label}: opens $($r.Target), which is not there"
      }
    }
    elseif ($r.PinnedDefault -and (Test-Packaged)) {   # that folder is not the one this Claude uses any more
      $issues = $true
      if ($fix) { Write-Launcher $l $claude $r.Dir $r.Style $r.Color ''; $fixed++; Report 'fixed' "${label}: now opens the account Claude itself opens" }
      else { $problems++; $fixable = $true; Report 'PROBLEM' "${label}: opens the folder an older Claude used, so it would start signed out" }
    }
    if ((Test-Packaged) -and (Get-PackageCopy $r.Dir)) {
      Report 'note' "$label keeps its data in %APPDATA%, which Windows stores inside the Claude package; uninstalling Claude deletes it"
    }
    $key = Norm $r.Dir
    if ($seen.ContainsKey($key)) { $issues = $true; $problems++; Report 'PROBLEM' "$label and $($seen[$key]) open the same account; remove one of them" }
    else { $seen[$key] = $label }
    if (-not $issues) { Report 'ok' "$label opens $(Show-Path $r.Dir)" }
    if ((Test-Claude $r.Target) -and $claude -and (Norm $r.Target) -ne (Norm $claude)) { Report 'note' "$label starts $($r.Target), not $claude" }
    if (-not (Test-Path -LiteralPath $r.Dir)) { Report 'note' "$label has not been opened yet; its folder is made the first time it opens" }
    if (-not $r.Icon -or -not (Test-Path -LiteralPath $r.Icon)) {
      if ($r.Style -eq 'image') { Report 'note' "$label has no icon; give it one: claude-multi-desktop icon `"$($r.Name)`" --icon C:\path\to\picture" }
      elseif ($fix) {
        $ico = Draw-Icon $r.Name $r.Style $r.Color ''
        if ($ico) { Write-Launcher $l (Shortcut $l).TargetPath $r.Dir $r.Style $r.Color $ico; $fixed++; Report 'fixed' "${label}: its icon was missing and is drawn again" }
        else { Report 'note' "$label has no icon and none could be drawn; the launcher works without one" }
      } else { Report 'note' "$label has no icon (doctor --fix draws it again)" }
    }
  }

  # Folders whose launcher was removed still hold a sign-in and chats; adding the launcher again brings them back.
  foreach ($d in @(Get-AccountFolders)) {
    $n = $d.Name.Substring(7)
    if ($n -cnotmatch '^[A-Za-z0-9][A-Za-z0-9 _-]{0,29}$' -or $n -match '[- ]?3p$') { continue }
    if ($seen.ContainsKey((Norm $d.FullName))) { continue }
    if (Test-Path -LiteralPath (Lnk-Path $n)) { Report 'note' "$(Show-Path $d.FullName) keeps a sign-in and chats but no launcher opens it" }
    else { Report 'note' "$(Show-Path $d.FullName) keeps a sign-in and chats but has no launcher; bring it back: claude-multi-desktop add `"$n`"" }
  }

  Say ''
  if ($problems -gt 0) {
    Say "$problems problem(s) found."
    if ($fixable) { Say 'Repair what can be repaired: claude-multi-desktop doctor --fix' }
    exit 1
  }
  if ($fixed -gt 0) { Say "Fixed $fixed problem(s); nothing else to fix." } else { Say 'No problems found.' }
}

function Cmd-Remove([string[]]$a) {
  $name = ''; $del = $false; $yes = $false
  foreach ($x in $a) {
    if ($x -eq '--delete-data') { $del = $true }
    elseif ($x -eq '--yes' -or $x -eq '-y') { $yes = $true }
    elseif ($x.StartsWith('-')) { Die "unknown option: $x" }
    else { $name = $x }
  }
  if (-not $name) { Die 'usage: claude-multi-desktop remove NAME [--delete-data]' }
  $lnk = Need-Ours $name
  $r = Read-Launcher $lnk
  $dir = $r.Dir
  if ($del) {   # check before anything is removed, so a refusal leaves the launcher in place
    if (Test-DefaultDir $dir) { Die 'refusing to delete your default Claude folder' }
    if (-not @($SUPPORT, $PACKAGED_ROOT | Where-Object { (Norm $dir).StartsWith((Norm (Join-Path $_ 'Claude-'))) }).Count) { Die "refusing to delete '$dir': not a folder this tool creates" }
    if (@(Get-AccountPids $dir (Get-ClaudeProcs)).Count -gt 0) { Die 'that account is still open; quit its window and run remove again' }
    if (-not $yes) {
      $reply = Read-Host "Delete $dir (sign-in and chats of `"$name`")? Type the name to confirm"
      if ($reply -ne $name) { Die 'nothing was removed or deleted' }
    }
  }
  Remove-Item -LiteralPath $lnk -Force
  Remove-OldIcon $r.Icon ''
  Say "Removed  $lnk"
  if (-not $del) { Say "Kept the account folder $(Show-Path $dir) (sign-in and chats). Add --delete-data to delete it."; return }
  $found = $false
  foreach ($d in @($dir) + @(Get-PackageCopy $dir)) {   # both, or a sign-in would survive inside the Claude package
    if (-not $d -or -not (Test-Path -LiteralPath $d)) { continue }
    Remove-Item -LiteralPath $d -Recurse -Force; $found = $true
    Say "Deleted  $(Show-Path $d)"
  }
  if (-not $found) { Say "Nothing to delete at $(Show-Path $dir)" }
}

# Which account folder a Claude Code session started from (Claude Desktop records its sessions there).
function Profile-Of([string]$hostId) {
  $h = $hostId -replace '^local_', ''
  if (-not $h) { return 'terminal' }
  $dirs = @(Get-DefaultDirs) + @(Get-AccountFolders | ForEach-Object { $_.FullName; Get-PackageCopy $_.FullName })
  foreach ($d in $dirs) {
    $s = Join-Path $d 'claude-code-sessions'
    if (-not (Test-Path -LiteralPath $s -PathType Container)) { continue }
    $hit = Get-ChildItem -LiteralPath $s -Recurse -File | Select-String -SimpleMatch -Pattern $h -List | Select-Object -First 1
    if ($hit) { if (Test-DefaultDir $d) { return 'default' }; return (Split-Path -Leaf $d).Substring(7) }
  }
  '?'
}

function Cmd-Peers {
  $dir = Join-Path $CLAUDE_HOME 'sessions'
  if (-not (Test-Path -LiteralPath $dir -PathType Container)) { Die "no Claude Code sessions folder at $dir" }
  $rows = @()
  foreach ($f in @(Get-ChildItem -LiteralPath $dir -Filter '*.json' -File)) {
    $procId = $f.BaseName
    if ($procId -notmatch '^\d+$' -or -not (Get-Process -Id ([int]$procId) -ErrorAction SilentlyContinue)) { continue }
    try { $d = [IO.File]::ReadAllText($f.FullName) | ConvertFrom-Json } catch { continue }
    $clean = { param($v) ([string]$v) -replace '[\t\r\n]', ' ' }
    $rows += New-Object PSObject -Property @{
      Account = (Profile-Of (& $clean $d.hostSessionId)); Status = (& $clean $d.status); Name = (& $clean $d.name)
    }
  }
  if ($rows.Count -eq 0) { Say 'No Claude Code sessions are running.'; return }
  Say ('{0,-14} {1,-6} {2}' -f 'ACCOUNT', 'STATUS', 'SESSION')
  foreach ($r in ($rows | Sort-Object Account)) {
    $st = if ($r.Status) { $r.Status } else { '-' }; $nm = if ($r.Name) { $r.Name } else { '(unnamed)' }
    Say ('{0,-14} {1,-6} {2}' -f $r.Account, $st, $nm)
  }
  Say ''
  Say 'Sessions in different accounts can message each other: ask Claude to list the other sessions and send one a message.'
}

# --- Main -----------------------------------------------------------------------------------------

if ([Environment]::OSVersion.Platform -ne 'Win32NT') { Die 'Claude Desktop launchers need Windows (on a Mac, use the original claude-multi-desktop)' }
$argv = @($args)
$cmd = 'help'; if ($argv.Count -gt 0) { $cmd = [string]$argv[0] }
# Not "$rest = if (...) {...}": an if-expression unrolls a one-element array into a bare string.
[string[]]$rest = @(); if ($argv.Count -gt 1) { $rest = $argv[1..($argv.Count - 1)] }
switch -exact ($cmd) {
  'add' { Cmd-Add $rest }
  { $_ -eq 'list' -or $_ -eq 'ls' } { Cmd-List $rest }
  'icon' { Cmd-Icon $rest }
  { $_ -eq 'rename' -or $_ -eq 'mv' } { Cmd-Rename $rest }
  'open' { Cmd-Open $rest }
  'quit' { Cmd-Quit $rest }
  'doctor' { Cmd-Doctor $rest }
  'peers' { Cmd-Peers }
  { $_ -eq 'remove' -or $_ -eq 'rm' } { Cmd-Remove $rest }
  { $_ -eq 'version' -or $_ -eq '--version' -or $_ -eq '-v' } { Say "claude-multi-desktop $VERSION (Windows)" }
  { $_ -eq 'help' -or $_ -eq '--help' -or $_ -eq '-h' } { Show-Usage }
  default { Show-Usage; exit 2 }
}
exit 0
