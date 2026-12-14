# us-keyboard-on-jis

JIS配列の Windows ノートPCに **US配列の外付けキーボード** をつないで使うためのツールと設定メモ。

OS のキーボード設定は **JIS（日本語キーボード 106/109キー）のまま** にしておき、AutoHotkey で US 物理キーの記号を刻印どおりに補正します。ノート本体の JIS キーボードで打ちたいときは、ホットキー1つで補正をオフにできます（OS設定の変更・再起動は不要）。

## できること

| 機能 | US配列モード | JIS配列モード |
|---|---|---|
| 記号を US キーの刻印どおりに入力（`@` `[` `'` `=` `:` など20通り） | ✅ | ―（素の JIS） |
| `Ctrl`(+`Shift`)+`[` `]` `\` を US と同じショートカットとして届ける | ✅ | ― |
| `CapsLock` → 半角/全角（IME ON/OFF） | ✅ | ✅（`CapsLockToIme=USOnly` で US 時のみ） |
| `Insert` → `Delete` | ✅ | ✅（`InsertToDelete=0` で無効） |

**モード切替**: `Ctrl+Alt+Shift+K` ／ トレイアイコンをダブルクリック ／ トレイメニュー。
切替時はカーソル付近に通知が出て、トレイアイコンが **US（青）／JP（灰）** に変わります。最後のモードは次回起動時に引き継がれます。

**完全に止めたいとき**: トレイメニュー「終了」。自動起動もやめるならトレイの「ログオン時に自動起動」のチェックを外す。

## クイックスタート

1. [AutoHotkey v2](https://www.autohotkey.com/) をインストール
2. このリポジトリを clone（または zip を展開）して任意の場所に置く
3. `src/UsOnJis.ahk` をダブルクリック
4. トレイアイコンを右クリック →「ログオン時に自動起動」にチェック
5. [tests/checklist.md](tests/checklist.md) で記号が刻印どおり出るか確認

前提: Windows 10/11、「時刻と言語 → 言語と地域 → 日本語 → 言語のオプション」のキーボードレイアウトが **日本語キーボード（106/109キー）** になっていること。

### v1 版が動いている PC からの移行

既存の v1 スクリプト（[legacy/UsOnJis_v1.ahk](legacy/UsOnJis_v1.ahk) と同等のもの）を **先に終了し、スタートアップ登録も外してから** v2 版を起動してください。両方が同時に動くと CapsLock などが二重に処理されます。キー対応は v1 と同一であることを [tools/verify_mapping.py](tools/verify_mapping.py) で確認済みです。

## 設定

初回起動時に `src/UsOnJis.example.ini` が `src/UsOnJis.ini` にコピーされます（PCごとの設定なので git 管理外）。トレイの「設定ファイルを開く」で編集し、「再読み込み」で反映します。

| キー | 既定値 | 内容 |
|---|---|---|
| `StartMode` | `Last` | 起動時のモード。`Last`（前回）/`US`/`JIS` |
| `ToggleHotkey` | `^!+k` | 切替ホットキー（AHK 記法） |
| `CapsLockToIme` | `Always` | `Always` / `USOnly` / `Off` |
| `ImeToggleKey` | `{vkF3sc029}` | CapsLock で送るキー |
| `CtrlBrackets` | `1` | Ctrl+`[` `]` `\` の補正 |
| `InsertToDelete` | `1` | Insert を Delete にする |
| `NumLockOn` | `1` | 起動時に NumLock を ON |
| `Notify` | `1` | 切替時の通知 |

モードの状態は `%APPDATA%\UsOnJis\state.ini` に保存されます。

## 制約（詳細は docs/）

- **キーボードの区別はできません。** US モード中はノート本体の JIS キーボードも補正されるので、本体で打つときは JIS モードに切り替えます。外付けだけを変換したい場合の選択肢は [docs/approaches.md](docs/approaches.md)。
- **管理者権限で動いているウィンドウ**（管理者 PowerShell、タスクマネージャー等）では補正が効きません（Windows の UIPI）。→ [docs/troubleshooting.md](docs/troubleshooting.md)
- `Ctrl+;` `Ctrl+'` `Ctrl+=` `` Ctrl+` `` は素通しです（アプリによって判定方法が違い、一律の変換が正解にならないため）。→ [docs/mapping.md](docs/mapping.md)

## 構成

```
src/
  UsOnJis.ahk            本体（AutoHotkey v2）
  UsOnJis.example.ini    設定テンプレート
  icons/                 トレイアイコン（US / JP）
legacy/
  UsOnJis_v1.ahk         既存PCで稼働中の v1 版（原本のまま保存）
docs/
  mapping.md             US→JIS 対応表、VK の扱い、素通しにしたキー
  approaches.md          方式比較（AHK / OS設定 / PowerToys / kanata / ハード変換 ほか）
  os-layout.md           OS側を US(101/102) に切り替える手順と戻し方
  troubleshooting.md     困ったとき
tests/
  checklist.md           実機確認チェックリスト
tools/
  verify_mapping.py      対応表の机上検証（CI でも実行）
  make_icons.py          アイコン生成
SPEC.md                  要件と設計判断、今後の拡張
```
