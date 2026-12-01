package com.fgmt.server;

import java.time.DateTimeException;
import java.util.List;
import java.util.Map;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** 저장·조회 주소. 키 확인은 ApiKeyFilter 가 먼저 해요. */
@RestController
class SessionController {

    /** 로그인이 없어서 사용자는 하나로 정해 뒀어요. */
    static final String DEMO_USER = "demo-user";

    private final SessionRepository sessions;

    SessionController(SessionRepository sessions) {
        this.sessions = sessions;
    }

    @PutMapping("/api/v1/sessions/{id}")
    SessionJson save(@PathVariable String id, @RequestBody SessionJson body) {
        if (!id.equals(body.id())) {
            throw new IllegalArgumentException("주소의 번호와 내용의 id 가 달라요.");
        }
        StudySession session = body.toSession();
        sessions.save(DEMO_USER, session);
        return SessionJson.of(session);
    }

    @GetMapping("/api/v1/sessions")
    List<SessionJson> list() {
        return sessions.findAll(DEMO_USER).stream().map(SessionJson::of).toList();
    }

    /** 보낸 내용이 틀리면 400 과 이유를 돌려줘요. */
    @ExceptionHandler({IllegalArgumentException.class, DateTimeException.class})
    @ResponseStatus(HttpStatus.BAD_REQUEST)
    Map<String, String> badRequest(RuntimeException error) {
        return Map.of("error", error.getMessage());
    }
}
