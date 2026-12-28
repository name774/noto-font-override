#Requires -Version 5.1
<#
.SYNOPSIS
    apply-noto-sans-jp.ps1 で変更した WindowMetrics と FontLink(SystemLink) を
    初回バックアップ時の状態へ復元するスクリプトです。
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

$backupDir = Join-Path $PSScriptRoot "backup"
$wmBackupFile = Join-Path $backupDir "WindowMetrics_backup.reg"
$slBackupFile = Join-Path $backupDir "SystemLink_backup.reg"

if (-not (Test-Path -LiteralPath $wmBackupFile) -or -not (Test-Path -LiteralPath $slBackupFile)) {
    Write-Host "[エラー] バックアップファイルが見つかりません。" -ForegroundColor Red
    Write-Host "確認先フォルダ: $backupDir" -ForegroundColor Yellow
    exit 1
}

Write-Host "[1/2] WindowMetrics をバックアップから復元しています..." -ForegroundColor Cyan
& reg.exe import $wmBackupFile
if ($LASTEXITCODE -ne 0) { throw "WindowMetrics の復元に失敗しました。" }

Write-Host "[2/2] FontLink\SystemLink をバックアップから復元しています..." -ForegroundColor Cyan
& reg.exe import $slBackupFile
if ($LASTEXITCODE -ne 0) { throw "SystemLink の復元に失敗しました。" }

Write-Host ""
Write-Host "[完了] 元のフォント設定への復元が終わりました。" -ForegroundColor Green
Write-Host "変更を反映するには、WindowsからサインアウトするかPCを再起動してください。" -ForegroundColor Yellow
