# コントリビューション

英語版: [CONTRIBUTING.md](CONTRIBUTING.md)

flash配置、メモリ配置、USB電源GPIO、スイッチポート、無線ボードデータ、
kernel wrapperを変更する前にissueを作成してください。正確なハードウェア
バージョン、地域、OpenWrtコミット、ビルドログ、成果物のハッシュ、
シリアルログを記載してください。

ファームウェアイメージ、NVRAM、校正パーティション、フルflash dump、
設定バックアップ、パスワード、秘密鍵、WANアドレス、機器のMACアドレスを
添付しないでください。ログでは、関連するoffset、size、エラーメッセージを
残しながら、個体固有値を削除してください。

ビルドバージョンを変更するときは、次を含めてください。

1. 変更目的と実機テスト計画
2. 最後に実機確認されたDTSおよび設定との差分
3. `bash -n build.sh`とPython構文検査
4. すべてのビルド後検査を含むclean buildの成功
5. 新しいflash書き込み前のRAM-only検証
6. シリアルログによる根拠と`docs/VALIDATION.md`の更新
