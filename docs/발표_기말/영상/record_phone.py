# -*- coding: utf-8 -*-
"""폰 화면을 PC에서 녹화한다(adb screenrecord). 폰은 USB 로 연결하고 'USB 디버깅 허용'을 눌러 둔다.

    python record_phone.py check          # 폰이 보이는지, 앱이 깔려 있는지 확인
    python record_phone.py start          # 녹화 시작(최대 4조각 x 170초, 보이지 않는 창에서 이어서 녹화)
    python record_phone.py stop           # 녹화를 끝내고 파일을 마무리
    python record_phone.py pull           # 폰의 녹화 파일을 raw/ 로 가져오고 폰에서 지운다

안드로이드 screenrecord 는 한 번에 최대 3분(180초)이라 170초씩 끊어 이어서 녹화한다(조각 사이에 1~2초 빈다).
소리는 녹화하지 않는다(목소리는 나중에 합친다). 알림이 찍히지 않게 방해 금지 모드를 켜고 녹화한다.
"""
import glob
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ADB = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Android", "Sdk", "platform-tools", "adb.exe")
PHONE_DIR = "/sdcard"
PREFIX = "f_gmt_demo_"
PIDFILE = os.path.join(HERE, "work", "record.pid")
SEGMENTS = 4
SECONDS = 170
SIZE = "720x1560"


def adb(*args, check=False):
    r = subprocess.run([ADB, *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if check and r.returncode != 0:
        raise SystemExit(r.stderr.strip() or "adb 실패")
    return r


def devices():
    out = adb("devices").stdout.splitlines()[1:]
    return [l.split()[0] for l in out if l.strip().endswith("device")]


def cmd_check():
    d = devices()
    print("연결된 폰:", d or "없음 (USB 연결과 'USB 디버깅 허용'을 확인하세요)")
    if not d:
        return 1
    print("화면 크기:", adb("shell", "wm", "size").stdout.strip())
    pk = adb("shell", "pm", "list", "packages", "com.example.f_gmt_main").stdout.strip()
    print("집중 회복 앱:", pk or "안 깔려 있음")
    return 0


def loop():
    """보이지 않는 프로세스: 조각을 차례로 녹화한다."""
    for i in range(1, SEGMENTS + 1):
        adb("shell", "screenrecord", "--size", SIZE, "--bit-rate", "8000000", "--time-limit", str(SECONDS),
            f"{PHONE_DIR}/{PREFIX}{i}.mp4")


def cmd_start():
    if not devices():
        raise SystemExit("연결된 폰이 없다")
    os.makedirs(os.path.dirname(PIDFILE), exist_ok=True)
    for i in range(1, SEGMENTS + 1):
        adb("shell", "rm", "-f", f"{PHONE_DIR}/{PREFIX}{i}.mp4")
    p = subprocess.Popen([sys.executable, os.path.abspath(__file__), "_loop"],
                         creationflags=0x00000008 | 0x00000200, close_fds=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL)
    open(PIDFILE, "w").write(str(p.pid))
    print("녹화 시작", time.strftime("%H:%M:%S"), "(끝내려면 python record_phone.py stop)")


def cmd_stop():
    if os.path.exists(PIDFILE):
        pid = open(PIDFILE).read().strip()
        subprocess.run(["taskkill", "/PID", pid, "/T", "/F"], capture_output=True)
        os.remove(PIDFILE)
    # SIGINT 를 보내야 mp4 가 정상으로 마무리된다
    adb("shell", "kill -2 $(pidof screenrecord)")
    time.sleep(3)
    print("녹화를 멈췄다", time.strftime("%H:%M:%S"))


def cmd_pull():
    out = os.path.join(HERE, "raw")
    os.makedirs(out, exist_ok=True)
    names = [n.strip().split("/")[-1] for n in adb("shell", "ls", f"{PHONE_DIR}/{PREFIX}*.mp4").stdout.splitlines()
             if PREFIX in n]
    if not names:
        raise SystemExit("폰에 녹화 파일이 없다")
    for n in sorted(names):
        r = adb("pull", f"{PHONE_DIR}/{n}", os.path.join(out, n))
        print(n, r.stdout.strip().splitlines()[-1] if r.stdout.strip() else r.stderr.strip())
    for n in names:
        adb("shell", "rm", "-f", f"{PHONE_DIR}/{n}")
    print("가져온 곳:", out, "(폰의 녹화 파일은 지웠다)")


if __name__ == "__main__":
    c = sys.argv[1] if len(sys.argv) > 1 else "check"
    if c == "_loop":
        loop()
    elif c == "check":
        raise SystemExit(cmd_check())
    elif c == "start":
        cmd_start()
    elif c == "stop":
        cmd_stop()
    elif c == "pull":
        cmd_pull()
    else:
        raise SystemExit(__doc__)
