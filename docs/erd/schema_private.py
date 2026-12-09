"""User-owned graph. Owner deletion cascades; public evidence is restricted."""
t=table('users','회원','consultation','서비스 내부 회원과 상담 소유자; 외부 로그인 계정과 분리', '''
PK|회원 ID|id|BIGINT|IDENTITY|브라우저 ID만으로 소유권 인정 금지
?|연락용 이메일|email|TEXT||선택 정보; 로그인 식별자 아님; 중복 허용
|닉네임|nickname|VARCHAR(80)||표시명; 동명이인 허용
|역할|role|VARCHAR(16)|'USER'|USER / ADMIN
|회원 상태|status|VARCHAR(16)|'ACTIVE'|ACTIVE / BLOCKED
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|가입 시각
|수정 시각|updated_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|UPDATE 시 서버가 갱신; 기본값만으로 자동 변경되지 않음
''',checks=["email IS NULL OR (email = btrim(email) AND length(email) > 0)",statuses('role','USER','ADMIN'),statuses('status','ACTIVE','BLOCKED')],notes=['소셜 로그인 전용 설계 가정으로 password_hash를 제거했다. 이메일은 자동 계정 병합·인증·복구의 근거로 사용하지 않는다. 연락용 변경·검증은 별도 정책이며 제공자 이메일이 변해도 자동 덮어쓰지 않는다. 회원과 첫 외부 계정은 같은 트랜잭션으로 생성한다.'])

t=table('oauth_providers','로그인 제공자 설정','consultation','검토된 로그인 제공자와 계정 식별 네임스페이스; 공통 설정', '''
PK|제공자 ID|id|BIGINT|IDENTITY|외부 계정 식별 범위
UQ|제공자 설정 키|provider_key|TEXT||배포 설정과 연결하는 불변 키; 임의 사용자 입력 금지
|제공자 표시명|display_name|VARCHAR(80)||로그인 버튼 표시용
|프로토콜|protocol|VARCHAR(16)||OIDC / OAUTH2
UQ?|OIDC 발급자|issuer|TEXT||OIDC의 검증된 iss와 정확히 일치; OAuth2 전용은 NULL
|사용 가능|enabled|BOOLEAN|true|비활성화 시 신규 로그인·연결 차단; 계정 이력 유지
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|설정 등록
|수정 시각|updated_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|서버에서 갱신
''',unique=['provider_key','issuer'],checks=["provider_key ~ '^[a-z][a-z0-9_]*$'","length(btrim(display_name)) > 0",statuses('protocol','OIDC','OAUTH2'),"(protocol = 'OIDC' AND issuer IS NOT NULL AND length(issuer) > 0) OR (protocol = 'OAUTH2' AND issuer IS NULL)"],notes=['현재는 OIDC issuer당 하나의 제공자 설정을 둔다. OAuth2 전용은 공식 사용자 정보 API의 ID 범위를 확인하고 provider_key를 앱/서비스별 불변 네임스페이스로 등록한다. client_secret·API 비밀키는 DB에 두지 않고 서버 비밀 설정에서 관리한다. 로그인 엔드포인트는 서버 허용 목록을 사용하며 DB 값만으로 임의 URL을 신뢰하지 않는다. issuer/네임스페이스 변경은 기존 계정을 다른 사람으로 해석할 수 있으므로 일반 수정으로 처리하지 않는다.'])

t=table('oauth_accounts','외부 로그인 계정','consultation','검증된 외부 계정을 서비스 회원에 연결', '''
PK|외부 계정 ID|id|BIGINT|IDENTITY|내부 연결 식별자
FK,UQ|회원|user_id|BIGINT||회원 삭제 시 외부 계정 연결 삭제
FK,UQ|제공자|provider_id|BIGINT||공통 제공자 삭제 제한
UQ|제공자 회원 ID|subject|TEXT||OIDC sub 또는 공식 사용자 정보 API의 고유 ID; 원문 대소문자 보존
?|제공자 이메일|provider_email|TEXT||선택 프로필; 중복 허용; 로그인 식별자 아님
?|이메일 확인 여부|email_verified|BOOLEAN||제공자가 확인한 경우만 저장; 미제공은 NULL
|연결 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|현재 로그인 사용자가 연결 권한을 확인한 시각
|수정 시각|updated_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|프로필 갱신 시 서버가 변경
?|마지막 로그인|last_login_at|TIMESTAMPTZ||실제 인증 성공 후 기록
''',unique=['provider_id, subject','user_id, provider_id'],checks=["length(subject) > 0","provider_email IS NULL OR length(btrim(provider_email)) > 0","email_verified IS NULL OR provider_email IS NOT NULL","last_login_at IS NULL OR last_login_at >= created_at"],notes=['UNIQUE(provider_id, subject)로 하나의 외부 계정을 두 회원에 연결하지 못한다. 현재 회원당 같은 제공자 계정 하나만 연결하는 정책으로 UNIQUE(user_id, provider_id)를 둔다. 서로 다른 제공자의 동일 이메일을 자동 병합하지 않는다. 토큰·인증 코드·원본 프로필 JSON은 저장하지 않는다. 토큰 갱신을 통한 외부 API 상시 호출은 현재 요구에 없다. 마지막 로그인 수단 해제 금지·재인증·BLOCKED 검사·토큰 검증은 서버 책임이며 FK가 보장하지 않는다.'])
fk(t,'user_id','users',delete='CASCADE')
fk(t,'provider_id','oauth_providers',delete='RESTRICT')
t=table('consultations','상담','consultation','한 사용자의 목적별 대화와 현재 적용 조건의 기준', '''
PK|상담 ID|id|BIGINT|IDENTITY|외부 노출 ID 방식은 API 설계에서 결정
FK|소유 회원|user_id|BIGINT||회원 삭제 시 상담 이하 삭제
?|제목|title|VARCHAR(200)||기본 제목은 서버에서 생성 가능
?|상품군|product_type|VARCHAR(24)||초기 목적 미확정이면 NULL
|상담 상태|status|VARCHAR(16)|'ACTIVE'|ACTIVE / CLOSED
FK?|현재 조건 버전|current_condition_id|BIGINT||같은 상담 조건만 가리키는 복합 FK; 초기 NULL
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|상담 시작
|수정 시각|updated_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|서버에서 갱신
''',unique=['id, user_id'],checks=[statuses('status','ACTIVE','CLOSED')],indexes=['(user_id, updated_at DESC)'],notes=['비회원은 현재 스키마 범위 밖이다. 임시 사용자 ID로 회원 소유권을 우회하지 않는다. 조건 갱신은 이전 버전 확인 후 같은 트랜잭션에서 포인터를 바꾼다.'])
fk(t,'user_id','users',delete='CASCADE')
fk(t,'current_condition_id,id','condition_versions','id,consultation_id',delete='NO ACTION',deferred=True)
t=table('consultation_messages','상담 메시지','consultation','질문·답변을 복원하는 대화 원문과 순서', '''
PK|메시지 ID|id|BIGINT|IDENTITY|내부 식별자
FK|상담|consultation_id|BIGINT||소유 상담 삭제 시 삭제
UQ|상담 내 순서|sequence_no|INTEGER||동시 요청은 서버에서 순서 확정
|발화자|speaker|VARCHAR(16)||USER / ASSISTANT / SYSTEM
|내용|content|TEXT||개인 입력 포함; 접근 제어·삭제 대상
|메시지 종류|message_type|VARCHAR(24)|'TEXT'|TEXT / QUESTION / RECOMMENDATION / NOTICE
?|중복 요청 키|client_message_key|TEXT||사용자 재전송의 중복 저장 방지
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|접수 시각
''',unique=['consultation_id, sequence_no','id, consultation_id'],checks=['sequence_no > 0',statuses('speaker','USER','ASSISTANT','SYSTEM'),statuses('message_type','TEXT','QUESTION','RECOMMENDATION','NOTICE')],indexes=["UNIQUE (consultation_id, client_message_key) WHERE client_message_key IS NOT NULL"],notes=['NULL 중복키는 여러 메시지에서 허용한다. 원문·설명만 저장하고 내부 추론 과정을 필수 데이터로 수집하지 않는다.'])
fk(t,'consultation_id','consultations',delete='CASCADE')
t=table('condition_versions','확정 조건 버전','consultation','현재 조건과 과거 입력을 분리하는 불변 조건 버전', '''
PK|조건 버전 ID|id|BIGINT|IDENTITY|AI 제안과 분리
FK|상담|consultation_id|BIGINT||이 상담의 확정 조건
UQ|조건 버전 번호|version_no|INTEGER||상담별 증가; 현재 포인터와 함께 갱신
|조건 스키마|schema_version|TEXT||상품군별 JSON 스키마 버전
?|상품군|product_type|VARCHAR(24)||초기 미확정은 NULL
?|목표 설명|goal_text|TEXT||이사 비용 등 사용자 목적
?|월 납입액(원)|monthly_amount_won|NUMERIC(20,0)||적금 납입 여력; 상환 여력과 구분
?|목돈(원)|lump_sum_won|NUMERIC(20,0)||예금 비교 금액
?|희망 대출액(원)|loan_amount_won|NUMERIC(20,0)||대출 상품군에서 사용
?|기간(개월)|term_months|SMALLINT||가입/상환 기간; 연금 관측기간과 구분
?|자금 필요일|needed_on|DATE||사용자가 확인한 목표일
?|정렬 기준|sort_key|VARCHAR(40)||상품군별 허용 기준은 서버 스키마로 검증
|추가 조건|extra_conditions|JSONB|'{}'::jsonb|우대 의향·상환 방식·CB/점수 등; 위 공통 컬럼과 중복 금지
|우대 제외 선택|benefit_preferences|JSONB|'[]'::jsonb|범위가 확인된 condition-preference-v1 선택; 과거 버전 유지
|변경 내용|change_json|JSONB|'{}'::jsonb|추가·변경·해제와 이전 값
FK?|근거 메시지|source_message_id|BIGINT||같은 상담 메시지; 첫 기본 상태는 NULL
|반영 경로|application_method|VARCHAR(24)||EXPLICIT_REQUEST / CONFIRMED / INITIAL
|확정 시각|confirmed_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|반영 시각; 사용자 검증이 필요한 모호함은 별도 처리
''',unique=['consultation_id, version_no','id, consultation_id'],checks=["jsonb_typeof(benefit_preferences) = 'array'",'version_no > 0',object_check('extra_conditions'),object_check('change_json'),statuses('application_method','EXPLICIT_REQUEST','CONFIRMED','INITIAL'),'monthly_amount_won IS NULL OR monthly_amount_won > 0','lump_sum_won IS NULL OR lump_sum_won > 0','loan_amount_won IS NULL OR loan_amount_won > 0','term_months IS NULL OR term_months > 0'],notes=['상품군별 필수 값·교차 제약과 extra_conditions의 타입/허용 키는 버전이 있는 서버 스키마로 검사한다. 공통 컬럼과 JSON에 같은 금액·기간을 이중 저장하지 않는다. JSON 안 참조값의 FK는 DB가 자동 보장하지 않는다.'])
fk(t,'consultation_id','consultations',delete='CASCADE')
fk(t,'source_message_id,consultation_id','consultation_messages','id,consultation_id',delete='NO ACTION',deferred=True)
t=table('condition_bank_rules','조건별 은행 선호','consultation','은행 제외·선호·필수 조건을 금융회사 FK로 연결', '''
PK,FK|조건 버전|condition_version_id|BIGINT||버전마다 독립된 은행 규칙
PK,FK|금융회사|institution_id|BIGINT||같은 은행에 상충하는 규칙 하나만
|규칙|rule_type|VARCHAR(12)||EXCLUDE / PREFER / REQUIRE
''',checks=[statuses('rule_type','EXCLUDE','PREFER','REQUIRE')],notes=['A은행 재포함은 새 조건 버전에서 해당 EXCLUDE 행을 빼는 동작이다. 나머지 금액·기간·은행 규칙은 복사해 유지하며 과거 버전은 수정하지 않는다.'])
fk(t,'condition_version_id','condition_versions',delete='CASCADE');fk(t,'institution_id','institutions')
t=table('condition_proposals','미확정 조건 제안','consultation','AI의 조건 변경 제안; 현재 조건을 덮어쓰지 않음', '''
PK|제안 ID|id|BIGINT|IDENTITY|질문·확인 대상
FK|상담|consultation_id|BIGINT||소유권 기준
FK?|기준 조건|base_condition_id|BIGINT||같은 상담; 첫 요청은 NULL 가능
FK|요청 메시지|request_message_id|BIGINT||같은 상담의 사용자 입력
|제안 스키마|schema_version|TEXT||허용 변경 연산 스키마
|변경 제안|proposed_patch|JSONB||추가·변경·해제; 서버가 적용 가능한 연산만
|상태|status|VARCHAR(16)|'PENDING'|PENDING / APPLIED / REJECTED / SUPERSEDED
FK?|적용된 조건|applied_condition_id|BIGINT||반영된 새 버전; 같은 상담만
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|생성
?|만료 시각|expires_at|TIMESTAMPTZ||시간 경과만으로 자동 상태 변경되지는 않음
''',unique=['id, consultation_id'],checks=[object_check('proposed_patch'),statuses('status','PENDING','APPLIED','REJECTED','SUPERSEDED'),"(status = 'APPLIED') = (applied_condition_id IS NOT NULL)",'expires_at IS NULL OR expires_at > created_at'],indexes=["UNIQUE (consultation_id) WHERE status = 'PENDING'"],notes=['초기 구현은 상담당 진행 중 제안 하나. 새 요청 시 기존 제안을 확인·대체한다. applied_condition_id의 생성 근거와 기준 버전 최신성은 서버 트랜잭션에서 검사한다.'])
fk(t,'consultation_id','consultations',delete='CASCADE')
fk(t,'base_condition_id,consultation_id','condition_versions','id,consultation_id',delete='NO ACTION',deferred=True)
fk(t,'request_message_id,consultation_id','consultation_messages','id,consultation_id',delete='NO ACTION',deferred=True)
fk(t,'applied_condition_id,consultation_id','condition_versions','id,consultation_id',delete='NO ACTION',deferred=True)
t=table('clarification_questions','확인 질문','consultation','질문·선택지와 사용자 답변을 같은 상담에서 연결', '''
PK|질문 ID|id|BIGINT|IDENTITY|화면에서 답변 시 돌려줄 질문 식별자
FK|상담|consultation_id|BIGINT||소유 상담
FK|조건 제안|proposal_id|BIGINT||질문이 확인하려는 제안
FK|질문 메시지|question_message_id|BIGINT||ASSISTANT 메시지
|대상 항목|target_fields|JSONB|'[]'::jsonb|조건 스키마 필드 경로 목록
|선택지|choices_json|JSONB|'[]'::jsonb|value·label 구조; 자유 입력도 허용
|상태|status|VARCHAR(16)|'PENDING'|PENDING / ANSWERED / CANCELLED
FK?|답변 메시지|answer_message_id|BIGINT||같은 상담의 USER 메시지
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|질문 생성
?|답변 시각|answered_at|TIMESTAMPTZ||답변 후 기록
''',unique=['question_message_id'],checks=[statuses('status','PENDING','ANSWERED','CANCELLED'),"jsonb_typeof(target_fields) = 'array'","jsonb_typeof(choices_json) = 'array'","(status = 'ANSWERED') = (answer_message_id IS NOT NULL AND answered_at IS NOT NULL)","status = 'ANSWERED' OR (answer_message_id IS NULL AND answered_at IS NULL)"],indexes=["UNIQUE (consultation_id) WHERE status = 'PENDING'"],notes=['초기 구현은 질문 하나에서 필요한 항목을 묶어 묻는다. 질문·답변 발화자와 선택값 소속, 질문이 여전히 유효한지는 서버 검사다.'])
fk(t,'consultation_id','consultations',delete='CASCADE')
fk(t,'proposal_id,consultation_id','condition_proposals','id,consultation_id',delete='NO ACTION',deferred=True)
fk(t,'question_message_id,consultation_id','consultation_messages','id,consultation_id',delete='NO ACTION',deferred=True)
fk(t,'answer_message_id,consultation_id','consultation_messages','id,consultation_id',delete='NO ACTION',deferred=True)

t=table('recommendations','추천 실행','recommendation','0건·실패까지 기록하는 조건 기반 비교 실행', '''
PK|추천 실행 ID|id|BIGINT|IDENTITY|이력 상세 식별자
FK|상담|consultation_id|BIGINT||소유 상담
FK|사용 조건|condition_version_id|BIGINT||같은 상담의 불변 조건 버전
FK?|직전 추천|previous_recommendation_id|BIGINT||같은 상담의 비교 기준 실행
|실행 상태|status|VARCHAR(24)|'RUNNING'|RUNNING / COMPLETED / NO_MATCH / FAILED
|입력 스냅샷|input_snapshot|JSONB||실제 사용 조건·프로필을 포함; 회원 삭제 대상
|계산·추천 규칙 버전|algorithm_version|TEXT||필터·정렬·계산의 재현 근거
?|해석 모델|interpretation_model|TEXT||해석 호출 생략 시 NULL
?|설명 모델|explanation_model|TEXT||정형 설명만 사용 시 NULL
|프롬프트 버전|prompt_version|TEXT||생성·검토 지침 버전
|설명 방식|explanation_mode|VARCHAR(20)|'RAG'|RAG / TEMPLATE
|설명 검사 상태|explanation_status|VARCHAR(24)|'NOT_CHECKED'|NOT_CHECKED / CHECKS_PASSED / NEEDS_REVIEW / FALLBACK
?|최종 안내|final_message|TEXT||추천 요약 또는 0건 안내; 자유문장 완전 검증 보장 아님
|후보 수|candidate_count|INTEGER|0|필터 통과 수; 실제 표시 수와 구분
|AI 사용량|ai_usage_json|JSONB|'{}'::jsonb|해석·설명·검토별 실제 usage·비용; 비밀키/전체 추론 금지
|검사 내역|check_report|JSONB|'{}'::jsonb|수치·근거 연결 검사와 모델/사람 검토를 구분
?|실패 코드|error_code|TEXT||검색 0건과 실행 실패 구분
|실행 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|추천 시작
?|종료 시각|completed_at|TIMESTAMPTZ||완료·0건·실패 시
''',unique=['id, consultation_id'],checks=[statuses('status','RUNNING','COMPLETED','NO_MATCH','FAILED'),statuses('explanation_mode','RAG','TEMPLATE'),statuses('explanation_status','NOT_CHECKED','CHECKS_PASSED','NEEDS_REVIEW','FALLBACK'),'candidate_count >= 0',"status <> 'NO_MATCH' OR candidate_count = 0", "status <> 'COMPLETED' OR candidate_count > 0", "status = 'RUNNING' OR completed_at IS NOT NULL",object_check('input_snapshot'),object_check('ai_usage_json'),object_check('check_report'),'previous_recommendation_id IS NULL OR previous_recommendation_id <> id'],indexes=['(consultation_id, created_at DESC)'],notes=['완료 실행은 덮어쓰지 않는다. 이력 조회에 AI를 재호출하지 않는다. 새 추천은 새 행으로 저장하며 최신성·실제 가입 가능은 별도다.'])
fk(t,'consultation_id','consultations',delete='CASCADE')
fk(t,'condition_version_id,consultation_id','condition_versions','id,consultation_id',delete='NO ACTION',deferred=True)
fk(t,'previous_recommendation_id,consultation_id','recommendations','id,consultation_id',delete='NO ACTION',deferred=True)
t=table('recommendation_sources','추천에 사용한 수집본','recommendation','여러 수집 범위·0건 추천에도 당시 검색 대상 수집본 보존', '''
PK,FK|추천 실행|recommendation_id|BIGINT||회원 추천과 함께 삭제
PK,FK|수집 범위|scope_id|BIGINT||검색에 사용한 범위
FK|수집 실행|run_id|BIGINT||같은 범위의 승인된 공개 수집본
''',unique=['recommendation_id, run_id'],notes=['run_id가 SUCCEEDED/PUBLISHED이고 실행 시 사용한 조건의 상품군에 맞는지는 서버가 확인한다. 0건이어도 검색 범위와 수집본을 남긴다.'])
fk(t,'recommendation_id','recommendations',delete='CASCADE')
fk(t,'run_id,scope_id','collection_runs','id,scope_id')
t=table('recommendation_items','추천 후보','recommendation','표시 후보와 당시 금리·조건·계산·추천 이유', '''
PK|후보 ID|id|BIGINT|IDENTITY|상품 선택·상세 연결 기준
FK|추천 실행|recommendation_id|BIGINT||추천 삭제 시 함께 삭제
FK|사용 수집 실행|collection_run_id|BIGINT||이 추천에 기록된 수집본
FK|상품|product_id|BIGINT||해당 수집본에서 관측한 상품
FK|상품 버전|product_version_id|BIGINT||당시 원문·조건 버전
FK|옵션|option_id|BIGINT||같은 상품 버전의 옵션만 허용
FK?|사용 정제 결과|normalization_id|BIGINT||같은 상품 버전에 연결된 정제 결과
UQ|순위|rank_no|INTEGER||추천 실행 안에서 유일
|상품 스냅샷|product_snapshot|JSONB||표시 이름·당시 금리·기간·상태 등
|계산 결과|calculation_json|JSONB||예상 이자·상환 시나리오; 없는 값을 생성하지 않음
|계산 가정|assumptions_json|JSONB||원금·기간·금리 출처·세금·누락 비용 등
|서버 비교 근거|rule_evidence_json|JSONB||실제로 성립한 근거·비교 범위
|후보 그룹|candidate_group|VARCHAR(24)||CURRENT_MATCH / NEEDS_CONFIRMATION
|표시 명세 버전|presentation_version|TEXT||recommendation-presentation-v1
|당시 표시 결과|presentation_snapshot|JSONB||금리 구성·미확인 안내·선택 질문; 과거 조회의 기준
?|최종 추천 이유|reason_text|TEXT||표시한 설명; 참조 근거는 별도 표
''',unique=['recommendation_id, rank_no','recommendation_id, option_id','id, recommendation_id, product_version_id','id, recommendation_id'],checks=['rank_no > 0',object_check('product_snapshot'),object_check('calculation_json'),object_check('assumptions_json'),object_check('rule_evidence_json'),statuses('candidate_group','CURRENT_MATCH','NEEDS_CONFIRMATION'),object_check('presentation_snapshot'),"presentation_snapshot ?& ARRAY['rate_breakdown','unconfirmed_conditions','follow_up_prompts']","jsonb_typeof(presentation_snapshot->'rate_breakdown') = 'object'","jsonb_typeof(presentation_snapshot->'unconfirmed_conditions') = 'array'","jsonb_typeof(presentation_snapshot->'follow_up_prompts') = 'array'"])
fk(t,'recommendation_id','recommendations',delete='CASCADE')
fk(t,'recommendation_id,collection_run_id','recommendation_sources','recommendation_id,run_id',delete='NO ACTION',deferred=True)
fk(t,'collection_run_id,product_id,product_version_id','collection_observations','run_id,product_id,product_version_id')
fk(t,'option_id,product_version_id','product_options','id,product_version_id')
fk(t,'product_version_id,normalization_id','product_normalizations','product_version_id,normalization_id')
t=table('retrieval_evidence','실행별 검색 근거','recommendation','모델에 실제 전달한 근거 구절과 검색 순서 보존', '''
PK|검색 근거 ID|id|BIGINT|IDENTITY|모델에 제공하는 근거 식별자
FK|추천 실행|recommendation_id|BIGINT||후보와 같은 실행
FK|추천 후보|item_id|BIGINT||후보별 상품 버전 제한
FK|상품 버전|product_version_id|BIGINT||후보와 문단의 버전 동일 보장
FK|원문 구간|chunk_id|BIGINT||rag_chunks 참조
|검색 순서|retrieval_rank|INTEGER||후보별 검색 순위
?|검색 점수|retrieval_score|NUMERIC(12,8)||검색기별 의미가 달라 0~1로 강제하지 않음
|전달한 원문|text_snapshot|TEXT||실제로 모델에 전달한 구절; 사용자 입력 추가 금지
|검색 시각|retrieved_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|현재·과거 근거 구분
''',unique=['recommendation_id, item_id, chunk_id','id, recommendation_id, item_id'],checks=['retrieval_rank > 0'],notes=['FK와 구절 존재 확인은 해당 설명을 의미적으로 뒷받침한다는 보장이 아니다. 출처 승인·본문 적용 범위·문단 누락은 별도 검사·평가한다.'])
fk(t,'item_id,recommendation_id,product_version_id','recommendation_items','id,recommendation_id,product_version_id',delete='CASCADE')
fk(t,'chunk_id,product_version_id','rag_chunks','id,product_version_id')
t=table('recommendation_claims','추천 설명의 주장','recommendation','설명 문장별 근거·수치·검사 결과를 구분', '''
PK|주장 ID|id|BIGINT|IDENTITY|문장 또는 독립 주장 단위
FK|추천 실행|recommendation_id|BIGINT||같은 후보·근거로 연결
FK|추천 후보|item_id|BIGINT||해당 후보의 주장
UQ|주장 순서|claim_no|INTEGER||후보 내 순서
|주장 종류|claim_type|VARCHAR(16)||DOCUMENT / COMPUTED
|설명 내용|claim_text|TEXT||AI 초안 또는 실제 표시 문장
?|계산 근거 키|computed_fact_key|TEXT||서버 근거 코드; DOCUMENT이면 NULL
|코드 검사|rule_check_status|VARCHAR(16)|'NOT_CHECKED'|NOT_CHECKED / PASSED / FAILED
|모델 검토|model_review_status|VARCHAR(20)|'NOT_REVIEWED'|NOT_REVIEWED / SUPPORTED / CONTRADICTED / INSUFFICIENT
|사람 검토|human_review_status|VARCHAR(20)|'NOT_REVIEWED'|NOT_REVIEWED / APPROVED / REJECTED
|검토 내역|review_report|JSONB|'{}'::jsonb|검토 주체·기준·시각·사유
''',unique=['item_id, claim_no','id, recommendation_id, item_id'],checks=['claim_no > 0',statuses('claim_type','DOCUMENT','COMPUTED'),statuses('rule_check_status','NOT_CHECKED','PASSED','FAILED'),statuses('model_review_status','NOT_REVIEWED','SUPPORTED','CONTRADICTED','INSUFFICIENT'),statuses('human_review_status','NOT_REVIEWED','APPROVED','REJECTED'),"(claim_type = 'COMPUTED') = (computed_fact_key IS NOT NULL)",object_check('review_report')],notes=['DOCUMENT 주장의 인용 유무·뜻의 적합성과 COMPUTED 코드가 실제 성립하는지는 서버/평가 규칙으로 확인한다. 단일 truth_verified 플래그를 두지 않는다.'])
fk(t,'item_id,recommendation_id','recommendation_items','id,recommendation_id',delete='CASCADE')
t=table('claim_evidence','주장과 원문 근거 연결','recommendation','주장별 여러 근거와 같은 추천·후보 소속 강제', '''
PK,FK|주장|claim_id|BIGINT||recommendation_claims 참조
PK,FK|검색 근거|evidence_id|BIGINT||retrieval_evidence 참조
FK|추천 실행|recommendation_id|BIGINT||두 부모의 실행과 동일
FK|추천 후보|item_id|BIGINT||두 부모의 후보와 동일
''',notes=['두 복합 FK가 다른 사용자·실행·상품의 근거를 붙이는 것을 방지한다. 의미적 지지 여부는 별도이며 문서 주장이 자동 공개되기 전 근거 연결 정책을 검사한다.'])
fk(t,'claim_id,recommendation_id,item_id','recommendation_claims','id,recommendation_id,item_id',delete='CASCADE')
fk(t,'evidence_id,recommendation_id,item_id','retrieval_evidence','id,recommendation_id,item_id',delete='CASCADE')
