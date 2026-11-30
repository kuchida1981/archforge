# Proposal: define-archforge-foundation

## Why

`archforge` は現在使用している Arch Linux 環境を再現可能なインストーラおよびカスタム ISO として構築するプロジェクトだが、現時点では再現対象・非対象・安全要件・導入タイミングの境界が仕様として固定されていない。後続のインストール処理実装（Phase 2）やカスタム ISO 作成（Phase 3）へブレなく進むため、最初に満たすべき基盤仕様とスコープ境界を定義する。

## What Changes

`archforge` の初期基盤および最初のマイルストーン（QEMU 上で KDE Plasma が起動し日本語入力と Chrome がすぐ使える状態）に向けた基準を定義する。

### スコープに含めること（初期再現対象と基盤要件）

- **ブート・カーネル・ファイルシステム基盤**
  - UEFI / GPT 構成および `systemd-boot`
  - `linux`（標準カーネル）と `linux-lts` の両方を導入し、`linux-lts` をデフォルト起動対象とする
- **デスクトップ・基本アプリ・ネットワーク**
  - KDE Plasma（`plasma` / `plasma-meta` グループ）+ `sddm` + `konsole` + `dolphin`
  - `NetworkManager` および `ufw`（導入・有効化）
- **日本語環境と `/etc` スケルトン化**
  - `fcitx5` + `fcitx5-mozc` + `fcitx5-configtool`
  - 新規ユーザー作成直後から日本語入力が可能になるよう、日本語入力関連の設定を `/etc` 以下（`/etc/skel`・`/etc/xdg`・`/etc/environment` 等）に配置する
  - 公式リポジトリの日本語フォント群をデフォルト導入する
- **ユーザー・権限**
  - 対話入力で指定した一般ユーザーを作成し、`wheel` グループ所属と `sudo` 利用可能設定を行う
  - ログインシェルは `fish` をデフォルトにする
- **AUR 連携（`arch-chroot` 内での導入）**
  - インストール処理の延長（`arch-chroot` 内、作成ユーザー権限）で `yay` をビルド・導入する
  - `yay` を用いて `google-chrome` を導入し、再起動直後から利用できる状態にする
  - AUR 由来の日本語フォント群はオプトイン（選択導入）として扱えるようにする
- **安全性・検証方針**
  - 対象ディスク情報（デバイス名・容量・モデル）の明示、破壊的処理直前の最終確認、パスワード等の秘密情報をログに出力しない原則を必須とする
  - 最初の到達点は QEMU 仮想環境での起動・インストール・再起動後ログインの確認とする

### スコープに含めないこと（ロードマップの後工程で扱うもの）

- **実コード・ISO・UI の実装作業そのもの**（後続 Change / ロードマップ Phase 2〜5 で扱う）
  - インストールスクリプト・設定生成の実装（`bootstrap-arch-installation`）
  - `archiso` プロファイルとカスタム ISO 生成（`build-custom-iso`）
  - 対話型インストーラ UI の構築（`implement-installer-ui`）
  - 実機検証・回帰テストの整備（`add-installation-validation`）
- **初期構成から外す常駐サービス・機能**
  - `docker`、`sshd`、`bluetooth`、`cups`、`tailscaled`
  - ディスク暗号化（LUKS）、Btrfs、LVM
- **個人環境・データ移行**
  - 個人ファイル、SSH 鍵・認証トークン、ブラウザのログイン状態、特定ハードウェア専用の細かい dotfiles

## Capabilities

### New Capabilities

- `installation-profile`: ターゲット環境として再現する OS 基盤・パッケージ構成（UEFI/GPT、`systemd-boot`、`linux`/`linux-lts`、KDE Plasma、ユーザー/権限、`fish`、`ufw`、公式日本語フォント、AUR オプトインフォント、および `arch-chroot` 内での `yay`/`google-chrome` 導入）の仕様
- `japanese-input-defaults`: `/etc` 配下のスケルトンおよびシステム設定により、新規作成ユーザーが初回ログイン直後から `fcitx5` + `fcitx5-mozc` で日本語入力できる振る舞い
- `destructive-operation-safety`: 対象ディスクの識別情報表示、破壊的処理前の最終確認、秘密情報の非ログ出力に関する安全要件

### Modified Capabilities

<!-- 既存の specs はまだ存在しないためなし -->

## Impact

- 今後作成する `openspec/changes/define-archforge-foundation/specs/` および `design.md` の前提となる契約を確定する。
- [archforge-project-plan.md](file:///home/kosuke/Documents/projects/archforge/archforge-project-plan.md) に記載された Phase 1〜5 のうち、Phase 1 の「再現対象・初期インストール仕様の確定」に対応する成果物となる。
- 実際のソースコードや設定ファイルへの変更はまだ行わない（OpenSpec 計画フェーズ）。
