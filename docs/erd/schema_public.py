"""Public source data. Loaded by build_erd.py after helper definitions."""
t=table('collection_scopes','수집 범위','collection','동일 범위의 정상 수집본끼리 비교하기 위한 기준', '''
PK|수집 범위 ID|id|BIGINT|IDENTITY|내부 식별자
UQ|범위 키|scope_key|TEXT||출처·상품군·권역·필터·기간을 정규화한 식별값
|출처|source_key|VARCHAR(40)||FINLIFE 또는 연금 엔드포인트 식별
|상품군|product_type|VARCHAR(24)||7개 상품군 코드
|권역|region_key|TEXT||미적용은 ALL; 출처별 코드를 문자열로 보존
|조회 기간 키|period_key|TEXT||CURRENT 또는 YYYY-Qn 등 수집 범위
|요청 조건|request_template|JSONB|'{}'::jsonb|인증키를 제외한 필터·요청 조건
|수집 사용|enabled|BOOLEAN|true|09:00 스케줄은 서버 운영 설정
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|절대 시각; 화면에서 한국 시간으로 표시
''',unique=['scope_key'],checks=[object_check('request_template')],notes=['같은 상품을 포함하는 범위가 겹치면 미등재를 전역 판매 종료로 합치지 않는다. 범위별 현재 상태를 관리한다.'])
t=table('collection_runs','수집 실행','collection','한 수집 범위의 전체 페이지 수집·검토·공개 상태', '''
PK|수집 실행 ID|id|BIGINT|IDENTITY|범위별 실행 식별자
FK|수집 범위|scope_id|BIGINT||collection_scopes 참조
|작업 상태|status|VARCHAR(20)|'RUNNING'|RUNNING / SUCCEEDED / FAILED / REVIEW
?|예상 페이지 수|expected_pages|INTEGER||첫 응답 이후 알 수 있음; 무페이지 API는 규칙으로 정의
?|원천 전체 건수|expected_records|INTEGER||상품 수인지 옵션 수인지 출처별 검증
|수집 검사 결과|validation_report|JSONB|'{}'::jsonb|누락·중복·건수 변화·검토 사유
|공개 상태|publication_status|VARCHAR(20)|'HOLD'|HOLD / PUBLISHED / REJECTED
|파서 버전|parser_version|TEXT||출처별 변환 규칙 버전
|시작 시각|started_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|실행 시작
?|종료 시각|finished_at|TIMESTAMPTZ||완료·실패 후 기록
?|공개 시각|published_at|TIMESTAMPTZ||추천용 수집본 승인 시각
''',unique=['id, scope_id'],checks=[statuses('status','RUNNING','SUCCEEDED','FAILED','REVIEW'),statuses('publication_status','HOLD','PUBLISHED','REJECTED'),'expected_pages IS NULL OR expected_pages >= 0','expected_records IS NULL OR expected_records >= 0','finished_at IS NULL OR finished_at >= started_at',"publication_status <> 'PUBLISHED' OR (status = 'SUCCEEDED' AND published_at IS NOT NULL AND finished_at IS NOT NULL)",object_check('validation_report')],indexes=['(scope_id, started_at DESC)'])
fk(t,'scope_id','collection_scopes')
t=table('collection_pages','페이지 요청·원문','collection','실패·재시도까지 포함한 페이지별 요청과 원문 기록', '''
PK|요청 ID|id|BIGINT|IDENTITY|각 재시도는 별도 행
FK|수집 실행|run_id|BIGINT||collection_runs 참조
UQ|요청 페이지|page_no|INTEGER||페이지 없는 출처는 내부적으로 1 사용
UQ|시도 번호|attempt_no|INTEGER|1|동일 실행·페이지의 재시도 번호
|요청 상태|status|VARCHAR(20)|'RUNNING'|RUNNING / VALID / FAILED / REVIEW
?|HTTP 상태|http_status|SMALLINT||타임아웃이면 NULL
?|API 오류 코드|api_error_code|TEXT||원천 코드; HTTP 200만으로 성공 아님
?|응답 페이지|response_page_no|INTEGER||실제 받은 페이지
?|최대 페이지|max_page_no|INTEGER||응답 원문과 함께 보존
?|수신 상품 수|record_count|INTEGER||baseList 등의 행 수; 옵션 수와 분리
?|원문 해시|payload_hash|CHAR(64)||원문 무결성 비교용 SHA-256
?|원문 JSON|raw_payload|JSONB||JSON을 해석한 경우; 실패 HTML은 raw_body
?|원문 문자열|raw_body|TEXT||파싱 전 문자열; 키·민감 헤더 저장 금지
?|오류 요약|error_summary|TEXT||비밀값 제거한 오류
|요청 시각|requested_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|최초 요청·재시도 구분
?|응답 시각|received_at|TIMESTAMPTZ||미수신이면 NULL
''',unique=['run_id, page_no, attempt_no','id, run_id'],checks=['page_no > 0','attempt_no > 0',statuses('status','RUNNING','VALID','FAILED','REVIEW'),'http_status IS NULL OR http_status BETWEEN 100 AND 599','record_count IS NULL OR record_count >= 0',"status <> 'VALID' OR raw_payload IS NOT NULL"],notes=['상태별 필수 필드와 요청/응답 페이지 일치·전체 페이지 완전성은 출처별 서버 검사로 승인한다.'])
fk(t,'run_id','collection_runs')

t=table('institutions','금융회사','catalog','출처별 금융회사 코드와 이름', '''
PK|금융회사 ID|id|BIGINT|IDENTITY|공통 내부 식별자
UQ|출처|source_key|VARCHAR(40)||출처별 코드 공간
UQ|외부 회사 코드|external_code|TEXT||앞자리 0 보존; 연금은 검토된 내부 매핑 키 사용 가능
|금융회사명|name|TEXT||현재 표시명
|식별 확인 상태|identity_status|VARCHAR(20)|'UNVERIFIED'|UNVERIFIED / VERIFIED; 이름만으로 출처 간 병합 금지
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|내부 기록
''',unique=['source_key, external_code','id, source_key'],checks=[statuses('identity_status','UNVERIFIED','VERIFIED')])
t=table('products','상품 식별','catalog','상품의 지속적인 식별 정보; 조건은 버전 테이블에 저장', '''
PK|상품 ID|id|BIGINT|IDENTITY|추천·근거의 공통 식별자
FK|금융회사|institution_id|BIGINT||출처가 같은 회사와 연결
FK|출처|source_key|VARCHAR(40)||institutions와 복합 FK
UQ|상품군|product_type|VARCHAR(24)||예금·적금·대출 4종·연금저축
UQ|외부 상품 키|external_key|TEXT||공식 상품코드 또는 수동 검토한 출처별 키
|식별 확인 상태|identity_status|VARCHAR(20)|'UNVERIFIED'|실응답 식별 검증 전 추천 공개 보류
|최초 발견 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|미등재라도 행 삭제하지 않음
''',unique=['institution_id, source_key, product_type, external_key'],checks=[statuses('product_type','DEPOSIT','SAVING','MORTGAGE','JEONSE','CREDIT','BUSINESS_LOAN','PENSION'),statuses('identity_status','UNVERIFIED','VERIFIED')])
fk(t,'institution_id,source_key','institutions','id,source_key')
t=table('product_versions','상품 조건 버전','catalog','기본 조건과 전체 옵션 집합의 변경을 보존하는 불변 버전', '''
PK|상품 버전 ID|id|BIGINT|IDENTITY|과거 추천이 직접 참조
FK|상품|product_id|BIGINT||products 참조
UQ|버전 번호|version_no|INTEGER||상품별 1부터 증가
|내용 해시|content_hash|CHAR(64)||기본 정보·전체 옵션·시점의 정규화 해시
|파서 버전|parser_version|TEXT||파서 변경 시 같은 원문도 재변환 가능
|상품명|name|TEXT||당시 표시명
?|공시월|disclosure_month|CHAR(6)||원천 YYYYMM; 없는 출처는 NULL
?|공시 시작일|disclosure_start_on|DATE||개인 가입일이 아님
?|공시 종료일|disclosure_end_on|DATE||실제 판매 종료를 자동 단정하지 않음
?|기준일|source_as_of|DATE||연금 기준 분기 등은 원문에도 보존
?|원천 제출 시각|source_submitted_at|TIMESTAMP||원천 시간대 확인 전 절대 시각으로 임의 해석 금지
|기본 원문|base_payload|JSONB||상품별 base 정보; 변환 전 값 보존
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|변경 없는 매일 수집은 기존 버전 재사용
''',unique=['product_id, version_no','product_id, content_hash, parser_version','id, product_id'],checks=['version_no > 0',object_check('base_payload'),"disclosure_month IS NULL OR disclosure_month ~ '^[0-9]{4}(0[1-9]|1[0-2])$'",'disclosure_end_on IS NULL OR disclosure_start_on IS NULL OR disclosure_end_on >= disclosure_start_on'])
fk(t,'product_id','products')
t=table('product_options','버전별 상품 옵션','catalog','같은 상품의 기간·상환·금리 방식 또는 관측 단위를 분리', '''
PK|옵션 ID|id|BIGINT|IDENTITY|해당 상품 버전 내 비교 단위
FK|상품 버전|product_version_id|BIGINT||product_versions 참조
UQ|옵션 키|option_key|TEXT||기간·방식 등으로 구성; 금리·수집일을 키에 넣지 않음
|옵션 유형|option_kind|VARCHAR(24)||SAVINGS / LOAN / CREDIT / PENSION
|옵션 원문|raw_payload|JSONB||출처 옵션 원문 보존
''',unique=['product_version_id, option_key','id, product_version_id'],checks=[statuses('option_kind','SAVINGS','LOAN','CREDIT','PENSION'),object_check('raw_payload')],notes=['버전 간 옵션은 option_key로 비교한다. 개인사업자 식별 차원은 실응답 검증이 필요하다. 연금은 명세에 맞는 관측 단위 키를 사용한다.'])
fk(t,'product_version_id','product_versions')
t=table('collection_observations','수집별 상품 관측','catalog','수집 실행에서 실제로 발견한 상품과 조건 버전', '''
PK,FK|수집 실행|run_id|BIGINT||collection_runs 참조
PK,FK|상품|product_id|BIGINT||product_versions와 복합 FK
FK|상품 버전|product_version_id|BIGINT||이번 수집에서 본 조건 버전
FK|원문 요청|page_id|BIGINT||동일 실행의 페이지 요청
|관측 시각|observed_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|그 버전을 다시 확인한 시각
''',unique=['run_id, product_id, product_version_id'],notes=['동일 실행의 중복 상품은 수집 단계에서 검토한다. UNIQUE 충돌을 임의 덮어쓰기로 처리하지 않는다.'])
fk(t,'run_id','collection_runs')
fk(t,'product_version_id,product_id','product_versions','id,product_id')
fk(t,'page_id,run_id','collection_pages','id,run_id')
t=table('scope_product_states','범위별 현재 등재 상태','catalog','승인된 정상 수집을 기준으로 갱신하는 현재 상태', '''
PK,FK|수집 범위|scope_id|BIGINT||같은 범위끼리 미등재 판단
PK,FK|상품|product_id|BIGINT||물리 삭제 대신 상태 변경
FK|마지막 확인 버전|product_version_id|BIGINT||미등재여도 과거 버전 유지
FK|마지막 관측 실행|last_seen_run_id|BIGINT||해당 범위의 실행
FK|최종 판정 실행|evaluated_run_id|BIGINT||등재·미등재를 결정한 정상 실행
|등재 상태|listing_status|VARCHAR(12)||PRESENT / ABSENT
|마지막 관측 시각|last_seen_at|TIMESTAMPTZ||실제로 다시 본 시각
|판정 시각|evaluated_at|TIMESTAMPTZ||최신 정상 실행으로 판정한 시각
''',checks=[statuses('listing_status','PRESENT','ABSENT'),'evaluated_at >= last_seen_at'],indexes=['(scope_id, listing_status)'],notes=['PRESENT도 최신 판매·개인 가입 가능을 보장하지 않는다. 수집 실패는 이 행을 ABSENT로 바꾸지 않는다. 공개·미등재 판정은 실행 상태와 함께 한 트랜잭션으로 처리한다.'])
fk(t,'scope_id','collection_scopes');fk(t,'product_id','products')
fk(t,'product_version_id,product_id','product_versions','id,product_id')
fk(t,'last_seen_run_id,scope_id','collection_runs','id,scope_id')
fk(t,'evaluated_run_id,scope_id','collection_runs','id,scope_id')
fk(t,'last_seen_run_id,product_id,product_version_id','collection_observations','run_id,product_id,product_version_id')
t=table('product_channels','공식 가입·상담 경로','catalog','공시 가입방법과 별개로 검토한 공식 채널', '''
PK|채널 ID|id|BIGINT|IDENTITY|내부 식별자
FK|상품|product_id|BIGINT||해당 상품의 공식 안내 경로
UQ|채널 키|channel_key|TEXT||상품별 안정된 내부 키
|채널 종류|channel_type|VARCHAR(16)||WEB / APP / BRANCH
|표시명|label|TEXT||은행 대표 홈페이지인지 상품 상세인지 명시
?|공식 URL|url|TEXT||영업점 안내는 URL 없이 허용
?|안내 내용|instructions|TEXT||앱·대표 페이지 이동 후 추가 탐색 안내
?|근거 URL|evidence_url|TEXT||공식 채널 확인에 사용한 출처
|검토 상태|verification_status|VARCHAR(16)|'UNVERIFIED'|UNVERIFIED / VERIFIED / REJECTED
?|확인 시각|verified_at|TIMESTAMPTZ||검토 완료 시각
''',unique=['product_id, channel_key'],checks=[statuses('channel_type','WEB','APP','BRANCH'),statuses('verification_status','UNVERIFIED','VERIFIED','REJECTED'),"channel_type = 'BRANCH' OR url IS NOT NULL", "verification_status <> 'VERIFIED' OR (verified_at IS NOT NULL AND evidence_url IS NOT NULL)"],notes=['URL 형식만으로 공식성을 인정하지 않는다. 서버의 허용 출처·링크 검토가 필요하다. 링크 이동은 가입 완료가 아니다.'])
fk(t,'product_id','products')

t=table('savings_product_terms','예·적금 기본 조건','terms','예금·적금 상품 버전의 가입·우대·한도 원문', '''
PK,FK|상품 버전|product_version_id|BIGINT||예금·적금만 연결
?|가입 제한 코드|join_restriction_code|TEXT||원천 코드; 결측을 제한 없음으로 채우지 않음
?|가입 대상|join_member_text|TEXT||원문
?|우대조건|special_condition_text|TEXT||원문; 세부 논리·한도 유지
?|유의사항|notes_text|TEXT||원문
?|만기 후 이율|after_maturity_text|TEXT||기간별 수식·참조 원문
?|최고 한도(원)|max_limit_won|NUMERIC(20,0)||한도 의미를 실응답으로 확인; NULL과 0 구분
?|가입 방법|join_way_text|TEXT||공식 가입 URL과 구분
''',checks=['max_limit_won IS NULL OR max_limit_won >= 0'])
fk(t,'product_version_id','product_versions')
t=table('savings_option_terms','예·적금 옵션 금리','terms','기간별 금리와 적립 방식을 정확한 십진수로 보존', '''
PK,FK|옵션|option_id|BIGINT||product_options 참조
|기간(개월)|term_months|SMALLINT||정수 개월
|이자 유형|interest_type_code|TEXT||단리·복리 등 원천 코드
|적립 유형|reserve_type_code|TEXT||적금 정액·자유; 예금은 N/A
?|기본금리(%)|base_rate_pct|NUMERIC(9,5)||연 이율; 3.5는 3.5%; 결측은 NULL
?|최고 우대금리(%)|max_rate_pct|NUMERIC(9,5)||우대 포함 최고금리; 기본금리에 다시 더하지 않음
''',checks=['term_months > 0'],indexes=['(term_months, base_rate_pct DESC)'])
fk(t,'option_id','product_options')
t=table('loan_product_terms','대출 기본 조건','terms','대출군별 제공 범위를 구분해 문장 조건 보존', '''
PK,FK|상품 버전|product_version_id|BIGINT||대출 4종
?|가입 방법|join_way_text|TEXT||원문
?|부대비용|incidental_cost_text|TEXT||원문; 미확인 비용을 0으로 계산하지 않음
?|중도상환수수료|early_repayment_text|TEXT||적용 기간·면제·상한 보존
?|연체이율|overdue_rate_text|TEXT||원문
?|한도 설명|limit_text|TEXT||loan_lmt 또는 사업자 한도
?|한도 세부|limit_detail_text|TEXT||사업자 세부요건
?|가입조건|eligibility_text|TEXT||사업자 join_deny는 예금 제한 코드와 구분
?|가입조건 세부|eligibility_detail_text|TEXT||해당 API가 제공할 때만 저장
?|우대금리 설명|special_rate_text|TEXT||사업자 spcl_rate
?|자금 용도|purpose_text|TEXT||사업자 use_way
?|대출기간|term_text|TEXT||원천이 제공할 때만 저장
?|대출 종류|loan_category_code|TEXT||신용대출·사업자 유형의 출처별 코드
?|신용평가회사|cb_name|TEXT||KCB·NICE 임의 환산 금지
''')
fk(t,'product_version_id','product_versions')
t=table('loan_option_terms','대출 옵션 금리','terms','담보·상환·금리 방식별 범위 금리', '''
PK,FK|옵션|option_id|BIGINT||주담대·전세·사업자 범위 옵션
?|담보 유형|collateral_type_code|TEXT||전세 등 미제공 유형은 NULL
?|상환 유형|repayment_type_code|TEXT||같은 방식끼리 비교
?|금리 유형|rate_type_code|TEXT||고정·변동 등 원천 코드
?|최저금리(%)|min_rate_pct|NUMERIC(9,5)||공시 금리; 개인 승인금리 아님
?|최고금리(%)|max_rate_pct|NUMERIC(9,5)||결측은 NULL
?|전월 평균금리(%)|avg_rate_pct|NUMERIC(9,5)||범위금리와 구분
''')
fk(t,'option_id','product_options')
t=table('credit_rate_points','점수 구간별 금리','terms','신용·사업자의 금리 지표와 신용 구간을 행으로 저장', '''
PK|금리점 ID|id|BIGINT|IDENTITY|내부 식별자
FK|옵션|option_id|BIGINT||신용·사업자 해당 옵션
UQ|금리 지표|rate_kind|VARCHAR(16)||LEND / BASE / ADD / ADJUST
UQ|구간 키|band_key|TEXT||출처별 구간 또는 AVG
?|점수 하한|score_lower|SMALLINT||미확정·평균은 NULL
?|점수 상한|score_upper|SMALLINT||평가사 기준과 함께 사용
?|금리(%)|rate_pct|NUMERIC(9,5)||구성 금리는 음수 가능; 0과 결측 구분
|원천 필드|source_field|TEXT||crdt_grad_4 등 매핑 근거
''',unique=['option_id, rate_kind, band_key'],checks=[statuses('rate_kind','LEND','BASE','ADD','ADJUST'),'score_lower IS NULL OR score_lower BETWEEN 0 AND 1000','score_upper IS NULL OR score_upper BETWEEN 0 AND 1000','score_lower IS NULL OR score_upper IS NULL OR score_lower <= score_upper',"band_key <> 'AVG' OR (score_lower IS NULL AND score_upper IS NULL)"])
fk(t,'option_id','product_options')
t=table('pension_product_terms','연금저축 기본 조건(확장)','terms','별도 출처의 유형·판매·보장·수수료 구조', '''
PK,FK|상품 버전|product_version_id|BIGINT||연금 확장; 기존 MVP 6종 범위는 유지
?|최초 판매일|launch_on|DATE||제공된 경우만 저장
?|상품 유형|pension_type_text|TEXT||원천 분류
?|수령 방식|receive_method_text|TEXT||원천 수령기간·방식
?|수수료 구조|fee_structure_text|TEXT||원문
?|판매 여부|sales_status_text|TEXT||불명확한 코드를 BOOLEAN으로 단정 금지
?|원금 보장|guarantee_text|TEXT||유형·근거를 보존
''')
fk(t,'product_version_id','product_versions')
t=table('pension_metrics','연금 관측 지표(확장)','terms','관측 수익률·수수료·적립금을 금리와 분리', '''
PK|지표 ID|id|BIGINT|IDENTITY|내부 식별자
FK|옵션|option_id|BIGINT||관측 기준에 맞는 옵션
UQ|지표 키|metric_key|TEXT||원천·관측기간·시차를 포함한 비NULL 키
|지표 종류|metric_kind|VARCHAR(24)||RETURN / FEE / RESERVE / PRINCIPAL
|관측 기준일|observed_on|DATE||분기 기준일 등
?|관측 기간(개월)|horizon_months|SMALLINT||가입기간과 구분
?|값|value|NUMERIC(24,8)||손실 수익률은 음수 가능
|단위|unit_code|VARCHAR(20)||PCT / WON / 원천 검증 단위
|원천 필드|source_field|TEXT||신·구 명세의 같은 이름도 시차 구분
''',unique=['option_id, metric_key'],checks=[statuses('metric_kind','RETURN','FEE','RESERVE','PRINCIPAL'),'horizon_months IS NULL OR horizon_months > 0'])
fk(t,'option_id','product_options')
t=table('pension_insurance_terms','연금보험 공시 조건(확장)','terms','관측 수익률과 보험 공시·보증이율을 분리', '''
PK,FK|상품 버전|product_version_id|BIGINT||해당 연금보험 공시 버전
?|공시이율(%)|published_rate_pct|NUMERIC(9,5)||기준일과 함께 해석
?|보증이율 구조|guaranteed_rate_schedule|JSONB||기간별 차이를 잃지 않도록 정의된 JSON 구조 사용
?|설계사 수수료|fp_fee_text|TEXT||원문
?|대리점 수수료|agent_fee_text|TEXT||원문
?|온라인 수수료|online_fee_text|TEXT||원문; 구분자는 규칙으로 처리
''')
fk(t,'product_version_id','product_versions')
