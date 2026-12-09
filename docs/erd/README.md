# ERD 산출물 안내

2026-12-07 기준 데이터 설계안. **40개 테이블, 382개 컬럼, 64개 외래키**를 정의했다. PostgreSQL 19를 참조했으며 실제 서비스 DB로 채택하거나 배포하지 않았다. 연금 3개 테이블은 확장 설계다. 로그인은 **OAuth/OIDC 소셜 로그인 전용** 가정이며 [로그인 변경 설계](OAuth_로그인_설계.md)에 상세 이유와 흐름을 정리했다.

처음 읽는다면 [테이블 역할·컬럼과 시스템 행동 해설](../../study/테이블과_시스템행동_해설.md)에서 적금 추천 예제와 37개 테이블·340개 컬럼의 저장/사용 단계를 확인한다(2026-11-29 추가). 이 학습 해설은 변경 전 37개 테이블 기준이다. 신규 조건 저장 구조는 [조건 판정 계약](../조건_판정_저장_계약.md)을 먼저 확인한다. 그다음 [컬럼·제약조건 전체 설계서](ERD_설계서.md)를 읽는다. [전체 FK 연결선 SVG](07-full-relations.svg)는 확대·편집용이고, [전체 PNG](07-full-relations.png)는 미리보기용이다. [SQL DDL](schema.sql)에서 실제 CREATE TABLE·FK·UNIQUE·CHECK·인덱스 정의를 확인할 수 있다.

![표 형식 예시](08-user-example.png)

| 영역 | 테이블 수 | 한글 컬럼·설명 포함 표 이미지 | 실제 관계선 SVG |
|---|---:|---|---|
| 수집 범위·실행·페이지 | 3 | [PNG](01-collection.png) | [SVG](01-collection.relations.svg) |
| 금융회사·상품·버전·옵션·상태·채널 | 7 | [PNG](02-catalog.png) | [SVG](02-catalog.relations.svg) |
| 상품군별 조건·금리·연금 확장 | 8 | [PNG](03-terms.png) | [SVG](03-terms.relations.svg) |
| AI 정제·RAG·상품 조건·검토 | 6 | [PNG](04-ai-rag.png) | [SVG](04-ai-rag.relations.svg) |
| 회원·OAuth 계정·상담·조건·은행 규칙·질문 | 9 | [PNG](05-consultation.png) | [SVG](05-consultation.relations.svg) |
| 추천 실행·수집본·후보·조건 판정·주장·인용 | 7 | [PNG](06-recommendation.png) | [SVG](06-recommendation.relations.svg) |

표 이미지에는 PK/FK/UQ, 한글명, 컬럼, 자료형, NULL 허용, 기본값, 설명을 담았다. 각 표 아래에는 정확한 복합 UNIQUE와 FK 삭제 정책을 적었다. CHECK 전체 식·인덱스·삭제/공개 트랜잭션은 설계서에 정리했다. 관계선 그림은 영문 컬럼과 자료형으로 압축해 표현하며, NN은 NOT NULL이다.

## 주요 설계

- 회원 삭제는 외부 로그인 계정과 상담 이하 개인 데이터에 CASCADE를 적용하고 공통 로그인 제공자·상품·정제·RAG 원문은 유지한다.
- 소셜 계정은 제공자와 고유 ID로 식별한다. 자체 비밀번호를 저장하지 않으며, 이메일은 선택 정보·중복 허용으로 바꾸고 자동 계정 병합에 쓰지 않는다.
- 상품이 사라지면 범위별 ABSENT 처리하고, 물리 삭제와 과거 추천 변경은 하지 않는다.
- 상품 조건·옵션·사용자 확정 조건은 버전으로 남긴다. AI 제안과 대기 질문은 확정 조건과 분리한다.
- 복합 FK로 다른 상담의 조건이나 다른 상품 버전의 근거가 붙는 것을 제한한다.
- RAG 원문·사용 구절·주장 연결을 보존한다. 코드 검사·모델 검토·사람 검토는 서로 다른 상태다.
- DB가 보장하지 않는 상품 식별키의 의미·수집 완전성·JSON 세부 구조·AI 설명의 사실성은 설계서의 별도 검사 항목으로 구분했다.

## 검증

[검증 결과 JSON](validation-results.json)에 PGlite 0.6.0의 메모리 PostgreSQL 19.0에서 수행한 35개 제약·연결 시나리오 검사 결과를 기록했다. 모든 테이블·외래키·인덱스 생성, 외부 계정 중복·잘못된 참조 거부, 상품 미등재 시 이력 보존, 회원 CASCADE 삭제와 공시·다른 회원 연결 보존을 확인했다. 추가 검사에서는 상품 조건·검토 소속, 미래 혜택의 적용 거부, 표시 스냅샷 필수 구조, 후속 검토와 과거 표시 분리, 개인 판정 삭제·공통 검토 보존을 확인했다. 결과의 불변성을 DB 트리거로 강제하거나 서버의 실제 처리 흐름을 검증한 것은 아니다. 독립 운영 PostgreSQL 서버 배포·실제 OAuth 로그인/토큰 검증·금융 API 수집·애플리케이션 권한·동시성·AI 정확도 검증은 포함하지 않는다.

## 수정·재생성

원본 메타데이터는 `schema_public.py`, `schema_ai.py`, `schema_private.py`, `schema_conditions.py`다. 생성 파일만 따로 고치면 재생성 때 덮어써지므로 원본을 수정한다.

```powershell
python docs/erd/build_erd.py
./docs/erd/render_erd.ps1
```

관계선·SQL 동작 검사는 별도 임시 폴더의 도구를 인자로 받는다. 프로젝트 패키지 의존성으로 설치하지 않았다. 필요한 패키지는 `@viz-js/viz`, `@resvg/resvg-js`, `@electric-sql/pglite`이며 아래 경로는 실제 임시 폴더의 node_modules로 바꾼다.

```powershell
node docs/erd/render_relations.cjs C:/path/to/temporary/node_modules
node docs/erd/rasterize_relations.cjs C:/path/to/temporary/node_modules
node docs/erd/validate_schema.cjs C:/path/to/temporary/node_modules
python docs/erd/validate_artifacts.py
python docs/erd/validate_api_examples.py
```
