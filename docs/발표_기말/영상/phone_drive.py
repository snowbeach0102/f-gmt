# -*- coding: utf-8 -*-
"""adb 로 폰 화면을 누르는 작은 도우미(시연 영상 녹화용). 삼성 키보드 2벌식(1440x3120 폰) 기준 좌표다.
한글은 adb 로 못 치므로 자판의 글쇠를 하나씩 눌러서 친다."""
import os
import subprocess
import time

ADB = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Android", "Sdk", "platform-tools", "adb.exe")

# 글쇠 좌표(키보드가 열렸을 때, 1440x3120)
KEYS = {
    "ㅂ": (90, 2190), "ㅈ": (231, 2190), "ㄷ": (369, 2190), "ㄱ": (510, 2190), "ㅅ": (651, 2190),
    "ㅛ": (792, 2190), "ㅕ": (930, 2190), "ㅑ": (1071, 2190), "ㅐ": (1209, 2190), "ㅔ": (1350, 2190),
    "ㅁ": (159, 2403), "ㄴ": (300, 2403), "ㅇ": (441, 2403), "ㄹ": (579, 2403), "ㅎ": (720, 2403),
    "ㅗ": (861, 2403), "ㅓ": (999, 2403), "ㅏ": (1140, 2403), "ㅣ": (1281, 2403),
    "ㅋ": (300, 2610), "ㅌ": (441, 2610), "ㅊ": (579, 2610), "ㅍ": (720, 2610), "ㅠ": (861, 2610),
    "ㅜ": (999, 2610), "ㅡ": (1140, 2610),
    " ": (780, 2820), "DONE": (1311, 2820), "BACK": (1323, 2610),
}
# 「코딩 공부하기」
TEXT_CODING = list("ㅋㅗㄷㅣㅇ") + [" "] + list("ㄱㅗㅇㅂㅜㅎㅏㄱㅣ")


def adb(*args):
    return subprocess.run([ADB, *args], capture_output=True, text=True, encoding="utf-8", errors="replace")


def tap(x, y):
    adb("shell", "input", "tap", str(x), str(y))


def type_keys(keys, gap=0.12):
    for k in keys:
        x, y = KEYS[k]
        tap(x, y)
        time.sleep(gap)


def shot(path):
    with open(path, "wb") as f:
        f.write(subprocess.run([ADB, "exec-out", "screencap", "-p"], capture_output=True).stdout)
