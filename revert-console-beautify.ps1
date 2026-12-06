# =============================================================================
#  一键还原：撤销本次 cmd / PowerShell 美化
#  用法：右键“使用 PowerShell 运行”，或
#        powershell -ExecutionPolicy Bypass -File .\revert-console-beautify.ps1
# =============================================================================

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backup = Join-Path $root 'backup'

Write-Host '==> 1/5 还原 PowerShell 配置文件' -ForegroundColor Cyan
$profilePath = Join-Path $HOME 'Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1'
$backupProfile = Join-Path $backup 'Microsoft.PowerShell_profile.ps1.bak'
if (Test-Path -LiteralPath $backupProfile) {
    Copy-Item -LiteralPath $backupProfile -Destination $profilePath -Force
    Write-Host "    已恢复 $profilePath"
} else {
    # 没有备份时，仅移除美化块
    if (Test-Path -LiteralPath $profilePath) {
        $text = Get-Content -LiteralPath $profilePath -Raw
        $pattern = '(?s)\r?\n?# >>> PSBeautify managed block >>>.*?# <<< PSBeautify managed block <<<\r?\n?'
        $text = [regex]::Replace($text, $pattern, '')
        [IO.File]::WriteAllText($profilePath, $text, (New-Object System.Text.UTF8Encoding($true)))
        Write-Host '    已从 profile 中移除美化块（保留 uv 镜像配置）'
    }
}

Write-Host '==> 2/5 删除美化引擎与背景模糊工具' -ForegroundColor Cyan
$engine = Join-Path $HOME 'Documents\WindowsPowerShell\ps-beautify.ps1'
if (Test-Path -LiteralPath $engine) { Remove-Item -LiteralPath $engine -Force; Write-Host '    已删除 ps-beautify.ps1' }
$helper = Join-Path $HOME 'conhost-acrylic.exe'
if (Test-Path -LiteralPath $helper) { Remove-Item -LiteralPath $helper -Force; Write-Host '    已删除 conhost-acrylic.exe（背景模糊工具）' }

Write-Host '==> 3/5 关闭 cmd AutoRun' -ForegroundColor Cyan
$cmdKey = 'HKCU:\Software\Microsoft\Command Processor'
$cur = (Get-ItemProperty -Path $cmdKey -Name AutoRun -ErrorAction SilentlyContinue).AutoRun
if ($cur -and $cur -match 'cmd-beautify\.cmd') {
    Remove-ItemProperty -Path $cmdKey -Name AutoRun -Force
    Write-Host '    已移除 AutoRun'
} else { Write-Host '    AutoRun 未被本工具修改，跳过' }
$cmdScript = Join-Path $HOME 'cmd-beautify.cmd'
if (Test-Path -LiteralPath $cmdScript) { Remove-Item -LiteralPath $cmdScript -Force; Write-Host '    已删除 cmd-beautify.cmd' }

Write-Host '==> 4/5 还原控制台注册表（字体 / 配色 / 透明度）' -ForegroundColor Cyan
$regBackup = Join-Path $backup 'HKCU-Console.reg'
if (Test-Path -LiteralPath $regBackup) {
    & reg.exe import $regBackup | Out-Null
    Write-Host '    已导入 HKCU\Console 备份'
} else { Write-Host '    未找到注册表备份，跳过' }

# 备份文件中不含子键的 WindowAlpha，reg import 不会删除多余值；
# 这里把美化时写入的半透明值从子键清除（主键已由 reg import 恢复为 255 不透明）
$consoleKey = 'HKCU:\Console'
Get-ChildItem -Path $consoleKey | ForEach-Object {
    if ((Get-ItemProperty -Path $_.PSPath -Name WindowAlpha -ErrorAction SilentlyContinue)) {
        Remove-ItemProperty -Path $_.PSPath -Name WindowAlpha -Force
        Write-Host "    已清除子键半透明：$($_.PSChildName)"
    }
}

Write-Host '==> 5/5 卸载本次安装的字体（可选）' -ForegroundColor Cyan
$fontKey = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
$fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$props = (Get-ItemProperty -Path $fontKey).PSObject.Properties |
         Where-Object { $_.Name -match '^(JetBrains Mono|CaskaydiaCove Nerd Font)' }
foreach ($p in $props) {
    Remove-ItemProperty -Path $fontKey -Name $p.Name -Force
    $file = Split-Path -Leaf $p.Value
    $target = Join-Path $fontDir $file
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue }
    Write-Host "    已卸载：$($p.Name)"
}
if (-not $props) { Write-Host '    没有需要卸载的字体' }

Write-Host ''
Write-Host '完成。请关闭所有已打开的 cmd / PowerShell 窗口，重新打开即恢复原样。' -ForegroundColor Green
Write-Host '背景模糊是运行时效果：旧窗口重开即消失，无需额外步骤。' -ForegroundColor Yellow
Write-Host '提示：PSReadLine 2.3.6 若也要移除，请删除目录 ' -NoNewline
Write-Host (Join-Path $HOME 'Documents\WindowsPowerShell\Modules\PSReadLine') -ForegroundColor Yellow