# Claude Code - 프로젝트 작동방식

Anthropic 공식 Claude Code 저장소. Claude Code의 플러그인 생태계, 샌드박스 도구, GitHub 자동화 스크립트, 설정 예시를 포함한다.

> Claude Code 코어 런타임은 별도로 배포(npm/Homebrew/installer)되며, 이 저장소는 확장 기능과 도구를 제공한다.

---

## 스펙

| 항목 | 내용 |
|------|------|
| Claude Code 버전 | 2.1.81 (latest) |
| 런타임 | Node.js 18+ |
| Docker 베이스 이미지 | `node:20-slim` (linux/arm64) |
| 컨테이너 도구 | git, curl, jq, ripgrep, ca-certificates |
| 자동화 스크립트 | TypeScript, Bash |
| CI/CD | GitHub Actions (12개 워크플로우) |
| 플러그인 포맷 | Markdown (YAML frontmatter) + JSON manifest |

---

## 아키텍처

```
claude-code/
│
├── plugins/                  # 13개 공식 플러그인
│   ├── agent-sdk-dev/        #   Agent SDK 프로젝트 스캐폴딩
│   ├── code-review/          #   5개 병렬 에이전트 PR 리뷰
│   ├── commit-commands/      #   /commit, /commit-push-pr, /clean_gone
│   ├── feature-dev/          #   7단계 기능 개발 워크플로우
│   ├── frontend-design/      #   프론트엔드 UI 디자인 가이드
│   ├── hookify/              #   자연어로 훅 생성
│   ├── plugin-dev/           #   8단계 플러그인 개발 도구
│   ├── pr-review-toolkit/    #   6개 전문 PR 리뷰 에이전트
│   ├── ralph-wiggum/         #   자율 반복 실행 루프
│   ├── security-guidance/    #   9개 보안 패턴 탐지 (PreToolUse)
│   ├── claude-opus-4-5-migration/  # 모델 마이그레이션 스킬
│   ├── explanatory-output-style/   # 교육적 출력 스타일 훅
│   └── learning-output-style/      # 학습 모드 훅
│
├── sandbox/                  # 샌드박스 실행 도구
│   ├── Dockerfile            #   Docker 이미지 정의
│   ├── claude-sandbox.sh     #   Docker 격리 실행기
│   ├── claude-batch.sh       #   다중 프롬프트 순차/병렬 실행
│   └── ask-claude.sh         #   CLI 래퍼 (실시간 스트리밍)
│
├── scripts/                  # GitHub 자동화 스크립트
│   ├── auto-close-duplicates.ts
│   ├── sweep.ts
│   └── gh.sh
│
├── examples/                 # 설정 템플릿
│   ├── hooks/                #   훅 예시 (Python)
│   └── settings/             #   settings-lax/strict/sandbox.json
│
├── docs/                     # 상세 문서 (한국어)
│   ├── 00-workspace-overview.md
│   ├── 01-plugin-system.md
│   ├── 02-skill-system.md
│   ├── 03-hook-system.md
│   ├── 04-agent-tool-system.md
│   ├── 05-settings-configuration.md
│   ├── 06-security-model.md
│   ├── 07-ci-cd-automation.md
│   └── 08-advanced-features.md
│
├── .claude/
│   ├── commands/             # 프로젝트 슬래시 명령어
│   │   ├── commit-push-pr.md
│   │   ├── dedupe.md
│   │   └── triage-issue.md
│   └── settings.local.json
│
├── .claude-plugin/
│   └── marketplace.json      # 공식 플러그인 레지스트리
│
└── .github/workflows/        # 12개 GitHub Actions 워크플로우
```

### 플러그인 구조 (각 플러그인 공통)

```
plugin-name/
├── .claude-plugin/plugin.json   # 매니페스트 (필수)
├── commands/*.md                # 슬래시 명령어
├── agents/*.md                  # 서브 에이전트 정의
├── skills/*/SKILL.md            # 스킬 (YAML frontmatter)
├── hooks/hooks.json             # 이벤트 핸들러
└── .mcp.json                    # MCP 서버 설정
```

### 핵심 시스템

| 시스템 | 역할 | 트리거 방식 |
|--------|------|-------------|
| **Plugin** | 세션 시작 시 자동 로드, 기능 확장 | 자동 발견 |
| **Hook** | 이벤트 기반 자동화 (9개 이벤트) | `PreToolUse`, `PostToolUse`, `Stop`, `SessionStart` 등 |
| **Skill** | 특정 키워드/패턴 매칭으로 활성화 | 슬래시 명령어 또는 설명 매칭 |
| **Agent** | 서브 에이전트로 작업 위임 | `Agent` 도구 호출 |
| **MCP** | 외부 도구 연동 (stdio/SSE/HTTP/WebSocket) | 도구 이름으로 호출 |

### 설정 우선순위 (낮음 → 높음)

```
Enterprise → Organization → User (~/.claude/settings.json)
  → Project (.claude/settings.json) → Local (.claude/settings.local.json)
```

---

## 사용법

### 1. ask-claude.sh (CLI 래퍼)

터미널에서 Claude에게 바로 질문. 실시간 스트리밍 출력.

```bash
# 직접 질문
./sandbox/ask-claude.sh "나스닥 top10 종목 알려줘"

# 파이프 입력
echo "파이썬 데코레이터 설명해줘" | ./sandbox/ask-claude.sh

# 대화형 모드 (반복 질문)
./sandbox/ask-claude.sh -r
```

### 2. claude-sandbox.sh (Docker 격리 실행)

Docker 컨테이너 내에서 안전하게 Claude Code 실행.

```bash
# 기본 실행
./sandbox/claude-sandbox.sh "이 프로젝트 구조를 분석해줘"

# JSON 출력
./sandbox/claude-sandbox.sh -f json "package.json 의존성 목록"

# 워크스페이스 지정
./sandbox/claude-sandbox.sh -w ~/my-project "테스트 작성해줘"

# 특정 도구만 허용
./sandbox/claude-sandbox.sh -t WebSearch -t WebFetch "최신 뉴스 검색"

# 대화형 모드
./sandbox/claude-sandbox.sh -i

# Docker 이미지 빌드만
./sandbox/claude-sandbox.sh -b
```

### 3. claude-batch.sh (배치 실행)

여러 프롬프트를 순차 또는 병렬로 실행.

```bash
# prompts.txt 작성 (한 줄에 하나의 프롬프트)
echo "코드 분석해줘" > prompts.txt
echo "테스트 작성해줘" >> prompts.txt

# 순차 실행
./sandbox/claude-batch.sh prompts.txt

# 3개 병렬 실행 + 결과 저장
./sandbox/claude-batch.sh -p 3 -o results/ prompts.txt
```

### 4. 프로젝트 슬래시 명령어

Claude Code 세션 내에서 사용:

| 명령어 | 기능 |
|--------|------|
| `/commit-push-pr` | 커밋, 푸시, PR 생성을 한 번에 |
| `/dedupe` | GitHub 중복 이슈 탐지 |
| `/triage-issue` | GitHub 이슈 분석 및 라벨링 |

---

## GitHub Actions 워크플로우

| 워크플로우 | 트리거 | 기능 |
|-----------|--------|------|
| `claude.yml` | PR/이슈 코멘트 | Claude AI 기반 자동화 |
| `claude-issue-triage.yml` | 이슈 생성 | 새 이슈 자동 분류 |
| `claude-dedupe-issues.yml` | 이슈 생성 | 중복 이슈 탐지 |
| `auto-close-duplicates.yml` | 수동/스케줄 | 중복 이슈 자동 닫기 |
| `sweep.yml` | 스케줄 | 이슈 라이프사이클 관리 |
| `lock-closed-issues.yml` | 스케줄 | 닫힌 이슈 잠금 |
| `issue-lifecycle-comment.yml` | 이슈 이벤트 | 라이프사이클 안내 코멘트 |

---

## Docker 이미지

```dockerfile
FROM node:20-slim (linux/arm64)

# 포함 도구: git, curl, jq, ripgrep
# non-root 사용자: claude
# Claude Code: npm global install
# 엔트리포인트: claude
```

빌드:

```bash
cd sandbox
docker build -t claude-sandbox .

# 특정 버전 지정
docker build --build-arg CLAUDE_CODE_VERSION=2.1.81 -t claude-sandbox .
```

---

## 상세 문서

`docs/` 디렉토리에서 각 시스템별 상세 문서 참조:

| 문서 | 내용 |
|------|------|
| [00-workspace-overview](./00-workspace-overview.md) | 워크스페이스 전체 구조 |
| [01-plugin-system](./01-plugin-system.md) | 플러그인 시스템 상세 |
| [02-skill-system](./02-skill-system.md) | 스킬 시스템 |
| [03-hook-system](./03-hook-system.md) | 훅 시스템 (이벤트 기반 자동화) |
| [04-agent-tool-system](./04-agent-tool-system.md) | 에이전트/도구 시스템 |
| [05-settings-configuration](./05-settings-configuration.md) | 설정 체계 |
| [06-security-model](./06-security-model.md) | 보안 모델 |
| [07-ci-cd-automation](./07-ci-cd-automation.md) | CI/CD 자동화 |
| [08-advanced-features](./08-advanced-features.md) | 고급 기능 |
