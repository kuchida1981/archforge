# archforge

手元の Arch Linux 環境を、インストール用 ISO から再現するためのリポジトリ。

[archiso](https://wiki.archlinux.org/title/Archiso) の `releng` プロファイルに
独自インストーラー `archforge-install` とパッケージ・サービスの一覧を加えた ISO を
ビルドする。ISO にパッケージ本体は含めず、公式 ISO と同じくインストール時に
ミラーからダウンロードする (ネットワーク接続が必要)。AUR パッケージもインストール中に
yay をセットアップしてビルドする。

## ロードマップ

| フェーズ | 内容 | 状態 |
|---|---|---|
| 1 | 個人ユーザー・sudo・systemd-boot・KDE Plasma までの基本システム | ✅ |
| 2 | 公式リポジトリのその他パッケージ、追加サービス、multilib 有効化 | ✅ |
| 3 | AUR パッケージ、yay | ✅ |
| 4 | 個人向け設定をスケルトン (`/etc/skel`, `/etc/...`) として配置 | — |
| 5 | GitHub Release で ISO を配布 (タグ push でビルド・QEMU テスト → ISO と sha256 を添付) | — |

## 構成

```
config/archforge.conf        ホスト名・ユーザー・ロケール・ミラーの国等のデフォルト
packages/*.txt               公式リポジトリのパッケージ (グループ名も可)
aur/*.txt                    AUR パッケージ
services/*.txt               有効化する systemd ユニット
installer/archforge-install  ISO 上で動くインストーラー
installer/selftest/          テスト時に導入されるセルフテスト
scripts/build-iso.sh         ISO ビルド (Arch + archiso, root)
scripts/build-in-docker.sh   Docker (archlinux イメージ) 内でビルド
scripts/test-qemu.sh         QEMU で無人インストール→起動→セルフテスト
scripts/check-lists.sh       パッケージ・AUR・サービス一覧の静的チェック (ISO ビルドなし)
```

フェーズを進めるときは `packages/20-*.txt` や `services/20-*.txt` のように
ファイルを追加していく。

## ビルド

Docker が使える環境 (Arch / Ubuntu / CI 共通):

```sh
./scripts/build-in-docker.sh         # -> out/archforge-*.iso
```

Arch Linux 上で直接:

```sh
sudo pacman -S archiso
sudo ./scripts/build-iso.sh
```

## インストール

ISO を USB に書き込み UEFI で起動し、ネットワークにつないで (有線なら自動、
Wi-Fi は `iwctl`) root シェルで:

```sh
archforge-install
```

ホスト名・ユーザー名・パスワードを聞かれ、インストール先ディスクを一覧から選ぶ。
選んだディスクのパス名を入力して確認すると **ディスク全体が消去** され、
次の流れでインストールされる。

1. reflector で `AF_MIRROR_COUNTRY` のミラーを選び、ライブ環境のキーリングを更新
2. GPT: ESP 1GiB (FAT32, `/boot`) + ルート ext4 を作成
3. `packages/*.txt` を pacstrap で公式ミラーからインストール
4. `/swapfile` (メモリ量と同サイズ) + `resume=` によるハイバネート、ロケール、ユーザー、sudo
5. chroot 内でユーザーとして yay をブートストラップし、`aur/*.txt` を yay でビルド・インストール。
   ビルド中だけ一時的にパスワードなし sudo を許可し、終わったら削除する。
   AUR は外部要因で壊れることが多いので、**失敗してもインストールは止めず**、
   入らなかったパッケージを `/var/log/archforge-aur-failed.txt` に記録する
   (あとで `yay -S $(cat /var/log/archforge-aur-failed.txt)` で再試行できる)
6. systemd-boot (linux-lts がデフォルト、linux も選択可)、サービスの有効化

## テスト (QEMU)

```sh
sudo apt install qemu-system-x86 ovmf socat   # Ubuntu
./scripts/test-qemu.sh out/archforge-*.iso
MIRROR_COUNTRY=Japan ./scripts/test-qemu.sh out/archforge-*.iso   # 日本のミラーを使う
```

1. ISO を起動。QEMU の SMBIOS 経由で systemd credential `archforge.config`
   を渡すと、ライブ環境の `archforge-autoinstall.service` が `/dev/vda` へ
   無人インストールして電源を切る (QEMU のユーザーネットワーク経由でダウンロード)。
2. インストールしたディスクから起動し、`archforge-selftest` の結果
   (ユーザー、sudo、ブートローダー、swap、SDDM、yay 等) をシリアルログで判定。
   画面のスクリーンショットも `work/qemu/screen.png` に保存する。
   AUR の失敗はテスト失敗にせず警告として表示する。

## CI (GitHub Actions)

フル テスト (ISO ビルド + QEMU インストール) は 30 分ほどかかり、壊れる原因の多くは
PR ではなく外部 (ローリングリリース・AUR) の変化なので、PR では速いチェックだけを回し、
フルテストは定期実行などに分けている。

| ワークフロー | タイミング | 内容 |
|---|---|---|
| `check.yml` | PR、master への push | shellcheck、`scripts/check-lists.sh` (公式パッケージが依存解決できるか、AUR に存在するか、サービスのユニットが一覧のパッケージに含まれるか)。数分 |
| `full-test.yml` | 週 1 回 (月曜 03:00 JST)、手動実行、`full-test` ラベル付きの PR、`v*` タグ | ISO ビルド + QEMU で無人インストール → セルフテスト。定期実行が失敗したら Issue を作成 |

インストーラーやインストール時の挙動を変える PR には `full-test` ラベルを付ける。
一覧のチェックはローカルでも実行できる:

```sh
docker run --rm -v "$PWD":/src:ro archlinux:latest /src/scripts/check-lists.sh
```
