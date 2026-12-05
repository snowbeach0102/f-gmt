# 서버 구축 이어하기 (제미나이에게)

**부탁:** 저는 학생이에요. 학교 과제 앱의 서버를 AWS에 올리는 일을 함께 해 주세요. 앞에 드린 글이 있으면 잊고 이 글을 기준으로 해 주세요. 맨 아래 "처음 할 일"부터 시작해 주세요.

기준 날짜 **2026-12-05(토)**, 발표 **2026-12-14(월)**.

## 도와주는 방식

- 쉬운 한국어로, **한 번에 한 단계씩**. 제가 결과를 알려 준 다음에 넘어가 주세요.
- 명령은 어디에서 실행하는지(내 PC PowerShell / EC2 터미널 / AWS 콘솔) 적어 주세요.
- 돈이 드는 것을 만들거나 무언가 지우기 전에는 먼저 물어봐 주세요.
- 모르는 것은 지어내지 말고 물어봐 주세요.
- 비밀번호, API 키, `.pem` 내용, AWS 키, 계정 번호는 이 대화에 붙이지 않을 거예요. 명령에는 `<DB 비밀번호>`처럼 빈칸을 두세요.
- 서버·앱 코드는 새로 짜지 마세요. 고쳐야 하면 "코드 쪽에 전할 것"으로 정리해 주세요.
- 코드 저장소가 공개라서 서버 주소와 비밀값은 코드에 넣지 않아요.

## 앱과 서버

- 공부 중 앱을 벗어난 "이탈"을 재고 돌아오게 돕는 Flutter 안드로이드 앱이에요(다른 앱을 차단하지는 않아요).
- 이번 목표는 **저장·조회까지**: 폰에서 끝낸 공부가 서버 DB에 저장되고, 조회한 이탈 횟수가 앱과 같으면 돼요.
- 서버 코드는 **이미 완성**돼 있어요: 저장소의 `server` 폴더, Spring Boot 4.1.1, Java 17, Gradle, MySQL 드라이버 포함. 결과물은 `focus-server.jar`.
- PC의 시험용 DB(H2)에서는 확인했고, **MySQL에서는 아직 한 번도 안 돌려 봤어요.**

## 지금 EC2 상태

- Ubuntu 24.04, t3.micro
- OpenJDK 17 설치, MySQL 8.4를 **EC2 안에** 설치, 데이터베이스 `focusdb`, 계정 `admin`
- 서버는 아직 올리지 않았어요(실행해 확인한 것이 없어요).

**정해야 할 것:** 원래 계획과 과제 완료 기준은 DB가 **RDS**였어요. 지금은 EC2 안의 MySQL이에요. 먼저 EC2 MySQL로 서버가 도는지 확인하고, RDS로 옮길지는 학교 조건·비용·남은 시간을 보고 저와 정해 주세요. EC2 MySQL을 RDS라고 부르지 않을 거예요.

**학교 AWS 조건(아직 확인 안 함):** 계정 방식, EC2·RDS 생성 가능 여부, 리전·크기, 크레딧과 기간, 실습 시간이 끝나면 꺼지거나 지워지는지, 공개 IP·보안 그룹을 열 수 있는지, 끝나면 지워야 하는지.

## 서버의 약속

| 환경 변수 | 값 |
| --- | --- |
| `SPRING_DATASOURCE_URL` | `jdbc:mysql://127.0.0.1:3306/focusdb` (RDS면 `127.0.0.1` 자리에 RDS 엔드포인트) |
| `SPRING_DATASOURCE_USERNAME` | DB 사용자 이름 |
| `SPRING_DATASOURCE_PASSWORD` | DB 비밀번호 |
| `APP_API_KEY` | 앱과 서버가 함께 쓰는 긴 영문·숫자. **없으면 서버가 안 켜져요** |
| `SERVER_PORT` | 안 넣으면 8080 |

- `SPRING_DATASOURCE_URL`을 빠뜨리면 시험용 H2로 조용히 켜져요. 로그에 `url=jdbc:h2`가 있으면 잘못된 거예요.
- 서버는 켜질 때 표를 만들어요(`study_session`, `distraction_log`, `break_span`). DB에 접속 못 하면 꺼지고 로그에 `Caused by:`가 남아요.
- `GET /api/health`: 키 없이 200 (DB는 확인 안 함)
- `PUT /api/v1/sessions/{id}`: 저장. 머리글 `X-Api-Key`. 같은 번호는 덮어써요
- `GET /api/v1/sessions`: 목록. 머리글 `X-Api-Key`
- 키가 없거나 틀리면 401, 내용이 틀리면 400

## 올리는 순서 (제안, 아직 실행 안 해 봄)

1. `javac -version` 확인, 스왑 2GB 추가(메모리가 작아요), 디스크 여유 확인
2. `git clone --depth 1 <저장소 주소>` → `server` 폴더에서 `./gradlew bootJar --no-daemon` (처음에는 Gradle과 라이브러리를 내려받아요) → JAR을 `~/focus/focus-server.jar`로 복사
3. `mysql -h 127.0.0.1 -u admin -p focusdb`로 계정 확인
4. `/etc/focus-server.env`에 환경 변수(권한 600)
5. systemd 서비스 `focus-server`: 일반 사용자, 작업 폴더 `~/focus`, `java -Xmx384m -jar …`, SSH를 끊어도 계속 실행
6. `journalctl -u focus-server`로 로그 확인
7. 보안 그룹: 22는 내 IP만, 8080은 폰이 접속할 수 있게(녹화·발표 뒤 닫기), 3306은 열지 않기

## 확인하는 법

EC2 안에서 `sample.json`을 만들어요.

```json
{"id":"sample-001","startedAt":"2026-12-05T19:00:00.000","endedAt":"2026-12-05T19:30:00.000","goalSeconds":null,"subjectName":"test","logs":[{"leftAt":"2026-12-05T19:05:00.000","returnedAt":"2026-12-05T19:06:00.000","reason":"shortform"},{"leftAt":"2026-12-05T19:10:00.000","returnedAt":"2026-12-05T19:11:00.000","reason":"messenger"},{"leftAt":"2026-12-05T19:20:00.000","returnedAt":"2026-12-05T19:21:00.000","reason":"study_app"}],"breaks":[]}
```

```bash
curl -i http://localhost:8080/api/health
curl -i http://localhost:8080/api/v1/sessions
curl -i -X PUT http://localhost:8080/api/v1/sessions/sample-001 -H "X-Api-Key: <API 키>" -H "Content-Type: application/json" --data-binary @sample.json
curl -i http://localhost:8080/api/v1/sessions -H "X-Api-Key: <API 키>"
```

기대: 200 → 401 → 200(두 번 보내도 한 개) → 1건.

```sql
-- 기대 1
SELECT COUNT(*) FROM study_session WHERE user_id='demo-user' AND id='sample-001';
-- 기대 2
SELECT COUNT(*) FROM distraction_log WHERE user_id='demo-user' AND session_id='sample-001'
  AND returned_at IS NOT NULL AND reason IN ('shortform','messenger','stuck','other');
-- 확인이 끝나면 시험 기록 지우기
DELETE FROM distraction_log WHERE user_id='demo-user' AND session_id='sample-001';
DELETE FROM break_span WHERE user_id='demo-user' AND session_id='sample-001';
DELETE FROM study_session WHERE user_id='demo-user' AND id='sample-001';
```

## 다 됐다 기준

- [ ] PC와 폰 브라우저에서 `http://<EC2 주소>:8080/api/health` 응답
- [ ] 키 없이 목록 요청하면 401
- [ ] 샘플 저장·조회와 SQL 값이 기대대로, 로그에 `url=jdbc:h2` 없음
- [ ] SSH를 끊어도 서버가 켜져 있음
- [ ] (앱 연결 뒤) USB를 뽑은 폰에서 끝낸 공부가 저장되고 이탈 횟수가 같음

앱에 서버 주소와 키를 넣어 빌드하는 일은 제가 코드 쪽에서 해요. 주소나 키가 바뀌면 앱을 다시 빌드해야 하고, EC2를 중지했다 켜면 공개 IP가 바뀔 수 있어요. `http://`는 암호화가 없으니 시연용 기록만 보내요.

## 일정

- 12/11(금)까지 DB 저장·조회가 안 되면 AWS를 멈추고 PC 서버로 시연
- 12/12(토)까지 EC2가 안 되면 PC 서버로 시연, 12/12부터 새 작업 없음
- 발표 뒤 EC2(와 만들었다면 RDS) 정리

## 정리 글

제가 "정리해 줘"라고 하면 비밀값·IP·서버 주소 없이 이 모양으로 써 주세요.

```text
[AWS 진행 정리] 날짜:
- 학교 조건:
- DB(EC2 MySQL / RDS):
- 지금 켜져 있는 것:
- 서버 실행 방법:
- 확인한 것 / 못 한 것:
- 코드 쪽에 전할 것:
- 다음 할 일:
```

## 처음 할 일

1. 이 글을 3~5줄로 요약하고 이상한 점을 말해 주세요.
2. 제가 EC2에서 지금까지 실행한 것이 더 있는지 물어봐 주세요.
3. "올리는 순서" 1번부터 함께 해 주세요.
