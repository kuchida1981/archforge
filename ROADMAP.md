# ROADMAP

`archforge` の段階別ロードマップです。各変更の仕様・設計・タスクは `openspec/changes/` で管理します。

## Phase 1 --- 現状調査と基盤定義（進行中）

目的：再現対象を明確にし、初期仕様と検証ループの土台を固める。

- [x] プロジェクト計画の整理（[archforge-project-plan.md](archforge-project-plan.md)）
- [x] 基盤仕様・設計の定義（`openspec/changes/define-archforge-foundation`）
- [x] 最小限の実機参照インベントリ整理（`docs/system-inventory/`）
  - 日本語フォント一覧（公式デフォルト / AUR オプトイン）
  - 基本プロファイル参照値（ユーザー・ロケール・キー配列・カーネル・`ufw`）

## Phase 2 --- インストール処理の実装 (`bootstrap-arch-installation`)

目的：公式 Arch ISO 上から実行し、別マシンの QEMU で検証ループを回せるインストール処理を作る。

- [ ] `archinstall` 設定 JSON 生成 + `--silent` 実行ラッパーの実装
- [ ] UEFI / GPT / `systemd-boot`（`linux` + `linux-lts`、LTS デフォルト）の適用
- [ ] KDE Plasma + `sddm` + `konsole` + `dolphin` + `NetworkManager` + `ufw` の構築
- [ ] `/etc/skel`・`/etc/xdg`・`/etc/environment` による `fcitx5` + `fcitx5-mozc` 初期有効化
- [ ] `fish` デフォルトユーザー + `wheel`/`sudo` 設定
- [ ] `arch-chroot` 内での `yay`・`google-chrome`・オプトイン AUR フォント導入
- [ ] 安全ガード（ディスク情報表示・破壊的操作前確認・秘密情報の非ログ出力）

## Phase 3 --- カスタム ISO の作成 (`build-custom-iso`)

目的：検証済みインストーラを `archiso` プロファイルに組み込み、独自 ISO を生成する。

- [ ] `archiso` プロファイルの作成と Live 環境パッケージ定義
- [ ] 起動メニュー（**Install My Arch Linux**）とスクリプト組み込み
- [ ] QEMU での ISO 起動・インストール検証

## Phase 4 --- 対話型インストーラ (`implement-installer-ui`)

目的：必要最低限の入力で安全に対話インストールできるようにする。

- [ ] ディスク一覧（デバイス名・容量・モデル）表示と選択 UI
- [ ] ユーザー名・パスワード入力、AUR フォントのオプトイン選択 UI
- [ ] 実行前サマリー表示とディスク消去の最終確認
- [ ] 進捗とエラー表示

## Phase 5 --- 品質向上と実機検証 (`add-installation-validation`)

目的：繰り返し安全に使える状態にする。

- [ ] QEMU 自動・回帰検証とログ確認手順の整備
- [ ] 実機でのインストール検証
- [ ] ISO 再生成・リリース運用の整理

## 後続フェーズで検討する対象外項目（初期スコープ外）

- 常駐サービス：`docker`, `sshd`, `bluetooth`, `cups`, `tailscaled`
- ストレージ機能：ディスク暗号化（LUKS）、Btrfs、LVM
- 個人環境：個人ファイル、SSH 鍵・認証情報、機種固有の dotfiles
