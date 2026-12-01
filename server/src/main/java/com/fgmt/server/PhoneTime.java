package com.fgmt.server;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;

/**
 * 앱이 보낸 시각 글자를 읽고, 같은 모양으로 다시 써요.
 *
 * <p>앱(Dart)은 폰의 현지 시각을 시간대 표시 없이 보내요. 예: {@code 2026-12-01T19:05:00.000}.
 * 밀리초 3자리는 항상 있고, 마이크로초 3자리는 0이 아닐 때만 붙어요. 서버는 시간대를 바꾸지 않아요.
 */
final class PhoneTime {

    // Java 의 LocalDateTime.toString() 은 0초를 빼고 써서(19:05), 모양을 직접 정해요.
    private static final DateTimeFormatter TO_MILLIS =
            DateTimeFormatter.ofPattern("uuuu-MM-dd'T'HH:mm:ss.SSS");

    private PhoneTime() {
    }

    /** 시간대 표시(Z, +09:00)가 붙었거나 모양이 틀리면 DateTimeParseException 이 나요. */
    static LocalDateTime parse(String text) {
        // DB 는 마이크로초까지만 저장해요.
        return LocalDateTime.parse(text).truncatedTo(ChronoUnit.MICROS);
    }

    static String format(LocalDateTime time) {
        int microsAfterMillis = time.getNano() / 1_000 % 1_000;
        String upToMillis = TO_MILLIS.format(time);
        return microsAfterMillis == 0
                ? upToMillis
                : upToMillis + String.format("%03d", microsAfterMillis);
    }
}
