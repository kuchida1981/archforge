# Base Profile Reference

実機環境の調査に基づき、`archforge` の初期構成で再現対象とする基本プロファイルの参照値です。

## 1. ブート・カーネル

- **ファームウェア / パーティション**: UEFI / GPT
- **ブートローダー**: `systemd-boot`
- **カーネル**: `linux` および `linux-lts` を両方導入
- **デフォルト起動**: `linux-lts`（実機確認時稼働カーネル: `6.18.65-1-lts`）

## 2. デスクトップ・ネットワーク・ファイアウォール

- **デスクトップ環境**: KDE Plasma（`plasma` / `plasma-meta` グループ）+ `sddm`
- **基本アプリ**: `konsole`, `dolphin`
- **ネットワーク**: `NetworkManager`（`NetworkManager.service` 有効化）
- **ファイアウォール**: `ufw`（`ufw.service` 有効化）

## 3. ユーザー・権限・シェル

実機ユーザー `kosuke` を参照したデフォルト構成（ただしユーザー名自体はインストール時に対話入力で指定、また `docker` グループは初期対象外）：

- **所属グループ**: `wheel`（`sudo` 利用可能）
- **ログインシェル**: `/usr/bin/fish`（`fish` パッケージを導入）

## 4. ロケール・キーボード・日本語入力

- **ロケール**（`/etc/locale.conf`）: `LANG=ja_JP.UTF-8`
- **キーボード配列**（`/etc/vconsole.conf`）: `KEYMAP=jp106`, `XKBLAYOUT=jp`
- **IME パッケージ**: `fcitx5`, `fcitx5-mozc`, `fcitx5-configtool`
- **システム側スケルトン設定**: `/etc/skel`・`/etc/xdg`・`/etc/environment` 等に配置し、新規作成ユーザーが初回ログイン直後から Mozc を利用できるようにする

## 5. AUR 導入（`arch-chroot` 内）

- **ビルド前提**: `base-devel`, `git`
- **AUR ヘルパー**: `yay`
- **必須 AUR アプリ**: `google-chrome`
- **オプトイン AUR**: 日本語フォント群（[japanese-fonts.md](japanese-fonts.md) 参照）

## 6. 初期スコープ外（後続フェーズで検討）

- `docker`, `sshd`, `bluetooth`, `cups`, `tailscaled`
- 暗号化（LUKS）, Btrfs, LVM
