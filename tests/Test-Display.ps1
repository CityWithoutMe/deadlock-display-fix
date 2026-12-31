#requires -Version 5.1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$scriptFile = Join-Path (Split-Path -Parent $PSScriptRoot) 'DeadlockDisplay.ps1'
$tempBase = [IO.Path]::GetTempPath()
$root = Join-Path $tempBase ("ddf-test-" + [guid]::NewGuid().ToString('N'))
$cfg = Join-Path $root 'userdata\123\1422450\local\cfg'
$file = Join-Path $cfg 'video.txt'
$params = @{ SteamPath = $root; Width = 2560; Height = 1440; Yes = $true }
$utf8 = [Text.UTF8Encoding]::new($false)
$example = @'
"video.cfg"
{
    "setting.defaultres" "1920"
    "setting.defaultresheight" "1080"
    "setting.fullscreen" "1"
    "setting.nowindowborder" "0"
    "setting.refreshrate_numerator" "240"
    "setting.refreshrate_denominator" "1"
    "setting.fullscreen_min_on_focus_loss" "1"
    "unrelated" "123"
}
'@
function Assert-True($Condition, $Label) {
    if (!$Condition) { throw "FAIL: $Label" }
    Write-Host "PASS: $Label"
}
function Test-Rejected($Label, [scriptblock]$Action) {
    $prior = (Get-FileHash -LiteralPath $file).Hash
    $before = @(Get-ChildItem -LiteralPath $cfg -File).Count
    $failed = $false
    try { & $Action 6>$null } catch { $failed = $true }
    Assert-True ($failed -and $prior -eq (Get-FileHash -LiteralPath $file).Hash -and
        $before -eq @(Get-ChildItem -LiteralPath $cfg -File).Count) $Label
}
try {
    $null = [IO.Directory]::CreateDirectory($cfg)
    $crlf = ($example -replace '\r?\n', "`r`n") + "`r`n"
    [IO.File]::WriteAllText($file, $crlf, $utf8)
    $original = (Get-FileHash -LiteralPath $file).Hash
    & $scriptFile @params 6>$null
    Assert-True ($original -eq (Get-FileHash -LiteralPath $file).Hash -and
        @(Get-ChildItem -LiteralPath $cfg).Count -eq 1) 'preview does not write'
    Test-Rejected 'refuse writes while game is running' {
        function Get-Process { param($Name, $ErrorAction) return $Name -eq 'deadlock' }
        & $scriptFile @params -Mode Borderless
    }

    & $scriptFile @params -Mode Borderless 6>$null
    $expected = $crlf.Replace('"1920"', '"2560"').Replace('"1080"', '"1440"').Replace(
        'fullscreen" "1"', 'fullscreen" "0"').Replace('nowindowborder" "0"', 'nowindowborder" "1"').Replace(
        '"240"', '"0"').Replace('denominator" "1"', 'denominator" "0"')
    Assert-True ([IO.File]::ReadAllText($file) -ceq $expected) 'borderless edits only six numbers, preserving CRLF'
    $backups = @(Get-ChildItem -LiteralPath $cfg -Filter '*.bak')
    Assert-True ($backups.Count -eq 1 -and (Get-FileHash -LiteralPath $backups[0].FullName).Hash -eq $original) 'byte-identical backup'
    & $scriptFile @params -Mode Borderless 6>$null
    Assert-True (@(Get-ChildItem -LiteralPath $cfg -Filter '*.bak').Count -eq 1) 'no extra backup on repeated run'
    & $scriptFile @params -Mode Window 6>$null
    $window = $expected.Replace('"2560"', '"1280"').Replace('"1440"', '"720"').Replace('nowindowborder" "1"', 'nowindowborder" "0"')
    Assert-True ([IO.File]::ReadAllText($file) -ceq $window) 'recovery window'
    Test-Rejected 'unattended restore requires a name' { & $scriptFile @params -Mode Restore }
    Test-Rejected 'reject backup outside cfg' { & $scriptFile @params -Mode Restore -BackupName '..\test.bak' }
    & $scriptFile @params -Mode Restore -BackupName $backups[0].Name 6>$null
    Assert-True ($original -eq (Get-FileHash -LiteralPath $file).Hash -and
        @(Get-ChildItem -LiteralPath $cfg -Filter '*.bak').Count -eq 3) 'restore plus backup of previous state'

    [IO.File]::WriteAllText($file, $crlf.Replace('setting.defaultres"', 'unexpected"'), $utf8)
    Test-Rejected 'reject missing field' { & $scriptFile @params -Mode Borderless }
    [IO.File]::WriteAllText($file, $crlf + '"setting.defaultres" "100"', $utf8)
    Test-Rejected 'reject duplicate field' { & $scriptFile @params -Mode Borderless }
    [IO.File]::WriteAllText($file, $crlf.Replace('"1920"', '"oops"'), $utf8)
    Test-Rejected 'reject nonnumeric field' { & $scriptFile @params -Mode Window }
    [IO.File]::WriteAllText($file, $crlf.Replace("`r", ''), [Text.UTF8Encoding]::new($true))
    Test-Rejected 'reject partial resolution' { & $scriptFile -SteamPath $root -Width 2560 -Mode Borderless -Yes }
    $other = Join-Path $root 'userdata\456\1422450\local\cfg'
    $null = [IO.Directory]::CreateDirectory($other)
    $otherFile = Join-Path $other 'video.txt'
    [IO.File]::Copy($file, $otherFile)
    $otherHash = (Get-FileHash -LiteralPath $otherFile).Hash
    Test-Rejected 'never guess between accounts' { & $scriptFile @params -Mode Window }
    & $scriptFile @params -Mode Borderless -AccountId '123' 6>$null
    $bytes = [IO.File]::ReadAllBytes($file)
    Assert-True ($bytes[0] -eq 239 -and [IO.File]::ReadAllText($file) -ceq $expected.Replace("`r", '') -and
        (Get-FileHash -LiteralPath $otherFile).Hash -eq $otherHash) 'preserve UTF-8 BOM, LF and separate account'
} finally {
    if ((Split-Path -Leaf $root) -match '^ddf-test-[0-9a-f]{32}$' -and
        [IO.Path]::GetFullPath($root).StartsWith([IO.Path]::GetFullPath($tempBase)) -and
        (Test-Path -LiteralPath $root)) {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
