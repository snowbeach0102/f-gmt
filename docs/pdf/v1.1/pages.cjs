// 집중 회복 PRD v1.1 PDF — 12쪽의 글과 그림. 글은 단어형(명사형)으로 끝낸다.
// 숫자가 들어간 화면은 예시 기록으로 채운 화면이다(실제 사용자 기록 아님).
const { phone, crop, callout, tg, page, cover } = require('./lib.cjs');

const EX = '예시 기록'; // 화면 캡션에 붙이는 표시

// ───────── 1쪽 표지
cover(`
  <div style="padding:2mm 1mm 0">
    <div class="row" style="align-items:center;gap:9px">
      <div class="ctr" style="width:30px;height:30px;border-radius:9px;background:var(--brand);color:#fff;font-weight:800;font-size:16px">집</div>
      <b style="font-size:16px">집중 회복</b><span class="small">공부 중 이탈 측정 · 복귀 지원 · 안드로이드 앱</span>
    </div>
    <div style="margin-top:30px;font-size:12px;font-weight:800;color:var(--brand);letter-spacing:.5px">PRD · 제품 요구사항 · v1.1</div>
    <h1 style="font-size:44px;line-height:1.15;margin-top:4px;letter-spacing:-1.2px">집중 회복</h1>
    <p style="font-size:16px;margin-top:8px;color:var(--ink2)">이탈 감지 · 이유 기록 · 복귀 알림 · <b>3분 복귀 미션</b></p>
    <div class="row wrap" style="margin-top:12px;gap:6px">
      <span class="chip">2026.11.16 · v1.1</span>
      <span class="chip">앱프로그래밍기초 2026-2 · 개인 프로젝트</span>
      <span class="tg warn">교수님 피드백 대기</span>
      <span class="tg ok">폰 1대 확인 (일부)</span>
    </div>
  </div>

  <div class="row" style="justify-content:center;gap:14px;margin-top:20px">
    <div class="col" style="align-items:center">${phone('w01_timer_idle.png', '', 214)}
      <div style="margin-top:3px;text-align:center"><b style="font-size:13.5px"><span class="num b">1</span> 공부 시작</b><div class="small">목표 · 과목 · 이번에 할 일</div></div></div>
    <div class="col" style="align-items:center;margin-top:18px">${phone('w04_reason_sheet.png', '', 214)}
      <div style="margin-top:3px;text-align:center"><b style="font-size:13.5px"><span class="num a">2</span> 이탈 이유 선택</b><div class="small">복귀 직후 · 이유 시트</div></div></div>
    <div class="col" style="align-items:center">${crop('w13_stats_week.png', 0, 1680, 214, '')}
      <div style="margin-top:3px;text-align:center"><b style="font-size:13.5px"><span class="num r">3</span> 패턴 확인</b><div class="small">통계 · 오늘 · 7일 · 30일</div></div></div>
  </div>

  <div class="card soft" style="margin-top:auto">
    <div class="ct">이 문서</div>
    <div class="row" style="gap:14px">
      <div class="grow small" style="color:var(--ink2)"><b>① PRD v1.1 요약본</b><br>그림 중심 · 단어형 정리</div>
      <div class="grow small" style="color:var(--ink2)"><b>② 화면 출처 3종</b><br>웹 실행 캡처 · PC 그림 · 알림 그림</div>
      <div class="grow small" style="color:var(--ink2)"><b>③ 숫자 = ${EX}</b><br>실제 사용자 기록 아님</div>
      <div class="grow small" style="color:var(--ink2)"><b>④ 상태 구분</b><br>구현 · 미확인 · 미구현 · 한계</div>
    </div>
    <div class="row wrap" style="margin-top:8px;gap:7px;align-items:center;border-top:1px dashed var(--line);padding-top:7px">
      <b class="small" style="color:var(--ink)">읽는 법</b>
      <span class="tg ok">구현 · 폰 확인</span><span class="tg test">자동 테스트</span><span class="tg warn">미확인</span><span class="tg no">미구현</span><span class="tg bad">한계 · 기대와 다름</span>
    </div>
    <div class="small" style="margin-top:6px">웹 실행 캡처 = 실제 앱 코드를 크롬(웹)에서 실행해 직접 조작 · 시계는 2026-11-16 21:30 기준으로 앞당김 · 안드로이드 전용 화면(미션 · 권한 안내) = PC 렌더링 · 알림 모양 = 그림</div>
  </div>
`);

// ───────── 2쪽 문제와 사용자
page('1 · 사용자와 문제', `
  <h1>공부 시간은 보임 · 집중이 깨진 이유는 안 보임</h1>
  <div class="row" style="gap:12px;align-items:flex-start">
    <div class="col" style="flex:0 0 300px">
      ${crop('w12_detail.png', 110, 545, 300, `세션의 흐름 막대 · ${EX}`)}
      <div class="small center"><span class="dot" style="background:var(--brand)"></span>집중 · <span class="dot" style="background:var(--rest)"></span>휴식 · <span class="dot" style="background:var(--away)"></span>이탈</div>
      ${crop('w12_detail.png', 1950, 2490, 300, `이탈 기록 3건 · ${EX}`)}
    </div>
    <div class="col grow">
      <div class="card brand"><div class="ct">사용자</div>
        <ul class="l small" style="color:var(--ink2)"><li>대학생 · 안드로이드 · 숏폼으로 집중 끊김</li><li>상황 : 책상 위 폰 · 야간 자습 · 과제</li><li>첫 사용자 : 작성자 본인</li></ul></div>
      <div class="card away"><div class="ct">문제</div>
        <div class="small" style="color:var(--ink2)"><span class="num a">1</span> 언제 · 몇 번 · 왜 깨졌는지 모름<br><span class="num a" style="margin-top:3px">2</span> 원인 모름 → 습관 교정 어려움<br><span class="num a" style="margin-top:3px">3</span> 무의식적으로 계속 봄 → 복귀 지연</div></div>
      <div class="card"><div class="ct">이 앱이 남기는 것 <span class="chip">${EX}</span></div>
        <table class="t">
          <tr><th>궁금한 것</th><th>앱 기록</th><th class="c">예</th></tr>
          <tr><td>언제</td><td>이탈 시각</td><td class="c">18:48:00</td></tr>
          <tr><td>얼마나</td><td>이탈 시간</td><td class="c">2분 30초</td></tr>
          <tr><td>몇 번</td><td>확정 이탈 횟수</td><td class="c">3회</td></tr>
          <tr><td>왜</td><td>이탈 이유</td><td class="c">숏폼·SNS</td></tr>
          <tr><td>돌아온 뒤</td><td>복귀 후 평균 집중</td><td class="c">17분 35초</td></tr>
        </table></div>
    </div>
  </div>

  <h2 style="margin-top:2px">사실 · 가정 · 미정</h2>
  <div class="row" style="gap:9px;align-items:stretch">
    <div class="card brand grow"><div class="ct">사실 ${tg('ok', '직접 확인')}</div>
      <ul class="l small" style="color:var(--ink2)">
        <li>앱 생명주기로 이탈 시각 측정 · 폰 1대 + 자동 테스트</li>
        <li>30초 이탈 ≈ 스톱워치 일치 · 사용자 확인 · 정확한 초 기록 없음</li>
        <li>화면 꺼짐 신호 = 안드로이드 별도 · 앱이 멈추면 17초 늦게 도착</li>
        <li>본인 경험 · 날짜와 상황 <b>[ ] 미기입</b></li>
      </ul></div>
    <div class="card rest grow"><div class="ct">가정 ${tg('warn', '미확인')}</div>
      <ul class="l small" style="color:var(--ink2)">
        <li>다른 대학생도 같은 불편</li>
        <li>이탈을 보면 패턴 인지</li>
        <li>이유·시각 공개 → 이탈 · 복귀 시간 감소</li>
        <li>알림 · 미션 → 복귀 단축 · <b>연구 근거 미확인</b></li>
        <li>이유 선택 · 3분 미션 = 방해 아님</li>
        <li>타 제조사 · 절전 상태에서도 정상 동작</li>
        <li>기존 앱(Forest · Flip · Routinery) = 이유 분석 없음 · 설명 자료 기준</li>
      </ul></div>
    <div class="card soft grow"><div class="ct">미정 ${tg('no', '미결정')}</div>
      <ul class="l small" style="color:var(--ink2)">
        <li>최대 세션 길이 · 최대 휴식 시간</li>
        <li>이유 선택지 · 알림 문구 최종안</li>
        <li>미션 재표시 · 다른 미션 종류</li>
        <li>파일럿 모집 · 설치 방식 (APK · Play 내부 테스트)</li>
        <li>Play 배포 시 권한 · 서비스 심사 가능성</li>
      </ul>
      <div class="small" style="margin-top:5px;border-top:1px dashed var(--line);padding-top:4px">3시간 = 앱이 꺼진 뒤 이어 가는 한도 · 세션 길이 제한 아님</div></div>
  </div>

  <div class="callout gray"><b class="t">확인 질문 5개 · 친구 2~3명</b><span class="small" style="color:var(--ink2)">① 최근 폰 본 때 ② 끊김 알아챈 시점 ③ 집중 유지 확인법 ④ 이유 선택 느낌 ⑤ <b>3분 미션 느낌 (v1.1 추가)</b> · 결과 아직 없음</span></div>
  <div class="small muted">표기 : 사실 = 직접 확인 · 가정 = 아직 확인하지 않은 생각 · 미정 = 결정하지 않은 것</div>
`);

// ───────── 3쪽 핵심 가치
page('2 · 핵심 가치', `
  <h1>알고 · 돌아온다</h1>
  ${callout('', '핵심 가치', '앱 사용 후 → <b>집중이 언제 · 왜 깨지는지 인지</b> + <b>깨진 뒤 돌아오는 시간 단축</b>')}
  <div class="row" style="gap:10px;align-items:stretch">
    <div class="card grow"><div class="ct"><span class="num b">1</span> 이유 진단</div>
      ${crop('w13_stats_week.png', 1130, 2270, 204, `통계 · 이탈 이유 · ${EX}`, 40, 680)}
      <ul class="l small" style="margin-top:6px"><li>이유 구분 (숏폼 = 습관형 · 막힘 = 회피형)</li><li>이유 선택 · 이유 비중</li><li>제안 카드 · 규칙 기반</li></ul>
      <div style="margin-top:4px">${tg('ok', '구현')}</div></div>
    <div class="card grow"><div class="ct"><span class="num r">2</span> 회복 중심</div>
      ${crop('w08_summary.png', 270, 1370, 204, `종료 요약 · ${EX}`, 40, 680)}
      <ul class="l small" style="margin-top:6px"><li>이탈 길이 &lt; 복귀 속도</li><li>평균 이탈 시간 · 복귀 후 집중 구간</li><li>질문 알림 3 · 10분 · 3분 미션</li></ul>
      <div style="margin-top:4px">${tg('ok', '구현')}</div></div>
    <div class="card grow"><div class="ct"><span class="num a">3</span> 자기 실험</div>
      ${crop('w16_settings.png', 1030, 1960, 204, '설정 · 이탈 알림 강도', 40, 680)}
      <ul class="l small" style="margin-top:6px"><li>목표 시간 · 이번에 할 일 · 알림 강도 3단계</li><li>켠 날 vs 끈 날 비교 = 내년 본격 목표</li></ul>
      <div style="margin-top:4px">${tg('ok', '강도 변경 구현')} ${tg('no', '비교 화면 미구현')}</div></div>
  </div>
  <div class="row" style="gap:10px;align-items:stretch">
    <div class="card soft grow"><div class="ct">표현 원칙</div>
      <div class="small" style="color:var(--ink2);line-height:1.8">
        <span class="x">✕</span> 효과 입증 &nbsp;→&nbsp; <span class="okc">○</span> 관찰 · 비교<br>
        <span class="x">✕</span> 진단 표현 (주의력 결핍 등) &nbsp;→&nbsp; <span class="okc">○</span> 비난 없는 말투<br>
        <span class="okc">○</span> 알림 · 미션 문구 = 질문형 · 관찰형<br>
        <span class="okc">○</span> 미션 건너뛰기 = 벌점 · 점수 없음
      </div></div>
    <div class="card soft grow"><div class="ct">측정 범위</div>
      <div class="small" style="color:var(--ink2);line-height:1.8">
        <span class="okc">○</span> 공부 세션 중 이탈<br>
        <span class="x">✕</span> 폰 전체 사용량 · 앱 이름 읽기<br>
        <span class="okc">○</span> 쓰는 신호 = 앱 생명주기 + 화면 꺼짐 · 켜짐 · 잠금 해제
      </div></div>
  </div>
`);

// ───────── 4쪽 핵심 행동
page('3 · 핵심 행동', `
  <h1>한 번의 공부 — 시작에서 요약까지</h1>
  <div class="row" style="gap:7px;justify-content:space-between">
    ${phone('w02_goaltext.png', '', 132)}
    ${phone('w03_running.png', '', 132)}
    ${phone('w04_reason_sheet.png', '', 132)}
    ${phone('w06_break.png', '', 132)}
    ${crop('w08_summary.png', 160, 1840, 132, '')}
  </div>
  <div class="row" style="gap:7px">
    <div class="card brand grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num b">1</span> 시작</div><div class="small" style="color:var(--ink2)">이번에 할 일 한 줄 · 과목 · 목표 칩</div></div>
    <div class="card brand grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num b">2</span> 집중</div><div class="small" style="color:var(--ink2)">큰 타이머 · 진행 링 · 총 집중</div></div>
    <div class="card away grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num a">3</span> 이탈 · 복귀</div><div class="small" style="color:var(--ink2)">복귀 직후 이유 시트</div></div>
    <div class="card rest grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num r">4</span> 휴식</div><div class="small" style="color:var(--ink2)">이탈 없음 · 타이머 정지</div></div>
    <div class="card brand grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num b">5</span> 종료</div><div class="small" style="color:var(--ink2)">요약 · 제안 카드</div></div>
  </div>
  <div class="small muted center">웹 실행 캡처 · ${EX}</div>

  <h2>이탈이 길어지면</h2>
  <div class="flow">
    <div class="st g"><b>0분</b>앱 떠남<br>이탈 후보 시작</div><div class="ar">→</div>
    <div class="st b"><b>3분</b>질문 알림<br><span class="muted">알림+미션 = 앱 앞으로 + 미션</span></div><div class="ar">→</div>
    <div class="st b"><b>10분</b>알림 한 번 더<br><span class="muted">"아직 돌아오지 않았어요"</span></div><div class="ar">→</div>
    <div class="st a"><b>복귀</b>알림 사라짐<br>이유 시트</div>
  </div>

  <div class="card soft"><div class="ct">기록 한 건에 담기는 것 ${tg('ok', '구현')}</div>
    <div class="row wrap" style="gap:6px">
      <span class="chip">시작 · 종료 시각</span><span class="chip">목표 시간</span><span class="chip">이번에 할 일</span><span class="chip">과목 (시작 시점 값 고정)</span>
      <span class="chip" style="background:var(--awayBg);color:var(--away)">이탈 목록 = 떠난 시각 · 돌아온 시각 · 이유 · 미션 여부</span><span class="chip" style="background:var(--restBg);color:var(--rest)">휴식 구간</span>
    </div></div>

  <div class="row" style="gap:10px;align-items:stretch">
    <div class="card grow"><div class="ct">이번에 할 일 ${tg('ok', '구현')}</div>
      <ul class="l small"><li>시작 전 한 줄 입력 · 비워도 시작</li><li>기록에 저장 · 시작 시점 값 고정</li><li>복귀 미션에서 따라 쓰는 문장</li></ul></div>
    <div class="card grow"><div class="ct">목표 · 포모도로 ${tg('ok', '구현')}</div>
      <ul class="l small"><li>목표 칩 20 · 25 · 40 · 60분 · 직접 입력</li><li>집중이 차면 자동 휴식 → 휴식이 차면 자동 집중</li><li>수동 휴식 = 최대 시간 넘으면 자동 종료</li></ul></div>
    <div class="card grow"><div class="ct">시간 계산 ${tg('test', '자동 테스트')}</div>
      <ul class="l small"><li>틱 세기 X · 현재 − 시작</li><li>집중 시간 = 경과 − 휴식</li><li>화면 밖에서도 시계 정확</li></ul></div>
  </div>
`);

// ───────── 5쪽 이탈 판정 규칙
page('4 · 이탈 판정 규칙', `
  <h1>무엇이 이탈이고 · 무엇이 아닌가</h1>
  <div class="flow">
    <div class="st g"><b>앱 떠남</b>홈 버튼 등</div><div class="ar">→</div>
    <div class="st a"><b>이탈 후보</b>시각 기록 시작</div><div class="ar">→</div>
    <div class="st b"><b>복귀</b>후보 닫힘</div><div class="ar">→</div>
    <div class="st b"><b>이유 선택</b>시트 한 번</div><div class="ar">→</div>
    <div class="st r"><b>분류</b>확정 · 제외 · 미확정</div>
  </div>
  <div class="row" style="gap:12px;align-items:flex-start">
    <div class="col" style="flex:0 0 232px">
      ${crop('w05b_log_list.png', 1530, 1960, 232, `이탈 기록 · 집계 · ${EX}`)}
      ${crop('w04_reason_sheet.png', 690, 1560, 232, '이유 선택 시트')}
    </div>
    <div class="col grow">
      <div class="card away"><div class="ct">확정 이탈 ${tg('bad', '횟수 · 평균에 포함')}</div>
        <div class="row wrap" style="gap:5px"><span class="pill fix">숏폼·SNS</span><span class="pill fix">메신저·알림 확인</span><span class="pill fix">막혀서 딴짓</span><span class="pill fix">기타 딴짓</span></div></div>
      <div class="card soft"><div class="ct">제외 ${tg('no', '따로 집계')}</div>
        <div class="row wrap" style="gap:5px"><span class="pill exc">공부 관련 앱 사용</span><span class="pill exc">화면 꺼짐·전화</span></div></div>
      <div class="card rest"><div class="ct">미확정 ${tg('warn', '미선택')}</div>
        <div class="small" style="color:var(--ink2)">시트 닫음 = 미선택 · 기록 탭에서 나중에 변경</div></div>
      <div class="card"><div class="ct">집계 규칙</div>
        <ul class="l small"><li>횟수 · 평균 = 확정만</li><li>집중 구간 = 확정 이탈로만 끊김</li><li>집중 시간 = 경과 − 휴식</li><li>시트 열린 중 재이탈 → 새 이탈은 미선택 (C14)</li></ul></div>
    </div>
  </div>

  <h2>이탈이 아닌 경우</h2>
  <table class="t">
    <tr><th>상황</th><th>결과</th><th class="c">완료 기준</th><th class="c">폰 확인</th></tr>
    <tr><td>알림창만 잠깐 내렸다 올림</td><td>이탈 아님</td><td class="c">C5</td><td class="c">${tg('ok', '통과')}</td></tr>
    <tr><td>휴식 중 나갔다 옴</td><td>이탈 아님 · 이유 시트 없음</td><td class="c">C8</td><td class="c">${tg('ok', '통과')}</td></tr>
    <tr><td>앱을 보다가 화면 끔</td><td>이탈 아님</td><td class="c">C15 ①</td><td class="c">${tg('ok', '통과')}</td></tr>
    <tr><td>홈 버튼 후 화면 끔</td><td>꺼진 시각까지만 이탈</td><td class="c">C15 ②</td><td class="c">${tg('ok', '통과')}</td></tr>
    <tr><td>화면 끄고 잠금 해제 후 다른 앱 사용</td><td>이탈로 못 잡음</td><td class="c">C15 ③</td><td class="c">${tg('bad', '한계')}</td></tr>
  </table>
  <div class="card away"><div class="ct">한계 · 화면 꺼짐 ③ ${tg('bad', '기대와 다름')}</div>
    <div class="flow">
      <div class="st g"><b>화면 꺼짐</b>앱 프로세스 멈춤</div><div class="ar">→</div>
      <div class="st g"><b>잠금 해제</b>폰 전체 신호 00:04:53</div><div class="ar">→</div>
      <div class="st a"><b class="x">앱 수신 00:05:10</b>17초 지연 · 다른 앱 구간 못 잡음</div>
    </div>
    <div class="small" style="margin-top:5px;color:var(--ink2)">원인 = 앱 멈춤 · 해결 방향 = 공부 중 포그라운드 서비스 · 서비스 켠 상태 재확인 ${tg('warn', '미확인')}</div></div>
`);

// ───────── 6쪽 종료 요약
page('5 · 종료 요약', `
  <h1>돌아오는 속도 먼저 · 숫자는 그다음</h1>
  <div class="row" style="gap:14px;align-items:flex-start">
    <div class="col" style="flex:0 0 306px">${crop('w08_summary.png', 150, 1850, 306, `종료 요약 · ${EX}`, 40, 680)}</div>
    <div class="col grow" style="gap:8px;justify-content:space-between">
      <div class="card brand"><div class="ct"><span class="num b">1</span> 첫 문장</div><div class="small" style="color:var(--ink2)">회복 중심 · "평균 N 만에 돌아왔어요" · 비난 없음</div></div>
      <div class="card"><div class="ct"><span class="num b">2</span> 시간</div><div class="small" style="color:var(--ink2)">총 시간 · 휴식 · 목표 달성</div></div>
      <div class="card"><div class="ct"><span class="num b">3</span> 이탈</div><div class="small" style="color:var(--ink2)">확정 이탈 횟수 · 평균 이탈 시간</div></div>
      <div class="card"><div class="ct"><span class="num b">4</span> 집중 구간</div>
        <ul class="l small"><li>가장 긴 집중 구간</li><li>복귀 후 평균 집중 구간</li><li>마지막 복귀 후 집중</li></ul>
        <div class="small muted" style="margin-top:3px">종료로 끊긴 마지막 구간 = 복귀 후 평균에서 제외</div></div>
      <div class="card"><div class="ct"><span class="num b">5</span> 이탈 이유 비중</div><div class="small" style="color:var(--ink2)">이유별 횟수 · 퍼센트 · 막대</div></div>
      <div class="card rest"><div class="ct"><span class="num r">6</span> 제안 카드 ${tg('no', 'AI 아님 · 규칙 기반')}</div>
        <ul class="l small" style="color:var(--ink2)">
          <li>숏폼·SNS → 폰을 손 닿지 않는 곳에</li>
          <li>메신저·알림 → 시작 전 알림 끄기</li>
          <li>막혀서 딴짓 → 질문 메모 후 다음 문제</li>
          <li>기타 → 사유 더 구체적으로</li>
          <li>이탈 0회 → 칭찬 · 복귀 느림 → 휴식 버튼 안내</li>
        </ul>
        <div class="small muted" style="margin-top:3px">"이번 세션 기록만 본 참고용 제안"</div></div>
      <div class="card soft"><div class="ct">완료 기준 C10</div>
        <div>${tg('test', '자동 테스트')} ${tg('ok', '폰 일부 통과')}</div>
        <div class="small muted" style="margin-top:3px">확정 이탈 횟수 = 목록과 일치 · 평균 · 구간 숫자 대조는 미확인</div></div>
    </div>
  </div>
`);

// ───────── 7쪽 확장 ① 기록 · 통계
page('6 · 확장 ① 기록 · 통계', `
  <h1>쌓고 · 돌아보기 — 하단 탭 3개</h1>
  <div class="row" style="gap:8px;justify-content:space-between">
    ${crop('w10_records.png', 0, 1760, 166, '')}
    ${crop('w11_memos.png', 0, 1760, 166, '')}
    ${crop('w12_detail.png', 0, 1760, 166, '')}
    ${crop('w13_stats_week.png', 0, 1760, 166, '')}
  </div>
  <div class="row" style="gap:8px">
    <div class="card brand grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num b">1</span> 공부 기록</div><div class="small" style="color:var(--ink2)">날짜별 (새벽 4시 기준) · 하루 합계 · 과목 · 목표 달성 · 확정 이탈</div></div>
    <div class="card rest grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num r">2</span> 질문 메모</div><div class="small" style="color:var(--ink2)">공부 중에만 작성 · 해결 체크 · 삭제(확인 후)</div></div>
    <div class="card grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num b">3</span> 기록 상세</div><div class="small" style="color:var(--ink2)">흐름 막대 · 요약 · 이유·과목 변경 · 삭제</div></div>
    <div class="card brand grow" style="padding:7px 8px"><div class="ct" style="font-size:11.5px"><span class="num b">4</span> 통계</div><div class="small" style="color:var(--ink2)">오늘 · 7일 · 30일 · 하루별 막대 · 이유 비중</div></div>
  </div>
  <div class="small muted center">웹 실행 캡처 · ${EX}</div>

  <div class="row" style="gap:12px;align-items:flex-start">
    <div class="row" style="gap:8px;flex:0 0 auto">
      ${crop('w14_stats_month.png', 0, 1400, 118, '최근 30일')}
      ${crop('w15_stats_today.png', 0, 1400, 118, '오늘')}
    </div>
    <div class="col grow">
      <div class="card"><div class="ct">통계 구성</div>
        <ul class="l small"><li>총 집중 시간 · 앞 기간과 비교</li><li>하루별 집중 시간 막대</li><li>이탈 이유 비중 · 이탈 잦은 시간대</li><li>과목별 집중 시간</li><li>복귀 미션 비교 (미션이 뜬 이탈이 있을 때만)</li></ul></div>
      <div class="card rest"><div class="ct">"이렇게 보였어요" 문장</div>
        <ul class="l small"><li>확정 이탈 3번 미만 → 문장 없음</li><li>원인 단정 X · 관찰만 (가장 많았던 이유 · 시간대)</li></ul></div>
      <div class="card soft"><div class="ct">상태</div>
        <div>${tg('ok', '구현')} ${tg('test', '자동 테스트')}</div>
        <div class="small muted" style="margin-top:3px">폰 확인 = 종료 세션이 기록 탭에 남는 것까지 · 통계 · 메모 · 상세 화면은 폰 확인 기록 없음 ${tg('warn', '미확인')}</div></div>
    </div>
  </div>
`);

// ───────── 8쪽 확장 ② 설정 · 모양 · 복구
page('7 · 확장 ② 설정 · 모양 · 복구', `
  <h1>내게 맞게 바꾸고 · 꺼져도 이어 가기</h1>
  <div class="row" style="gap:8px;justify-content:space-between">
    ${crop('w16_settings.png', 0, 1760, 166, '설정')}
    ${crop('w20_dark_timer.png', 0, 1680, 166, '다크 · 타이머')}
    ${crop('w21_dark_stats.png', 0, 1760, 166, '다크 · 통계')}
    ${crop('w17_records_empty.png', 0, 1600, 166, '빈 상태 · 기록')}
  </div>
  <div class="small muted center">웹 실행 캡처 · ${EX} · 다크 = 폰 설정 따라감</div>
  <div class="row" style="gap:10px;align-items:stretch">
    <div class="card grow"><div class="ct">설정 항목 7개 ${tg('ok', '구현')}</div>
      <ul class="l small"><li>기본 목표 시간</li><li>포모도로 (집중 · 휴식 분)</li><li>휴식 최대 시간</li><li>이탈 알림 (끄기 · 알림만 · 알림+미션)</li><li>화면 모양 (폰 설정 · 밝게 · 어둡게)</li><li>과목 (추가 · 이름 · 삭제)</li><li>기록 모두 지우기</li></ul></div>
    <div class="card grow"><div class="ct">저장 · 데이터</div>
      <ul class="l small"><li>저장 위치 = 폰 안 (shared_preferences)</li><li>서버 전송 없음</li><li>앱 삭제 → 기록도 삭제</li><li>읽을 수 없는 항목 = 건너뜀 · 앱 멈춤 없음</li><li>v1.0 = 저장 없음 → v1.1 = 저장</li></ul></div>
  </div>

  <h2>진행 중 세션 복구 · C13</h2>
  <div class="flow">
    <div class="st g"><b>공부 · 이탈 중</b>앱 종료</div><div class="ar">→</div>
    <div class="st g"><b>재실행</b>저장된 세션 확인</div><div class="ar">→</div>
    <div class="st b"><b>3시간 이내</b>세션 이어 감<br>꺼진 시간 = 이탈 · 이유 시트</div>
  </div>
  <div class="flow" style="margin-top:-2px">
    <div class="st r" style="flex:1"><b>휴식 중 종료</b>이탈 없이 휴식 이어 감</div><div class="ar"></div>
    <div class="st a" style="flex:1"><b>3시간 초과</b>마지막 저장 시각에 종료한 기록으로 저장 · 돌아오지 못한 이탈은 버림</div>
  </div>
  <div class="row wrap" style="gap:6px">${tg('ok', '폰 통과 · 이탈 중 앱 종료 후 이어짐')}${tg('warn', '이탈 시간이 꺼진 시간과 맞는지 기록 없음')}${tg('test', '3시간 초과 · 휴식 중 종료 = 자동 테스트만')}</div>
  <div class="card soft"><div class="ct">끝난 세션 저장 · C12</div>
    <div class="small" style="color:var(--ink2)">종료 순간 기록으로 저장 · 목표 · 과목 = 시작 시점 값 고정 · 종료 후 사유 수정 → 기록 갱신 · 기록 탭에서 지운 세션 = 되살리지 않음 · ${tg('ok', '폰 통과')}</div></div>
`);

// ───────── 9쪽 복귀 장치
page('8 · 복귀 장치', `
  <h1>알림 · 3분 미션 — 돌아오는 것을 돕기</h1>
  <div class="card soft">
    <div class="ct">이탈 시간 흐름 (알림+미션 모드)</div>
    <div class="flow">
      <div class="st g"><b>0분</b>앱 떠남</div><div class="ar">→</div>
      <div class="st b"><b>3분</b>앱이 앞으로<br>미션 화면 · 3분 알림 대신</div><div class="ar">→</div>
      <div class="st r"><b>10분</b>알림 · "아직 돌아오지 않았어요"</div><div class="ar">→</div>
      <div class="st a"><b>마친 순간</b>이탈 종료 · 이유 시트</div>
    </div>
    <div class="small" style="margin-top:5px;color:var(--ink2)">알림만 모드 = 3분에 질문 알림 · 10분에 알림 · 끄기 = 알림 없음 · 이탈은 한 번에 알림 최대 2번</div>
  </div>

  <h3>알림 · 안드로이드 알림창 (그림 · 캡처 아님)</h3>
  <div class="row" style="gap:8px;align-items:stretch">
    <div class="noti grow"><div class="nh"><i>집</i>집중 회복 · 공부 시작 때부터</div><b class="nt">공부 중</b>공부 시간을 재고 있어요 · 상시 알림 (포그라운드 서비스)</div>
    <div class="noti grow"><div class="nh"><i>집</i>집중 회복 · 이탈 3분</div><b class="nt">지금 하는 게 계획에 있던 건가요?</b>이차함수 꼭짓점 문제 5개 풀기</div>
    <div class="noti grow"><div class="nh"><i>집</i>집중 회복 · 이탈 10분</div><b class="nt">아직 돌아오지 않았어요</b>이차함수 꼭짓점 문제 5개 풀기</div>
  </div>
  <div class="small muted">알림을 눌러 돌아오면 알림 사라짐 · 이유 시트 · 문구 = 질문형 · 최종안 미정</div>

  <h3>미션 화면 · PC 그림 (안드로이드 전용 화면)</h3>
  <div class="row" style="gap:10px;justify-content:space-between">
    ${crop('m1_mission_start.png', 0, 920, 212, '<span class="num b">1</span> 시작 · 이번에 할 일 표시')}
    ${crop('m3_mission_done.png', 0, 920, 212, '<span class="num b">2</span> 따라 쓰기 완료 · 버튼 켜짐')}
    ${crop('m4_mission_skip.png', 0, 920, 212, '<span class="num r">3</span> 10초 뒤 건너뛰기 나타남')}
  </div>

  <table class="t">
    <tr><th>상황</th><th>결과</th></tr>
    <tr><td>이번에 할 일 없음 · '다른 앱 위에 표시' 권한 없음</td><td>미션 없이 <b>알림만</b></td></tr>
    <tr><td>따라 씀 (띄어쓰기 · 대소문자 무시)</td><td>그 순간 이탈 종료 · 미션 함 기록 (<code>missionDone</code>) · 이유 시트</td></tr>
    <tr><td>건너뜀 (10초 뒤 버튼)</td><td>그 순간 이탈 종료 · 미션 안 함 · <b>벌점 없음</b></td></tr>
    <tr><td>미션 대기 중 앱이 앞으로 옴 · 뒤로 가기</td><td>이탈 종료 안 함 · 화면 안 닫힘</td></tr>
    <tr><td>미션 중 화면 꺼짐</td><td>미션 대기 해제 · 꺼진 시각에 이탈 종료</td></tr>
    <tr><td>알림 권한 거절</td><td>나머지 기능 동작 · 권한은 처음 공부 시작 때 한 번 요청</td></tr>
  </table>
  <div class="row wrap" style="gap:6px">${tg('ok', '폰 통과 · 3분쯤 앱이 저절로 앞으로 옴 (Android 17)')}${tg('ok', '폰 통과 · 알림 · 권한 창 · 알림 눌러 복귀')}${tg('warn', '알림 도착 시각 지연 · 미측정')}${tg('test', '권한 없음 · 목표 빔 · 거절 = 자동 테스트만')}${tg('warn', '타 제조사 폰 미확인')}</div>
`);


// ───────── 10쪽 미션과 앱 차단의 선
page('9 · 미션과 앱 차단의 선', `
  <h1>복귀 미션 ≠ 앱 차단</h1>
  ${callout('warn', '선 긋기', 'v1.0 = 앱 차단 하지 않음 · v1.1 3분 복귀 미션 = <b>차단 아님</b> · 이 앱을 앞으로 가져올 뿐 · 점수 · 벌점 없음 · <b>기본 꺼짐</b>')}
  <div class="row" style="gap:10px;align-items:stretch">
    <div class="card brand grow"><div class="ct"><span class="okc" style="font-size:15px">○</span> 하는 것</div>
      <ul class="l small" style="color:var(--ink2);line-height:1.7">
        <li><b>이 앱을 앞으로</b> 가져와 전체 화면으로 이번에 할 일 따라 쓰기</li>
        <li>필요한 권한 = '다른 앱 위에 표시' · 알림 · 공부 중 상시 알림용 포그라운드 서비스</li>
        <li>닫는 법 = 따라 쓰기 또는 <b>10초 뒤 건너뛰기</b> (뒤로 가기 X)</li>
        <li>켜는 법 = 설정에서 "알림+미션" 선택 + 권한 허용</li>
      </ul></div>
    <div class="card away grow"><div class="ct"><span class="x" style="font-size:15px">✕</span> 하지 않는 것</div>
      <ul class="l small" style="color:var(--ink2);line-height:1.7">
        <li>다른 앱 <b>실행 막기 · 끄기</b></li>
        <li>어떤 앱을 쓰는지 읽기 (UsageStats · 접근성)</li>
        <li>점수 · 벌점 · 랭킹 · 보상 (건너뛰면 "미션 안 함"만 남음)</li>
        <li>목표가 비었거나 권한 없을 때 미션 강행 (→ 알림만)</li>
      </ul></div>
  </div>

  <div class="row" style="gap:12px;align-items:flex-start">
    <div class="row" style="gap:10px;flex:0 0 auto">
      ${crop('m6_permission_dialog.png', 1130, 1830, 236, '<span class="num b">1</span> 권한 안내 대화창<br>PC 그림')}
      ${crop('m7_settings_mission_on.png', 1284, 1839, 236, '<span class="num b">2</span> 설정 · 알림+미션<br>PC 그림')}
    </div>
    <div class="col grow">
      <div class="card rest"><div class="ct">선을 넘는 기능 = 먼저 PRD 수정</div>
        <ul class="l small"><li>다른 앱 위에 직접 덮기</li><li>앱 실행 막기</li><li>사용 기록 읽기</li></ul></div>
      <div class="card soft"><div class="ct">미확인</div>
        <ul class="l small"><li>Play 배포 시 오버레이 · 포그라운드 서비스 심사 ${tg('warn', '받아 본 적 없음')}</li><li>"이 선이 적절한가" = 친구 질문 5번으로 확인 예정</li></ul></div>
      <div class="card"><div class="ct">미션 · 알림 기본값</div>
        <ul class="l small"><li>기본 강도 = 알림만 · 미션은 사용자가 직접 켬</li><li>권한 안내 = 설정에서 미션을 켤 때</li></ul></div>
    </div>
  </div>

  <div class="card"><div class="ct">권한 4개 ${tg('ok', '매니페스트 기준')}</div>
    <table class="t">
      <tr><th>권한</th><th>쓰임</th><th>필요한 기능</th></tr>
      <tr><td><code>SYSTEM_ALERT_WINDOW</code></td><td>다른 앱 위에 표시</td><td>3분 복귀 미션 (앱을 앞으로)</td></tr>
      <tr><td><code>POST_NOTIFICATIONS</code></td><td>알림</td><td>3분 · 10분 질문 알림</td></tr>
      <tr><td><code>FOREGROUND_SERVICE</code></td><td>공부 중 상시 알림</td><td>앱 멈춤 방지 · 화면 신호와 알림 타이머가 제때 오도록</td></tr>
      <tr><td><code>FOREGROUND_SERVICE_SPECIAL_USE</code></td><td>상시 알림 종류 선언</td><td>공부 중 서비스</td></tr>
    </table></div>
  ${callout('', '효과 확인 방법', '알림 · 미션 <b>켠 날 vs 끈 날</b> 비교 → 평균 이탈 시간 · 복귀 후 집중 구간 · 말투 = <b>관찰 · 비교</b> · 효과 입증 X · 연구 근거 미확인 · 본격 비교 = 내년 목표 · 저장 = <code>missionDone</code> · <code>missionShown</code> · 비교 = 통계 탭 "복귀 미션" 카드 (3분 이상 확정 이탈끼리 · 마침 / 건너뜀 / 없음) · 폰 = 카드 표시 · 마침 증가 확인 (숫자 대조 · 건너뜀 미확인)')}
`);

// ───────── 11쪽 완료 기준
const C = (n, act, state, how, note = '') => `<div class="card" style="padding:9px 11px"><div class="row" style="align-items:center;gap:6px;margin-bottom:2px"><span class="num ${state === 'ok' ? 'b' : state === 'part' ? 'r' : 'a'}" style="width:auto;min-width:18px;padding:0 5px;border-radius:99px">C${n}</span>${state === 'ok' ? tg('ok', '폰 통과') : state === 'part' ? tg('warn', '폰 일부') : tg('bad', '폰 미확인')}</div><div class="small" style="color:var(--ink);font-weight:700;line-height:1.4;font-size:12.2px">${act}</div><div class="small" style="font-size:10.4px;line-height:1.3;margin-top:3px;color:var(--brandInk)"><b>확인 방법</b> · ${how}</div>${note ? `<div class="small muted" style="font-size:10.4px;line-height:1.3;margin-top:2px">${note}</div>` : ''}</div>`;
page('10 · 완료 기준', `
  <h1>완료 기준 C1 ~ C17 — 폰 확인 현황</h1>
  <div class="card soft">
    <div class="ct">17개 중</div>
    <div style="display:flex;height:22px;border-radius:11px;overflow:hidden;font-size:11px;font-weight:800;color:#fff;line-height:22px;text-align:center">
      <div style="flex:7;background:var(--brand)">통과 7</div><div style="flex:5;background:var(--rest)">일부 통과 5</div><div style="flex:5;background:var(--away)">미확인 5</div>
    </div>
    <div class="small" style="margin-top:5px;color:var(--ink2)">폰 1대 · Samsung SM-S938N · Android 17 · 확인기록.md 8장 기준 · 자동 테스트는 전부 별도로 있음</div>
  </div>
  <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:9px">
    ${C(1, '앱 열기 → 00:00:00 · 시작 전', 'no', '실행해서 확인', '실행 확인만')}
    ${C(2, '공부 시작 → 집중 중 · 중복 세션 없음', 'no', '자동 테스트 · 실기기')}
    ${C(3, '홈 버튼 30초 이탈 → 약 30초 기록', 'ok', '실기기 · 스톱워치 비교', '일치 · 정확한 초 기록 없음')}
    ${C(4, '이유 시트 닫기 → 미선택 · 미확정 집계', 'ok', '자동 테스트 · 실기기')}
    ${C(5, '알림창만 내렸다 올림 → 이탈 아님', 'ok', '실기기')}
    ${C(6, '공부 앱 · 화면 꺼짐 이유 → 확정 횟수에서 제외', 'no', '자동 테스트')}
    ${C(7, '목표 20분 → 링 · 달성 안내 한 번', 'ok', '자동 테스트 · 실기기')}
    ${C(8, '휴식 중 나갔다 옴 → 이탈 없음', 'ok', '자동 테스트 · 실기기')}
    ${C(9, '기록 이유 변경 · 삭제(확인 후)', 'no', '자동 테스트')}
    ${C(10, '종료 → 요약 · 제안 카드', 'part', '자동 테스트 · 숫자는 실기기 로그 대조', '횟수 일치 · 평균 · 구간 대조 안 함')}
    ${C(11, '작은 화면 360×640 → 넘침 없음', 'no', '자동 테스트 (화면 크기 지정)')}
    ${C(12, '종료 후 앱 재시작 → 기록 남음', 'ok', '자동 테스트 · 실기기', 'v1.1')}
    ${C(13, '공부 중 앱 종료 → 세션 이어 감 · 3시간 규칙', 'part', '자동 테스트 · 실기기', '3시간 · 휴식 중 종료 = 자동 테스트만 · v1.1')}
    ${C(14, '시트 열린 사이 재이탈 → 시트 1번 · 새 이탈 미선택', 'ok', '자동 테스트 · 실기기', 'v1.1')}
    ${C(15, '화면 끔 → 이탈 제외 · 꺼진 시각까지', 'part', '자동 테스트 · 실기기', '③ 잠금 해제 후 다른 앱 = 한계 · v1.1')}
    ${C(16, '3분 · 10분 질문 알림 · 상시 알림', 'part', '자동 테스트 · 실기기', '도착 시각 미측정 · 권한 거절 = 자동 테스트만 · v1.1')}
    ${C(17, '알림+미션 → 3분에 앱이 앞으로 · 따라 쓰기', 'part', '자동 테스트 · 실기기', '권한 없음 · 목표 빔 = 자동 테스트만 · v1.1')}
    <div class="card soft" style="padding:9px 11px"><div class="ct" style="font-size:12.2px">표시 뜻</div>
      <div class="small" style="line-height:1.7;color:var(--ink2)">${tg('ok', '폰 통과')} 폰에서 직접 확인<br>${tg('warn', '폰 일부')} 일부만 확인 · 나머지 별도<br>${tg('bad', '폰 미확인')} 폰에서 안 함<br><span class="muted" style="font-size:10.4px">v1.1 = 이번 판에서 추가한 기준</span></div></div>
  </div>
  <div class="row" style="gap:10px;align-items:stretch">
    <div class="card away grow"><div class="ct">폰 미확인 5개</div><div class="small" style="color:var(--ink2)">C1 · C2 · C6 · C9 · C11 · 폰은 다른 컴퓨터에만 연결 · 폰 확인 필요</div></div>
    <div class="card rest grow"><div class="ct">확인하지 않은 환경</div><div class="small" style="color:var(--ink2)">타 제조사 폰 · 배터리 최적화 강한 상태 · 알림 도착 시각 · 권한 거절 · 3시간 초과 자동 종료 · 휴식 중 앱 종료</div></div>
  </div>
`);

// ───────── 12쪽 남은 일
page('11 · 남은 일 · 로드맵', `
  <h1>남은 일 — 서버 · AI · 사람 확인</h1>
  <div class="card soft"><div class="ct">앱 전체 목표 · 내년 1학기 말</div>
    <div class="flow">
      <div class="st b"><b>Flutter 앱</b>이탈 기록 · 저장 · 통계<br>${tg('ok', '구현')}</div><div class="ar">→</div>
      <div class="st g"><b>Spring Boot</b>AWS EC2<br>${tg('no', '미구현 · 12주차~')}</div><div class="ar">→</div>
      <div class="st g"><b>RDS</b>저장 · 통계 계산 · Seed<br>${tg('no', '미구현')}</div><div class="ar">→</div>
      <div class="st g"><b>AI (Bedrock)</b>결과를 쉬운 말로 설명<br>${tg('no', '마지막 · 내년')}</div>
    </div>
    <div class="small" style="margin-top:5px;color:var(--ink2)">지금의 제안 카드 · 관찰 문장 = 규칙 기반 · AI 아님 · 서버 쪽 AC 4~6, 8 = 구현 전</div></div>

  <h2>15주차 발표 MVP</h2>
  <table class="t">
    <tr><th class="c">분류</th><th>기능</th><th class="c">상태</th></tr>
    <tr><td class="c">Must</td><td>절대 시각 타이머 · 이탈 후보 감지 · 사유로 확정 · 로컬 저장 · 복원</td><td class="c">${tg('ok', '구현')}</td></tr>
    <tr><td class="c">Must</td><td>Spring Boot API · RDS 저장·조회 · 고정 데모 사용자 ID</td><td class="c">${tg('no', '미구현')}</td></tr>
    <tr><td class="c">Should</td><td>종료 요약 · 목표 링 · 휴식 모드 · 복귀 후 집중 구간 · 제안 카드</td><td class="c">${tg('ok', '구현')}</td></tr>
    <tr><td class="c">Should</td><td>서버 계산 통계 화면 · Seed 가상 데이터</td><td class="c">${tg('no', '미구현')}</td></tr>
    <tr><td class="c">Could</td><td>네트워크 폴백 모드</td><td class="c">${tg('no', '미구현')}</td></tr>
    <tr><td class="c">확장</td><td>탭 · 기록 · 통계 · 과목 · 메모 · 포모도로 · 설정 · 세션 복구 · 화면 꺼짐 제외 · 이번에 할 일 · 알림 · 3분 미션</td><td class="c">${tg('ok', '구현')}</td></tr>
    <tr><td class="c">확장</td><td>통계 "미션 한 이탈 vs 안 한 이탈" 비교 (3분 이상 확정 이탈끼리 · 세 묶음)</td><td class="c">${tg('ok', '구현')} ${tg('warn', '폰 일부 확인')}</td></tr>
    <tr><td class="c">제외</td><td>AI 코칭 · 맞춤 주기 · 로그인 (내년 이후) · UsageStats · 점수 · 랭킹 · 보상 · 앱 차단 (하지 않음)</td><td class="c">${tg('no', '제외')}</td></tr>
  </table>
  <div class="small muted">시간 부족 시 축소 순서 = 폴백 → Seed → 통계 화면</div>

  <div class="row" style="gap:10px;align-items:stretch">
    <div class="card grow"><div class="ct">다음 후보</div>
      <ul class="l small"><li>미션 비교 카드 = 건너뜀 · 숫자 대조 · 관찰 문장 확인</li><li>폰 미확인 5개 (C1 · C2 · C6 · C9 · C11)</li><li>화면 꺼짐 ③ 재확인 (서비스 켠 상태)</li><li>알림 문구 확정 · 미션 재표시 여부</li><li>PR · 합치는 순서</li></ul></div>
    <div class="card grow"><div class="ct">사람에게 확인받기 ${tg('warn', '전부 미완')}</div>
      <ul class="l small"><li>친구 2~3명 · 확인 질문 5개</li><li>첫 화면 보여 주고 질문 4개</li><li>교수님 피드백 대기</li><li>본인 경험 날짜 · 상황 [ ] 직접 기입</li><li>기존 앱 직접 열어 비교</li></ul></div>
  </div>

  ${callout('warn', '결정 시한', '파일럿 모집 방법 · 설치 방식 (APK · Play 내부 테스트) = <b>내년 3월 전</b> 결정 · 지금은 미정')}
  <h2>변경 이력</h2>
  <table class="t" style="font-size:10.4px">
    <tr><td class="c"><b>v0.5</b></td><td class="c">2026-11-02</td><td>9주차 주제 정리 초안 · AC 1~8</td></tr>
    <tr><td class="c"><b>v1.0</b></td><td class="c">2026-11-09</td><td>사실·가정·미정 분리 · 첫 화면 완료 기준 C1~C11 · 휴식 · 복귀 후 집중 구간 · 제안 카드</td></tr>
    <tr><td class="c"><b>v1.1</b></td><td class="c">2026-11-16</td><td>탭 · 저장 · 통계 · 세션 복구 · 화면 꺼짐 · 알림 · 3분 미션 · 앱 차단 선 · C12~C17 · 폰 확인 현황 · 통계 미션 비교</td></tr>
  </table>
  <div class="small muted">피드백 반영 기록 = 교수님 · 친구 피드백 아직 없음</div>
`);
