-- 서버가 켜질 때마다 실행돼요. 표가 이미 있으면 아무것도 바꾸지 않아요.
-- 시각은 폰의 현지 시각을 그대로 넣어요(시간대를 바꾸지 않아요).

CREATE TABLE IF NOT EXISTS study_session (
    user_id      VARCHAR(64)  NOT NULL,
    id           VARCHAR(64)  NOT NULL,
    started_at   DATETIME(6)  NOT NULL,
    ended_at     DATETIME(6)  NOT NULL,
    goal_seconds BIGINT       NULL,
    subject_name VARCHAR(100) NULL,
    PRIMARY KEY (user_id, id)
);

CREATE TABLE IF NOT EXISTS distraction_log (
    user_id       VARCHAR(64) NOT NULL,
    session_id    VARCHAR(64) NOT NULL,
    seq           INT         NOT NULL,
    left_at       DATETIME(6) NOT NULL,
    returned_at   DATETIME(6) NULL,
    reason        VARCHAR(32) NOT NULL,
    mission_done  BOOLEAN     NOT NULL,
    mission_shown BOOLEAN     NOT NULL,
    PRIMARY KEY (user_id, session_id, seq)
);

CREATE TABLE IF NOT EXISTS break_span (
    user_id    VARCHAR(64) NOT NULL,
    session_id VARCHAR(64) NOT NULL,
    seq        INT         NOT NULL,
    started_at DATETIME(6) NOT NULL,
    ended_at   DATETIME(6) NOT NULL,
    PRIMARY KEY (user_id, session_id, seq)
);
