# Noto Sans JP フォント置換スクリプト (noto-font-override)

## 概要

Windows 環境において、Electron アプリ・ブラウザ・IME・Win32 アプリなどの日本語表示に使われる UI フォント（`Yu Gothic UI` / `Meiryo UI`）を、システムにインストール済みの **`Noto Sans JP`** へ切り替えるための PowerShell スクリプト集です。

初回実行時に元のレジストリ設定を自動バックアップするため、いつでも元の状態に復元できます。

---

## ファイル構成

```text
<任意のフォルダ>\
├── apply-noto-sans-jp.ps1      # 設定を適用するスクリプト（初回のみ自動バックアップ）
├── restore-default-fonts.ps1   # 元のフォント設定へ復元するスクリプト
├── readme.md                   # 本ドキュメント
└── backup\                     # 初回実行時に自動作成されるオリジナル設定のバックアップ
    ├── WindowMetrics_backup.reg
    └── SystemLink_backup.reg
```

> **注意**: `backup\` フォルダ内の `.reg` ファイルは元の設定に戻すために必要です。削除しないでください。

---

## 使い方

どちらの操作も、システム全体の設定（`HKLM` レジストリ）を変更するため、**管理者権限のターミナル（PowerShell）** から実行する必要があります。

### 管理者権限のターミナルの開き方
1. スタートボタンを右クリックします。
2. **「ターミナル (管理者)」**（または **「Windows PowerShell (管理者)」**）を選択します。

---

### 1. 設定を適用する ／ もう一度効かせる

Windows の大型アップデート（機能更新プログラム等）の後でフォントが元に戻ってしまった場合も、以下の手順で再適用できます。

1. 管理者権限のターミナルで、以下のコマンドを実行します。

```powershell
powershell -ExecutionPolicy Bypass -File "<任意のフォルダ>\apply-noto-sans-jp.ps1"
```

2. `[完了]` と表示されたら、**Windows からサインアウトして再サインイン**（または **PC を再起動**）します。

> **補足**: 2回目以降の実行時は、初回に作成された `backup\` フォルダ内のバックアップファイルを上書きせずに保持します。何度再実行してもオリジナルの復元データは失われません。

---

### 2. 元の状態に戻す（復元する）

変更をすべて取り消し、適用前の Windows 標準フォント設定に戻したい場合の手順です。

1. 管理者権限のターミナルで、以下のコマンドを実行します。

```powershell
powershell -ExecutionPolicy Bypass -File "<任意のフォルダ>\restore-default-fonts.ps1"
```

2. `[完了]` と表示されたら、**Windows からサインアウトして再サインイン**（または **PC を再起動**）します。

完全に不要になった場合は、復元と再起動が完了した後に `<任意のフォルダ>` フォルダごと削除して問題ありません。

---

## このスクリプトが変更する内容（技術詳細）

### 1. システム UI フォント (`WindowMetrics`)
- **対象レジストリ**: `HKCU\Control Panel\Desktop\WindowMetrics`
- **対象項目**: `MessageFont`, `CaptionFont`, `MenuFont`, `StatusFont`, `SmCaptionFont`
- **処理内容**: 各バイナリ値（`LOGFONTW` 構造体）の先頭 28 バイト（フォントサイズや太さ等のメトリクス情報）を維持したまま、フォント名部分のみを `Noto Sans JP` に書き換えます。これにより、CSS の `system-ui` を参照するアプリや Google 日本語入力などの表示フォントが変更されます。

### 2. 日本語フォールバック先 (`FontLink\SystemLink`)
- **対象レジストリ**: `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\FontLink\SystemLink`
- **対象キー**: `Segoe UI*`（`Segoe UI Variable` 系を含む）、`Tahoma`、`Microsoft Sans Serif`、`Lucida Sans Unicode`
- **処理内容**: 既存のフォールバックリストから `Meiryo UI` および `Yu Gothic UI` のエントリを除外し、`NotoSansJP-VF.ttf,Noto Sans JP` を優先配置します。中国語・韓国語・絵文字・シンボルフォントへのリンクは維持されます。

---

## 前提条件と制限事項

- **前提フォント**: `C:\Windows\Fonts\NotoSansJP-VF.ttf` がシステムに存在することを前提としています（Windows 11 24H2 以降では標準搭載）。ファイルが見つからない場合、スクリプトは変更を行わずエラー終了します。
- **適用されない領域**: スタートメニューや「設定」アプリなど、一部の WinUI / XAML (UWP) ベースの領域は OS 内部の独自定義や DirectWrite の固定フォールバックを使用するため、本スクリプトの変更対象外となります。
- **Web サイト側の明示指定**: Web サイトの CSS で `"Yu Gothic UI"` や `"Meiryo UI"` が直接名指しされている場合、OS 側の設定だけでは切り替わらないことがあります。その場合はブラウザ拡張機能（Stylus 等）による `@font-face` 上書きを併用してください。
