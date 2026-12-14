#!/usr/bin/env python3
"""US物理キー × JIS配列OS のマッピング検証。

AutoHotkey を実行できない環境（CI など）でも、スクリプトに書かれた対応が
正しいかを机上で確かめるためのツール。

やること
  1. src/UsOnJis.ahk（v2）のホットキー行を読み取り、
     「US物理キー + Shift」→「JIS で送るキー + Shift」の対応を得る
  2. JIS配列の文字表に当てはめ、US刻印どおりの記号になるかを全キーで確認
     （ホットキーが無いキーは素通しとして、JISでも同じ記号になるかを確認）
  3. Ctrl 補正は、送るキーの JIS 側 VK が US 側 VK と一致するかを確認
  4. legacy/UsOnJis_v1.ahk（実機検証済みの v1）と結果が同一かを確認

使い方
  python tools/verify_mapping.py             # 検証のみ（失敗時は終了コード 1）
  python tools/verify_mapping.py --markdown  # docs/mapping.md 用の対応表を出力
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
V2 = ROOT / "src" / "UsOnJis.ahk"
V1 = ROOT / "legacy" / "UsOnJis_v1.ahk"

# 文字表: スキャンコード -> (Shiftなし, Shiftあり)。None はその状態で記号が出ない
US_CHARS = {
    "029": ("`", "~"), "002": ("1", "!"), "003": ("2", "@"), "004": ("3", "#"),
    "005": ("4", "$"), "006": ("5", "%"), "007": ("6", "^"), "008": ("7", "&"),
    "009": ("8", "*"), "00A": ("9", "("), "00B": ("0", ")"), "00C": ("-", "_"),
    "00D": ("=", "+"), "01A": ("[", "{"), "01B": ("]", "}"), "02B": ("\\", "|"),
    "027": (";", ":"), "028": ("'", '"'), "033": (",", "<"), "034": (".", ">"),
    "035": ("/", "?"),
}
JIS_CHARS = {
    "029": (None, None),  # 半角/全角
    "002": ("1", "!"), "003": ("2", '"'), "004": ("3", "#"), "005": ("4", "$"),
    "006": ("5", "%"), "007": ("6", "&"), "008": ("7", "'"), "009": ("8", "("),
    "00A": ("9", ")"), "00B": ("0", None), "00C": ("-", "="), "00D": ("^", "~"),
    "07D": ("\\", "|"),  # ¥ キー（日本語フォントでは ¥ 表示、文字コードは 0x5C）
    "01A": ("@", "`"), "01B": ("[", "{"), "02B": ("]", "}"), "027": (";", "+"),
    "028": (":", "*"), "073": ("\\", "_"),  # ろ キー
    "033": (",", "<"), "034": (".", ">"), "035": ("/", "?"),
}
# 仮想キー（kbdus / kbd106）
US_VK = {"01A": "VK_OEM_4", "01B": "VK_OEM_6", "02B": "VK_OEM_5", "027": "VK_OEM_1",
         "028": "VK_OEM_7", "029": "VK_OEM_3", "00D": "VK_OEM_PLUS", "00C": "VK_OEM_MINUS"}
JIS_VK = {"01A": "VK_OEM_3", "01B": "VK_OEM_4", "02B": "VK_OEM_6", "027": "VK_OEM_PLUS",
          "028": "VK_OEM_1", "029": "VK_OEM_AUTO", "00D": "VK_OEM_7", "00C": "VK_OEM_MINUS",
          "07D": "VK_OEM_5", "073": "VK_OEM_102"}

JIS_KEY_LABEL = {"01A": "@", "01B": "[", "02B": "]", "027": ";", "028": ":", "00C": "-",
                 "00D": "^", "07D": "¥", "073": "ろ", "003": "2", "007": "6", "008": "7",
                 "009": "8", "00A": "9"}

Mapping = dict[tuple[str, bool], tuple[str, bool]]  # (usSC, shift) -> (jisSC, shift)


def parse_v2(text: str) -> tuple[Mapping, dict[tuple[str, bool], str]]:
    chars: Mapping = {}
    ctrl: dict[tuple[str, bool], str] = {}
    block = None
    for line in text.splitlines():
        s = line.strip()
        if s.startswith("#HotIf"):
            expr = s[len("#HotIf"):].strip()
            block = {"IsUs()": "char", "IsUs() && Cfg.CtrlBrackets": "ctrl"}.get(expr)
            continue
        if block == "char":
            m = re.match(r'^\$(\+?)SC([0-9A-F]{3})::SendInput "(\+?)\{SC([0-9A-F]{3})\}"', s)
            if m:
                key = (m.group(2), m.group(1) == "+")
                if key in chars:
                    raise SystemExit(f"v2: 重複定義 {key}")
                chars[key] = (m.group(4), m.group(3) == "+")
        elif block == "ctrl":
            m = re.match(r'^\$\^(\+?)SC([0-9A-F]{3})::SendInput "\{Blind\}\{SC([0-9A-F]{3})\}"', s)
            if m:
                ctrl[(m.group(2), m.group(1) == "+")] = m.group(3)
    return chars, ctrl


def parse_v1(text: str) -> Mapping:
    """v1 の送信文字列から、実際に OS へ届く Shift 状態を求める。"""
    out: Mapping = {}
    for line in text.splitlines():
        m = re.match(r"^\$(\+?)SC([0-9A-F]{3})::SendInput,\s*([^;]+?)\s*(;|$)", line.strip())
        if not m:
            continue
        held = m.group(1) == "+"
        send = m.group(3)
        sc = re.search(r"\+?\{SC([0-9A-F]{3})\}", send)
        target = sc.group(1)
        if "{Shift up}" in send:
            shift = False
        elif "+{SC" in send:
            shift = True
        elif send.startswith("{Blind}"):
            shift = held                 # Blind: 押されている Shift をそのまま使う
        else:
            shift = False                # Blind 無し: AHK が Shift を一時解除する
        out[(m.group(2), held)] = (target, shift)
    return out


def jis_char(sc: str, shift: bool) -> str | None:
    pair = JIS_CHARS.get(sc)
    return None if pair is None else pair[1 if shift else 0]


def effective(mapping: Mapping) -> dict[tuple[str, bool], str | None]:
    """全 US キー × Shift について、OS(JIS) で最終的に入力される文字。"""
    res = {}
    for sc in US_CHARS:
        for shift in (False, True):
            tgt = mapping.get((sc, shift), (sc, shift))  # 無ければ素通し
            res[(sc, shift)] = jis_char(*tgt)
    return res


def main() -> int:
    v2_chars, v2_ctrl = parse_v2(V2.read_text(encoding="utf-8-sig"))
    v1_chars = parse_v1(V1.read_text(encoding="utf-8-sig"))
    errors: list[str] = []

    eff2 = effective(v2_chars)
    for (sc, shift), got in eff2.items():
        want = US_CHARS[sc][1 if shift else 0]
        if got != want:
            errors.append(f"v2: SC{sc}{' +Shift' if shift else ''} -> {got!r}（期待 {want!r}）")

    if eff2 != effective(v1_chars):
        diff = [k for k in eff2 if eff2[k] != effective(v1_chars)[k]]
        errors.append(f"v1 と v2 の結果が異なります: {diff}")

    for (sc, shift), tgt in v2_ctrl.items():
        if US_VK.get(sc) != JIS_VK.get(tgt):
            errors.append(f"Ctrl補正: SC{sc} は US {US_VK.get(sc)} だが送信先は JIS {JIS_VK.get(tgt)}")
        if jis_char(tgt, shift) != US_CHARS[sc][1 if shift else 0]:
            errors.append(f"Ctrl補正: SC{sc} の文字が一致しません")

    if "--markdown" in sys.argv:
        def code(s: str) -> str:
            s = s.replace("|", "\\|")
            return f"`` {s} ``" if "`" in s else f"`{s}`"

        print("| 出したい記号 | US物理キー | 押し方 | JISで送るキー | 備考 |")
        print("|---|---|---|---|---|")
        for sc in US_CHARS:
            for shift in (False, True):
                if (sc, shift) not in v2_chars:
                    continue
                tsc, tsh = v2_chars[(sc, shift)]
                ch = US_CHARS[sc][1 if shift else 0]
                note = "Shift を一時解除して送る" if shift and not tsh else ""
                print(f"| {code(ch)} | SC{sc} | {'Shift+' if shift else ''}{code(US_CHARS[sc][0])} |"
                      f" {'Shift+' if tsh else ''}{JIS_KEY_LABEL.get(tsc, tsc)}（SC{tsc}） | {note} |")

    if errors:
        print("NG", *errors, sep="\n  ", file=sys.stderr)
        return 1
    print(f"OK: 文字補正 {len(v2_chars)} 件 / Ctrl補正 {len(v2_ctrl)} 件 / "
          f"全 {len(eff2)} 通りが US 刻印どおり、v1 と同一", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
