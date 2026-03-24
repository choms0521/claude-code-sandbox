# CI/CD 및 GitHub 자동화

## 개요

Claude Code 저장소는 GitHub Actions 워크플로우, TypeScript/Bun 스크립트, Claude Code Action을 조합하여 이슈 트리아지, 중복 감지, 수명주기 관리를 자동화한다.

## 워크플로우 아키텍처

```
┌──────────────────────────────────────────────────────┐
│                   이벤트 기반 트리거                     │
├───────────────┬──────────────┬───────────────────────┤
│ 이슈 이벤트    │ PR 이벤트     │ 스케줄 (cron)          │
│ - opened      │ - opened     │ - sweep (2회/일)       │
│ - commented   │ - commented  │ - auto-close (1회/일)  │
│ - labeled     │ - modified   │ - lock (1회/일)        │
│ - closed      │              │                       │
├───────────────┴──────────────┴───────────────────────┤
│                                                      │
│  ┌─── Claude AI 워크플로우 ────┐                      │
│  │ claude.yml         @claude 멘션 응답               │
│  │ claude-issue-triage.yml  이슈 자동 트리아지          │
│  │ claude-dedupe-issues.yml 중복 감지                  │
│  └─────────────────────────────┘                      │
│                                                      │
│  ┌─── 수명주기 관리 ──────────┐                        │
│  │ sweep.yml          비활성 이슈 stale/close         │
│  │ auto-close-duplicates.yml 중복 자동 닫기            │
│  │ lock-closed-issues.yml    닫힌 이슈 잠금            │
│  │ issue-lifecycle-comment.yml 라벨 알림               │
│  │ remove-autoclose-label.yml 활동 시 라벨 제거        │
│  └─────────────────────────────┘                      │
│                                                      │
│  ┌─── 분석 및 보안 ──────────┐                         │
│  │ log-issue-events.yml    Statsig 로깅               │
│  │ issue-opened-dispatch.yml 외부 웹훅                 │
│  │ non-write-users-check.yml 권한 에스컬레이션 감지     │
│  └─────────────────────────────┘                      │
└──────────────────────────────────────────────────────┘
```

## Claude AI 통합 워크플로우

### claude.yml - @claude 멘션 응답

- **트리거**: 이슈/PR에서 `@claude` 멘션
- **모델**: Claude Sonnet 4.5
- **액션**: `anthropics/claude-code-action@v1`
- **권한**: contents, pull-requests, issues (read-only) + id-token write

### claude-issue-triage.yml - 이슈 트리아지

- **트리거**: 이슈 생성/댓글
- **모델**: Claude Opus 4.6 (고급 추론)
- **커맨드**: `/triage-issue` 슬래시 커맨드
- **권한**: issues write (라벨링/트리아지)

### claude-dedupe-issues.yml - 중복 감지

- **트리거**: 이슈 생성 또는 수동 디스패치
- **모델**: Claude Sonnet 4.5
- **커맨드**: `/dedupe` 슬래시 커맨드
- **분석**: Statsig에 중복 감지 이벤트 로깅

## 이슈 수명주기 관리

### 라벨 기반 타임아웃

| 라벨 | 타임아웃 | 설명 |
|------|---------|------|
| `invalid` | 3일 | 유효하지 않은 이슈 |
| `needs-repro` | 7일 | 재현 방법 필요 |
| `needs-info` | 7일 | 추가 정보 필요 |
| `stale` | 14일 | 비활성 이슈 |
| `autoclose` | 14일 | 자동 닫기 예정 |

### sweep.yml - 비활성 이슈 관리

**스케줄**: 매일 2회 (10:00, 22:00 UTC)

```
동작 흐름:
1. 7일 비활성 이슈 → "stale" 라벨 부착
2. 타임아웃 초과 이슈 → 자동 닫기

스마트 필터링:
- 담당자 있는 이슈 → 건너뜀
- 10+ 업보트 이슈 → 건너뜀
- 라벨 후 사람이 댓글 → 건너뜀
- 잠긴 이슈 → 건너뜀
```

### auto-close-duplicates.yml - 중복 자동 닫기

**스케줄**: 매일 1회 (09:00 UTC)

```
동작 흐름:
1. "Found X possible duplicate" 댓글이 있는 이슈 검색
2. 댓글이 3일 이상 경과 확인 (대응 시간 보장)
3. 댓글 후 활동 없음 확인
4. 작성자 👎 반응 없음 확인
5. 중복 라벨 + 닫기 댓글 → 자동 닫기
```

### lock-closed-issues.yml - 닫힌 이슈 잠금

**스케줄**: 매일 1회 (14:00 UTC)

```
동작 흐름:
1. 7일 이상 비활성 닫힌 이슈 검색
2. 잠금 알림 댓글 게시
3. "resolved" 사유로 이슈 잠금
```

## 자동화 스크립트

### TypeScript/Bun 스크립트

| 스크립트 | 용도 |
|---------|------|
| `sweep.ts` | stale 라벨링 + 만료 이슈 닫기 |
| `auto-close-duplicates.ts` | 중복 이슈 자동 닫기 |
| `backfill-duplicate-comments.ts` | 과거 이슈 중복 감지 소급 적용 |
| `lifecycle-comment.ts` | 라벨 부착 시 알림 댓글 |
| `issue-lifecycle.ts` | 수명주기 정책 설정 (단일 진실 소스) |

### 셸 스크립트

| 스크립트 | 용도 |
|---------|------|
| `gh.sh` | 안전한 GitHub CLI 래퍼 (허용 명령만) |
| `comment-on-duplicates.sh` | 중복 댓글 게시 (최대 3개) |
| `edit-issue-labels.sh` | 라벨 추가/제거 (유효성 검증) |

### gh.sh 보안 래퍼

```bash
# 허용 명령만 실행
허용: issue view, issue list, search issues, label list
허용 플래그: --comments, --state, --limit, --label

# 차단
- 교차 저장소 검색 (repo:, org:, user: 한정자)
- 숫자가 아닌 이슈 번호
- 허용되지 않은 명령/플래그
```

## 분석 및 모니터링

### Statsig 통합

```
로깅 이벤트:
- 이슈 생성/닫기
- 중복 감지
- 데이터: 이슈 번호, 저장소, 제목, 작성자, 타임스탬프
```

### 외부 웹훅

```
이슈 생성 시 → 외부 저장소로 디스패치
이벤트: issue_opened
페이로드: URL, 번호, 제목
```

## 워크플로우 실행 스케줄

| 워크플로우 | 스케줄 | 빈도 |
|-----------|--------|------|
| sweep | 10:00, 22:00 UTC | 2회/일 |
| auto-close-duplicates | 09:00 UTC | 1회/일 |
| lock-closed-issues | 14:00 UTC | 1회/일 |
| claude.yml | @claude 멘션 시 | 이벤트 기반 |
| issue-triage | 이슈 생성/댓글 시 | 이벤트 기반 |
| dedupe | 이슈 생성/디스패치 시 | 이벤트 기반 |
| log-issue-events | 이슈 생성/닫기 시 | 이벤트 기반 |

## 필요 시크릿

| 시크릿 | 용도 |
|--------|------|
| `ANTHROPIC_API_KEY` | Claude AI API 인증 |
| `GITHUB_TOKEN` | GitHub Actions 기본 토큰 |
| `STATSIG_API_KEY` | 분석 서비스 인증 |
| `ISSUE_OPENED_DISPATCH_TARGET_REPO` | 외부 웹훅 대상 |
| `ISSUE_OPENED_DISPATCH_TOKEN` | 외부 디스패치 인증 |

## 보안 워크플로우

### non-write-users-check.yml

```
트리거: .github/ 워크플로우 수정하는 PR
검사: allowed_non_write_users 추가 여부
동작: 보안 경고 PR 댓글 게시
목적: 권한 에스컬레이션 취약점 방지
```
