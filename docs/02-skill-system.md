# 스킬 및 슬래시 커맨드 시스템

## 개요

Claude Code의 확장 기능은 크게 **커맨드(Commands)**와 **스킬(Skills)** 두 가지로 나뉜다. 커맨드는 사용자가 `/command-name`으로 직접 호출하고, 스킬은 설명(description) 매칭을 통해 자동으로 로드된다.

## 커맨드 (Slash Commands)

### 정의 위치

| 위치 | 범위 | 경로 |
|------|------|------|
| 개인 | 모든 프로젝트 | `~/.claude/commands/` |
| 프로젝트 | 해당 프로젝트만 | `.claude/commands/` |
| 플러그인 | 플러그인 활성 시 | `plugins/{name}/commands/` |

### 파일 형식

커맨드는 YAML 프론트매터가 포함된 마크다운 파일이다.

```markdown
---
description: Brief description shown in /help
allowed-tools: Read, Write, Bash(git:*)
model: sonnet
argument-hint: [arg1] [arg2]
disable-model-invocation: true
effort: high
---

여기에 Claude가 실행할 지시사항을 작성한다.
커맨드는 사용자가 아닌 Claude를 위한 지시문이다.

$ARGUMENTS 를 사용하여 사용자 인자를 참조한다.
$1, $2 로 위치 인자를 참조한다.
```

### 프론트매터 필드

| 필드 | 타입 | 설명 |
|------|------|------|
| `description` | string | `/help`에 표시 (~60자 권장) |
| `allowed-tools` | string/array | 사용 가능 도구 제한 |
| `model` | string | 모델 오버라이드: `haiku`, `sonnet`, `opus` |
| `argument-hint` | string | 예상 인자 문서화: `[arg1] [arg2]` |
| `disable-model-invocation` | boolean | 프로그래밍적 호출 방지 |
| `effort` | string | 모델 추론 수준 오버라이드 |

### allowed-tools 패턴

```yaml
# 단일 도구
allowed-tools: Read

# 여러 도구 (쉼표 구분)
allowed-tools: Read, Write, Edit

# Bash 명령 필터링
allowed-tools: Bash(git:*)       # git 명령만
allowed-tools: Bash(npm:*)       # npm 명령만
allowed-tools: Bash(docker:*)    # docker 명령만

# 배열 형식
allowed-tools:
  - Read
  - Write
  - Bash(git:*)

# MCP 도구 포함
allowed-tools: Read, mcp__plugin_name__tool_name
```

### 인자 처리

| 변수 | 설명 |
|------|------|
| `$ARGUMENTS` | 모든 인자를 단일 문자열로 |
| `$1`, `$2`, `$3` | 위치 인자 |
| `$@` | 모든 인자를 개별로 |

### 파일 참조

```markdown
# 정적 파일 참조
@src/api/users.ts

# 인자로 전달된 파일
@$1

# 플러그인 리소스
@${CLAUDE_PLUGIN_ROOT}/templates/boilerplate.ts
```

### 인라인 Bash 실행

```markdown
<!-- 동적 컨텍스트 수집 -->
!`git status`
!`git diff --cached`
```

### 네임스페이스

하위 디렉토리의 커맨드는 네임스페이스로 구분된다:

```
commands/
├── review/
│   ├── security.md    → /security (plugin:name:review)
│   └── perf.md        → /perf (plugin:name:review)
└── deploy.md          → /deploy (plugin:name)
```

## 스킬 (Skills)

### 정의 위치

| 위치 | 범위 | 경로 |
|------|------|------|
| 개인 | 모든 프로젝트 | `~/.claude/skills/skill-name/SKILL.md` |
| 프로젝트 | 해당 프로젝트만 | `.claude/skills/skill-name/SKILL.md` |
| 플러그인 | 플러그인 활성 시 | `plugins/{name}/skills/skill-name/SKILL.md` |

### 디렉토리 구조

```
skill-name/
├── SKILL.md          # 필수: 스킬 정의
├── references/       # 선택: 상세 문서 (필요 시 로드)
├── examples/         # 선택: 작동 예제 코드
├── scripts/          # 선택: 실행 가능 유틸리티
└── assets/           # 선택: 템플릿, 아이콘 등
```

### SKILL.md 형식

```yaml
---
name: Skill Name
description: This skill should be used when the user asks to "specific phrase 1", "specific phrase 2".
version: 0.1.0
---

# Skill Title

스킬 본문 - Claude가 이 스킬을 활성화했을 때 따를 지시사항.

## 주요 기능
1. 기능 1
2. 기능 2

## 번들 리소스
- `scripts/` - 실행 가능 코드
- `references/` - 문서
- `examples/` - 작동 예제
```

### 트리거 메커니즘

스킬은 `description` 필드의 내용과 사용자 요청을 매칭하여 자동으로 트리거된다.

```yaml
# 좋은 description 예시
description: This skill should be used when the user asks to "create a hook", "write a validation rule", "add event handling"

# 나쁜 description 예시
description: Hook development skill  # 너무 모호
```

**핵심:** description에 구체적인 트리거 문구를 포함해야 한다.

### 프로그레시브 디스클로저 (Progressive Disclosure)

스킬 콘텐츠는 3단계로 로드된다:

```
┌──────────────────────────────────────────┐
│ 1단계: 메타데이터 (항상 로드)              │
│    - name + description (~100 words)      │
│    - 스킬 트리거 판단에 사용               │
├──────────────────────────────────────────┤
│ 2단계: SKILL.md 본문 (트리거 시 로드)      │
│    - 핵심 지시사항 (<5,000 words)         │
│    - 이상적: 1,500-2,000 words           │
├──────────────────────────────────────────┤
│ 3단계: 번들 리소스 (필요 시 로드)          │
│    - references/ - 상세 문서 (무제한)      │
│    - examples/ - 코드 예제                │
│    - scripts/ - 유틸리티                   │
└──────────────────────────────────────────┘
```

### 핫 리로드

스킬은 생성 또는 수정 후 즉시 사용 가능하다 (세션 재시작 불필요):

- `~/.claude/skills/` 변경 → 자동 반영
- `.claude/skills/` 변경 → 자동 반영
- 중첩된 `.claude/skills/` 디렉토리도 자동 발견

## 커맨드 vs 스킬 비교

| 특성 | 커맨드 | 스킬 |
|------|--------|------|
| 호출 방식 | `/command-name` 직접 호출 | description 매칭으로 자동 로드 |
| 파일 형식 | 단일 `.md` 파일 | 디렉토리 + `SKILL.md` |
| 인자 지원 | `$ARGUMENTS`, `$1`, `$2` | 없음 |
| 도구 제한 | `allowed-tools` 프론트매터 | 없음 |
| 모델 오버라이드 | `model` 프론트매터 | 없음 |
| 번들 리소스 | 파일 참조 (`@path`) | `references/`, `examples/`, `scripts/` |
| 핫 리로드 | 세션 재시작 필요 | 즉시 반영 |
| 적합한 용도 | 명시적 워크플로우 실행 | 도메인 지식, 패턴 가이드 |

## 빌트인 커맨드

Claude Code가 기본 제공하는 커맨드:

| 커맨드 | 설명 |
|--------|------|
| `/help` | 도움말 표시 |
| `/model` | 모델 전환 |
| `/compact` | 컨텍스트 압축 |
| `/skills` | 사용 가능 스킬 목록 |
| `/mcp` | MCP 서버 상태 |
| `/plan` | 플랜 모드 진입 |
| `/fast` | 빠른 모드 토글 |

## 검증

`claude plugin validate` 명령으로 스킬, 에이전트, 커맨드의 프론트매터 및 hooks.json의 YAML 파싱 오류와 스키마 위반을 검사할 수 있다.
