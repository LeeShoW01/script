#Persistent
#SingleInstance Force
SetBatchLines, -1
CoordMode, Pixel, Screen
CoordMode, Mouse, Screen
if (A_OSVersion >= "6.1")
    DllCall("SetProcessDPIAware")

; ========== 基本 ==========
sw := A_ScreenWidth
sh := A_ScreenHeight

; ========== 公告區域（比例） ==========
; 先用我估的值：置中靠上那條帶狀（你可用 Ctrl+8 看框、用熱鍵微調）
global g_Lpct := 0.20, g_Tpct := 0.22, g_Rpct := 0.80, g_Bpct := 0.28
global g_rectShown := false
; 開機載入 region.ini（若有）
IniRead, g_Lpct, %A_ScriptDir%\region.ini, rect, Lpct, %g_Lpct%
IniRead, g_Tpct, %A_ScriptDir%\region.ini, rect, Tpct, %g_Tpct%
IniRead, g_Rpct, %A_ScriptDir%\region.ini, rect, Rpct, %g_Rpct%
IniRead, g_Bpct, %A_ScriptDir%\region.ini, rect, Bpct, %g_Bpct%

getSearchRect(ByRef L, ByRef T, ByRef R, ByRef B) {
    global g_Lpct, g_Tpct, g_Rpct, g_Bpct
    L := Round(A_ScreenWidth  * g_Lpct)
    T := Round(A_ScreenHeight * g_Tpct)
    R := Round(A_ScreenWidth  * g_Rpct)
    B := Round(A_ScreenHeight * g_Bpct)
}

; ========== 區域掃描（PixelSearch）參數 ==========
targetColor  := 0xFFFF66   ; 公告黃字
shadeVar     := 70         ; PixelSearch 色偏容差(0~255)：先 70，誤報→降，漏抓→升
needFrames   := 2          ; 連續命中幀數：2~3
sampleEvery  := 60         ; 掃描間隔(ms)
maxWindowMs  := 8000       ; 最多觀察 8 秒
cooldownMs   := 1000      ; 觸發後冷卻(防抖) 1 秒

; ========== 切頻/進入（比例座標） ==========
step1 := [1712/1920, 1038/1080]
step2 := [1705/1920,  948/1080]
step3 := [1304/1920,  196/1080]
step4 := [ 879/1920,  589/1080]  ; 切頻道
step5 := [1312/1920,  542/1080]  ; 進入遊戲
step6 := [1320/1920,  378/1080]

checkDelay := 10

; ========== 主循環 ==========
Loop {
    found := DetectBoss_ByPixelSearch()

    if (found) {
        TrayTip, 找王系統, ⚔️ 找到王！已暫停（Ctrl+9 繼續 / Ctrl+0 結束）
        SendDiscord("⚔️ 找到王啦！")
        ; （可選）截圖上傳：需 nircmd.exe
        ; file := A_ScriptDir "\temp.png"
        ; CaptureScreen(file), SendDiscordImage(file), FileDelete, %file%
        Pause, On
    } else {
        ClickWithRandom(step1[1],step1[2],5)
        Sleep, 500 + RandomRange(0,200)

        ClickWithRandom(step2[1],step2[2],5)
        Sleep, 500 + RandomRange(0,200)

        ClickWithRandom(step3[1],step3[2],1)
        Sleep, 500 + RandomRange(0,200)

        ClickWithRandom(step4[1],step4[2],5)
        Sleep, 20000 + RandomRange(0,500) ; 等換頻 30s（視情況 35~40s）

        ClickWithRandom(step5[1],step5[2],10)
        Sleep, 3000 + RandomRange(0,300)

        ClickWithRandom(step6[1],step6[2],10)
    }
    Sleep, %checkDelay%
}

; ========== 偵測（區域掃描 + 連續幀 + 冷卻） ==========
DetectBoss_ByPixelSearch() {
    static lastFire := 0
    global targetColor, shadeVar, needFrames, sampleEvery, maxWindowMs, cooldownMs

    if (A_TickCount - lastFire < cooldownMs)
        return false

    getSearchRect(L, T, R, B)
    frames := 0, start := A_TickCount
    while (A_TickCount - start < maxWindowMs) {
        PixelSearch, fx, fy, %L%, %T%, %R%, %B%, %targetColor%, %shadeVar%, RGB Fast
        if (ErrorLevel = 0) {
            frames++
            if (frames >= needFrames) {
                lastFire := A_TickCount
                return true
            }
        } else {
            frames := 0
        }
        Sleep, %sampleEvery%
    }
    return false
}

; ========== 工具 ==========
ClickWithRandom(rx, ry, res) {
    dx := RandomRange(-res, res)
    dy := RandomRange(-res, res)
    tx := Round(A_ScreenWidth * rx) + dx
    ty := Round(A_ScreenHeight * ry) + dy
    Click, %tx%, %ty%
}
RandomRange(min, max) {
    Random, out, %min%, %max%
    return out
}

SendDiscord(Message) {
    url := "https://discord.com/api/webhooks/1407549716413284503/Oyu79BuRvmgXGlTnMatPUIdcG1I2tczS00rHjfyVkoNXe9bGo21Pjkr69xfy3Tssslvb"  ; ← 換成你的 webhook
    userid := "457478323665240065" ;使用者ID
    json := "{""content"":""<@" userid "> " Message """}"
    
    whr := ComObjCreate("WinHttp.WinHttpRequest.5.1")
    whr.Open("POST", url, false)
    whr.SetRequestHeader("Content-Type", "application/json")
    whr.Send(json)
}

; （可選）截圖 + 上傳圖片：需 nircmd.exe 同資料夾
CaptureScreen(filePath) {
    RunWait, % "nircmd.exe savescreenshot """ filePath """",, Hide
}
SendDiscordImage(filePath) {
    url := "https://discord.com/api/webhooks/1407549716413284503/Oyu79BuRvmgXGlTnMatPUIdcG1I2tczS00rHjfyVkoNXe9bGo21Pjkr69xfy3Tssslvb"  ; ← 換成你的
    boundary := "----WebKitFormBoundary7MA4YWxkTrZu0gW"
    CRLF := "`r`n"
    file := FileOpen(filePath, "r")
    if !file
        return
    fileContent := file.Read()
    file.Close()
    whr := ComObjCreate("WinHttp.WinHttpRequest.5.1")
    whr.Open("POST", url, false)
    whr.SetRequestHeader("Content-Type", "multipart/form-data; boundary=" . boundary)
    body := "--" boundary CRLF
    body .= "Content-Disposition: form-data; name=""file""; filename=""shot.png""" CRLF
    body .= "Content-Type: image/png" CRLF CRLF
    body .= fileContent CRLF
    body .= "--" boundary "--" CRLF
    whr.Send(body)
}

; ========== 公告區域：可視化 & 微調 ==========
^8::  ; Ctrl+8 顯示/隱藏紅框
    global g_rectShown
    if (g_rectShown) {
        Gui, RectOverlay:Destroy
        g_rectShown := false
    } else {
        ShowRect()
        g_rectShown := true
    }
return

ShowRect() {
    getSearchRect(L, T, R, B)
    w := R - L, h := B - T
    Gui, RectOverlay:Destroy
    Gui, RectOverlay:+AlwaysOnTop -Caption +ToolWindow +E0x20
    Gui, RectOverlay:Color, FF0000
    WinSet, Transparent, 80, RectOverlay
    Gui, RectOverlay:Show, x%L% y%T% w%w% h%h%, RectOverlay
}

; Ctrl+Alt + 方向鍵 微調（Shift = 大步）
^!Up::
^!Down::
^!Left::
^!Right::
    step := GetKeyState("Shift","P") ? 0.01 : 0.005
    if (A_ThisHotkey = "^!Up")    g_Tpct := Max(0, g_Tpct - step)
    if (A_ThisHotkey = "^!Down")  g_Bpct := Min(1, g_Bpct + step)
    if (A_ThisHotkey = "^!Left")  g_Lpct := Max(0, g_Lpct - step)
    if (A_ThisHotkey = "^!Right") g_Rpct := Min(1, g_Rpct + step)
    if (g_rectShown)
        ShowRect()
return

; F2 儲存區域比例
F2::
    IniWrite, %g_Lpct%, %A_ScriptDir%\region.ini, rect, Lpct
    IniWrite, %g_Tpct%, %A_ScriptDir%\region.ini, rect, Tpct
    IniWrite, %g_Rpct%, %A_ScriptDir%\region.ini, rect, Rpct
    IniWrite, %g_Bpct%, %A_ScriptDir%\region.ini, rect, Bpct
    TrayTip, 找王系統, 區域已儲存到 region.ini
return

; ========== 熱鍵 ==========
^9::Pause    ; Ctrl+9 暫停/繼續
Numpad0::
    Pause, On
    TrayTip, 狀態, 🔴 腳本已暫停（按 1 繼續）
return

; 數字鍵 1 → 繼續
Numpad1::
    Pause, Off
    TrayTip, 狀態, 🟢 腳本繼續執行
return

^0::ExitApp  ; Ctrl+0 結束
