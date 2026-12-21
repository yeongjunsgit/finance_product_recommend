# 작업 문서 안내

최종 정리: 2026-12-17. 작업 시작은 [인수인계](../handoff/Agent.md) → [현재 기준](프로젝트_현재_기준.md) 순서다. 필요한 분야의 상세 문서만 이어서 읽는다.

| 확인할 내용 | 기준 문서 |
|---|---|
| 범위·확정 방향·미결정 사항 | [현재 기준](프로젝트_현재_기준.md) |
| 사용자 시나리오 원문 | [AI 기반 금융 서비스 기획 문서](<AI 기반 금융 서비스 기획 문서.md>) |
| 행동별 입력·출처·저장 결과, RAG 책임 | [행동별 데이터](서비스_행동별_데이터_출처_처리결과.md) |
| 시스템 경계·내부 책임 | [아키텍처 초안](시스템_컨텍스트_및_논리_아키텍처_초안.md) |
| API URL·요청·가상 응답 | [API 요약](API_요약.md) |
| API 정책·예외·내부 계약·미확정 가정 | [API 상세 초안](API_기초_설계.md) |
| 조건별 판정·미지원 조건 검토·과거 표시 보존 | [조건 판정 저장 계약](조건_판정_저장_계약.md) |
| 테이블·컬럼·제약·DDL·검사 결과 | [ERD 안내](erd/README.md) |
| 사용자 확인을 거친 작업 의도 | [intent](intent/api-summary-and-docs-organization.md) |
| 브랜치 규칙·PR 승인·기존 작업 리뷰 | [Git 및 PR 운영 의도](intent/git-pr-workflow.md) |
| PR 도입 전 6개 커밋의 검토 근거와 개선 후보 | [기존 작업 리뷰](../study/git-pr-baseline-review.md) |
| 로컬 DB 설치·연결 학습 의도 | [Windows PostgreSQL·Spring 연결](intent/local-postgresql-spring-learning.md) |
| 학습 목적 기술 스택 검토 의도 | [React·Spring Boot·PostgreSQL 적합성 검토](intent/learning-stack-fit-review.md) |
| 소규모 실제 운영 기술 검토 의도 | [운영 학습·월 1만~3만 원 기준](intent/small-service-operations-stack-review.md) |
| 문서 변경 경과 | [CHANGELOG](CHANGELOG.md) |

`docs`는 작업 기준, [study](../study/README.md)는 학습·조사 자료, [study/tmp](../study/tmp/README.md)는 이전 초안·보존본이다. API 요약은 상세 초안의 파생 문서이며 정책 원본은 상세 초안이다. 요약에 없는 상세 제약을 생략된 정책으로 해석하지 않는다.

사용자 확인 사항을 우선 적용하되, 문서 충돌이 기능 방향을 바꾸면 확인한다. 이전 초안의 17/20개 테이블이나 연금 검토를 현재 40개 테이블·6개 MVP 상품군의 변경으로 해석하지 않는다. `erd/design_intro.md`, `design_rules.md`, 메타데이터·스크립트·그림은 재생성 의존성이 있어 함께 유지한다.
