# 문서 변경 경과

## 2026-12-21 — 첫 문서 PR 승인

- 사용자가 운영 규칙과 기존 6개 커밋 리뷰를 담은 첫 Draft PR 생성을 승인했다. 개인 TIL은 제외한다. 승인 단계와 최종 병합 권한은 그대로 유지한다.
- 리뷰 문서 작성 완료를 표시했다. API 예시·ERD 산출물 및 변경 파일을 확인했고 실제 DB 동작과 사용자 학습 성과는 검증하지 않았다.

## 2026-12-17 — PR 제안 기준 적용 및 기존 작업 리뷰

- AGENTS.md에 세션 중 PR 제안 시점과 승인 절차를 반영하고 [기존 6개 커밋의 검토 결과](../study/git-pr-baseline-review.md)를 기록했다. DB 분리 방식은 결정하지 않았다.
- API 예시와 ERD 산출물 검사를 실행했다. Spring·DB 동작, 새 세션 적용과 실제 PR·병합은 미검증이다.

## 2026-12-17 — Git 브랜치와 PR 운영 의도 확정

- [사용자 확인 내용](intent/git-pr-workflow.md)을 저장하고 문서 안내·현재 기준·인수인계를 갱신했다. 기존 6개 커밋을 보존하고 종합 리뷰와 실질적인 개선 PR을 진행하기로 했다.
- 주요 작업은 GitHub Flow로 관리한다. 사용자 승인 방식에서 자율 생성으로 전환하려면 별도 동의가 필요하다. 개별 PR 승인은 가정하지 않았다.
- 검증 범위는 합의 내용 대조, 문서 형식과 새 상대 링크 확인이다. 실제 운영 적용, 종합 리뷰, PR 생성과 학습 성과 검증은 남아 있다.

## 2026-12-07 — 로컬 PostgreSQL·Spring 시작 성공 기록

- 사용자 보고 및 공유 로그에 따라 PostgreSQL 17·5432, 프로젝트 계정/DB 생성, 비밀번호 재입력과 DB 이름 오타 수정 후 Spring 시작 성공을 기록했다.
- 근거는 사용자의 `Started FinanceProductRecommendApplication` 로그다. 에이전트 실행 검증·예시 저장/조회·전체 ERD 호환성 검증과 구분한다. 다음 학습은 Flyway 예시 테이블과 저장·조회이며 아직 완료하지 않았다.

## 2026-12-07 — 로컬 PostgreSQL 설치·Spring 연결 학습 의도 확정

- 사용자가 Windows 직접 설치 → 기존 Spring 프로젝트 연결 → 예시 데이터 저장·조회 학습 범위를 명시적으로 확인해 [의도 문서](intent/local-postgresql-spring-learning.md)에 저장했다. 향후 Docker 전환을 준비하되 실제 배포·전체 MVP 구현은 이번 범위 밖이다.
- 기존 프로젝트 파일에서 Spring Boot 4.2.0·Java 21과 JPA·PostgreSQL 드라이버·Flyway 의존성, DB 연결 설정이 없는 application.yaml을 확인했다. 설치 버전·배포 세부 구성·Docker 전환 시점은 확정하지 않았다.
- 사용자 확인 내용과 의도 문서의 목표·대상·완료 기준·제약·제외 범위를 대조했다. 문서 링크·공백 형식 검사는 별도로 수행한다. DB 설치·연결·저장/조회와 실행 호환성은 검증하지 않았다.
- AGENTS.md에 따라 의도·인수인계·현재 기준·문서 진입점만 갱신하고 턴을 종료한다. 구현 계획·서비스 코드·ERD·API는 이번 턴에서 변경하지 않았다.

## 2026-12-04 — 미지원 상품 조건의 보존 대상 정정·방향 확인

- 저장 검토 대상은 고객 요청의 모호함이 아닌 서버 미지원 상품 조건임을 사용자 확인에 따라 [의도 문서](intent/condition-evaluation-and-preferential-rates.md)에 명시했다. 고객 요청 확인에는 기존 질문·제안 테이블을 활용한다.
- 조건별 조회·검토 기록과 당시 추천 표시 결과를 함께 보존하는 방향을 확정했다. 공통 상품 조건의 개선 기록과 개인 추천 이력의 역할을 구분한다.
- 이번 변경은 의도·인수인계 기록이며 API·ERD·DDL 및 서비스 코드는 수정하지 않았다.

## 2026-12-04 — 모호한 조건 제외 요청 확인 원칙

- 고객 요청의 제외 대상·범위가 모호하면 질문으로 확인한 뒤 반영하고 확인 전 기존 조건을 유지하도록 [확정 의도](intent/condition-evaluation-and-preferential-rates.md)와 인수인계에 기록했다.
- 기존 후보·질문 동시 제공 원칙은 유지한다. 이번 변경은 의도 기록이며 API·ERD 수정이나 서비스 동작 검증이 아니다.

## 2026-12-02 — 소규모 운영 기술·비용 검토

- 확정 의도에 따라 공식 기능·요금을 조사하고 대화에서 추천을 제공했다. 추천 후보는 Java 규칙 코드·BigDecimal, Spring Data JPA/명시적 쿼리, Flyway, Spring RestClient·스케줄링, Docker Compose·Caddy, Lightsail 단일 서버, Actuator·외부 감시, pg_dump·서버 밖 백업, GitHub Actions·JUnit·Testcontainers다. 피드백은 기존 웹/API/DB로 구현 가능한 기능으로 설명했다. 도입 승인은 아니다.
- 비용 근거(2026-12-02): [Lightsail 번들](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-bundles.html) Linux IPv4 2GB 월 $12, [스토리지 요금](https://aws.amazon.com/lightsail/pricing/) 5GB/전송 25GB 월 $1 및 스냅샷 $0.05/GB·월. [UptimeRobot](https://uptimerobot.com/pricing/) 무료 5분 간격, [GitHub Actions](https://docs.github.com/en/billing/concepts/product-billing/github-actions) 포함 사용량 내 이용을 후보로 삼았다. 무료 체험 할인은 기본 예산에 넣지 않았다.
- AI 가격 계산 예시는 [Gemini 공식 요금](https://ai.google.dev/gemini-api/docs/pricing)의 2.5 Flash-Lite 표준 입력 $0.10/백만 토큰, 출력 $0.40/백만 토큰을 사용한다. 입력 500만·출력 100만 토큰은 $0.90이며 모델 채택·예상 사용량 확정·품질 검증을 의미하지 않는다. 상품 정제·재시도·근거 검색 비용은 별도 고려가 필요하다.
- 추천 한계: 2GB 서버의 적정성은 미측정, 앱/DB 동시 중단 가능, DB 복구와 백업 보존량 확인 필요, 원화 합계는 환율·세금·도메인·AI 사용량에 따라 변동한다. 월 1만 원보다 3만 원에 가까운 예산이 현실적인 후보라는 판단이며 상한 보장이 아니다.
- 기능 근거: [BigDecimal](https://docs.oracle.com/en/java/javase/25/docs/api/java.base/java/math/BigDecimal.html), [Spring Data JPA](https://docs.spring.io/spring-data/jpa/reference/jpa/query-methods.html), [Flyway 연동](https://docs.spring.io/spring-boot/how-to/data-initialization.html), [REST 클라이언트](https://docs.spring.io/spring-framework/reference/integration/rest-clients.html), [스케줄링](https://docs.spring.io/spring-framework/reference/integration/scheduling.html), [Compose](https://docs.docker.com/compose/), [Caddy HTTPS](https://caddyserver.com/docs/automatic-https), [Actuator](https://docs.spring.io/spring-boot/reference/actuator/endpoints.html), [CSRF](https://docs.spring.io/spring-security/reference/servlet/exploits/csrf.html), [pg_dump](https://www.postgresql.org/docs/current/app-pgdump.html), [Testcontainers](https://java.testcontainers.org/modules/databases/postgres/), [JUnit](https://docs.junit.org/6.1.3/overview.html), [pgvector](https://github.com/pgvector/pgvector).
- 검증 범위: 공식 문서와 기존 요구사항을 대조한 적합성 검토, 변경 문서 형식 검사. 참고 문서 표기는 Java 25, Boot 4.2.0, Framework 7.1.0, Security 7.2.0, Data JPA 4.2.0, PostgreSQL 19, JUnit 6.1.3이며 채택 버전은 아니다. 실제 배포·메모리/부하 시험·복구 시험·AI 품질 평가·결제는 수행하지 않았다. API·ERD·코드와 운영 정책은 변경하지 않았다.

## 2026-12-02 — 소규모 실제 운영 기술 검토 의도 확정

- 사용자 최종 확인에 따라 [운영 기술 검토 의도](intent/small-service-operations-stack-review.md)를 저장하고 docs 안내·현재 기준·인수인계에 연결했다.
- 지인·소규모 방문자의 사용과 피드백, 장애 확인·백업·보안·유지보수 학습, 서버·DB·AI API 등을 합쳐 월 1만~3만 원 목표를 기록했다. 더 저렴한 구성을 선호한다.
- 배포·계산/조건 판정·AI 연동·수집·테스트·운영·피드백 기술의 역할·근거·한계·비용과 도입 필요 시점을 설명하는 검토 범위를 확정했다. 공급자·기술 구성·버전·정책은 확정하지 않았다.
- 검증 범위: 사용자 확인 내용과 의도 문서 대조, 추가 링크 대상과 문서 형식 확인. 가격 조사·기술 추천·배포·구현·서비스 실행 검증은 이번 턴에 수행하지 않았다.

## 2026-12-02 — 세 기술의 서비스 적합성 검토

- 확정 의도에 따라 요구사항·논리 아키텍처·참조 DDL과 공식 문서를 대조했다. React의 상태 기반 화면, Spring의 HTTP API·트랜잭션·권한 처리, PostgreSQL의 관계 제약·정확한 소수·JSON 지원을 서비스 요구와 연결해 대화에서 설명했다.
- 현재 요구에서 교체가 필요한 뚜렷한 부적합 요소는 찾지 못했다는 판단이다. 학습 목적과 기술적 근거를 구분하며 상태 동기화, AI 실패와 저장 경계, 이력 보존, JSON 검증은 별도 설계 책임임을 명시했다. 추가 기술·세부 버전·정책을 채택하지 않았다.
- 공식 문서 확인일 2026-12-02. 확인 페이지 표기: React 19.3, Spring Boot 4.2.0, Framework 7.1.0, Security 7.2.0, PostgreSQL 19. 구현 버전 선택을 의미하지 않는다.
- 근거: [React 상태 관리](https://react.dev/learn/managing-state), [React 앱 구성의 한계](https://react.dev/learn/build-a-react-app-from-scratch), [Spring Boot 웹 API](https://docs.spring.io/spring-boot/reference/web/servlet.html), [Spring 트랜잭션](https://docs.spring.io/spring-framework/reference/data-access/transaction/declarative.html), [Spring 요청 권한](https://docs.spring.io/spring-security/reference/servlet/authorization/authorize-http-requests.html), [PostgreSQL 제약](https://www.postgresql.org/docs/current/ddl-constraints.html), [숫자](https://www.postgresql.org/docs/current/datatype-numeric.html), [JSON](https://www.postgresql.org/docs/current/datatype-json.html).
- 검증 범위: 문서 기반 적합성 검토와 변경 문서 형식 확인. 서비스 실행·성능·동시성·실제 DB 서버·AI 정확도는 검증하지 않았고 기존 DB 검사도 재실행하지 않았다. API·ERD·코드는 변경하지 않았다.

## 2026-12-02 — 학습 목적 기술 스택 검토 의도 확정

- 사용자 최종 확인에 따라 [기술 스택 검토 의도](intent/learning-stack-fit-review.md)를 저장하고 docs 안내·현재 기준·인수인계에 연결했다.
- React·Spring Boot·PostgreSQL을 학습 목적으로 우선 유지하되 요구사항에 따른 적합성·한계·대안을 솔직하게 설명하는 검토 범위를 확정했다. 기술 채택·추가 기술·세부 버전을 새로 확정하지 않았다.
- 검증 범위는 사용자 확인 내용과 의도 문서의 대조, 추가한 상대 링크와 문서 형식 확인이다. 기술 적합성 조사·실행 검증, ERD·API 수정과 구현은 수행하지 않았다.

## 2026-12-02 — 조건 판정·우대금리 표시 의도 확정

- interview-me 최종 요약에 대한 사용자 확인을 받아 [확정 의도](intent/condition-evaluation-and-preferential-rates.md)를 저장하고 현재 기준·인수인계에 연결했다.
- 가입 불가와 우대 제외 구분, 미확인 후보와 질문 동시 제공, 금리 구성·추가 가능 혜택 표시, AI 정제·서버 비교·미지원 조건 보완, 과거 표시 결과 보존을 기록했다.
- 이번 변경은 의도와 상태 기록이다. API·ERD·DDL 수정, 구현 계획·코드 작성, 서비스 검증은 수행하지 않았다. 구체 저장 구조·자동 검사 기준 등 남은 결정은 별도로 표시했다.

## 2026-12-02 — 모든 작업의 불확실성·분기 사전 확인

- 사용자 지시에 따라 AGENTS.md에 작업 도중 발견되는 불확실성과 선택 분기까지 interview-me 적용 범위로 명시했다. 미확정 표시로 확인을 대신하지 않고, 의도 확정 후 저장·턴 종료 규칙을 유지한다.
- 인수인계에 unconfirmed_conditions의 H02 보존 구조 누락과 P03 의미 혼용을 미해결 사항으로 기록했다. 이번 변경은 작업 규칙과 상태 기록이며 API·ERD 수정 또는 전체 설계 검증이 아니다.

## 2026-12-01 — API 요약과 문서 분류

- 사용자 확인 [의도](intent/api-summary-and-docs-organization.md)에 따라 기존 외부 API 24개의 메서드·URL·입력·가상 응답을 [API 요약](API_요약.md)으로 작성했다. 내부 계약에 외부 URL을 추가하지 않았다. 구현·스키마·미확정 정책은 변경하지 않았다.
- docs에 현재 기획·행동·API·아키텍처·ERD 원본을 유지하고 README와 현재 기준을 추가했다. ERD 생성 원본·템플릿·그림·검사 자료를 함께 유지한다.
- 학습 해설 2개는 study로, 정제/토큰 조사와 관련 스크립트·JSON 5개는 study/research로, 이전 기획·설계·SVG 3개는 study/tmp로 이동했다. [이동 기록](../study/tmp/document-moves.json)에 대응 관계를 남겼다.
- 누적 인수인계를 [정리 전 보존본](../study/tmp/handoff_2026-12-01_정리전.md)에 보존하고 현재 handoff를 압축했다. AGENTS.md에 문서 분류·경과 기록 규칙을 추가했다.
- 사용자 ERD 학습 문서 편집과 기존 TIL을 보존했다. 이동 관련 상대 링크와 다른 PC의 절대 이미지 경로를 수정했다. 기존 누락 이미지 2개는 보존본 안내에 기록했다.
- 문서 검증: API 24개 메서드·경로 일치, JSON 예시 32개 파싱, 로컬 문서 링크·이동 파일 10개 존재·비문서 해시 일치를 확인했다. 기존 누락 이미지 2개는 원래 경로를 남긴 안내로 바꿨다. 서비스 실행·DB 검사·외부 연동 테스트는 이번 범위가 아니다.

이전 작업 경과는 정리 전 인수인계에 있다. 다음 변경부터 날짜, 변경 내용, 결정/가정 구분, 관련 문서, 검증·미검증 범위를 간단히 추가한다.

추가 확인: 기존 ERD 산출물 검사(`validate_artifacts.py`)와 `git diff --check` 통과. 테이블·그림·참조 DDL 해시를 확인했으며 기존 24개 DB 검사 자체를 재실행하지 않았다.


## 2026-12-07 — 중단된 조건 판정 API·ERD 보완 완료

- 사용자 승인한 의도를 반영해 공통 상품 조건·검토, 개인별 조건 판정 3개 테이블을 추가했다. 기존 후보에 표시 스냅샷·명세 버전·그룹을, 확정 조건에 우대 제외 선호를 추가했다. 고객의 모호한 요청은 기존 제안·질문 테이블을 유지한다.
- P03 공개 조건과 H02 당시 개인 판정을 분리하고, C03 안내 답변 참조와 C05/H04 우대 제외 변경을 문서화했다. API URL 24개는 유지한다. 상세 계약·요약 JSON·DDL·ERD 원본/그림·현재 기준·인수인계를 갱신했다.
- 요구사항 검증: PGlite 0.6.0 메모리 PostgreSQL에서 35개 제약·연결 시나리오 검사 통과. 신규 참조 소속, 미래 우대 적용 거부, 표시 구조, 후속 검토 시 과거 값 유지, 개인 삭제와 공개 자료 보존을 확인했다. 애플리케이션이 실제 요청에 이 쓰기 절차를 따르는지는 구현 전이다.
- 형식·예시 검증: JSON 34개 파싱, 외부 API 24개 경로 일치, 예시 조건 참조·가산 금리 검사를 통과했다. 생성 스키마 40테이블·382컬럼·64FK와 PNG 15개·SVG XML·ERD 링크·SQL 해시를 대조했고 `git diff --check`가 통과했다. DB 실행 결과는 validation-results.json에 기록했다.
- 남은 결정: 상품군별 연산·AI 자동 공개/실패 정책·후보 수/순위·알림 채널. 기존 요청 복구·메시지와 추천 연결·0건 사유 영구 저장 공백도 별도다. 서비스 구현·실수집·AI 정확도·운영 배포는 수행하지 않았다.
