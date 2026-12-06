# =============================================================================
#  PowerShell 美化引擎  ·  One Dark 主题
#  Windows PowerShell 5.1 / PowerShell 7+ 通用 · 版本 1.0.0
#  由 Microsoft.PowerShell_profile.ps1 自动点源；内部全部 try/catch，绝不打断会话。
#  临时关闭横幅: $env:DSH_NO_BANNER=1
#  彻底还原:     运行同目录的 revert-console-beautify.ps1
# =============================================================================

$global:PSBeautify = @{
    Version = '1.0.0'
    Esc     = [char]27
    Color   = @{
        # One Dark 调色板
        Text   = "$([char]27)[38;2;215;218;224m"
        Dim    = "$([char]27)[38;2;92;99;112m"
        Accent = "$([char]27)[38;2;198;120;221m"
        Info   = "$([char]27)[38;2;97;175;239m"
        Ok     = "$([char]27)[38;2;152;195;121m"
        Warn   = "$([char]27)[38;2;229;192;123m"
        Err    = "$([char]27)[38;2;224;108;117m"
        Bold   = "$([char]27)[1m"
        Reset  = "$([char]27)[0m"
    }
}

# ---------------------------------------------------------------- 环境初始化 ---
function global:Initialize-PSBeautify {
    # 1) UTF-8：中文不乱码、emoji 与制表符正常
    try {
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        [Console]::OutputEncoding = $utf8
        [Console]::InputEncoding  = $utf8
        $global:OutputEncoding    = $utf8
        $env:PYTHONIOENCODING     = 'utf-8'
        $env:PYTHONUTF8           = '1'
    } catch { }

    # 2) 常用别名（已存在则不覆盖）
    $map = @{
        ll = 'Get-ChildItem'; ls = 'Get-ChildItem'; md = 'New-Item'
        which = 'Get-Command'; grep = 'Select-String'
        pwd = 'Get-Location'; h = 'Get-History'; c = 'Clear-Host'
    }
    foreach ($k in $map.Keys) {
        if (-not (Get-Alias -Name $k -ErrorAction SilentlyContinue)) {
            Set-Alias -Name $k -Value $map[$k] -Scope Global -ErrorAction SilentlyContinue
        }
    }
}

# -------------------------------------------------------------- 便捷小函数 ---
function global:la { Get-ChildItem -Force @args }

# ------------------------------------------------------------- 亚克力模糊 ---
# 仅背景高斯模糊 + 半透明, 文字与边框保持不透明 (依赖 conhost-acrylic.exe)
# watch 模式: 后台守卫——拖动窗口时临时关闭模糊(拖动流畅), 停稳后自动恢复
function global:Initialize-PSBeautifyAcrylic {
    $exe = Join-Path $env:USERPROFILE 'conhost-acrylic.exe'
    if (-not (Test-Path -LiteralPath $exe)) { return }   # helper 缺失则静默跳过
    try {
        # -NoNewWindow: 继承当前控制台(GetConsoleWindow 才拿得到本窗口), 后台运行不阻塞 profile;
        # helper 在 watch 内部会 FreeConsole 脱离, 不会拖住 exit
        Start-Process -FilePath $exe -ArgumentList '-watch' -NoNewWindow | Out-Null
    } catch { }
}
function global:Disable-PSBeautifyAcrylic {
    $exe = Join-Path $env:USERPROFILE 'conhost-acrylic.exe'
    if (-not (Test-Path -LiteralPath $exe)) { return }
    try { & $exe -state 0 | Out-Null } catch { }
}

function global:.. { Set-Location .. }
function global:... { Set-Location ..\.. }
function global:mkcd {
    param([Parameter(Mandatory, ValueFromRemainingArguments)][string[]]$Path)
    $p = $Path -join ' '
    New-Item -ItemType Directory -Force -Path $p | Out-Null
    Set-Location $p
}
function global:touch {
    param([Parameter(ValueFromRemainingArguments)][string[]]$Path)
    foreach ($p in $Path) {
        if (Test-Path -LiteralPath $p) { (Get-Item -LiteralPath $p).LastWriteTime = Get-Date }
        else { New-Item -ItemType File -Path $p | Out-Null }
    }
}
function global:unzip {
    param([Parameter(Mandatory, Position = 0)][string]$Archive,
          [Parameter(Position = 1)][string]$Destination = '.')
    Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
    [System.IO.Compression.ZipFile]::ExtractToDirectory(
        (Resolve-Path -LiteralPath $Archive).Path, (Resolve-Path -LiteralPath $Destination).Path)
}
function global:pubip {
    try { (Invoke-RestMethod 'https://myip.ipip.net' -TimeoutSec 6).Trim() }
    catch { 'network unavailable' }
}
function global:help-keys {
    $C = $global:PSBeautify.Color
    @"
$($C.Accent)$($C.Bold)快捷键$($C.Reset)
  Tab / Shift+Tab   菜单式补全 / 反向
  Up / Down         按已输入前缀搜索历史
  F2                切换历史预测（行内 / 列表）
  F7                历史记录菜单
  Ctrl+D            删除字符；空行时退出
  Ctrl+K / Ctrl+U   删到行尾 / 删整行
  Ctrl+W            删除前一个单词
  Ctrl+Z / Ctrl+Y   撤销 / 重做
  Ctrl+← / Ctrl+→   按单词跳转
  Ctrl+L            清屏
"@ | Write-Host
}
function global:help-tips {
    $C = $global:PSBeautify.Color
    @"
$($C.Accent)$($C.Bold)常用命令$($C.Reset)
  ll | la           列表 / 含隐藏文件
  mkcd <dir>        建目录并进入
  touch <file>      新建文件或刷新修改时间
  unzip <zip> [dst] 解压
  ..  ...           上一级 / 上两级
  pubip             查看公网 IP
  Get-ChildItem -Directory | Sort-Object Length -Descending
  Get-Process | Sort-Object CPU -Descending | Select-Object -First 10
"@ | Write-Host
}

# ------------------------------------------------------------ PSReadLine 配置 ---
function global:Initialize-PSBeautifyReadLine {
    if ($Host.Name -ne 'ConsoleHost') { return }
    if ($env:TERM -eq 'dumb') { return }
    try { if ([Console]::IsInputRedirected) { return } } catch { }
    if (-not (Get-Module -ListAvailable -Name PSReadLine)) { return }
    try { Import-Module PSReadLine -ErrorAction Stop } catch { return }

    $C = $global:PSBeautify.Color
    # 基础选项
    try {
        Set-PSReadLineOption -EditMode Windows -ErrorAction Stop
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd -ErrorAction Stop
        Set-PSReadLineOption -HistoryNoDuplicates -ErrorAction Stop
        Set-PSReadLineOption -MaximumHistoryCount 4000 -ErrorAction Stop
        Set-PSReadLineOption -BellStyle None -ErrorAction Stop
        Set-PSReadLineOption -CompletionQueryItems 120 -ErrorAction Stop
    } catch { }
    # 2.2+ 独有：历史预测 / 行内视图 / 工具提示
    try { Set-PSReadLineOption -PredictionSource History -ErrorAction Stop } catch { }
    try { Set-PSReadLineOption -PredictionViewStyle InlineView -ErrorAction Stop } catch { }
    try { Set-PSReadLineOption -ShowToolTip -ErrorAction Stop } catch { }

    # 语法高亮（PSReadLine 2.2+ 支持 ANSI 颜色）
    try {
        Set-PSReadLineOption -Colors @{
            Default            = $C.Text
            Command            = "$([char]27)[38;2;97;175;239m"
            Parameter          = "$([char]27)[38;2;198;120;221m"
            Operator           = "$([char]27)[38;2;86;182;194m"
            Variable           = "$([char]27)[38;2;229;192;123m"
            Type               = "$([char]27)[38;2;97;175;239m"
            Number             = "$([char]27)[38;2;229;192;123m"
            String             = "$([char]27)[38;2;152;195;121m"
            Comment            = "$([char]27)[38;2;92;99;112m"
            Keyword            = "$([char]27)[38;2;198;120;221m"
            Member             = "$([char]27)[38;2;229;192;123m"
            Error              = "$([char]27)[38;2;224;108;117m"
            Emphasis           = "$([char]27)[38;2;255;255;255;1m"
            Selection          = "$([char]27)[48;2;92;99;112m"
            InlinePrediction   = "$([char]27)[38;2;92;99;112m"
            ListViewMatch      = "$([char]27)[38;2;224;108;117;1m"
            ContinuationPrompt = "$([char]27)[38;2;92;99;112m"
        } -ErrorAction Stop
    } catch { }

    # 按键绑定
    $bindings = @(
        @('Ctrl+d', 'DeleteCharOrExit'), @('Ctrl+k', 'DeleteToEndOfLine'),
        @('Ctrl+u', 'BackwardDeleteLine'), @('Ctrl+w', 'BackwardKillWord'),
        @('Ctrl+z', 'Undo'), @('Ctrl+y', 'Redo'),
        @('Ctrl+LeftArrow', 'BackwardWord'), @('Ctrl+RightArrow', 'ForwardWord'),
        @('Tab', 'MenuComplete'), @('Shift+Tab', 'MenuCompleteBackward'),
        @('F2', 'SwitchPredictionView'), @('F7', 'ShowHistory'),
        @('F1', 'ShowCommandHelp')
    )
    foreach ($b in $bindings) {
        try { Set-PSReadLineKeyHandler -Chord $b[0] -Function $b[1] -ErrorAction Stop } catch { }
    }

    # ↑ / ↓：有输入时按前缀搜历史，空行时正常翻历史
    try {
        Set-PSReadLineKeyHandler -Chord 'UpArrow' -ScriptBlock {
            $line = $null; $cursor = $null
            [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
            if ([string]::IsNullOrWhiteSpace($line)) {
                [Microsoft.PowerShell.PSConsoleReadLine]::PreviousHistory()
            } else {
                [Microsoft.PowerShell.PSConsoleReadLine]::HistorySearchBackward()
            }
        } -ErrorAction Stop
    } catch { }
    try {
        Set-PSReadLineKeyHandler -Chord 'DownArrow' -ScriptBlock {
            $line = $null; $cursor = $null
            [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
            if ([string]::IsNullOrWhiteSpace($line)) {
                [Microsoft.PowerShell.PSConsoleReadLine]::NextHistory()
            } else {
                [Microsoft.PowerShell.PSConsoleReadLine]::HistorySearchForward()
            }
        } -ErrorAction Stop
    } catch { }
}

# ---------------------------------------------------------------- Git 信息 ---
$global:PSBeautifyGit = @{ Path = $null; Stamp = [datetime]::MinValue; Info = $null }
function global:Get-PSGitInfo {
    $here = $ExecutionContext.SessionState.Path.CurrentLocation.Path
    $now = Get-Date
    if ($global:PSBeautifyGit.Path -eq $here -and ($now - $global:PSBeautifyGit.Stamp).TotalSeconds -lt 2) {
        return $global:PSBeautifyGit.Info
    }
    $info = $null
    if (Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue) {
        try {
            if ((& git rev-parse --is-inside-work-tree 2>$null) -eq 'true') {
                $branch = & git symbolic-ref --quiet --short HEAD 2>$null
                if (-not $branch) {
                    $sha = & git rev-parse --short HEAD 2>$null
                    if ($sha) { $branch = "@$sha" }
                }
                if ($branch) {
                    $dirty = [bool](& git status --porcelain --untracked-files=no 2>$null)
                    $ahead = 0; $behind = 0
                    $counts = & git rev-list --left-right --count 'HEAD...@{upstream}' 2>$null
                    if ($counts) {
                        $p = ($counts -split '\s+') | Where-Object { $_ -ne '' }
                        if ($p.Count -ge 2) { $ahead = [int]$p[0]; $behind = [int]$p[1] }
                    }
                    $info = [pscustomobject]@{
                        Branch = "$branch"; Dirty = $dirty; Ahead = $ahead; Behind = $behind
                    }
                }
            }
        } catch { $info = $null }
    }
    $global:PSBeautifyGit = @{ Path = $here; Stamp = $now; Info = $info }
    return $info
}

# ------------------------------------------------------------------- Prompt ---
function global:prompt {
    # 提示符只使用输入框安全字符：纯 ASCII + 16 色，保证任何字体/编码下都对得齐
    $C = $global:PSBeautify.Color
    $ok = $?

    # 当前路径（~ 缩写 / 过长折叠）
    $loc = $ExecutionContext.SessionState.Path.CurrentLocation
    $cwd = $loc.Path
    if ($loc.Provider.Name -ne 'FileSystem') { $cwd = "$($loc.Provider.Name)::$cwd" }
    if ($cwd.StartsWith($HOME, 'OrdinalIgnoreCase')) { $cwd = '~' + $cwd.Substring($HOME.Length) }
    if ($cwd.Length -gt 52) { $cwd = '...' + $cwd.Substring($cwd.Length - 37) }

    $isAdmin = $false
    try {
        $isAdmin = ([Security.Principal.WindowsPrincipal] `
            [Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { }

    $line = "$($C.Info)$($C.Bold)$env:USERNAME$($C.Reset)$($C.Dim)@$($C.Reset)$($C.Info)$env:COMPUTERNAME$($C.Reset)"
    if ($isAdmin) { $line += " $($C.Err)$($C.Bold)[admin]$($C.Reset)" }
    $line += " $($C.Dim)in$($C.Reset) $($C.Accent)$cwd$($C.Reset)"

    $git = Get-PSGitInfo
    if ($git) {
        if ($git.Dirty) { $gcol = $C.Warn; $mark = '*' } else { $gcol = $C.Ok; $mark = '' }
        $line += " $($C.Dim)on$($C.Reset) $gcol$($git.Branch)$mark$($C.Reset)"
        if ($git.Ahead  -gt 0) { $line += " $($C.Ok)+$($git.Ahead)$($C.Reset)" }
        if ($git.Behind -gt 0) { $line += " $($C.Warn)-$($git.Behind)$($C.Reset)" }
    }

    $arrow = if ($ok) { $C.Ok } else { $C.Err }
    $line + "`n$arrow$($C.Bold)>$($C.Reset) "
}
# --------------------------------------------------------------- 启动横幅 ---
function global:Show-PSBeautifyBanner {
    if (-not [Environment]::UserInteractive) { return }
    try { if ([Console]::IsInputRedirected) { return } } catch { }
    if ($env:DSH_NO_BANNER -eq '1') { return }

    $C = $global:PSBeautify.Color
    $ver  = $PSVersionTable.PSVersion.ToString()
    $term = if ($env:WT_SESSION) { 'Windows Terminal' }
            elseif ($env:TERM_PROGRAM) { $env:TERM_PROGRAM }
            else { 'Console Host' }
    $prl  = try { (Get-Module PSReadLine).Version.ToString() } catch { 'n/a' }

    @(
        ''
        "  $($C.Accent)$($C.Bold)❯$($C.Reset) $($C.Text)PowerShell $ver$($C.Reset)  $($C.Dim)· $term · UTF-8 · PSReadLine $prl$($C.Reset)"
        "  $($C.Dim)help-keys 看快捷键   help-tips 看常用命令$($C.Reset)"
        ''
    ) -join "`n" | Write-Host
}

# ------------------------------------------------------------------- 初始化 ---
try { Initialize-PSBeautify } catch { }
try { Initialize-PSBeautifyReadLine } catch { }
try { Initialize-PSBeautifyAcrylic } catch { }
try { Show-PSBeautifyBanner } catch { }
