# Deadlock Display Fix

**Windows · Steam · Deadlock**　|　[English](#english)　|　[下载最新版 ZIP](https://github.com/CityWithoutMe/deadlock-display-fix/releases/latest/download/Deadlock-Display-Fix.zip)

启动 Deadlock 后，外接显示器黑屏、提示「无信号」或「输入不支持」，退出游戏后画面恢复？这个小工具可以把游戏切换到主屏分辨率的无边框窗口，清除游戏中保存的指定刷新率。

在一次实际排查中，Steam 已经传入 `-windowed`，但游戏的 `video.txt` 仍保留全屏和 240 Hz 设置。直接修改这些字段后，1280×720 普通窗口和 2560×1440 无边框都成功显示。这个案例无法证明所有黑屏的原因相同。如果 Windows 桌面也没有信号，请先检查显示连接。

## 快速使用

1. 完全退出 Deadlock。确认 Windows 桌面能正常显示，目标显示器已设为主屏。先记录原来的 Steam 启动选项。
2. [下载 ZIP](https://github.com/CityWithoutMe/deadlock-display-fix/releases/latest/download/Deadlock-Display-Fix.zip)，解压全部文件。查看脚本后双击 **Start.cmd**，无需安装模块。
3. 选择 **1** 使用主屏分辨率。如果想先看改动，选 **4**。有多个账号时，按 Steam `userdata` 目录中的数字选择对应账号。
4. 核对文件路径和预期数值，输入 **y** 确认。已经符合目标设置时不会重复写入。
5. 在 Steam 库中右键 Deadlock → 属性 → 通用 → 启动选项。将原有的显示模式、分辨率和刷新率参数换成工具输出的那一行。移除冲突的 `-fullscreen`、`-freq`、`-refresh` 和 `-autoconfig`，保留无关参数。重新启动游戏。

| 选择 | 用途 | Steam 参数示例 |
| --- | --- | --- |
| 1 | 主屏分辨率无边框，示例为 1440p | `-windowed -noborder -w 2560 -h 1440` |
| 2 | 仍然黑屏时，退回 720p 普通窗口 | `-windowed -w 1280 -h 720` |
| 3 | 从本工具生成的备份还原 | 单独恢复之前记录的 Steam 参数 |
| 4 | 只预览模式 1 的改动 | 不写入文件 |

**工具不会编辑 Steam 启动选项。** 请同步更新启动选项，避免旧参数覆盖视频设置。使用模式 2 恢复画面后，可以再试模式 1。

## 文件和还原

工具只定位 Steam 安装目录下的 `userdata\<账号数字目录>\1422450\local\cfg\video.txt`。游戏安装在其他盘也可以。需要已运行过游戏并生成该文件。

- 设置 `setting.defaultres`、`setting.defaultresheight`、`setting.fullscreen` 和 `setting.nowindowborder`。将 `setting.refreshrate_numerator` 与 `setting.refreshrate_denominator` 都设为 0，清除指定刷新率。
- 每次内容变化时，在同一目录生成 `video.txt.ddf-日期-时间-小数秒.bak`。还原也会备份还原前的文件。模式 3 只识别本工具的备份。
- 游戏正在运行、字段缺失或重复、数字格式异常时停止写入。不会关闭进程、改动显卡驱动、修改 Windows 显示设置、安装服务或上传数据。
- 需要 Windows PowerShell 5.1 或 PowerShell 7 和配置目录写入权限。若系统阻止执行下载的脚本，请先检查来源、代码和发布页校验值，并遵守本机脚本策略。无需永久更改执行策略。

## English

[Download the ZIP](https://github.com/CityWithoutMe/deadlock-display-fix/releases/latest/download/Deadlock-Display-Fix.zip) · [Latest release](https://github.com/CityWithoutMe/deadlock-display-fix/releases/latest)

This Windows utility helps when an external monitor loses signal as Deadlock opens and the desktop works again when the game closes. It resets the game's saved refresh override and switches the game to a window. It cannot repair a cable, monitor or driver fault.

1. Exit Deadlock, make the target display primary in Windows and save a copy of your Steam launch options.
2. Extract the ZIP, review the scripts and run **Start.cmd**. Choose **1** for borderless at the primary desktop resolution, **2** for a 1280×720 recovery window, **3** to restore a backup, or **4** to preview without writing. Select the correct Steam account if asked.
3. Review the path and values. Enter **y** to apply. Each change saves the previous file beside `video.txt`, including during restore.
4. In **Steam → Library → Deadlock → Properties → General → Launch Options**, replace conflicting display options with the line printed by the tool. Keep unrelated options. Restore the old launch options manually if rolling back.

The tool edits six numeric fields in `Steam\userdata\<account>\1422450\local\cfg\video.txt`. It leaves Steam settings, drivers and Windows display settings alone. It needs a writable config created by the game. No network or administrator access is required by the script itself.

### PowerShell

Run inside the extracted folder. Without a mode, the script previews the changes. Omit `-Yes` to confirm interactively. Specify both dimensions to override automatic detection. Use `-SteamPath` for the Steam client directory and `-AccountId` for a numeric userdata folder when needed.

```powershell
.\DeadlockDisplay.ps1
.\DeadlockDisplay.ps1 -Mode Borderless -Width 2560 -Height 1440
.\DeadlockDisplay.ps1 -Mode Window
.\DeadlockDisplay.ps1 -Mode Restore
```

For unattended restore, provide `-BackupName` with the exact filename and `-Yes`. The tool only offers backups it created in the selected account's config directory.

### Tests

From the repository root, run `.\tests\Test-Display.ps1` in Windows PowerShell 5.1 or PowerShell 7 with Deadlock closed. Tests use a temporary synthetic Steam directory. The release ZIP includes the launcher, script and this guide. Tests are in the source repository.

Community project. No affiliation with Valve.
