# -*- coding: utf-8 -*-
"""시연 영상 만들기: 폰 녹화 조각 + 큰 자막 + 목소리(edge-tts) → 한 개의 mp4.

실행(이 폴더에서):
    python make_demo_video.py timeline.json -o demo_1min.mp4
필요한 것: Pillow, imageio-ffmpeg(ffmpeg 가 들어 있다), edge-tts(목소리, 인터넷 필요)
          목소리 파일이 tts/edge_line1~4.mp3 로 이미 있으면 인터넷 없이도 된다.

timeline.json 모양 (시각은 녹화 파일 안의 초):
{
  "crop_top": 60,                      # 폰 화면 위쪽에서 잘라 낼 픽셀(상태줄 · 알림 아이콘 가리기, 녹화 크기 기준)
  "cover": [[668, 0, 52, 24], [696, 0, 24, 46]],   # 또는 null : 같은 일을 하되 주변 색으로 칠한다(가장자리 DEBUG 띠에 delogo 보다 낫다)
  "delogo": null,                      # 또는 [x, y, w, h] (여러 칸이면 [[x,y,w,h],[…]]) : 빨간 DEBUG 띠 지우기(녹화 크기 기준, crop_top 을 적용한 뒤 좌표)
  "clips": [
    {"step": 1, "src": "raw/a.mp4", "ss": 3.0, "to": 9.0},
    {"step": 2, "src": "raw/a.mp4", "ss": 12.0, "to": 17.0},
    {"step": 2, "src": "raw/a.mp4", "ss": 20.0, "to": 170.0, "speed": 40, "badge": "3분 경과"},
    {"step": 3, "src": "raw/b.mp4", "ss": 30.0, "to": 42.0},
    {"step": 4, "src": "raw/b.mp4", "ss": 45.0, "to": 52.0}
  ]
}
step 은 1~4(아래 STEPS 의 목소리 줄). 한 step 의 길이는 "녹화 조각 길이 합"과 "목소리 길이 + 0.8초" 중 긴 쪽이고,
모자라면 마지막 장면을 멈춰 둔다.
"""
import argparse
import asyncio
import json
import os
import re
import subprocess
import sys

import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FF = imageio_ffmpeg.get_ffmpeg_exe()
W, H = 1920, 1080
FPS = 30
BG = (19, 36, 43)
INK = (255, 255, 255)
SOFT = (201, 214, 219)
TEAL = (15, 118, 110)
AMBER = (154, 101, 8)
BLUE = (52, 85, 158)
FONT_B = "C:/Windows/Fonts/malgunbd.ttf"
FONT_R = "C:/Windows/Fonts/malgun.ttf"

# 폰 화면 자리
PH_H = 1000
PH_W = 700  # 폰 화면 자리: 700x1000. 녹화(720 폭)의 위쪽 1029줄 창을 잘라 키워 넣는다(글자가 전보다 약 1.5배 크다)
VIEW_H = round(720 * PH_H / PH_W)  # 녹화에서 잘라 쓰는 창의 높이(1029)
PX, PY = 120, 40

# 대본.md 의 ▶ 줄과 같은 말이다. 말(tts)과 자막(text)은 같은 글이고 줄만 나눴다.
STEPS = [
    dict(text=["이번에 할 일을 적고", "공부를 시작합니다."], tts="이번에 할 일을 적고 공부를 시작합니다.", color=TEAL),
    dict(text=["다른 앱으로 나갑니다.", "3분은 빠르게 감았습니다."], tts="다른 앱으로 나갑니다. 3분은 빠르게 감았습니다.", color=TEAL),
    dict(text=["3분이 되자 앱이 올라와서,", "이번에 할 일을 따라 씁니다."], tts="3분이 되자 앱이 올라와서, 이번에 할 일을 따라 씁니다.", color=AMBER),
    dict(text=["이유를 고르면,", "요약에 이탈 시간이 나옵니다."], tts="이유를 고르면, 요약에 이탈 시간이 나옵니다.", color=BLUE),
]
VOICE = "ko-KR-SunHiNeural"


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode != 0:
        print(" ".join(map(str, cmd))[:400])
        print(r.stderr[-1500:])
        raise SystemExit("ffmpeg 실패")
    return r


def media_duration(path):
    r = subprocess.run([FF, "-i", path], capture_output=True, text=True, encoding="utf-8", errors="replace")
    m = re.search(r"Duration: (\d+):(\d+):([\d.]+)", r.stderr)
    return int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3])


# ------------------------------------------------------------------ 목소리 ---
def ensure_tts(voice, regen):
    os.makedirs(os.path.join(HERE, "tts"), exist_ok=True)
    paths = [os.path.join(HERE, "tts", f"edge_line{i}.mp3") for i in range(1, 5)]
    need = [i for i, p in enumerate(paths) if regen or not os.path.exists(p)]
    if need:
        import edge_tts

        async def go():
            for i in need:
                await edge_tts.Communicate(STEPS[i]["tts"], voice, rate="+0%").save(paths[i])

        asyncio.run(go())
    return paths


# ------------------------------------------------------------------- 그림 ---
def font(path, size):
    return ImageFont.truetype(path, size)


def make_background(out):
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([PX - 14, PY - 14, PX + PH_W + 14, PY + PH_H + 14], radius=56,
                        fill=(10, 14, 16), outline=(78, 88, 92), width=3)
    d.text((1030, 120), "복귀 미션 시연", font=font(FONT_B, 44), fill=SOFT)
    im.save(out)


def make_caption(step_no, step, out):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy, r = 960, 470, 58
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=step["color"])
    f = font(FONT_B, 66)
    d.text((cx, cy), str(step_no), font=f, fill=INK, anchor="mm")
    f2 = font(FONT_B, 56)
    y = 418
    for line in step["text"]:
        d.text((1045, y), line, font=f2, fill=INK)
        y += 96
    im.save(out)


def make_badge(text, out):
    f = font(FONT_B, 46)
    label = f"{text}  ▶▶"
    box = ImageDraw.Draw(Image.new("RGB", (10, 10))).textbbox((0, 0), label, font=f)
    tw, th = box[2] - box[0], box[3] - box[1]
    w, h = tw + 70, th + 44
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=h // 2, fill=(154, 101, 8, 235))
    d.text((w // 2, h // 2), label, font=f, fill=INK, anchor="mm")
    im.save(out)
    return w, h


# ------------------------------------------------------------------ 본체 ---
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("timeline")
    ap.add_argument("-o", "--out", default="demo_1min.mp4")
    ap.add_argument("--voice", default=VOICE)
    ap.add_argument("--regen", action="store_true", help="목소리 파일을 다시 만든다")
    ap.add_argument("--work", default=os.path.join(HERE, "work"))
    args = ap.parse_args()

    os.makedirs(args.work, exist_ok=True)
    tl = json.load(open(args.timeline, encoding="utf-8"))
    base = os.path.dirname(os.path.abspath(args.timeline))
    tts = ensure_tts(args.voice, args.regen)
    tts_dur = [media_duration(p) for p in tts]

    # 1) step 마다 길이 정하기
    clips = tl["clips"]
    by_step = {s: [c for c in clips if c["step"] == s] for s in range(1, 5)}
    for s, cs in by_step.items():
        if not cs:
            raise SystemExit(f"step {s} 에 녹화 조각이 없다")
    step_len, extra = {}, {}
    for s, cs in by_step.items():
        native = sum((c["to"] - c["ss"]) / c.get("speed", 1) for c in cs)
        step_len[s] = max(native, tts_dur[s - 1] + 0.8)
        extra[s] = step_len[s] - native

    # 2) 녹화 조각을 같은 모양으로 잘라 붙이기
    crop_top = tl.get("crop_top", 0)
    delogo = tl.get("delogo")
    segs = []
    for i, c in enumerate(clips):
        speed = c.get("speed", 1)
        last_in_step = c is by_step[c["step"]][-1]
        vf = [f"scale=720:1560:force_original_aspect_ratio=decrease,pad=720:1560:(ow-iw)/2:(oh-ih)/2:color=black"]
        if crop_top:
            vf.append(f"crop=720:{1560 - crop_top}:0:{crop_top}")
        if delogo:
            rects = delogo if isinstance(delogo[0], list) else [delogo]
            for x, y, w, h in rects:
                vf.append(f"delogo=x={x}:y={y}:w={w}:h={h}")
        cover = tl.get("cover")
        if cover:
            # 빨간 DEBUG 띠 자리를 그 조각의 앱 막대 색(조각 처음 화면의 한 점)으로 칠한다. delogo 는 가장자리에 못 쓴다.
            src0 = c["src"] if os.path.isabs(c["src"]) else os.path.join(base, c["src"])
            png = os.path.join(args.work, f"probe{i}.png")
            run([FF, "-y", "-ss", str(c.get("cover_at", c["ss"] + 0.05)), "-i", src0, "-frames:v", "1", png])
            rgb = Image.open(png).convert("RGB").getpixel((400, crop_top + 8))
            col = "0x%02x%02x%02x" % rgb
            for x, y, w, h in cover:
                vf.append(f"drawbox=x={x}:y={y}:w={w}:h={h}:color={col}:t=fill")
        vy = int(c.get("vy", 0))  # 폰 화면 위에서 몇 줄 아래부터 잘라 쓸지(0 = 위쪽, 최대 1500-VIEW_H)
        vf.append(f"crop=720:{VIEW_H}:0:{min(vy, 1560 - crop_top - VIEW_H)}")
        vf.append(f"setpts=PTS/{speed}")
        vf.append(f"fps={FPS}")
        # 폰 녹화는 화면이 안 변하면 프레임이 안 생겨서(가변 프레임), 정지 화면 뒤쪽이 몇 초씩 늘어날 수 있다 → 길이를 잘라 맞춘다
        vf.append(f"trim=duration={(c['to'] - c['ss']) / speed:.3f}")
        vf.append("setpts=PTS-STARTPTS")
        vf.append(f"scale={PH_W}:{PH_H}:force_original_aspect_ratio=decrease")
        vf.append(f"pad={PH_W}:{PH_H}:(ow-iw)/2:(oh-ih)/2:color=black")
        if last_in_step and extra[c["step"]] > 0.01:
            vf.append(f"tpad=stop_mode=clone:stop_duration={extra[c['step']]:.3f}")
        out = os.path.join(args.work, f"seg{i}.mp4")
        src = c["src"] if os.path.isabs(c["src"]) else os.path.join(base, c["src"])
        run([FF, "-y", "-ss", str(c["ss"]), "-to", str(c["to"]), "-i", src, "-vf", ",".join(vf), "-an",
             "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p", "-r", str(FPS), out])
        segs.append(out)
    listf = os.path.join(args.work, "list.txt")
    with open(listf, "w", encoding="utf-8") as f:
        for p in segs:
            f.write("file '" + p.replace("\\", "/") + "'\n")
    phone = os.path.join(args.work, "phone.mp4")
    run([FF, "-y", "-f", "concat", "-safe", "0", "-i", listf, "-c", "copy", phone])
    total = media_duration(phone)

    # 3) 시각표(출력 영상 기준)
    starts, t = {}, 0.0
    for s in range(1, 5):
        starts[s] = t
        t += step_len[s]
    # 빠르게 감기 배지 시각(출력 영상 기준)
    badges = []
    for s in range(1, 5):
        tt = starts[s]
        for c in by_step[s]:
            d = (c["to"] - c["ss"]) / c.get("speed", 1)
            if c.get("badge"):
                badges.append((tt, tt + d, c["badge"]))
            tt += d

    # 4) 그림 만들기
    bg = os.path.join(args.work, "bg.png")
    make_background(bg)
    caps = []
    for s in range(1, 5):
        p = os.path.join(args.work, f"cap{s}.png")
        make_caption(s, STEPS[s - 1], p)
        caps.append(p)
    badge_imgs = []
    for i, (a, b, text) in enumerate(badges):
        p = os.path.join(args.work, f"badge{i}.png")
        bw, bh = make_badge(text, p)
        badge_imgs.append((p, bw, bh, a, b))

    # 5) 합치기
    cmd = [FF, "-y", "-loop", "1", "-framerate", str(FPS), "-i", bg, "-i", phone]
    for p in caps:
        cmd += ["-loop", "1", "-framerate", str(FPS), "-i", p]
    for p, *_ in badge_imgs:
        cmd += ["-loop", "1", "-framerate", str(FPS), "-i", p]
    for p in tts:
        cmd += ["-i", p]
    n_img = 2 + len(caps) + len(badge_imgs)
    fc = [f"[0:v][1:v]overlay=x={PX}:y={PY}[v0]"]
    cur = "v0"
    for s in range(1, 5):
        a, b = starts[s], starts[s] + step_len[s]
        nxt = f"v{s}"
        fc.append(f"[{cur}][{1 + s}:v]overlay=0:0:enable='between(t,{a:.3f},{b:.3f})'[{nxt}]")
        cur = nxt
    for i, (p, bw, bh, a, b) in enumerate(badge_imgs):
        nxt = f"vb{i}"
        fc.append(f"[{cur}][{6 + i}:v]overlay=x={PX + (PH_W - bw) // 2}:y={PY + 40}:enable='between(t,{a:.3f},{b:.3f})'[{nxt}]")
        cur = nxt
    labels = []
    for s in range(1, 5):
        ms = int((starts[s] + 0.25) * 1000)
        fc.append(f"[{n_img + s - 1}:a]adelay={ms}|{ms},volume=1.0[a{s}]")
        labels.append(f"[a{s}]")
    fc.append("".join(labels) + f"amix=inputs=4:normalize=0:duration=longest,apad=whole_dur={total:.3f}[aout]")
    out = args.out if os.path.isabs(args.out) else os.path.join(HERE, args.out)
    cmd += ["-filter_complex", ";".join(fc), "-map", f"[{cur}]", "-map", "[aout]", "-t", f"{total:.3f}",
            "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-r", str(FPS),
            "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", out]
    run(cmd)

    # 6) 자막 파일(.srt): 영상 플레이어에서 따로 켤 수 있다
    def ts(x):
        ms = int(round(x * 1000))
        return f"{ms // 3600000:02d}:{ms // 60000 % 60:02d}:{ms // 1000 % 60:02d},{ms % 1000:03d}"

    srt = os.path.splitext(out)[0] + ".srt"
    with open(srt, "w", encoding="utf-8") as f:
        for s in range(1, 5):
            a = starts[s] + 0.2
            b = starts[s] + step_len[s] - 0.1
            f.write(f"{s}\n{ts(a)} --> {ts(b)}\n" + "\n".join(STEPS[s - 1]["text"]) + "\n\n")
    print("영상", out, round(media_duration(out), 1), "초")
    print("자막", srt)
    print("step 시작:", {s: round(starts[s], 1) for s in starts}, "목소리 길이:", [round(d, 1) for d in tts_dur])


if __name__ == "__main__":
    main()
