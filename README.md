# archforge

手元の Arch Linux 環境を、インストール用 ISO から再現するためのリポジトリ。

[archiso](https://wiki.archlinux.org/title/Archiso) の `releng` プロファイルをベースに、

- 独自インストーラー `archforge-install`
- 必要なパッケージをすべて含む **オフラインリポジトリ**

を同梱した ISO をビルドする。インストール時にネットワークは不要。

## ロードマップ

| フェーズ | 内容 | 状態 |
|---|---|---|
| 1 | 個人ユーザー・sudo・systemd-boot・KDE Plasma までの基本システム | ✅ |
| 2 | 公式リポジトリのその他パッケージ、追加サービス、multilib 有効化 | ✅ |
| 3 | AUR パッケージ (ビルド済みをオフラインリポジトリへ同梱)、yay | — |
| 4 | 個人向け設定をスケルトン (`/etc/skel`, `/etc/...`) として配置 | — |

## 構成

```
config/archforge.conf        ホスト名・ユーザー・ロケール等のデフォルト
packages/*.txt               インストールするパッケージ (番号順に全部読む)
services/*.txt               有効化する systemd ユニット
installer/archforge-install  ISO 上で動くインストーラー
installer/selftest/          テスト時に導入されるセルフテスト
scripts/build-iso.sh         ISO ビルド (Arch + archiso, root)
scripts/build-in-docker.sh   Docker (archlinux イメージ) 内でビルド
scripts/test-qemu.sh         QEMU で無人インストール→起動→セルフテスト
```

フェーズを進めるときは `packages/20-*.txt` や `services/20-*.txt` のように
ファイルを追加していく。

## ビルド

Arch Linux 上で直接:

```sh
sudo pacman -S archiso
sudo ./scripts/build-iso.sh          # -> out/archforge-YYYY.MM.DD-x86_64.iso
```

Ubuntu など Docker が使える環境:

```sh
./scripts/build-in-docker.sh         # -> out/archforge-*.iso
```

## インストール

ISO を USB に書き込み UEFI で起動し、root シェルで:

```sh
archforge-install
```

ホスト名・ユーザー名・パスワードを聞かれ、インストール先ディスクを一覧から選ぶ。
選んだディスクのパス名を入力して確認すると **ディスク全体が消去** され、
次の構成で作成される。

- GPT: ESP 1GiB (FAT32, `/boot`) + ルート ext4
- `/swapfile` (メモリ量と同サイズ) + `resume=` によるハイバネート
- systemd-boot (linux-lts がデフォルト、linux も選択可)

## テスト (QEMU)

```sh
sudo apt install qemu-system-x86 ovmf socat   # Ubuntu
./scripts/test-qemu.sh out/archforge-*.iso
```

1. ISO を起動。QEMU の SMBIOS 経由で systemd credential `archforge.config`
   を渡すと、ライブ環境の `archforge-autoinstall.service` が `/dev/vda` へ
   無人インストールして電源を切る。
2. インストールしたディスクから起動し、`archforge-selftest` の結果
   (ユーザー、sudo、ブートローダー、swap、SDDM 等) をシリアルログで判定。
   画面のスクリーンショットも `work/qemu/screen.png` に保存する。

GitHub Actions (`.github/workflows/build.yml`) でも同じスクリプトでビルドと
QEMU テストを行い、ISO はワークフローのアーティファクトとして 7 日間保存される。
