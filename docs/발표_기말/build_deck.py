# -*- coding: utf-8 -*-
"""기말 발표 장표(5장) 만들기.

실행: python build_deck.py   (이 폴더에서. python-pptx 와 Pillow 가 필요하다)
만드는 것: 집중회복_기말발표.pptx, img/zoom1~3.png(폰 실제 화면을 핵심 부분만 크게 자른 그림)
발표자 노트는 대본.md 의 <!--note:N--> 블록에서 가져온다. 대본을 고치면 다시 실행한다.

양식: 12주차 중간발표 안내 사진(폰 화면 3개 + 주제·문제·핵심 가치, 글자는 적게)을 따르고,
기말 공지(3~5장, 큰 글자, 영상 링크, 채점 기준 3개)에 맞췄다.
2026-12-09 교수님 피드백: "PPT 안 글은 최소화" → 문장을 없애고 낱말·짧은 구절만 둔다(자세한 말은 대본).
                         "2쪽 폰 화면이 잘 안 보인다" → 폰 화면을 통째로 줄여 넣지 않고 핵심만 크게 자른다.

AWS 가 되면: 장표 4 의 '서버' 칸(slide4 함수)과 대본.md 의 장표 4 노트를 고치고 다시 실행한다.
"""
import os
import re
import shutil
import subprocess
import zipfile

from lxml import etree
from PIL import Image, ImageDraw
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.oxml.ns import qn
from pptx.util import Inches, Pt

HERE = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(HERE, "img")
OUT = os.path.join(HERE, "집중회복_기말발표.pptx")
SCRIPT_MD = os.path.join(HERE, "대본.md")
VIDEO_LINK = "demo_1min.mp4"  # (영상을 pptx 안에 못 넣었을 때 쓰는) 같은 폴더의 영상 파일 링크. 인터넷 주소로 바꿔도 된다.
VIDEO_FILE = os.path.join(HERE, "demo_1min.mp4")  # 있으면 장표 5에 pptx 안으로 넣는다(embed_video.ps1)
EMBED_PS1 = os.path.join(HERE, "embed_video.ps1")
TOTAL = 5

FONT = "맑은 고딕"
# 색: 앱의 청록 + 따뜻한 포인트. 중간발표 장표와 같은 계열이다.
INK = "1F2933"
GRAY = "5F6B73"
GRAY_BAR = "5F6B73"
BG = "FBFBF9"
TEAL = "0F766E"
TEAL_D = "0B4F4A"
TEAL_L = "DDEFEB"
TEAL_B = "A9D4CC"
CORAL = "B03A22"
CORAL_L = "F6E1DB"
CORAL_B = "E6B5A9"
AMBER = "8A5A06"
AMBER_L = "FBEFD3"
AMBER_B = "E8CB8C"
BLUE = "34559E"
BLUE_L = "E3E9F6"
BLUE_B = "B5C4E6"
PURPLE = "6B4FA0"
PURPLE_L = "ECE6F5"
PURPLE_B = "CBBFE3"
WHITE = "FFFFFF"
LINE = "D9DEE1"
LINE_D = "BDC5CA"


def rgb(h):
    return RGBColor.from_string(h)


# ---------------------------------------------------------------- 글 ---
def set_fonts(run, size, bold, color, font=FONT):
    f = run.font
    f.size = Pt(size)
    f.bold = bold
    f.color.rgb = rgb(color)
    f.name = font
    rpr = run._r.get_or_add_rPr()
    rpr.set("lang", "ko-KR")
    for tag in ("a:ea", "a:cs"):
        el = rpr.find(qn(tag))
        if el is None:
            el = etree.SubElement(rpr, qn(tag))
        el.set("typeface", font)


ALIGN = {"l": PP_ALIGN.LEFT, "c": PP_ALIGN.CENTER, "r": PP_ALIGN.RIGHT}
ANCHOR = {"t": MSO_ANCHOR.TOP, "m": MSO_ANCHOR.MIDDLE, "b": MSO_ANCHOR.BOTTOM}


def fill_paras(tf, paras, size, color, bold, align, line, space_after, font):
    if isinstance(paras, str):
        paras = paras.split("\n")
    first = True
    for item in paras:
        p = tf.paragraphs[0] if first else tf.add_paragraph()
        first = False
        p.alignment = ALIGN[align]
        p.line_spacing = line
        p.space_after = Pt(space_after)
        runs = [(item, {})] if isinstance(item, str) else item
        for text, opt in runs:
            r = p.add_run()
            r.text = text
            set_fonts(r, opt.get("size", size), opt.get("bold", bold),
                      opt.get("color", color), opt.get("font", font))


def add_text(slide, x, y, w, h, paras, size=22, color=INK, bold=False, align="l",
             anchor="t", line=1.0, space_after=0, name=None, font=FONT):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = ANCHOR[anchor]
    fill_paras(tf, paras, size, color, bold, align, line, space_after, font)
    if name:
        tb.name = name
    return tb


def box(slide, x, y, w, h, fill=None, line=None, line_w=1.0, radius=0.2,
        shape=MSO_SHAPE.ROUNDED_RECTANGLE, name=None):
    s = slide.shapes.add_shape(shape, Inches(x), Inches(y), Inches(w), Inches(h))
    if shape == MSO_SHAPE.ROUNDED_RECTANGLE:
        s.adjustments[0] = min(0.5, radius / min(w, h))
    if fill:
        s.fill.solid()
        s.fill.fore_color.rgb = rgb(fill)
    else:
        s.fill.background()
    if line:
        s.line.color.rgb = rgb(line)
        s.line.width = Pt(line_w)
    else:
        s.line.fill.background()
    s.shadow.inherit = False
    if name:
        s.name = name
    return s


def shape_text(s, paras, size, color, bold=True, align="c", anchor="m", mx=0.08, my=0.04,
               wrap=True):
    tf = s.text_frame
    tf.word_wrap = wrap
    tf.margin_left = tf.margin_right = Inches(mx)
    tf.margin_top = tf.margin_bottom = Inches(my)
    tf.vertical_anchor = ANCHOR[anchor]
    fill_paras(tf, paras, size, color, bold, align, 1.0, 0, FONT)


def circle_num(slide, x, y, d, text, fill, size=22, color=WHITE, name=None):
    c = box(slide, x, y, d, d, fill=fill, shape=MSO_SHAPE.OVAL, name=name)
    shape_text(c, text, size, color, mx=0, my=0)
    return c


def pill(slide, x, y, w, h, text, fill, color, size=20, line=None, name=None, mx=0.08,
         wrap=True):
    p = box(slide, x, y, w, h, fill=fill, line=line, radius=h / 2, name=name)
    shape_text(p, text, size, color, mx=mx, wrap=wrap)
    return p


# ------------------------------------------------------------ 공통 틀 ---
def new_slide(prs):
    s = prs.slides.add_slide(prs.slide_layouts[6])
    s.background.fill.solid()
    s.background.fill.fore_color.rgb = rgb(BG)
    return s


def header(slide, n):
    add_text(slide, 0.6, 0.25, 3.6, 0.3, "집중 회복 · 기말발표", size=16, color=GRAY,
             bold=True, name="머리글")
    add_text(slide, 11.73, 0.25, 1.0, 0.3, f"{n} / {TOTAL}", size=16, color=GRAY,
             bold=True, align="r", name="쪽 번호")


def title(slide, text, sub_runs=None, size=40, sub_y=1.33):
    add_text(slide, 0.6, 0.55, 12.13, 0.7, text, size=size, color=TEAL, bold=True,
             name="제목")
    if sub_runs:
        add_text(slide, 0.6, sub_y, 12.13, 0.5, [sub_runs], size=26, color=INK,
                 name="부제")


def hi(text, color=TEAL):
    return (text, {"bold": True, "color": color})


def plain(text):
    return (text, {})


# ----------------------------------------------- 폰 실제 화면: 핵심만 크게 ---
# 11/16에 폰에서 찍은 실제 화면(img/src_phone1~3.png, 1440 폭)에서 말하려는 부분만 잘라 키운다.
# bbox = (x0, y0, x1, y1) 원본 픽셀. 반드시 보여 줄 범위이고, 틀의 가로세로 비율에 맞춰 넓힌다.
FRAME_W, FRAME_H = 3.9, 3.65  # 장표에서 틀의 크기(인치)
CROPS = [
    # 1 이탈 기록: "방금 이탈은 어떤 이유였나요?" + 이유 4개(이탈로 세는 것)
    ("src_phone1.png", (60, 1395, 930, 2420), TEAL, FRAME_H),
    # 2 복귀 미션: 제목 · 따라 쓸 문장 · 입력칸 · 돌아왔어요 (오른쪽은 일부러 자름)
    ("src_phone2.png", (80, 285, 940, 1320), AMBER, FRAME_H),
    # 3 복귀 확인: 맨 위 띠 "평균 2분 27초 만에 돌아왔어요"만 크게(표는 작아서 읽히지 않으므로 뺐다). 가로로 긴 틀.
    ("src_phone3.png", (270, 335, 980, 525), BLUE, 1.04),
]


def crop_window(img_w, img_h, bbox, aspect):
    """bbox 를 포함하면서 가로/세로 = aspect 인 창을 돌려준다(그림 밖으로 나가면 밀어 넣는다)."""
    x0, y0, x1, y1 = bbox
    w, h = x1 - x0, y1 - y0
    if w / h < aspect:
        w = h * aspect
    else:
        h = w / aspect
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    left = min(max(cx - w / 2, 0), img_w - w)
    top = min(max(cy - h / 2, 0), img_h - h)
    return round(left), round(top), round(left + w), round(top + h)


def make_frames():
    """CROPS 대로 잘라 둥근 모서리 + 색 테두리를 입힌 zoom1~3.png 를 만든다. 반환: 경로 목록."""
    ss = 3
    radius, border = 46, 8
    paths = []
    for i, (name, bbox, color, fh) in enumerate(CROPS, start=1):
        out_w, out_h = round(FRAME_W * 300), round(fh * 300)  # 300dpi
        src = Image.open(os.path.join(IMG, name)).convert("RGBA")
        box_ = crop_window(src.width, src.height, bbox, FRAME_W / fh)
        im = src.crop(box_).resize((out_w, out_h), Image.LANCZOS)
        mask = Image.new("L", (out_w * ss, out_h * ss), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            [0, 0, out_w * ss - 1, out_h * ss - 1], radius=radius * ss, fill=255)
        mask = mask.resize((out_w, out_h), Image.LANCZOS)
        frame = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 0))
        frame.paste(im, (0, 0), mask)
        ring = Image.new("RGBA", (out_w * ss, out_h * ss), (0, 0, 0, 0))
        bw = border * (1.5 if i == 2 else 1)  # 핵심 기능(가운데)은 테두리를 굵게
        ImageDraw.Draw(ring).rounded_rectangle(
            [0, 0, out_w * ss - 1, out_h * ss - 1], radius=radius * ss,
            outline="#" + color, width=round(bw * ss))
        ring = ring.resize((out_w, out_h), Image.LANCZOS)
        frame.alpha_composite(ring)
        path = os.path.join(IMG, f"zoom{i}.png")
        frame.save(path)
        paths.append(path)
        print("zoom", i, box_, "->", out_w, "x", out_h)
    return paths


def add_picture(slide, path, x, y, w, h, descr):
    pic = slide.shapes.add_picture(path, Inches(x), Inches(y), Inches(w), Inches(h))
    pic._element.nvPicPr.cNvPr.set("descr", descr)
    return pic


# --------------------------------------------------------------- 장표 1 ---
def slide1(prs):
    """3-1 채점: 주제·사용자, 문제, 확인한 사실(+확인 방법), 아직 모르는 가정(+확인 방법)."""
    s = new_slide(prs)
    header(s, 1)
    title(s, "집중 회복", [hi("이탈"), plain("을 재고, "), hi("의식하고 돌아오게"),
                          plain(" 돕는 앱")], size=48, sub_y=1.4)

    cards = [
        (0.6, "1", "주제 · 사용자", TEAL, TEAL_L, TEAL_B,
         [[hi("숏폼에 끊기는 대학생", INK)], [plain("이탈 기록 + 복귀 돕기")]], "주제 칸"),
        (6.78, "2", "문제", CORAL, CORAL_L, CORAL_B,
         [[plain("숏폼 → 집중이 끊김")], [plain("총 시간만 보여 "), hi("언제 · 왜", INK), plain(" 모름")]],
         "문제 칸"),
    ]
    for x, n, label, c, lf, lb, body, nm in cards:
        box(s, x, 2.0, 5.95, 1.85, fill=lf, line=lb, radius=0.25, name=nm)
        circle_num(s, x + 0.25, 2.14, 0.55, n, c, size=24, name=nm + " 번호")
        add_text(s, x + 1.0, 2.14, 4.6, 0.55, label, size=28, bold=True, anchor="m",
                 name=nm + " 제목")
        add_text(s, x + 0.3, 2.85, 5.45, 0.9, body, size=26, line=1.0, space_after=4,
                 name=nm + " 글")

    # 막대 그림 (개념도)
    box(s, 0.6, 4.0, 12.13, 1.3, fill=WHITE, line=LINE, radius=0.25, name="막대 카드")
    add_text(s, 0.9, 4.1, 2.2, 0.4, "총 시간만", size=22, bold=True, anchor="m")
    add_text(s, 0.9, 4.65, 2.2, 0.4, "집중 회복", size=22, bold=True, color=TEAL, anchor="m")
    bx, bw = 3.2, 9.25
    gbar = box(s, bx, 4.1, bw, 0.4, fill=GRAY_BAR, radius=0.2, name="회색 막대")
    shape_text(gbar, "총 1시간 — 끊긴 곳 모름", 20, WHITE)
    box(s, bx, 4.65, bw, 0.4, fill=TEAL, radius=0.2, name="청록 막대")
    for a, b in [(0.21, 0.28), (0.48, 0.59), (0.72, 0.77)]:
        seg = box(s, bx + a * bw, 4.65, (b - a) * bw, 0.4, fill="E0836A",
                  shape=MSO_SHAPE.RECTANGLE, name="이탈 구간")
        if b - a >= 0.07:  # 가장 넓은 두 구간에 "이탈"이라고 직접 적는다(범례를 따로 안 봐도 되게)
            shape_text(seg, "이탈", 18, INK, mx=0, my=0)
            seg.text_frame.word_wrap = False
    add_text(s, 7.2, 5.31, 5.53, 0.32, "※ 개념도(예시)", size=18, color=GRAY,
             align="r", name="개념도 안내")

    # 사실 / 가정 (각각 확인한 방법 · 확인할 방법)
    chips = [
        (0.6, "사실", TEAL, TEAL_B, None,
         [[plain("숏폼 잠깐 보려다 길게 봄")], [hi("확인: ", TEAL), plain("직접 겪음")]]),
        (6.78, "가정", AMBER, AMBER_B, "확인 전",
         [[plain("복귀 미션 → 복귀 시간 단축")],
          [hi("확인: ", AMBER), plain("켠 날 · 끈 날 비교,")], [plain("친구 2~3명 질문")]]),
    ]
    for x, tag, tc, lc, sub, lines in chips:
        box(s, x, 5.68, 5.95, 1.5, fill=WHITE, line=lc, radius=0.2, name=f"{tag} 칸")
        if sub:
            p = box(s, x + 0.2, 6.03, 1.2, 0.8, fill=tc, radius=0.4, name=f"{tag} 표시")
            shape_text(p, [[(tag, {})], [(sub, {"size": 16, "bold": False})]], 22, WHITE)
        else:
            pill(s, x + 0.2, 6.13, 1.2, 0.6, tag, tc, WHITE, size=24, name=f"{tag} 표시")
        add_text(s, x + 1.65, 5.73, 4.2, 1.4, lines, size=22, anchor="m", line=1.0,
                 space_after=4, name=f"{tag} 글")
    return s


# --------------------------------------------------------------- 장표 2 ---
def slide2(prs, frames):
    """3-1 채점: 핵심 가치 = 핵심 기능 + 사용자의 일이 어떻게 달라지는지. 폰 실제 화면을 핵심만 크게."""
    s = new_slide(prs)
    header(s, 2)
    title(s, "핵심 가치", [hi("언제 · 왜"), plain(" 끊기는지 알고, "), hi("의식하고"),
                          plain(" 돌아오기")])
    cols = [
        ("이탈 기록", TEAL, "언제 · 왜 나갔나",
         "이탈 이유를 고르는 화면(11/16 폰 실제 화면, 일부 확대)"),
        ("복귀 미션", AMBER, "의식하고 돌아오기",
         "복귀 미션 화면: 이번에 할 일을 따라 쓴다(11/16 폰 실제 화면, 일부 확대)"),
        ("복귀 확인", BLUE, "얼마나 빨리 돌아왔나",
         "세션 요약 화면의 맨 위 띠: 평균 2분 27초 만에 돌아왔어요(11/16 폰 실제 화면, 일부 확대)"),
    ]
    gap = (12.13 - 3 * FRAME_W) / 2
    for i, ((lab, c, tagline, descr), path) in enumerate(zip(cols, frames)):
        x = 0.6 + i * (FRAME_W + gap)
        circle_num(s, x, 1.98, 0.52, str(i + 1), c, size=22, name="번호")
        add_text(s, x + 0.68, 1.97, 1.8, 0.54, lab, size=28, bold=True, color=c, anchor="m",
                 name="화면 이름")
        if i == 1:
            pill(s, x + FRAME_W - 1.38, 2.0, 1.38, 0.46, "핵심 기능", AMBER, WHITE, size=19,
                 name="핵심 기능 표시", mx=0.0, wrap=False)
        fh = CROPS[i][3]  # 틀 높이(인치): 위쪽 칸 안에서 세로 가운데에 놓는다
        add_picture(s, path, x, 2.62 + (FRAME_H - fh) / 2, FRAME_W, fh, descr)
        add_text(s, x, 6.4, FRAME_W, 0.45, tagline, size=24, bold=True, color=c, align="c",
                 anchor="m", name="한마디")
    add_text(s, 0.6, 6.93, 12.13, 0.32, "※ 11/16 폰에서 찍은 실제 화면(일부 확대) · 숫자는 그날 기록",
             size=18, color=GRAY, name="폰 화면 안내")
    return s


# --------------------------------------------------------------- 장표 3 ---
def slide3(prs):
    """3-2 채점: 실제로 한 작업 한 건(검수 워크플로우 만들기)으로 다섯 줄을 설명한다."""
    s = new_slide(prs)
    header(s, 3)
    title(s, "AI 활용", [plain("한 가지 작업: "), hi("검수 워크플로우 만들기")])
    rows = [
        (TEAL, TEAL_L, TEAL_B, "AI에 한 요청", "검수 워크플로우 · 빠짐없어야 끝"),
        (AMBER, AMBER_L, AMBER_B, "결과 검토", "테스트 20개 통과 → 문제 찾아 27개"),
        (BLUE, BLUE_L, BLUE_B, "준 자료", "과제 문구 → 자동 검사로"),
        (PURPLE, PURPLE_L, PURPLE_B, "AI 지침 · 스킬", "검수 스킬: 바뀐 파일 다시 확인"),
        (CORAL, CORAL_L, CORAL_B, "워크플로우", None),
    ]
    y0, pitch, rh = 1.95, 1.0, 0.88
    for i, (c, lf, lb, label, line) in enumerate(rows):
        y = y0 + i * pitch
        box(s, 0.6, y, 12.13, rh, fill=lf, line=lb, radius=0.2, name=f"줄 {label}")
        circle_num(s, 0.85, y + 0.17, 0.54, str(i + 1), c, size=22, name="줄 번호")
        add_text(s, 1.65, y, 3.0, rh, label, size=28, bold=True, color=c, anchor="m",
                 name="줄 제목")
        if line:
            add_text(s, 4.85, y, 7.7, rh, line, size=26, anchor="m", name="줄 글")
    # 다섯째 줄: 흐름 그림 (요청 저장 → 항목 연결 → 근거 적기 → 판정)
    y = y0 + 4 * pitch
    steps = [("요청 저장", 1.75), ("항목 연결", 1.75), ("근거 적기", 1.75), ("판정", 1.05)]
    px, ph, pg = 4.85, 0.56, 0.42
    x = px
    for j, (t, pw) in enumerate(steps):
        pill(s, x, y + (rh - ph) / 2, pw, ph, t, WHITE, CORAL, size=24, line=CORAL_B,
             name="흐름 칸", mx=0.04)
        if j < len(steps) - 1:
            add_text(s, x + pw, y + (rh - ph) / 2, pg, ph, "→", size=26, bold=True,
                     color=CORAL, align="c", anchor="m", name="흐름 화살표")
        x += pw + pg
    return s


# --------------------------------------------------------------- 장표 4 ---
def slide4(prs):
    """3-3 채점: 개발 과정 4단계(미션 키보드)와 목표 달성 4칸(복귀 미션) + 서버 현황."""
    s = new_slide(prs)
    header(s, 4)
    title(s, "과정과 결과")

    # 왼쪽: 개발 과정
    box(s, 0.6, 1.6, 5.95, 5.5, fill=WHITE, line=LINE, radius=0.25, name="개발 과정 칸")
    add_text(s, 0.9, 1.72, 5.4, 0.5, "개발 과정 · 미션 화면 키보드", size=24, bold=True,
             color=TEAL, anchor="m", name="개발 과정 제목")
    steps = [
        ("처음", "칸을 눌러야 키보드", TEAL),
        ("원인", "앱이 올라올 때 키보드 숨김", AMBER),
        ("고침", "0.3초 뒤 다시 띄움", BLUE),
        ("결과", "폰에서 저절로 뜸", TEAL),
    ]
    line_x = 0.95
    box(s, line_x + 0.27, 2.85, 0.03, 3.4, fill=LINE_D, shape=MSO_SHAPE.RECTANGLE,
        name="과정 선")
    for i, (lab, txt, c) in enumerate(steps):
        y = 2.45 + i * 1.15
        circle_num(s, line_x, y + 0.08, 0.56, str(i + 1), c, size=22, name="과정 번호")
        add_text(s, 1.8, y, 4.6, 0.4, lab, size=22, bold=True, color=c, name="과정 이름")
        add_text(s, 1.8, y + 0.42, 4.6, 0.5, txt, size=24, name="과정 글")

    # 오른쪽 위: 목표 달성
    box(s, 6.78, 1.6, 5.95, 3.95, fill=TEAL_L, line=TEAL_B, radius=0.25, name="목표 달성 칸")
    add_text(s, 7.08, 1.72, 5.4, 0.5, "목표 달성 · 복귀 미션", size=24, bold=True,
             color=TEAL, anchor="m", name="목표 달성 제목")
    goal_rows = [
        ("목표", "언제·왜 알고 빨리 돌아오기"),
        ("기준", "나간 지 3분쯤 미션 화면"),
        ("확인", "미션 켜고 홈에서 3분 기다림"),
        ("결과", "약 3분 6초 → 기준 충족 ✓"),
    ]
    for i, (lab, txt) in enumerate(goal_rows):
        y = 2.4 + i * 0.78
        add_text(s, 7.08, y, 0.85, 0.62, lab, size=24, bold=True, color=TEAL, anchor="m",
                 name="목표 이름")
        add_text(s, 7.95, y, 4.75, 0.62, txt, size=24, anchor="m", name="목표 글",
                 bold=(i == 3))

    # 오른쪽 아래: 서버 (중간발표 목표)
    box(s, 6.78, 5.7, 5.95, 1.4, fill=WHITE, line=LINE, radius=0.25, name="서버 칸")
    add_text(s, 7.08, 5.75, 5.5, 1.3,
             [[("△ ", {"bold": True, "color": AMBER}), ("서버 저장 · 조회: 내 PC까지", {"bold": True, "color": AMBER})],
              [("✕ ", {"bold": True, "color": CORAL}), ("AWS · 서버 통계: 아직", {"bold": True, "color": CORAL})]],
             size=24, anchor="m", line=1.0, space_after=4, name="서버 글")
    return s


# --------------------------------------------------------------- 장표 5 ---
def slide5(prs):
    """시연: 핵심 기능 한 가지(복귀 미션)의 30초~1분 영상. 여기서는 링크용 틀을 그리고, 영상 파일이 있으면 main() 끝의 embed_video()가 이 틀을 지우고 영상을 pptx 안에 직접 넣는다."""
    s = new_slide(prs)
    header(s, 5)
    title(s, "시연", [plain("핵심 기능 하나: "), hi("복귀 미션")])
    player = box(s, 0.6, 2.1, 7.2, 4.0, fill="13242B", radius=0.3, name="영상 틀")
    player.click_action.hyperlink.address = VIDEO_LINK
    play = box(s, 3.5, 3.4, 1.4, 1.4, fill=TEAL, shape=MSO_SHAPE.OVAL, name="재생 버튼")
    play.click_action.hyperlink.address = VIDEO_LINK
    tri = box(s, 3.97, 3.77, 0.55, 0.66, fill=WHITE, shape=MSO_SHAPE.ISOSCELES_TRIANGLE,
              name="재생 삼각형")
    tri.rotation = 90
    tri.click_action.hyperlink.address = VIDEO_LINK
    add_text(s, 0.9, 6.3, 6.6, 0.45, "시연 영상", size=22, bold=True,
             color=GRAY, align="c", name="영상 안내")
    # 영상의 자막 번호(1~4)·색과 같게 맞춘다
    steps = ["할 일 적고 시작", "다른 앱으로 나가기", "앱이 올라와 따라 쓰기", "이유 고르기 → 요약"]
    colors = [TEAL, TEAL, AMBER, BLUE]
    for i, (t, c) in enumerate(zip(steps, colors)):
        y = 2.25 + i * 1.2
        circle_num(s, 8.3, y, 0.66, str(i + 1), c, size=26, name="순서 번호")
        add_text(s, 9.2, y, 3.6, 0.66, t, size=24, anchor="m", name="순서 글")
    return s


# ------------------------------------------------------------ 발표자 노트 ---
def spoken_only(body):
    """발표자 노트에는 발표자가 말할 대사만 남긴다.
    [대괄호] 동작 줄과 ▶(영상 속 목소리) 줄은 대본.md 에만 둔다."""
    keep = []
    for line in body.split("\n"):
        t = line.strip()
        if t.startswith("▶") or (t.startswith("[") and t.endswith("]")):
            continue
        keep.append(line)
    return "\n".join(keep).strip()


def read_notes():
    notes = {}
    if not os.path.exists(SCRIPT_MD):
        return notes
    text = open(SCRIPT_MD, encoding="utf-8").read()
    for m in re.finditer(r"<!--note:(\d)-->\n(.*?)\n<!--/note-->", text, re.S):
        body = m.group(2).replace("**", "")
        notes[int(m.group(1))] = spoken_only(body)
    return notes


def main():
    frames = make_frames()
    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)
    prs.core_properties.title = "집중 회복 — 기말 발표"
    prs.core_properties.author = ""
    slides = [slide1(prs), slide2(prs, frames), slide3(prs), slide4(prs), slide5(prs)]
    notes = read_notes()
    for i, s in enumerate(slides, start=1):
        if i in notes:
            s.notes_slide.notes_text_frame.text = notes[i]
    prs.save(OUT)
    print("saved", OUT)
    embed_video(OUT)


def embed_video(pptx_path):
    """영상 파일이 있으면 장표 5의 링크용 모양을 지우고 영상을 pptx 안에 직접 넣는다(PowerPoint 가 필요).
    못 넣으면(영상·PowerPoint 없음, PowerPoint 가 그 파일을 열고 있음 등) 링크 모양을 그대로 둔다 → 같은 폴더 mp4 가 열린다."""
    if not os.path.exists(VIDEO_FILE):
        print("영상 파일이 없어 링크 모양만 둠:", VIDEO_FILE)
        return False
    if not shutil.which("powershell"):
        print("powershell 이 없어 영상을 pptx 안에 못 넣음 → 링크 모양만 둠")
        return False
    r = subprocess.run(
        ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", EMBED_PS1,
         "-Pptx", pptx_path, "-Video", VIDEO_FILE],
        capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode != 0:
        print("영상을 pptx 안에 못 넣음 → 링크 모양만 둠 (PowerPoint 에서 그 파일을 열어 두었으면 닫고 다시 돌린다)")
        print((r.stdout + r.stderr).strip()[-600:])
        return False
    print(r.stdout.strip())
    fullscreen_video(pptx_path)
    return True


def fullscreen_video(pptx_path):
    """영상이 슬라이드 쇼에서 전체 화면으로 재생되게 한다(PowerPoint 의 '전체 화면 재생' 표시: p:video fullScrn)."""
    tmp = pptx_path + ".tmp"
    patched = 0
    with zipfile.ZipFile(pptx_path) as zin, zipfile.ZipFile(tmp, "w") as zout:
        for info in zin.infolist():
            data = zin.read(info.filename)
            if re.fullmatch(r"ppt/slides/slide\d+\.xml", info.filename):
                x = data.decode("utf-8")
                if "<p:video>" in x:
                    x = x.replace("<p:video>", '<p:video fullScrn="1">')
                    patched += 1
                    data = x.encode("utf-8")
            zout.writestr(info, data, compress_type=info.compress_type)
    os.replace(tmp, pptx_path)
    print("전체 화면 재생 표시:", patched, "장")


if __name__ == "__main__":
    main()
