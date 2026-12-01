# 집중 회복 서버

앱의 공부 기록을 **저장하고 다시 불러오는** 서버예요. Spring Boot 4.1.1, Java 17.
서버 계산 통계, 로그인, AI는 없어요. 계획은 `docs/서버_계획.md`에 있어요.

## PC에서 켜기

PowerShell에서 `server` 폴더로 이동한 뒤 해요.
**JDK 17**이 필요해요(`build.gradle`이 Java 17을 지정해요). `java -version`으로 확인해요.
`--offline`은 인터넷에서 라이브러리를 새로 받지 않는다는 뜻이에요. 필요한 것을 이미 받아 둔 PC에서 써요.
**다른 PC에서 처음 빌드할 때는 빼야 해요.** 그때는 Gradle 9.7.1과 라이브러리를 인터넷에서 받아요.

```powershell
.\gradlew.bat test
```

**1. 테스트**

```powershell
.\gradlew.bat --offline test
```

**2. 실행 파일(JAR) 만들기** → `build\libs\focus-server.jar`

```powershell
.\gradlew.bat --offline bootJar
```

**3. 키 정하기.** 길게 만든 영문·숫자를 넣어요. 이 값은 파일에 적거나 커밋하지 않아요.

```powershell
$env:APP_API_KEY = "<내가 정한 키>"
```

**4. 서버 켜기.** 같은 창에서 실행해요. 끄려면 `Ctrl+C`예요.

```powershell
java -jar build\libs\focus-server.jar
```

DB 주소를 따로 넣지 않으면 PC 시험용 DB(H2)를 써요. 기록은 `server\data\` 폴더에 남아요.

**5. 확인.** 다른 PowerShell 창에서 해요.

```powershell
curl.exe -i "http://localhost:8080/api/health"
```

저장·조회를 확인할 샘플과 명령은 `docs/제미나이_AWS_인계서.md` 9번에 있어요.

## 환경 변수

| 이름 | 뜻 | 안 넣으면 |
| --- | --- | --- |
| `APP_API_KEY` | 앱과 서버가 함께 쓰는 키 | **서버가 켜지지 않아요** |
| `SERVER_PORT` | 포트 | 8080 |
| `SPRING_DATASOURCE_URL` | DB 주소. RDS는 `jdbc:mysql://<RDS 엔드포인트>:3306/focusdb` | PC 시험용 H2 |
| `SPRING_DATASOURCE_USERNAME` | DB 사용자 이름 | H2에서는 필요 없어요 |
| `SPRING_DATASOURCE_PASSWORD` | DB 비밀번호 | H2에서는 필요 없어요 |

## 주소(API)

| 요청 | 하는 일 | 키(`X-Api-Key`) |
| --- | --- | --- |
| `GET /api/health` | 켜져 있는지 | 필요 없음 |
| `PUT /api/v1/sessions/{id}` | 공부 한 번 저장. 저장한 내용을 돌려줘요 | 필요 |
| `GET /api/v1/sessions` | 저장한 목록. 최근에 시작한 것부터 | 필요 |

- 키가 없거나 틀리면 **401**, 보낸 내용이 틀리면 **400**과 이유를 돌려줘요.
- 사용자는 로그인 없이 `demo-user` 하나예요.

## 저장 요청 하나가 지나가는 길

```text
PUT /api/v1/sessions/{id}
  → ApiKeyFilter        키가 맞는지 확인 (틀리면 401)
  → SessionController   주소의 번호와 내용의 id 가 같은지 확인
  → SessionJson         글자(JSON)를 확인해 서버의 값(StudySession)으로 바꿈 (틀리면 400)
  → SessionRepository   한 묶음(트랜잭션)으로 같은 번호를 지우고 새로 넣음
  → DB                  study_session · distraction_log · break_span
```

## 파일

| 파일 | 하는 일 |
| --- | --- |
| `build.gradle` | 쓰는 라이브러리와 JAR 이름 |
| `src/main/resources/application.properties` | 설정 (비밀값 없음) |
| `src/main/resources/schema.sql` | 표 3개. 서버가 켜질 때 없으면 만들어요 |
| `FocusServerApplication.java` | 시작점 |
| `ApiKeyFilter.java` | 키 확인 |
| `HealthController.java` | 상태 확인 주소 |
| `SessionController.java` | 저장·조회 주소 |
| `SessionJson.java` | 주고받는 JSON 모양과 값 확인 |
| `StudySession.java` | 서버 안에서 쓰는 값 |
| `SessionRepository.java` | SQL (저장·읽기) |
| `PhoneTime.java` | 폰의 시각 글자 읽기·쓰기 |
| `src/test/...` | 테스트 15개 |

## 왜 이렇게 만들었나

- **PUT과 기록 번호**: 번호는 공부를 시작한 시각이라 앱이 정해요. 같은 번호를 또 보내면 덮어써서, 다시 보내도 두 개가 되지 않아요.
- **트랜잭션**: 저장하다 중간에 실패하면 전부 되돌려요. 이탈 기록이 반만 남지 않아요.
- **이탈을 한 줄씩 저장**: DB에서 SQL로 직접 셀 수 있어요.
- **시각을 그대로 저장**: 앱은 시간대 표시 없이 폰의 시각을 보내요. 서버가 바꾸면 앱과 어긋나요.
- **"이번에 할 일"과 질문 메모는 저장하지 않아요**: 이번 목표에 필요 없는 개인적인 글이에요. 실수로 와도 버려요.

## 알아 둘 것

- 지금 확인한 DB는 **PC의 H2**예요. **RDS(MySQL 8.4)에서는 아직 돌려 보지 않았어요.**
- 삭제하는 주소는 없어요. 앱에서 지운 기록은 서버에 남아요.
- `http://`는 암호화가 없어요. 시연용 기록만 보내요.
- 8080을 다른 프로그램이 쓰고 있으면 `SERVER_PORT`로 바꿔요.
