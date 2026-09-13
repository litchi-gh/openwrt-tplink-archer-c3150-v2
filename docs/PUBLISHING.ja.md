# GitHub公開チェックリスト

英語版: [PUBLISHING.md](PUBLISHING.md)

## リポジトリ設定

公開リポジトリ：[`litchi-gh/openwrt-tplink-archer-c3150-v2`](https://github.com/litchi-gh/openwrt-tplink-archer-c3150-v2)

説明文：

> Experimental, per-device OpenWrt port and staged recovery-first installer for TP-Link Archer C3150 V2

topic：`openwrt`、`bcm53xx`、`bcm47094`、`tp-link`、`archer-c3150`、
`embedded-linux`

## push前の確認

```sh
bash scripts/preflight.sh
git status --short
git diff --cached --check
```

次のcommandが表示する全ファイルを確認します。

```sh
git ls-files
```

`input/`には`input/README.md`と`input/README.ja.md`以外を含めません。`out/`、
firmware image、フルflash dump、NVRAM、校正データ、build log、設定backupを
含めてはいけません。

## 初回公開

README、license、`.gitignore`を自動生成せず、空のGitHub repositoryを作成します。
これらのファイルは、このrepositoryに含まれています。remoteを追加し、確認済み
commitをpushします。

```sh
git remote add origin https://github.com/litchi-gh/openwrt-tplink-archer-c3150-v2.git
git push -u origin main
```

## Release

現在のV25 binaryをpublic GitHub Releaseへ添付しないでください。rootfsには個体別の
radio calibrationとMAC addressが含まれ、復旧ファイルには非公開flash dump由来の
TP-Link firmwareが含まれます。

buildと実機検証記録がtagに対応している場合、source-only tagは作成できます。将来、
個体別データをすべて除いた汎用imageを作成し、再配布条件を確認した場合は、binaryを
公開する前にその変更を別途文書化してください。

## Issueでのデータ管理

報告者にはhardware/region label、hash、個体情報を削除したserial log、正確なbuild
commitを求めます。device dumpのuploadを求めないでください。NVRAM、校正値、
password、key、個体を特定できる情報を含む添付は削除または非公開化します。
