package com.fgmt.server;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.util.List;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.skyscreamer.jsonassert.JSONAssert;
import org.skyscreamer.jsonassert.JSONCompareMode;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.web.servlet.MockMvc;

// 아래 설정은 환경 변수보다 먼저예요. 그래서 PC 에 RDS 주소가 설정돼 있어도 테스트는 메모리 DB 만 써요.
@SpringBootTest(properties = {
        "app.api-key=test-key",
        "spring.datasource.url=jdbc:h2:mem:apitest;MODE=MySQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password="
})
@AutoConfigureMockMvc
class SessionApiTest {

    /** 제미나이 인계서 9번의 sample.json 과 같은 내용. 확정 이탈 2번 + 제외 이탈(study_app) 1번. */
    private static final String SAMPLE = """
            {
              "id": "sample-001",
              "startedAt": "2026-12-01T19:00:00.000",
              "endedAt": "2026-12-01T19:30:00.000",
              "goalSeconds": null,
              "subjectName": "예시 과목",
              "logs": [
                {"leftAt": "2026-12-01T19:05:00.000", "returnedAt": "2026-12-01T19:06:00.000", "reason": "shortform", "missionDone": false, "missionShown": false},
                {"leftAt": "2026-12-01T19:10:00.000", "returnedAt": "2026-12-01T19:11:30.000", "reason": "messenger", "missionDone": false, "missionShown": false},
                {"leftAt": "2026-12-01T19:20:00.000", "returnedAt": "2026-12-01T19:21:00.000", "reason": "study_app", "missionDone": false, "missionShown": false}
              ],
              "breaks": []
            }
            """;

    @Autowired
    private MockMvc mvc;

    @Autowired
    private JdbcClient jdbc;

    @Autowired
    private SessionRepository repository;

    @BeforeEach
    void emptyTables() {
        jdbc.sql("DELETE FROM distraction_log").update();
        jdbc.sql("DELETE FROM break_span").update();
        jdbc.sql("DELETE FROM study_session").update();
    }

    @Test
    void healthWorksWithoutKey() throws Exception {
        String body = mvc.perform(get("/api/health"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8);

        JSONAssert.assertEquals("{\"status\":\"ok\"}", body, JSONCompareMode.STRICT);
    }

    // 계획의 서버 테스트 2: 키가 없거나 틀리면 거절(401)
    @Test
    void missingOrWrongKeyIsRejectedAndNothingIsSaved() throws Exception {
        mvc.perform(get("/api/v1/sessions"))
                .andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/sessions").header("X-Api-Key", "wrong-key"))
                .andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/sessions").header("X-Api-Key", ""))
                .andExpect(status().isUnauthorized());
        mvc.perform(put("/api/v1/sessions/sample-001")
                        .contentType(MediaType.APPLICATION_JSON).content(SAMPLE))
                .andExpect(status().isUnauthorized());
        // 상태 확인 주소와 비슷하게 꾸민 주소는 열리지 않아요.
        mvc.perform(get("/api/health/../v1/sessions"))
                .andExpect(status().isUnauthorized());

        assertThat(count("study_session")).isZero();
        assertThat(count("distraction_log")).isZero();
    }

    @Test
    void serverDoesNotStartWithoutApiKey() {
        assertThatThrownBy(() -> new ApiKeyFilter("  "))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("APP_API_KEY");
    }

    // 계획의 서버 테스트 1: 같은 세션을 두 번 보내도 1개
    @Test
    void sendingTheSameSessionTwiceKeepsOne() throws Exception {
        save("sample-001", SAMPLE);
        save("sample-001", SAMPLE);

        assertThat(count("study_session")).isEqualTo(1);
        assertThat(count("distraction_log")).isEqualTo(3);
        JSONAssert.assertEquals("[" + SAMPLE + "]", list(), JSONCompareMode.STRICT);
    }

    @Test
    void sendingAgainReplacesTheContents() throws Exception {
        save("sample-001", SAMPLE);
        // 이유를 고치고 이탈 하나를 지운 뒤 다시 보낸 경우
        String changed = """
                {"id": "sample-001", "startedAt": "2026-12-01T19:00:00.000",
                 "endedAt": "2026-12-01T19:30:00.000", "goalSeconds": 1500, "subjectName": null,
                 "logs": [
                   {"leftAt": "2026-12-01T19:05:00.000", "returnedAt": "2026-12-01T19:06:00.000",
                    "reason": "study_app", "missionDone": false, "missionShown": false}
                 ],
                 "breaks": []}
                """;

        save("sample-001", changed);

        assertThat(count("study_session")).isEqualTo(1);
        assertThat(count("distraction_log")).isEqualTo(1);
        JSONAssert.assertEquals("[" + changed + "]", list(), JSONCompareMode.STRICT);
    }

    // 계획의 서버 테스트 3: 보낸 것과 받은 것이 같음
    @Test
    void returnsExactlyWhatWasSent() throws Exception {
        // 일부러 시간 순서가 아닌 목록을 보내서, 보낸 순서(seq)대로 돌려주는지 봐요.
        // 마이크로초, 0초, 앞자리가 0인 마이크로초, 돌아온 시각이 없는 이탈을 함께 넣었어요.
        String detailed = """
                {"id": "1796119200123456",
                 "startedAt": "2026-12-01T19:00:00.123456",
                 "endedAt": "2026-12-01T20:00:00.000",
                 "goalSeconds": 3000,
                 "subjectName": "수학 😀",
                 "logs": [
                   {"leftAt": "2026-12-01T19:40:00.000005", "returnedAt": null,
                    "reason": "unselected", "missionDone": false, "missionShown": true},
                   {"leftAt": "2026-12-01T19:05:07.500", "returnedAt": "2026-12-01T19:09:00.000",
                    "reason": "stuck", "missionDone": true, "missionShown": true}
                 ],
                 "breaks": [
                   {"startedAt": "2026-12-01T19:50:00.000", "endedAt": "2026-12-01T19:55:00.000"},
                   {"startedAt": "2026-12-01T19:20:00.000", "endedAt": "2026-12-01T19:25:00.999999"}
                 ]}
                """;

        save("1796119200123456", detailed);

        JSONAssert.assertEquals("[" + detailed + "]", list(), JSONCompareMode.STRICT);
    }

    @Test
    void listsNewestFirstAndKeepsLogsWithTheirOwnSession() throws Exception {
        save("sample-001", SAMPLE);
        String later = """
                {"id": "sample-002", "startedAt": "2026-12-02T09:00:00.000",
                 "endedAt": "2026-12-02T09:10:00.000", "goalSeconds": null, "subjectName": null,
                 "logs": [], "breaks": []}
                """;
        save("sample-002", later);

        JSONAssert.assertEquals("[" + later + "," + SAMPLE + "]", list(), JSONCompareMode.STRICT);
    }

    // 계획의 서버 테스트 4: 계획 2장의 SQL 로 센 값이 기대(2)와 같음
    @Test
    void planSqlCountsOnlyConfirmedDistractions() throws Exception {
        save("sample-001", SAMPLE);

        long confirmed = jdbc.sql("""
                SELECT COUNT(*) FROM distraction_log
                WHERE user_id = 'demo-user' AND session_id = 'sample-001'
                  AND returned_at IS NOT NULL
                  AND reason IN ('shortform', 'messenger', 'stuck', 'other')
                """)
                .query(Long.class)
                .single();

        assertThat(confirmed).isEqualTo(2);
    }

    @Test
    void goalTextAndSubjectIdAreNotStored() throws Exception {
        String withPrivateText = SAMPLE.replace(
                "\"goalSeconds\": null,",
                "\"goalSeconds\": null, \"goalText\": \"비밀 할 일\", \"subjectId\": \"subject-9\",");
        assertThat(withPrivateText).contains("비밀 할 일");

        save("sample-001", withPrivateText);

        assertThat(list()).doesNotContain("비밀 할 일", "goalText", "subjectId", "subject-9");
    }

    @Test
    void missingOptionalValuesAreReadLikeTheApp() throws Exception {
        // 옛 기록처럼 reason, missionDone, missionShown, logs 밖의 목록이 빠진 경우
        save("old-1", """
                {"id": "old-1", "startedAt": "2026-12-01T10:00:00.000",
                 "endedAt": "2026-12-01T10:10:00.000",
                 "logs": [
                   {"leftAt": "2026-12-01T10:01:00.000"},
                   {"leftAt": "2026-12-01T10:02:00.000", "missionDone": true}
                 ]}
                """);

        JSONAssert.assertEquals("""
                [{"id": "old-1", "startedAt": "2026-12-01T10:00:00.000",
                  "endedAt": "2026-12-01T10:10:00.000", "goalSeconds": null, "subjectName": null,
                  "logs": [
                    {"leftAt": "2026-12-01T10:01:00.000", "returnedAt": null,
                     "reason": "unselected", "missionDone": false, "missionShown": false},
                    {"leftAt": "2026-12-01T10:02:00.000", "returnedAt": null,
                     "reason": "unselected", "missionDone": true, "missionShown": true}
                  ],
                  "breaks": []}]
                """, list(), JSONCompareMode.STRICT);
    }

    @Test
    void badInputIsRejectedAndNothingIsSaved() throws Exception {
        // 주소의 번호와 내용의 번호가 다름
        expectBadRequest("other-id", SAMPLE);
        // 시간대 표시가 붙은 시각(앱은 붙이지 않아요)
        expectBadRequest("sample-001",
                SAMPLE.replace("19:00:00.000\",", "19:00:00.000Z\","));
        // 시작 시각이 없음
        expectBadRequest("sample-001",
                SAMPLE.replace("\"startedAt\": \"2026-12-01T19:00:00.000\",", ""));
        // 목록 안에 빈 항목
        expectBadRequest("sample-001", SAMPLE.replace("\"breaks\": []", "\"breaks\": [null]"));
        // DB 칸보다 긴 값
        expectBadRequest("sample-001", SAMPLE.replace("예시 과목", "가".repeat(101)));
        expectBadRequest("sample-001", SAMPLE.replace("shortform", "x".repeat(33)));
        // JSON 모양이 깨짐
        expectBadRequest("sample-001", "{\"id\": ");

        assertThat(count("study_session")).isZero();
        assertThat(count("distraction_log")).isZero();
    }

    @Test
    void failedSaveKeepsTheOldRecordWhole() throws Exception {
        save("sample-001", SAMPLE);
        LocalDateTime time = LocalDateTime.of(2026, 12, 1, 19, 0);
        // 둘째 이탈의 reason 이 null 이면 DB 가 거절해요. 앞서 지우고 넣은 것까지 되돌아가야 해요.
        StudySession broken = new StudySession(
                "sample-001", time, time.plusMinutes(1), null, "바뀐 과목",
                List.of(
                        new StudySession.DistractionLog(time, null, "stuck", false, false),
                        new StudySession.DistractionLog(time, null, null, false, false)),
                List.of());

        assertThatThrownBy(() -> repository.save(SessionController.DEMO_USER, broken))
                .isInstanceOf(DataIntegrityViolationException.class);

        JSONAssert.assertEquals("[" + SAMPLE + "]", list(), JSONCompareMode.STRICT);
    }

    private void save(String id, String json) throws Exception {
        mvc.perform(put("/api/v1/sessions/{id}", id)
                        .header("X-Api-Key", "test-key")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isOk());
    }

    private void expectBadRequest(String id, String json) throws Exception {
        mvc.perform(put("/api/v1/sessions/{id}", id)
                        .header("X-Api-Key", "test-key")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isBadRequest());
    }

    private String list() throws Exception {
        return mvc.perform(get("/api/v1/sessions").header("X-Api-Key", "test-key"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8);
    }

    private long count(String table) {
        return jdbc.sql("SELECT COUNT(*) FROM " + table).query(Long.class).single();
    }
}
