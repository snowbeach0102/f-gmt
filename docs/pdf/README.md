# PDF 만드는 법

`docs/집중회복_PRD_v1.0_쉬운설명본.pdf` 는 `docs/pdf/제출본.html` 을 Edge(헤드리스)로 인쇄한 것이다.

1. 앱 화면 그림 만들기 (PC에서 그린 그림이며 실제 폰 화면이 아니다)

   ```bash
   flutter test tool/screenshots_test.dart
   ```

   결과는 `docs/pdf/img/` 에 저장된다.

2. HTML을 PDF로 인쇄하기 (Node 18 이상, Microsoft Edge 필요)

   ```bash
   node tool/print-pdf.js docs/pdf/제출본.html docs/집중회복_PRD_v1.0_쉬운설명본.pdf
   ```

글을 고칠 때는 `제출본.html` 을 고친 뒤 2번만 다시 실행하면 된다.
