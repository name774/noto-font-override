#Requires -Version 5.1
<#
.SYNOPSIS
    WindowsのUIフォント設定(WindowMetrics)およびFontLink(SystemLink)を
    Noto Sans JP に切り替えるスクリプトです。
    初回実行時に現在のレジストリ状態を自動的にバックアップします。
.NOTES
    管理者権限のPowerShellで実行してください。
    反映にはサインアウトまたはPCの再起動が必要です。
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# 管理者権限の確認
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[エラー] このスクリプトは管理者権限で実行する必要があります。" -ForegroundColor Red
    Write-Host "PowerShellを「管理者として実行」で開き直してから再実行してください。" -ForegroundColor Yellow
    exit 1
}

# 置換先フォントの定義
$targetFontName = "Noto Sans JP"
$targetFontFile = "NotoSansJP-VF.ttf"
$targetFontPath = Join-Path $env:WINDIR "Fonts\$targetFontFile"
$targetLinkEntry = "$targetFontFile,$targetFontName"

# 対象フォントファイルの存在確認
if (-not (Test-Path -LiteralPath $targetFontPath)) {
    Write-Host "[エラー] システムフォントが見つかりません: $targetFontPath" -ForegroundColor Red
    Write-Host "Noto Sans JP が C:\Windows\Fonts にインストールされているか確認してください。" -ForegroundColor Yellow
    exit 1
}

# 初回バックアップの作成（既存のオリジナルバックアップは上書きしない）
$backupDir = Join-Path $PSScriptRoot "backup"
$wmBackupFile = Join-Path $backupDir "WindowMetrics_backup.reg"
$slBackupFile = Join-Path $backupDir "SystemLink_backup.reg"

if (-not (Test-Path -LiteralPath $backupDir)) {
    New-Item -ItemType Directory -Path $backupDir | Out-Null
}

if (-not (Test-Path -LiteralPath $wmBackupFile)) {
    Write-Host "[1/3] WindowMetrics のバックアップを作成しています..." -ForegroundColor Cyan
    & reg.exe export "HKCU\Control Panel\Desktop\WindowMetrics" $wmBackupFile /y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "WindowMetrics のバックアップに失敗しました。" }
} else {
    Write-Host "[1/3] 既存の WindowMetrics バックアップを保持します: $wmBackupFile" -ForegroundColor DarkGray
}

if (-not (Test-Path -LiteralPath $slBackupFile)) {
    Write-Host "[1/3] SystemLink のバックアップを作成しています..." -ForegroundColor Cyan
    & reg.exe export "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\FontLink\SystemLink" $slBackupFile /y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "SystemLink のバックアップに失敗しました。" }
} else {
    Write-Host "[1/3] 既存の SystemLink バックアップを保持します: $slBackupFile" -ForegroundColor DarkGray
}

# WindowMetrics のフォント名書き換え (LOGFONTW 構造体のオフセット28以降を置換)
Write-Host "[2/3] WindowMetrics のUIフォントを '$targetFontName' に変更しています..." -ForegroundColor Cyan
$wmPath = "HKCU:\Control Panel\Desktop\WindowMetrics"
$wmFontKeys = @("MessageFont", "CaptionFont", "MenuFont", "StatusFont", "SmCaptionFont")
$wmProps = Get-ItemProperty -Path $wmPath

$faceNameBytes = [System.Text.Encoding]::Unicode.GetBytes($targetFontName)
if ($faceNameBytes.Length -gt 62) {
    throw "フォント名が長すぎます (LOGFONTWの上限は31文字です): $targetFontName"
}

foreach ($key in $wmFontKeys) {
    $raw = $wmProps.$key
    if ($null -eq $raw -or $raw.Length -lt 92) {
        Write-Host "  - $key : スキップ (データ形式が想定外です)" -ForegroundColor Yellow
        continue
    }

    $updated = New-Object byte[] $raw.Length
    # 先頭28バイト (フォントサイズ・太さ等のメトリクス情報) をそのままコピー
    [System.Array]::Copy($raw, 0, $updated, 0, 28)
    # オフセット28以降に新しいフォント名 (UTF-16LE、残りはゼロ埋め) を書き込み
    [System.Array]::Copy($faceNameBytes, 0, $updated, 28, $faceNameBytes.Length)

    Set-ItemProperty -Path $wmPath -Name $key -Value $updated -Type Binary
    Write-Host "  - $key -> $targetFontName" -ForegroundColor Green
}

# FontLink\SystemLink の書き換え
Write-Host "[3/3] FontLink\SystemLink の日本語フォールバックを '$targetLinkEntry' に変更しています..." -ForegroundColor Cyan
$slPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\FontLink\SystemLink"
$slKey = Get-Item -Path $slPath
$valueNames = $slKey.GetValueNames()

$exactTargets = @("Tahoma", "Microsoft Sans Serif", "Lucida Sans Unicode")
$updatedCount = 0

foreach ($name in $valueNames) {
    $isTarget = ($name -like "Segoe UI*") -or ($exactTargets -contains $name)
    if (-not $isTarget) {
        continue
    }

    $currentValues = $slKey.GetValue($name)
    if ($null -eq $currentValues -or -not ($currentValues -is [string[]])) {
        continue
    }

    $newList = New-Object System.Collections.Generic.List[string]
    $inserted = $false

    foreach ($entry in $currentValues) {
        # 既存の Meiryo UI / Yu Gothic UI / 既に挿入済みの Noto Sans JP エントリを除外
        if ($entry -match "(?i)(Meiryo UI|Yu Gothic UI|NotoSansJP-VF\.ttf)") {
            continue
        }

        if ($entry -match "(?i)^TAHOMA\.TTF,Tahoma$") {
            # Tahoma の直後に Noto Sans JP を配置
            $newList.Add($entry)
            if (-not $inserted) {
                $newList.Add($targetLinkEntry)
                $inserted = $true
            }
        } else {
            if (-not $inserted) {
                # Tahoma が先頭にないキーは先頭に配置
                $newList.Add($targetLinkEntry)
                $inserted = $true
            }
            $newList.Add($entry)
        }
    }

    if (-not $inserted) {
        $newList.Add($targetLinkEntry)
    }

    Set-ItemProperty -Path $slPath -Name $name -Value $newList.ToArray() -Type MultiString
    $updatedCount++
}

Write-Host "  - 合計 $updatedCount 件の SystemLink エントリを更新しました。" -ForegroundColor Green
Write-Host ""
Write-Host "[完了] 設定の適用が終わりました。" -ForegroundColor Green
Write-Host "変更を反映するには、WindowsからサインアウトするかPCを再起動してください。" -ForegroundColor Yellow
Write-Host "元に戻したい場合は、同じフォルダの restore-default-fonts.ps1 を管理者権限で実行してください。" -ForegroundColor Cyan
