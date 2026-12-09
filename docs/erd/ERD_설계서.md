# AI 금융상품 추천 서비스 ERD·컬럼 정의서

최종 설계 갱신: **2026-12-07 (한국 시간)**. 기존 공식 문서 확인일: 2026-11-26; 조건 저장 계약 근거 확인일: 2026-12-04.

[조건 판정·금리 표시·과거 복원 계약](../조건_판정_저장_계약.md)에 신규 테이블과 API 저장 경로를 정의했다.

이 문서는 [행동별 데이터 정의](../서비스_행동별_데이터_출처_처리결과.md)를 테이블·컬럼·관계·제약조건으로 옮긴 설계안이다. 첨부 예시의 **키 / 한글명 / 컬럼 / 자료형 / NULL / 기본값 / 설명** 형식으로 작성했다. 기존 [추천 설계 초안](../../study/tmp/적금_추천_설계_초안.md)에서 수집 범위·실행·페이지, 확정 조건 버전·질문, RAG 문서·실행별 인용을 구체화했다. 기존 초안을 자동으로 교체하거나 운영 DB에 적용한 것은 아니다.

## 설계 범위와 읽는 순서

- **PostgreSQL 19 기준 참조 설계**다. PostgreSQL 19 공식 문서에서 제약조건·자료형을 확인했으며 실제 DB·프레임워크 선택을 확정하지 않는다.
- 현재 시나리오의 로그인 회원 상담과 **OAuth/OIDC 소셜 로그인 전용**을 기준으로 한다. 제공자는 미정이다. 비회원·자체 비밀번호 로그인·장기 사용자 선호·알림·보유 계약 진단·직접 금융 거래·운영자 화면은 범위 밖이다. [OAuth 변경 설계](OAuth_로그인_설계.md)에 계정 연결·검증·이전 방침을 정리했다.
- 예금·적금·대출 4종은 현재 MVP 상품이다. 연금저축 테이블은 기존에 검토한 **확장 영역**이며 배포 범위를 변경하지 않는다.
- 회원 표만 그린 스크린샷은 형식 참고다. 닉네임 UNIQUE·고정 길이 비밀번호 해시 등은 그대로 복제하지 않고 이 서비스의 요구에 맞춰 설계했다.
- 먼저 관계 개요를 보고, 6개 상세 표 이미지에서 컬럼을 확인한 다음 이 문서의 제약·삭제 정책을 읽는다. 모든 실제 FK는 하단 목록과 [schema.sql](schema.sql)에 있다.

![ERD 관계 개요](00-overview.png)

[확대·편집용 관계 개요 SVG](00-overview.svg)

**실제 테이블 연결선:** [전체 40개 테이블·64개 FK 관계도 SVG](07-full-relations.svg). 그림이 크므로 영역별 관계도부터 읽어도 된다. 선의 방향은 부모 → 자식이고, 초록은 CASCADE, 회색은 RESTRICT, 주황 점선은 지연 NO ACTION이다. `1 / 0..1 / 0..N`은 FK와 유일성으로 표현 가능한 관계의 최대 범위이며 부모에 자식이 반드시 있어야 함을 보장하지 않는다.

| 산출물 | 용도 |
|---|---|
| 이 문서 | 전 컬럼 정의·NOT NULL·기본값·UNIQUE·CHECK·FK·삭제 정책과 설계 이유 |
| `01`~`06` 상세 SVG·PNG | 첨부 표 형식의 확대 가능한 테이블별 ERD |
| [schema.sql](schema.sql) | 같은 메타데이터에서 생성한 PostgreSQL DDL; 실제 서비스에 미적용 |
| [schema.json](schema.json) | 컬럼·제약·FK의 기계 판독용 정의 |
| [전체 관계도 DOT](07-full-relations.dot) | Graphviz 등에서 다시 편집·배치할 수 있는 관계 원본 |
| [검증 결과](validation-results.json) | 수행한 스키마 검사 범위와 결과; 상세 한계는 이 문서 마지막 절 |

## 표기와 공통 자료형

| 표기·자료형 | 의미·선택 이유 |
|---|---|
| PK | 기본키. 행을 유일하게 식별하고 NULL을 허용하지 않는다. 복합 PK면 표시된 컬럼의 조합이다. |
| FK | 외래키. 다른 행을 실제로 참조하며, 복합 FK로 같은 상담·상품 버전 소속까지 제한한다. |
| UQ / UNIQUE | 중복 금지. 컬럼 옆 UQ는 관련 유일 제약 참여를 표시하며 **정확한 조합은 테이블 제약**을 읽어야 한다. |
| NOT NULL | 필수 값. 미공시 금융 값은 원칙적으로 NULL을 유지하고 0이나 빈 문자열을 기본값으로 넣지 않는다. |
| IDENTITY | `BIGINT GENERATED ALWAYS AS IDENTITY`. DB가 ID를 발급하며 PK는 별도로 지정한다. |
| now() | 표 이미지에서 CURRENT_TIMESTAMP를 짧게 표현했다. 기본값은 INSERT 시 적용되며 UPDATE 때 자동 갱신하지 않는다. |
| NUMERIC(20,0) | 원화 금액의 정확한 정수 저장. 원천 단위·한도 의미는 실응답으로 검증한다. |
| NUMERIC(9,5) | 금리의 정확한 십진수. 3.5는 연 3.5%로 정의한다. 최고 우대금리를 기본금리에 더하지 않는다. |
| TIMESTAMPTZ | 실제 사건의 절대 시각. 한국 시간 표시는 애플리케이션에서 변환한다. 시간대 없는 외부 시각은 확인 전 별도로 보존한다. |
| TEXT / VARCHAR | 외부 코드와 외부 계정 ID의 앞자리 0·대소문자·변동 길이를 보존한다. 소셜 로그인 전용이므로 비밀번호 해시는 저장하지 않는다. |
| JSONB | 출처별 원문, 복잡한 조건·계산 가정·AI 출력. 주요 식별자·FK·금액·기간을 무조건 JSON에 숨기지 않는다. 구조 버전과 서버 스키마 검사가 필요하다. |

`CHECK`는 행 안에서 비교 가능한 값에 사용한다. ‘이 실행이 모든 페이지를 성공했는가’, ‘문장 해석이 의미적으로 맞는가’처럼 다른 행이나 외부 사실에 의존하는 판정은 CHECK만으로 해결하지 않는다.

공식 근거: [PostgreSQL 19 제약조건](https://www.postgresql.org/docs/19/ddl-constraints.html), [정확한 숫자 자료형](https://www.postgresql.org/docs/19/datatype-numeric.html), [날짜·시각](https://www.postgresql.org/docs/19/datatype-datetime.html), [Identity](https://www.postgresql.org/docs/19/ddl-identity-columns.html), [부분 인덱스](https://www.postgresql.org/docs/19/indexes-partial.html).


## 테이블 목록

| 영역 | 테이블 | 한글명 | 역할 |
|---|---|---|---|
| 수집 실행과 페이지 | `collection_scopes` | 수집 범위 | 동일 범위의 정상 수집본끼리 비교하기 위한 기준 |
| 수집 실행과 페이지 | `collection_runs` | 수집 실행 | 한 수집 범위의 전체 페이지 수집·검토·공개 상태 |
| 수집 실행과 페이지 | `collection_pages` | 페이지 요청·원문 | 실패·재시도까지 포함한 페이지별 요청과 원문 기록 |
| 상품·버전·등재 상태 | `institutions` | 금융회사 | 출처별 금융회사 코드와 이름 |
| 상품·버전·등재 상태 | `products` | 상품 식별 | 상품의 지속적인 식별 정보; 조건은 버전 테이블에 저장 |
| 상품·버전·등재 상태 | `product_versions` | 상품 조건 버전 | 기본 조건과 전체 옵션 집합의 변경을 보존하는 불변 버전 |
| 상품·버전·등재 상태 | `product_options` | 버전별 상품 옵션 | 같은 상품의 기간·상환·금리 방식 또는 관측 단위를 분리 |
| 상품·버전·등재 상태 | `collection_observations` | 수집별 상품 관측 | 수집 실행에서 실제로 발견한 상품과 조건 버전 |
| 상품·버전·등재 상태 | `scope_product_states` | 범위별 현재 등재 상태 | 승인된 정상 수집을 기준으로 갱신하는 현재 상태 |
| 상품·버전·등재 상태 | `product_channels` | 공식 가입·상담 경로 | 공시 가입방법과 별개로 검토한 공식 채널 |
| 상품군별 조건과 금리 | `savings_product_terms` | 예·적금 기본 조건 | 예금·적금 상품 버전의 가입·우대·한도 원문 |
| 상품군별 조건과 금리 | `savings_option_terms` | 예·적금 옵션 금리 | 기간별 금리와 적립 방식을 정확한 십진수로 보존 |
| 상품군별 조건과 금리 | `loan_product_terms` | 대출 기본 조건 | 대출군별 제공 범위를 구분해 문장 조건 보존 |
| 상품군별 조건과 금리 | `loan_option_terms` | 대출 옵션 금리 | 담보·상환·금리 방식별 범위 금리 |
| 상품군별 조건과 금리 | `credit_rate_points` | 점수 구간별 금리 | 신용·사업자의 금리 지표와 신용 구간을 행으로 저장 |
| 상품군별 조건과 금리 | `pension_product_terms` | 연금저축 기본 조건(확장) | 별도 출처의 유형·판매·보장·수수료 구조 |
| 상품군별 조건과 금리 | `pension_metrics` | 연금 관측 지표(확장) | 관측 수익률·수수료·적립금을 금리와 분리 |
| 상품군별 조건과 금리 | `pension_insurance_terms` | 연금보험 공시 조건(확장) | 관측 수익률과 보험 공시·보증이율을 분리 |
| AI 정제와 RAG 근거 | `normalization_results` | AI 문장 정제 실행 | 공개 상품 문장만 처리한 정제 결과와 비용·검사 기록 |
| AI 정제와 RAG 근거 | `product_normalizations` | 버전과 정제 결과 연결 | 변경 없는 문장 정제 결과를 여러 공시 버전에 재사용 |
| AI 정제와 RAG 근거 | `rag_documents` | 상품 버전별 근거 문서 | 공시 원문 및 실제 확보한 공식 설명서의 불변 버전 |
| AI 정제와 RAG 근거 | `rag_chunks` | 근거 문단 | 검색 가능한 원문 구간과 외부 인덱스 참조 |
| 회원·OAuth·상담·조건·질문 | `users` | 회원 | 서비스 내부 회원과 상담 소유자; 외부 로그인 계정과 분리 |
| 회원·OAuth·상담·조건·질문 | `oauth_providers` | 로그인 제공자 설정 | 검토된 로그인 제공자와 계정 식별 네임스페이스; 공통 설정 |
| 회원·OAuth·상담·조건·질문 | `oauth_accounts` | 외부 로그인 계정 | 검증된 외부 계정을 서비스 회원에 연결 |
| 회원·OAuth·상담·조건·질문 | `consultations` | 상담 | 한 사용자의 목적별 대화와 현재 적용 조건의 기준 |
| 회원·OAuth·상담·조건·질문 | `consultation_messages` | 상담 메시지 | 질문·답변을 복원하는 대화 원문과 순서 |
| 회원·OAuth·상담·조건·질문 | `condition_versions` | 확정 조건 버전 | 현재 조건과 과거 입력을 분리하는 불변 조건 버전 |
| 회원·OAuth·상담·조건·질문 | `condition_bank_rules` | 조건별 은행 선호 | 은행 제외·선호·필수 조건을 금융회사 FK로 연결 |
| 회원·OAuth·상담·조건·질문 | `condition_proposals` | 미확정 조건 제안 | AI의 조건 변경 제안; 현재 조건을 덮어쓰지 않음 |
| 회원·OAuth·상담·조건·질문 | `clarification_questions` | 확인 질문 | 질문·선택지와 사용자 답변을 같은 상담에서 연결 |
| 추천 실행·후보·설명 근거 | `recommendations` | 추천 실행 | 0건·실패까지 기록하는 조건 기반 비교 실행 |
| 추천 실행·후보·설명 근거 | `recommendation_sources` | 추천에 사용한 수집본 | 여러 수집 범위·0건 추천에도 당시 검색 대상 수집본 보존 |
| 추천 실행·후보·설명 근거 | `recommendation_items` | 추천 후보 | 표시 후보와 당시 금리·조건·계산·추천 이유 |
| 추천 실행·후보·설명 근거 | `retrieval_evidence` | 실행별 검색 근거 | 모델에 실제 전달한 근거 구절과 검색 순서 보존 |
| 추천 실행·후보·설명 근거 | `recommendation_claims` | 추천 설명의 주장 | 설명 문장별 근거·수치·검사 결과를 구분 |
| 추천 실행·후보·설명 근거 | `claim_evidence` | 주장과 원문 근거 연결 | 주장별 여러 근거와 같은 추천·후보 소속 강제 |
| AI 정제와 RAG 근거 | `product_conditions` | 정제된 상품 조건 | 상품 버전·정제 실행별 불변 조건; 미지원 조건도 원문으로 보존 |
| AI 정제와 RAG 근거 | `product_condition_reviews` | 미지원 상품 조건 검토 이력 | AI 보완·자동 검사·사람 후속 검토·규칙 반영을 공개 조건에 연결 |
| 추천 실행·후보·설명 근거 | `recommendation_condition_evaluations` | 추천 당시 조건별 판정 | 조건별 조회·검토용 개인 판정; 당시 근거와 안내 보존 |

## 수집 실행과 페이지

![수집 실행과 페이지](./01-collection.png)

[확대·편집용 표 SVG](./01-collection.svg) · [실제 FK 연결선 관계도](./01-collection.relations.svg)


### collection_scopes — 수집 범위

동일 범위의 정상 수집본끼리 비교하기 위한 기준

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 수집 범위 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 내부 식별자 |
| UQ | 범위 키 | `scope_key` | `TEXT` | NOT NULL | `없음` | 출처·상품군·권역·필터·기간을 정규화한 식별값 |
| — | 출처 | `source_key` | `VARCHAR(40)` | NOT NULL | `없음` | FINLIFE 또는 연금 엔드포인트 식별 |
| — | 상품군 | `product_type` | `VARCHAR(24)` | NOT NULL | `없음` | 7개 상품군 코드 |
| — | 권역 | `region_key` | `TEXT` | NOT NULL | `없음` | 미적용은 ALL; 출처별 코드를 문자열로 보존 |
| — | 조회 기간 키 | `period_key` | `TEXT` | NOT NULL | `없음` | CURRENT 또는 YYYY-Qn 등 수집 범위 |
| — | 요청 조건 | `request_template` | `JSONB` | NOT NULL | `'{}'::jsonb` | 인증키를 제외한 필터·요청 조건 |
| — | 수집 사용 | `enabled` | `BOOLEAN` | NOT NULL | `true` | 09:00 스케줄은 서버 운영 설정 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 절대 시각; 화면에서 한국 시간으로 표시 |

**테이블 제약·인덱스**

- `UNIQUE (scope_key)`
- `CHECK (jsonb_typeof(request_template) = 'object')`
- `CHECK (product_type IN ('DEPOSIT', 'SAVING', 'MORTGAGE', 'JEONSE', 'CREDIT', 'BUSINESS_LOAN', 'PENSION'))`
- 같은 상품을 포함하는 범위가 겹치면 미등재를 전역 판매 종료로 합치지 않는다. 범위별 현재 상태를 관리한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### collection_runs — 수집 실행

한 수집 범위의 전체 페이지 수집·검토·공개 상태

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 수집 실행 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 범위별 실행 식별자 |
| FK | 수집 범위 | `scope_id` | `BIGINT` | NOT NULL | `없음` | collection_scopes 참조 |
| — | 작업 상태 | `status` | `VARCHAR(20)` | NOT NULL | `'RUNNING'` | RUNNING / SUCCEEDED / FAILED / REVIEW |
| — | 예상 페이지 수 | `expected_pages` | `INTEGER` | 허용 | `없음` | 첫 응답 이후 알 수 있음; 무페이지 API는 규칙으로 정의 |
| — | 원천 전체 건수 | `expected_records` | `INTEGER` | 허용 | `없음` | 상품 수인지 옵션 수인지 출처별 검증 |
| — | 수집 검사 결과 | `validation_report` | `JSONB` | NOT NULL | `'{}'::jsonb` | 누락·중복·건수 변화·검토 사유 |
| — | 공개 상태 | `publication_status` | `VARCHAR(20)` | NOT NULL | `'HOLD'` | HOLD / PUBLISHED / REJECTED |
| — | 파서 버전 | `parser_version` | `TEXT` | NOT NULL | `없음` | 출처별 변환 규칙 버전 |
| — | 시작 시각 | `started_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 실행 시작 |
| — | 종료 시각 | `finished_at` | `TIMESTAMPTZ` | 허용 | `없음` | 완료·실패 후 기록 |
| — | 공개 시각 | `published_at` | `TIMESTAMPTZ` | 허용 | `없음` | 추천용 수집본 승인 시각 |

**테이블 제약·인덱스**

- `UNIQUE (id, scope_id)`
- `CHECK (status IN ('RUNNING', 'SUCCEEDED', 'FAILED', 'REVIEW'))`
- `CHECK (publication_status IN ('HOLD', 'PUBLISHED', 'REJECTED'))`
- `CHECK (expected_pages IS NULL OR expected_pages >= 0)`
- `CHECK (expected_records IS NULL OR expected_records >= 0)`
- `CHECK (finished_at IS NULL OR finished_at >= started_at)`
- `CHECK (publication_status <> 'PUBLISHED' OR (status = 'SUCCEEDED' AND published_at IS NOT NULL AND finished_at IS NOT NULL))`
- `CHECK (jsonb_typeof(validation_report) = 'object')`
- `FK (scope_id) → collection_scopes (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 조회/중복 제한 인덱스: `(scope_id, started_at DESC)`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### collection_pages — 페이지 요청·원문

실패·재시도까지 포함한 페이지별 요청과 원문 기록

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 요청 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 각 재시도는 별도 행 |
| FK | 수집 실행 | `run_id` | `BIGINT` | NOT NULL | `없음` | collection_runs 참조 |
| UQ | 요청 페이지 | `page_no` | `INTEGER` | NOT NULL | `없음` | 페이지 없는 출처는 내부적으로 1 사용 |
| UQ | 시도 번호 | `attempt_no` | `INTEGER` | NOT NULL | `1` | 동일 실행·페이지의 재시도 번호 |
| — | 요청 상태 | `status` | `VARCHAR(20)` | NOT NULL | `'RUNNING'` | RUNNING / VALID / FAILED / REVIEW |
| — | HTTP 상태 | `http_status` | `SMALLINT` | 허용 | `없음` | 타임아웃이면 NULL |
| — | API 오류 코드 | `api_error_code` | `TEXT` | 허용 | `없음` | 원천 코드; HTTP 200만으로 성공 아님 |
| — | 응답 페이지 | `response_page_no` | `INTEGER` | 허용 | `없음` | 실제 받은 페이지 |
| — | 최대 페이지 | `max_page_no` | `INTEGER` | 허용 | `없음` | 응답 원문과 함께 보존 |
| — | 수신 상품 수 | `record_count` | `INTEGER` | 허용 | `없음` | baseList 등의 행 수; 옵션 수와 분리 |
| — | 원문 해시 | `payload_hash` | `CHAR(64)` | 허용 | `없음` | 원문 무결성 비교용 SHA-256 |
| — | 원문 JSON | `raw_payload` | `JSONB` | 허용 | `없음` | JSON을 해석한 경우; 실패 HTML은 raw_body |
| — | 원문 문자열 | `raw_body` | `TEXT` | 허용 | `없음` | 파싱 전 문자열; 키·민감 헤더 저장 금지 |
| — | 오류 요약 | `error_summary` | `TEXT` | 허용 | `없음` | 비밀값 제거한 오류 |
| — | 요청 시각 | `requested_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 최초 요청·재시도 구분 |
| — | 응답 시각 | `received_at` | `TIMESTAMPTZ` | 허용 | `없음` | 미수신이면 NULL |

**테이블 제약·인덱스**

- `UNIQUE (run_id, page_no, attempt_no)`
- `UNIQUE (id, run_id)`
- `CHECK (page_no > 0)`
- `CHECK (attempt_no > 0)`
- `CHECK (status IN ('RUNNING', 'VALID', 'FAILED', 'REVIEW'))`
- `CHECK (http_status IS NULL OR http_status BETWEEN 100 AND 599)`
- `CHECK (record_count IS NULL OR record_count >= 0)`
- `CHECK (status <> 'VALID' OR raw_payload IS NOT NULL)`
- `CHECK (payload_hash ~ '^[0-9a-f]{64}$')`
- `FK (run_id) → collection_runs (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 상태별 필수 필드와 요청/응답 페이지 일치·전체 페이지 완전성은 출처별 서버 검사로 승인한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

## 상품·버전·등재 상태

![상품·버전·등재 상태](./02-catalog.png)

[확대·편집용 표 SVG](./02-catalog.svg) · [실제 FK 연결선 관계도](./02-catalog.relations.svg)


### institutions — 금융회사

출처별 금융회사 코드와 이름

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 금융회사 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 공통 내부 식별자 |
| UQ | 출처 | `source_key` | `VARCHAR(40)` | NOT NULL | `없음` | 출처별 코드 공간 |
| UQ | 외부 회사 코드 | `external_code` | `TEXT` | NOT NULL | `없음` | 앞자리 0 보존; 연금은 검토된 내부 매핑 키 사용 가능 |
| — | 금융회사명 | `name` | `TEXT` | NOT NULL | `없음` | 현재 표시명 |
| — | 식별 확인 상태 | `identity_status` | `VARCHAR(20)` | NOT NULL | `'UNVERIFIED'` | UNVERIFIED / VERIFIED; 이름만으로 출처 간 병합 금지 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 내부 기록 |

**테이블 제약·인덱스**

- `UNIQUE (source_key, external_code)`
- `UNIQUE (id, source_key)`
- `CHECK (identity_status IN ('UNVERIFIED', 'VERIFIED'))`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### products — 상품 식별

상품의 지속적인 식별 정보; 조건은 버전 테이블에 저장

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 상품 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 추천·근거의 공통 식별자 |
| FK | 금융회사 | `institution_id` | `BIGINT` | NOT NULL | `없음` | 출처가 같은 회사와 연결 |
| FK | 출처 | `source_key` | `VARCHAR(40)` | NOT NULL | `없음` | institutions와 복합 FK |
| UQ | 상품군 | `product_type` | `VARCHAR(24)` | NOT NULL | `없음` | 예금·적금·대출 4종·연금저축 |
| UQ | 외부 상품 키 | `external_key` | `TEXT` | NOT NULL | `없음` | 공식 상품코드 또는 수동 검토한 출처별 키 |
| — | 식별 확인 상태 | `identity_status` | `VARCHAR(20)` | NOT NULL | `'UNVERIFIED'` | 실응답 식별 검증 전 추천 공개 보류 |
| — | 최초 발견 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 미등재라도 행 삭제하지 않음 |

**테이블 제약·인덱스**

- `UNIQUE (institution_id, source_key, product_type, external_key)`
- `CHECK (product_type IN ('DEPOSIT', 'SAVING', 'MORTGAGE', 'JEONSE', 'CREDIT', 'BUSINESS_LOAN', 'PENSION'))`
- `CHECK (identity_status IN ('UNVERIFIED', 'VERIFIED'))`
- `FK (institution_id, source_key) → institutions (id, source_key) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### product_versions — 상품 조건 버전

기본 조건과 전체 옵션 집합의 변경을 보존하는 불변 버전

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 상품 버전 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 과거 추천이 직접 참조 |
| FK | 상품 | `product_id` | `BIGINT` | NOT NULL | `없음` | products 참조 |
| UQ | 버전 번호 | `version_no` | `INTEGER` | NOT NULL | `없음` | 상품별 1부터 증가 |
| — | 내용 해시 | `content_hash` | `CHAR(64)` | NOT NULL | `없음` | 기본 정보·전체 옵션·시점의 정규화 해시 |
| — | 파서 버전 | `parser_version` | `TEXT` | NOT NULL | `없음` | 파서 변경 시 같은 원문도 재변환 가능 |
| — | 상품명 | `name` | `TEXT` | NOT NULL | `없음` | 당시 표시명 |
| — | 공시월 | `disclosure_month` | `CHAR(6)` | 허용 | `없음` | 원천 YYYYMM; 없는 출처는 NULL |
| — | 공시 시작일 | `disclosure_start_on` | `DATE` | 허용 | `없음` | 개인 가입일이 아님 |
| — | 공시 종료일 | `disclosure_end_on` | `DATE` | 허용 | `없음` | 실제 판매 종료를 자동 단정하지 않음 |
| — | 기준일 | `source_as_of` | `DATE` | 허용 | `없음` | 연금 기준 분기 등은 원문에도 보존 |
| — | 원천 제출 시각 | `source_submitted_at` | `TIMESTAMP` | 허용 | `없음` | 원천 시간대 확인 전 절대 시각으로 임의 해석 금지 |
| — | 기본 원문 | `base_payload` | `JSONB` | NOT NULL | `없음` | 상품별 base 정보; 변환 전 값 보존 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 변경 없는 매일 수집은 기존 버전 재사용 |

**테이블 제약·인덱스**

- `UNIQUE (product_id, version_no)`
- `UNIQUE (product_id, content_hash, parser_version)`
- `UNIQUE (id, product_id)`
- `CHECK (version_no > 0)`
- `CHECK (jsonb_typeof(base_payload) = 'object')`
- `CHECK (disclosure_month IS NULL OR disclosure_month ~ '^[0-9]{4}(0[1-9]|1[0-2])$')`
- `CHECK (disclosure_end_on IS NULL OR disclosure_start_on IS NULL OR disclosure_end_on >= disclosure_start_on)`
- `CHECK (content_hash ~ '^[0-9a-f]{64}$')`
- `FK (product_id) → products (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### product_options — 버전별 상품 옵션

같은 상품의 기간·상환·금리 방식 또는 관측 단위를 분리

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 옵션 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 해당 상품 버전 내 비교 단위 |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | product_versions 참조 |
| UQ | 옵션 키 | `option_key` | `TEXT` | NOT NULL | `없음` | 기간·방식 등으로 구성; 금리·수집일을 키에 넣지 않음 |
| — | 옵션 유형 | `option_kind` | `VARCHAR(24)` | NOT NULL | `없음` | SAVINGS / LOAN / CREDIT / PENSION |
| — | 옵션 원문 | `raw_payload` | `JSONB` | NOT NULL | `없음` | 출처 옵션 원문 보존 |

**테이블 제약·인덱스**

- `UNIQUE (product_version_id, option_key)`
- `UNIQUE (id, product_version_id)`
- `CHECK (option_kind IN ('SAVINGS', 'LOAN', 'CREDIT', 'PENSION'))`
- `CHECK (jsonb_typeof(raw_payload) = 'object')`
- `FK (product_version_id) → product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 버전 간 옵션은 option_key로 비교한다. 개인사업자 식별 차원은 실응답 검증이 필요하다. 연금은 명세에 맞는 관측 단위 키를 사용한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### collection_observations — 수집별 상품 관측

수집 실행에서 실제로 발견한 상품과 조건 버전

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 수집 실행 | `run_id` | `BIGINT` | NOT NULL | `없음` | collection_runs 참조 |
| PK,FK | 상품 | `product_id` | `BIGINT` | NOT NULL | `없음` | product_versions와 복합 FK |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 이번 수집에서 본 조건 버전 |
| FK | 원문 요청 | `page_id` | `BIGINT` | NOT NULL | `없음` | 동일 실행의 페이지 요청 |
| — | 관측 시각 | `observed_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 그 버전을 다시 확인한 시각 |

**테이블 제약·인덱스**

- `UNIQUE (run_id, product_id, product_version_id)`
- `FK (run_id) → collection_runs (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (product_version_id, product_id) → product_versions (id, product_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (page_id, run_id) → collection_pages (id, run_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 동일 실행의 중복 상품은 수집 단계에서 검토한다. UNIQUE 충돌을 임의 덮어쓰기로 처리하지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### scope_product_states — 범위별 현재 등재 상태

승인된 정상 수집을 기준으로 갱신하는 현재 상태

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 수집 범위 | `scope_id` | `BIGINT` | NOT NULL | `없음` | 같은 범위끼리 미등재 판단 |
| PK,FK | 상품 | `product_id` | `BIGINT` | NOT NULL | `없음` | 물리 삭제 대신 상태 변경 |
| FK | 마지막 확인 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 미등재여도 과거 버전 유지 |
| FK | 마지막 관측 실행 | `last_seen_run_id` | `BIGINT` | NOT NULL | `없음` | 해당 범위의 실행 |
| FK | 최종 판정 실행 | `evaluated_run_id` | `BIGINT` | NOT NULL | `없음` | 등재·미등재를 결정한 정상 실행 |
| — | 등재 상태 | `listing_status` | `VARCHAR(12)` | NOT NULL | `없음` | PRESENT / ABSENT |
| — | 마지막 관측 시각 | `last_seen_at` | `TIMESTAMPTZ` | NOT NULL | `없음` | 실제로 다시 본 시각 |
| — | 판정 시각 | `evaluated_at` | `TIMESTAMPTZ` | NOT NULL | `없음` | 최신 정상 실행으로 판정한 시각 |

**테이블 제약·인덱스**

- `CHECK (listing_status IN ('PRESENT', 'ABSENT'))`
- `CHECK (evaluated_at >= last_seen_at)`
- `FK (scope_id) → collection_scopes (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (product_id) → products (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (product_version_id, product_id) → product_versions (id, product_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (last_seen_run_id, scope_id) → collection_runs (id, scope_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (evaluated_run_id, scope_id) → collection_runs (id, scope_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (last_seen_run_id, product_id, product_version_id) → collection_observations (run_id, product_id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 조회/중복 제한 인덱스: `(scope_id, listing_status)`
- PRESENT도 최신 판매·개인 가입 가능을 보장하지 않는다. 수집 실패는 이 행을 ABSENT로 바꾸지 않는다. 공개·미등재 판정은 실행 상태와 함께 한 트랜잭션으로 처리한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### product_channels — 공식 가입·상담 경로

공시 가입방법과 별개로 검토한 공식 채널

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 채널 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 내부 식별자 |
| FK | 상품 | `product_id` | `BIGINT` | NOT NULL | `없음` | 해당 상품의 공식 안내 경로 |
| UQ | 채널 키 | `channel_key` | `TEXT` | NOT NULL | `없음` | 상품별 안정된 내부 키 |
| — | 채널 종류 | `channel_type` | `VARCHAR(16)` | NOT NULL | `없음` | WEB / APP / BRANCH |
| — | 표시명 | `label` | `TEXT` | NOT NULL | `없음` | 은행 대표 홈페이지인지 상품 상세인지 명시 |
| — | 공식 URL | `url` | `TEXT` | 허용 | `없음` | 영업점 안내는 URL 없이 허용 |
| — | 안내 내용 | `instructions` | `TEXT` | 허용 | `없음` | 앱·대표 페이지 이동 후 추가 탐색 안내 |
| — | 근거 URL | `evidence_url` | `TEXT` | 허용 | `없음` | 공식 채널 확인에 사용한 출처 |
| — | 검토 상태 | `verification_status` | `VARCHAR(16)` | NOT NULL | `'UNVERIFIED'` | UNVERIFIED / VERIFIED / REJECTED |
| — | 확인 시각 | `verified_at` | `TIMESTAMPTZ` | 허용 | `없음` | 검토 완료 시각 |

**테이블 제약·인덱스**

- `UNIQUE (product_id, channel_key)`
- `CHECK (channel_type IN ('WEB', 'APP', 'BRANCH'))`
- `CHECK (verification_status IN ('UNVERIFIED', 'VERIFIED', 'REJECTED'))`
- `CHECK (channel_type = 'BRANCH' OR url IS NOT NULL)`
- `CHECK (verification_status <> 'VERIFIED' OR (verified_at IS NOT NULL AND evidence_url IS NOT NULL))`
- `FK (product_id) → products (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- URL 형식만으로 공식성을 인정하지 않는다. 서버의 허용 출처·링크 검토가 필요하다. 링크 이동은 가입 완료가 아니다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

## 상품군별 조건과 금리

![상품군별 조건과 금리](./03-terms.png)

[확대·편집용 표 SVG](./03-terms.svg) · [실제 FK 연결선 관계도](./03-terms.relations.svg)


### savings_product_terms — 예·적금 기본 조건

예금·적금 상품 버전의 가입·우대·한도 원문

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 예금·적금만 연결 |
| — | 가입 제한 코드 | `join_restriction_code` | `TEXT` | 허용 | `없음` | 원천 코드; 결측을 제한 없음으로 채우지 않음 |
| — | 가입 대상 | `join_member_text` | `TEXT` | 허용 | `없음` | 원문 |
| — | 우대조건 | `special_condition_text` | `TEXT` | 허용 | `없음` | 원문; 세부 논리·한도 유지 |
| — | 유의사항 | `notes_text` | `TEXT` | 허용 | `없음` | 원문 |
| — | 만기 후 이율 | `after_maturity_text` | `TEXT` | 허용 | `없음` | 기간별 수식·참조 원문 |
| — | 최고 한도(원) | `max_limit_won` | `NUMERIC(20,0)` | 허용 | `없음` | 한도 의미를 실응답으로 확인; NULL과 0 구분 |
| — | 가입 방법 | `join_way_text` | `TEXT` | 허용 | `없음` | 공식 가입 URL과 구분 |

**테이블 제약·인덱스**

- `CHECK (max_limit_won IS NULL OR max_limit_won >= 0)`
- `FK (product_version_id) → product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### savings_option_terms — 예·적금 옵션 금리

기간별 금리와 적립 방식을 정확한 십진수로 보존

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 옵션 | `option_id` | `BIGINT` | NOT NULL | `없음` | product_options 참조 |
| — | 기간(개월) | `term_months` | `SMALLINT` | NOT NULL | `없음` | 정수 개월 |
| — | 이자 유형 | `interest_type_code` | `TEXT` | NOT NULL | `없음` | 단리·복리 등 원천 코드 |
| — | 적립 유형 | `reserve_type_code` | `TEXT` | NOT NULL | `없음` | 적금 정액·자유; 예금은 N/A |
| — | 기본금리(%) | `base_rate_pct` | `NUMERIC(9,5)` | 허용 | `없음` | 연 이율; 3.5는 3.5%; 결측은 NULL |
| — | 최고 우대금리(%) | `max_rate_pct` | `NUMERIC(9,5)` | 허용 | `없음` | 우대 포함 최고금리; 기본금리에 다시 더하지 않음 |

**테이블 제약·인덱스**

- `CHECK (term_months > 0)`
- `FK (option_id) → product_options (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 조회/중복 제한 인덱스: `(term_months, base_rate_pct DESC)`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### loan_product_terms — 대출 기본 조건

대출군별 제공 범위를 구분해 문장 조건 보존

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 대출 4종 |
| — | 가입 방법 | `join_way_text` | `TEXT` | 허용 | `없음` | 원문 |
| — | 부대비용 | `incidental_cost_text` | `TEXT` | 허용 | `없음` | 원문; 미확인 비용을 0으로 계산하지 않음 |
| — | 중도상환수수료 | `early_repayment_text` | `TEXT` | 허용 | `없음` | 적용 기간·면제·상한 보존 |
| — | 연체이율 | `overdue_rate_text` | `TEXT` | 허용 | `없음` | 원문 |
| — | 한도 설명 | `limit_text` | `TEXT` | 허용 | `없음` | loan_lmt 또는 사업자 한도 |
| — | 한도 세부 | `limit_detail_text` | `TEXT` | 허용 | `없음` | 사업자 세부요건 |
| — | 가입조건 | `eligibility_text` | `TEXT` | 허용 | `없음` | 사업자 join_deny는 예금 제한 코드와 구분 |
| — | 가입조건 세부 | `eligibility_detail_text` | `TEXT` | 허용 | `없음` | 해당 API가 제공할 때만 저장 |
| — | 우대금리 설명 | `special_rate_text` | `TEXT` | 허용 | `없음` | 사업자 spcl_rate |
| — | 자금 용도 | `purpose_text` | `TEXT` | 허용 | `없음` | 사업자 use_way |
| — | 대출기간 | `term_text` | `TEXT` | 허용 | `없음` | 원천이 제공할 때만 저장 |
| — | 대출 종류 | `loan_category_code` | `TEXT` | 허용 | `없음` | 신용대출·사업자 유형의 출처별 코드 |
| — | 신용평가회사 | `cb_name` | `TEXT` | 허용 | `없음` | KCB·NICE 임의 환산 금지 |

**테이블 제약·인덱스**

- `FK (product_version_id) → product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### loan_option_terms — 대출 옵션 금리

담보·상환·금리 방식별 범위 금리

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 옵션 | `option_id` | `BIGINT` | NOT NULL | `없음` | 주담대·전세·사업자 범위 옵션 |
| — | 담보 유형 | `collateral_type_code` | `TEXT` | 허용 | `없음` | 전세 등 미제공 유형은 NULL |
| — | 상환 유형 | `repayment_type_code` | `TEXT` | 허용 | `없음` | 같은 방식끼리 비교 |
| — | 금리 유형 | `rate_type_code` | `TEXT` | 허용 | `없음` | 고정·변동 등 원천 코드 |
| — | 최저금리(%) | `min_rate_pct` | `NUMERIC(9,5)` | 허용 | `없음` | 공시 금리; 개인 승인금리 아님 |
| — | 최고금리(%) | `max_rate_pct` | `NUMERIC(9,5)` | 허용 | `없음` | 결측은 NULL |
| — | 전월 평균금리(%) | `avg_rate_pct` | `NUMERIC(9,5)` | 허용 | `없음` | 범위금리와 구분 |

**테이블 제약·인덱스**

- `FK (option_id) → product_options (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### credit_rate_points — 점수 구간별 금리

신용·사업자의 금리 지표와 신용 구간을 행으로 저장

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 금리점 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 내부 식별자 |
| FK | 옵션 | `option_id` | `BIGINT` | NOT NULL | `없음` | 신용·사업자 해당 옵션 |
| UQ | 금리 지표 | `rate_kind` | `VARCHAR(16)` | NOT NULL | `없음` | LEND / BASE / ADD / ADJUST |
| UQ | 구간 키 | `band_key` | `TEXT` | NOT NULL | `없음` | 출처별 구간 또는 AVG |
| — | 점수 하한 | `score_lower` | `SMALLINT` | 허용 | `없음` | 미확정·평균은 NULL |
| — | 점수 상한 | `score_upper` | `SMALLINT` | 허용 | `없음` | 평가사 기준과 함께 사용 |
| — | 금리(%) | `rate_pct` | `NUMERIC(9,5)` | 허용 | `없음` | 구성 금리는 음수 가능; 0과 결측 구분 |
| — | 원천 필드 | `source_field` | `TEXT` | NOT NULL | `없음` | crdt_grad_4 등 매핑 근거 |

**테이블 제약·인덱스**

- `UNIQUE (option_id, rate_kind, band_key)`
- `CHECK (rate_kind IN ('LEND', 'BASE', 'ADD', 'ADJUST'))`
- `CHECK (score_lower IS NULL OR score_lower BETWEEN 0 AND 1000)`
- `CHECK (score_upper IS NULL OR score_upper BETWEEN 0 AND 1000)`
- `CHECK (score_lower IS NULL OR score_upper IS NULL OR score_lower <= score_upper)`
- `CHECK (band_key <> 'AVG' OR (score_lower IS NULL AND score_upper IS NULL))`
- `FK (option_id) → product_options (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### pension_product_terms — 연금저축 기본 조건(확장)

별도 출처의 유형·판매·보장·수수료 구조

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 연금 확장; 기존 MVP 6종 범위는 유지 |
| — | 최초 판매일 | `launch_on` | `DATE` | 허용 | `없음` | 제공된 경우만 저장 |
| — | 상품 유형 | `pension_type_text` | `TEXT` | 허용 | `없음` | 원천 분류 |
| — | 수령 방식 | `receive_method_text` | `TEXT` | 허용 | `없음` | 원천 수령기간·방식 |
| — | 수수료 구조 | `fee_structure_text` | `TEXT` | 허용 | `없음` | 원문 |
| — | 판매 여부 | `sales_status_text` | `TEXT` | 허용 | `없음` | 불명확한 코드를 BOOLEAN으로 단정 금지 |
| — | 원금 보장 | `guarantee_text` | `TEXT` | 허용 | `없음` | 유형·근거를 보존 |

**테이블 제약·인덱스**

- `FK (product_version_id) → product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### pension_metrics — 연금 관측 지표(확장)

관측 수익률·수수료·적립금을 금리와 분리

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 지표 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 내부 식별자 |
| FK | 옵션 | `option_id` | `BIGINT` | NOT NULL | `없음` | 관측 기준에 맞는 옵션 |
| UQ | 지표 키 | `metric_key` | `TEXT` | NOT NULL | `없음` | 원천·관측기간·시차를 포함한 비NULL 키 |
| — | 지표 종류 | `metric_kind` | `VARCHAR(24)` | NOT NULL | `없음` | RETURN / FEE / RESERVE / PRINCIPAL |
| — | 관측 기준일 | `observed_on` | `DATE` | NOT NULL | `없음` | 분기 기준일 등 |
| — | 관측 기간(개월) | `horizon_months` | `SMALLINT` | 허용 | `없음` | 가입기간과 구분 |
| — | 값 | `value` | `NUMERIC(24,8)` | 허용 | `없음` | 손실 수익률은 음수 가능 |
| — | 단위 | `unit_code` | `VARCHAR(20)` | NOT NULL | `없음` | PCT / WON / 원천 검증 단위 |
| — | 원천 필드 | `source_field` | `TEXT` | NOT NULL | `없음` | 신·구 명세의 같은 이름도 시차 구분 |

**테이블 제약·인덱스**

- `UNIQUE (option_id, metric_key)`
- `CHECK (metric_kind IN ('RETURN', 'FEE', 'RESERVE', 'PRINCIPAL'))`
- `CHECK (horizon_months IS NULL OR horizon_months > 0)`
- `FK (option_id) → product_options (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### pension_insurance_terms — 연금보험 공시 조건(확장)

관측 수익률과 보험 공시·보증이율을 분리

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 해당 연금보험 공시 버전 |
| — | 공시이율(%) | `published_rate_pct` | `NUMERIC(9,5)` | 허용 | `없음` | 기준일과 함께 해석 |
| — | 보증이율 구조 | `guaranteed_rate_schedule` | `JSONB` | 허용 | `없음` | 기간별 차이를 잃지 않도록 정의된 JSON 구조 사용 |
| — | 설계사 수수료 | `fp_fee_text` | `TEXT` | 허용 | `없음` | 원문 |
| — | 대리점 수수료 | `agent_fee_text` | `TEXT` | 허용 | `없음` | 원문 |
| — | 온라인 수수료 | `online_fee_text` | `TEXT` | 허용 | `없음` | 원문; 구분자는 규칙으로 처리 |

**테이블 제약·인덱스**

- `FK (product_version_id) → product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

## AI 정제와 RAG 근거

![AI 정제와 RAG 근거](./04-ai-rag.png)

[확대·편집용 표 SVG](./04-ai-rag.svg) · [실제 FK 연결선 관계도](./04-ai-rag.relations.svg)


### normalization_results — AI 문장 정제 실행

공개 상품 문장만 처리한 정제 결과와 비용·검사 기록

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 정제 실행 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 재시도 이력 별도 행 |
| UQ | 정제 입력 해시 | `input_hash` | `CHAR(64)` | NOT NULL | `없음` | 문장+은행·상품군·참조 맥락의 해시 |
| — | 정제 입력 | `input_payload` | `JSONB` | NOT NULL | `없음` | 개인 상담을 넣지 않는 공개 입력 |
| UQ | 정책 버전 | `policy_version` | `TEXT` | NOT NULL | `없음` | 분류·재처리 규칙 |
| UQ | 출력 구조 버전 | `schema_version` | `TEXT` | NOT NULL | `없음` | 조건 JSON 스키마 버전 |
| UQ | 모델 버전 | `model_key` | `TEXT` | NOT NULL | `없음` | 가능하면 모델 스냅샷 고정 |
| UQ | 시도 번호 | `attempt_no` | `INTEGER` | NOT NULL | `1` | 같은 설정의 정제 재시도 |
| — | 실행 상태 | `status` | `VARCHAR(20)` | NOT NULL | `'QUEUED'` | QUEUED / RUNNING / COMPLETED / FAILED |
| — | 형식 검사 | `structure_status` | `VARCHAR(16)` | NOT NULL | `'NOT_CHECKED'` | NOT_CHECKED / PASSED / FAILED |
| — | 의미 검토 | `semantic_status` | `VARCHAR(20)` | NOT NULL | `'NOT_REVIEWED'` | NOT_REVIEWED / APPROVED / REJECTED / NEEDS_REVIEW |
| — | 정제 출력 | `output_json` | `JSONB` | 허용 | `없음` | 공통 분류+세부 조건·상한·AND/OR·원문 근거 |
| — | 검사 내역 | `validation_report` | `JSONB` | NOT NULL | `'{}'::jsonb` | 검사 항목·사람/모델 검토 주체·근거·시각 |
| — | 입력 토큰 | `input_tokens` | `BIGINT` | NOT NULL | `0` | 실제 usage 기록 |
| — | 출력 토큰 | `output_tokens` | `BIGINT` | NOT NULL | `0` | 추론 포함 여부는 제공자 usage 정의에 따름 |
| — | 추론 토큰 | `reasoning_tokens` | `BIGINT` | NOT NULL | `0` | 출력에 포함된 경우 비용에 중복 합산 금지 |
| — | 비용(USD) | `cost_usd` | `NUMERIC(18,8)` | 허용 | `없음` | 적용 단가·계산 근거는 검사 내역에 기록 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 큐 등록 시각 |
| — | 완료 시각 | `completed_at` | `TIMESTAMPTZ` | 허용 | `없음` | 성공·실패 종료 |

**테이블 제약·인덱스**

- `UNIQUE (input_hash, policy_version, schema_version, model_key, attempt_no)`
- `CHECK (attempt_no > 0)`
- `CHECK (jsonb_typeof(input_payload) = 'object')`
- `CHECK (jsonb_typeof(validation_report) = 'object')`
- `CHECK (status IN ('QUEUED', 'RUNNING', 'COMPLETED', 'FAILED'))`
- `CHECK (structure_status IN ('NOT_CHECKED', 'PASSED', 'FAILED'))`
- `CHECK (semantic_status IN ('NOT_REVIEWED', 'APPROVED', 'REJECTED', 'NEEDS_REVIEW'))`
- `CHECK (input_tokens >= 0 AND output_tokens >= 0 AND reasoning_tokens >= 0)`
- `CHECK (cost_usd IS NULL OR cost_usd >= 0)`
- `CHECK (status <> 'COMPLETED' OR (output_json IS NOT NULL AND completed_at IS NOT NULL))`
- `CHECK (semantic_status <> 'APPROVED' OR (status = 'COMPLETED' AND structure_status = 'PASSED'))`
- `CHECK (input_hash ~ '^[0-9a-f]{64}$')`
- 조회/중복 제한 인덱스: `(input_hash, policy_version, schema_version, model_key) WHERE status = 'COMPLETED' AND structure_status = 'PASSED'`
- APPROVED은 정해진 검토 기준 통과이지 실제 가입 가능·절대적 사실성 보장이 아니다. 자동 모델 판정과 사람 검토를 validation_report에서 구분한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### product_normalizations — 버전과 정제 결과 연결

변경 없는 문장 정제 결과를 여러 공시 버전에 재사용

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 현재 원문 버전과 연결 |
| PK | 정제 필드 묶음 | `field_group` | `VARCHAR(40)` | NOT NULL | `없음` | TERMS_ALL 등 스키마에서 정의 |
| PK,FK | 정제 실행 | `normalization_id` | `BIGINT` | NOT NULL | `없음` | 새 정제 버전도 별도 연결 행으로 보존 |
| — | 현재 사용 | `is_current` | `BOOLEAN` | NOT NULL | `false` | 필드 묶음별 현재 승인 연결 하나 |
| — | 연결 시각 | `linked_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 현재 원문·맥락 일치 확인 후 기록 |

**테이블 제약·인덱스**

- `UNIQUE (product_version_id, normalization_id)`
- `FK (product_version_id) → product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (normalization_id) → normalization_results (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 조회/중복 제한 인덱스: `UNIQUE (product_version_id, field_group) WHERE is_current`
- FK는 존재만 검사한다. 입력 해시·출처·현재 문장 맥락·정책/스키마 버전 일치와 승인 상태는 연결 전에 서버가 검사한다. 금리 변경 시 계산은 다시 한다. 새 정제 연결을 현재로 전환할 때 기존 연결을 삭제하지 않아 과거 추천 FK를 보존한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### rag_documents — 상품 버전별 근거 문서

공시 원문 및 실제 확보한 공식 설명서의 불변 버전

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 근거 문서 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 검색·인용의 출처 |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 다른 상품·오래된 조건 혼합 방지 |
| UQ | 문서 키 | `document_key` | `TEXT` | NOT NULL | `없음` | 출처 내 문서·필드 집합 식별 |
| — | 출처 종류 | `source_kind` | `VARCHAR(24)` | NOT NULL | `없음` | FINLIFE / FSS_PENSION / BANK_OFFICIAL |
| — | 출처 위치 | `source_locator` | `TEXT` | NOT NULL | `없음` | 공식 URL 또는 API·필드 경로; 인증키 제외 |
| — | 원천 문서 버전 | `source_version` | `TEXT` | 허용 | `없음` | 외부 개정일·버전 표기 |
| UQ | 내용 해시 | `content_hash` | `CHAR(64)` | NOT NULL | `없음` | 문서 내용 변경 추적 |
| — | 원문 텍스트 | `content_text` | `TEXT` | NOT NULL | `없음` | AI 요약으로 원문을 대체하지 않음 |
| — | 적용 기준일 | `effective_on` | `DATE` | 허용 | `없음` | 출처가 명시한 경우; 수집일과 구분 |
| — | 출처 확인 | `verification_status` | `VARCHAR(16)` | NOT NULL | `'UNVERIFIED'` | UNVERIFIED / VERIFIED / REJECTED |
| — | 검색 준비 상태 | `index_status` | `VARCHAR(16)` | NOT NULL | `'PENDING'` | PENDING / READY / FAILED / ARCHIVED |
| — | 확보 시각 | `acquired_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 수집 또는 확인 시각 |

**테이블 제약·인덱스**

- `UNIQUE (product_version_id, document_key, content_hash)`
- `UNIQUE (id, product_version_id)`
- `CHECK (source_kind IN ('FINLIFE', 'FSS_PENSION', 'BANK_OFFICIAL'))`
- `CHECK (verification_status IN ('UNVERIFIED', 'VERIFIED', 'REJECTED'))`
- `CHECK (index_status IN ('PENDING', 'READY', 'FAILED', 'ARCHIVED'))`
- `CHECK (content_hash ~ '^[0-9a-f]{64}$')`
- `FK (product_version_id) → product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 같은 은행 문서라도 해당 상품 버전의 적용 여부를 검토한다. 출처 확인과 문장 전체 사실 검사는 다르다. 구버전 문서를 덮어쓰지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### rag_chunks — 근거 문단

검색 가능한 원문 구간과 외부 인덱스 참조

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 근거 구간 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 생성문 근거 ID로 사용 |
| FK | 문서 | `document_id` | `BIGINT` | NOT NULL | `없음` | rag_documents와 버전 복합 참조 |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 문서의 상품 버전과 일치 |
| UQ | 구간 순서 | `chunk_no` | `INTEGER` | NOT NULL | `없음` | 문서 내 순서 |
| UQ | 분할 기준 버전 | `chunker_version` | `TEXT` | NOT NULL | `없음` | 분할 기준 변경 시 별도 구간 |
| — | 원문 구절 | `chunk_text` | `TEXT` | NOT NULL | `없음` | 상한·예외를 문맥과 함께 보존 |
| — | 구간 해시 | `content_hash` | `CHAR(64)` | NOT NULL | `없음` | 원문 재사용 판단 |
| — | 시작 위치 | `start_offset` | `INTEGER` | 허용 | `없음` | 문서 문자 위치; 단위는 스키마에서 고정 |
| — | 종료 위치 | `end_offset` | `INTEGER` | 허용 | `없음` | 끝 위치는 미포함 |
| — | 임베딩 모델 | `embedding_model` | `TEXT` | 허용 | `없음` | 의미 검색을 쓰는 경우만 |
| — | 외부 인덱스 키 | `external_index_key` | `TEXT` | 허용 | `없음` | 벡터 DB는 미정; 단순 DB 검색이면 NULL |

**테이블 제약·인덱스**

- `UNIQUE (document_id, chunker_version, chunk_no)`
- `UNIQUE (id, product_version_id)`
- `CHECK (chunk_no > 0)`
- `CHECK (length(chunk_text) > 0)`
- `CHECK ((start_offset IS NULL AND end_offset IS NULL) OR (start_offset IS NOT NULL AND end_offset IS NOT NULL AND start_offset >= 0 AND end_offset > start_offset))`
- `CHECK (content_hash ~ '^[0-9a-f]{64}$')`
- `FK (document_id, product_version_id) → rag_documents (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 벡터 차원·확장은 아직 도입하지 않는다. 원문 구간/외부 인덱스 일치와 검색 완료 여부는 수집 파이프라인에서 확인한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### product_conditions — 정제된 상품 조건

상품 버전·정제 실행별 불변 조건; 미지원 조건도 원문으로 보존

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 조건 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 조건 판정과 검토의 참조 대상 |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 원문 소속 |
| FK | 정제 실행 | `normalization_id` | `BIGINT` | NOT NULL | `없음` | 해석·모델·정책 버전 추적 |
| UQ | 조건 키 | `condition_key` | `TEXT` | NOT NULL | `없음` | 해당 상품 버전·정제 결과 안에서 유일 |
| — | 조건 역할 | `condition_role` | `VARCHAR(20)` | NOT NULL | `없음` | ELIGIBILITY / MAINTENANCE / BENEFIT / UNRESOLVED |
| — | 조건 시점 | `timing` | `VARCHAR(20)` | NOT NULL | `없음` | CURRENT / BEFORE_JOIN / AFTER_JOIN / MIXED / EXTERNAL / UNKNOWN |
| — | 서버 지원 | `support_status` | `VARCHAR(16)` | NOT NULL | `없음` | SUPPORTED / UNSUPPORTED / AMBIGUOUS |
| — | 원문 | `source_text` | `TEXT` | NOT NULL | `없음` | 생략하지 않은 해당 조건 원문 |
| — | 원문 위치 | `source_locator` | `TEXT` | NOT NULL | `없음` | 공시 필드 경로 또는 공식 문서 위치 |
| — | 조건 명세 버전 | `schema_version` | `TEXT` | NOT NULL | `없음` | condition-definition-v1 |
| — | 구조화 조건 | `definition_json` | `JSONB` | NOT NULL | `없음` | 원자 조건·결합·혜택·상한; 미지원은 빈 객체 허용 |
| — | 미처리 사유 | `unresolved_reasons` | `JSONB` | NOT NULL | `'[]'::jsonb` | 미지원·모호함의 사유 코드 목록 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 정제 결과 확정 시점 |

**테이블 제약·인덱스**

- `UNIQUE (product_version_id, normalization_id, condition_key)`
- `UNIQUE (id, product_version_id)`
- `CHECK (condition_role IN ('ELIGIBILITY', 'MAINTENANCE', 'BENEFIT', 'UNRESOLVED'))`
- `CHECK (timing IN ('CURRENT', 'BEFORE_JOIN', 'AFTER_JOIN', 'MIXED', 'EXTERNAL', 'UNKNOWN'))`
- `CHECK (support_status IN ('SUPPORTED', 'UNSUPPORTED', 'AMBIGUOUS'))`
- `CHECK (jsonb_typeof(definition_json) = 'object')`
- `CHECK (jsonb_typeof(unresolved_reasons) = 'array')`
- `CHECK (length(btrim(source_text)) > 0)`
- `CHECK (support_status = 'SUPPORTED' OR jsonb_array_length(unresolved_reasons) > 0)`
- `FK (product_version_id, normalization_id) → product_normalizations (product_version_id, normalization_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 조회/중복 제한 인덱스: `(support_status, created_at)`
- 공개 상품 정보만 저장하며 개인 상담 정보를 넣지 않는다.
- 사용된 조건의 의미·원문은 덮어쓰지 않는다. 규칙 개선 시 새 정제 실행과 조건 행을 만들고 과거 참조를 유지한다. 서버 지원 여부는 개인의 충족 여부가 아니다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### product_condition_reviews — 미지원 상품 조건 검토 이력

AI 보완·자동 검사·사람 후속 검토·규칙 반영을 공개 조건에 연결

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 검토 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 검토마다 새 행 |
| FK | 조건 ID | `product_condition_id` | `BIGINT` | NOT NULL | `없음` | 개인 상담이 아닌 공통 상품 조건 |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 조건 소속 검증 |
| — | 검토 주체 | `reviewer_kind` | `VARCHAR(12)` | NOT NULL | `없음` | AI / RULE / HUMAN |
| — | 처리 상태 | `status` | `VARCHAR(20)` | NOT NULL | `없음` | PENDING / PASSED / FAILED / NEEDS_REVIEW / RULE_UPDATED |
| — | 검토 버전 | `reviewer_version` | `TEXT` | NOT NULL | `없음` | 모델·자동 검사·사람 검토 절차 버전 |
| — | 해석 내용 | `interpretation_json` | `JSONB` | NOT NULL | `'{}'::jsonb` | 공개 가능한 해석·필요 정보·근거; 내부 추론 제외 |
| — | 검사 결과 | `check_report` | `JSONB` | NOT NULL | `'{}'::jsonb` | 검사 항목·근거·공개 판단 이유 |
| — | 반영 규칙 버전 | `resolved_rule_version` | `TEXT` | 허용 | `없음` | RULE_UPDATED일 때 필수 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 검토 대기 또는 실행 |
| — | 완료 시각 | `completed_at` | `TIMESTAMPTZ` | 허용 | `없음` | PENDING 외 필수 |

**테이블 제약·인덱스**

- `UNIQUE (id, product_condition_id, product_version_id)`
- `CHECK (reviewer_kind IN ('AI', 'RULE', 'HUMAN'))`
- `CHECK (status IN ('PENDING', 'PASSED', 'FAILED', 'NEEDS_REVIEW', 'RULE_UPDATED'))`
- `CHECK (jsonb_typeof(interpretation_json) = 'object')`
- `CHECK (jsonb_typeof(check_report) = 'object')`
- `CHECK (status = 'PENDING' OR completed_at IS NOT NULL)`
- `CHECK (status <> 'RULE_UPDATED' OR resolved_rule_version IS NOT NULL)`
- `FK (product_condition_id, product_version_id) → product_conditions (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 조회/중복 제한 인덱스: `(status, created_at)`
- 조회/중복 제한 인덱스: `(product_condition_id, created_at DESC)`
- 완료된 검토는 새 행으로 후속 기록한다. 특정 검토의 PASSED가 자동 공개나 가입 가능을 뜻하지 않는다. 공개 정책·근거 검사를 함께 만족해야 한다. 알림 채널·재시도·검토 주기는 미선정이다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

## 회원·OAuth·상담·조건·질문

![회원·OAuth·상담·조건·질문](./05-consultation.png)

[확대·편집용 표 SVG](./05-consultation.svg) · [실제 FK 연결선 관계도](./05-consultation.relations.svg)


### users — 회원

서비스 내부 회원과 상담 소유자; 외부 로그인 계정과 분리

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 회원 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 브라우저 ID만으로 소유권 인정 금지 |
| — | 연락용 이메일 | `email` | `TEXT` | 허용 | `없음` | 선택 정보; 로그인 식별자 아님; 중복 허용 |
| — | 닉네임 | `nickname` | `VARCHAR(80)` | NOT NULL | `없음` | 표시명; 동명이인 허용 |
| — | 역할 | `role` | `VARCHAR(16)` | NOT NULL | `'USER'` | USER / ADMIN |
| — | 회원 상태 | `status` | `VARCHAR(16)` | NOT NULL | `'ACTIVE'` | ACTIVE / BLOCKED |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 가입 시각 |
| — | 수정 시각 | `updated_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | UPDATE 시 서버가 갱신; 기본값만으로 자동 변경되지 않음 |

**테이블 제약·인덱스**

- `CHECK (email IS NULL OR (email = btrim(email) AND length(email) > 0))`
- `CHECK (role IN ('USER', 'ADMIN'))`
- `CHECK (status IN ('ACTIVE', 'BLOCKED'))`
- 소셜 로그인 전용 설계 가정으로 password_hash를 제거했다. 이메일은 자동 계정 병합·인증·복구의 근거로 사용하지 않는다. 연락용 변경·검증은 별도 정책이며 제공자 이메일이 변해도 자동 덮어쓰지 않는다. 회원과 첫 외부 계정은 같은 트랜잭션으로 생성한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### oauth_providers — 로그인 제공자 설정

검토된 로그인 제공자와 계정 식별 네임스페이스; 공통 설정

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 제공자 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 외부 계정 식별 범위 |
| UQ | 제공자 설정 키 | `provider_key` | `TEXT` | NOT NULL | `없음` | 배포 설정과 연결하는 불변 키; 임의 사용자 입력 금지 |
| — | 제공자 표시명 | `display_name` | `VARCHAR(80)` | NOT NULL | `없음` | 로그인 버튼 표시용 |
| — | 프로토콜 | `protocol` | `VARCHAR(16)` | NOT NULL | `없음` | OIDC / OAUTH2 |
| UQ | OIDC 발급자 | `issuer` | `TEXT` | 허용 | `없음` | OIDC의 검증된 iss와 정확히 일치; OAuth2 전용은 NULL |
| — | 사용 가능 | `enabled` | `BOOLEAN` | NOT NULL | `true` | 비활성화 시 신규 로그인·연결 차단; 계정 이력 유지 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 설정 등록 |
| — | 수정 시각 | `updated_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 서버에서 갱신 |

**테이블 제약·인덱스**

- `UNIQUE (provider_key)`
- `UNIQUE (issuer)`
- `CHECK (provider_key ~ '^[a-z][a-z0-9_]*$')`
- `CHECK (length(btrim(display_name)) > 0)`
- `CHECK (protocol IN ('OIDC', 'OAUTH2'))`
- `CHECK ((protocol = 'OIDC' AND issuer IS NOT NULL AND length(issuer) > 0) OR (protocol = 'OAUTH2' AND issuer IS NULL))`
- 현재는 OIDC issuer당 하나의 제공자 설정을 둔다. OAuth2 전용은 공식 사용자 정보 API의 ID 범위를 확인하고 provider_key를 앱/서비스별 불변 네임스페이스로 등록한다. client_secret·API 비밀키는 DB에 두지 않고 서버 비밀 설정에서 관리한다. 로그인 엔드포인트는 서버 허용 목록을 사용하며 DB 값만으로 임의 URL을 신뢰하지 않는다. issuer/네임스페이스 변경은 기존 계정을 다른 사람으로 해석할 수 있으므로 일반 수정으로 처리하지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### oauth_accounts — 외부 로그인 계정

검증된 외부 계정을 서비스 회원에 연결

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 외부 계정 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 내부 연결 식별자 |
| FK,UQ | 회원 | `user_id` | `BIGINT` | NOT NULL | `없음` | 회원 삭제 시 외부 계정 연결 삭제 |
| FK,UQ | 제공자 | `provider_id` | `BIGINT` | NOT NULL | `없음` | 공통 제공자 삭제 제한 |
| UQ | 제공자 회원 ID | `subject` | `TEXT` | NOT NULL | `없음` | OIDC sub 또는 공식 사용자 정보 API의 고유 ID; 원문 대소문자 보존 |
| — | 제공자 이메일 | `provider_email` | `TEXT` | 허용 | `없음` | 선택 프로필; 중복 허용; 로그인 식별자 아님 |
| — | 이메일 확인 여부 | `email_verified` | `BOOLEAN` | 허용 | `없음` | 제공자가 확인한 경우만 저장; 미제공은 NULL |
| — | 연결 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 현재 로그인 사용자가 연결 권한을 확인한 시각 |
| — | 수정 시각 | `updated_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 프로필 갱신 시 서버가 변경 |
| — | 마지막 로그인 | `last_login_at` | `TIMESTAMPTZ` | 허용 | `없음` | 실제 인증 성공 후 기록 |

**테이블 제약·인덱스**

- `UNIQUE (provider_id, subject)`
- `UNIQUE (user_id, provider_id)`
- `CHECK (length(subject) > 0)`
- `CHECK (provider_email IS NULL OR length(btrim(provider_email)) > 0)`
- `CHECK (email_verified IS NULL OR provider_email IS NOT NULL)`
- `CHECK (last_login_at IS NULL OR last_login_at >= created_at)`
- `FK (user_id) → users (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (provider_id) → oauth_providers (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- UNIQUE(provider_id, subject)로 하나의 외부 계정을 두 회원에 연결하지 못한다. 현재 회원당 같은 제공자 계정 하나만 연결하는 정책으로 UNIQUE(user_id, provider_id)를 둔다. 서로 다른 제공자의 동일 이메일을 자동 병합하지 않는다. 토큰·인증 코드·원본 프로필 JSON은 저장하지 않는다. 토큰 갱신을 통한 외부 API 상시 호출은 현재 요구에 없다. 마지막 로그인 수단 해제 금지·재인증·BLOCKED 검사·토큰 검증은 서버 책임이며 FK가 보장하지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### consultations — 상담

한 사용자의 목적별 대화와 현재 적용 조건의 기준

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 상담 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 외부 노출 ID 방식은 API 설계에서 결정 |
| FK | 소유 회원 | `user_id` | `BIGINT` | NOT NULL | `없음` | 회원 삭제 시 상담 이하 삭제 |
| — | 제목 | `title` | `VARCHAR(200)` | 허용 | `없음` | 기본 제목은 서버에서 생성 가능 |
| — | 상품군 | `product_type` | `VARCHAR(24)` | 허용 | `없음` | 초기 목적 미확정이면 NULL |
| — | 상담 상태 | `status` | `VARCHAR(16)` | NOT NULL | `'ACTIVE'` | ACTIVE / CLOSED |
| FK | 현재 조건 버전 | `current_condition_id` | `BIGINT` | 허용 | `없음` | 같은 상담 조건만 가리키는 복합 FK; 초기 NULL |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 상담 시작 |
| — | 수정 시각 | `updated_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 서버에서 갱신 |

**테이블 제약·인덱스**

- `UNIQUE (id, user_id)`
- `CHECK (status IN ('ACTIVE', 'CLOSED'))`
- `CHECK (product_type IN ('DEPOSIT', 'SAVING', 'MORTGAGE', 'JEONSE', 'CREDIT', 'BUSINESS_LOAN', 'PENSION'))`
- `FK (user_id) → users (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (current_condition_id, id) → condition_versions (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- 조회/중복 제한 인덱스: `(user_id, updated_at DESC)`
- 비회원은 현재 스키마 범위 밖이다. 임시 사용자 ID로 회원 소유권을 우회하지 않는다. 조건 갱신은 이전 버전 확인 후 같은 트랜잭션에서 포인터를 바꾼다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### consultation_messages — 상담 메시지

질문·답변을 복원하는 대화 원문과 순서

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 메시지 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 내부 식별자 |
| FK | 상담 | `consultation_id` | `BIGINT` | NOT NULL | `없음` | 소유 상담 삭제 시 삭제 |
| UQ | 상담 내 순서 | `sequence_no` | `INTEGER` | NOT NULL | `없음` | 동시 요청은 서버에서 순서 확정 |
| — | 발화자 | `speaker` | `VARCHAR(16)` | NOT NULL | `없음` | USER / ASSISTANT / SYSTEM |
| — | 내용 | `content` | `TEXT` | NOT NULL | `없음` | 개인 입력 포함; 접근 제어·삭제 대상 |
| — | 메시지 종류 | `message_type` | `VARCHAR(24)` | NOT NULL | `'TEXT'` | TEXT / QUESTION / RECOMMENDATION / NOTICE |
| — | 중복 요청 키 | `client_message_key` | `TEXT` | 허용 | `없음` | 사용자 재전송의 중복 저장 방지 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 접수 시각 |

**테이블 제약·인덱스**

- `UNIQUE (consultation_id, sequence_no)`
- `UNIQUE (id, consultation_id)`
- `CHECK (sequence_no > 0)`
- `CHECK (speaker IN ('USER', 'ASSISTANT', 'SYSTEM'))`
- `CHECK (message_type IN ('TEXT', 'QUESTION', 'RECOMMENDATION', 'NOTICE'))`
- `FK (consultation_id) → consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- 조회/중복 제한 인덱스: `UNIQUE (consultation_id, client_message_key) WHERE client_message_key IS NOT NULL`
- NULL 중복키는 여러 메시지에서 허용한다. 원문·설명만 저장하고 내부 추론 과정을 필수 데이터로 수집하지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### condition_versions — 확정 조건 버전

현재 조건과 과거 입력을 분리하는 불변 조건 버전

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 조건 버전 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | AI 제안과 분리 |
| FK | 상담 | `consultation_id` | `BIGINT` | NOT NULL | `없음` | 이 상담의 확정 조건 |
| UQ | 조건 버전 번호 | `version_no` | `INTEGER` | NOT NULL | `없음` | 상담별 증가; 현재 포인터와 함께 갱신 |
| — | 조건 스키마 | `schema_version` | `TEXT` | NOT NULL | `없음` | 상품군별 JSON 스키마 버전 |
| — | 상품군 | `product_type` | `VARCHAR(24)` | 허용 | `없음` | 초기 미확정은 NULL |
| — | 목표 설명 | `goal_text` | `TEXT` | 허용 | `없음` | 이사 비용 등 사용자 목적 |
| — | 월 납입액(원) | `monthly_amount_won` | `NUMERIC(20,0)` | 허용 | `없음` | 적금 납입 여력; 상환 여력과 구분 |
| — | 목돈(원) | `lump_sum_won` | `NUMERIC(20,0)` | 허용 | `없음` | 예금 비교 금액 |
| — | 희망 대출액(원) | `loan_amount_won` | `NUMERIC(20,0)` | 허용 | `없음` | 대출 상품군에서 사용 |
| — | 기간(개월) | `term_months` | `SMALLINT` | 허용 | `없음` | 가입/상환 기간; 연금 관측기간과 구분 |
| — | 자금 필요일 | `needed_on` | `DATE` | 허용 | `없음` | 사용자가 확인한 목표일 |
| — | 정렬 기준 | `sort_key` | `VARCHAR(40)` | 허용 | `없음` | 상품군별 허용 기준은 서버 스키마로 검증 |
| — | 추가 조건 | `extra_conditions` | `JSONB` | NOT NULL | `'{}'::jsonb` | 우대 의향·상환 방식·CB/점수 등; 위 공통 컬럼과 중복 금지 |
| — | 우대 제외 선택 | `benefit_preferences` | `JSONB` | NOT NULL | `'[]'::jsonb` | 범위가 확인된 condition-preference-v1 선택; 과거 버전 유지 |
| — | 변경 내용 | `change_json` | `JSONB` | NOT NULL | `'{}'::jsonb` | 추가·변경·해제와 이전 값 |
| FK | 근거 메시지 | `source_message_id` | `BIGINT` | 허용 | `없음` | 같은 상담 메시지; 첫 기본 상태는 NULL |
| — | 반영 경로 | `application_method` | `VARCHAR(24)` | NOT NULL | `없음` | EXPLICIT_REQUEST / CONFIRMED / INITIAL |
| — | 확정 시각 | `confirmed_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 반영 시각; 사용자 검증이 필요한 모호함은 별도 처리 |

**테이블 제약·인덱스**

- `UNIQUE (consultation_id, version_no)`
- `UNIQUE (id, consultation_id)`
- `CHECK (jsonb_typeof(benefit_preferences) = 'array')`
- `CHECK (version_no > 0)`
- `CHECK (jsonb_typeof(extra_conditions) = 'object')`
- `CHECK (jsonb_typeof(change_json) = 'object')`
- `CHECK (application_method IN ('EXPLICIT_REQUEST', 'CONFIRMED', 'INITIAL'))`
- `CHECK (monthly_amount_won IS NULL OR monthly_amount_won > 0)`
- `CHECK (lump_sum_won IS NULL OR lump_sum_won > 0)`
- `CHECK (loan_amount_won IS NULL OR loan_amount_won > 0)`
- `CHECK (term_months IS NULL OR term_months > 0)`
- `CHECK (product_type IN ('DEPOSIT', 'SAVING', 'MORTGAGE', 'JEONSE', 'CREDIT', 'BUSINESS_LOAN', 'PENSION'))`
- `FK (consultation_id) → consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (source_message_id, consultation_id) → consultation_messages (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- 상품군별 필수 값·교차 제약과 extra_conditions의 타입/허용 키는 버전이 있는 서버 스키마로 검사한다. 공통 컬럼과 JSON에 같은 금액·기간을 이중 저장하지 않는다. JSON 안 참조값의 FK는 DB가 자동 보장하지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### condition_bank_rules — 조건별 은행 선호

은행 제외·선호·필수 조건을 금융회사 FK로 연결

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 조건 버전 | `condition_version_id` | `BIGINT` | NOT NULL | `없음` | 버전마다 독립된 은행 규칙 |
| PK,FK | 금융회사 | `institution_id` | `BIGINT` | NOT NULL | `없음` | 같은 은행에 상충하는 규칙 하나만 |
| — | 규칙 | `rule_type` | `VARCHAR(12)` | NOT NULL | `없음` | EXCLUDE / PREFER / REQUIRE |

**테이블 제약·인덱스**

- `CHECK (rule_type IN ('EXCLUDE', 'PREFER', 'REQUIRE'))`
- `FK (condition_version_id) → condition_versions (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (institution_id) → institutions (id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- A은행 재포함은 새 조건 버전에서 해당 EXCLUDE 행을 빼는 동작이다. 나머지 금액·기간·은행 규칙은 복사해 유지하며 과거 버전은 수정하지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### condition_proposals — 미확정 조건 제안

AI의 조건 변경 제안; 현재 조건을 덮어쓰지 않음

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 제안 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 질문·확인 대상 |
| FK | 상담 | `consultation_id` | `BIGINT` | NOT NULL | `없음` | 소유권 기준 |
| FK | 기준 조건 | `base_condition_id` | `BIGINT` | 허용 | `없음` | 같은 상담; 첫 요청은 NULL 가능 |
| FK | 요청 메시지 | `request_message_id` | `BIGINT` | NOT NULL | `없음` | 같은 상담의 사용자 입력 |
| — | 제안 스키마 | `schema_version` | `TEXT` | NOT NULL | `없음` | 허용 변경 연산 스키마 |
| — | 변경 제안 | `proposed_patch` | `JSONB` | NOT NULL | `없음` | 추가·변경·해제; 서버가 적용 가능한 연산만 |
| — | 상태 | `status` | `VARCHAR(16)` | NOT NULL | `'PENDING'` | PENDING / APPLIED / REJECTED / SUPERSEDED |
| FK | 적용된 조건 | `applied_condition_id` | `BIGINT` | 허용 | `없음` | 반영된 새 버전; 같은 상담만 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 생성 |
| — | 만료 시각 | `expires_at` | `TIMESTAMPTZ` | 허용 | `없음` | 시간 경과만으로 자동 상태 변경되지는 않음 |

**테이블 제약·인덱스**

- `UNIQUE (id, consultation_id)`
- `CHECK (jsonb_typeof(proposed_patch) = 'object')`
- `CHECK (status IN ('PENDING', 'APPLIED', 'REJECTED', 'SUPERSEDED'))`
- `CHECK ((status = 'APPLIED') = (applied_condition_id IS NOT NULL))`
- `CHECK (expires_at IS NULL OR expires_at > created_at)`
- `FK (consultation_id) → consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (base_condition_id, consultation_id) → condition_versions (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- `FK (request_message_id, consultation_id) → consultation_messages (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- `FK (applied_condition_id, consultation_id) → condition_versions (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- 조회/중복 제한 인덱스: `UNIQUE (consultation_id) WHERE status = 'PENDING'`
- 초기 구현은 상담당 진행 중 제안 하나. 새 요청 시 기존 제안을 확인·대체한다. applied_condition_id의 생성 근거와 기준 버전 최신성은 서버 트랜잭션에서 검사한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### clarification_questions — 확인 질문

질문·선택지와 사용자 답변을 같은 상담에서 연결

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 질문 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 화면에서 답변 시 돌려줄 질문 식별자 |
| FK | 상담 | `consultation_id` | `BIGINT` | NOT NULL | `없음` | 소유 상담 |
| FK | 조건 제안 | `proposal_id` | `BIGINT` | NOT NULL | `없음` | 질문이 확인하려는 제안 |
| FK | 질문 메시지 | `question_message_id` | `BIGINT` | NOT NULL | `없음` | ASSISTANT 메시지 |
| — | 대상 항목 | `target_fields` | `JSONB` | NOT NULL | `'[]'::jsonb` | 조건 스키마 필드 경로 목록 |
| — | 선택지 | `choices_json` | `JSONB` | NOT NULL | `'[]'::jsonb` | value·label 구조; 자유 입력도 허용 |
| — | 상태 | `status` | `VARCHAR(16)` | NOT NULL | `'PENDING'` | PENDING / ANSWERED / CANCELLED |
| FK | 답변 메시지 | `answer_message_id` | `BIGINT` | 허용 | `없음` | 같은 상담의 USER 메시지 |
| — | 생성 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 질문 생성 |
| — | 답변 시각 | `answered_at` | `TIMESTAMPTZ` | 허용 | `없음` | 답변 후 기록 |

**테이블 제약·인덱스**

- `UNIQUE (question_message_id)`
- `CHECK (status IN ('PENDING', 'ANSWERED', 'CANCELLED'))`
- `CHECK (jsonb_typeof(target_fields) = 'array')`
- `CHECK (jsonb_typeof(choices_json) = 'array')`
- `CHECK ((status = 'ANSWERED') = (answer_message_id IS NOT NULL AND answered_at IS NOT NULL))`
- `CHECK (status = 'ANSWERED' OR (answer_message_id IS NULL AND answered_at IS NULL))`
- `FK (consultation_id) → consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (proposal_id, consultation_id) → condition_proposals (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- `FK (question_message_id, consultation_id) → consultation_messages (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- `FK (answer_message_id, consultation_id) → consultation_messages (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- 조회/중복 제한 인덱스: `UNIQUE (consultation_id) WHERE status = 'PENDING'`
- 초기 구현은 질문 하나에서 필요한 항목을 묶어 묻는다. 질문·답변 발화자와 선택값 소속, 질문이 여전히 유효한지는 서버 검사다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

## 추천 실행·후보·설명 근거

![추천 실행·후보·설명 근거](./06-recommendation.png)

[확대·편집용 표 SVG](./06-recommendation.svg) · [실제 FK 연결선 관계도](./06-recommendation.relations.svg)


### recommendations — 추천 실행

0건·실패까지 기록하는 조건 기반 비교 실행

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 추천 실행 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 이력 상세 식별자 |
| FK | 상담 | `consultation_id` | `BIGINT` | NOT NULL | `없음` | 소유 상담 |
| FK | 사용 조건 | `condition_version_id` | `BIGINT` | NOT NULL | `없음` | 같은 상담의 불변 조건 버전 |
| FK | 직전 추천 | `previous_recommendation_id` | `BIGINT` | 허용 | `없음` | 같은 상담의 비교 기준 실행 |
| — | 실행 상태 | `status` | `VARCHAR(24)` | NOT NULL | `'RUNNING'` | RUNNING / COMPLETED / NO_MATCH / FAILED |
| — | 입력 스냅샷 | `input_snapshot` | `JSONB` | NOT NULL | `없음` | 실제 사용 조건·프로필을 포함; 회원 삭제 대상 |
| — | 계산·추천 규칙 버전 | `algorithm_version` | `TEXT` | NOT NULL | `없음` | 필터·정렬·계산의 재현 근거 |
| — | 해석 모델 | `interpretation_model` | `TEXT` | 허용 | `없음` | 해석 호출 생략 시 NULL |
| — | 설명 모델 | `explanation_model` | `TEXT` | 허용 | `없음` | 정형 설명만 사용 시 NULL |
| — | 프롬프트 버전 | `prompt_version` | `TEXT` | NOT NULL | `없음` | 생성·검토 지침 버전 |
| — | 설명 방식 | `explanation_mode` | `VARCHAR(20)` | NOT NULL | `'RAG'` | RAG / TEMPLATE |
| — | 설명 검사 상태 | `explanation_status` | `VARCHAR(24)` | NOT NULL | `'NOT_CHECKED'` | NOT_CHECKED / CHECKS_PASSED / NEEDS_REVIEW / FALLBACK |
| — | 최종 안내 | `final_message` | `TEXT` | 허용 | `없음` | 추천 요약 또는 0건 안내; 자유문장 완전 검증 보장 아님 |
| — | 후보 수 | `candidate_count` | `INTEGER` | NOT NULL | `0` | 필터 통과 수; 실제 표시 수와 구분 |
| — | AI 사용량 | `ai_usage_json` | `JSONB` | NOT NULL | `'{}'::jsonb` | 해석·설명·검토별 실제 usage·비용; 비밀키/전체 추론 금지 |
| — | 검사 내역 | `check_report` | `JSONB` | NOT NULL | `'{}'::jsonb` | 수치·근거 연결 검사와 모델/사람 검토를 구분 |
| — | 실패 코드 | `error_code` | `TEXT` | 허용 | `없음` | 검색 0건과 실행 실패 구분 |
| — | 실행 시각 | `created_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 추천 시작 |
| — | 종료 시각 | `completed_at` | `TIMESTAMPTZ` | 허용 | `없음` | 완료·0건·실패 시 |

**테이블 제약·인덱스**

- `UNIQUE (id, consultation_id)`
- `CHECK (status IN ('RUNNING', 'COMPLETED', 'NO_MATCH', 'FAILED'))`
- `CHECK (explanation_mode IN ('RAG', 'TEMPLATE'))`
- `CHECK (explanation_status IN ('NOT_CHECKED', 'CHECKS_PASSED', 'NEEDS_REVIEW', 'FALLBACK'))`
- `CHECK (candidate_count >= 0)`
- `CHECK (status <> 'NO_MATCH' OR candidate_count = 0)`
- `CHECK (status <> 'COMPLETED' OR candidate_count > 0)`
- `CHECK (status = 'RUNNING' OR completed_at IS NOT NULL)`
- `CHECK (jsonb_typeof(input_snapshot) = 'object')`
- `CHECK (jsonb_typeof(ai_usage_json) = 'object')`
- `CHECK (jsonb_typeof(check_report) = 'object')`
- `CHECK (previous_recommendation_id IS NULL OR previous_recommendation_id <> id)`
- `FK (consultation_id) → consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (condition_version_id, consultation_id) → condition_versions (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- `FK (previous_recommendation_id, consultation_id) → recommendations (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- 조회/중복 제한 인덱스: `(consultation_id, created_at DESC)`
- 완료 실행은 덮어쓰지 않는다. 이력 조회에 AI를 재호출하지 않는다. 새 추천은 새 행으로 저장하며 최신성·실제 가입 가능은 별도다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### recommendation_sources — 추천에 사용한 수집본

여러 수집 범위·0건 추천에도 당시 검색 대상 수집본 보존

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 추천 실행 | `recommendation_id` | `BIGINT` | NOT NULL | `없음` | 회원 추천과 함께 삭제 |
| PK,FK | 수집 범위 | `scope_id` | `BIGINT` | NOT NULL | `없음` | 검색에 사용한 범위 |
| FK | 수집 실행 | `run_id` | `BIGINT` | NOT NULL | `없음` | 같은 범위의 승인된 공개 수집본 |

**테이블 제약·인덱스**

- `UNIQUE (recommendation_id, run_id)`
- `FK (recommendation_id) → recommendations (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (run_id, scope_id) → collection_runs (id, scope_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- run_id가 SUCCEEDED/PUBLISHED이고 실행 시 사용한 조건의 상품군에 맞는지는 서버가 확인한다. 0건이어도 검색 범위와 수집본을 남긴다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### recommendation_items — 추천 후보

표시 후보와 당시 금리·조건·계산·추천 이유

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 후보 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 상품 선택·상세 연결 기준 |
| FK | 추천 실행 | `recommendation_id` | `BIGINT` | NOT NULL | `없음` | 추천 삭제 시 함께 삭제 |
| FK | 사용 수집 실행 | `collection_run_id` | `BIGINT` | NOT NULL | `없음` | 이 추천에 기록된 수집본 |
| FK | 상품 | `product_id` | `BIGINT` | NOT NULL | `없음` | 해당 수집본에서 관측한 상품 |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 당시 원문·조건 버전 |
| FK | 옵션 | `option_id` | `BIGINT` | NOT NULL | `없음` | 같은 상품 버전의 옵션만 허용 |
| FK | 사용 정제 결과 | `normalization_id` | `BIGINT` | 허용 | `없음` | 같은 상품 버전에 연결된 정제 결과 |
| UQ | 순위 | `rank_no` | `INTEGER` | NOT NULL | `없음` | 추천 실행 안에서 유일 |
| — | 상품 스냅샷 | `product_snapshot` | `JSONB` | NOT NULL | `없음` | 표시 이름·당시 금리·기간·상태 등 |
| — | 계산 결과 | `calculation_json` | `JSONB` | NOT NULL | `없음` | 예상 이자·상환 시나리오; 없는 값을 생성하지 않음 |
| — | 계산 가정 | `assumptions_json` | `JSONB` | NOT NULL | `없음` | 원금·기간·금리 출처·세금·누락 비용 등 |
| — | 서버 비교 근거 | `rule_evidence_json` | `JSONB` | NOT NULL | `없음` | 실제로 성립한 근거·비교 범위 |
| — | 후보 그룹 | `candidate_group` | `VARCHAR(24)` | NOT NULL | `없음` | CURRENT_MATCH / NEEDS_CONFIRMATION |
| — | 표시 명세 버전 | `presentation_version` | `TEXT` | NOT NULL | `없음` | recommendation-presentation-v1 |
| — | 당시 표시 결과 | `presentation_snapshot` | `JSONB` | NOT NULL | `없음` | 금리 구성·미확인 안내·선택 질문; 과거 조회의 기준 |
| — | 최종 추천 이유 | `reason_text` | `TEXT` | 허용 | `없음` | 표시한 설명; 참조 근거는 별도 표 |

**테이블 제약·인덱스**

- `UNIQUE (recommendation_id, rank_no)`
- `UNIQUE (recommendation_id, option_id)`
- `UNIQUE (id, recommendation_id, product_version_id)`
- `UNIQUE (id, recommendation_id)`
- `CHECK (rank_no > 0)`
- `CHECK (jsonb_typeof(product_snapshot) = 'object')`
- `CHECK (jsonb_typeof(calculation_json) = 'object')`
- `CHECK (jsonb_typeof(assumptions_json) = 'object')`
- `CHECK (jsonb_typeof(rule_evidence_json) = 'object')`
- `CHECK (candidate_group IN ('CURRENT_MATCH', 'NEEDS_CONFIRMATION'))`
- `CHECK (jsonb_typeof(presentation_snapshot) = 'object')`
- `CHECK (presentation_snapshot ?& ARRAY['rate_breakdown','unconfirmed_conditions','follow_up_prompts'])`
- `CHECK (jsonb_typeof(presentation_snapshot->'rate_breakdown') = 'object')`
- `CHECK (jsonb_typeof(presentation_snapshot->'unconfirmed_conditions') = 'array')`
- `CHECK (jsonb_typeof(presentation_snapshot->'follow_up_prompts') = 'array')`
- `FK (recommendation_id) → recommendations (id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (recommendation_id, collection_run_id) → recommendation_sources (recommendation_id, run_id) ON DELETE NO ACTION ON UPDATE NO ACTION`; `DEFERRABLE INITIALLY DEFERRED`
- `FK (collection_run_id, product_id, product_version_id) → collection_observations (run_id, product_id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (option_id, product_version_id) → product_options (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (product_version_id, normalization_id) → product_normalizations (product_version_id, normalization_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### retrieval_evidence — 실행별 검색 근거

모델에 실제 전달한 근거 구절과 검색 순서 보존

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 검색 근거 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 모델에 제공하는 근거 식별자 |
| FK | 추천 실행 | `recommendation_id` | `BIGINT` | NOT NULL | `없음` | 후보와 같은 실행 |
| FK | 추천 후보 | `item_id` | `BIGINT` | NOT NULL | `없음` | 후보별 상품 버전 제한 |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 후보와 문단의 버전 동일 보장 |
| FK | 원문 구간 | `chunk_id` | `BIGINT` | NOT NULL | `없음` | rag_chunks 참조 |
| — | 검색 순서 | `retrieval_rank` | `INTEGER` | NOT NULL | `없음` | 후보별 검색 순위 |
| — | 검색 점수 | `retrieval_score` | `NUMERIC(12,8)` | 허용 | `없음` | 검색기별 의미가 달라 0~1로 강제하지 않음 |
| — | 전달한 원문 | `text_snapshot` | `TEXT` | NOT NULL | `없음` | 실제로 모델에 전달한 구절; 사용자 입력 추가 금지 |
| — | 검색 시각 | `retrieved_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 현재·과거 근거 구분 |

**테이블 제약·인덱스**

- `UNIQUE (recommendation_id, item_id, chunk_id)`
- `UNIQUE (id, recommendation_id, item_id)`
- `CHECK (retrieval_rank > 0)`
- `FK (item_id, recommendation_id, product_version_id) → recommendation_items (id, recommendation_id, product_version_id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (chunk_id, product_version_id) → rag_chunks (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- FK와 구절 존재 확인은 해당 설명을 의미적으로 뒷받침한다는 보장이 아니다. 출처 승인·본문 적용 범위·문단 누락은 별도 검사·평가한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### recommendation_claims — 추천 설명의 주장

설명 문장별 근거·수치·검사 결과를 구분

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 주장 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | 문장 또는 독립 주장 단위 |
| FK | 추천 실행 | `recommendation_id` | `BIGINT` | NOT NULL | `없음` | 같은 후보·근거로 연결 |
| FK | 추천 후보 | `item_id` | `BIGINT` | NOT NULL | `없음` | 해당 후보의 주장 |
| UQ | 주장 순서 | `claim_no` | `INTEGER` | NOT NULL | `없음` | 후보 내 순서 |
| — | 주장 종류 | `claim_type` | `VARCHAR(16)` | NOT NULL | `없음` | DOCUMENT / COMPUTED |
| — | 설명 내용 | `claim_text` | `TEXT` | NOT NULL | `없음` | AI 초안 또는 실제 표시 문장 |
| — | 계산 근거 키 | `computed_fact_key` | `TEXT` | 허용 | `없음` | 서버 근거 코드; DOCUMENT이면 NULL |
| — | 코드 검사 | `rule_check_status` | `VARCHAR(16)` | NOT NULL | `'NOT_CHECKED'` | NOT_CHECKED / PASSED / FAILED |
| — | 모델 검토 | `model_review_status` | `VARCHAR(20)` | NOT NULL | `'NOT_REVIEWED'` | NOT_REVIEWED / SUPPORTED / CONTRADICTED / INSUFFICIENT |
| — | 사람 검토 | `human_review_status` | `VARCHAR(20)` | NOT NULL | `'NOT_REVIEWED'` | NOT_REVIEWED / APPROVED / REJECTED |
| — | 검토 내역 | `review_report` | `JSONB` | NOT NULL | `'{}'::jsonb` | 검토 주체·기준·시각·사유 |

**테이블 제약·인덱스**

- `UNIQUE (item_id, claim_no)`
- `UNIQUE (id, recommendation_id, item_id)`
- `CHECK (claim_no > 0)`
- `CHECK (claim_type IN ('DOCUMENT', 'COMPUTED'))`
- `CHECK (rule_check_status IN ('NOT_CHECKED', 'PASSED', 'FAILED'))`
- `CHECK (model_review_status IN ('NOT_REVIEWED', 'SUPPORTED', 'CONTRADICTED', 'INSUFFICIENT'))`
- `CHECK (human_review_status IN ('NOT_REVIEWED', 'APPROVED', 'REJECTED'))`
- `CHECK ((claim_type = 'COMPUTED') = (computed_fact_key IS NOT NULL))`
- `CHECK (jsonb_typeof(review_report) = 'object')`
- `FK (item_id, recommendation_id) → recommendation_items (id, recommendation_id) ON DELETE CASCADE ON UPDATE NO ACTION`
- DOCUMENT 주장의 인용 유무·뜻의 적합성과 COMPUTED 코드가 실제 성립하는지는 서버/평가 규칙으로 확인한다. 단일 truth_verified 플래그를 두지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### claim_evidence — 주장과 원문 근거 연결

주장별 여러 근거와 같은 추천·후보 소속 강제

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK,FK | 주장 | `claim_id` | `BIGINT` | NOT NULL | `없음` | recommendation_claims 참조 |
| PK,FK | 검색 근거 | `evidence_id` | `BIGINT` | NOT NULL | `없음` | retrieval_evidence 참조 |
| FK | 추천 실행 | `recommendation_id` | `BIGINT` | NOT NULL | `없음` | 두 부모의 실행과 동일 |
| FK | 추천 후보 | `item_id` | `BIGINT` | NOT NULL | `없음` | 두 부모의 후보와 동일 |

**테이블 제약·인덱스**

- `FK (claim_id, recommendation_id, item_id) → recommendation_claims (id, recommendation_id, item_id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (evidence_id, recommendation_id, item_id) → retrieval_evidence (id, recommendation_id, item_id) ON DELETE CASCADE ON UPDATE NO ACTION`
- 두 복합 FK가 다른 사용자·실행·상품의 근거를 붙이는 것을 방지한다. 의미적 지지 여부는 별도이며 문서 주장이 자동 공개되기 전 근거 연결 정책을 검사한다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

### recommendation_condition_evaluations — 추천 당시 조건별 판정

조건별 조회·검토용 개인 판정; 당시 근거와 안내 보존

| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |
|---|---|---|---|---|---|---|
| PK | 판정 ID | `id` | `BIGINT` | NOT NULL | `IDENTITY` | API 조건별 참조 |
| FK | 추천 실행 | `recommendation_id` | `BIGINT` | NOT NULL | `없음` | 회원 삭제 대상 |
| FK | 추천 후보 | `item_id` | `BIGINT` | NOT NULL | `없음` | 같은 추천·상품 버전 |
| FK | 상품 버전 | `product_version_id` | `BIGINT` | NOT NULL | `없음` | 조건과 후보 소속 일치 |
| FK | 상품 조건 | `product_condition_id` | `BIGINT` | NOT NULL | `없음` | 당시 사용한 불변 조건 |
| FK | 사용 검토 | `review_id` | `BIGINT` | 허용 | `없음` | 미지원 조건 보완에 사용한 검토 |
| — | 개인 충족 상태 | `result` | `VARCHAR(20)` | NOT NULL | `없음` | MET / NOT_MET / UNKNOWN / FUTURE / UNINTERPRETABLE |
| — | 혜택 처리 | `benefit_status` | `VARCHAR(20)` | NOT NULL | `없음` | APPLIED / EXCLUDED / POTENTIAL / NOT_APPLICABLE |
| — | 판정 주체 | `evaluator_kind` | `VARCHAR(12)` | NOT NULL | `없음` | RULE / AI_ASSISTED |
| — | 판정 버전 | `evaluator_version` | `TEXT` | NOT NULL | `없음` | 실행한 규칙·정책 버전 |
| — | 사유 코드 | `reason_code` | `TEXT` | NOT NULL | `없음` | MISSING_INPUT / USER_DECLINED 등 조건 계약 참조 |
| — | 당시 판단 근거 | `evaluation_snapshot` | `JSONB` | NOT NULL | `없음` | 사용자 값·조건 역할·시점·근거 및 당시 공개 검사 결과 |
| — | 표시 문구 | `display_text` | `TEXT` | NOT NULL | `없음` | 고객에게 보여준 당시 문구 |
| — | 판정 시각 | `evaluated_at` | `TIMESTAMPTZ` | NOT NULL | `CURRENT_TIMESTAMP` | 새 추천은 새 판정 |

**테이블 제약·인덱스**

- `UNIQUE (item_id, product_condition_id)`
- `UNIQUE (id, item_id)`
- `CHECK (result IN ('MET', 'NOT_MET', 'UNKNOWN', 'FUTURE', 'UNINTERPRETABLE'))`
- `CHECK (benefit_status IN ('APPLIED', 'EXCLUDED', 'POTENTIAL', 'NOT_APPLICABLE'))`
- `CHECK (evaluator_kind IN ('RULE', 'AI_ASSISTED'))`
- `CHECK (jsonb_typeof(evaluation_snapshot) = 'object')`
- `CHECK (benefit_status <> 'APPLIED' OR result = 'MET')`
- `CHECK (evaluator_kind <> 'AI_ASSISTED' OR review_id IS NOT NULL)`
- `FK (item_id, recommendation_id, product_version_id) → recommendation_items (id, recommendation_id, product_version_id) ON DELETE CASCADE ON UPDATE NO ACTION`
- `FK (product_condition_id, product_version_id) → product_conditions (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- `FK (review_id, product_condition_id, product_version_id) → product_condition_reviews (id, product_condition_id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION`
- 사용자 거절은 EXCLUDED와 USER_DECLINED로 남기며 객관적 미충족으로 바꾸지 않는다. FUTURE는 실행 의향과 달성 실적을 구분한다. 과거 판정과 표시 결과는 재계산·AI 재생성하지 않는다.
- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.

## 전체 외래키와 삭제 정책

| 자식 테이블 | 자식 컬럼 | 부모와 참조 컬럼 | 부모 삭제 시 | 지연 검사 |
|---|---|---|---|---|
| `collection_runs` | `scope_id` | `collection_scopes (id)` | RESTRICT | 즉시 |
| `collection_pages` | `run_id` | `collection_runs (id)` | RESTRICT | 즉시 |
| `products` | `institution_id, source_key` | `institutions (id, source_key)` | RESTRICT | 즉시 |
| `product_versions` | `product_id` | `products (id)` | RESTRICT | 즉시 |
| `product_options` | `product_version_id` | `product_versions (id)` | RESTRICT | 즉시 |
| `collection_observations` | `run_id` | `collection_runs (id)` | RESTRICT | 즉시 |
| `collection_observations` | `product_version_id, product_id` | `product_versions (id, product_id)` | RESTRICT | 즉시 |
| `collection_observations` | `page_id, run_id` | `collection_pages (id, run_id)` | RESTRICT | 즉시 |
| `scope_product_states` | `scope_id` | `collection_scopes (id)` | RESTRICT | 즉시 |
| `scope_product_states` | `product_id` | `products (id)` | RESTRICT | 즉시 |
| `scope_product_states` | `product_version_id, product_id` | `product_versions (id, product_id)` | RESTRICT | 즉시 |
| `scope_product_states` | `last_seen_run_id, scope_id` | `collection_runs (id, scope_id)` | RESTRICT | 즉시 |
| `scope_product_states` | `evaluated_run_id, scope_id` | `collection_runs (id, scope_id)` | RESTRICT | 즉시 |
| `scope_product_states` | `last_seen_run_id, product_id, product_version_id` | `collection_observations (run_id, product_id, product_version_id)` | RESTRICT | 즉시 |
| `product_channels` | `product_id` | `products (id)` | RESTRICT | 즉시 |
| `savings_product_terms` | `product_version_id` | `product_versions (id)` | RESTRICT | 즉시 |
| `savings_option_terms` | `option_id` | `product_options (id)` | RESTRICT | 즉시 |
| `loan_product_terms` | `product_version_id` | `product_versions (id)` | RESTRICT | 즉시 |
| `loan_option_terms` | `option_id` | `product_options (id)` | RESTRICT | 즉시 |
| `credit_rate_points` | `option_id` | `product_options (id)` | RESTRICT | 즉시 |
| `pension_product_terms` | `product_version_id` | `product_versions (id)` | RESTRICT | 즉시 |
| `pension_metrics` | `option_id` | `product_options (id)` | RESTRICT | 즉시 |
| `pension_insurance_terms` | `product_version_id` | `product_versions (id)` | RESTRICT | 즉시 |
| `product_normalizations` | `product_version_id` | `product_versions (id)` | RESTRICT | 즉시 |
| `product_normalizations` | `normalization_id` | `normalization_results (id)` | RESTRICT | 즉시 |
| `rag_documents` | `product_version_id` | `product_versions (id)` | RESTRICT | 즉시 |
| `rag_chunks` | `document_id, product_version_id` | `rag_documents (id, product_version_id)` | RESTRICT | 즉시 |
| `oauth_accounts` | `user_id` | `users (id)` | CASCADE | 즉시 |
| `oauth_accounts` | `provider_id` | `oauth_providers (id)` | RESTRICT | 즉시 |
| `consultations` | `user_id` | `users (id)` | CASCADE | 즉시 |
| `consultations` | `current_condition_id, id` | `condition_versions (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `consultation_messages` | `consultation_id` | `consultations (id)` | CASCADE | 즉시 |
| `condition_versions` | `consultation_id` | `consultations (id)` | CASCADE | 즉시 |
| `condition_versions` | `source_message_id, consultation_id` | `consultation_messages (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `condition_bank_rules` | `condition_version_id` | `condition_versions (id)` | CASCADE | 즉시 |
| `condition_bank_rules` | `institution_id` | `institutions (id)` | RESTRICT | 즉시 |
| `condition_proposals` | `consultation_id` | `consultations (id)` | CASCADE | 즉시 |
| `condition_proposals` | `base_condition_id, consultation_id` | `condition_versions (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `condition_proposals` | `request_message_id, consultation_id` | `consultation_messages (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `condition_proposals` | `applied_condition_id, consultation_id` | `condition_versions (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `clarification_questions` | `consultation_id` | `consultations (id)` | CASCADE | 즉시 |
| `clarification_questions` | `proposal_id, consultation_id` | `condition_proposals (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `clarification_questions` | `question_message_id, consultation_id` | `consultation_messages (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `clarification_questions` | `answer_message_id, consultation_id` | `consultation_messages (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `recommendations` | `consultation_id` | `consultations (id)` | CASCADE | 즉시 |
| `recommendations` | `condition_version_id, consultation_id` | `condition_versions (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `recommendations` | `previous_recommendation_id, consultation_id` | `recommendations (id, consultation_id)` | NO ACTION | 트랜잭션 끝 |
| `recommendation_sources` | `recommendation_id` | `recommendations (id)` | CASCADE | 즉시 |
| `recommendation_sources` | `run_id, scope_id` | `collection_runs (id, scope_id)` | RESTRICT | 즉시 |
| `recommendation_items` | `recommendation_id` | `recommendations (id)` | CASCADE | 즉시 |
| `recommendation_items` | `recommendation_id, collection_run_id` | `recommendation_sources (recommendation_id, run_id)` | NO ACTION | 트랜잭션 끝 |
| `recommendation_items` | `collection_run_id, product_id, product_version_id` | `collection_observations (run_id, product_id, product_version_id)` | RESTRICT | 즉시 |
| `recommendation_items` | `option_id, product_version_id` | `product_options (id, product_version_id)` | RESTRICT | 즉시 |
| `recommendation_items` | `product_version_id, normalization_id` | `product_normalizations (product_version_id, normalization_id)` | RESTRICT | 즉시 |
| `retrieval_evidence` | `item_id, recommendation_id, product_version_id` | `recommendation_items (id, recommendation_id, product_version_id)` | CASCADE | 즉시 |
| `retrieval_evidence` | `chunk_id, product_version_id` | `rag_chunks (id, product_version_id)` | RESTRICT | 즉시 |
| `recommendation_claims` | `item_id, recommendation_id` | `recommendation_items (id, recommendation_id)` | CASCADE | 즉시 |
| `claim_evidence` | `claim_id, recommendation_id, item_id` | `recommendation_claims (id, recommendation_id, item_id)` | CASCADE | 즉시 |
| `claim_evidence` | `evidence_id, recommendation_id, item_id` | `retrieval_evidence (id, recommendation_id, item_id)` | CASCADE | 즉시 |
| `product_conditions` | `product_version_id, normalization_id` | `product_normalizations (product_version_id, normalization_id)` | RESTRICT | 즉시 |
| `product_condition_reviews` | `product_condition_id, product_version_id` | `product_conditions (id, product_version_id)` | RESTRICT | 즉시 |
| `recommendation_condition_evaluations` | `item_id, recommendation_id, product_version_id` | `recommendation_items (id, recommendation_id, product_version_id)` | CASCADE | 즉시 |
| `recommendation_condition_evaluations` | `product_condition_id, product_version_id` | `product_conditions (id, product_version_id)` | RESTRICT | 즉시 |
| `recommendation_condition_evaluations` | `review_id, product_condition_id, product_version_id` | `product_condition_reviews (id, product_condition_id, product_version_id)` | RESTRICT | 즉시 |

## 삭제·갱신·보존 정책

| 상황 | 처리 | 이유 |
|---|---|---|
| 상품이 정상 수집 목록에서 빠짐 | `scope_product_states.listing_status = 'ABSENT'`; 신규 추천 제외 | 수집 실패와 구분하고 과거 상품·옵션·추천을 보존 |
| 금리·조건·옵션 구성 변경 | 새 `product_versions`와 해당 버전 옵션·상세 저장 | 과거 추천을 최신 값으로 덮어쓰지 않음 |
| 같은 내용의 다음 날 수집 | 기존 버전을 재사용하고 `collection_observations`에 재관측 기록 | 불필요한 버전·AI 호출 감소 |
| 문장 해석 맥락·정제 규칙 변경 | 새 정제 실행·연결을 저장하고 현재 연결만 전환 | 과거 추천이 참조하는 정제 결과는 유지 |
| 회원 실제 삭제 | `users → oauth_accounts`와 `users → consultations → 메시지/조건/제안/질문/추천 → 후보/검색근거/주장/연결`에 CASCADE | 외부 로그인 연결·개인 상담·입력 스냅샷까지 함께 삭제 |
| 외부 로그인 계정 해제 | 해당 `oauth_accounts`만 삭제; 마지막 로그인 수단은 서버에서 해제 금지 | 상담·추천 소유 회원은 유지 |
| 로그인 제공자 설정 삭제 | 연결 계정이 있으면 RESTRICT; 일반 중단은 enabled=false | 공통 제공자 설정이 회원 탈퇴로 지워지지 않음 |
| 공시·정제·RAG 원문 삭제 | 원칙적으로 RESTRICT; 물리 삭제 대신 상태·보존 정책 | 다른 추천이 사용한 공통 원문을 개인 탈퇴와 함께 지우지 않음 |
| FK로 참조된 ID 변경 | 모두 `ON UPDATE NO ACTION`; ID는 불변 | 변경은 ID 변경보다 새 버전·행으로 표현 |

CASCADE는 항상 **부모 삭제 → 자식 삭제**다. 추천 후보가 공시 상품을 참조한다고 후보 삭제가 상품으로 역전파하지 않는다. 개인 데이터는 user 소유 그래프 아래에만 둔다. 공통 `normalization_results`·`rag_documents`에는 개인 상담/사용자 프롬프트를 저장하지 않는다. 운영 로그·백업·외부 모델 공급자 보존분은 FK CASCADE 대상이 아니므로 별도 보존·삭제 정책이 필요하다.

개인 그래프의 상담 간 교차 참조에는 복합 FK를 사용한다. 상담 전체 삭제 시 메시지·조건·질문 등 서로 참조하는 행이 모두 없어지므로 `NO ACTION DEFERRABLE INITIALLY DEFERRED`로 트랜잭션 종료 시 일관성을 확인한다. 무조건 `SET NULL`을 적용해 잘못된 참조를 숨기지 않는다. 특히 복합 FK에 단순 SET NULL을 걸어 필수 상담 ID까지 NULL로 만드는 설계는 피했다.

## 관계와 제약의 핵심 예시

1. `products`의 회사·출처·상품군·외부 키는 중복할 수 없다. 연금처럼 안정된 코드가 없으면 이름만으로 키를 만들지 않고 검토된 매핑을 선행한다.
2. `product_options`는 상품 버전별 옵션 키가 유일하다. 24개월 옵션만 빠지면 새 버전에서 그 옵션만 없어지고 과거 버전의 옵션은 남는다.
3. 수집 페이지는 `(run_id, page_no, attempt_no)`가 유일하다. 2페이지 재시도는 별도 시도로 남기고 원문과 실패를 덮어쓰지 않는다.
4. 조건과 메시지에는 `(id, consultation_id)` 유일 제약을 두고 복합 FK로 다른 상담의 조건·질문 답변을 연결하지 못하게 한다.
5. 진행 중 제안·질문은 상담당 하나만 허용하는 부분 UNIQUE 인덱스를 둔다. 초기 구현을 단순화하는 설계 가정이며, 복수 대기 질문이 필요해지면 정책과 인덱스를 함께 바꾼다.
6. `recommendation_items`는 수집 관측·상품 버전·옵션을 복합 FK로 맞춘다. 표시 순위와 동일 옵션은 같은 실행에서 중복할 수 없다.
7. `retrieval_evidence`의 후보와 근거 구간은 같은 상품 버전을 참조해야 한다. `claim_evidence`는 같은 추천·후보의 주장과 근거만 연결할 수 있다.
8. 버전별 정제 연결은 이력을 삭제하지 않고 필드 묶음별 `is_current` 하나만 허용한다. 과거 추천이 사용하는 연결을 새 결과로 덮어쓰지 않는다.

## DB 제약과 서버에서 검사할 일을 구분

| DB가 강제하는 것 | 별도 서버·운영·평가가 필요한 것 |
|---|---|
| FK 대상의 존재·같은 상담/상품 버전 연결 | 권한 있는 사용자의 요청인지, 행 접근 권한 |
| 외부 계정 `(provider_id, subject)` 중복 금지·회원/제공자 FK | OAuth/OIDC 토큰 검증, 계정 연결 재인증·마지막 로그인 수단 유지·서비스 세션 |
| 수집 페이지·버전·옵션 키의 중복 금지 | 전 권역·페이지 완전성, 소스 중복·식별키의 실제 의미 |
| 양수 금액·기간, 허용 상태 코드 | 상품군별 필수 입력·소득/한도/상환 조건의 정확한 해석 |
| 현재 질문/제안/정제 연결의 중복 제한 | 오래된 제안의 재적용 방지, 조건 갱신 동시성 |
| 상품군별 원문·옵션의 FK 존재 | 부모 상품군에 맞는 상세가 정확히 하나 존재하는지 |
| RAG 구간·후보의 같은 버전 | 원문이 실제로 설명의 주장을 지지하는지, 누락·과장 |
| 부분적인 상태·시각·JSON 종류 CHECK | JSON의 전체 스키마·금리의 NaN/단위·원문 적용 시점·공식 URL 검토 |

JSON의 예: `condition_versions.extra_conditions`는 상환 선호, CB·점수 등 상품군별 추가 조건을 버전 있는 스키마로 검사한다. 우대 제외 선택은 `benefit_preferences`가 원본이며 급여이체 거절 등을 별도 중복 키로 저장하지 않는다. 월 납입액·목돈·대출액·기간은 공통 컬럼이 원본이며 JSON에 중복 키로 저장하지 않는다. 은행 선호는 `condition_bank_rules`의 FK 행을 사용한다. `normalization_results.output_json`은 분류·세부 조건·AND/OR·상한·원문 근거·미확인 상태를 포함하되 실행 가능한 SQL이나 임의 코드로 평가하지 않는다.

## 서비스 동작과 연결하는 트랜잭션

- **수집 공개:** 완전성·품질 검사 → 수집본 승인 → 같은 범위의 PRESENT/ABSENT와 버전 연결 갱신을 한 트랜잭션으로 처리한다. 실행 순서 역전과 중복 공개는 범위별 잠금/버전 비교로 막는다. 이전 정상 수집의 옵션·제품 이력은 지우지 않는다.
- **조건 변경:** 요청의 기준 버전과 현재 포인터가 같은지 확인 → 새 `condition_versions`·은행 규칙 삽입 → 제안·질문 상태 반영 → `consultations.current_condition_id` 변경을 한 트랜잭션으로 처리한다. 금융회사의 새 상품으로 조건 버전을 임의 변경하지 않는다.
- **추천 완료:** 사용할 조건 버전·수집본을 확정하고 실행·후보·근거를 저장한다. RAG 생성 후 제한된 검사와 표시 정책을 적용한다. 완료된 행을 이력 조회 시 AI로 다시 작성하지 않는다. 설명 모델 실패는 NO_MATCH가 아니라 실패/정형 설명 대체로 구분한다.
- **회원 삭제:** 해당 소유자의 외부 로그인 연결과 상담 그래프를 CASCADE로 지운다. 공통 로그인 제공자 설정과 공개 공시/RAG 문서는 남는다. 세션 무효화·외부 제공자 연결 해제는 별도다.

## 인덱스와 확장 범위

PK·UNIQUE는 PostgreSQL에서 유일 인덱스를 제공하므로 같은 목적 인덱스를 중복 추가하지 않는다. FK 자식 컬럼에는 필요한 인덱스를 생성했다. 회원 이력은 `(user_id, updated_at DESC)`, 상담 메시지는 유일 순서, 추천 이력은 `(consultation_id, created_at DESC)`, 적금 비교는 기간·기본금리 인덱스를 출발점으로 한다. 최종 인덱스·파티셔닝은 실제 데이터량과 실행 계획으로 결정한다.

벡터 DB/차원/임베딩 모델은 확정하지 않았으므로 `vector(n)` 확장을 DDL에 강제하지 않았다. 짧은 원문은 FK 조회로 검색하고, 의미 검색을 추가하면 외부 인덱스 키와 모델 버전을 연결한다. 최신 추천은 현재 승인된 상품 버전·출처 확인 문서만 사용하며, 과거 추천은 당시 문단과 전달 구절을 보존한다.

기존 회원 선호 프로필·이용은행, 비회원 연결, 독립형 AI 호출 상세 로그, 채널 클릭 추적 등은 별도 요구가 확정되면 확장한다. AI 사용량은 정제 실행과 추천 실행 단계별 JSON에 기록하며 추론 토큰을 과금 출력에 이중 합산하지 않는다.

## 검증 범위·남은 결정

생성 파일과 DDL은 같은 메타데이터를 사용한다. 구조·FK·제약조건 동작 검사 결과는 [validation-results.json](validation-results.json)에 기록한다. 테스트 엔진과 버전, 실행한 검사·미실행 항목은 해당 파일을 기준으로 보고하며 운영 PostgreSQL 19에 배포한 것으로 취급하지 않는다.

실제 API 실응답의 상품·옵션 식별키, 사업자 옵션 차원, 연금 상품 매핑·단위, 타입별 상세의 완전성, JSON 스키마, 비회원 범위, 재추천의 상담 연결 정책, 원문 보존 기간과 DB 채택은 구현 전에 확정한다. 개인정보·금융상품 처리의 법적 적합성을 DDL이 보장하지 않는다.


## 조건 판정·표시 보존 추가 (2026-12-07)

[저장 계약](../조건_판정_저장_계약.md)을 따른다. 공통 상품 조건/검토와 개인 판정을 분리하고, H02의 금리·미확인 조건·질문은 당시 표시 스냅샷으로 읽는다. 완료 후 불변성·JSON 내부 참조·금리 계산은 애플리케이션 책임이다. 단일 후보의 normalization_id는 기존 대표 정제 참조이며 조건별로 사용한 정제 실행은 product_conditions.normalization_id가 원본이다. 같은 상품 버전 내 다른 정제 실행의 조건을 조합할 때의 호환성 검사는 서버 책임이다.

