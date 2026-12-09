-- PostgreSQL 19 reference design; not a deployed migration.

-- Generated 2026-11-26. All application lifecycle requirements are in ERD_설계서.md.

BEGIN;

CREATE TABLE collection_scopes (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    scope_key TEXT NOT NULL,
    source_key VARCHAR(40) NOT NULL,
    product_type VARCHAR(24) NOT NULL,
    region_key TEXT NOT NULL,
    period_key TEXT NOT NULL,
    request_template JSONB DEFAULT '{}'::jsonb NOT NULL,
    enabled BOOLEAN DEFAULT true NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_collection_scopes PRIMARY KEY (id),
    CONSTRAINT uq_collection_scopes_1 UNIQUE (scope_key),
    CONSTRAINT ck_collection_scopes_1 CHECK (jsonb_typeof(request_template) = 'object'),
    CONSTRAINT ck_collection_scopes_2 CHECK (product_type IN ('DEPOSIT', 'SAVING', 'MORTGAGE', 'JEONSE', 'CREDIT', 'BUSINESS_LOAN', 'PENSION'))
);

COMMENT ON TABLE collection_scopes IS '동일 범위의 정상 수집본끼리 비교하기 위한 기준';

COMMENT ON COLUMN collection_scopes.id IS '수집 범위 ID; 내부 식별자';

COMMENT ON COLUMN collection_scopes.scope_key IS '범위 키; 출처·상품군·권역·필터·기간을 정규화한 식별값';

COMMENT ON COLUMN collection_scopes.source_key IS '출처; FINLIFE 또는 연금 엔드포인트 식별';

COMMENT ON COLUMN collection_scopes.product_type IS '상품군; 7개 상품군 코드';

COMMENT ON COLUMN collection_scopes.region_key IS '권역; 미적용은 ALL; 출처별 코드를 문자열로 보존';

COMMENT ON COLUMN collection_scopes.period_key IS '조회 기간 키; CURRENT 또는 YYYY-Qn 등 수집 범위';

COMMENT ON COLUMN collection_scopes.request_template IS '요청 조건; 인증키를 제외한 필터·요청 조건';

COMMENT ON COLUMN collection_scopes.enabled IS '수집 사용; 09:00 스케줄은 서버 운영 설정';

COMMENT ON COLUMN collection_scopes.created_at IS '생성 시각; 절대 시각; 화면에서 한국 시간으로 표시';

CREATE TABLE collection_runs (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    scope_id BIGINT NOT NULL,
    status VARCHAR(20) DEFAULT 'RUNNING' NOT NULL,
    expected_pages INTEGER,
    expected_records INTEGER,
    validation_report JSONB DEFAULT '{}'::jsonb NOT NULL,
    publication_status VARCHAR(20) DEFAULT 'HOLD' NOT NULL,
    parser_version TEXT NOT NULL,
    started_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    finished_at TIMESTAMPTZ,
    published_at TIMESTAMPTZ,
    CONSTRAINT pk_collection_runs PRIMARY KEY (id),
    CONSTRAINT uq_collection_runs_1 UNIQUE (id, scope_id),
    CONSTRAINT ck_collection_runs_1 CHECK (status IN ('RUNNING', 'SUCCEEDED', 'FAILED', 'REVIEW')),
    CONSTRAINT ck_collection_runs_2 CHECK (publication_status IN ('HOLD', 'PUBLISHED', 'REJECTED')),
    CONSTRAINT ck_collection_runs_3 CHECK (expected_pages IS NULL OR expected_pages >= 0),
    CONSTRAINT ck_collection_runs_4 CHECK (expected_records IS NULL OR expected_records >= 0),
    CONSTRAINT ck_collection_runs_5 CHECK (finished_at IS NULL OR finished_at >= started_at),
    CONSTRAINT ck_collection_runs_6 CHECK (publication_status <> 'PUBLISHED' OR (status = 'SUCCEEDED' AND published_at IS NOT NULL AND finished_at IS NOT NULL)),
    CONSTRAINT ck_collection_runs_7 CHECK (jsonb_typeof(validation_report) = 'object')
);

COMMENT ON TABLE collection_runs IS '한 수집 범위의 전체 페이지 수집·검토·공개 상태';

COMMENT ON COLUMN collection_runs.id IS '수집 실행 ID; 범위별 실행 식별자';

COMMENT ON COLUMN collection_runs.scope_id IS '수집 범위; collection_scopes 참조';

COMMENT ON COLUMN collection_runs.status IS '작업 상태; RUNNING / SUCCEEDED / FAILED / REVIEW';

COMMENT ON COLUMN collection_runs.expected_pages IS '예상 페이지 수; 첫 응답 이후 알 수 있음; 무페이지 API는 규칙으로 정의';

COMMENT ON COLUMN collection_runs.expected_records IS '원천 전체 건수; 상품 수인지 옵션 수인지 출처별 검증';

COMMENT ON COLUMN collection_runs.validation_report IS '수집 검사 결과; 누락·중복·건수 변화·검토 사유';

COMMENT ON COLUMN collection_runs.publication_status IS '공개 상태; HOLD / PUBLISHED / REJECTED';

COMMENT ON COLUMN collection_runs.parser_version IS '파서 버전; 출처별 변환 규칙 버전';

COMMENT ON COLUMN collection_runs.started_at IS '시작 시각; 실행 시작';

COMMENT ON COLUMN collection_runs.finished_at IS '종료 시각; 완료·실패 후 기록';

COMMENT ON COLUMN collection_runs.published_at IS '공개 시각; 추천용 수집본 승인 시각';

CREATE TABLE collection_pages (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    run_id BIGINT NOT NULL,
    page_no INTEGER NOT NULL,
    attempt_no INTEGER DEFAULT 1 NOT NULL,
    status VARCHAR(20) DEFAULT 'RUNNING' NOT NULL,
    http_status SMALLINT,
    api_error_code TEXT,
    response_page_no INTEGER,
    max_page_no INTEGER,
    record_count INTEGER,
    payload_hash CHAR(64),
    raw_payload JSONB,
    raw_body TEXT,
    error_summary TEXT,
    requested_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    received_at TIMESTAMPTZ,
    CONSTRAINT pk_collection_pages PRIMARY KEY (id),
    CONSTRAINT uq_collection_pages_1 UNIQUE (run_id, page_no, attempt_no),
    CONSTRAINT uq_collection_pages_2 UNIQUE (id, run_id),
    CONSTRAINT ck_collection_pages_1 CHECK (page_no > 0),
    CONSTRAINT ck_collection_pages_2 CHECK (attempt_no > 0),
    CONSTRAINT ck_collection_pages_3 CHECK (status IN ('RUNNING', 'VALID', 'FAILED', 'REVIEW')),
    CONSTRAINT ck_collection_pages_4 CHECK (http_status IS NULL OR http_status BETWEEN 100 AND 599),
    CONSTRAINT ck_collection_pages_5 CHECK (record_count IS NULL OR record_count >= 0),
    CONSTRAINT ck_collection_pages_6 CHECK (status <> 'VALID' OR raw_payload IS NOT NULL),
    CONSTRAINT ck_collection_pages_7 CHECK (payload_hash ~ '^[0-9a-f]{64}$')
);

COMMENT ON TABLE collection_pages IS '실패·재시도까지 포함한 페이지별 요청과 원문 기록';

COMMENT ON COLUMN collection_pages.id IS '요청 ID; 각 재시도는 별도 행';

COMMENT ON COLUMN collection_pages.run_id IS '수집 실행; collection_runs 참조';

COMMENT ON COLUMN collection_pages.page_no IS '요청 페이지; 페이지 없는 출처는 내부적으로 1 사용';

COMMENT ON COLUMN collection_pages.attempt_no IS '시도 번호; 동일 실행·페이지의 재시도 번호';

COMMENT ON COLUMN collection_pages.status IS '요청 상태; RUNNING / VALID / FAILED / REVIEW';

COMMENT ON COLUMN collection_pages.http_status IS 'HTTP 상태; 타임아웃이면 NULL';

COMMENT ON COLUMN collection_pages.api_error_code IS 'API 오류 코드; 원천 코드; HTTP 200만으로 성공 아님';

COMMENT ON COLUMN collection_pages.response_page_no IS '응답 페이지; 실제 받은 페이지';

COMMENT ON COLUMN collection_pages.max_page_no IS '최대 페이지; 응답 원문과 함께 보존';

COMMENT ON COLUMN collection_pages.record_count IS '수신 상품 수; baseList 등의 행 수; 옵션 수와 분리';

COMMENT ON COLUMN collection_pages.payload_hash IS '원문 해시; 원문 무결성 비교용 SHA-256';

COMMENT ON COLUMN collection_pages.raw_payload IS '원문 JSON; JSON을 해석한 경우; 실패 HTML은 raw_body';

COMMENT ON COLUMN collection_pages.raw_body IS '원문 문자열; 파싱 전 문자열; 키·민감 헤더 저장 금지';

COMMENT ON COLUMN collection_pages.error_summary IS '오류 요약; 비밀값 제거한 오류';

COMMENT ON COLUMN collection_pages.requested_at IS '요청 시각; 최초 요청·재시도 구분';

COMMENT ON COLUMN collection_pages.received_at IS '응답 시각; 미수신이면 NULL';

CREATE TABLE institutions (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    source_key VARCHAR(40) NOT NULL,
    external_code TEXT NOT NULL,
    name TEXT NOT NULL,
    identity_status VARCHAR(20) DEFAULT 'UNVERIFIED' NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_institutions PRIMARY KEY (id),
    CONSTRAINT uq_institutions_1 UNIQUE (source_key, external_code),
    CONSTRAINT uq_institutions_2 UNIQUE (id, source_key),
    CONSTRAINT ck_institutions_1 CHECK (identity_status IN ('UNVERIFIED', 'VERIFIED'))
);

COMMENT ON TABLE institutions IS '출처별 금융회사 코드와 이름';

COMMENT ON COLUMN institutions.id IS '금융회사 ID; 공통 내부 식별자';

COMMENT ON COLUMN institutions.source_key IS '출처; 출처별 코드 공간';

COMMENT ON COLUMN institutions.external_code IS '외부 회사 코드; 앞자리 0 보존; 연금은 검토된 내부 매핑 키 사용 가능';

COMMENT ON COLUMN institutions.name IS '금융회사명; 현재 표시명';

COMMENT ON COLUMN institutions.identity_status IS '식별 확인 상태; UNVERIFIED / VERIFIED; 이름만으로 출처 간 병합 금지';

COMMENT ON COLUMN institutions.created_at IS '생성 시각; 내부 기록';

CREATE TABLE products (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    institution_id BIGINT NOT NULL,
    source_key VARCHAR(40) NOT NULL,
    product_type VARCHAR(24) NOT NULL,
    external_key TEXT NOT NULL,
    identity_status VARCHAR(20) DEFAULT 'UNVERIFIED' NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_products PRIMARY KEY (id),
    CONSTRAINT uq_products_1 UNIQUE (institution_id, source_key, product_type, external_key),
    CONSTRAINT ck_products_1 CHECK (product_type IN ('DEPOSIT', 'SAVING', 'MORTGAGE', 'JEONSE', 'CREDIT', 'BUSINESS_LOAN', 'PENSION')),
    CONSTRAINT ck_products_2 CHECK (identity_status IN ('UNVERIFIED', 'VERIFIED'))
);

COMMENT ON TABLE products IS '상품의 지속적인 식별 정보; 조건은 버전 테이블에 저장';

COMMENT ON COLUMN products.id IS '상품 ID; 추천·근거의 공통 식별자';

COMMENT ON COLUMN products.institution_id IS '금융회사; 출처가 같은 회사와 연결';

COMMENT ON COLUMN products.source_key IS '출처; institutions와 복합 FK';

COMMENT ON COLUMN products.product_type IS '상품군; 예금·적금·대출 4종·연금저축';

COMMENT ON COLUMN products.external_key IS '외부 상품 키; 공식 상품코드 또는 수동 검토한 출처별 키';

COMMENT ON COLUMN products.identity_status IS '식별 확인 상태; 실응답 식별 검증 전 추천 공개 보류';

COMMENT ON COLUMN products.created_at IS '최초 발견 시각; 미등재라도 행 삭제하지 않음';

CREATE TABLE product_versions (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    product_id BIGINT NOT NULL,
    version_no INTEGER NOT NULL,
    content_hash CHAR(64) NOT NULL,
    parser_version TEXT NOT NULL,
    name TEXT NOT NULL,
    disclosure_month CHAR(6),
    disclosure_start_on DATE,
    disclosure_end_on DATE,
    source_as_of DATE,
    source_submitted_at TIMESTAMP,
    base_payload JSONB NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_product_versions PRIMARY KEY (id),
    CONSTRAINT uq_product_versions_1 UNIQUE (product_id, version_no),
    CONSTRAINT uq_product_versions_2 UNIQUE (product_id, content_hash, parser_version),
    CONSTRAINT uq_product_versions_3 UNIQUE (id, product_id),
    CONSTRAINT ck_product_versions_1 CHECK (version_no > 0),
    CONSTRAINT ck_product_versions_2 CHECK (jsonb_typeof(base_payload) = 'object'),
    CONSTRAINT ck_product_versions_3 CHECK (disclosure_month IS NULL OR disclosure_month ~ '^[0-9]{4}(0[1-9]|1[0-2])$'),
    CONSTRAINT ck_product_versions_4 CHECK (disclosure_end_on IS NULL OR disclosure_start_on IS NULL OR disclosure_end_on >= disclosure_start_on),
    CONSTRAINT ck_product_versions_5 CHECK (content_hash ~ '^[0-9a-f]{64}$')
);

COMMENT ON TABLE product_versions IS '기본 조건과 전체 옵션 집합의 변경을 보존하는 불변 버전';

COMMENT ON COLUMN product_versions.id IS '상품 버전 ID; 과거 추천이 직접 참조';

COMMENT ON COLUMN product_versions.product_id IS '상품; products 참조';

COMMENT ON COLUMN product_versions.version_no IS '버전 번호; 상품별 1부터 증가';

COMMENT ON COLUMN product_versions.content_hash IS '내용 해시; 기본 정보·전체 옵션·시점의 정규화 해시';

COMMENT ON COLUMN product_versions.parser_version IS '파서 버전; 파서 변경 시 같은 원문도 재변환 가능';

COMMENT ON COLUMN product_versions.name IS '상품명; 당시 표시명';

COMMENT ON COLUMN product_versions.disclosure_month IS '공시월; 원천 YYYYMM; 없는 출처는 NULL';

COMMENT ON COLUMN product_versions.disclosure_start_on IS '공시 시작일; 개인 가입일이 아님';

COMMENT ON COLUMN product_versions.disclosure_end_on IS '공시 종료일; 실제 판매 종료를 자동 단정하지 않음';

COMMENT ON COLUMN product_versions.source_as_of IS '기준일; 연금 기준 분기 등은 원문에도 보존';

COMMENT ON COLUMN product_versions.source_submitted_at IS '원천 제출 시각; 원천 시간대 확인 전 절대 시각으로 임의 해석 금지';

COMMENT ON COLUMN product_versions.base_payload IS '기본 원문; 상품별 base 정보; 변환 전 값 보존';

COMMENT ON COLUMN product_versions.created_at IS '생성 시각; 변경 없는 매일 수집은 기존 버전 재사용';

CREATE TABLE product_options (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    product_version_id BIGINT NOT NULL,
    option_key TEXT NOT NULL,
    option_kind VARCHAR(24) NOT NULL,
    raw_payload JSONB NOT NULL,
    CONSTRAINT pk_product_options PRIMARY KEY (id),
    CONSTRAINT uq_product_options_1 UNIQUE (product_version_id, option_key),
    CONSTRAINT uq_product_options_2 UNIQUE (id, product_version_id),
    CONSTRAINT ck_product_options_1 CHECK (option_kind IN ('SAVINGS', 'LOAN', 'CREDIT', 'PENSION')),
    CONSTRAINT ck_product_options_2 CHECK (jsonb_typeof(raw_payload) = 'object')
);

COMMENT ON TABLE product_options IS '같은 상품의 기간·상환·금리 방식 또는 관측 단위를 분리';

COMMENT ON COLUMN product_options.id IS '옵션 ID; 해당 상품 버전 내 비교 단위';

COMMENT ON COLUMN product_options.product_version_id IS '상품 버전; product_versions 참조';

COMMENT ON COLUMN product_options.option_key IS '옵션 키; 기간·방식 등으로 구성; 금리·수집일을 키에 넣지 않음';

COMMENT ON COLUMN product_options.option_kind IS '옵션 유형; SAVINGS / LOAN / CREDIT / PENSION';

COMMENT ON COLUMN product_options.raw_payload IS '옵션 원문; 출처 옵션 원문 보존';

CREATE TABLE collection_observations (
    run_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    product_version_id BIGINT NOT NULL,
    page_id BIGINT NOT NULL,
    observed_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_collection_observations PRIMARY KEY (run_id, product_id),
    CONSTRAINT uq_collection_observations_1 UNIQUE (run_id, product_id, product_version_id)
);

COMMENT ON TABLE collection_observations IS '수집 실행에서 실제로 발견한 상품과 조건 버전';

COMMENT ON COLUMN collection_observations.run_id IS '수집 실행; collection_runs 참조';

COMMENT ON COLUMN collection_observations.product_id IS '상품; product_versions와 복합 FK';

COMMENT ON COLUMN collection_observations.product_version_id IS '상품 버전; 이번 수집에서 본 조건 버전';

COMMENT ON COLUMN collection_observations.page_id IS '원문 요청; 동일 실행의 페이지 요청';

COMMENT ON COLUMN collection_observations.observed_at IS '관측 시각; 그 버전을 다시 확인한 시각';

CREATE TABLE scope_product_states (
    scope_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    product_version_id BIGINT NOT NULL,
    last_seen_run_id BIGINT NOT NULL,
    evaluated_run_id BIGINT NOT NULL,
    listing_status VARCHAR(12) NOT NULL,
    last_seen_at TIMESTAMPTZ NOT NULL,
    evaluated_at TIMESTAMPTZ NOT NULL,
    CONSTRAINT pk_scope_product_states PRIMARY KEY (scope_id, product_id),
    CONSTRAINT ck_scope_product_states_1 CHECK (listing_status IN ('PRESENT', 'ABSENT')),
    CONSTRAINT ck_scope_product_states_2 CHECK (evaluated_at >= last_seen_at)
);

COMMENT ON TABLE scope_product_states IS '승인된 정상 수집을 기준으로 갱신하는 현재 상태';

COMMENT ON COLUMN scope_product_states.scope_id IS '수집 범위; 같은 범위끼리 미등재 판단';

COMMENT ON COLUMN scope_product_states.product_id IS '상품; 물리 삭제 대신 상태 변경';

COMMENT ON COLUMN scope_product_states.product_version_id IS '마지막 확인 버전; 미등재여도 과거 버전 유지';

COMMENT ON COLUMN scope_product_states.last_seen_run_id IS '마지막 관측 실행; 해당 범위의 실행';

COMMENT ON COLUMN scope_product_states.evaluated_run_id IS '최종 판정 실행; 등재·미등재를 결정한 정상 실행';

COMMENT ON COLUMN scope_product_states.listing_status IS '등재 상태; PRESENT / ABSENT';

COMMENT ON COLUMN scope_product_states.last_seen_at IS '마지막 관측 시각; 실제로 다시 본 시각';

COMMENT ON COLUMN scope_product_states.evaluated_at IS '판정 시각; 최신 정상 실행으로 판정한 시각';

CREATE TABLE product_channels (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    product_id BIGINT NOT NULL,
    channel_key TEXT NOT NULL,
    channel_type VARCHAR(16) NOT NULL,
    label TEXT NOT NULL,
    url TEXT,
    instructions TEXT,
    evidence_url TEXT,
    verification_status VARCHAR(16) DEFAULT 'UNVERIFIED' NOT NULL,
    verified_at TIMESTAMPTZ,
    CONSTRAINT pk_product_channels PRIMARY KEY (id),
    CONSTRAINT uq_product_channels_1 UNIQUE (product_id, channel_key),
    CONSTRAINT ck_product_channels_1 CHECK (channel_type IN ('WEB', 'APP', 'BRANCH')),
    CONSTRAINT ck_product_channels_2 CHECK (verification_status IN ('UNVERIFIED', 'VERIFIED', 'REJECTED')),
    CONSTRAINT ck_product_channels_3 CHECK (channel_type = 'BRANCH' OR url IS NOT NULL),
    CONSTRAINT ck_product_channels_4 CHECK (verification_status <> 'VERIFIED' OR (verified_at IS NOT NULL AND evidence_url IS NOT NULL))
);

COMMENT ON TABLE product_channels IS '공시 가입방법과 별개로 검토한 공식 채널';

COMMENT ON COLUMN product_channels.id IS '채널 ID; 내부 식별자';

COMMENT ON COLUMN product_channels.product_id IS '상품; 해당 상품의 공식 안내 경로';

COMMENT ON COLUMN product_channels.channel_key IS '채널 키; 상품별 안정된 내부 키';

COMMENT ON COLUMN product_channels.channel_type IS '채널 종류; WEB / APP / BRANCH';

COMMENT ON COLUMN product_channels.label IS '표시명; 은행 대표 홈페이지인지 상품 상세인지 명시';

COMMENT ON COLUMN product_channels.url IS '공식 URL; 영업점 안내는 URL 없이 허용';

COMMENT ON COLUMN product_channels.instructions IS '안내 내용; 앱·대표 페이지 이동 후 추가 탐색 안내';

COMMENT ON COLUMN product_channels.evidence_url IS '근거 URL; 공식 채널 확인에 사용한 출처';

COMMENT ON COLUMN product_channels.verification_status IS '검토 상태; UNVERIFIED / VERIFIED / REJECTED';

COMMENT ON COLUMN product_channels.verified_at IS '확인 시각; 검토 완료 시각';

CREATE TABLE savings_product_terms (
    product_version_id BIGINT NOT NULL,
    join_restriction_code TEXT,
    join_member_text TEXT,
    special_condition_text TEXT,
    notes_text TEXT,
    after_maturity_text TEXT,
    max_limit_won NUMERIC(20,0),
    join_way_text TEXT,
    CONSTRAINT pk_savings_product_terms PRIMARY KEY (product_version_id),
    CONSTRAINT ck_savings_product_terms_1 CHECK (max_limit_won IS NULL OR max_limit_won >= 0)
);

COMMENT ON TABLE savings_product_terms IS '예금·적금 상품 버전의 가입·우대·한도 원문';

COMMENT ON COLUMN savings_product_terms.product_version_id IS '상품 버전; 예금·적금만 연결';

COMMENT ON COLUMN savings_product_terms.join_restriction_code IS '가입 제한 코드; 원천 코드; 결측을 제한 없음으로 채우지 않음';

COMMENT ON COLUMN savings_product_terms.join_member_text IS '가입 대상; 원문';

COMMENT ON COLUMN savings_product_terms.special_condition_text IS '우대조건; 원문; 세부 논리·한도 유지';

COMMENT ON COLUMN savings_product_terms.notes_text IS '유의사항; 원문';

COMMENT ON COLUMN savings_product_terms.after_maturity_text IS '만기 후 이율; 기간별 수식·참조 원문';

COMMENT ON COLUMN savings_product_terms.max_limit_won IS '최고 한도(원); 한도 의미를 실응답으로 확인; NULL과 0 구분';

COMMENT ON COLUMN savings_product_terms.join_way_text IS '가입 방법; 공식 가입 URL과 구분';

CREATE TABLE savings_option_terms (
    option_id BIGINT NOT NULL,
    term_months SMALLINT NOT NULL,
    interest_type_code TEXT NOT NULL,
    reserve_type_code TEXT NOT NULL,
    base_rate_pct NUMERIC(9,5),
    max_rate_pct NUMERIC(9,5),
    CONSTRAINT pk_savings_option_terms PRIMARY KEY (option_id),
    CONSTRAINT ck_savings_option_terms_1 CHECK (term_months > 0)
);

COMMENT ON TABLE savings_option_terms IS '기간별 금리와 적립 방식을 정확한 십진수로 보존';

COMMENT ON COLUMN savings_option_terms.option_id IS '옵션; product_options 참조';

COMMENT ON COLUMN savings_option_terms.term_months IS '기간(개월); 정수 개월';

COMMENT ON COLUMN savings_option_terms.interest_type_code IS '이자 유형; 단리·복리 등 원천 코드';

COMMENT ON COLUMN savings_option_terms.reserve_type_code IS '적립 유형; 적금 정액·자유; 예금은 N/A';

COMMENT ON COLUMN savings_option_terms.base_rate_pct IS '기본금리(%); 연 이율; 3.5는 3.5%; 결측은 NULL';

COMMENT ON COLUMN savings_option_terms.max_rate_pct IS '최고 우대금리(%); 우대 포함 최고금리; 기본금리에 다시 더하지 않음';

CREATE TABLE loan_product_terms (
    product_version_id BIGINT NOT NULL,
    join_way_text TEXT,
    incidental_cost_text TEXT,
    early_repayment_text TEXT,
    overdue_rate_text TEXT,
    limit_text TEXT,
    limit_detail_text TEXT,
    eligibility_text TEXT,
    eligibility_detail_text TEXT,
    special_rate_text TEXT,
    purpose_text TEXT,
    term_text TEXT,
    loan_category_code TEXT,
    cb_name TEXT,
    CONSTRAINT pk_loan_product_terms PRIMARY KEY (product_version_id)
);

COMMENT ON TABLE loan_product_terms IS '대출군별 제공 범위를 구분해 문장 조건 보존';

COMMENT ON COLUMN loan_product_terms.product_version_id IS '상품 버전; 대출 4종';

COMMENT ON COLUMN loan_product_terms.join_way_text IS '가입 방법; 원문';

COMMENT ON COLUMN loan_product_terms.incidental_cost_text IS '부대비용; 원문; 미확인 비용을 0으로 계산하지 않음';

COMMENT ON COLUMN loan_product_terms.early_repayment_text IS '중도상환수수료; 적용 기간·면제·상한 보존';

COMMENT ON COLUMN loan_product_terms.overdue_rate_text IS '연체이율; 원문';

COMMENT ON COLUMN loan_product_terms.limit_text IS '한도 설명; loan_lmt 또는 사업자 한도';

COMMENT ON COLUMN loan_product_terms.limit_detail_text IS '한도 세부; 사업자 세부요건';

COMMENT ON COLUMN loan_product_terms.eligibility_text IS '가입조건; 사업자 join_deny는 예금 제한 코드와 구분';

COMMENT ON COLUMN loan_product_terms.eligibility_detail_text IS '가입조건 세부; 해당 API가 제공할 때만 저장';

COMMENT ON COLUMN loan_product_terms.special_rate_text IS '우대금리 설명; 사업자 spcl_rate';

COMMENT ON COLUMN loan_product_terms.purpose_text IS '자금 용도; 사업자 use_way';

COMMENT ON COLUMN loan_product_terms.term_text IS '대출기간; 원천이 제공할 때만 저장';

COMMENT ON COLUMN loan_product_terms.loan_category_code IS '대출 종류; 신용대출·사업자 유형의 출처별 코드';

COMMENT ON COLUMN loan_product_terms.cb_name IS '신용평가회사; KCB·NICE 임의 환산 금지';

CREATE TABLE loan_option_terms (
    option_id BIGINT NOT NULL,
    collateral_type_code TEXT,
    repayment_type_code TEXT,
    rate_type_code TEXT,
    min_rate_pct NUMERIC(9,5),
    max_rate_pct NUMERIC(9,5),
    avg_rate_pct NUMERIC(9,5),
    CONSTRAINT pk_loan_option_terms PRIMARY KEY (option_id)
);

COMMENT ON TABLE loan_option_terms IS '담보·상환·금리 방식별 범위 금리';

COMMENT ON COLUMN loan_option_terms.option_id IS '옵션; 주담대·전세·사업자 범위 옵션';

COMMENT ON COLUMN loan_option_terms.collateral_type_code IS '담보 유형; 전세 등 미제공 유형은 NULL';

COMMENT ON COLUMN loan_option_terms.repayment_type_code IS '상환 유형; 같은 방식끼리 비교';

COMMENT ON COLUMN loan_option_terms.rate_type_code IS '금리 유형; 고정·변동 등 원천 코드';

COMMENT ON COLUMN loan_option_terms.min_rate_pct IS '최저금리(%); 공시 금리; 개인 승인금리 아님';

COMMENT ON COLUMN loan_option_terms.max_rate_pct IS '최고금리(%); 결측은 NULL';

COMMENT ON COLUMN loan_option_terms.avg_rate_pct IS '전월 평균금리(%); 범위금리와 구분';

CREATE TABLE credit_rate_points (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    option_id BIGINT NOT NULL,
    rate_kind VARCHAR(16) NOT NULL,
    band_key TEXT NOT NULL,
    score_lower SMALLINT,
    score_upper SMALLINT,
    rate_pct NUMERIC(9,5),
    source_field TEXT NOT NULL,
    CONSTRAINT pk_credit_rate_points PRIMARY KEY (id),
    CONSTRAINT uq_credit_rate_points_1 UNIQUE (option_id, rate_kind, band_key),
    CONSTRAINT ck_credit_rate_points_1 CHECK (rate_kind IN ('LEND', 'BASE', 'ADD', 'ADJUST')),
    CONSTRAINT ck_credit_rate_points_2 CHECK (score_lower IS NULL OR score_lower BETWEEN 0 AND 1000),
    CONSTRAINT ck_credit_rate_points_3 CHECK (score_upper IS NULL OR score_upper BETWEEN 0 AND 1000),
    CONSTRAINT ck_credit_rate_points_4 CHECK (score_lower IS NULL OR score_upper IS NULL OR score_lower <= score_upper),
    CONSTRAINT ck_credit_rate_points_5 CHECK (band_key <> 'AVG' OR (score_lower IS NULL AND score_upper IS NULL))
);

COMMENT ON TABLE credit_rate_points IS '신용·사업자의 금리 지표와 신용 구간을 행으로 저장';

COMMENT ON COLUMN credit_rate_points.id IS '금리점 ID; 내부 식별자';

COMMENT ON COLUMN credit_rate_points.option_id IS '옵션; 신용·사업자 해당 옵션';

COMMENT ON COLUMN credit_rate_points.rate_kind IS '금리 지표; LEND / BASE / ADD / ADJUST';

COMMENT ON COLUMN credit_rate_points.band_key IS '구간 키; 출처별 구간 또는 AVG';

COMMENT ON COLUMN credit_rate_points.score_lower IS '점수 하한; 미확정·평균은 NULL';

COMMENT ON COLUMN credit_rate_points.score_upper IS '점수 상한; 평가사 기준과 함께 사용';

COMMENT ON COLUMN credit_rate_points.rate_pct IS '금리(%); 구성 금리는 음수 가능; 0과 결측 구분';

COMMENT ON COLUMN credit_rate_points.source_field IS '원천 필드; crdt_grad_4 등 매핑 근거';

CREATE TABLE pension_product_terms (
    product_version_id BIGINT NOT NULL,
    launch_on DATE,
    pension_type_text TEXT,
    receive_method_text TEXT,
    fee_structure_text TEXT,
    sales_status_text TEXT,
    guarantee_text TEXT,
    CONSTRAINT pk_pension_product_terms PRIMARY KEY (product_version_id)
);

COMMENT ON TABLE pension_product_terms IS '별도 출처의 유형·판매·보장·수수료 구조';

COMMENT ON COLUMN pension_product_terms.product_version_id IS '상품 버전; 연금 확장; 기존 MVP 6종 범위는 유지';

COMMENT ON COLUMN pension_product_terms.launch_on IS '최초 판매일; 제공된 경우만 저장';

COMMENT ON COLUMN pension_product_terms.pension_type_text IS '상품 유형; 원천 분류';

COMMENT ON COLUMN pension_product_terms.receive_method_text IS '수령 방식; 원천 수령기간·방식';

COMMENT ON COLUMN pension_product_terms.fee_structure_text IS '수수료 구조; 원문';

COMMENT ON COLUMN pension_product_terms.sales_status_text IS '판매 여부; 불명확한 코드를 BOOLEAN으로 단정 금지';

COMMENT ON COLUMN pension_product_terms.guarantee_text IS '원금 보장; 유형·근거를 보존';

CREATE TABLE pension_metrics (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    option_id BIGINT NOT NULL,
    metric_key TEXT NOT NULL,
    metric_kind VARCHAR(24) NOT NULL,
    observed_on DATE NOT NULL,
    horizon_months SMALLINT,
    value NUMERIC(24,8),
    unit_code VARCHAR(20) NOT NULL,
    source_field TEXT NOT NULL,
    CONSTRAINT pk_pension_metrics PRIMARY KEY (id),
    CONSTRAINT uq_pension_metrics_1 UNIQUE (option_id, metric_key),
    CONSTRAINT ck_pension_metrics_1 CHECK (metric_kind IN ('RETURN', 'FEE', 'RESERVE', 'PRINCIPAL')),
    CONSTRAINT ck_pension_metrics_2 CHECK (horizon_months IS NULL OR horizon_months > 0)
);

COMMENT ON TABLE pension_metrics IS '관측 수익률·수수료·적립금을 금리와 분리';

COMMENT ON COLUMN pension_metrics.id IS '지표 ID; 내부 식별자';

COMMENT ON COLUMN pension_metrics.option_id IS '옵션; 관측 기준에 맞는 옵션';

COMMENT ON COLUMN pension_metrics.metric_key IS '지표 키; 원천·관측기간·시차를 포함한 비NULL 키';

COMMENT ON COLUMN pension_metrics.metric_kind IS '지표 종류; RETURN / FEE / RESERVE / PRINCIPAL';

COMMENT ON COLUMN pension_metrics.observed_on IS '관측 기준일; 분기 기준일 등';

COMMENT ON COLUMN pension_metrics.horizon_months IS '관측 기간(개월); 가입기간과 구분';

COMMENT ON COLUMN pension_metrics.value IS '값; 손실 수익률은 음수 가능';

COMMENT ON COLUMN pension_metrics.unit_code IS '단위; PCT / WON / 원천 검증 단위';

COMMENT ON COLUMN pension_metrics.source_field IS '원천 필드; 신·구 명세의 같은 이름도 시차 구분';

CREATE TABLE pension_insurance_terms (
    product_version_id BIGINT NOT NULL,
    published_rate_pct NUMERIC(9,5),
    guaranteed_rate_schedule JSONB,
    fp_fee_text TEXT,
    agent_fee_text TEXT,
    online_fee_text TEXT,
    CONSTRAINT pk_pension_insurance_terms PRIMARY KEY (product_version_id)
);

COMMENT ON TABLE pension_insurance_terms IS '관측 수익률과 보험 공시·보증이율을 분리';

COMMENT ON COLUMN pension_insurance_terms.product_version_id IS '상품 버전; 해당 연금보험 공시 버전';

COMMENT ON COLUMN pension_insurance_terms.published_rate_pct IS '공시이율(%); 기준일과 함께 해석';

COMMENT ON COLUMN pension_insurance_terms.guaranteed_rate_schedule IS '보증이율 구조; 기간별 차이를 잃지 않도록 정의된 JSON 구조 사용';

COMMENT ON COLUMN pension_insurance_terms.fp_fee_text IS '설계사 수수료; 원문';

COMMENT ON COLUMN pension_insurance_terms.agent_fee_text IS '대리점 수수료; 원문';

COMMENT ON COLUMN pension_insurance_terms.online_fee_text IS '온라인 수수료; 원문; 구분자는 규칙으로 처리';

CREATE TABLE normalization_results (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    input_hash CHAR(64) NOT NULL,
    input_payload JSONB NOT NULL,
    policy_version TEXT NOT NULL,
    schema_version TEXT NOT NULL,
    model_key TEXT NOT NULL,
    attempt_no INTEGER DEFAULT 1 NOT NULL,
    status VARCHAR(20) DEFAULT 'QUEUED' NOT NULL,
    structure_status VARCHAR(16) DEFAULT 'NOT_CHECKED' NOT NULL,
    semantic_status VARCHAR(20) DEFAULT 'NOT_REVIEWED' NOT NULL,
    output_json JSONB,
    validation_report JSONB DEFAULT '{}'::jsonb NOT NULL,
    input_tokens BIGINT DEFAULT 0 NOT NULL,
    output_tokens BIGINT DEFAULT 0 NOT NULL,
    reasoning_tokens BIGINT DEFAULT 0 NOT NULL,
    cost_usd NUMERIC(18,8),
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    completed_at TIMESTAMPTZ,
    CONSTRAINT pk_normalization_results PRIMARY KEY (id),
    CONSTRAINT uq_normalization_results_1 UNIQUE (input_hash, policy_version, schema_version, model_key, attempt_no),
    CONSTRAINT ck_normalization_results_1 CHECK (attempt_no > 0),
    CONSTRAINT ck_normalization_results_2 CHECK (jsonb_typeof(input_payload) = 'object'),
    CONSTRAINT ck_normalization_results_3 CHECK (jsonb_typeof(validation_report) = 'object'),
    CONSTRAINT ck_normalization_results_4 CHECK (status IN ('QUEUED', 'RUNNING', 'COMPLETED', 'FAILED')),
    CONSTRAINT ck_normalization_results_5 CHECK (structure_status IN ('NOT_CHECKED', 'PASSED', 'FAILED')),
    CONSTRAINT ck_normalization_results_6 CHECK (semantic_status IN ('NOT_REVIEWED', 'APPROVED', 'REJECTED', 'NEEDS_REVIEW')),
    CONSTRAINT ck_normalization_results_7 CHECK (input_tokens >= 0 AND output_tokens >= 0 AND reasoning_tokens >= 0),
    CONSTRAINT ck_normalization_results_8 CHECK (cost_usd IS NULL OR cost_usd >= 0),
    CONSTRAINT ck_normalization_results_9 CHECK (status <> 'COMPLETED' OR (output_json IS NOT NULL AND completed_at IS NOT NULL)),
    CONSTRAINT ck_normalization_results_10 CHECK (semantic_status <> 'APPROVED' OR (status = 'COMPLETED' AND structure_status = 'PASSED')),
    CONSTRAINT ck_normalization_results_11 CHECK (input_hash ~ '^[0-9a-f]{64}$')
);

COMMENT ON TABLE normalization_results IS '공개 상품 문장만 처리한 정제 결과와 비용·검사 기록';

COMMENT ON COLUMN normalization_results.id IS '정제 실행 ID; 재시도 이력 별도 행';

COMMENT ON COLUMN normalization_results.input_hash IS '정제 입력 해시; 문장+은행·상품군·참조 맥락의 해시';

COMMENT ON COLUMN normalization_results.input_payload IS '정제 입력; 개인 상담을 넣지 않는 공개 입력';

COMMENT ON COLUMN normalization_results.policy_version IS '정책 버전; 분류·재처리 규칙';

COMMENT ON COLUMN normalization_results.schema_version IS '출력 구조 버전; 조건 JSON 스키마 버전';

COMMENT ON COLUMN normalization_results.model_key IS '모델 버전; 가능하면 모델 스냅샷 고정';

COMMENT ON COLUMN normalization_results.attempt_no IS '시도 번호; 같은 설정의 정제 재시도';

COMMENT ON COLUMN normalization_results.status IS '실행 상태; QUEUED / RUNNING / COMPLETED / FAILED';

COMMENT ON COLUMN normalization_results.structure_status IS '형식 검사; NOT_CHECKED / PASSED / FAILED';

COMMENT ON COLUMN normalization_results.semantic_status IS '의미 검토; NOT_REVIEWED / APPROVED / REJECTED / NEEDS_REVIEW';

COMMENT ON COLUMN normalization_results.output_json IS '정제 출력; 공통 분류+세부 조건·상한·AND/OR·원문 근거';

COMMENT ON COLUMN normalization_results.validation_report IS '검사 내역; 검사 항목·사람/모델 검토 주체·근거·시각';

COMMENT ON COLUMN normalization_results.input_tokens IS '입력 토큰; 실제 usage 기록';

COMMENT ON COLUMN normalization_results.output_tokens IS '출력 토큰; 추론 포함 여부는 제공자 usage 정의에 따름';

COMMENT ON COLUMN normalization_results.reasoning_tokens IS '추론 토큰; 출력에 포함된 경우 비용에 중복 합산 금지';

COMMENT ON COLUMN normalization_results.cost_usd IS '비용(USD); 적용 단가·계산 근거는 검사 내역에 기록';

COMMENT ON COLUMN normalization_results.created_at IS '생성 시각; 큐 등록 시각';

COMMENT ON COLUMN normalization_results.completed_at IS '완료 시각; 성공·실패 종료';

CREATE TABLE product_normalizations (
    product_version_id BIGINT NOT NULL,
    field_group VARCHAR(40) NOT NULL,
    normalization_id BIGINT NOT NULL,
    is_current BOOLEAN DEFAULT false NOT NULL,
    linked_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_product_normalizations PRIMARY KEY (product_version_id, field_group, normalization_id),
    CONSTRAINT uq_product_normalizations_1 UNIQUE (product_version_id, normalization_id)
);

COMMENT ON TABLE product_normalizations IS '변경 없는 문장 정제 결과를 여러 공시 버전에 재사용';

COMMENT ON COLUMN product_normalizations.product_version_id IS '상품 버전; 현재 원문 버전과 연결';

COMMENT ON COLUMN product_normalizations.field_group IS '정제 필드 묶음; TERMS_ALL 등 스키마에서 정의';

COMMENT ON COLUMN product_normalizations.normalization_id IS '정제 실행; 새 정제 버전도 별도 연결 행으로 보존';

COMMENT ON COLUMN product_normalizations.is_current IS '현재 사용; 필드 묶음별 현재 승인 연결 하나';

COMMENT ON COLUMN product_normalizations.linked_at IS '연결 시각; 현재 원문·맥락 일치 확인 후 기록';

CREATE TABLE rag_documents (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    product_version_id BIGINT NOT NULL,
    document_key TEXT NOT NULL,
    source_kind VARCHAR(24) NOT NULL,
    source_locator TEXT NOT NULL,
    source_version TEXT,
    content_hash CHAR(64) NOT NULL,
    content_text TEXT NOT NULL,
    effective_on DATE,
    verification_status VARCHAR(16) DEFAULT 'UNVERIFIED' NOT NULL,
    index_status VARCHAR(16) DEFAULT 'PENDING' NOT NULL,
    acquired_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_rag_documents PRIMARY KEY (id),
    CONSTRAINT uq_rag_documents_1 UNIQUE (product_version_id, document_key, content_hash),
    CONSTRAINT uq_rag_documents_2 UNIQUE (id, product_version_id),
    CONSTRAINT ck_rag_documents_1 CHECK (source_kind IN ('FINLIFE', 'FSS_PENSION', 'BANK_OFFICIAL')),
    CONSTRAINT ck_rag_documents_2 CHECK (verification_status IN ('UNVERIFIED', 'VERIFIED', 'REJECTED')),
    CONSTRAINT ck_rag_documents_3 CHECK (index_status IN ('PENDING', 'READY', 'FAILED', 'ARCHIVED')),
    CONSTRAINT ck_rag_documents_4 CHECK (content_hash ~ '^[0-9a-f]{64}$')
);

COMMENT ON TABLE rag_documents IS '공시 원문 및 실제 확보한 공식 설명서의 불변 버전';

COMMENT ON COLUMN rag_documents.id IS '근거 문서 ID; 검색·인용의 출처';

COMMENT ON COLUMN rag_documents.product_version_id IS '상품 버전; 다른 상품·오래된 조건 혼합 방지';

COMMENT ON COLUMN rag_documents.document_key IS '문서 키; 출처 내 문서·필드 집합 식별';

COMMENT ON COLUMN rag_documents.source_kind IS '출처 종류; FINLIFE / FSS_PENSION / BANK_OFFICIAL';

COMMENT ON COLUMN rag_documents.source_locator IS '출처 위치; 공식 URL 또는 API·필드 경로; 인증키 제외';

COMMENT ON COLUMN rag_documents.source_version IS '원천 문서 버전; 외부 개정일·버전 표기';

COMMENT ON COLUMN rag_documents.content_hash IS '내용 해시; 문서 내용 변경 추적';

COMMENT ON COLUMN rag_documents.content_text IS '원문 텍스트; AI 요약으로 원문을 대체하지 않음';

COMMENT ON COLUMN rag_documents.effective_on IS '적용 기준일; 출처가 명시한 경우; 수집일과 구분';

COMMENT ON COLUMN rag_documents.verification_status IS '출처 확인; UNVERIFIED / VERIFIED / REJECTED';

COMMENT ON COLUMN rag_documents.index_status IS '검색 준비 상태; PENDING / READY / FAILED / ARCHIVED';

COMMENT ON COLUMN rag_documents.acquired_at IS '확보 시각; 수집 또는 확인 시각';

CREATE TABLE rag_chunks (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    document_id BIGINT NOT NULL,
    product_version_id BIGINT NOT NULL,
    chunk_no INTEGER NOT NULL,
    chunker_version TEXT NOT NULL,
    chunk_text TEXT NOT NULL,
    content_hash CHAR(64) NOT NULL,
    start_offset INTEGER,
    end_offset INTEGER,
    embedding_model TEXT,
    external_index_key TEXT,
    CONSTRAINT pk_rag_chunks PRIMARY KEY (id),
    CONSTRAINT uq_rag_chunks_1 UNIQUE (document_id, chunker_version, chunk_no),
    CONSTRAINT uq_rag_chunks_2 UNIQUE (id, product_version_id),
    CONSTRAINT ck_rag_chunks_1 CHECK (chunk_no > 0),
    CONSTRAINT ck_rag_chunks_2 CHECK (length(chunk_text) > 0),
    CONSTRAINT ck_rag_chunks_3 CHECK ((start_offset IS NULL AND end_offset IS NULL) OR (start_offset IS NOT NULL AND end_offset IS NOT NULL AND start_offset >= 0 AND end_offset > start_offset)),
    CONSTRAINT ck_rag_chunks_4 CHECK (content_hash ~ '^[0-9a-f]{64}$')
);

COMMENT ON TABLE rag_chunks IS '검색 가능한 원문 구간과 외부 인덱스 참조';

COMMENT ON COLUMN rag_chunks.id IS '근거 구간 ID; 생성문 근거 ID로 사용';

COMMENT ON COLUMN rag_chunks.document_id IS '문서; rag_documents와 버전 복합 참조';

COMMENT ON COLUMN rag_chunks.product_version_id IS '상품 버전; 문서의 상품 버전과 일치';

COMMENT ON COLUMN rag_chunks.chunk_no IS '구간 순서; 문서 내 순서';

COMMENT ON COLUMN rag_chunks.chunker_version IS '분할 기준 버전; 분할 기준 변경 시 별도 구간';

COMMENT ON COLUMN rag_chunks.chunk_text IS '원문 구절; 상한·예외를 문맥과 함께 보존';

COMMENT ON COLUMN rag_chunks.content_hash IS '구간 해시; 원문 재사용 판단';

COMMENT ON COLUMN rag_chunks.start_offset IS '시작 위치; 문서 문자 위치; 단위는 스키마에서 고정';

COMMENT ON COLUMN rag_chunks.end_offset IS '종료 위치; 끝 위치는 미포함';

COMMENT ON COLUMN rag_chunks.embedding_model IS '임베딩 모델; 의미 검색을 쓰는 경우만';

COMMENT ON COLUMN rag_chunks.external_index_key IS '외부 인덱스 키; 벡터 DB는 미정; 단순 DB 검색이면 NULL';

CREATE TABLE users (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    email TEXT,
    nickname VARCHAR(80) NOT NULL,
    role VARCHAR(16) DEFAULT 'USER' NOT NULL,
    status VARCHAR(16) DEFAULT 'ACTIVE' NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_users PRIMARY KEY (id),
    CONSTRAINT ck_users_1 CHECK (email IS NULL OR (email = btrim(email) AND length(email) > 0)),
    CONSTRAINT ck_users_2 CHECK (role IN ('USER', 'ADMIN')),
    CONSTRAINT ck_users_3 CHECK (status IN ('ACTIVE', 'BLOCKED'))
);

COMMENT ON TABLE users IS '서비스 내부 회원과 상담 소유자; 외부 로그인 계정과 분리';

COMMENT ON COLUMN users.id IS '회원 ID; 브라우저 ID만으로 소유권 인정 금지';

COMMENT ON COLUMN users.email IS '연락용 이메일; 선택 정보; 로그인 식별자 아님; 중복 허용';

COMMENT ON COLUMN users.nickname IS '닉네임; 표시명; 동명이인 허용';

COMMENT ON COLUMN users.role IS '역할; USER / ADMIN';

COMMENT ON COLUMN users.status IS '회원 상태; ACTIVE / BLOCKED';

COMMENT ON COLUMN users.created_at IS '생성 시각; 가입 시각';

COMMENT ON COLUMN users.updated_at IS '수정 시각; UPDATE 시 서버가 갱신; 기본값만으로 자동 변경되지 않음';

CREATE TABLE oauth_providers (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    provider_key TEXT NOT NULL,
    display_name VARCHAR(80) NOT NULL,
    protocol VARCHAR(16) NOT NULL,
    issuer TEXT,
    enabled BOOLEAN DEFAULT true NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_oauth_providers PRIMARY KEY (id),
    CONSTRAINT uq_oauth_providers_1 UNIQUE (provider_key),
    CONSTRAINT uq_oauth_providers_2 UNIQUE (issuer),
    CONSTRAINT ck_oauth_providers_1 CHECK (provider_key ~ '^[a-z][a-z0-9_]*$'),
    CONSTRAINT ck_oauth_providers_2 CHECK (length(btrim(display_name)) > 0),
    CONSTRAINT ck_oauth_providers_3 CHECK (protocol IN ('OIDC', 'OAUTH2')),
    CONSTRAINT ck_oauth_providers_4 CHECK ((protocol = 'OIDC' AND issuer IS NOT NULL AND length(issuer) > 0) OR (protocol = 'OAUTH2' AND issuer IS NULL))
);

COMMENT ON TABLE oauth_providers IS '검토된 로그인 제공자와 계정 식별 네임스페이스; 공통 설정';

COMMENT ON COLUMN oauth_providers.id IS '제공자 ID; 외부 계정 식별 범위';

COMMENT ON COLUMN oauth_providers.provider_key IS '제공자 설정 키; 배포 설정과 연결하는 불변 키; 임의 사용자 입력 금지';

COMMENT ON COLUMN oauth_providers.display_name IS '제공자 표시명; 로그인 버튼 표시용';

COMMENT ON COLUMN oauth_providers.protocol IS '프로토콜; OIDC / OAUTH2';

COMMENT ON COLUMN oauth_providers.issuer IS 'OIDC 발급자; OIDC의 검증된 iss와 정확히 일치; OAuth2 전용은 NULL';

COMMENT ON COLUMN oauth_providers.enabled IS '사용 가능; 비활성화 시 신규 로그인·연결 차단; 계정 이력 유지';

COMMENT ON COLUMN oauth_providers.created_at IS '생성 시각; 설정 등록';

COMMENT ON COLUMN oauth_providers.updated_at IS '수정 시각; 서버에서 갱신';

CREATE TABLE oauth_accounts (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    user_id BIGINT NOT NULL,
    provider_id BIGINT NOT NULL,
    subject TEXT NOT NULL,
    provider_email TEXT,
    email_verified BOOLEAN,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    last_login_at TIMESTAMPTZ,
    CONSTRAINT pk_oauth_accounts PRIMARY KEY (id),
    CONSTRAINT uq_oauth_accounts_1 UNIQUE (provider_id, subject),
    CONSTRAINT uq_oauth_accounts_2 UNIQUE (user_id, provider_id),
    CONSTRAINT ck_oauth_accounts_1 CHECK (length(subject) > 0),
    CONSTRAINT ck_oauth_accounts_2 CHECK (provider_email IS NULL OR length(btrim(provider_email)) > 0),
    CONSTRAINT ck_oauth_accounts_3 CHECK (email_verified IS NULL OR provider_email IS NOT NULL),
    CONSTRAINT ck_oauth_accounts_4 CHECK (last_login_at IS NULL OR last_login_at >= created_at)
);

COMMENT ON TABLE oauth_accounts IS '검증된 외부 계정을 서비스 회원에 연결';

COMMENT ON COLUMN oauth_accounts.id IS '외부 계정 ID; 내부 연결 식별자';

COMMENT ON COLUMN oauth_accounts.user_id IS '회원; 회원 삭제 시 외부 계정 연결 삭제';

COMMENT ON COLUMN oauth_accounts.provider_id IS '제공자; 공통 제공자 삭제 제한';

COMMENT ON COLUMN oauth_accounts.subject IS '제공자 회원 ID; OIDC sub 또는 공식 사용자 정보 API의 고유 ID; 원문 대소문자 보존';

COMMENT ON COLUMN oauth_accounts.provider_email IS '제공자 이메일; 선택 프로필; 중복 허용; 로그인 식별자 아님';

COMMENT ON COLUMN oauth_accounts.email_verified IS '이메일 확인 여부; 제공자가 확인한 경우만 저장; 미제공은 NULL';

COMMENT ON COLUMN oauth_accounts.created_at IS '연결 시각; 현재 로그인 사용자가 연결 권한을 확인한 시각';

COMMENT ON COLUMN oauth_accounts.updated_at IS '수정 시각; 프로필 갱신 시 서버가 변경';

COMMENT ON COLUMN oauth_accounts.last_login_at IS '마지막 로그인; 실제 인증 성공 후 기록';

CREATE TABLE consultations (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    user_id BIGINT NOT NULL,
    title VARCHAR(200),
    product_type VARCHAR(24),
    status VARCHAR(16) DEFAULT 'ACTIVE' NOT NULL,
    current_condition_id BIGINT,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_consultations PRIMARY KEY (id),
    CONSTRAINT uq_consultations_1 UNIQUE (id, user_id),
    CONSTRAINT ck_consultations_1 CHECK (status IN ('ACTIVE', 'CLOSED')),
    CONSTRAINT ck_consultations_2 CHECK (product_type IN ('DEPOSIT', 'SAVING', 'MORTGAGE', 'JEONSE', 'CREDIT', 'BUSINESS_LOAN', 'PENSION'))
);

COMMENT ON TABLE consultations IS '한 사용자의 목적별 대화와 현재 적용 조건의 기준';

COMMENT ON COLUMN consultations.id IS '상담 ID; 외부 노출 ID 방식은 API 설계에서 결정';

COMMENT ON COLUMN consultations.user_id IS '소유 회원; 회원 삭제 시 상담 이하 삭제';

COMMENT ON COLUMN consultations.title IS '제목; 기본 제목은 서버에서 생성 가능';

COMMENT ON COLUMN consultations.product_type IS '상품군; 초기 목적 미확정이면 NULL';

COMMENT ON COLUMN consultations.status IS '상담 상태; ACTIVE / CLOSED';

COMMENT ON COLUMN consultations.current_condition_id IS '현재 조건 버전; 같은 상담 조건만 가리키는 복합 FK; 초기 NULL';

COMMENT ON COLUMN consultations.created_at IS '생성 시각; 상담 시작';

COMMENT ON COLUMN consultations.updated_at IS '수정 시각; 서버에서 갱신';

CREATE TABLE consultation_messages (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    consultation_id BIGINT NOT NULL,
    sequence_no INTEGER NOT NULL,
    speaker VARCHAR(16) NOT NULL,
    content TEXT NOT NULL,
    message_type VARCHAR(24) DEFAULT 'TEXT' NOT NULL,
    client_message_key TEXT,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_consultation_messages PRIMARY KEY (id),
    CONSTRAINT uq_consultation_messages_1 UNIQUE (consultation_id, sequence_no),
    CONSTRAINT uq_consultation_messages_2 UNIQUE (id, consultation_id),
    CONSTRAINT ck_consultation_messages_1 CHECK (sequence_no > 0),
    CONSTRAINT ck_consultation_messages_2 CHECK (speaker IN ('USER', 'ASSISTANT', 'SYSTEM')),
    CONSTRAINT ck_consultation_messages_3 CHECK (message_type IN ('TEXT', 'QUESTION', 'RECOMMENDATION', 'NOTICE'))
);

COMMENT ON TABLE consultation_messages IS '질문·답변을 복원하는 대화 원문과 순서';

COMMENT ON COLUMN consultation_messages.id IS '메시지 ID; 내부 식별자';

COMMENT ON COLUMN consultation_messages.consultation_id IS '상담; 소유 상담 삭제 시 삭제';

COMMENT ON COLUMN consultation_messages.sequence_no IS '상담 내 순서; 동시 요청은 서버에서 순서 확정';

COMMENT ON COLUMN consultation_messages.speaker IS '발화자; USER / ASSISTANT / SYSTEM';

COMMENT ON COLUMN consultation_messages.content IS '내용; 개인 입력 포함; 접근 제어·삭제 대상';

COMMENT ON COLUMN consultation_messages.message_type IS '메시지 종류; TEXT / QUESTION / RECOMMENDATION / NOTICE';

COMMENT ON COLUMN consultation_messages.client_message_key IS '중복 요청 키; 사용자 재전송의 중복 저장 방지';

COMMENT ON COLUMN consultation_messages.created_at IS '생성 시각; 접수 시각';

CREATE TABLE condition_versions (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    consultation_id BIGINT NOT NULL,
    version_no INTEGER NOT NULL,
    schema_version TEXT NOT NULL,
    product_type VARCHAR(24),
    goal_text TEXT,
    monthly_amount_won NUMERIC(20,0),
    lump_sum_won NUMERIC(20,0),
    loan_amount_won NUMERIC(20,0),
    term_months SMALLINT,
    needed_on DATE,
    sort_key VARCHAR(40),
    extra_conditions JSONB DEFAULT '{}'::jsonb NOT NULL,
    benefit_preferences JSONB DEFAULT '[]'::jsonb NOT NULL,
    change_json JSONB DEFAULT '{}'::jsonb NOT NULL,
    source_message_id BIGINT,
    application_method VARCHAR(24) NOT NULL,
    confirmed_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_condition_versions PRIMARY KEY (id),
    CONSTRAINT uq_condition_versions_1 UNIQUE (consultation_id, version_no),
    CONSTRAINT uq_condition_versions_2 UNIQUE (id, consultation_id),
    CONSTRAINT ck_condition_versions_1 CHECK (jsonb_typeof(benefit_preferences) = 'array'),
    CONSTRAINT ck_condition_versions_2 CHECK (version_no > 0),
    CONSTRAINT ck_condition_versions_3 CHECK (jsonb_typeof(extra_conditions) = 'object'),
    CONSTRAINT ck_condition_versions_4 CHECK (jsonb_typeof(change_json) = 'object'),
    CONSTRAINT ck_condition_versions_5 CHECK (application_method IN ('EXPLICIT_REQUEST', 'CONFIRMED', 'INITIAL')),
    CONSTRAINT ck_condition_versions_6 CHECK (monthly_amount_won IS NULL OR monthly_amount_won > 0),
    CONSTRAINT ck_condition_versions_7 CHECK (lump_sum_won IS NULL OR lump_sum_won > 0),
    CONSTRAINT ck_condition_versions_8 CHECK (loan_amount_won IS NULL OR loan_amount_won > 0),
    CONSTRAINT ck_condition_versions_9 CHECK (term_months IS NULL OR term_months > 0),
    CONSTRAINT ck_condition_versions_10 CHECK (product_type IN ('DEPOSIT', 'SAVING', 'MORTGAGE', 'JEONSE', 'CREDIT', 'BUSINESS_LOAN', 'PENSION'))
);

COMMENT ON TABLE condition_versions IS '현재 조건과 과거 입력을 분리하는 불변 조건 버전';

COMMENT ON COLUMN condition_versions.id IS '조건 버전 ID; AI 제안과 분리';

COMMENT ON COLUMN condition_versions.consultation_id IS '상담; 이 상담의 확정 조건';

COMMENT ON COLUMN condition_versions.version_no IS '조건 버전 번호; 상담별 증가; 현재 포인터와 함께 갱신';

COMMENT ON COLUMN condition_versions.schema_version IS '조건 스키마; 상품군별 JSON 스키마 버전';

COMMENT ON COLUMN condition_versions.product_type IS '상품군; 초기 미확정은 NULL';

COMMENT ON COLUMN condition_versions.goal_text IS '목표 설명; 이사 비용 등 사용자 목적';

COMMENT ON COLUMN condition_versions.monthly_amount_won IS '월 납입액(원); 적금 납입 여력; 상환 여력과 구분';

COMMENT ON COLUMN condition_versions.lump_sum_won IS '목돈(원); 예금 비교 금액';

COMMENT ON COLUMN condition_versions.loan_amount_won IS '희망 대출액(원); 대출 상품군에서 사용';

COMMENT ON COLUMN condition_versions.term_months IS '기간(개월); 가입/상환 기간; 연금 관측기간과 구분';

COMMENT ON COLUMN condition_versions.needed_on IS '자금 필요일; 사용자가 확인한 목표일';

COMMENT ON COLUMN condition_versions.sort_key IS '정렬 기준; 상품군별 허용 기준은 서버 스키마로 검증';

COMMENT ON COLUMN condition_versions.extra_conditions IS '추가 조건; 우대 의향·상환 방식·CB/점수 등; 위 공통 컬럼과 중복 금지';

COMMENT ON COLUMN condition_versions.benefit_preferences IS '우대 제외 선택; 범위가 확인된 condition-preference-v1 선택; 과거 버전 유지';

COMMENT ON COLUMN condition_versions.change_json IS '변경 내용; 추가·변경·해제와 이전 값';

COMMENT ON COLUMN condition_versions.source_message_id IS '근거 메시지; 같은 상담 메시지; 첫 기본 상태는 NULL';

COMMENT ON COLUMN condition_versions.application_method IS '반영 경로; EXPLICIT_REQUEST / CONFIRMED / INITIAL';

COMMENT ON COLUMN condition_versions.confirmed_at IS '확정 시각; 반영 시각; 사용자 검증이 필요한 모호함은 별도 처리';

CREATE TABLE condition_bank_rules (
    condition_version_id BIGINT NOT NULL,
    institution_id BIGINT NOT NULL,
    rule_type VARCHAR(12) NOT NULL,
    CONSTRAINT pk_condition_bank_rules PRIMARY KEY (condition_version_id, institution_id),
    CONSTRAINT ck_condition_bank_rules_1 CHECK (rule_type IN ('EXCLUDE', 'PREFER', 'REQUIRE'))
);

COMMENT ON TABLE condition_bank_rules IS '은행 제외·선호·필수 조건을 금융회사 FK로 연결';

COMMENT ON COLUMN condition_bank_rules.condition_version_id IS '조건 버전; 버전마다 독립된 은행 규칙';

COMMENT ON COLUMN condition_bank_rules.institution_id IS '금융회사; 같은 은행에 상충하는 규칙 하나만';

COMMENT ON COLUMN condition_bank_rules.rule_type IS '규칙; EXCLUDE / PREFER / REQUIRE';

CREATE TABLE condition_proposals (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    consultation_id BIGINT NOT NULL,
    base_condition_id BIGINT,
    request_message_id BIGINT NOT NULL,
    schema_version TEXT NOT NULL,
    proposed_patch JSONB NOT NULL,
    status VARCHAR(16) DEFAULT 'PENDING' NOT NULL,
    applied_condition_id BIGINT,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMPTZ,
    CONSTRAINT pk_condition_proposals PRIMARY KEY (id),
    CONSTRAINT uq_condition_proposals_1 UNIQUE (id, consultation_id),
    CONSTRAINT ck_condition_proposals_1 CHECK (jsonb_typeof(proposed_patch) = 'object'),
    CONSTRAINT ck_condition_proposals_2 CHECK (status IN ('PENDING', 'APPLIED', 'REJECTED', 'SUPERSEDED')),
    CONSTRAINT ck_condition_proposals_3 CHECK ((status = 'APPLIED') = (applied_condition_id IS NOT NULL)),
    CONSTRAINT ck_condition_proposals_4 CHECK (expires_at IS NULL OR expires_at > created_at)
);

COMMENT ON TABLE condition_proposals IS 'AI의 조건 변경 제안; 현재 조건을 덮어쓰지 않음';

COMMENT ON COLUMN condition_proposals.id IS '제안 ID; 질문·확인 대상';

COMMENT ON COLUMN condition_proposals.consultation_id IS '상담; 소유권 기준';

COMMENT ON COLUMN condition_proposals.base_condition_id IS '기준 조건; 같은 상담; 첫 요청은 NULL 가능';

COMMENT ON COLUMN condition_proposals.request_message_id IS '요청 메시지; 같은 상담의 사용자 입력';

COMMENT ON COLUMN condition_proposals.schema_version IS '제안 스키마; 허용 변경 연산 스키마';

COMMENT ON COLUMN condition_proposals.proposed_patch IS '변경 제안; 추가·변경·해제; 서버가 적용 가능한 연산만';

COMMENT ON COLUMN condition_proposals.status IS '상태; PENDING / APPLIED / REJECTED / SUPERSEDED';

COMMENT ON COLUMN condition_proposals.applied_condition_id IS '적용된 조건; 반영된 새 버전; 같은 상담만';

COMMENT ON COLUMN condition_proposals.created_at IS '생성 시각; 생성';

COMMENT ON COLUMN condition_proposals.expires_at IS '만료 시각; 시간 경과만으로 자동 상태 변경되지는 않음';

CREATE TABLE clarification_questions (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    consultation_id BIGINT NOT NULL,
    proposal_id BIGINT NOT NULL,
    question_message_id BIGINT NOT NULL,
    target_fields JSONB DEFAULT '[]'::jsonb NOT NULL,
    choices_json JSONB DEFAULT '[]'::jsonb NOT NULL,
    status VARCHAR(16) DEFAULT 'PENDING' NOT NULL,
    answer_message_id BIGINT,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    answered_at TIMESTAMPTZ,
    CONSTRAINT pk_clarification_questions PRIMARY KEY (id),
    CONSTRAINT uq_clarification_questions_1 UNIQUE (question_message_id),
    CONSTRAINT ck_clarification_questions_1 CHECK (status IN ('PENDING', 'ANSWERED', 'CANCELLED')),
    CONSTRAINT ck_clarification_questions_2 CHECK (jsonb_typeof(target_fields) = 'array'),
    CONSTRAINT ck_clarification_questions_3 CHECK (jsonb_typeof(choices_json) = 'array'),
    CONSTRAINT ck_clarification_questions_4 CHECK ((status = 'ANSWERED') = (answer_message_id IS NOT NULL AND answered_at IS NOT NULL)),
    CONSTRAINT ck_clarification_questions_5 CHECK (status = 'ANSWERED' OR (answer_message_id IS NULL AND answered_at IS NULL))
);

COMMENT ON TABLE clarification_questions IS '질문·선택지와 사용자 답변을 같은 상담에서 연결';

COMMENT ON COLUMN clarification_questions.id IS '질문 ID; 화면에서 답변 시 돌려줄 질문 식별자';

COMMENT ON COLUMN clarification_questions.consultation_id IS '상담; 소유 상담';

COMMENT ON COLUMN clarification_questions.proposal_id IS '조건 제안; 질문이 확인하려는 제안';

COMMENT ON COLUMN clarification_questions.question_message_id IS '질문 메시지; ASSISTANT 메시지';

COMMENT ON COLUMN clarification_questions.target_fields IS '대상 항목; 조건 스키마 필드 경로 목록';

COMMENT ON COLUMN clarification_questions.choices_json IS '선택지; value·label 구조; 자유 입력도 허용';

COMMENT ON COLUMN clarification_questions.status IS '상태; PENDING / ANSWERED / CANCELLED';

COMMENT ON COLUMN clarification_questions.answer_message_id IS '답변 메시지; 같은 상담의 USER 메시지';

COMMENT ON COLUMN clarification_questions.created_at IS '생성 시각; 질문 생성';

COMMENT ON COLUMN clarification_questions.answered_at IS '답변 시각; 답변 후 기록';

CREATE TABLE recommendations (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    consultation_id BIGINT NOT NULL,
    condition_version_id BIGINT NOT NULL,
    previous_recommendation_id BIGINT,
    status VARCHAR(24) DEFAULT 'RUNNING' NOT NULL,
    input_snapshot JSONB NOT NULL,
    algorithm_version TEXT NOT NULL,
    interpretation_model TEXT,
    explanation_model TEXT,
    prompt_version TEXT NOT NULL,
    explanation_mode VARCHAR(20) DEFAULT 'RAG' NOT NULL,
    explanation_status VARCHAR(24) DEFAULT 'NOT_CHECKED' NOT NULL,
    final_message TEXT,
    candidate_count INTEGER DEFAULT 0 NOT NULL,
    ai_usage_json JSONB DEFAULT '{}'::jsonb NOT NULL,
    check_report JSONB DEFAULT '{}'::jsonb NOT NULL,
    error_code TEXT,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    completed_at TIMESTAMPTZ,
    CONSTRAINT pk_recommendations PRIMARY KEY (id),
    CONSTRAINT uq_recommendations_1 UNIQUE (id, consultation_id),
    CONSTRAINT ck_recommendations_1 CHECK (status IN ('RUNNING', 'COMPLETED', 'NO_MATCH', 'FAILED')),
    CONSTRAINT ck_recommendations_2 CHECK (explanation_mode IN ('RAG', 'TEMPLATE')),
    CONSTRAINT ck_recommendations_3 CHECK (explanation_status IN ('NOT_CHECKED', 'CHECKS_PASSED', 'NEEDS_REVIEW', 'FALLBACK')),
    CONSTRAINT ck_recommendations_4 CHECK (candidate_count >= 0),
    CONSTRAINT ck_recommendations_5 CHECK (status <> 'NO_MATCH' OR candidate_count = 0),
    CONSTRAINT ck_recommendations_6 CHECK (status <> 'COMPLETED' OR candidate_count > 0),
    CONSTRAINT ck_recommendations_7 CHECK (status = 'RUNNING' OR completed_at IS NOT NULL),
    CONSTRAINT ck_recommendations_8 CHECK (jsonb_typeof(input_snapshot) = 'object'),
    CONSTRAINT ck_recommendations_9 CHECK (jsonb_typeof(ai_usage_json) = 'object'),
    CONSTRAINT ck_recommendations_10 CHECK (jsonb_typeof(check_report) = 'object'),
    CONSTRAINT ck_recommendations_11 CHECK (previous_recommendation_id IS NULL OR previous_recommendation_id <> id)
);

COMMENT ON TABLE recommendations IS '0건·실패까지 기록하는 조건 기반 비교 실행';

COMMENT ON COLUMN recommendations.id IS '추천 실행 ID; 이력 상세 식별자';

COMMENT ON COLUMN recommendations.consultation_id IS '상담; 소유 상담';

COMMENT ON COLUMN recommendations.condition_version_id IS '사용 조건; 같은 상담의 불변 조건 버전';

COMMENT ON COLUMN recommendations.previous_recommendation_id IS '직전 추천; 같은 상담의 비교 기준 실행';

COMMENT ON COLUMN recommendations.status IS '실행 상태; RUNNING / COMPLETED / NO_MATCH / FAILED';

COMMENT ON COLUMN recommendations.input_snapshot IS '입력 스냅샷; 실제 사용 조건·프로필을 포함; 회원 삭제 대상';

COMMENT ON COLUMN recommendations.algorithm_version IS '계산·추천 규칙 버전; 필터·정렬·계산의 재현 근거';

COMMENT ON COLUMN recommendations.interpretation_model IS '해석 모델; 해석 호출 생략 시 NULL';

COMMENT ON COLUMN recommendations.explanation_model IS '설명 모델; 정형 설명만 사용 시 NULL';

COMMENT ON COLUMN recommendations.prompt_version IS '프롬프트 버전; 생성·검토 지침 버전';

COMMENT ON COLUMN recommendations.explanation_mode IS '설명 방식; RAG / TEMPLATE';

COMMENT ON COLUMN recommendations.explanation_status IS '설명 검사 상태; NOT_CHECKED / CHECKS_PASSED / NEEDS_REVIEW / FALLBACK';

COMMENT ON COLUMN recommendations.final_message IS '최종 안내; 추천 요약 또는 0건 안내; 자유문장 완전 검증 보장 아님';

COMMENT ON COLUMN recommendations.candidate_count IS '후보 수; 필터 통과 수; 실제 표시 수와 구분';

COMMENT ON COLUMN recommendations.ai_usage_json IS 'AI 사용량; 해석·설명·검토별 실제 usage·비용; 비밀키/전체 추론 금지';

COMMENT ON COLUMN recommendations.check_report IS '검사 내역; 수치·근거 연결 검사와 모델/사람 검토를 구분';

COMMENT ON COLUMN recommendations.error_code IS '실패 코드; 검색 0건과 실행 실패 구분';

COMMENT ON COLUMN recommendations.created_at IS '실행 시각; 추천 시작';

COMMENT ON COLUMN recommendations.completed_at IS '종료 시각; 완료·0건·실패 시';

CREATE TABLE recommendation_sources (
    recommendation_id BIGINT NOT NULL,
    scope_id BIGINT NOT NULL,
    run_id BIGINT NOT NULL,
    CONSTRAINT pk_recommendation_sources PRIMARY KEY (recommendation_id, scope_id),
    CONSTRAINT uq_recommendation_sources_1 UNIQUE (recommendation_id, run_id)
);

COMMENT ON TABLE recommendation_sources IS '여러 수집 범위·0건 추천에도 당시 검색 대상 수집본 보존';

COMMENT ON COLUMN recommendation_sources.recommendation_id IS '추천 실행; 회원 추천과 함께 삭제';

COMMENT ON COLUMN recommendation_sources.scope_id IS '수집 범위; 검색에 사용한 범위';

COMMENT ON COLUMN recommendation_sources.run_id IS '수집 실행; 같은 범위의 승인된 공개 수집본';

CREATE TABLE recommendation_items (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    recommendation_id BIGINT NOT NULL,
    collection_run_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    product_version_id BIGINT NOT NULL,
    option_id BIGINT NOT NULL,
    normalization_id BIGINT,
    rank_no INTEGER NOT NULL,
    product_snapshot JSONB NOT NULL,
    calculation_json JSONB NOT NULL,
    assumptions_json JSONB NOT NULL,
    rule_evidence_json JSONB NOT NULL,
    candidate_group VARCHAR(24) NOT NULL,
    presentation_version TEXT NOT NULL,
    presentation_snapshot JSONB NOT NULL,
    reason_text TEXT,
    CONSTRAINT pk_recommendation_items PRIMARY KEY (id),
    CONSTRAINT uq_recommendation_items_1 UNIQUE (recommendation_id, rank_no),
    CONSTRAINT uq_recommendation_items_2 UNIQUE (recommendation_id, option_id),
    CONSTRAINT uq_recommendation_items_3 UNIQUE (id, recommendation_id, product_version_id),
    CONSTRAINT uq_recommendation_items_4 UNIQUE (id, recommendation_id),
    CONSTRAINT ck_recommendation_items_1 CHECK (rank_no > 0),
    CONSTRAINT ck_recommendation_items_2 CHECK (jsonb_typeof(product_snapshot) = 'object'),
    CONSTRAINT ck_recommendation_items_3 CHECK (jsonb_typeof(calculation_json) = 'object'),
    CONSTRAINT ck_recommendation_items_4 CHECK (jsonb_typeof(assumptions_json) = 'object'),
    CONSTRAINT ck_recommendation_items_5 CHECK (jsonb_typeof(rule_evidence_json) = 'object'),
    CONSTRAINT ck_recommendation_items_6 CHECK (candidate_group IN ('CURRENT_MATCH', 'NEEDS_CONFIRMATION')),
    CONSTRAINT ck_recommendation_items_7 CHECK (jsonb_typeof(presentation_snapshot) = 'object'),
    CONSTRAINT ck_recommendation_items_8 CHECK (presentation_snapshot ?& ARRAY['rate_breakdown','unconfirmed_conditions','follow_up_prompts']),
    CONSTRAINT ck_recommendation_items_9 CHECK (jsonb_typeof(presentation_snapshot->'rate_breakdown') = 'object'),
    CONSTRAINT ck_recommendation_items_10 CHECK (jsonb_typeof(presentation_snapshot->'unconfirmed_conditions') = 'array'),
    CONSTRAINT ck_recommendation_items_11 CHECK (jsonb_typeof(presentation_snapshot->'follow_up_prompts') = 'array')
);

COMMENT ON TABLE recommendation_items IS '표시 후보와 당시 금리·조건·계산·추천 이유';

COMMENT ON COLUMN recommendation_items.id IS '후보 ID; 상품 선택·상세 연결 기준';

COMMENT ON COLUMN recommendation_items.recommendation_id IS '추천 실행; 추천 삭제 시 함께 삭제';

COMMENT ON COLUMN recommendation_items.collection_run_id IS '사용 수집 실행; 이 추천에 기록된 수집본';

COMMENT ON COLUMN recommendation_items.product_id IS '상품; 해당 수집본에서 관측한 상품';

COMMENT ON COLUMN recommendation_items.product_version_id IS '상품 버전; 당시 원문·조건 버전';

COMMENT ON COLUMN recommendation_items.option_id IS '옵션; 같은 상품 버전의 옵션만 허용';

COMMENT ON COLUMN recommendation_items.normalization_id IS '사용 정제 결과; 같은 상품 버전에 연결된 정제 결과';

COMMENT ON COLUMN recommendation_items.rank_no IS '순위; 추천 실행 안에서 유일';

COMMENT ON COLUMN recommendation_items.product_snapshot IS '상품 스냅샷; 표시 이름·당시 금리·기간·상태 등';

COMMENT ON COLUMN recommendation_items.calculation_json IS '계산 결과; 예상 이자·상환 시나리오; 없는 값을 생성하지 않음';

COMMENT ON COLUMN recommendation_items.assumptions_json IS '계산 가정; 원금·기간·금리 출처·세금·누락 비용 등';

COMMENT ON COLUMN recommendation_items.rule_evidence_json IS '서버 비교 근거; 실제로 성립한 근거·비교 범위';

COMMENT ON COLUMN recommendation_items.candidate_group IS '후보 그룹; CURRENT_MATCH / NEEDS_CONFIRMATION';

COMMENT ON COLUMN recommendation_items.presentation_version IS '표시 명세 버전; recommendation-presentation-v1';

COMMENT ON COLUMN recommendation_items.presentation_snapshot IS '당시 표시 결과; 금리 구성·미확인 안내·선택 질문; 과거 조회의 기준';

COMMENT ON COLUMN recommendation_items.reason_text IS '최종 추천 이유; 표시한 설명; 참조 근거는 별도 표';

CREATE TABLE retrieval_evidence (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    recommendation_id BIGINT NOT NULL,
    item_id BIGINT NOT NULL,
    product_version_id BIGINT NOT NULL,
    chunk_id BIGINT NOT NULL,
    retrieval_rank INTEGER NOT NULL,
    retrieval_score NUMERIC(12,8),
    text_snapshot TEXT NOT NULL,
    retrieved_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_retrieval_evidence PRIMARY KEY (id),
    CONSTRAINT uq_retrieval_evidence_1 UNIQUE (recommendation_id, item_id, chunk_id),
    CONSTRAINT uq_retrieval_evidence_2 UNIQUE (id, recommendation_id, item_id),
    CONSTRAINT ck_retrieval_evidence_1 CHECK (retrieval_rank > 0)
);

COMMENT ON TABLE retrieval_evidence IS '모델에 실제 전달한 근거 구절과 검색 순서 보존';

COMMENT ON COLUMN retrieval_evidence.id IS '검색 근거 ID; 모델에 제공하는 근거 식별자';

COMMENT ON COLUMN retrieval_evidence.recommendation_id IS '추천 실행; 후보와 같은 실행';

COMMENT ON COLUMN retrieval_evidence.item_id IS '추천 후보; 후보별 상품 버전 제한';

COMMENT ON COLUMN retrieval_evidence.product_version_id IS '상품 버전; 후보와 문단의 버전 동일 보장';

COMMENT ON COLUMN retrieval_evidence.chunk_id IS '원문 구간; rag_chunks 참조';

COMMENT ON COLUMN retrieval_evidence.retrieval_rank IS '검색 순서; 후보별 검색 순위';

COMMENT ON COLUMN retrieval_evidence.retrieval_score IS '검색 점수; 검색기별 의미가 달라 0~1로 강제하지 않음';

COMMENT ON COLUMN retrieval_evidence.text_snapshot IS '전달한 원문; 실제로 모델에 전달한 구절; 사용자 입력 추가 금지';

COMMENT ON COLUMN retrieval_evidence.retrieved_at IS '검색 시각; 현재·과거 근거 구분';

CREATE TABLE recommendation_claims (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    recommendation_id BIGINT NOT NULL,
    item_id BIGINT NOT NULL,
    claim_no INTEGER NOT NULL,
    claim_type VARCHAR(16) NOT NULL,
    claim_text TEXT NOT NULL,
    computed_fact_key TEXT,
    rule_check_status VARCHAR(16) DEFAULT 'NOT_CHECKED' NOT NULL,
    model_review_status VARCHAR(20) DEFAULT 'NOT_REVIEWED' NOT NULL,
    human_review_status VARCHAR(20) DEFAULT 'NOT_REVIEWED' NOT NULL,
    review_report JSONB DEFAULT '{}'::jsonb NOT NULL,
    CONSTRAINT pk_recommendation_claims PRIMARY KEY (id),
    CONSTRAINT uq_recommendation_claims_1 UNIQUE (item_id, claim_no),
    CONSTRAINT uq_recommendation_claims_2 UNIQUE (id, recommendation_id, item_id),
    CONSTRAINT ck_recommendation_claims_1 CHECK (claim_no > 0),
    CONSTRAINT ck_recommendation_claims_2 CHECK (claim_type IN ('DOCUMENT', 'COMPUTED')),
    CONSTRAINT ck_recommendation_claims_3 CHECK (rule_check_status IN ('NOT_CHECKED', 'PASSED', 'FAILED')),
    CONSTRAINT ck_recommendation_claims_4 CHECK (model_review_status IN ('NOT_REVIEWED', 'SUPPORTED', 'CONTRADICTED', 'INSUFFICIENT')),
    CONSTRAINT ck_recommendation_claims_5 CHECK (human_review_status IN ('NOT_REVIEWED', 'APPROVED', 'REJECTED')),
    CONSTRAINT ck_recommendation_claims_6 CHECK ((claim_type = 'COMPUTED') = (computed_fact_key IS NOT NULL)),
    CONSTRAINT ck_recommendation_claims_7 CHECK (jsonb_typeof(review_report) = 'object')
);

COMMENT ON TABLE recommendation_claims IS '설명 문장별 근거·수치·검사 결과를 구분';

COMMENT ON COLUMN recommendation_claims.id IS '주장 ID; 문장 또는 독립 주장 단위';

COMMENT ON COLUMN recommendation_claims.recommendation_id IS '추천 실행; 같은 후보·근거로 연결';

COMMENT ON COLUMN recommendation_claims.item_id IS '추천 후보; 해당 후보의 주장';

COMMENT ON COLUMN recommendation_claims.claim_no IS '주장 순서; 후보 내 순서';

COMMENT ON COLUMN recommendation_claims.claim_type IS '주장 종류; DOCUMENT / COMPUTED';

COMMENT ON COLUMN recommendation_claims.claim_text IS '설명 내용; AI 초안 또는 실제 표시 문장';

COMMENT ON COLUMN recommendation_claims.computed_fact_key IS '계산 근거 키; 서버 근거 코드; DOCUMENT이면 NULL';

COMMENT ON COLUMN recommendation_claims.rule_check_status IS '코드 검사; NOT_CHECKED / PASSED / FAILED';

COMMENT ON COLUMN recommendation_claims.model_review_status IS '모델 검토; NOT_REVIEWED / SUPPORTED / CONTRADICTED / INSUFFICIENT';

COMMENT ON COLUMN recommendation_claims.human_review_status IS '사람 검토; NOT_REVIEWED / APPROVED / REJECTED';

COMMENT ON COLUMN recommendation_claims.review_report IS '검토 내역; 검토 주체·기준·시각·사유';

CREATE TABLE claim_evidence (
    claim_id BIGINT NOT NULL,
    evidence_id BIGINT NOT NULL,
    recommendation_id BIGINT NOT NULL,
    item_id BIGINT NOT NULL,
    CONSTRAINT pk_claim_evidence PRIMARY KEY (claim_id, evidence_id)
);

COMMENT ON TABLE claim_evidence IS '주장별 여러 근거와 같은 추천·후보 소속 강제';

COMMENT ON COLUMN claim_evidence.claim_id IS '주장; recommendation_claims 참조';

COMMENT ON COLUMN claim_evidence.evidence_id IS '검색 근거; retrieval_evidence 참조';

COMMENT ON COLUMN claim_evidence.recommendation_id IS '추천 실행; 두 부모의 실행과 동일';

COMMENT ON COLUMN claim_evidence.item_id IS '추천 후보; 두 부모의 후보와 동일';

CREATE TABLE product_conditions (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    product_version_id BIGINT NOT NULL,
    normalization_id BIGINT NOT NULL,
    condition_key TEXT NOT NULL,
    condition_role VARCHAR(20) NOT NULL,
    timing VARCHAR(20) NOT NULL,
    support_status VARCHAR(16) NOT NULL,
    source_text TEXT NOT NULL,
    source_locator TEXT NOT NULL,
    schema_version TEXT NOT NULL,
    definition_json JSONB NOT NULL,
    unresolved_reasons JSONB DEFAULT '[]'::jsonb NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_product_conditions PRIMARY KEY (id),
    CONSTRAINT uq_product_conditions_1 UNIQUE (product_version_id, normalization_id, condition_key),
    CONSTRAINT uq_product_conditions_2 UNIQUE (id, product_version_id),
    CONSTRAINT ck_product_conditions_1 CHECK (condition_role IN ('ELIGIBILITY', 'MAINTENANCE', 'BENEFIT', 'UNRESOLVED')),
    CONSTRAINT ck_product_conditions_2 CHECK (timing IN ('CURRENT', 'BEFORE_JOIN', 'AFTER_JOIN', 'MIXED', 'EXTERNAL', 'UNKNOWN')),
    CONSTRAINT ck_product_conditions_3 CHECK (support_status IN ('SUPPORTED', 'UNSUPPORTED', 'AMBIGUOUS')),
    CONSTRAINT ck_product_conditions_4 CHECK (jsonb_typeof(definition_json) = 'object'),
    CONSTRAINT ck_product_conditions_5 CHECK (jsonb_typeof(unresolved_reasons) = 'array'),
    CONSTRAINT ck_product_conditions_6 CHECK (length(btrim(source_text)) > 0),
    CONSTRAINT ck_product_conditions_7 CHECK (support_status = 'SUPPORTED' OR jsonb_array_length(unresolved_reasons) > 0)
);

COMMENT ON TABLE product_conditions IS '상품 버전·정제 실행별 불변 조건; 미지원 조건도 원문으로 보존';

COMMENT ON COLUMN product_conditions.id IS '조건 ID; 조건 판정과 검토의 참조 대상';

COMMENT ON COLUMN product_conditions.product_version_id IS '상품 버전; 원문 소속';

COMMENT ON COLUMN product_conditions.normalization_id IS '정제 실행; 해석·모델·정책 버전 추적';

COMMENT ON COLUMN product_conditions.condition_key IS '조건 키; 해당 상품 버전·정제 결과 안에서 유일';

COMMENT ON COLUMN product_conditions.condition_role IS '조건 역할; ELIGIBILITY / MAINTENANCE / BENEFIT / UNRESOLVED';

COMMENT ON COLUMN product_conditions.timing IS '조건 시점; CURRENT / BEFORE_JOIN / AFTER_JOIN / MIXED / EXTERNAL / UNKNOWN';

COMMENT ON COLUMN product_conditions.support_status IS '서버 지원; SUPPORTED / UNSUPPORTED / AMBIGUOUS';

COMMENT ON COLUMN product_conditions.source_text IS '원문; 생략하지 않은 해당 조건 원문';

COMMENT ON COLUMN product_conditions.source_locator IS '원문 위치; 공시 필드 경로 또는 공식 문서 위치';

COMMENT ON COLUMN product_conditions.schema_version IS '조건 명세 버전; condition-definition-v1';

COMMENT ON COLUMN product_conditions.definition_json IS '구조화 조건; 원자 조건·결합·혜택·상한; 미지원은 빈 객체 허용';

COMMENT ON COLUMN product_conditions.unresolved_reasons IS '미처리 사유; 미지원·모호함의 사유 코드 목록';

COMMENT ON COLUMN product_conditions.created_at IS '생성 시각; 정제 결과 확정 시점';

CREATE TABLE product_condition_reviews (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    product_condition_id BIGINT NOT NULL,
    product_version_id BIGINT NOT NULL,
    reviewer_kind VARCHAR(12) NOT NULL,
    status VARCHAR(20) NOT NULL,
    reviewer_version TEXT NOT NULL,
    interpretation_json JSONB DEFAULT '{}'::jsonb NOT NULL,
    check_report JSONB DEFAULT '{}'::jsonb NOT NULL,
    resolved_rule_version TEXT,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    completed_at TIMESTAMPTZ,
    CONSTRAINT pk_product_condition_reviews PRIMARY KEY (id),
    CONSTRAINT uq_product_condition_reviews_1 UNIQUE (id, product_condition_id, product_version_id),
    CONSTRAINT ck_product_condition_reviews_1 CHECK (reviewer_kind IN ('AI', 'RULE', 'HUMAN')),
    CONSTRAINT ck_product_condition_reviews_2 CHECK (status IN ('PENDING', 'PASSED', 'FAILED', 'NEEDS_REVIEW', 'RULE_UPDATED')),
    CONSTRAINT ck_product_condition_reviews_3 CHECK (jsonb_typeof(interpretation_json) = 'object'),
    CONSTRAINT ck_product_condition_reviews_4 CHECK (jsonb_typeof(check_report) = 'object'),
    CONSTRAINT ck_product_condition_reviews_5 CHECK (status = 'PENDING' OR completed_at IS NOT NULL),
    CONSTRAINT ck_product_condition_reviews_6 CHECK (status <> 'RULE_UPDATED' OR resolved_rule_version IS NOT NULL)
);

COMMENT ON TABLE product_condition_reviews IS 'AI 보완·자동 검사·사람 후속 검토·규칙 반영을 공개 조건에 연결';

COMMENT ON COLUMN product_condition_reviews.id IS '검토 ID; 검토마다 새 행';

COMMENT ON COLUMN product_condition_reviews.product_condition_id IS '조건 ID; 개인 상담이 아닌 공통 상품 조건';

COMMENT ON COLUMN product_condition_reviews.product_version_id IS '상품 버전; 조건 소속 검증';

COMMENT ON COLUMN product_condition_reviews.reviewer_kind IS '검토 주체; AI / RULE / HUMAN';

COMMENT ON COLUMN product_condition_reviews.status IS '처리 상태; PENDING / PASSED / FAILED / NEEDS_REVIEW / RULE_UPDATED';

COMMENT ON COLUMN product_condition_reviews.reviewer_version IS '검토 버전; 모델·자동 검사·사람 검토 절차 버전';

COMMENT ON COLUMN product_condition_reviews.interpretation_json IS '해석 내용; 공개 가능한 해석·필요 정보·근거; 내부 추론 제외';

COMMENT ON COLUMN product_condition_reviews.check_report IS '검사 결과; 검사 항목·근거·공개 판단 이유';

COMMENT ON COLUMN product_condition_reviews.resolved_rule_version IS '반영 규칙 버전; RULE_UPDATED일 때 필수';

COMMENT ON COLUMN product_condition_reviews.created_at IS '생성 시각; 검토 대기 또는 실행';

COMMENT ON COLUMN product_condition_reviews.completed_at IS '완료 시각; PENDING 외 필수';

CREATE TABLE recommendation_condition_evaluations (
    id BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    recommendation_id BIGINT NOT NULL,
    item_id BIGINT NOT NULL,
    product_version_id BIGINT NOT NULL,
    product_condition_id BIGINT NOT NULL,
    review_id BIGINT,
    result VARCHAR(20) NOT NULL,
    benefit_status VARCHAR(20) NOT NULL,
    evaluator_kind VARCHAR(12) NOT NULL,
    evaluator_version TEXT NOT NULL,
    reason_code TEXT NOT NULL,
    evaluation_snapshot JSONB NOT NULL,
    display_text TEXT NOT NULL,
    evaluated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT pk_recommendation_condition_evaluations PRIMARY KEY (id),
    CONSTRAINT uq_recommendation_condition_evaluations_1 UNIQUE (item_id, product_condition_id),
    CONSTRAINT uq_recommendation_condition_evaluations_2 UNIQUE (id, item_id),
    CONSTRAINT ck_recommendation_condition_evaluations_1 CHECK (result IN ('MET', 'NOT_MET', 'UNKNOWN', 'FUTURE', 'UNINTERPRETABLE')),
    CONSTRAINT ck_recommendation_condition_evaluations_2 CHECK (benefit_status IN ('APPLIED', 'EXCLUDED', 'POTENTIAL', 'NOT_APPLICABLE')),
    CONSTRAINT ck_recommendation_condition_evaluations_3 CHECK (evaluator_kind IN ('RULE', 'AI_ASSISTED')),
    CONSTRAINT ck_recommendation_condition_evaluations_4 CHECK (jsonb_typeof(evaluation_snapshot) = 'object'),
    CONSTRAINT ck_recommendation_condition_evaluations_5 CHECK (benefit_status <> 'APPLIED' OR result = 'MET'),
    CONSTRAINT ck_recommendation_condition_evaluations_6 CHECK (evaluator_kind <> 'AI_ASSISTED' OR review_id IS NOT NULL)
);

COMMENT ON TABLE recommendation_condition_evaluations IS '조건별 조회·검토용 개인 판정; 당시 근거와 안내 보존';

COMMENT ON COLUMN recommendation_condition_evaluations.id IS '판정 ID; API 조건별 참조';

COMMENT ON COLUMN recommendation_condition_evaluations.recommendation_id IS '추천 실행; 회원 삭제 대상';

COMMENT ON COLUMN recommendation_condition_evaluations.item_id IS '추천 후보; 같은 추천·상품 버전';

COMMENT ON COLUMN recommendation_condition_evaluations.product_version_id IS '상품 버전; 조건과 후보 소속 일치';

COMMENT ON COLUMN recommendation_condition_evaluations.product_condition_id IS '상품 조건; 당시 사용한 불변 조건';

COMMENT ON COLUMN recommendation_condition_evaluations.review_id IS '사용 검토; 미지원 조건 보완에 사용한 검토';

COMMENT ON COLUMN recommendation_condition_evaluations.result IS '개인 충족 상태; MET / NOT_MET / UNKNOWN / FUTURE / UNINTERPRETABLE';

COMMENT ON COLUMN recommendation_condition_evaluations.benefit_status IS '혜택 처리; APPLIED / EXCLUDED / POTENTIAL / NOT_APPLICABLE';

COMMENT ON COLUMN recommendation_condition_evaluations.evaluator_kind IS '판정 주체; RULE / AI_ASSISTED';

COMMENT ON COLUMN recommendation_condition_evaluations.evaluator_version IS '판정 버전; 실행한 규칙·정책 버전';

COMMENT ON COLUMN recommendation_condition_evaluations.reason_code IS '사유 코드; MISSING_INPUT / USER_DECLINED 등 조건 계약 참조';

COMMENT ON COLUMN recommendation_condition_evaluations.evaluation_snapshot IS '당시 판단 근거; 사용자 값·조건 역할·시점·근거 및 당시 공개 검사 결과';

COMMENT ON COLUMN recommendation_condition_evaluations.display_text IS '표시 문구; 고객에게 보여준 당시 문구';

COMMENT ON COLUMN recommendation_condition_evaluations.evaluated_at IS '판정 시각; 새 추천은 새 판정';

ALTER TABLE collection_runs ADD CONSTRAINT fk_collection_runs_1 FOREIGN KEY (scope_id) REFERENCES collection_scopes (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_collection_runs_1 ON collection_runs (scope_id, started_at DESC);

CREATE INDEX ix_collection_runs_fk1 ON collection_runs (scope_id);

ALTER TABLE collection_pages ADD CONSTRAINT fk_collection_pages_1 FOREIGN KEY (run_id) REFERENCES collection_runs (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_collection_pages_fk1 ON collection_pages (run_id);

ALTER TABLE products ADD CONSTRAINT fk_products_1 FOREIGN KEY (institution_id, source_key) REFERENCES institutions (id, source_key) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_products_fk1 ON products (institution_id, source_key);

ALTER TABLE product_versions ADD CONSTRAINT fk_product_versions_1 FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_product_versions_fk1 ON product_versions (product_id);

ALTER TABLE product_options ADD CONSTRAINT fk_product_options_1 FOREIGN KEY (product_version_id) REFERENCES product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_product_options_fk1 ON product_options (product_version_id);

ALTER TABLE collection_observations ADD CONSTRAINT fk_collection_observations_1 FOREIGN KEY (run_id) REFERENCES collection_runs (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE collection_observations ADD CONSTRAINT fk_collection_observations_2 FOREIGN KEY (product_version_id, product_id) REFERENCES product_versions (id, product_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE collection_observations ADD CONSTRAINT fk_collection_observations_3 FOREIGN KEY (page_id, run_id) REFERENCES collection_pages (id, run_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_collection_observations_fk2 ON collection_observations (product_version_id, product_id);

CREATE INDEX ix_collection_observations_fk3 ON collection_observations (page_id, run_id);

ALTER TABLE scope_product_states ADD CONSTRAINT fk_scope_product_states_1 FOREIGN KEY (scope_id) REFERENCES collection_scopes (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE scope_product_states ADD CONSTRAINT fk_scope_product_states_2 FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE scope_product_states ADD CONSTRAINT fk_scope_product_states_3 FOREIGN KEY (product_version_id, product_id) REFERENCES product_versions (id, product_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE scope_product_states ADD CONSTRAINT fk_scope_product_states_4 FOREIGN KEY (last_seen_run_id, scope_id) REFERENCES collection_runs (id, scope_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE scope_product_states ADD CONSTRAINT fk_scope_product_states_5 FOREIGN KEY (evaluated_run_id, scope_id) REFERENCES collection_runs (id, scope_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE scope_product_states ADD CONSTRAINT fk_scope_product_states_6 FOREIGN KEY (last_seen_run_id, product_id, product_version_id) REFERENCES collection_observations (run_id, product_id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_scope_product_states_1 ON scope_product_states (scope_id, listing_status);

CREATE INDEX ix_scope_product_states_fk2 ON scope_product_states (product_id);

CREATE INDEX ix_scope_product_states_fk3 ON scope_product_states (product_version_id, product_id);

CREATE INDEX ix_scope_product_states_fk4 ON scope_product_states (last_seen_run_id, scope_id);

CREATE INDEX ix_scope_product_states_fk5 ON scope_product_states (evaluated_run_id, scope_id);

CREATE INDEX ix_scope_product_states_fk6 ON scope_product_states (last_seen_run_id, product_id, product_version_id);

ALTER TABLE product_channels ADD CONSTRAINT fk_product_channels_1 FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_product_channels_fk1 ON product_channels (product_id);

ALTER TABLE savings_product_terms ADD CONSTRAINT fk_savings_product_terms_1 FOREIGN KEY (product_version_id) REFERENCES product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE savings_option_terms ADD CONSTRAINT fk_savings_option_terms_1 FOREIGN KEY (option_id) REFERENCES product_options (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_savings_option_terms_1 ON savings_option_terms (term_months, base_rate_pct DESC);

ALTER TABLE loan_product_terms ADD CONSTRAINT fk_loan_product_terms_1 FOREIGN KEY (product_version_id) REFERENCES product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE loan_option_terms ADD CONSTRAINT fk_loan_option_terms_1 FOREIGN KEY (option_id) REFERENCES product_options (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE credit_rate_points ADD CONSTRAINT fk_credit_rate_points_1 FOREIGN KEY (option_id) REFERENCES product_options (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_credit_rate_points_fk1 ON credit_rate_points (option_id);

ALTER TABLE pension_product_terms ADD CONSTRAINT fk_pension_product_terms_1 FOREIGN KEY (product_version_id) REFERENCES product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE pension_metrics ADD CONSTRAINT fk_pension_metrics_1 FOREIGN KEY (option_id) REFERENCES product_options (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_pension_metrics_fk1 ON pension_metrics (option_id);

ALTER TABLE pension_insurance_terms ADD CONSTRAINT fk_pension_insurance_terms_1 FOREIGN KEY (product_version_id) REFERENCES product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_normalization_results_1 ON normalization_results (input_hash, policy_version, schema_version, model_key) WHERE status = 'COMPLETED' AND structure_status = 'PASSED';

ALTER TABLE product_normalizations ADD CONSTRAINT fk_product_normalizations_1 FOREIGN KEY (product_version_id) REFERENCES product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE product_normalizations ADD CONSTRAINT fk_product_normalizations_2 FOREIGN KEY (normalization_id) REFERENCES normalization_results (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE UNIQUE INDEX ix_product_normalizations_1 ON product_normalizations (product_version_id, field_group) WHERE is_current;

CREATE INDEX ix_product_normalizations_fk2 ON product_normalizations (normalization_id);

ALTER TABLE rag_documents ADD CONSTRAINT fk_rag_documents_1 FOREIGN KEY (product_version_id) REFERENCES product_versions (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_rag_documents_fk1 ON rag_documents (product_version_id);

ALTER TABLE rag_chunks ADD CONSTRAINT fk_rag_chunks_1 FOREIGN KEY (document_id, product_version_id) REFERENCES rag_documents (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_rag_chunks_fk1 ON rag_chunks (document_id, product_version_id);

ALTER TABLE oauth_accounts ADD CONSTRAINT fk_oauth_accounts_1 FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE oauth_accounts ADD CONSTRAINT fk_oauth_accounts_2 FOREIGN KEY (provider_id) REFERENCES oauth_providers (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_oauth_accounts_fk1 ON oauth_accounts (user_id);

CREATE INDEX ix_oauth_accounts_fk2 ON oauth_accounts (provider_id);

ALTER TABLE consultations ADD CONSTRAINT fk_consultations_1 FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE consultations ADD CONSTRAINT fk_consultations_2 FOREIGN KEY (current_condition_id, id) REFERENCES condition_versions (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX ix_consultations_1 ON consultations (user_id, updated_at DESC);

CREATE INDEX ix_consultations_fk1 ON consultations (user_id);

CREATE INDEX ix_consultations_fk2 ON consultations (current_condition_id, id);

ALTER TABLE consultation_messages ADD CONSTRAINT fk_consultation_messages_1 FOREIGN KEY (consultation_id) REFERENCES consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION;

CREATE UNIQUE INDEX ix_consultation_messages_1 ON consultation_messages (consultation_id, client_message_key) WHERE client_message_key IS NOT NULL;

CREATE INDEX ix_consultation_messages_fk1 ON consultation_messages (consultation_id);

ALTER TABLE condition_versions ADD CONSTRAINT fk_condition_versions_1 FOREIGN KEY (consultation_id) REFERENCES consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE condition_versions ADD CONSTRAINT fk_condition_versions_2 FOREIGN KEY (source_message_id, consultation_id) REFERENCES consultation_messages (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX ix_condition_versions_fk1 ON condition_versions (consultation_id);

CREATE INDEX ix_condition_versions_fk2 ON condition_versions (source_message_id, consultation_id);

ALTER TABLE condition_bank_rules ADD CONSTRAINT fk_condition_bank_rules_1 FOREIGN KEY (condition_version_id) REFERENCES condition_versions (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE condition_bank_rules ADD CONSTRAINT fk_condition_bank_rules_2 FOREIGN KEY (institution_id) REFERENCES institutions (id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_condition_bank_rules_fk2 ON condition_bank_rules (institution_id);

ALTER TABLE condition_proposals ADD CONSTRAINT fk_condition_proposals_1 FOREIGN KEY (consultation_id) REFERENCES consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE condition_proposals ADD CONSTRAINT fk_condition_proposals_2 FOREIGN KEY (base_condition_id, consultation_id) REFERENCES condition_versions (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE condition_proposals ADD CONSTRAINT fk_condition_proposals_3 FOREIGN KEY (request_message_id, consultation_id) REFERENCES consultation_messages (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE condition_proposals ADD CONSTRAINT fk_condition_proposals_4 FOREIGN KEY (applied_condition_id, consultation_id) REFERENCES condition_versions (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

CREATE UNIQUE INDEX ix_condition_proposals_1 ON condition_proposals (consultation_id) WHERE status = 'PENDING';

CREATE INDEX ix_condition_proposals_fk1 ON condition_proposals (consultation_id);

CREATE INDEX ix_condition_proposals_fk2 ON condition_proposals (base_condition_id, consultation_id);

CREATE INDEX ix_condition_proposals_fk3 ON condition_proposals (request_message_id, consultation_id);

CREATE INDEX ix_condition_proposals_fk4 ON condition_proposals (applied_condition_id, consultation_id);

ALTER TABLE clarification_questions ADD CONSTRAINT fk_clarification_questions_1 FOREIGN KEY (consultation_id) REFERENCES consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE clarification_questions ADD CONSTRAINT fk_clarification_questions_2 FOREIGN KEY (proposal_id, consultation_id) REFERENCES condition_proposals (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE clarification_questions ADD CONSTRAINT fk_clarification_questions_3 FOREIGN KEY (question_message_id, consultation_id) REFERENCES consultation_messages (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE clarification_questions ADD CONSTRAINT fk_clarification_questions_4 FOREIGN KEY (answer_message_id, consultation_id) REFERENCES consultation_messages (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

CREATE UNIQUE INDEX ix_clarification_questions_1 ON clarification_questions (consultation_id) WHERE status = 'PENDING';

CREATE INDEX ix_clarification_questions_fk1 ON clarification_questions (consultation_id);

CREATE INDEX ix_clarification_questions_fk2 ON clarification_questions (proposal_id, consultation_id);

CREATE INDEX ix_clarification_questions_fk3 ON clarification_questions (question_message_id, consultation_id);

CREATE INDEX ix_clarification_questions_fk4 ON clarification_questions (answer_message_id, consultation_id);

ALTER TABLE recommendations ADD CONSTRAINT fk_recommendations_1 FOREIGN KEY (consultation_id) REFERENCES consultations (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE recommendations ADD CONSTRAINT fk_recommendations_2 FOREIGN KEY (condition_version_id, consultation_id) REFERENCES condition_versions (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE recommendations ADD CONSTRAINT fk_recommendations_3 FOREIGN KEY (previous_recommendation_id, consultation_id) REFERENCES recommendations (id, consultation_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX ix_recommendations_1 ON recommendations (consultation_id, created_at DESC);

CREATE INDEX ix_recommendations_fk1 ON recommendations (consultation_id);

CREATE INDEX ix_recommendations_fk2 ON recommendations (condition_version_id, consultation_id);

CREATE INDEX ix_recommendations_fk3 ON recommendations (previous_recommendation_id, consultation_id);

ALTER TABLE recommendation_sources ADD CONSTRAINT fk_recommendation_sources_1 FOREIGN KEY (recommendation_id) REFERENCES recommendations (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE recommendation_sources ADD CONSTRAINT fk_recommendation_sources_2 FOREIGN KEY (run_id, scope_id) REFERENCES collection_runs (id, scope_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_recommendation_sources_fk2 ON recommendation_sources (run_id, scope_id);

ALTER TABLE recommendation_items ADD CONSTRAINT fk_recommendation_items_1 FOREIGN KEY (recommendation_id) REFERENCES recommendations (id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE recommendation_items ADD CONSTRAINT fk_recommendation_items_2 FOREIGN KEY (recommendation_id, collection_run_id) REFERENCES recommendation_sources (recommendation_id, run_id) ON DELETE NO ACTION ON UPDATE NO ACTION DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE recommendation_items ADD CONSTRAINT fk_recommendation_items_3 FOREIGN KEY (collection_run_id, product_id, product_version_id) REFERENCES collection_observations (run_id, product_id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE recommendation_items ADD CONSTRAINT fk_recommendation_items_4 FOREIGN KEY (option_id, product_version_id) REFERENCES product_options (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE recommendation_items ADD CONSTRAINT fk_recommendation_items_5 FOREIGN KEY (product_version_id, normalization_id) REFERENCES product_normalizations (product_version_id, normalization_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_recommendation_items_fk1 ON recommendation_items (recommendation_id);

CREATE INDEX ix_recommendation_items_fk2 ON recommendation_items (recommendation_id, collection_run_id);

CREATE INDEX ix_recommendation_items_fk3 ON recommendation_items (collection_run_id, product_id, product_version_id);

CREATE INDEX ix_recommendation_items_fk4 ON recommendation_items (option_id, product_version_id);

CREATE INDEX ix_recommendation_items_fk5 ON recommendation_items (product_version_id, normalization_id);

ALTER TABLE retrieval_evidence ADD CONSTRAINT fk_retrieval_evidence_1 FOREIGN KEY (item_id, recommendation_id, product_version_id) REFERENCES recommendation_items (id, recommendation_id, product_version_id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE retrieval_evidence ADD CONSTRAINT fk_retrieval_evidence_2 FOREIGN KEY (chunk_id, product_version_id) REFERENCES rag_chunks (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_retrieval_evidence_fk1 ON retrieval_evidence (item_id, recommendation_id, product_version_id);

CREATE INDEX ix_retrieval_evidence_fk2 ON retrieval_evidence (chunk_id, product_version_id);

ALTER TABLE recommendation_claims ADD CONSTRAINT fk_recommendation_claims_1 FOREIGN KEY (item_id, recommendation_id) REFERENCES recommendation_items (id, recommendation_id) ON DELETE CASCADE ON UPDATE NO ACTION;

CREATE INDEX ix_recommendation_claims_fk1 ON recommendation_claims (item_id, recommendation_id);

ALTER TABLE claim_evidence ADD CONSTRAINT fk_claim_evidence_1 FOREIGN KEY (claim_id, recommendation_id, item_id) REFERENCES recommendation_claims (id, recommendation_id, item_id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE claim_evidence ADD CONSTRAINT fk_claim_evidence_2 FOREIGN KEY (evidence_id, recommendation_id, item_id) REFERENCES retrieval_evidence (id, recommendation_id, item_id) ON DELETE CASCADE ON UPDATE NO ACTION;

CREATE INDEX ix_claim_evidence_fk1 ON claim_evidence (claim_id, recommendation_id, item_id);

CREATE INDEX ix_claim_evidence_fk2 ON claim_evidence (evidence_id, recommendation_id, item_id);

ALTER TABLE product_conditions ADD CONSTRAINT fk_product_conditions_1 FOREIGN KEY (product_version_id, normalization_id) REFERENCES product_normalizations (product_version_id, normalization_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_product_conditions_1 ON product_conditions (support_status, created_at);

CREATE INDEX ix_product_conditions_fk1 ON product_conditions (product_version_id, normalization_id);

ALTER TABLE product_condition_reviews ADD CONSTRAINT fk_product_condition_reviews_1 FOREIGN KEY (product_condition_id, product_version_id) REFERENCES product_conditions (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_product_condition_reviews_1 ON product_condition_reviews (status, created_at);

CREATE INDEX ix_product_condition_reviews_2 ON product_condition_reviews (product_condition_id, created_at DESC);

CREATE INDEX ix_product_condition_reviews_fk1 ON product_condition_reviews (product_condition_id, product_version_id);

ALTER TABLE recommendation_condition_evaluations ADD CONSTRAINT fk_recommendation_condition_evaluations_1 FOREIGN KEY (item_id, recommendation_id, product_version_id) REFERENCES recommendation_items (id, recommendation_id, product_version_id) ON DELETE CASCADE ON UPDATE NO ACTION;

ALTER TABLE recommendation_condition_evaluations ADD CONSTRAINT fk_recommendation_condition_evaluations_2 FOREIGN KEY (product_condition_id, product_version_id) REFERENCES product_conditions (id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

ALTER TABLE recommendation_condition_evaluations ADD CONSTRAINT fk_recommendation_condition_evaluations_3 FOREIGN KEY (review_id, product_condition_id, product_version_id) REFERENCES product_condition_reviews (id, product_condition_id, product_version_id) ON DELETE RESTRICT ON UPDATE NO ACTION;

CREATE INDEX ix_recommendation_condition_evaluations_fk1 ON recommendation_condition_evaluations (item_id, recommendation_id, product_version_id);

CREATE INDEX ix_recommendation_condition_evaluations_fk2 ON recommendation_condition_evaluations (product_condition_id, product_version_id);

CREATE INDEX ix_recommendation_condition_evaluations_fk3 ON recommendation_condition_evaluations (review_id, product_condition_id, product_version_id);

COMMIT;
