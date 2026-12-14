# legacy: AutoHotkey v1 版

`UsOnJis_v1.ahk` は、既存 PC で稼働している v1 スクリプトを **原本のまま** 保存したものです（文字コードのみ UTF-8 BOM 付きに統一）。

- 対象: AutoHotkey v1.1（v1 は非推奨。新規導入は `src/UsOnJis.ahk` の v2 版を使う）
- 記号の対応は v2 版と同一（`tools/verify_mapping.py` で全 42 通りを照合）
- ファイル末尾の設計メモ（US/JIS の SC 対応表、実機検証結果）は `docs/mapping.md` に引き継ぎ済み

## v2 版との違い

| 項目 | v1 | v2 |
|---|---|---|
| US/JIS の切替 | なし（スクリプトを終了して戻す） | ホットキー・トレイで即時切替、状態を保存 |
| Shift を外して送る記号（`@` `^` `:`） | `{Shift up}{SCxxx}{Shift down}` | AHK 標準の一時解除（物理的に押していれば復帰） |
| CapsLock | `CapsLock::`（キー名指定） | `SC03A`（スキャンコード指定） |
| Ctrl+`[` `]` `\` | 素通し | US と同じショートカットとして送る（設定で無効化可） |
| 自動起動・設定 | 手動 | トレイから ON/OFF、INI で設定 |
