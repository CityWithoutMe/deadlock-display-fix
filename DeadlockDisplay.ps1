#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Preview','Menu','Borderless','Window','Restore')]
    [string]$Mode = 'Preview',
    [string]$SteamPath,
    [string]$AccountId,
    [string]$BackupName,
    [int]$Width,
    [int]$Height,
    [switch]$Yes
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-OptionalRegistryPath($Key, $Name) {
    try { Get-ItemPropertyValue -LiteralPath $Key -Name $Name -ErrorAction Stop }
    catch { Write-Verbose "Steam path unavailable at $Key" }
}

function Get-SteamRoot {
    if ($SteamPath) { return (Get-Item -LiteralPath $SteamPath).FullName }
    $roots = @(
        (Get-OptionalRegistryPath 'HKCU:\Software\Valve\Steam' 'SteamPath')
        (Get-OptionalRegistryPath 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' 'InstallPath')
        "${env:ProgramFiles(x86)}\Steam"
    )
    foreach ($root in $roots) {
        if ($root -and (Test-Path -LiteralPath (Join-Path $root 'userdata') -PathType Container)) {
            return $root
        }
    }
    throw '找不到 Steam，请用 -SteamPath 指定 Steam 安装目录。Steam not found.'
}

function Select-Entry($Entries, $Label) {
    if ($Entries.Count -eq 1) { return $Entries[0] }
    Write-Host $Label
    for ($i = 0; $i -lt $Entries.Count; $i++) { Write-Host "[$($i + 1)] $($Entries[$i])" }
    $choice = Read-Host '请输入序号 / Select a number'
    if ($choice -notmatch '^[1-9][0-9]{0,4}$' -or [int]$choice -gt $Entries.Count) {
        throw '选择无效，未写入。Invalid selection.'
    }
    return $Entries[([int]$choice - 1)]
}

function Find-VideoConfig {
    $users = Join-Path (Get-SteamRoot) 'userdata'
    $relative = '1422450\local\cfg\video.txt'
    $ids = @(Get-ChildItem -LiteralPath $users -Directory | Where-Object {
        $_.Name -match '^[1-9][0-9]*$' -and (!$AccountId -or $_.Name -eq $AccountId) -and
        (Test-Path -LiteralPath (Join-Path $_.FullName $relative) -PathType Leaf)
    } | Select-Object -ExpandProperty Name)
    if (!$ids.Count) { throw '没有找到 Deadlock 的 video.txt。请先运行一次游戏并退出。No matching video.txt.' }
    if ($ids.Count -gt 1 -and ($Yes -or $Mode -eq 'Preview')) { throw '存在多个账号，请指定 -AccountId。Multiple accounts.' }
    $id = Select-Entry $ids '请选择 Steam userdata 数字目录 / Choose an account'
    return Join-Path (Join-Path $users $id) $relative
}

function Get-PrimaryResolution {
    # EnumDisplaySettings returns physical pixels even with Windows scaling enabled.
    if (-not ('DeadlockDisplay.Primary' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace DeadlockDisplay {
    public static class Primary {
        [DllImport("user32.dll", CharSet=CharSet.Unicode)]
        static extern bool EnumDisplaySettingsW(string device, int mode, [In,Out] byte[] devMode);
        public static int[] Size() {
            // DEVMODEW: dmSize, dmPelsWidth and dmPelsHeight.
            var data = new byte[220];
            data[68] = 220;
            if (!EnumDisplaySettingsW(null, -1, data)) throw new InvalidOperationException("Cannot read primary display.");
            return new int[] { BitConverter.ToInt32(data,172), BitConverter.ToInt32(data,176) };
        }
    }
}
'@
    }
    return [DeadlockDisplay.Primary]::Size()
}

function Assert-GameClosed {
    if (Get-Process -Name deadlock -ErrorAction SilentlyContinue) {
        throw '请完全退出 Deadlock 后再试。Close Deadlock first.'
    }
}

function Read-VideoText($File) {
    $info = Get-Item -LiteralPath $File
    if ($info.Length -gt 1MB -or ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw '拒绝处理异常文件或链接。Unexpected file or link.'
    }
    return [Text.UTF8Encoding]::new($false, $true).GetString([IO.File]::ReadAllBytes($File))
}

function Write-VideoText($File, $Old, $New) {
    if ([string]::Equals($Old, $New, [StringComparison]::Ordinal)) {
        Write-Host '已经是目标配置，无需写入。Already configured.'
        return
    }
    $temp = "$File.$([guid]::NewGuid().ToString('N')).tmp"
    $backup = "$File.ddf-$(Get-Date -Format 'yyyyMMdd-HHmmss-fffffff').bak"
    try {
        [IO.File]::WriteAllText($temp, $New, [Text.UTF8Encoding]::new($false))
        Assert-GameClosed
        if (![string]::Equals((Read-VideoText $File), $Old, [StringComparison]::Ordinal)) {
            throw '文件已被其他程序改动，请重试。Config changed. Retry.'
        }
        [IO.File]::Replace($temp, $File, $backup)
        Write-Host "备份 / Backup: $backup"
        if (![string]::Equals((Read-VideoText $File), $New, [StringComparison]::Ordinal)) {
            throw '写入后校验失败，请检查备份。Verification failed. Check the backup.'
        }
        Write-Host '已保存并校验。Saved and verified.'
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}

if ($Mode -eq 'Menu') {
    Write-Host 'Deadlock Display Fix'
    Write-Host '[1] 主屏分辨率无边框 / Borderless'
    Write-Host '[2] 1280 x 720 普通窗口 / Recovery window'
    Write-Host '[3] 从备份还原 / Restore'
    Write-Host '[4] 仅预览 / Preview'
    $Mode = switch (Read-Host '选择模式 / Choose mode') {
        '1' { 'Borderless' }
        '2' { 'Window' }
        '3' { 'Restore' }
        '4' { 'Preview' }
        default { throw '已取消。Cancelled.' }
    }
}
if ($Mode -ne 'Preview') { Assert-GameClosed }
$file = Find-VideoConfig
$old = Read-VideoText $file
Write-Host "配置 / Config: $file"
if ($Mode -eq 'Restore') {
    $dir = Split-Path -LiteralPath $file
    $names = @(Get-ChildItem -LiteralPath $dir -File | Where-Object {
        $_.Name -match '^video\.txt\.ddf-[0-9]{8}-[0-9]{6}-[0-9]{7}\.bak$' -and
        (!$BackupName -or $_.Name -eq $BackupName)
    } | Sort-Object Name -Descending | Select-Object -ExpandProperty Name)
    if (!$names.Count) { throw '找不到匹配的备份。No matching backup.' }
    if ($Yes -and !$BackupName) { throw '自动还原必须指定 -BackupName。Specify a backup.' }
    $name = Select-Entry $names '选择要还原的备份 / Select a backup'
    Write-Host "还原 / Restore: $name"
    $new = Read-VideoText (Join-Path $dir $name)
    if ($new -notmatch '"setting\.fullscreen"\s+"[01]"') { throw '备份格式异常。Invalid backup.' }
    Write-Host '请另行恢复 Steam 启动选项。Restore Steam launch options separately.'
} else {
    if ($Mode -eq 'Window') { $Width = 1280; $Height = 720; $border = '0' }
    else {
        $border = '1'
        if (!$PSBoundParameters.ContainsKey('Width') -and !$PSBoundParameters.ContainsKey('Height')) {
            $Width, $Height = Get-PrimaryResolution
        }
    }
    if ($Width -lt 640 -or $Height -lt 480 -or $Width -gt 16384 -or $Height -gt 16384) {
        throw '请确认宽度和高度。Invalid width or height.'
    }
    $settings = [ordered]@{
        'setting.defaultres' = "$Width"
        'setting.defaultresheight' = "$Height"
        'setting.fullscreen' = '0'
        'setting.nowindowborder' = $border
        'setting.refreshrate_numerator' = '0'
        'setting.refreshrate_denominator' = '0'
    }
    $new = $old
    foreach ($key in $settings.Keys) {
        $keyPattern = '(?m)^[ \t]*"' + [regex]::Escape($key) + '"'
        $pattern = $keyPattern + '[ \t]+"([0-9]+)"[ \t]*\r?$'
        $match = [regex]::Match($new, $pattern)
        if (!$match.Success -or [regex]::Matches($new, $keyPattern).Count -ne 1) {
            throw "配置格式不符，未修改。Unknown or duplicate field: $key"
        }
        $value = $match.Groups[1]
        Write-Host ("{0}: {1} -> {2}" -f $key, $value.Value, $settings[$key])
        $new = $new.Remove($value.Index, $value.Length).Insert($value.Index, $settings[$key])
    }
    $flags = if ($border -eq '1') { '-windowed -noborder' } else { '-windowed' }
    Write-Host '请在 Steam 中核对显示参数，保留其他无关参数。Check Steam launch options separately.'
    Write-Host "$flags -w $Width -h $Height" -ForegroundColor Cyan
}
if ($Mode -eq 'Preview') { Write-Host '仅预览，未写入。Preview only.'; return }
if (!$Yes -and (Read-Host '确认备份并写入？ / Back up and apply? [y/N]') -ne 'y') {
    Write-Host '已取消。Cancelled.'
    return
}
Write-VideoText $file $old $new
