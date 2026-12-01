package com.fgmt.server;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 서버가 다루는 공부 한 번의 기록. 이름은 앱의 모델(StudyRecord, DistractionLog, BreakSpan)에 맞췄어요.
 *
 * <p>질문 메모와 "이번에 할 일"은 서버에 저장하지 않아서 여기에 없어요.
 */
record StudySession(
        String id,
        LocalDateTime startedAt,
        LocalDateTime endedAt,
        Long goalSeconds,
        String subjectName,
        List<DistractionLog> logs,
        List<BreakSpan> breaks) {

    /** 앱을 벗어났다 돌아온 한 번. 돌아오기 전이면 returnedAt 이 null 이에요. */
    record DistractionLog(
            LocalDateTime leftAt,
            LocalDateTime returnedAt,
            String reason,
            boolean missionDone,
            boolean missionShown) {
    }

    /** 휴식 한 구간. */
    record BreakSpan(LocalDateTime startedAt, LocalDateTime endedAt) {
    }
}
