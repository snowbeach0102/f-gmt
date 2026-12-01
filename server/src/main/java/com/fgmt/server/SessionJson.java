package com.fgmt.server;

import java.util.List;

/**
 * 주고받는 JSON 의 모양. 앱의 StudyRecord JSON 에서 goalText 와 subjectId 를 뺀 것이에요.
 *
 * <p>여기에 없는 항목은 받아도 버려요. 그래서 "이번에 할 일"이 실수로 와도 저장하지 않아요.
 */
record SessionJson(
        String id,
        String startedAt,
        String endedAt,
        Long goalSeconds,
        String subjectName,
        List<Log> logs,
        List<Break> breaks) {

    // DB 표의 칸 크기(schema.sql)와 같아요.
    private static final int MAX_ID = 64;
    private static final int MAX_SUBJECT_NAME = 100;
    private static final int MAX_REASON = 32;

    record Log(
            String leftAt,
            String returnedAt,
            String reason,
            Boolean missionDone,
            Boolean missionShown) {
    }

    record Break(String startedAt, String endedAt) {
    }

    /** 받은 JSON 을 확인해서 서버의 값으로 바꿔요. 틀린 곳이 있으면 IllegalArgumentException 이에요. */
    StudySession toSession() {
        require(id, "id");
        limit(id, MAX_ID, "id");
        require(startedAt, "startedAt");
        require(endedAt, "endedAt");
        limit(subjectName, MAX_SUBJECT_NAME, "subjectName");
        return new StudySession(
                id,
                PhoneTime.parse(startedAt),
                PhoneTime.parse(endedAt),
                goalSeconds,
                subjectName,
                orEmpty(logs).stream().map(SessionJson::toLog).toList(),
                orEmpty(breaks).stream().map(SessionJson::toBreak).toList());
    }

    static SessionJson of(StudySession session) {
        return new SessionJson(
                session.id(),
                PhoneTime.format(session.startedAt()),
                PhoneTime.format(session.endedAt()),
                session.goalSeconds(),
                session.subjectName(),
                session.logs().stream()
                        .map(log -> new Log(
                                PhoneTime.format(log.leftAt()),
                                log.returnedAt() == null ? null : PhoneTime.format(log.returnedAt()),
                                log.reason(),
                                log.missionDone(),
                                log.missionShown()))
                        .toList(),
                session.breaks().stream()
                        .map(span -> new Break(
                                PhoneTime.format(span.startedAt()),
                                PhoneTime.format(span.endedAt())))
                        .toList());
    }

    private static StudySession.DistractionLog toLog(Log log) {
        require(log, "logs 의 항목");
        require(log.leftAt(), "logs.leftAt");
        // 빈 값은 앱이 읽는 방식과 같게 채워요(DistractionLog.fromJson).
        String reason = log.reason() == null ? "unselected" : log.reason();
        limit(reason, MAX_REASON, "logs.reason");
        boolean done = log.missionDone() != null && log.missionDone();
        boolean shown = log.missionShown() == null ? done : log.missionShown();
        return new StudySession.DistractionLog(
                PhoneTime.parse(log.leftAt()),
                log.returnedAt() == null ? null : PhoneTime.parse(log.returnedAt()),
                reason,
                done,
                shown);
    }

    private static StudySession.BreakSpan toBreak(Break span) {
        require(span, "breaks 의 항목");
        require(span.startedAt(), "breaks.startedAt");
        require(span.endedAt(), "breaks.endedAt");
        return new StudySession.BreakSpan(
                PhoneTime.parse(span.startedAt()),
                PhoneTime.parse(span.endedAt()));
    }

    private static void require(Object value, String name) {
        if (value == null || (value instanceof String text && text.isBlank())) {
            throw new IllegalArgumentException(name + " 값이 필요해요.");
        }
    }

    private static void limit(String value, int max, String name) {
        if (value != null && value.length() > max) {
            throw new IllegalArgumentException(name + " 값은 " + max + "자까지예요.");
        }
    }

    // 목록 안에 null 이 있어도 toLog·toBreak 에서 알려 줄 수 있게 List.of 로 복사하지 않아요.
    private static <T> List<T> orEmpty(List<T> list) {
        return list == null ? List.of() : list;
    }
}
