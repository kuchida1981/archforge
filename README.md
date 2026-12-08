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
| 3 | AUR パッケージ (ビルド済みをオフラインリポジトリへ同梱)、yay | ✅ |
| 4 | 個人向け設定をスケルトン (`/etc/skel`, `/etc/...`) として配置 | — |

## 構成

```
config/archforge.conf        ホスト名・ユーザー・ロケール等のデフォルト
packages/*.txt               公式リポジトリのパッケージ (グループ名も可)
aur/*.txt                    AUR パッケージ
services/*.txt               有効化する systemd ユニット
installer/archforge-install  ISO 上で動くインストーラー
installer/selftest/          テスト時に導入されるセルフテスト
scripts/build-aur.sh         AUR パッケージをビルドしてローカルリポジトリ化 (使い捨てコンテナ内専用)
scripts/build-iso.sh         ISO ビルド (Arch + archiso, root)
scripts/build-in-docker.sh   Docker (archlinux イメージ) 内で AUR → ISO の順にビルド
scripts/test-qemu.sh         QEMU で無人インストール→起動→セルフテスト
```

フェーズを進めるときは `packages/20-*.txt` や `services/20-*.txt` のように
ファイルを追加していく。

## ビルド

Docker が使える環境 (Arch / Ubuntu / CI 共通):

```sh
./scripts/build-in-docker.sh         # -> out/archforge-*.iso
SKIP_AUR=1 ./scripts/build-in-docker.sh   # 前回ビルドした AUR リポジトリを再利用
```

1. 特権なしのコンテナで yay をブートストラップし、`aur/*.txt` の AUR パッケージを
   ビルドしてローカルリポジトリ (`work/aur-repo`) にまとめる。AUR の PKGBUILD は
   第三者のコードなので、ISO ビルド用の特権コンテナとは分けている。
2. `--privileged` のコンテナで、公式 + AUR リポジトリを合わせて依存解決し、
   オフラインリポジトリを同梱した ISO を mkarchiso で作る。

Arch Linux 上で直接 ISO だけを作る場合は、ビルド済みの AUR リポジトリを渡す:

```sh
sudo pacman -S archiso
sudo AUR_REPO=$PWD/work/aur-repo ./scripts/build-iso.sh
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
QEMU テストを行う (テストログとスクリーンショットのみ保存)。ISO には google-chrome
など再配布できないパッケージが含まれるため、public リポジトリの CI では ISO 自体は
保存しない。ISO はローカルでビルドして使う。
