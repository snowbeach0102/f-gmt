package com.fgmt.server;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * 요청 머리글 X-Api-Key 를 확인해요. 상태 확인 주소 하나만 빼고 모든 요청에 키가 필요해요.
 *
 * <p>로그인이 아니라 아무나 쓰지 못하게 막는 최소한의 문이에요. http 로 접속하면 키가 암호화되지 않아요.
 */
@Component
class ApiKeyFilter extends OncePerRequestFilter {

    static final String HEADER = "X-Api-Key";
    private static final String OPEN_PATH = "/api/health";

    private final byte[] apiKey;

    ApiKeyFilter(@Value("${app.api-key}") String apiKey) {
        if (apiKey.isBlank()) {
            throw new IllegalStateException("APP_API_KEY 환경 변수를 넣고 서버를 켜 주세요.");
        }
        this.apiKey = apiKey.getBytes(StandardCharsets.UTF_8);
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        // 글자가 정확히 같은 주소만 열어요. 비슷하게 꾸민 주소는 키가 필요해요.
        return OPEN_PATH.equals(request.getRequestURI());
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        String sent = request.getHeader(HEADER);
        // 걸린 시간으로 키를 알아내지 못하게 MessageDigest.isEqual 로 비교해요.
        if (sent == null || !MessageDigest.isEqual(sent.getBytes(StandardCharsets.UTF_8), apiKey)) {
            response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
            response.setContentType("application/json;charset=UTF-8");
            response.getWriter().write("{\"error\":\"X-Api-Key 가 없거나 틀려요.\"}");
            return;
        }
        chain.doFilter(request, response);
    }
}
