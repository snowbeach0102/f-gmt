package com.fgmt.server;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

/** DB 에 저장하고 읽는 곳. SQL 은 모두 여기에 있어요. */
@Repository
class SessionRepository {

    private final JdbcClient jdbc;

    SessionRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * 같은 번호가 있으면 지우고 새로 넣어요. 그래서 같은 기록을 여러 번 보내도 한 개만 남아요.
     * 중간에 하나라도 실패하면 전부 되돌려요(트랜잭션).
     */
    @Transactional
    public void save(String userId, StudySession session) {
        jdbc.sql("DELETE FROM distraction_log WHERE user_id = ? AND session_id = ?")
                .params(userId, session.id())
                .update();
        jdbc.sql("DELETE FROM break_span WHERE user_id = ? AND session_id = ?")
                .params(userId, session.id())
                .update();
        jdbc.sql("DELETE FROM study_session WHERE user_id = ? AND id = ?")
                .params(userId, session.id())
                .update();

        jdbc.sql("""
                INSERT INTO study_session
                    (user_id, id, started_at, ended_at, goal_seconds, subject_name)
                VALUES (?, ?, ?, ?, ?, ?)
                """)
                .params(userId, session.id(), session.startedAt(), session.endedAt(),
                        session.goalSeconds(), session.subjectName())
                .update();

        // seq 는 목록의 순서예요. 읽을 때 같은 순서로 돌려줘요.
        for (int seq = 0; seq < session.logs().size(); seq++) {
            StudySession.DistractionLog log = session.logs().get(seq);
            jdbc.sql("""
                    INSERT INTO distraction_log
                        (user_id, session_id, seq, left_at, returned_at, reason,
                         mission_done, mission_shown)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                    """)
                    .params(userId, session.id(), seq, log.leftAt(), log.returnedAt(), log.reason(),
                            log.missionDone(), log.missionShown())
                    .update();
        }
        for (int seq = 0; seq < session.breaks().size(); seq++) {
            StudySession.BreakSpan span = session.breaks().get(seq);
            jdbc.sql("""
                    INSERT INTO break_span (user_id, session_id, seq, started_at, ended_at)
                    VALUES (?, ?, ?, ?, ?)
                    """)
                    .params(userId, session.id(), seq, span.startedAt(), span.endedAt())
                    .update();
        }
    }

    /** 저장한 기록 전부. 최근에 시작한 것부터예요. */
    @Transactional(readOnly = true)
    public List<StudySession> findAll(String userId) {
        // 기록마다 따로 묻지 않고, 이탈과 휴식을 한 번에 읽어 번호별로 묶어요.
        Map<String, List<StudySession.DistractionLog>> logs = jdbc.sql("""
                SELECT session_id, left_at, returned_at, reason, mission_done, mission_shown
                FROM distraction_log
                WHERE user_id = ?
                ORDER BY session_id, seq
                """)
                .param(userId)
                .query((rs, row) -> Map.entry(
                        rs.getString("session_id"),
                        new StudySession.DistractionLog(
                                rs.getObject("left_at", LocalDateTime.class),
                                rs.getObject("returned_at", LocalDateTime.class),
                                rs.getString("reason"),
                                rs.getBoolean("mission_done"),
                                rs.getBoolean("mission_shown"))))
                .list()
                .stream()
                .collect(Collectors.groupingBy(
                        Map.Entry::getKey,
                        Collectors.mapping(Map.Entry::getValue, Collectors.toList())));

        Map<String, List<StudySession.BreakSpan>> breaks = jdbc.sql("""
                SELECT session_id, started_at, ended_at
                FROM break_span
                WHERE user_id = ?
                ORDER BY session_id, seq
                """)
                .param(userId)
                .query((rs, row) -> Map.entry(
                        rs.getString("session_id"),
                        new StudySession.BreakSpan(
                                rs.getObject("started_at", LocalDateTime.class),
                                rs.getObject("ended_at", LocalDateTime.class))))
                .list()
                .stream()
                .collect(Collectors.groupingBy(
                        Map.Entry::getKey,
                        Collectors.mapping(Map.Entry::getValue, Collectors.toList())));

        return jdbc.sql("""
                SELECT id, started_at, ended_at, goal_seconds, subject_name
                FROM study_session
                WHERE user_id = ?
                ORDER BY started_at DESC, id DESC
                """)
                .param(userId)
                .query((rs, row) -> {
                    String id = rs.getString("id");
                    return new StudySession(
                            id,
                            rs.getObject("started_at", LocalDateTime.class),
                            rs.getObject("ended_at", LocalDateTime.class),
                            rs.getObject("goal_seconds", Long.class),
                            rs.getString("subject_name"),
                            logs.getOrDefault(id, List.of()),
                            breaks.getOrDefault(id, List.of()));
                })
                .list();
    }
}
