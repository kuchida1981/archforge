# Proposal: bootstrap-arch-installation

## Why

`define-archforge-foundation` で再現対象の仕様と安全要件を定義したが、実際のインストールを実行するスクリプト群はまだ存在しない。カスタム ISO（Phase 3）へ進む前に、別マシンの QEMU 上の公式 Arch Linux Live ISO から直接実行し、動作検証ループを回せるブートストラップインストーラを実装する。

## What Changes

- 公式 Arch Linux Live ISO 上で実行するブートストラップインストーラ（`scripts/`）とシステム設定テンプレート（`configs/etc/`）を新規作成する。
- 候補ディスクのデバイスパス・容量・モデルを表示し、破壊的処理の直前に選択内容と実行内容を再表示して明示的な最終確認を求める。
- UEFI/GPT パーティション作成、`pacstrap` によるベースシステムと両カーネル（`linux`, `linux-lts`）導入、`systemd-boot` の `linux-lts` デフォルト設定を実装する。
- KDE Plasma、`sddm`、`konsole`、`dolphin`、`NetworkManager`、`ufw`、およびデフォルト日本語フォントを導入し、必要なサービスを有効化する。
- 一般ユーザー作成（`wheel` 所属・`sudo` 許可・ログインシェル `/usr/bin/fish`）および `/etc` スケルトン（`/etc/skel`, `/etc/xdg`, `/etc/environment`）への `fcitx5` + `fcitx5-mozc` 初期設定配置を実装する。
- `arch-chroot` 内で作成した一般ユーザー権限により `yay` と `google-chrome`（およびオプトイン時の AUR 日本語フォント）を導入する。
- パスワード等の秘密情報をログや標準出力へ出さない仕組みと、ローカルで実行可能な自動テスト・検査スクリプト（`tests/`）を整備する。

## Capabilities

### New Capabilities

- `cli-bootstrap-installer`: 公式 Arch Linux Live ISO 上で起動し、安全なディスク選択・最終確認・ターゲット構築・`arch-chroot` 後処理を段階的に実行するコマンドラインインストーラの振る舞い

### Modified Capabilities

<!-- 既存の openspec/specs/ の要件は変更せず、それらを満たす実装を行う -->

## Impact

- 新規追加: `scripts/`, `configs/etc/`, `tests/`
- 既存のシステムファイル（ホスト環境）への変更は行わない。QEMU 上の仮想環境でのみインストール処理を実行する。
