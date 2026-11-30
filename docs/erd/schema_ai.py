"""Public normalization results and versioned retrieval corpus."""
t=table('normalization_results','AI 문장 정제 실행','ai','공개 상품 문장만 처리한 정제 결과와 비용·검사 기록', '''
PK|정제 실행 ID|id|BIGINT|IDENTITY|재시도 이력 별도 행
UQ|정제 입력 해시|input_hash|CHAR(64)||문장+은행·상품군·참조 맥락의 해시
|정제 입력|input_payload|JSONB||개인 상담을 넣지 않는 공개 입력
UQ|정책 버전|policy_version|TEXT||분류·재처리 규칙
UQ|출력 구조 버전|schema_version|TEXT||조건 JSON 스키마 버전
UQ|모델 버전|model_key|TEXT||가능하면 모델 스냅샷 고정
UQ|시도 번호|attempt_no|INTEGER|1|같은 설정의 정제 재시도
|실행 상태|status|VARCHAR(20)|'QUEUED'|QUEUED / RUNNING / COMPLETED / FAILED
|형식 검사|structure_status|VARCHAR(16)|'NOT_CHECKED'|NOT_CHECKED / PASSED / FAILED
|의미 검토|semantic_status|VARCHAR(20)|'NOT_REVIEWED'|NOT_REVIEWED / APPROVED / REJECTED / NEEDS_REVIEW
?|정제 출력|output_json|JSONB||공통 분류+세부 조건·상한·AND/OR·원문 근거
|검사 내역|validation_report|JSONB|'{}'::jsonb|검사 항목·사람/모델 검토 주체·근거·시각
|입력 토큰|input_tokens|BIGINT|0|실제 usage 기록
|출력 토큰|output_tokens|BIGINT|0|추론 포함 여부는 제공자 usage 정의에 따름
|추론 토큰|reasoning_tokens|BIGINT|0|출력에 포함된 경우 비용에 중복 합산 금지
?|비용(USD)|cost_usd|NUMERIC(18,8)||적용 단가·계산 근거는 검사 내역에 기록
|생성 시각|created_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|큐 등록 시각
?|완료 시각|completed_at|TIMESTAMPTZ||성공·실패 종료
''',unique=['input_hash, policy_version, schema_version, model_key, attempt_no'],checks=['attempt_no > 0',object_check('input_payload'),object_check('validation_report'),statuses('status','QUEUED','RUNNING','COMPLETED','FAILED'),statuses('structure_status','NOT_CHECKED','PASSED','FAILED'),statuses('semantic_status','NOT_REVIEWED','APPROVED','REJECTED','NEEDS_REVIEW'),'input_tokens >= 0 AND output_tokens >= 0 AND reasoning_tokens >= 0','cost_usd IS NULL OR cost_usd >= 0',"status <> 'COMPLETED' OR (output_json IS NOT NULL AND completed_at IS NOT NULL)","semantic_status <> 'APPROVED' OR (status = 'COMPLETED' AND structure_status = 'PASSED')"],indexes=["(input_hash, policy_version, schema_version, model_key) WHERE status = 'COMPLETED' AND structure_status = 'PASSED'"],notes=['APPROVED은 정해진 검토 기준 통과이지 실제 가입 가능·절대적 사실성 보장이 아니다. 자동 모델 판정과 사람 검토를 validation_report에서 구분한다.'])
t=table('product_normalizations','버전과 정제 결과 연결','ai','변경 없는 문장 정제 결과를 여러 공시 버전에 재사용', '''
PK,FK|상품 버전|product_version_id|BIGINT||현재 원문 버전과 연결
PK|정제 필드 묶음|field_group|VARCHAR(40)||TERMS_ALL 등 스키마에서 정의
PK,FK|정제 실행|normalization_id|BIGINT||새 정제 버전도 별도 연결 행으로 보존
|현재 사용|is_current|BOOLEAN|false|필드 묶음별 현재 승인 연결 하나
|연결 시각|linked_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|현재 원문·맥락 일치 확인 후 기록
''',unique=['product_version_id, normalization_id'],indexes=["UNIQUE (product_version_id, field_group) WHERE is_current"],notes=['FK는 존재만 검사한다. 입력 해시·출처·현재 문장 맥락·정책/스키마 버전 일치와 승인 상태는 연결 전에 서버가 검사한다. 금리 변경 시 계산은 다시 한다. 새 정제 연결을 현재로 전환할 때 기존 연결을 삭제하지 않아 과거 추천 FK를 보존한다.'])
fk(t,'product_version_id','product_versions');fk(t,'normalization_id','normalization_results')
t=table('rag_documents','상품 버전별 근거 문서','ai','공시 원문 및 실제 확보한 공식 설명서의 불변 버전', '''
PK|근거 문서 ID|id|BIGINT|IDENTITY|검색·인용의 출처
FK|상품 버전|product_version_id|BIGINT||다른 상품·오래된 조건 혼합 방지
UQ|문서 키|document_key|TEXT||출처 내 문서·필드 집합 식별
|출처 종류|source_kind|VARCHAR(24)||FINLIFE / FSS_PENSION / BANK_OFFICIAL
|출처 위치|source_locator|TEXT||공식 URL 또는 API·필드 경로; 인증키 제외
?|원천 문서 버전|source_version|TEXT||외부 개정일·버전 표기
UQ|내용 해시|content_hash|CHAR(64)||문서 내용 변경 추적
|원문 텍스트|content_text|TEXT||AI 요약으로 원문을 대체하지 않음
?|적용 기준일|effective_on|DATE||출처가 명시한 경우; 수집일과 구분
|출처 확인|verification_status|VARCHAR(16)|'UNVERIFIED'|UNVERIFIED / VERIFIED / REJECTED
|검색 준비 상태|index_status|VARCHAR(16)|'PENDING'|PENDING / READY / FAILED / ARCHIVED
|확보 시각|acquired_at|TIMESTAMPTZ|CURRENT_TIMESTAMP|수집 또는 확인 시각
''',unique=['product_version_id, document_key, content_hash','id, product_version_id'],checks=[statuses('source_kind','FINLIFE','FSS_PENSION','BANK_OFFICIAL'),statuses('verification_status','UNVERIFIED','VERIFIED','REJECTED'),statuses('index_status','PENDING','READY','FAILED','ARCHIVED')],notes=['같은 은행 문서라도 해당 상품 버전의 적용 여부를 검토한다. 출처 확인과 문장 전체 사실 검사는 다르다. 구버전 문서를 덮어쓰지 않는다.'])
fk(t,'product_version_id','product_versions')
t=table('rag_chunks','근거 문단','ai','검색 가능한 원문 구간과 외부 인덱스 참조', '''
PK|근거 구간 ID|id|BIGINT|IDENTITY|생성문 근거 ID로 사용
FK|문서|document_id|BIGINT||rag_documents와 버전 복합 참조
FK|상품 버전|product_version_id|BIGINT||문서의 상품 버전과 일치
UQ|구간 순서|chunk_no|INTEGER||문서 내 순서
UQ|분할 기준 버전|chunker_version|TEXT||분할 기준 변경 시 별도 구간
|원문 구절|chunk_text|TEXT||상한·예외를 문맥과 함께 보존
|구간 해시|content_hash|CHAR(64)||원문 재사용 판단
?|시작 위치|start_offset|INTEGER||문서 문자 위치; 단위는 스키마에서 고정
?|종료 위치|end_offset|INTEGER||끝 위치는 미포함
?|임베딩 모델|embedding_model|TEXT||의미 검색을 쓰는 경우만
?|외부 인덱스 키|external_index_key|TEXT||벡터 DB는 미정; 단순 DB 검색이면 NULL
''',unique=['document_id, chunker_version, chunk_no','id, product_version_id'],checks=['chunk_no > 0',"length(chunk_text) > 0",'(start_offset IS NULL AND end_offset IS NULL) OR (start_offset IS NOT NULL AND end_offset IS NOT NULL AND start_offset >= 0 AND end_offset > start_offset)'],notes=['벡터 차원·확장은 아직 도입하지 않는다. 원문 구간/외부 인덱스 일치와 검색 완료 여부는 수집 파이프라인에서 확인한다.'])
fk(t,'document_id,product_version_id','rag_documents','id,product_version_id')
