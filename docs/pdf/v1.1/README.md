# PRD v1.1 PDF 만드는 법

`docs/집중회복_PRD_v1.1.pdf` (12쪽)를 다시 만들 때 쓰는 순서이다. 양식은 MetaCheck PRD PDF(그림 많이 · 카드 · 칩 · 단어형 문장)를 따르고, 색은 앱 색(청록 · 오프화이트)이다.

## 그림 출처 3종 (PDF 표지에도 적어 둠)

| 종류 | 만드는 방법 | 파일 |
| --- | --- | --- |
| 웹 실행 캡처 | 실제 앱 코드를 크롬(웹)에서 실행해 직접 조작해 찍음 | `img/w*.png` |
| PC 그림 | 안드로이드 전용 화면(복귀 미션 · 권한 안내)을 위젯 테스트로 그림 | `img/m*.png` |
| 알림 모양 | HTML 로 그린 그림(캡처 아님) | `pages.cjs`의 `.noti` |

**실제 폰에서 찍은 화면은 하나도 없다.** 폰은 다른 컴퓨터에만 연결되어 있다. 폰 캡처가 생기면 `img/`의 파일을 바꾸고 `pages.cjs`의 캡션을 고친다.

## 숫자는 예시 기록

화면의 숫자(시간 · 횟수 · 이유 비중 등)는 `tool/capture_seed_test.dart`가 만든 **예시 기록**(세션 10개, 과목 4개, 질문 메모 3개)이다. 실제 사용자 기록이 아니다. PRD가 "예시 데이터는 쓰지 않는다"고 했으므로 PDF 캡션에 "예시 기록"을 붙였다. 웹 캡처는 시계를 2026-11-16 21:30 으로 앞당겨 찍었다(`capture-web.cjs`).

## 순서 (저장소 맨 위 폴더에서)

```bash
# 1) 웹 빌드
flutter build web --release

# 2) 예시 기록 JSON 만들기  → docs/pdf/v1.1/capture/seed.json
flutter test tool/capture_seed_test.dart

# 3) 웹 캡처  → docs/pdf/v1.1/img/w*.png  (Edge 사용, 장면 이름을 쉼표로 주면 그 장면만)
node docs/pdf/v1.1/capture/capture-web.cjs
node docs/pdf/v1.1/capture/capture-web.cjs flow,summary   # 일부만

# 4) 안드로이드 전용 화면 그림  → docs/pdf/v1.1/img/m*.png
flutter test tool/screenshots_nudge_test.dart

# 5) HTML 만들기 + 쪽마다 넘침 검사 (미리보기 PNG 는 docs/pdf/v1.1/prev/)
node docs/pdf/v1.1/build.cjs
node docs/pdf/v1.1/check.cjs          # 특정 쪽만: node docs/pdf/v1.1/check.cjs 3,10

# 6) PDF 로 내보내기 (Edge)
node tool/print-pdf.js docs/pdf/v1.1/prd.html docs/집중회복_PRD_v1.1.pdf
```

웹 캡처 장면: `flow`(w01~w07) · `summary`(w07b, w08) · `records`(w10~w12) · `stats`(w13~w15) · `settings`(w16) · `empty`(w17, w18) · `dark`(w20, w21).

## 파일

- `lib.cjs` — 공통 스타일(청록 색 · 카드 · 칩 · 흐름 · 표)과 도우미(`phone`, `crop`, `callout`, `tg`)
- `pages.cjs` — 12쪽의 글과 그림. **글은 단어형(명사형)으로 끝낸다**
- `build.cjs` — `prd.html` 생성 / `check.cjs` — 넘침 검사 / `fill.cjs` — 쪽마다 빈 비율 검사

## 주의

- `docs/PRD.md` 를 고치면 `pages.cjs` 도 같이 고친다(PDF 는 PRD 의 요약본이다).
- 시계를 앞당기고 이탈 신호를 흉내 내는 것은 **캡처할 때뿐**이다. 앱 코드는 바꾸지 않았다.
- 미션 화면 아래쪽 입력칸에 "이번에 할 일" 글자가 겹쳐 보이는 경우는 라벨 애니메이션 도중에 찍은 것이다. `screenshots_nudge_test.dart` 가 애니메이션이 끝난 뒤(600ms × 2) 찍는다.
- 진행 중 화면에서 "이번에 할 일" 입력칸이 비활성으로 보이며 라벨이 테두리에 걸쳐 보이는 것은 실제 앱 동작이다.
- `prev/`(미리보기 PNG)와 `pages.cjs.bak` 은 임시 파일이라 커밋하지 않는다.
