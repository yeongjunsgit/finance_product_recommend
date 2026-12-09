# API 요청·응답 요약

작성일: 2026-12-01. [상세 설계](API_기초_설계.md)의 외부 HTTP API 24개를 정리한 **검토용 Markdown**이다. 실제 구현·OpenAPI 명세가 아니며 초안 정책을 새로 확정하지 않는다.

2026-12-07 갱신: [조건 판정 저장 계약](조건_판정_저장_계약.md)에 따라 H02 당시 판정·금리·질문을 저장해 복원하고 P03 공개 정보와 분리한다.

## 읽는 방법과 공통 규칙

- 모든 URL은 `/api/v1` 기준이다. `{...}`는 경로 변수다. 아래 요청값의 `?`는 선택이고 나머지는 필수다. GET 조회 조건은 URL query이며 JSON 본문이 아니다.
- JSON·ID·상품·금액·금리·제공자·주소는 모두 가상 예시다. 상세 문서에 모양만 제시된 중첩 필드와 enum은 예시 구성이며 확정 스키마가 아니다. 실제 연동 전 상세 필드와 허용값을 검토한다.
- ID·금액·금리는 문자열, 미공시는 `null`이다. 목록은 `data`와 `page.next_cursor`를 반환한다. `limit` 기본 20, 최대 100은 기존 제안이다.
- 인증은 서버 세션 쿠키 가정이다. A01·A02의 LOGIN·A03 및 P01~P05는 로그인 전 접근 흐름이며 나머지는 세션이 필요하다. A02 LINK/REAUTH도 세션이 필요하고 A08/A09는 최근 재인증이 필요하다.
- JSON 본문에는 `Content-Type: application/json`, 상태 변경에는 CSRF 방어를 적용한다는 초안이다. 모든 POST/PATCH 및 A08/A09에 `Idempotency-Key`를 요구한다는 제안을 따른다. 새 작업마다 새 UUID를 쓰고 같은 요청 재전송만 재사용한다. C03은 본문 `client_message_key`와 같은 값이다.
- 본인의 자원만 조회·수정한다. 본문에 user_id나 계산 결과를 보내지 않는다. 개인 응답은 `Cache-Control: no-store` 가정이다.
- 상담 생성 응답은 현재 원문의 `consultation_id`를 유지했다. 상담 조회·목록의 `id`와 같은 상담 식별자이며 명칭 통일 여부는 후속 검토다. 생성 시 product_type은 상품군이며 product_id를 요구하지 않는다.
- 각 예시는 독립적이다. C03은 최초 조건 생성, C05는 301→302 변경, H04는 현재 302를 기준으로 과거 101의 조건을 재사용하는 상황이다.

공통 헤더 예시(필요한 요청에만 적용):

```http
Content-Type: application/json
Cookie: session=dummy-session
Idempotency-Key: 123e4567-e89b-42d3-a456-426614174000
```

## API 목록

- A01: `GET /api/v1/auth/providers` — 화면의 로그인 버튼 구성, 공개
- A02: `POST /api/v1/auth/transactions` — 로그인·추가 계정 연결·재인증 시작
- A03: `GET /api/v1/auth/callback/{provider_key}` — 외부 제공자가 브라우저를 돌려보내는 콜백
- A04: `POST /api/v1/auth/logout` — 현재 서비스 세션 종료
- A05: `GET /api/v1/me` — 현재 회원 표시
- A06: `PATCH /api/v1/me` — 표시 닉네임 변경
- A07: `GET /api/v1/me/oauth-accounts` — 연결된 로그인 수단 확인
- A08: `DELETE /api/v1/me/oauth-accounts/{account_id}` — 본인의 외부 계정 연결 해제
- A09: `DELETE /api/v1/me` — 회원 탈퇴
- C01: `POST /api/v1/consultations` — 목적별 새 상담 생성
- C02: `GET /api/v1/consultations/{consultation_id}` — 상담 진입·새로고침 시 현재 상태 복원
- C03: `POST /api/v1/consultations/{consultation_id}/messages` — 자연어 요청·질문 답변·과거 추천 재표시 처리
- C04: `GET /api/v1/consultations/{consultation_id}/messages` — 이전 대화 페이지 조회
- C05: `POST /api/v1/consultations/{consultation_id}/condition-changes` — 화면의 명시적 조건 편집을 적용하고 재추천
- C06: `GET /api/v1/consultations` — 본인의 진행 중·이전 상담 목록 표시
- H01: `GET /api/v1/recommendations` — 본인의 추천 이력 목록
- H02: `GET /api/v1/recommendations/{recommendation_id}` — 당시 추천 상세 복원
- H03: `GET /api/v1/recommendations/{recommendation_id}/items/{item_id}/evidence` — 특정 설명의 실제 근거 확인
- H04: `POST /api/v1/recommendations/{recommendation_id}/reruns` — 과거 조건을 재사용해 최신 데이터로 새 추천
- P01: `GET /api/v1/institutions` — 은행 필터·선호 입력용 목록
- P02: `GET /api/v1/products` — 승인된 현재 상품 목록 탐색
- P03: `GET /api/v1/products/{product_id}` — 현재 상품 상세
- P04: `POST /api/v1/product-comparisons` — 선택 옵션을 같은 가정으로 비교
- P05: `GET /api/v1/products/{product_id}/channels` — 검증된 공식 가입·상담 경로 안내

## A01 · GET /api/v1/auth/providers

역할: 화면의 로그인 버튼 구성, 공개.  
시스템 행동·저장 연결: AUTH / oauth_providers.

요청값: 없음.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200: `providers[{provider_key, display_name}]`; 활성 허용 제공자만.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "providers": [
      {
        "provider_key": "example",
        "display_name": "가상 로그인 제공자"
      }
    ]
  }
}
```

## A02 · POST /api/v1/auth/transactions

역할: 로그인·추가 계정 연결·재인증 시작.  
시스템 행동·저장 연결: AUTH / oauth_providers, 임시 인증 저장소.

요청값: `provider_key`, `purpose: LOGIN/LINK/REAUTH`, `return_path?`.

요청 JSON 예시:

```json
{
  "provider_key": "example",
  "purpose": "LOGIN",
  "return_path": "/consultations"
}
```

반환 계약: 201: `authorization_url`, `expires_at`; 서버 인증 트랜잭션 생성.

201 Created 응답 JSON 예시:

```json
{
  "data": {
    "authorization_url": "https://identity.example.com/authorize?state=dummy-state",
    "expires_at": "2026-12-01T10:00:00+09:00"
  }
}
```

## A03 · GET /api/v1/auth/callback/{provider_key}

역할: 외부 제공자가 브라우저를 돌려보내는 콜백.  
시스템 행동·저장 연결: AUTH / users, oauth_accounts.

요청값: 경로 제공자; query `state`, 성공 시 `code`, 실패 시 `error`.

URL query 예시: `?state=dummy-state&code=dummy-code`

실패 콜백은 code 대신 error를 받는다. state와 제공자 일치를 서버에서 확인한다.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 성공 303: 허용된 화면으로 이동, 세션 쿠키 설정/갱신; 실패는 비밀값 없는 오류 화면으로 303.

```http
HTTP/1.1 303 See Other
Location: /consultations
Set-Cookie: session=dummy-session; Secure; HttpOnly
```

JSON 본문 없음. 실패도 비밀값 없는 오류 화면으로 이동한다.

## A04 · POST /api/v1/auth/logout

역할: 현재 서비스 세션 종료.  
시스템 행동·저장 연결: AUTH / 세션 저장소.

요청값: 본문 없음.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 204, 세션 무효화·쿠키 제거.

```http
HTTP/1.1 204 No Content
```

응답 본문 없음.

## A05 · GET /api/v1/me

역할: 현재 회원 표시.  
시스템 행동·저장 연결: AUTH, 2-2 / users.

요청값: 없음.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200: `id, nickname, email, status`.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "id": "1",
    "nickname": "예시회원",
    "email": "user@example.com",
    "status": "ACTIVE"
  }
}
```

## A06 · PATCH /api/v1/me

역할: 표시 닉네임 변경.  
시스템 행동·저장 연결: AUTH / users.

요청값: `nickname`(1~80자, 공백만 불가).

요청 JSON 예시:

```json
{
  "nickname": "새닉네임"
}
```

반환 계약: 200: A05와 같은 회원 정보.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "id": "1",
    "nickname": "새닉네임",
    "email": "user@example.com",
    "status": "ACTIVE"
  }
}
```

## A07 · GET /api/v1/me/oauth-accounts

역할: 연결된 로그인 수단 확인.  
시스템 행동·저장 연결: AUTH / oauth_accounts, oauth_providers.

요청값: 없음.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200: `accounts[{id, provider_key, display_name, created_at, can_unlink}]`.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "accounts": [
      {
        "id": "10",
        "provider_key": "example",
        "display_name": "가상 로그인 제공자",
        "created_at": "2026-12-01T10:00:00+09:00",
        "can_unlink": false
      }
    ]
  }
}
```

## A08 · DELETE /api/v1/me/oauth-accounts/{account_id}

역할: 본인의 외부 계정 연결 해제.  
시스템 행동·저장 연결: AUTH / oauth_accounts.

요청값: 경로 ID; 최근 REAUTH 세션 증명.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 204; 마지막 수단이면 409 `LAST_LOGIN_METHOD`.

```http
HTTP/1.1 204 No Content
```

응답 본문 없음.

## A09 · DELETE /api/v1/me

역할: 회원 탈퇴.  
시스템 행동·저장 연결: AUTH / users 및 개인 소유 그래프.

요청값: 최근 REAUTH 세션 증명; 본문 없음.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 204: 개인 DB 그래프 삭제·서비스 세션 무효화 완료.

```http
HTTP/1.1 204 No Content
```

응답 본문 없음.





## C01 · POST /api/v1/consultations

역할: 목적별 새 상담 생성.  
시스템 행동·저장 연결: 1-1 준비 / consultations.

요청값: `title?`, `product_type?`.

요청 JSON 예시:

```json
{
  "title": "이사 비용 마련",
  "product_type": "SAVING"
}
```

반환 계약: 201: `consultation_id, title, product_type, status: ACTIVE, current_condition: null, created_at`; Location 헤더.

201 Created 응답 JSON 예시:

```json
{
  "data": {
    "consultation_id": "50",
    "title": "이사 비용 마련",
    "product_type": "SAVING",
    "status": "ACTIVE",
    "current_condition": null,
    "created_at": "2026-12-01T10:00:00+09:00"
  }
}
```

응답 헤더: `Location: /api/v1/consultations/50`. 상품 선택 전 빈 상담을 만든다.

## C02 · GET /api/v1/consultations/{consultation_id}

역할: 상담 진입·새로고침 시 현재 상태 복원.  
시스템 행동·저장 연결: 1-2, 1-10 / consultations, 조건·질문·추천.

요청값: 경로 ID.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200: 상담 기본정보, `current_condition`, `pending_question`, `latest_recommendation_id`, `active_request_id?`.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "id": "50",
    "title": "이사 비용 마련",
    "product_type": "SAVING",
    "status": "ACTIVE",
    "current_condition": {
      "id": "301",
      "version_no": 1,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 12,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "pending_question": null,
    "latest_recommendation_id": "101",
    "active_request_id": null
  }
}
```

## C03 · POST /api/v1/consultations/{consultation_id}/messages

역할: 자연어 요청·질문 답변·과거 추천 재표시 처리.  
시스템 행동·저장 연결: 1-1~1-10, 과거 조회이면 2-1~2-5 / 메시지·조건·질문·추천 그래프.

요청값: `text`, `base_condition_id`, `client_message_key`, `answer_to_question_id?`, `selected_choice_value?`, `displayed_recommendation_id?`, `displayed_item_id?`, `answer_to_prompt?`(recommendation_id/item_id/prompt_key).

요청 JSON 예시:

```json
{
  "text": "매달 50만 원씩 12개월 적금을 찾고 싶어요.",
  "base_condition_id": null,
  "client_message_key": "123e4567-e89b-42d3-a456-426614174000"
}
```

반환 계약: 200: 아래 TurnResult; 실패는 3절 오류.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "type": "RECOMMENDATION",
    "consultation_id": "50",
    "request_message_id": "401",
    "assistant_message_id": "402",
    "current_condition": {
      "id": "301",
      "version_no": 1,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 12,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "condition_changes": [],
    "question": null,
    "recommendation_id": "101",
    "history_item_ids": [],
    "notice": null
  }
}
```

## C04 · GET /api/v1/consultations/{consultation_id}/messages

역할: 이전 대화 페이지 조회.  
시스템 행동·저장 연결: 1-2, 1-10 / consultation_messages 및 결과 연결.

요청값: `cursor?`, `limit?`.

URL query 예시: `?limit=20`

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200 목록: `id, sequence_no, speaker, content, message_type, created_at, question_id?, recommendation_id?, item_id?`.

200 OK 응답 JSON 예시:

```json
{
  "data": [
    {
      "id": "401",
      "sequence_no": 1,
      "speaker": "USER",
      "content": "매달 50만 원씩 12개월 적금을 찾고 싶어요.",
      "message_type": "TEXT",
      "created_at": "2026-12-01T10:00:00+09:00"
    }
  ],
  "page": {
    "next_cursor": null
  }
}
```

## C05 · POST /api/v1/consultations/{consultation_id}/condition-changes

역할: 화면의 명시적 조건 편집을 적용하고 재추천.  
시스템 행동·저장 연결: 1-5~1-10 / condition_versions, condition_bank_rules, 추천 그래프.

요청값: `base_condition_id`, `patch: ConditionPatch`.

요청 JSON 예시:

```json
{
  "base_condition_id": "301",
  "patch": {
    "set": {
      "term_months": 24
    },
    "unset": [],
    "bank_changes": []
  }
}
```

반환 계약: 200: TurnResult; 필수값 부족이면 QUESTION, 검색 가능하면 추천.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "type": "RECOMMENDATION",
    "consultation_id": "50",
    "request_message_id": "401",
    "assistant_message_id": "402",
    "current_condition": {
      "id": "302",
      "version_no": 2,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 24,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "condition_changes": [],
    "question": null,
    "recommendation_id": "102",
    "history_item_ids": [],
    "notice": null
  }
}
```

예시는 기간 변경 후 확정된 조건 302와 새 추천 102다. condition_changes의 요소 구조는 원문에서 미정이므로 빈 목록으로 표시했으며 구현 시 변경 내역 스키마를 정해야 한다.

## C06 · GET /api/v1/consultations

역할: 본인의 진행 중·이전 상담 목록 표시.  
시스템 행동·저장 연결: 1-2, 2-1 진입 / consultations.

요청값: `status?: ACTIVE/CLOSED`, `cursor?`, `limit?`.

URL query 예시: `?status=ACTIVE&limit=20`

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200 목록: `id, title, product_type, status, updated_at`; 최근 수정순, 동률 ID순.

200 OK 응답 JSON 예시:

```json
{
  "data": [
    {
      "id": "50",
      "title": "이사 비용 마련",
      "product_type": "SAVING",
      "status": "ACTIVE",
      "updated_at": "2026-12-01T10:00:00+09:00"
    }
  ],
  "page": {
    "next_cursor": null
  }
}
```







## H01 · GET /api/v1/recommendations

역할: 본인의 추천 이력 목록.  
시스템 행동·저장 연결: 2-1~2-3 / recommendations, consultations.

요청값: `consultation_id?`, `status?`, `order?: asc/desc`, `cursor?`, `limit?`.

URL query 예시: `?consultation_id=50&order=desc&limit=20`

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200 목록: `id, consultation_id, status, condition_summary, candidate_count, created_at, completed_at`; 기본 최신순.

200 OK 응답 JSON 예시:

```json
{
  "data": [
    {
      "id": "101",
      "consultation_id": "50",
      "status": "COMPLETED",
      "condition_summary": "월 50만 원 · 12개월 적금",
      "candidate_count": 1,
      "created_at": "2026-12-01T10:00:00+09:00",
      "completed_at": "2026-12-01T10:00:00+09:00"
    }
  ],
  "page": {
    "next_cursor": null
  }
}
```

## H02 · GET /api/v1/recommendations/{recommendation_id}

역할: 당시 추천 상세 복원.  
시스템 행동·저장 연결: 1-9, 2-4~2-5 / 추천·조건·후보·수집본.

요청값: 경로 ID.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200: RecommendationDetail(아래); 실행 중/실패도 status로 구분.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "id": "101",
    "consultation_id": "50",
    "status": "COMPLETED",
    "created_at": "2026-12-01T10:00:00+09:00",
    "completed_at": "2026-12-01T10:00:00+09:00",
    "condition": {
      "id": "301",
      "version_no": 1,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 12,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "input_snapshot": {
      "id": "301",
      "version_no": 1,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 12,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "sources": [
      {
        "scope_id": "1",
        "collection_run_id": "90",
        "collected_at": "2026-12-01T10:00:00+09:00",
        "published_at": "2026-12-01T10:00:00+09:00",
        "disclosure_month": "202611"
      }
    ],
    "items": [
      {
        "id": "200",
        "product_id": "20",
        "product_version_id": "7",
        "option_id": "700",
        "rank_no": 1,
        "product_snapshot": {
          "name": "가상 A적금",
          "institution_name": "가상 A은행",
          "term_months": 12,
          "base_rate_percent": "3.0",
          "max_rate_percent": "3.3"
        },
        "calculation_results": {
          "schema_version": "example-v1",
          "metrics": [
            {
              "key": "interest_before_tax_won",
              "value": "97500",
              "unit": "KRW"
            }
          ],
          "unavailable_reasons": []
        },
        "calculation_assumptions": {
          "monthly_amount_won": "500000",
          "term_months": 12,
          "annual_rate_percent": "3.0",
          "interest_method": "SIMPLE",
          "payment_timing": "MONTH_START",
          "tax_included": false,
          "preferential_rate_applied": false
        },
        "reason_text": "희망 납입액과 기간을 기준으로 비교한 예시입니다.",
        "unconfirmed_conditions": [
          {
            "evaluation_id": "501",
            "product_condition_id": "71",
            "reason_code": "FUTURE_ACTION",
            "text": "가입 후 급여이체 실적을 충족하면 연 0.3%p 우대가 가능합니다."
          }
        ],
        "evidence_url": "/api/v1/recommendations/101/items/200/evidence",
        "candidate_group": "NEEDS_CONFIRMATION",
        "condition_evaluations": [
          {
            "id": "501",
            "product_condition_id": "71",
            "review_id": null,
            "result": "FUTURE",
            "benefit_status": "POTENTIAL",
            "evaluator_kind": "RULE",
            "reason_code": "FUTURE_ACTION",
            "display_text": "가입 후 급여이체 실적을 충족하면 연 0.3%p 우대가 가능합니다."
          }
        ],
        "rate_breakdown": {
          "base_rate_percent": "3.0",
          "applied_benefits": [],
          "applied_bonus_percentage_points": "0.0",
          "current_rate_percent": "3.0",
          "potential_benefits": [
            {
              "evaluation_id": "501",
              "delta_percentage_points": "0.3",
              "text": "급여이체 실적 우대"
            }
          ],
          "potential_total_rate_percent": "3.3",
          "limitations": [
            "미래 실적은 아직 충족되지 않았습니다."
          ]
        },
        "follow_up_prompts": [
          {
            "prompt_key": "salary-offer",
            "evaluation_ids": [
              "501"
            ],
            "kind": "OFFER_EXCLUSION",
            "text": "이 상품의 급여이체 조건이 부담되시면 해당 우대를 제외하고 비교할까요?"
          }
        ]
      }
    ],
    "candidate_count": 1,
    "displayed_count": 1,
    "final_message": "우대조건 충족 여부를 추가로 확인하세요.",
    "explanation_mode": "RAG",
    "explanation_status": "CHECKS_PASSED",
    "no_match_reasons": [],
    "alternatives": [],
    "error_code": null,
    "current_availability": [
      {
        "product_id": "20",
        "listing_status": "PRESENT",
        "checked_at": "2026-12-01T10:00:00+09:00"
      }
    ]
  }
}
```

## H03 · GET /api/v1/recommendations/{recommendation_id}/items/{item_id}/evidence

역할: 특정 설명의 실제 근거 확인.  
시스템 행동·저장 연결: 1-8~1-9, 2-4 / claims, claim_evidence, retrieval_evidence, rag_chunks/documents.

요청값: 두 경로 ID.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200: `item_id, claims[{id,text,type,evidence_ids}], evidence[{id,quote,source_kind,source_locator,effective_on,acquired_at,product_version_id}], check_summary`.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "item_id": "200",
    "claims": [
      {
        "id": "901",
        "text": "기본 금리는 연 3.0%입니다.",
        "type": "DOCUMENT",
        "evidence_ids": [
          "801"
        ]
      }
    ],
    "evidence": [
      {
        "id": "801",
        "quote": "기본 금리 연 3.0%",
        "source_kind": "FINLIFE",
        "source_locator": "example:product-20/version-7",
        "effective_on": "2026-11-01",
        "acquired_at": "2026-12-01T10:00:00+09:00",
        "product_version_id": "7"
      }
    ],
    "check_summary": {
      "status": "CHECKS_PASSED"
    }
  }
}
```

## H04 · POST /api/v1/recommendations/{recommendation_id}/reruns

역할: 과거 조건을 재사용해 최신 데이터로 새 추천.  
시스템 행동·저장 연결: 2-6, 1-5~1-9 / 새 조건·추천 및 previous_recommendation_id.

요청값: 경로의 원본 추천; `base_condition_id`(현재 상담 조건), `patch?: ConditionPatch`.

요청 JSON 예시:

```json
{
  "base_condition_id": "302"
}
```

반환 계약: 200 TurnResult; 새 recommendation_id. 입력 부족은 QUESTION.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "type": "RECOMMENDATION",
    "consultation_id": "50",
    "request_message_id": "401",
    "assistant_message_id": "402",
    "current_condition": {
      "id": "303",
      "version_no": 3,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 12,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "condition_changes": [],
    "question": null,
    "recommendation_id": "103",
    "history_item_ids": [],
    "notice": null
  }
}
```

base_condition_id는 과거 추천의 조건 ID가 아닌 상담의 현재 조건 ID다. patch를 생략하면 과거 입력을 재사용한다. 과거 추천 101은 유지하고 새 추천 103을 만든다.





## P01 · GET /api/v1/institutions

역할: 은행 필터·선호 입력용 목록.  
시스템 행동·저장 연결: CATALOG, 1-5B 지원 / institutions.

요청값: `q?`, `cursor?`, `limit?`.

URL query 예시: `?q=은행&limit=20`

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200 목록: `id, name, source_key`.

200 OK 응답 JSON 예시:

```json
{
  "data": [
    {
      "id": "10",
      "name": "가상 A은행",
      "source_key": "example-bank"
    }
  ],
  "page": {
    "next_cursor": null
  }
}
```

## P02 · GET /api/v1/products

역할: 승인된 현재 상품 목록 탐색.  
시스템 행동·저장 연결: CATALOG / 상품·옵션·범위별 상태.

요청값: `product_type` 필수; `institution_id?`, `term_months?`, `sort?`, `cursor?`, `limit?`.

URL query 예시: `?product_type=SAVING&term_months=12&limit=20`

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200 목록: `id, product_version_id, name, institution, option_summaries, disclosure_info, collected_at`.

200 OK 응답 JSON 예시:

```json
{
  "data": [
    {
      "id": "20",
      "product_version_id": "7",
      "name": "가상 A적금",
      "institution": {
        "id": "10",
        "name": "가상 A은행"
      },
      "option_summaries": [
        {
          "id": "700",
          "term_months": 12,
          "base_rate_percent": "3.0"
        }
      ],
      "disclosure_info": {
        "disclosure_month": "202611"
      },
      "collected_at": "2026-12-01T10:00:00+09:00"
    }
  ],
  "page": {
    "next_cursor": null
  }
}
```

## P03 · GET /api/v1/products/{product_id}

역할: 현재 상품 상세.  
시스템 행동·저장 연결: CATALOG / products, versions, 유형별 상세.

요청값: 경로 ID.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200: 식별·현재 상태·마지막 확인 버전·유형별 조건·옵션·출처 시점·conditions/information_gaps; 개인별 판정 제외; 없는 ID 404.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "id": "20",
    "product_version_id": "7",
    "listing_status": "PRESENT",
    "product_type": "SAVING",
    "name": "가상 A적금",
    "institution": {
      "id": "10",
      "name": "가상 A은행"
    },
    "terms": {
      "join_way": "인터넷"
    },
    "options": [
      {
        "id": "700",
        "term_months": 12,
        "base_rate_percent": "3.0",
        "max_rate_percent": "3.3"
      }
    ],
    "disclosure_month": "202611",
    "collected_at": "2026-12-01T10:00:00+09:00",
    "conditions": [
      {
        "id": "71",
        "condition_role": "BENEFIT",
        "timing": "AFTER_JOIN",
        "support_status": "SUPPORTED",
        "source_text": "가입 후 급여이체 실적 충족 시 연 0.3%p 우대",
        "source_locator": "finlife:spcl_cnd"
      }
    ],
    "information_gaps": []
  }
}
```

## P04 · POST /api/v1/product-comparisons

역할: 선택 옵션을 같은 가정으로 비교.  
시스템 행동·저장 연결: CATALOG, 1-6 계산 로직 재사용 / 옵션·금리·상세.

요청값: `option_ids` 2~5개, `product_type`, `assumptions`(금액·기간·상환 방식 등 유형별 필수).

요청 JSON 예시:

```json
{
  "option_ids": [
    "700",
    "800"
  ],
  "product_type": "SAVING",
  "assumptions": {
    "monthly_amount_won": "500000",
    "term_months": 12
  }
}
```

반환 계약: 200: `items[{option_id,product_version_id,metrics,assumptions,limitations}], comparison_scope, calculated_at`; 결과 미영구저장.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "items": [
      {
        "option_id": "700",
        "product_version_id": "7",
        "metrics": [
          {
            "key": "interest_before_tax_won",
            "value": "97500",
            "unit": "KRW"
          }
        ],
        "assumptions": {
          "monthly_amount_won": "500000",
          "term_months": 12,
          "annual_rate_percent": "3.0",
          "interest_method": "SIMPLE",
          "payment_timing": "MONTH_START",
          "tax_included": false,
          "preferential_rate_applied": false
        },
        "limitations": [
          "세금 및 우대금리 제외"
        ]
      },
      {
        "option_id": "800",
        "product_version_id": "8",
        "metrics": [
          {
            "key": "interest_before_tax_won",
            "value": "91000",
            "unit": "KRW"
          }
        ],
        "assumptions": {
          "monthly_amount_won": "500000",
          "term_months": 12,
          "annual_rate_percent": "2.8",
          "interest_method": "SIMPLE",
          "payment_timing": "MONTH_START",
          "tax_included": false,
          "preferential_rate_applied": false
        },
        "limitations": [
          "세금 및 우대금리 제외"
        ]
      }
    ],
    "comparison_scope": "동일 상품군·금액·기간의 기본금리 비교 예시",
    "calculated_at": "2026-12-01T10:00:00+09:00"
  }
}
```

## P05 · GET /api/v1/products/{product_id}/channels

역할: 검증된 공식 가입·상담 경로 안내.  
시스템 행동·저장 연결: CATALOG, 원본 정상 흐름 5 / product_channels.

요청값: 경로 ID.

요청 JSON 본문: 없음. 경로·query·인증 헤더만 사용한다.

반환 계약: 200: `product_id, channels[{id,type,label,url,instructions,verified_at}], checked_at`.

200 OK 응답 JSON 예시:

```json
{
  "data": {
    "product_id": "20",
    "channels": [
      {
        "id": "81",
        "type": "WEB",
        "label": "가상 은행 공식 안내",
        "url": "https://bank.example.com/savings",
        "instructions": "실서비스에서는 검증된 공식 경로만 반환합니다.",
        "verified_at": "2026-12-01T10:00:00+09:00"
      }
    ],
    "checked_at": "2026-12-01T10:00:00+09:00"
  }
}
```

검증된 채널이 없으면 channels는 빈 목록이다. 방문 안내처럼 링크가 없으면 url은 null이다.

## 상담 결과의 분기

C03·C05·H04는 같은 TurnResult 형태다. RECOMMENDATION은 위 예시처럼 H02에서 상세를 조회한다. 아래 예시는 나머지 분기이며 사용하지 않는 단일 필드는 null, 목록은 []다. 과거 조회는 현재 조건을 변경하지 않는다.

### QUESTION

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
      "id": "60",
      "proposal_id": "70",
      "text": "매달 얼마를 몇 개월 저축할 계획인가요?",
      "target_fields": [
        "monthly_amount_won",
        "term_months"
      ],
      "choices": [],
      "expires_at": null
    },
    "recommendation_id": null,
    "history_item_ids": [],
    "notice": null
  }
}
```

### NO_MATCH

```json
{
  "data": {
    "type": "NO_MATCH",
    "consultation_id": "50",
    "request_message_id": "401",
    "assistant_message_id": "402",
    "current_condition": {
      "id": "301",
      "version_no": 1,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 12,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "condition_changes": [],
    "question": null,
    "recommendation_id": "104",
    "history_item_ids": [],
    "notice": "조건에 맞는 후보가 없습니다. 조건을 자동 완화하지 않았습니다."
  }
}
```

### HISTORY

```json
{
  "data": {
    "type": "HISTORY",
    "consultation_id": "50",
    "request_message_id": "401",
    "assistant_message_id": "402",
    "current_condition": {
      "id": "302",
      "version_no": 2,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 24,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "condition_changes": [],
    "question": null,
    "recommendation_id": "101",
    "history_item_ids": [
      "200"
    ],
    "notice": null
  }
}
```

### NOTICE

```json
{
  "data": {
    "type": "NOTICE",
    "consultation_id": "50",
    "request_message_id": "401",
    "assistant_message_id": "402",
    "current_condition": {
      "id": "301",
      "version_no": 1,
      "schema_version": "example-v1",
      "product_type": "SAVING",
      "goal_text": "이사 비용 마련",
      "monthly_amount_won": "500000",
      "lump_sum_won": null,
      "loan_amount_won": null,
      "term_months": 12,
      "needed_on": null,
      "sort_key": null,
      "extra_conditions": {},
      "bank_rules": [],
      "confirmed_at": "2026-12-01T10:00:00+09:00",
      "benefit_preferences": []
    },
    "condition_changes": [],
    "question": null,
    "recommendation_id": null,
    "history_item_ids": [],
    "notice": "이 요청은 현재 지원 범위에 포함되지 않습니다."
  }
}
```

## 오류 예시와 남은 결정

오래된 조건으로 변경 요청하면 409이며 C02로 현재 조건을 다시 확인한다. 로그인 필요 401, 권한·재인증 403, 개인 자원 없음 404, 입력 의미 오류 422, 요청 제한 429, 외부 처리 오류 502/503/504는 상세 문서를 따른다. 정상 후보 0건은 NO_MATCH이며 외부 실패를 0건으로 표시하지 않는다.

`Content-Type: application/problem+json`

```json
{
  "type": "about:blank",
  "title": "Conflict",
  "status": 409,
  "detail": "다른 요청에서 상담 조건이 변경되었습니다.",
  "code": "CONDITION_VERSION_CONFLICT",
  "current_condition_id": "302",
  "request_id": "req-example"
}
```

세션·동기 응답·동일 상담 재추천은 아직 가정이다. 상품군별 조건과 새 조건 계약 외의 중첩 응답 세부, 메시지와 표시 추천 연결, 요청 결과 복구 저장소는 구현 전에 정해야 한다. 204 탈퇴는 외부 제공자 계정·백업까지 즉시 삭제한다는 뜻이 아니다. 내부 I01~I10 계약에는 외부 URL을 추가하지 않았다.

## 조건 안내에 답변하고 우대만 제외하는 예

아래는 H02 후보와 함께 받은 안내에 답하는 C03 요청이다. 사용자 선택을 새 조건 버전에 반영하고 새 추천을 저장한다. 과거 추천 101은 바꾸지 않는다. 새로운 Idempotency-Key는 client_message_key와 동일하게 전송한다.

```json
{
  "text": "이 상품의 급여이체 우대는 빼고 비교해주세요.",
  "base_condition_id": "301",
  "client_message_key": "123e4567-e89b-42d3-a456-426614174001",
  "answer_to_prompt": {
    "recommendation_id": "101",
    "item_id": "200",
    "prompt_key": "salary-offer"
  }
}
```

C05의 명시적 변경은 기존 patch에 다음 benefit_changes를 추가할 수 있다. source_message_id는 서버가 연결한다. 범위가 모호한 자연어 요청은 기존 QUESTION 흐름으로 확인하며 조건을 먼저 바꾸지 않는다.

```json
{
  "base_condition_id": "301",
  "patch": {
    "set": {},
    "unset": [],
    "bank_changes": [],
    "benefit_changes": [
      {
        "operation": "UPSERT",
        "preference_id": "exclude-salary-71",
        "scope": "PRODUCT_CONDITION",
        "target": {"product_condition_id": "71", "product_id": "20", "product_version_id": "7"},
        "action": "EXCLUDE_BENEFIT"
      }
    ]
  }
}
```

반환은 기존 TurnResult의 새 current_condition·recommendation_id다. 새 H02에서는 해당 우대를 EXCLUDED/USER_DECLINED로 남기고, 다른 우대가 없다면 현재 금리와 추가 가능 총금리는 모두 3.0%가 된다. 조건 거절 자체를 NOT_MET라는 객관적 자격 판정으로 바꾸지 않는다. 다른 우대·필수조건은 그대로 유지한다.
