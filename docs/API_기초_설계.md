# 시스템 흐름에 따른 API 기초 설계

작성일: 2026-12-01 (한국 시간)  
갱신일: 2026-12-07. 조건 판정·저장 보완은 [조건 판정 저장 계약](조건_판정_저장_계약.md)을 함께 따른다.

상태: 미구현 API 설계. 기존 초안 정책과 남은 결정은 유지하며, 사용자 승인된 조건 판정·표시 보존 요구는 2026-12-07 API·ERD·참조 DDL에 반영했다. 상세 범위는 조건 판정 저장 계약을 따른다.

## 1. 목적과 기준 문서

사용자가 AI와 조건을 구체화하며 금융상품을 찾고, 이전 추천을 당시 내용 그대로 다시 볼 수 있도록 시스템 사이의 입출력을 정한다. API는 시스템 사이의 요청·응답 약속이다. 테이블마다 CRUD API를 만드는 대신 사용자 행동과 서버 책임을 기준으로 나눈다.

- [AI 기반 금융 서비스 기획 문서](AI%20기반%20금융%20서비스%20기획%20문서.md): 사용자 여정과 시스템 행동의 원본.
- [행동별 데이터·출처·처리 결과](서비스_행동별_데이터_출처_처리결과.md): 아래 `0-*`, `1-*`, `2-*` 행동 번호의 기준. 원본의 ‘설명 검증’ 표현은 이 문서의 보완 내용을 따른다.
- [최신 ERD](erd/README.md), [스키마](erd/schema.sql): 40개 테이블의 관계와 상태 코드.
- [OAuth 로그인 설계](erd/OAuth_로그인_설계.md): 소셜 로그인 전용 가정.
- [인수인계](../handoff/Agent.md): 현재 범위와 미결정 사항.

MVP 상품은 DEPOSIT, SAVING, MORTGAGE, JEONSE, CREDIT, BUSINESS_LOAN이다. 연금은 확장 설계이며 이 API의 공개 상품군에서 제외한다. 직접 가입·대출 실행 API는 만들지 않는다.

### 초안에서 사용하는 가정

1. 로그인 회원의 상담을 기준으로 한다. 비회원 상담은 범위 밖이며 상품 일반 조회만 공개로 제안한다.
2. 브라우저용 JSON HTTP API `/api/v1`을 사용한다. 서버 세션 쿠키를 예시로 하며 실제 세션 저장소·프레임워크·제공자는 미정이다. 쿠키는 Secure·HttpOnly로 설정하고 상태 변경 요청에 CSRF 방어를 적용한다.
3. 메시지 처리는 우선 동기 응답으로 설명한다. 내부 AI 시간 제한과 제한된 재시도를 두며 장시간 작업 큐·SSE는 후속 결정이다. 처리 도중 연결이 끊겨도 같은 요청의 재전송으로 결과를 복구할 수 있어야 한다.
4. 과거 조건 재사용은 **같은 상담 안에서** 새 조건 버전·새 추천 실행을 만드는 방식으로 제안한다. 과거 추천을 보기만 하는 경우 현재 조건을 바꾸지 않는다. 재추천의 상담 연결 정책은 최종 확정 전이다.
5. 수집·정제·검색·검사는 내부 함수 계약으로 기술한다. 같은 서버의 모듈일 수 있으며 각 기능을 별도 HTTP 서비스로 배포한다는 뜻이 아니다.

## 2. 전체 흐름과 행동 번호

```mermaid
sequenceDiagram
    participant J as 수집 작업
    participant F as FINLIFE
    participant B as 서비스 서버
    participant D as DB
    participant A as AI API
    participant U as 사용자 화면
    J->>F: 범위별 전체 페이지 요청 (0-1)
    J->>D: 원문·실행 기록 저장 (0-2~0-3)
    J->>A: 변경 문장 정제 (0-6)
    J->>D: 검사 후 상품 버전·등재 상태 공개 (0-4~0-8)
    U->>B: 로그인 후 상담 생성
    U->>B: 메시지·현재 조건 버전 전달 (1-1)
    B->>D: 현재 조건·최근 대화 조회 (1-2)
    B->>A: 요청 해석 (1-3~1-4)
    alt 확인 필요
        B->>D: 미확정 제안·질문 저장 (1-5A)
        B-->>U: QUESTION
    else 검색 가능
        B->>D: 조건 버전 확정·후보 조회 (1-5B~1-6)
        B->>D: 후보와 같은 상품 버전의 원문 검색
        B->>A: 근거와 계산값으로 설명 생성 (1-7B)
        B->>D: 검사·최종 결과 저장 (1-8)
        B-->>U: RECOMMENDATION 또는 NO_MATCH (1-9)
    end
    U->>B: 과거 추천 상세 조회 (2-1)
    B->>D: 소유권 검사 후 당시 기록 조회 (2-2~2-4)
    B-->>U: 저장된 당시 조건·상품·설명 (2-5)
```

| 행동 묶음 | 의미 | API/내부 계약 |
|---|---|---|
| 0-1~0-3 | 수집 요청·완전성 검사·원문 저장 | I01~I02 |
| 0-4~0-5 | 신규·변경·미등재 판별·규칙 변환 | I03 |
| 0-6~0-7 | 변경 문장 AI 정제·검사 | I04 |
| 0-8 | 승인 데이터 공개 | I05 |
| 1-1~1-5B | 메시지 접수·해석·질문·조건 확정 | C01~C05, I06 |
| 1-6~1-9 | 후보 선정·RAG 설명·검사·응답 | C03/C05, I07~I09 |
| 1-10 | 추가 입력·화면 복원 | C02~C05 |
| 2-1~2-5 | 회원 이력·당시 결과 조회 | H01~H03 |
| 2-6 | 과거 조건으로 최신 데이터 재추천 | H04 |
| 보완 행동 AUTH | 로그인·계정 연결·탈퇴 | A01~A09 |
| 보완 행동 CATALOG | 일반 조회·비교·공식 경로 | P01~P05 |

AUTH와 CATALOG는 기획의 지원 기능을 구체화한 이름이며 원문에 없는 행동 번호를 원래 번호처럼 사용하지 않는다.

## 3. 공통 요청·응답 약속

- `{id}`는 경로 변수, `?limit=20`은 조회 조건, JSON 본문은 생성·변경 입력이다. 표의 `?`는 선택 필드이고 그 외는 필수다. GET은 본문을 받지 않는다.
- ID는 JSON 문자열로 전송한다(예: `"101"`). 예제 숫자는 가상이다. 서버가 발급하며 ID를 안다는 이유만으로 접근을 허용하지 않는다.
- 금액은 원 단위 정수의 문자열, 금리는 십진 문자열로 전송한다. `"3.5"`는 연 3.5%, 우대폭 `"0.3"`은 0.3%p다. 월 납입액·대출액·상환예산은 다른 필드다. 미공시는 `null`이며 0으로 대체하지 않는다.
- 날짜는 `YYYY-MM-DD`, 사건 시각은 시간대가 있는 ISO 8601 문자열이다. 화면은 한국 시간으로 표시한다. 원천 시간대가 불명확한 값은 별도 원천 필드로 유지한다.
- 성공 응답은 `{ "data": ... }`, 목록은 `{ "data": [...], "page": { "next_cursor": null } }`다. 목록 `limit`은 기본 20, 최대 100 제안이다. 커서는 서버가 생성하며 같은 필터에서만 재사용한다.
- 개인 자원은 세션의 회원으로 범위를 제한한다. 요청 본문의 `user_id`, 상품 순위·계산값·검증 상태는 클라이언트가 지정하지 못한다. 소유하지 않은 ID는 정보 노출을 줄이기 위해 404로 응답한다.
- 개인 응답은 `Cache-Control: no-store`로 제공한다. 공개 상품 응답에는 공시·수집 시점을 넣는다. DB 원문·내부 프롬프트·인증 토큰·모델 내부 추론은 공개하지 않는다.
- 상태 변경 요청에서 허용하지 않은 필드는 거부한다. 명시적으로 허용한 선택 필드만 `null`로 비울 수 있다. 조건 제거는 5절의 `unset` 연산으로 표현한다.

### 동시 변경과 중복 요청

상담을 변경하는 C03/C05/H04에는 `base_condition_id`가 필수다. 최초 조건이 없을 때만 `null`이다. 서버의 현재 조건과 다르면 409 `CONDITION_VERSION_CONFLICT`를 반환한다. 해석 전과 적용 트랜잭션 시 다시 검사한다. AI 호출 동안 DB 트랜잭션을 열어두지 않는다.

모든 POST와 PATCH 및 계정 해제·탈퇴 DELETE에 `Idempotency-Key` 헤더를 요구하는 것으로 제안한다. 같은 회원·작업 종류·키의 같은 입력은 같은 논리 결과로 복구하고, 다른 입력은 409 `IDEMPOTENCY_CONFLICT`, 처리 중 재요청은 409 `REQUEST_IN_PROGRESS`와 재시도 안내를 반환한다. 키는 클라이언트가 요청마다 UUID로 생성한다. 인증 전에는 로그인 트랜잭션/브라우저 범위로 묶는다. 보존 기간은 구현 전에 정한다.

`consultation_messages.client_message_key`만으로는 중복 **메시지**만 막는다. 메시지→질문/추천/과거 조회 결과 연결과 처리 완료 응답을 보존하는 요청 처리 기록이 추가로 필요하다. 현재 ERD에 없으므로 10절에 명시한다. 서버 재시작·중간 실패에서 부분 적용을 복구하지 못하는 메모리 전용 중복 방지는 충분하지 않다.

### 오류

RFC 9457 형식의 `application/problem+json`을 사용한다. `code`, `request_id`, `current_condition_id`는 이 서비스의 확장 필드다.

```json
{
  "type": "about:blank",
  "title": "Conflict",
  "status": 409,
  "detail": "다른 요청에서 상담 조건이 변경되었습니다. 현재 조건을 다시 확인해 주세요.",
  "code": "CONDITION_VERSION_CONFLICT",
  "current_condition_id": "302",
  "request_id": "req-example"
}
```

| HTTP 상태 | 의미/예시 |
|---|---|
| 400 | JSON·필수 형식 오류 |
| 401 / 403 | 로그인 필요 / 차단 회원·권한 없음·재인증 필요 |
| 404 | 자원 없음 또는 소유하지 않은 개인 자원 |
| 409 | 오래된 조건·만료/소비된 질문·중복 키 충돌·진행 중 요청·마지막 로그인 수단 해제 |
| 422 | 음수 금액·상품군과 맞지 않는 조건·지원하지 않는 변경 |
| 429 | 요청 제한; 재시도 시점 안내 |
| 502 / 503 / 504 | 외부 처리 오류 / 사용 가능한 수집본 없음 / 처리 시간 초과 |

추천 후보 0건은 정상 업무 결과 `NO_MATCH`이며 HTTP 오류가 아니다. 수집본 부재·AI 실패를 0건으로 바꾸지 않는다. HTTP 성공은 금융상품 가입 가능이나 설명 전체의 사실성을 보증하지 않는다.

## 4. 로그인과 회원 API

아래 경로는 모두 `/api/v1` 뒤에 붙는다. `공개` 외에는 서비스 세션이 필요하다. 로그인 기능의 상세 근거는 기존 OAuth 설계를 따른다.

| ID / 메서드·경로 | 역할·호출자 | 받는 데이터 | 반환 데이터·상태 | 행동 / ERD |
|---|---|---|---|---|
| A01 `GET /auth/providers` | OAut h를 위해 사용가능한 소셜 로그인 제공자 목록 조회 | 없음 | 200: `providers[{provider_key, display_name}]`; 활성 허용 제공자만 | AUTH / oauth_providers |
| A02 `POST /auth/transactions` | 로그인·추가 계정 연결·재인증 시작 | `provider_key`, `purpose: LOGIN/LINK/REAUTH`, `return_path?` | 201: `authorization_url`, `expires_at`; 서버 인증 트랜잭션 생성 | AUTH / oauth_providers, 임시 인증 저장소 |
| A03 `GET /auth/callback/{provider_key}` | 외부 제공자가 브라우저를 돌려보내는 콜백 | 경로 제공자; query `state`, 성공 시 `code`, 실패 시 `error` | 성공 303: 허용된 화면으로 이동, 세션 쿠키 설정/갱신; 실패는 비밀값 없는 오류 화면으로 303 | AUTH / users, oauth_accounts |
| A04 `POST /auth/logout` | 현재 서비스 세션 종료 | 본문 없음 | 204, 세션 무효화·쿠키 제거 | AUTH / 세션 저장소 |
| A05 `GET /me` | 현재 회원 표시 | 없음 | 200: `id, nickname, email, status` | AUTH, 2-2 / users |
| A06 `PATCH /me` | 표시 닉네임 변경 | `nickname`(1~80자, 공백만 불가) | 200: A05와 같은 회원 정보 | AUTH / users |
| A07 `GET /me/oauth-accounts` | 연결된 로그인 수단 확인 | 없음 | 200: `accounts[{id, provider_key, display_name, created_at, can_unlink}]` | AUTH / oauth_accounts, oauth_providers |
| A08 `DELETE /me/oauth-accounts/{account_id}` | 본인의 외부 계정 연결 해제 | 경로 ID; 최근 REAUTH 세션 증명 | 204; 마지막 수단이면 409 `LAST_LOGIN_METHOD` | AUTH / oauth_accounts |
| A09 `DELETE /me` | 회원 탈퇴 | 최근 REAUTH 세션 증명; 본문 없음 | 204: 개인 DB 그래프 삭제·서비스 세션 무효화 완료 | AUTH / users 및 개인 소유 그래프 |

A02의 LINK/REAUTH는 로그인 세션이 필수다. return_path는 서버 허용 상대 경로만 받고, 목적·회원·state·nonce·PKCE verifier를 만료되는 서버 트랜잭션에 묶는다. A03에서 일회성 state와 제공자 일치를 확인하고 코드를 서버에서 교환·검증한다. 검증된 제공자+subject로 식별하며 이메일 자동 병합은 금지한다. OAuth2 전용 제공자는 공식 사용자 정보 검증 방식이 필요하다. GET 콜백은 제공자가 해당 응답 방식을 지원한다는 초안 가정이며 제공자 선정 후 확정한다.

A08은 회원 잠금 등으로 동시 해제를 통제한다. A09는 진행 중 개인 작업도 취소/차단해 탈퇴 후 데이터가 재생성되지 않게 한다. 204가 외부 제공자의 계정 삭제나 백업까지 즉시 삭제됨을 뜻하지 않는다. 연락용 이메일 변경·외부 토큰 철회·로그/백업 보존 정책은 후속 범위다.

## 5. 상담과 조건 변경 API

### 공통 데이터 구조

`Condition`은 `id, version_no, schema_version, product_type, goal_text, monthly_amount_won, lump_sum_won, loan_amount_won, term_months, needed_on, sort_key, extra_conditions, benefit_preferences, bank_rules, confirmed_at`을 반환한다. `bank_rules`는 `[{institution_id, rule_type}]`, rule_type은 EXCLUDE/PREFER/REQUIRE다. 처음에는 condition 자체가 `null`일 수 있다.

`extra_conditions`는 자유 JSON이 아니다. 상품군별 스키마로 허용할 필드·타입을 검증한다. 우대 제외 선택은 별도 benefit_preferences로 관리하며 중복 저장하지 않는다. 예: 대출은 상환 방식·CB/점수·월 상환예산 등을 별도로 정의한다. 이 상세 스키마와 각 상품군의 추천 최소 입력은 미확정이다. 적금 예시는 월 납입액·기간을 시작점으로 사용하며 모든 대출에 이 조건을 그대로 적용하지 않는다.

`ConditionPatch`는 기존 set/unset/bank_changes에 선택 benefit_changes(UPSERT/REMOVE)를 추가한다. 범위·대상·입출력 스키마는 [저장 계약 2절](조건_판정_저장_계약.md)을 따른다. 모호한 범위는 질문 후 적용한다.

기존 연산 예시:

```json
{
  "set": {"term_months": 24},
  "unset": ["needed_on"],
  "bank_changes": [{"institution_id": "10", "operation": "REMOVE"}]
}
```

set은 지정 필드만 바꾸고 미지정 값은 유지한다. unset은 허용한 선택 조건을 미확인으로 되돌린다. bank_changes의 UPSERT에는 rule_type이 필요하고 REMOVE는 해당 은행 규칙을 제거한다. ‘A은행 다시 포함’은 EXCLUDE 제거이며 REQUIRE를 자동 추가하지 않는다. 같은 필드의 set/unset 충돌은 422다. 상품군을 바꾸는 작업은 이번 초안에서는 새 상담 생성으로 안내하며 기존 상담의 금융 입력을 암묵 변환하지 않는다.

### API 목록

| ID / 메서드·경로 | 역할 | 받는 데이터 | 반환 데이터·상태 | 행동 / ERD |
|---|---|---|---|---|
| C01 `POST /consultations` | 목적별 새 상담 생성 | `title?`, `product_type?` | 201: `consultation_id, title, product_type, status: ACTIVE, current_condition: null, created_at`; Location 헤더 | 1-1 준비 / consultations |
| C02 `GET /consultations/{consultation_id}` | 상담 진입·새로고침 시 현재 상태 복원 | 경로 ID | 200: 상담 기본정보, `current_condition`, `pending_question`, `latest_recommendation_id`, `active_request_id?` | 1-2, 1-10 / consultations, 조건·질문·추천 |
| C03 `POST /consultations/{consultation_id}/messages` | 자연어 요청·질문 답변·과거 추천 재표시 처리 | `text`, `base_condition_id`, `client_message_key`, `answer_to_question_id?`, `selected_choice_value?`, `displayed_recommendation_id?`, `displayed_item_id?`, `answer_to_prompt?` | 200: 아래 TurnResult; 실패는 3절 오류 | 1-1~1-10, 과거 조회이면 2-1~2-5 / 메시지·조건·질문·추천 그래프 |
| C04 `GET /consultations/{consultation_id}/messages` | 이전 대화 페이지 조회 | `cursor?`, `limit?` | 200 목록: `id, sequence_no, speaker, content, message_type, created_at, question_id?, recommendation_id?, item_id?` | 1-2, 1-10 / consultation_messages 및 결과 연결 |
| C05 `POST /consultations/{consultation_id}/condition-changes` | 화면의 명시적 조건 편집을 적용하고 재추천 | `base_condition_id`, `patch: ConditionPatch` | 200: TurnResult; 필수값 부족이면 QUESTION, 검색 가능하면 추천 | 1-5~1-10 / condition_versions, condition_bank_rules, 추천 그래프 |
| C06 `GET /consultations` | 본인의 진행 중·이전 상담 목록 표시 | `status?: ACTIVE/CLOSED`, `cursor?`, `limit?` | 200 목록: `id, title, product_type, status, updated_at`; 최근 수정순, 동률 ID순 | 1-2, 2-1 진입 / consultations |

text는 1~4000자 제안이다. selected_choice_value는 answer_to_question_id가 있을 때만 받고, 해당 질문 선택지에 속하는지 검사한다. 선택지만 누르는 UI도 화면에 보이는 선택 문구를 text로 보내며 서버는 선택값을 기준으로 검증한다. 표시된 추천/후보 ID는 대상을 찾는 힌트이며 소유권과 소속을 검사한다. C03의 client_message_key는 Idempotency-Key와 같은 값으로 보낸다.

C03/C05는 상담당 한 요청만 조건을 변경하게 한다. 기존 질문에 답하는 요청이면 해당 제안의 기준 버전·만료·PENDING 상태를 확인한다. 질문과 무관한 새 요청은 기존 질문을 CANCELLED, 제안을 SUPERSEDED로 처리한 뒤 새 흐름을 시작한다. 모호한 요청은 확정 조건을 바꾸지 않는다. C05도 출처를 추적할 수 있도록 서버가 사용자 변경 요청을 메시지로 기록하고 source_message_id를 연결한다.

### TurnResult: 화면이 구분해야 할 결과

공통 필드: `type`, `consultation_id`, `request_message_id`, `assistant_message_id`, `current_condition`, `condition_changes`, `question`, `recommendation_id`, `history_item_ids`, `notice`.

| type | 의미와 추가 데이터 | 상태 변화 |
|---|---|---|
| QUESTION | question: `id, proposal_id, text, target_fields, choices[{value,label}], expires_at` | 미확정 제안·질문만 저장. 현재 조건 유지 |
| RECOMMENDATION | recommendation_id; 상세는 H02 | 새 조건이 있으면 추가하고 새 추천 저장 |
| NO_MATCH | recommendation_id, notice; H02에 0건 이유·제안 | 정상 검색 0건 기록. 조건 자동 완화 없음 |
| HISTORY | recommendation_id, history_item_ids | 기존 추천만 표시. 조건·추천 실행 추가 없음 |
| NOTICE | notice: 작업할 수 없는 요청 등의 설명 | 금융 조건을 임의 변경하지 않음 |

추천과 함께 표시할 선택 질문은 H02의 follow_up_prompts에 저장하고 후보와 동시에 표시한다. QUESTION은 모호한 변경을 확인하는 대기 질문이며 현재 조건·기존 표시 후보를 유지한다. C03 answer_to_prompt는 저장된 안내 참조이고 answer_to_question_id와 동시 사용하지 않는다.

각 유형에서 사용하지 않는 단일 필드는 null, 목록은 []다. 실패는 오류 응답이며 성공 TurnResult에 섞지 않는다. 동기 응답이므로 정상 완료 결과에 RUNNING을 반환하지 않는다. 응답 전 연결이 끊겼다면 같은 키로 재요청하여 기존 논리 결과를 복구한다. 추천 조회 API는 실행 중인 기존 작업을 조회할 때 RUNNING을 반환할 수 있다.

```json
{
  "data": {
    "type": "QUESTION",
    "consultation_id": "50",
    "request_message_id": "401",
    "assistant_message_id": "402",
    "current_condition": null,
    "condition_changes": [],
    "question": {
      "id": "60", "proposal_id": "70",
      "text": "매달 얼마를 저축하고, 몇 개월 동안 유지할 계획인가요?",
      "target_fields": ["monthly_amount_won", "term_months"],
      "choices": [], "expires_at": null
    },
    "recommendation_id": null,
    "history_item_ids": [],
    "notice": null
  }
}
```

“처음 추천 상품 다시 보여줘”는 C03에서 HISTORY로 분기한다. 현재 상담에서 실제 표시한 추천 순서를 조회한다. 첫 추천에 후보가 여러 개면 해당 목록을 보여주거나 확인 질문을 한다. AI가 임의 상품 ID를 만들어내거나 최신 검색으로 과거 결과를 대체하지 않는다. 과거 조회 해석에는 AI를 사용할 수 있지만 저장된 설명 자체를 재생성하지 않는다.

## 6. 추천 결과·과거 기록 API

| ID / 메서드·경로 | 역할 | 받는 데이터 | 반환 데이터·상태 | 행동 / ERD |
|---|---|---|---|---|
| H01 `GET /recommendations` | 본인의 추천 이력 목록 | `consultation_id?`, `status?`, `order?: asc/desc`, `cursor?`, `limit?` | 200 목록: `id, consultation_id, status, condition_summary, candidate_count, created_at, completed_at`; 기본 최신순 | 2-1~2-3 / recommendations, consultations |
| H02 `GET /recommendations/{recommendation_id}` | 당시 추천 상세 복원 | 경로 ID | 200: RecommendationDetail(아래); 실행 중/실패도 status로 구분 | 1-9, 2-4~2-5 / 추천·조건·후보·수집본 |
| H03 `GET /recommendations/{recommendation_id}/items/{item_id}/evidence` | 특정 설명의 실제 근거 확인 | 두 경로 ID | 200: `item_id, claims[{id,text,type,evidence_ids}], evidence[{id,quote,source_kind,source_locator,effective_on,acquired_at,product_version_id}], check_summary` | 1-8~1-9, 2-4 / claims, claim_evidence, retrieval_evidence, rag_chunks/documents |
| H04 `POST /recommendations/{recommendation_id}/reruns` | 과거 조건을 재사용해 최신 데이터로 새 추천 | 경로의 원본 추천; `base_condition_id`(현재 상담 조건), `patch?: ConditionPatch` | 200 TurnResult; 새 recommendation_id. 입력 부족은 QUESTION | 2-6, 1-5~1-9 / 새 조건·추천 및 previous_recommendation_id |

H01의 order=asc와 consultation_id는 처음 추천을 찾는 데 사용할 수 있다. 추천 시작 시각과 실제 화면 표시 순서는 다를 수 있으므로 자연어의 ‘처음 보여준 추천’은 10절의 메시지/표시 연결을 기준으로 확정한다. 동일 정렬값은 ID로 순서를 고정한다.

H04는 원본 소유권과 현재 상담 상태를 확인하고 원본 입력에 patch를 적용한 새 조건을 만든다. patch가 없으면 당시 조건을 그대로 재사용한다. 현재 조건 변경에 사용자의 명시적 요청이 있는 이 API에서만 복구하며, 기준 버전 충돌이면 409다. previous_recommendation_id에 원본을 기록한다. CLOSED 상담은 409이며 새 상담 연결은 후속 확장이다. 과거 상품이 현재 사라졌다면 대체 후보 또는 NO_MATCH가 나올 수 있다.

### RecommendationDetail

| 필드 | 의미 / 출처 |
|---|---|
| `id, consultation_id, status, created_at, completed_at` | 실행 정보. 상태는 RUNNING/COMPLETED/NO_MATCH/FAILED |
| `condition, input_snapshot` | 당시 조건·실제 사용 입력. 현재 조건과 구분 |
| `sources[]` | `scope_id, collection_run_id, collected_at, published_at` 및 확보한 공시 기준 정보 |
| `items[]` | 아래 Item 구조. 서버가 확정한 순위대로 반환 |
| `candidate_count, displayed_count` | 필터 통과 후보 수와 실제 표시한 후보 수를 구분 |
| `final_message, explanation_mode, explanation_status` | 저장된 최종 안내·RAG/TEMPLATE·검사 범위 |
| `no_match_reasons[], alternatives[]` | 0건 사유와 조건 변경 제안. 실제 재조회하지 않은 대안에 결과 보장 표시 금지 |
| `error_code` | FAILED의 안전한 오류 코드; 그 외 null |
| `current_availability[]` | 별도로 조회한 현재 상태와 확인 시각. 과거 items를 덮어쓰지 않음 |

Item: `id, product_id, product_version_id, option_id, rank_no, product_snapshot, calculation_results, calculation_assumptions, reason_text, candidate_group, condition_evaluations, rate_breakdown, unconfirmed_conditions, follow_up_prompts, evidence_url`.

- product_snapshot은 당시 이름·금리·기간 등 표시 필드이며 원천 API 전체를 반복 복사하지 않는다.
- calculation_results는 `{schema_version, metrics:[{key,value,unit}], unavailable_reasons:[]}` 제안이다. 금액 value는 문자열, 계산 불가는 null이며 이유를 제공한다. 예상 이자와 월 상환액을 같은 지표로 혼합하지 않는다.
- 현재 상품 상태가 ABSENT여도 과거 item은 정상 반환한다. 현재 조회가 실패하면 UNKNOWN으로 표시하고 과거 값을 현재 값처럼 제시하지 않는다.
- H03에는 공개 가능한 근거·검사 요약만 제공한다. 내부 평가 프롬프트·다른 회원 조건·API 인증키는 제외한다. 자동 검사 통과를 ‘가입 가능 검증 완료’로 표현하지 않는다.
- RUNNING은 아직 확정되지 않은 설명·초안 후보를 공개하지 않는다. FAILED는 실패 정보와 이미 확정된 입력만 반환한다. NO_MATCH는 items=[]다.

## 7. 일반 상품 탐색·공식 채널 API

로그인 없이 공개 조회 가능하다는 초안 가정이다. 개인정보가 있는 추천 결과 조회와 구분한다. 선택 상품 비교는 기획의 지원 기능이며 최초 구현 우선순위는 미정이다.

| ID / 메서드·경로 | 역할 | 받는 데이터 | 반환 데이터·상태 | 행동 / ERD |
|---|---|---|---|---|
| P01 `GET /institutions` | 은행 필터·선호 입력용 목록 | `q?`, `cursor?`, `limit?` | 200 목록: `id, name, source_key` | CATALOG, 1-5B 지원 / institutions |
| P02 `GET /products` | 승인된 현재 상품 목록 탐색 | `product_type` 필수; `institution_id?`, `term_months?`, `sort?`, `cursor?`, `limit?` | 200 목록: `id, product_version_id, name, institution, option_summaries, disclosure_info, collected_at` | CATALOG / 상품·옵션·범위별 상태 |
| P03 `GET /products/{product_id}` | 현재 상품 상세 | 경로 ID | 200: 식별·현재 상태·마지막 확인 버전·유형별 조건·옵션·출처 시점·공개 conditions/information_gaps; 개인별 unconfirmed_conditions 제외; 없는 ID 404 | CATALOG / products, versions, 유형별 상세 |
| P04 `POST /product-comparisons` | 선택 옵션을 같은 가정으로 비교 | `option_ids` 2~5개, `product_type`, `assumptions`(금액·기간·상환 방식 등 유형별 필수) | 200: `items[{option_id,product_version_id,metrics,assumptions,limitations}], comparison_scope, calculated_at`; 결과 미영구저장 | CATALOG, 1-6 계산 로직 재사용 / 옵션·금리·상세 |
| P05 `GET /products/{product_id}/channels` | 검증된 공식 가입·상담 경로 안내 | 경로 ID | 200: `product_id, channels[{id,type,label,url,instructions,verified_at}], checked_at` | CATALOG, 원본 정상 흐름 5 / product_channels |

P02는 상품군별 지원 필터·정렬만 허용한다. 예금의 최고 우대금리와 대출 최고금리를 동일 의미로 정렬하지 않는다. 범위가 겹칠 때 상품 중복 제거와 현재 버전 선택은 서버 정책이 필요하다. 최신 수집이 실패했다고 과거 정상 상품을 ABSENT로 바꾸지 않으며 데이터 시점을 표시한다.

P03의 미등재 상품은 현재 판매 중처럼 표시하지 않는다. P04는 동일 목적·상품군 안에서 비교하고, 현재 사용 불가능한 옵션/오래된 버전이면 409 `PRODUCT_VERSION_CHANGED`로 최신 선택을 요구한다. 계산할 수 없는 지표는 이유와 함께 null을 반환한다. assumptions를 로그에 그대로 기록하지 않는다.

P05는 검증된 경로만 반환한다. URL 없는 영업점 안내는 url=null과 instructions로 표현하며 확인된 경로가 없으면 channels=[]다. 외부 이동을 가입·승인 완료로 기록하지 않는다. 과거 추천 화면의 가입 링크도 현재 검증된 경로를 P05에서 별도로 조회한다.

## 8. 서버 내부·외부 연동 계약

다음 이름은 공개 HTTP 경로가 아닌 내부 함수/작업 이름이다. 호출자 인증은 내부 작업 실행 권한으로 제한한다. 운영자 UI와 임의 승인/수정 API는 이번 범위에 추가하지 않는다.

| ID / 계약 | 호출 방향·역할 | 입력 | 출력 | 행동 / ERD |
|---|---|---|---|---|
| I01 `collect_scope` | 스케줄러→수집 모듈. 한 범위의 전체 수집 | `scope_id`, `trigger_id`, `parser_version` | `run_id, status, expected_pages, expected_records, page_results` | 0-1 / scopes, runs, pages |
| I02 `fetch_and_validate_page` | 수집 모듈→FINLIFE 어댑터. 페이지 호출·원문 보존·검사 | `run_id, scope_id, page_no, attempt_no`; 비밀 설정 참조 | `page_id, status, http_status, api_error_code, response_page_no, max_page_no, record_count`; 원문은 내부 저장 | 0-1~0-3 / pages |
| I03 `prepare_catalog_changes` | 수집→정규화/비교 모듈. 범위 전체 비교 | `run_id`, 유효한 전체 페이지, 이전 승인 상태, 변환 규칙 버전 | 신규·재사용 버전·미등재 후보, observations, 품질 검사 결과 | 0-4~0-5 / products, versions, options, observations |
| I04 `normalize_and_check_terms` | 서버→AI 정제 어댑터→검사 코드/선택적 검토 | 공개 원문·은행/상품군 맥락, input_hash, policy/schema/model 버전 | `normalization_id, output_json, structure_status, semantic_status, validation_report`; 상품 조건·미지원 사유·사용 검토를 저장하고 공개 정책 적용 | 0-6~0-7 / normalization_results, product_normalizations, product_conditions, product_condition_reviews |
| I05 `publish_collection` | 수집→공개 모듈. 검사된 실행만 공개 | `run_id`, 검사 결과·정제 공개 정책 | `publication_status, published_at`, 상태 변경 건수 또는 보류 사유 | 0-8 / runs, scope_product_states |
| I06 `interpret_message` | 서버→AI API. 의도·조건 변경 제안 | 메시지, 현재 조건 버전, 최근 맥락, 대기 질문, 허용 도구·스키마 | `intent: CHANGE_CONDITIONS/ANSWER_QUESTION/SHOW_HISTORY/OTHER`, patch 또는 질문 제안·이력 조회 인자 | 1-3~1-5 / proposals, questions에 서버 검증 후 저장 |
| I07 `select_candidates` | 서버→추천 계산 모듈. 후보 조회·계산·정렬 | 확정 condition_id와 우대 선호, 사용할 승인 수집본·상품 조건·검토, 알고리즘 버전 | recommendation_id, 후보 그룹·조건별 판정·금리 구성·질문·계산 근거 또는 NO_MATCH; I09 확정 시 표시 스냅샷 저장 | 1-6~1-7A / recommendations, sources, items, recommendation_condition_evaluations |
| I08 `retrieve_and_explain` | 서버→원문 검색→AI 설명 | 후보·옵션·상품 버전, 사용자 확정 조건, 계산 근거, 필요한 원문 | 실제 검색 근거, 주장 초안 `{item_id, claim_type, claim_text, evidence_ids, computed_fact_key}` | 1-7B / documents, chunks, retrieval_evidence, claims, claim_evidence |
| I09 `check_and_finalize_explanation` | 서버→검사 코드/선택적 검토 모델. 최종 공개 결정 | 이번 실행·후보·주장·전달 근거·서버 사실·표시 정책 | 주장별 rule/model/human 상태·검토 내역, 최종 설명·완료 상태 또는 실패/정형 대체 | 1-8~1-9 / claims, recommendations, items |
| I10 `lookup_history` | AI 도구 호출 제안→서버. 과거 추천 검색 | 서버가 묶은 회원·상담 범위, `selector: FIRST/LATEST/BY_ID/BY_CONDITION`, 안전한 조회 인자 | 소유한 추천 ID·후보 요약·선택 필요 여부 | 2-1~2-5, C03 HISTORY / 기존 추천 |

### 외부 요청에서 지켜야 할 경계

- FINLIFE 어댑터는 상품군별 공식 API 주소와 요청 필드를 매핑한다. 기본 개념은 인증키·권역·페이지이며 필터 지원 여부는 상품군별로 검증한다. 모든 API에 동일한 필드·권역을 가정하지 않는다. 주소·인증키는 브라우저에서 받지 않는다. 최신 인증 실응답 검증은 아직 남아 있다.
- AI 모델·제공자가 미정이므로 특정 SDK 요청 포맷을 서비스 API 계약으로 고정하지 않는다. I04/I06/I08/I09의 구조를 제공자별 어댑터가 변환한다. 반환 JSON 형식이 맞아도 의미가 맞는지 별도 검사한다.
- I03은 스테이징 단계다. 아직 승인되지 않은 버전을 현재 상품 조회에 노출하지 않는다. 같은 내용·파서 버전이면 기존 버전을 재사용한다. 금리만 바뀌어도 새 상품 버전이 필요할 수 있지만 정제 입력·맥락이 같으면 AI 정제는 재사용할 수 있다.
- I05는 같은 범위 전체 수집 성공·품질 검사 후 공개한다. 범위별 잠금과 실행 순서 확인으로 오래된 실행의 역전 공개를 막고, 공개 상태·PRESENT/ABSENT·현재 버전 연결을 한 트랜잭션으로 바꾼다. 다른 범위의 누락을 판매 종료로 해석하지 않는다.
- I08은 후보를 먼저 확정한 뒤 같은 상품 버전의 원문을 검색한다. 짧은 API 문장은 DB 직접 조회로 충분할 수 있고 벡터 DB는 미정이다. 인용 구절의 조건·상한·예외를 보존한다.
- I09의 코드 검사 통과는 의미 전체의 진실 판정이 아니다. 모델 검토와 사람 검토 상태를 구분한다. 검사 후 문장을 바꾸면 다시 검사한다. 근거 없는 설명을 실패한 채 공개하지 않고 정책에 따라 정형 안내로 대체하거나 실행을 FAILED로 남긴다.
- I10은 모델이 보낸 user_id를 사용하지 않는다. 결과가 여러 개면 확인하며, 과거 조회 자체로 조건 변경·재추천을 실행하지 않는다.

## 9. 실제 요청 흐름 예제

### 9.1 첫 적금 추천

1. A01~A03으로 로그인한다.
2. C01에 `{ "product_type": "SAVING", "title": "이사 비용 마련" }` → 상담 50, 조건 없음.
3. C03에 text=`12개월 동안 매달 50만원을 넣을 적금을 찾아줘`, base_condition_id=null과 새 중복 방지 키를 보낸다.
4. 서버가 I06 결과를 검사해 조건 301을 만들고 I07~I09를 실행한다. 추천 실행 자체의 필수 입력이나 변경 대상·범위가 불명확하면 QUESTION으로 먼저 확인한다. 상품별 추가 자격·우대 정보 부족은 후보와 follow_up_prompts를 함께 제공하며 일괄 대기 질문으로 차단하지 않는다.
5. 성공 시 RECOMMENDATION, recommendation_id=101을 받는다. H02로 상품 카드·당시 계산·설명을 읽는다.

### 9.2 “급여이체 조건은 빼줘”와 질문 답변

1. C03에 현재 base_condition_id=301을 보낸다.
2. ‘급여이체가 필수인 상품 제외’와 ‘급여이체 우대를 계산에서 제외’가 모호하면 질문 60·제안 70을 만들고 QUESTION을 반환한다. 조건 301은 유지한다.
3. 다음 C03에 answer_to_question_id=60, 선택값 또는 답변 text, base_condition_id=301을 보낸다.
4. 서버가 선택 의미와 질문 상태를 확인하고 새 조건 302·새 추천 102를 만든다. 과거 추천 101은 수정하지 않는다.

### 9.3 “A은행 다시 포함해줘”

자연어는 C03, 은행 제외 버튼 해제는 C05를 사용한다. C05 예:

```json
{
  "base_condition_id": "302",
  "patch": {
    "set": {}, "unset": [],
    "bank_changes": [{"institution_id": "10", "operation": "REMOVE"}]
  }
}
```

새 조건 303에서 A은행 EXCLUDE만 제거하고 금액·기간·나머지 조건을 유지한다. 다른 은행 규칙을 임의로 해제하지 않는다. 새 추천 103은 현재 승인 수집본을 사용한다.

### 9.4 “처음 추천했던 상품 다시 보여줘”

C03→I06→I10→HISTORY(recommendation_id=101)로 처리한다. 화면은 H02로 당시 조건 301·상품 버전·계산·설명을 표시한다. 현재 상담 조건 303은 유지된다. 필요하면 H03으로 당시 원문 근거를 읽고 P05로 현재 공식 채널을 따로 읽는다.

### 9.5 당시 조건으로 지금 다시 검색

H04 `/recommendations/101/reruns`에 `{ "base_condition_id": "303" }`을 보낸다. 새 조건 304는 원본 101의 입력을 재사용하고, 새 추천 104는 최신 승인 데이터를 사용한다. 과거 추천 101과 같은 결과라는 보장은 없다.

### 9.6 0건·외부 오류·중복 요청

- 정상 조회에서 0건: NO_MATCH와 추천 실행 ID 반환. H02에서 사유·적용 조건 확인. 대안은 사용자 요청 전 자동 반영하지 않는다.
- AI 설명 실패: 제한된 재시도 후 TEMPLATE가 가능하면 그 상태로 완료한다. 불가능하면 FAILED와 오류 응답을 남기며 NO_MATCH로 위장하지 않는다.
- 동일 메시지 재전송: 같은 키로 기존 결과 복구. 새 조건·추천을 반복 생성하지 않는다.
- 오래된 화면에서 수정: 409, C02로 현재 상태 재조회 후 사용자가 새 요청을 보낸다.
- 수집 일부 실패: 이전 공개 상태 유지. 추천 응답에 해당 수집 시점을 표시한다. 허용 가능한 데이터 경과시간 정책을 초과하면 503으로 보류하는 정책을 별도 확정한다.

## 10. ERD 연결 범위와 구현 전 남은 결정

현재 ERD로 저장 가능한 핵심: 회원·외부 계정, 상담·조건 버전·은행 규칙, 질문·제안, 추천 실행·후보·수집본·RAG 근거·검사 결과다. 이 문서는 SQL이나 생성 메타데이터를 변경하지 않는다.

| 항목 | 현재 상태 / 후속 작업 |
|---|---|
| 요청 처리·응답 복구 | 메시지 중복 키만 존재. 요청 상태·입력 해시·결과 참조·부분 처리 복구를 위한 지속 저장 구조가 필요 |
| 메시지와 표시 추천 연결 | message_type은 있으나 명시적 추천/후보 FK가 없음. C04·‘처음 보여준 추천’ 복원을 위해 연결 구조와 표시 순서 정의 필요 |
| 추천 응답 부가 데이터 | displayed_count는 items에서 계산 가능. unconfirmed_conditions·금리 구성·안내 질문은 recommendation_items.presentation_snapshot과 조건별 판정 테이블에 연결했다(별도 저장 계약 참조). no_match_reasons·alternatives의 영구 구조는 여전히 별도 결정 대상이다. 재조회 때 AI로 재생성하지 않음 |
| 서버 세션·인증 트랜잭션 | 기존 ERD 밖. 저장소·만료·CSRF·재인증·탈퇴 시 무효화 구현 결정 필요 |
| 조건 스키마 | 6개 상품군별 필수 입력·허용 연산·JSON 필드·계산 불가 기준 확정 필요 |
| 동기/비동기 | 호출 시간 측정 후 동기 한도 확정. 비동기로 전환하면 202·작업 조회 API와 지속 작업 상태를 추가 설계해야 함 |
| 현재 상품 선택 | 여러 범위에 같은 상품이 있을 때 기준 수집본·상품 버전 선택과 최신성 정책 필요 |
| 추천 표시 정책 | 설명 검사 수준·정형 대체·재생성 횟수·데이터 경과시간 기준 확정 필요 |
| 회원 기능 범위 | 닉네임 외 프로필·이메일 변경·상담 닫기/삭제·비회원·즐겨찾기·클릭 추적은 이번 초안에 미포함 |
| 외부 연동 | FINLIFE 인증 실응답, OAuth 제공자, AI 모델·SDK·검색 방식 미확정 |

## 11. 검토 기준과 공식 근거

이 문서에서는 시스템 행동 커버리지, 요청/응답의 연결, 현재 ERD 테이블명·상태값, 개인 소유권, 과거 버전 보존, 0건/실패 구분을 대조했다. 구현·HTTP 요청·OAuth·AI·실수집 테스트는 수행하지 않았다. OpenAPI 전체 명세는 경로와 필드 검토 후 작성한다.

2026-12-01 확인한 공식 근거:

- [RFC 9110 — HTTP Semantics](https://www.rfc-editor.org/rfc/rfc9110.html): GET/POST 및 200/201/204/303/409 등 메서드·응답 의미. 구체 경로와 업무 분기는 이 프로젝트의 제안이다.
- [RFC 9457 — Problem Details](https://www.rfc-editor.org/rfc/rfc9457.html): 오류 응답 type/title/status/detail과 확장 필드의 형식 근거.
- [RFC 9700 — OAuth 2.0 Security BCP](https://www.rfc-editor.org/rfc/rfc9700.html): 인증 코드 흐름·PKCE·리다이렉트 보호의 기준. 제공자별 상세 검증은 기존 OAuth 문서와 채택할 공식 명세를 함께 확인한다.
- [추천 설명 검사 흐름](서비스_행동별_데이터_출처_처리결과.md): RAG 근거 제공과 코드 검사·모델/사람 검토의 책임 구분. API 경로를 공식 표준이 정해준 것으로 해석하지 않는다.
