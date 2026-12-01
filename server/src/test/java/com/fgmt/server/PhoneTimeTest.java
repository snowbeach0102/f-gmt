package com.fgmt.server;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.format.DateTimeParseException;

import org.junit.jupiter.api.Test;

/** 앱(Dart)의 toIso8601String() 과 같은 글자로 돌려주는지 봐요. */
class PhoneTimeTest {

    @Test
    void writesTheSameTextTheAppSends() {
        for (String text : new String[] {
                "2026-12-01T19:00:00.000",
                "2026-12-01T00:00:00.000",
                "2026-12-01T19:05:07.500",
                "2026-12-01T19:05:07.123456",
                "2026-12-01T19:05:00.000005",
                "2026-12-31T23:59:59.999999"
        }) {
            assertThat(PhoneTime.format(PhoneTime.parse(text))).isEqualTo(text);
        }
    }

    @Test
    void keepsOnlyMicroseconds() {
        assertThat(PhoneTime.format(PhoneTime.parse("2026-12-01T19:00:00.123456789")))
                .isEqualTo("2026-12-01T19:00:00.123456");
    }

    @Test
    void rejectsTimeZoneMarks() {
        assertThatThrownBy(() -> PhoneTime.parse("2026-12-01T19:00:00.000Z"))
                .isInstanceOf(DateTimeParseException.class);
        assertThatThrownBy(() -> PhoneTime.parse("2026-12-01T19:00:00.000+09:00"))
                .isInstanceOf(DateTimeParseException.class);
    }
}
