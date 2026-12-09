"""Condition records, public review history and private evaluation snapshots."""
t=table('product_conditions','정제된 상품 조건','ai','상품 버전·정제 실행별 불변 조건; 미지원 조건도 원문으로 보존', '''
PK|조건 ID|id|BIGINT|IDENTITY|조건 판정과 검토의 참조 대상
FK|상품 버전|product_version_id|BIGINT||원문 소속
FK|정제 실행|normalization_id|BIGINT||해석·모델·정책 버전 추적
UQ|조건 키|condition_key|TEXT||해당 상품 버전·정제 결과 안에서 유일
|조건 역할|condition_role|VARCHAR(20)||ELIGIBILITY / MAINTENANCE / BENEFIT / UNRESOLVED
|조건 시점|timing|VARCHAR(20)||CURRENT / BEFORE_JOIN / AFTER_JOIN / MIXED / EXTERNAL / UNKNOWN
|서버 지원|support_status|VARCHAR(16)||SUPPORTED / UNSUPPORTED / AMBIGUOUS
|원문|source_text|TEXT||생략하지 않은 해당 조건 원문
|원문 위치|source_locator|TEXT||공시 필드 경로 또는 공식 문서 위치
|조건 명세 버전|schema_version|TEXT||condition-definition-v1
|구조화 조건|definition_json|JSONB||원자 조건·결합·혜택·상한; 미지원은 빈 객체 허용
|미처리 사유|unresolved_reasons|JSONB|'[]'::jsonb|미지원·모호함의 사유 코드 목록
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|정제 결과 확정 시점
''',unique=['product_version_id, normalization_id, condition_key','id, product_version_id'],checks=[statuses('condition_role','ELIGIBILITY','MAINTENANCE','BENEFIT','UNRESOLVED'),statuses('timing','CURRENT','BEFORE_JOIN','AFTER_JOIN','MIXED','EXTERNAL','UNKNOWN'),statuses('support_status','SUPPORTED','UNSUPPORTED','AMBIGUOUS'),object_check('definition_json'),"jsonb_typeof(unresolved_reasons) = 'array'","length(btrim(source_text)) > 0","support_status = 'SUPPORTED' OR jsonb_array_length(unresolved_reasons) > 0"],indexes=['(support_status, created_at)'],notes=['공개 상품 정보만 저장하며 개인 상담 정보를 넣지 않는다.','사용된 조건의 의미·원문은 덮어쓰지 않는다. 규칙 개선 시 새 정제 실행과 조건 행을 만들고 과거 참조를 유지한다. 서버 지원 여부는 개인의 충족 여부가 아니다.'])
fk(t,'product_version_id,normalization_id','product_normalizations','product_version_id,normalization_id')

t=table('product_condition_reviews','미지원 상품 조건 검토 이력','ai','AI 보완·자동 검사·사람 후속 검토·규칙 반영을 공개 조건에 연결', '''
PK|검토 ID|id|BIGINT|IDENTITY|검토마다 새 행
FK|조건 ID|product_condition_id|BIGINT||개인 상담이 아닌 공통 상품 조건
FK|상품 버전|product_version_id|BIGINT||조건 소속 검증
|검토 주체|reviewer_kind|VARCHAR(12)||AI / RULE / HUMAN
|처리 상태|status|VARCHAR(20)||PENDING / PASSED / FAILED / NEEDS_REVIEW / RULE_UPDATED
|검토 버전|reviewer_version|TEXT||모델·자동 검사·사람 검토 절차 버전
|해석 내용|interpretation_json|JSONB|'{}'::jsonb|공개 가능한 해석·필요 정보·근거; 내부 추론 제외
|검사 결과|check_report|JSONB|'{}'::jsonb|검사 항목·근거·공개 판단 이유
?|반영 규칙 버전|resolved_rule_version|TEXT||RULE_UPDATED일 때 필수
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|검토 대기 또는 실행
?|완료 시각|completed_at|TIMESTAMPTZ||PENDING 외 필수
''',unique=['id, product_condition_id, product_version_id'],checks=[statuses('reviewer_kind','AI','RULE','HUMAN'),statuses('status','PENDING','PASSED','FAILED','NEEDS_REVIEW','RULE_UPDATED'),object_check('interpretation_json'),object_check('check_report'),"status = 'PENDING' OR completed_at IS NOT NULL","status <> 'RULE_UPDATED' OR resolved_rule_version IS NOT NULL"],indexes=['(status, created_at)','(product_condition_id, created_at DESC)'],notes=['완료된 검토는 새 행으로 후속 기록한다. 특정 검토의 PASSED가 자동 공개나 가입 가능을 뜻하지 않는다. 공개 정책·근거 검사를 함께 만족해야 한다. 알림 채널·재시도·검토 주기는 미선정이다.'])
fk(t,'product_condition_id,product_version_id','product_conditions','id,product_version_id')

t=table('recommendation_condition_evaluations','추천 당시 조건별 판정','recommendation','조건별 조회·검토용 개인 판정; 당시 근거와 안내 보존', '''
PK|판정 ID|id|BIGINT|IDENTITY|API 조건별 참조
FK|추천 실행|recommendation_id|BIGINT||회원 삭제 대상
FK|추천 후보|item_id|BIGINT||같은 추천·상품 버전
FK|상품 버전|product_version_id|BIGINT||조건과 후보 소속 일치
FK|상품 조건|product_condition_id|BIGINT||당시 사용한 불변 조건
FK?|사용 검토|review_id|BIGINT||미지원 조건 보완에 사용한 검토
|개인 충족 상태|result|VARCHAR(20)||MET / NOT_MET / UNKNOWN / FUTURE / UNINTERPRETABLE
|혜택 처리|benefit_status|VARCHAR(20)||APPLIED / EXCLUDED / POTENTIAL / NOT_APPLICABLE
|판정 주체|evaluator_kind|VARCHAR(12)||RULE / AI_ASSISTED
|판정 버전|evaluator_version|TEXT||실행한 규칙·정책 버전
|사유 코드|reason_code|TEXT||MISSING_INPUT / USER_DECLINED 등 조건 계약 참조
|당시 판단 근거|evaluation_snapshot|JSONB||사용자 값·조건 역할·시점·근거 및 당시 공개 검사 결과
|표시 문구|display_text|TEXT||고객에게 보여준 당시 문구
|판정 시각|evaluated_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|새 추천은 새 판정
''',unique=['item_id, product_condition_id','id, item_id'],checks=[statuses('result','MET','NOT_MET','UNKNOWN','FUTURE','UNINTERPRETABLE'),statuses('benefit_status','APPLIED','EXCLUDED','POTENTIAL','NOT_APPLICABLE'),statuses('evaluator_kind','RULE','AI_ASSISTED'),object_check('evaluation_snapshot'),"benefit_status <> 'APPLIED' OR result = 'MET'","evaluator_kind <> 'AI_ASSISTED' OR review_id IS NOT NULL"],notes=['사용자 거절은 EXCLUDED와 USER_DECLINED로 남기며 객관적 미충족으로 바꾸지 않는다. FUTURE는 실행 의향과 달성 실적을 구분한다. 과거 판정과 표시 결과는 재계산·AI 재생성하지 않는다.'])
fk(t,'item_id,recommendation_id,product_version_id','recommendation_items','id,recommendation_id,product_version_id',delete='CASCADE')
fk(t,'product_condition_id,product_version_id','product_conditions','id,product_version_id')
fk(t,'review_id,product_condition_id,product_version_id','product_condition_reviews','id,product_condition_id,product_version_id')
