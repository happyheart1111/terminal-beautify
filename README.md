# 终端美化 · CMD / PowerShell

为这台机器（Windows 10 IoT Enterprise LTSC 21H2 · 中文 zh-CN）配置的 **cmd + Windows PowerShell 5.1** 终端外观与交互增强。

> 所有改动都在 **当前用户（HKCU / 用户目录）** 范围内，不需要管理员权限。
> 一次性全部撤销：运行 [revert-console-beautify.ps1](revert-console-beautify.ps1)。

## 效果

**Windows PowerShell**

![PowerShell](screenshots/powershell.png)

带语法高亮的输入行：

![语法高亮](screenshots/powershell-syntax.png)

**命令提示符 (cmd)**

![cmd](screenshots/cmd.png)

**背景半透明 + 高斯模糊**（仅背景模糊，文字与窗口边框保持完全不透明，可透过窗口看到壁纸的模糊影像）：

![cmd 半透明模糊](screenshots/cmd-acrylic.png)

![PowerShell 半透明模糊](screenshots/powershell-acrylic.png)

---

## 改了什么

| 项目 | 之前 | 现在 |
| --- | --- | --- |
| 控制台字体 | Lucida Console | **Caskaydia Cove Nerd Font**（Cascadia 字形 + Nerd Font 图标） |
| 备选字体 | — | **JetBrains Mono**（已安装，可随时切换） |
| 配色 | 经典黑底白字 | **One Dark**（`#282C34` 背景 + 16 色重映射） |
| ANSI 颜色 | 关闭 | 开启（`VirtualTerminalLevel = 1`） |
| 代码页 | 936 (GBK) | **65001 (UTF-8)**，中文 / emoji / 制表符不再乱码 |
| cmd 提示符 | `C:\path>` | `紫色路径  灰色时间 绿色 >` |
| PS 提示符 | `PS C:\path>` | 两行状态栏，箭头随上条命令成败变色 |
| PS 语法高亮 | 无 | **PSReadLine 2.3.6** 彩色高亮 + 历史预测 |
| cmd 快捷宏 | 无 | `ll` `la` `..` `gs` `ga` `gc` `gp` `myip` 等 |
| PS 快捷命令 | 无 | `ll` `la` `mkcd` `touch` `unzip` `pubip` `..` `...` |
| 窗口背景 | 不透明 | **半透明 + 高斯模糊**（`conhost-acrylic.exe`，默认 63% 不透明度，仅背景） |
| 文字/边框 | 不透明 | 保持**完全不透明**（模糊只作用于背景层） |

---

## 文件

| 文件 | 作用 |
| --- | --- |
| [ps-beautify.ps1](ps-beautify.ps1) | PowerShell 美化引擎（提示符 / 高亮 / 别名 / 欢迎横幅 / 背景模糊） |
| [cmd-beautify.cmd](cmd-beautify.cmd) | cmd 美化启动脚本（提示符 / doskey 宏 / UTF-8 / 背景模糊） |
| [conhost-acrylic.exe](conhost-acrylic.exe) | 背景高斯模糊工具（基于 DWM 亚克力效果） |
| [windows-terminal-settings.json](windows-terminal-settings.json) | Windows Terminal 配置模板（One Dark / Dracula + CaskaydiaCove） |
| [revert-console-beautify.ps1](revert-console-beautify.ps1) | 一键还原 |
| [backup/](backup) | 改动前的原始配置备份 |

实际生效位置：

```
%USERPROFILE%\Documents\WindowsPowerShell\ps-beautify.ps1          ← PS 引擎
%USERPROFILE%\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1   ← 加载入口（保留原 uv 镜像块）
%USERPROFILE%\cmd-beautify.cmd                                     ← cmd 启动脚本
%USERPROFILE%\conhost-acrylic.exe                                  ← 背景模糊工具
HKCU\Software\Microsoft\Command Processor\AutoRun                  ← 指向 cmd 脚本
HKCU\Console 及两个 powershell.exe 子键                             ← 字体 / 配色 / VT
```

---

## 使用

**重新打开** 一个 cmd 或 PowerShell 窗口即可看到效果（已打开的窗口不会变）。

### PowerShell

| 命令 | 说明 |
| --- | --- |
| `help-keys` | 查看所有快捷键 |
| `help-tips` | 查看常用命令 |
| `ll` / `la` | 列目录 / 含隐藏文件 |
| `mkcd <dir>` | 建目录并进入 |
| `touch <file>` | 新建文件或刷新时间 |
| `unzip <zip> [dst]` | 解压 |
| `..` / `...` | 上一级 / 上两级 |
| `pubip` | 查公网 IP |

快捷键：`Tab` 菜单补全 · `↑/↓` 前缀搜历史 · `F2` 切换预测 · `F7` 历史菜单 · `Ctrl+K/U/W` 行编辑 · `Ctrl+←/→` 按词跳转。

### cmd

| 宏 | 说明 |
| --- | --- |
| `ll` / `la` / `ls` | 列目录 |
| `..` / `...` | 上一级 / 上两级 |
| `gs` `ga` `gc` `gp` `gl` `gd` `gco` | Git 简写 |
| `myip` / `ports` / `ps` / `kill` | 网络与进程 |

---

## 自定义

- **换配色**：编辑 [ps-beautify.ps1](ps-beautify.ps1) 顶部的 `$global:PSBeautify.Color`。
- **临时关横幅**：`$env:DSH_NO_BANNER = '1'`（写进 profile 可永久生效）。
- **整体禁用美化**：`$env:PSBEAUTIFY_DISABLED = '1'`。
- **换字体**：把 `HKCU\Console\FaceName` 改成 `JetBrains Mono`（已装好）。
- **改 cmd 提示符**：编辑 `%USERPROFILE%\cmd-beautify.cmd` 里的 `prompt` 行。
- **改 cmd 宏**：编辑同一个文件底部的 `doskey` 行，保存后用 `doskey /reinstall` 或重开窗口。
- **调背景模糊强度**：背景模糊是 DWM 亚克力效果，由 `conhost-acrylic.exe` 控制：
  ```powershell
  # 手动应用/关闭（在对应 cmd / PowerShell 窗口内执行）
  & "$env:USERPROFILE\conhost-acrylic.exe" -state 4     # 开：高斯模糊 + 63% 不透明
  & "$env:USERPROFILE\conhost-acrylic.exe" -state 0     # 关：恢复不透明
  # 自定义底色（AABBGGRR 十六进制：A=不透明度，BBGGRR=底色）
  & "$env:USERPROFILE\conhost-acrylic.exe" -state 4 -tint A0282834
  ```
  说明：`A0` = 63% 不透明；`00` = 全透明；`FF` = 完全不透明（纯模糊无透感）。`282834` 是 One Dark 底色。

- **拖动窗口流畅（默认已开启）**：cmd / PowerShell 每次开窗，看守进程都带 `-watch` 参数后台运行——
  拖动窗口时临时关闭模糊（鼠标光标实时跟随窗口，不卡顿），停稳后自动恢复模糊；窗口关闭后看守自动退出，不占资源。
  驱动原理：用 `SetWinEventHook`（`EVENT_SYSTEM_MOVESIZESTART/END`）检测拖动——**开始瞬间关闭模糊、结束瞬间恢复**，拖动中即使停顿也保持不透明（不闪烁）；再以 ~100ms 轮询作兜底（覆盖程序化移动等不触发事件的场景）。
  手动测试可用：
  ```powershell
  Start-Process "$env:USERPROFILE\conhost-acrylic.exe" -ArgumentList '-watch'
  ```

- **源码**：[src/conhost-acrylic.cs](src/conhost-acrylic.cs) 是 `conhost-acrylic.exe` 的完整 C# 源码，含全部命令行参数与实现说明。重编译（无需 Visual Studio，.NET Framework 即可）：
  ```powershell
  Add-Type -TypeDefinition (Get-Content .\src\conhost-acrylic.cs -Raw) `
           -OutputAssembly "$env:USERPROFILE\conhost-acrylic.exe" -OutputType ConsoleApplication
  ```

---

## Windows Terminal（可选）

本机未安装 Windows Terminal。若之后安装，把 [windows-terminal-settings.json](windows-terminal-settings.json) 合并到：

```
%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json
```

模板含：One Dark / One Dark Soft / Dracula 三套配色、CaskaydiaCove Nerd Font、96% 亚克力透明、120×36 初始窗口、cmd 与 PowerShell 两个 profile。

---

## 还原

```powershell
powershell -ExecutionPolicy Bypass -File .\revert-console-beautify.ps1
```

依次：恢复 profile → 删除美化引擎与 `conhost-acrylic.exe` → 移除 AutoRun → 导入注册表备份 → 卸载本次安装的字体。

背景模糊是运行时效果（窗口打开时注入），还原脚本删除启动挂载后，**重新打开**的 cmd / PowerShell 即恢复不透明；已打开的窗口需关闭重开。
