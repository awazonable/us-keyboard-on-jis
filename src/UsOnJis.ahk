;=============================================================================
; UsOnJis.ahk — US配列キーボード × Windows(JIS配列) 補正ツール
;   対象: AutoHotkey v2.0
;
; できること
;   - OSのキーボード設定は JIS(106/109) のまま、US物理キーの記号を刻印どおりに入力
;   - 「US配列モード」と「JIS配列モード（補正オフ）」をホットキー/トレイで即時切替
;     （OS設定の変更や再起動は不要。最後のモードは次回起動時に引き継ぐ）
;   - CapsLock を 半角/全角（IME ON/OFF）キーとして使う
;
; 設計方針（v1版 legacy/UsOnJis_v1.ahk から継承）
;   - 文字送信({Text})は使わない。JIS配列で同じ記号が出る「キー(SC)」を送る
;     → IME ON/OFF どちらでも、JISキーボードを直接打ったのと同じ挙動になる
;   - 送信側には「JIS配列で押すべきキー」と「Shiftの有無」だけを書く
;     → Shift の一時解除・復帰は AutoHotkey 標準の動作に任せる
;       （復帰は物理的にShiftを押し続けている場合だけ行われるので、
;         v1 の {Shift up}..{Shift down} 方式より Shift の押しっぱなしが起きにくい）
;
; 対応表・設計メモ : docs/mapping.md
; 設定             : UsOnJis.ini（初回起動時に UsOnJis.example.ini からコピー）
;=============================================================================
#Requires AutoHotkey v2.0
#SingleInstance Force
#UseHook
SendMode "Input"
; 記号を送るたびに CapsLock 状態を触らない（IME の英数モードを乱さないため）
SetStoreCapsLockMode false

;-----------------------------------------------------------------------------
; パス・状態
;-----------------------------------------------------------------------------
APP_NAME    := "UsOnJis"
INI_PATH    := A_ScriptDir "\UsOnJis.ini"
INI_EXAMPLE := A_ScriptDir "\UsOnJis.example.ini"
STATE_DIR   := A_AppData "\UsOnJis"
STATE_PATH  := STATE_DIR "\state.ini"
ICON_DIR    := A_ScriptDir "\icons"
STARTUP_LNK := A_Startup "\UsOnJis.lnk"

g_Mode := ""            ; "US" | "JIS"
Cfg    := LoadConfig()

MENU_TOGGLE   := "US ⇔ JIS 切替`t" HotkeyText(Cfg.ToggleHotkey)
MENU_US       := "US配列モード"
MENU_JIS      := "JIS配列モード（記号補正オフ）"
MENU_STARTUP  := "ログオン時に自動起動"
MENU_SETTINGS := "設定ファイルを開く"
MENU_RELOAD   := "再読み込み（設定を反映）"
MENU_EXIT     := "終了（すべての補正を停止）"

;-----------------------------------------------------------------------------
; 起動処理
;-----------------------------------------------------------------------------
if Cfg.NumLockOn
    SetNumLockState "On"

BuildTrayMenu()
RegisterToggleHotkey()
SetMode(ResolveStartMode(), false)


;=============================================================================
; 1) 文字入力の補正（US配列モードのみ）
;    左: US物理キー（$=フック, +=Shift）  右: JIS配列で同じ記号が出るキー
;    ここに無いキー（1 3 4 5 - ; , . / 等）は JIS でも同じ記号なので素通し
;=============================================================================
#HotIf IsUs()
; ` ~
$SC029::SendInput "+{SC01A}"     ; `  <- JIS Shift+@
$+SC029::SendInput "+{SC00D}"    ; ~  <- JIS Shift+^
; @ ^ & * ( )   数字段の Shift 記号
$+SC003::SendInput "{SC01A}"     ; @  <- JIS @
$+SC007::SendInput "{SC00D}"     ; ^  <- JIS ^
$+SC008::SendInput "+{SC007}"    ; &  <- JIS Shift+6
$+SC009::SendInput "+{SC028}"    ; *  <- JIS Shift+:
$+SC00A::SendInput "+{SC009}"    ; (  <- JIS Shift+8
$+SC00B::SendInput "+{SC00A}"    ; )  <- JIS Shift+9
; _ = +
$+SC00C::SendInput "+{SC073}"    ; _  <- JIS Shift+ろ
$SC00D::SendInput "+{SC00C}"     ; =  <- JIS Shift+-
$+SC00D::SendInput "+{SC027}"    ; +  <- JIS Shift+;
; [ { ] }
$SC01A::SendInput "{SC01B}"      ; [  <- JIS [
$+SC01A::SendInput "+{SC01B}"    ; {  <- JIS Shift+[
$SC01B::SendInput "{SC02B}"      ; ]  <- JIS ]
$+SC01B::SendInput "+{SC02B}"    ; }  <- JIS Shift+]
; \ |
$SC02B::SendInput "{SC07D}"      ; \  <- JIS ¥
$+SC02B::SendInput "+{SC07D}"    ; |  <- JIS Shift+¥
; : ' "    （; は JIS と同じキーなので補正しない）
$+SC027::SendInput "{SC028}"     ; :  <- JIS :
$SC028::SendInput "+{SC008}"     ; '  <- JIS Shift+7
$+SC028::SendInput "+{SC003}"    ; "  <- JIS Shift+2
#HotIf

;=============================================================================
; 2) ショートカットの補正（US配列モード かつ CtrlBrackets=1）
;    Ctrl(+Shift)+ [ ] \ を、US配列と同じ仮想キー(VK)のキーとして届ける。
;    この3キーは「文字」でも「VK」でも JIS 側の行き先が一致するので安全に補正できる。
;    Ctrl+; ' = ` などはアプリにより判定方法が違うため素通し（docs/mapping.md 参照）
;=============================================================================
#HotIf IsUs() && Cfg.CtrlBrackets
$^SC01A::SendInput "{Blind}{SC01B}"     ; Ctrl+[        -> VK_OEM_4
$^+SC01A::SendInput "{Blind}{SC01B}"    ; Ctrl+Shift+[  -> VK_OEM_4
$^SC01B::SendInput "{Blind}{SC02B}"     ; Ctrl+]        -> VK_OEM_6
$^+SC01B::SendInput "{Blind}{SC02B}"    ; Ctrl+Shift+]  -> VK_OEM_6
$^SC02B::SendInput "{Blind}{SC07D}"     ; Ctrl+\        -> VK_OEM_5
$^+SC02B::SendInput "{Blind}{SC07D}"    ; Ctrl+Shift+\  -> VK_OEM_5
#HotIf

;=============================================================================
; 3) CapsLock -> 半角/全角（IME ON/OFF）
;    JIS配列では CapsLock キーの VK が「英数(vkF0)」になるため、スキャンコード SC03A で拾う。
;    Shift+CapsLock は素通し（JIS配列の CapsLock 固定として動く）
;=============================================================================
#HotIf CapsToImeActive()
$SC03A::SendInput Cfg.ImeToggleKey
#HotIf

;=============================================================================
; 4) Insert -> Delete（モードに関係なく有効。InsertToDelete=0 で無効）
;=============================================================================
#HotIf Cfg.InsertToDelete
Insert::Delete
#HotIf


;=============================================================================
; 関数
;=============================================================================
IsUs() => (g_Mode = "US")

CapsToImeActive() {
    m := Cfg.CapsLockToIme
    return (m = "ALWAYS") || (m = "USONLY" && IsUs())
}

;--- モード ------------------------------------------------------------------
SetMode(mode, notify := true) {
    global g_Mode
    g_Mode := (mode = "JIS") ? "JIS" : "US"
    SaveState()
    UpdateTray()
    if (notify && Cfg.Notify)
        ShowToast(g_Mode = "US" ? "US配列モード" : "JIS配列モード（記号補正オフ）")
}

ToggleMode(*) {
    SetMode(g_Mode = "US" ? "JIS" : "US")
}

ResolveStartMode() {
    m := Cfg.StartMode
    if (m != "US" && m != "JIS")      ; LAST またはそれ以外 -> 前回の状態
        m := IniRead(STATE_PATH, "State", "Mode", "US")
    return m
}

SaveState() {
    try {
        DirCreate STATE_DIR
        IniWrite g_Mode, STATE_PATH, "State", "Mode"
    }
}

ShowToast(text) {
    ToolTip text
    SetTimer () => ToolTip(), -1500
}

;--- 設定 --------------------------------------------------------------------
LoadConfig() {
    if (!FileExist(INI_PATH) && FileExist(INI_EXAMPLE)) {
        try FileCopy INI_EXAMPLE, INI_PATH
    }
    c := {}
    c.StartMode      := StrUpper(ReadIni("StartMode", "Last"))
    c.ToggleHotkey   := ReadIni("ToggleHotkey", "^!+k")
    c.CapsLockToIme  := StrUpper(ReadIni("CapsLockToIme", "Always"))
    c.ImeToggleKey   := ReadIni("ImeToggleKey", "{vkF3sc029}")
    c.CtrlBrackets   := ReadBool("CtrlBrackets", true)
    c.InsertToDelete := ReadBool("InsertToDelete", true)
    c.NumLockOn      := ReadBool("NumLockOn", true)
    c.Notify         := ReadBool("Notify", true)
    return c
}

ReadIni(key, default) {
    return Trim(IniRead(INI_PATH, "Settings", key, default))
}

ReadBool(key, default) {
    v := ReadIni(key, default ? "1" : "0")
    return RegExMatch(v, "i)^(1|true|yes|on)$") > 0
}

OpenSettings(*) {
    try {
        if !FileExist(INI_PATH) {
            if FileExist(INI_EXAMPLE)
                FileCopy INI_EXAMPLE, INI_PATH
            else
                FileAppend "; UsOnJis settings`n[Settings]`n", INI_PATH, "UTF-8-RAW"
        }
        Run 'notepad.exe "' INI_PATH '"'
    } catch as e {
        MsgBox "設定ファイルを開けませんでした。`n`n" e.Message, APP_NAME, "Icon!"
    }
}

;--- ホットキー --------------------------------------------------------------
RegisterToggleHotkey() {
    try {
        Hotkey Cfg.ToggleHotkey, ToggleMode
    } catch as e {
        MsgBox "ToggleHotkey の値が不正です: " Cfg.ToggleHotkey "`n`n" e.Message, APP_NAME, "Icon!"
    }
}

; "^!+k" -> "Ctrl+Alt+Shift+K"（メニュー表示用）
HotkeyText(hk) {
    mods := "", i := 1
    while (i <= StrLen(hk) && InStr("^!+#<>*~$", SubStr(hk, i, 1))) {
        ch := SubStr(hk, i, 1)
        if (ch = "^")
            mods .= "Ctrl+"
        else if (ch = "!")
            mods .= "Alt+"
        else if (ch = "+")
            mods .= "Shift+"
        else if (ch = "#")
            mods .= "Win+"
        i++
    }
    return mods StrUpper(SubStr(hk, i))
}

;--- トレイ ------------------------------------------------------------------
BuildTrayMenu() {
    tm := A_TrayMenu
    tm.Delete()
    tm.Add(MENU_TOGGLE, ToggleMode)
    tm.Add()
    tm.Add(MENU_US,  (*) => SetMode("US"))
    tm.Add(MENU_JIS, (*) => SetMode("JIS"))
    tm.Add()
    tm.Add(MENU_STARTUP,  ToggleStartup)
    tm.Add(MENU_SETTINGS, OpenSettings)
    tm.Add(MENU_RELOAD,   (*) => Reload())
    tm.Add()
    tm.Add(MENU_EXIT,     (*) => ExitApp())
    tm.Default := MENU_TOGGLE          ; トレイアイコンのダブルクリックで切替
}

UpdateTray() {
    tm := A_TrayMenu
    if (g_Mode = "US") {
        tm.Check(MENU_US)
        tm.Uncheck(MENU_JIS)
    } else {
        tm.Check(MENU_JIS)
        tm.Uncheck(MENU_US)
    }
    if FileExist(STARTUP_LNK)
        tm.Check(MENU_STARTUP)
    else
        tm.Uncheck(MENU_STARTUP)

    A_IconTip := APP_NAME " : " (g_Mode = "US" ? "US配列モード" : "JIS配列モード")
    icon := ICON_DIR "\" (g_Mode = "US" ? "us.ico" : "jis.ico")
    if FileExist(icon)
        TraySetIcon icon
}

;--- 自動起動（スタートアップフォルダにショートカットを置く/消す）-------------
ToggleStartup(*) {
    try {
        if FileExist(STARTUP_LNK) {
            FileDelete STARTUP_LNK
        } else if A_IsCompiled {
            FileCreateShortcut A_ScriptFullPath, STARTUP_LNK, A_ScriptDir, , APP_NAME
        } else {
            FileCreateShortcut A_AhkPath, STARTUP_LNK, A_ScriptDir, '"' A_ScriptFullPath '"', APP_NAME, ICON_DIR "\us.ico"
        }
    } catch as e {
        MsgBox "自動起動の設定を変更できませんでした。`n`n" e.Message, APP_NAME, "Icon!"
    }
    UpdateTray()
}
