# archforge

My personal Arch Linux installer and custom ISO configuration.

## 概要

`archforge` は、現在使用している Arch Linux 環境を再現可能にするための個人用インストーラおよびカスタム ISO プロジェクトです。
詳細な計画と全体方針は [archforge-project-plan.md](archforge-project-plan.md)、ロードマップは [ROADMAP.md](ROADMAP.md) を参照してください。

## ターゲット構成（初期マイルストーン）

- **ブート・カーネル**: UEFI / GPT、`systemd-boot`、`linux` + `linux-lts`（`linux-lts` をデフォルト起動）
- **デスクトップ・基本ツール**: KDE Plasma + `sddm` + `konsole` + `dolphin`
- **ネットワーク・セキュリティ**: `NetworkManager` + `ufw`（有効化）
- **日本語環境**: `fcitx5` + `fcitx5-mozc` + `fcitx5-configtool`（`/etc` スケルトン設定により新規ユーザー作成直後から利用可能）、公式日本語フォント（デフォルト）＋ AUR 日本語フォント（オプトイン）
- **ユーザー**: 一般ユーザー作成、`wheel` グループ所属（`sudo` 利用可）、デフォルトシェル `fish`
- **AUR**: `arch-chroot` 内で `yay` と `google-chrome` を導入

## 開発・検証ワークフロー

1. 開発用ホスト（Arch Linux）で設定・スクリプトを作成し、GitHub へ反映する。
2. 検証用マシンの QEMU 上で公式 Arch Linux ISO を起動し、本リポジトリを取得してインストール処理を実行・検証する（Phase 2）。
3. インストール処理が安定した後、`archiso` によるカスタム ISO 化（Phase 3）および対話型 UI（Phase 4）へ進む。

## OpenSpec

仕様・設計・タスクは `openspec/` で管理しています。

- 現在の基盤仕様: [openspec/changes/define-archforge-foundation/](openspec/changes/define-archforge-foundation/proposal.md)
