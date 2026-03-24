# 에이전트 및 도구 시스템

## 개요

Claude Code의 도구(Tool) 시스템은 파일 읽기/쓰기, 검색, Bash 실행 등의 기본 도구와 MCP를 통한 외부 도구, 그리고 서브에이전트 스폰을 통한 자율적 작업 위임으로 구성된다.

## 기본 도구 (Built-in Tools)

| 도구 | 용도 | 비고 |
|------|------|------|
| `Read` | 파일 읽기 | 이미지, PDF, Jupyter 지원 |
| `Write` | 파일 생성/덮어쓰기 | 기존 파일은 Edit 선호 |
| `Edit` | 파일 부분 수정 | 문자열 치환 방식 |
| `Bash` | 셸 명령 실행 | 샌드박싱 가능 |
| `Glob` | 파일 패턴 검색 | `**/*.ts` 등 |
| `Grep` | 파일 내용 검색 | ripgrep 기반 정규식 |
| `Agent` | 서브에이전트 스폰 | 자율적 작업 위임 |
| `LSP` | 언어 서버 연동 | 정의 이동, 참조 찾기 등 |

## 도구 권한 시스템

### 4단계 권한 모델

```
┌─────────────────────────────────────────────┐
│  1. Permission Mode (전역 설정)              │
│     - auto: 자동 승인                        │
│     - ask: 매번 확인                         │
│     - plan: 계획 승인 후 실행                 │
│     - bypassPermissions: 관리자 오버라이드     │
├─────────────────────────────────────────────┤
│  2. Settings (allow/ask/deny 규칙)           │
│     - Enterprise > Organization > User >     │
│       Project > Local                        │
├─────────────────────────────────────────────┤
│  3. Command Frontmatter (커맨드별 제한)       │
│     - allowed-tools: Read, Write             │
│     - Bash(git:*) - 명령 필터링               │
├─────────────────────────────────────────────┤
│  4. PreToolUse Hook (런타임 검증)             │
│     - allow / deny / ask 결정                │
│     - 입력 파라미터 수정 가능                  │
└─────────────────────────────────────────────┘
```

### Bash 명령 필터링

```
Bash(git:*)       # git 명령만 허용
Bash(npm:*)       # npm 명령만 허용
Bash(docker:*)    # docker 명령만 허용
Bash(*)           # 모든 bash 명령 허용
```

### 설정 예시

```json
{
  "permissions": {
    "allow": ["Read", "Glob", "Grep"],
    "ask": ["Write", "Edit", "Bash"],
    "deny": ["mcp__*__delete*"]
  }
}
```

## 에이전트 (Agent) 시스템

### 에이전트 정의 파일

에이전트는 YAML 프론트매터가 포함된 마크다운 파일로 `agents/` 디렉토리에 정의된다.

```markdown
---
name: agent-identifier
description: Use this agent when [conditions].

<example>
Context: [상황]
user: "[요청]"
assistant: "[응답]"
<commentary>[에이전트 트리거 이유]</commentary>
</example>

model: inherit | sonnet | opus | haiku
color: blue | cyan | green | yellow | magenta | red
tools: ["Read", "Write", "Grep"]
---

You are [역할 설명]...

**핵심 책임:**
1. [작업 1]
2. [작업 2]
```

### 프론트매터 필드

| 필드 | 타입 | 기본값 | 설명 |
|------|------|--------|------|
| `name` | string | 필수 | 에이전트 식별자 |
| `description` | string | 필수 | 트리거 조건 및 예시 |
| `model` | string | `inherit` | 사용 모델 |
| `color` | string | - | 터미널 표시 색상 |
| `tools` | array | 모든 도구 | 사용 가능 도구 제한 |

### 에이전트 스폰 방식

Agent 도구를 통해 서브에이전트를 스폰한다:

```json
{
  "description": "코드 리뷰 수행",
  "subagent_type": "oh-my-claudecode:code-reviewer",
  "prompt": "src/auth.ts 파일의 보안 취약점을 검토해주세요",
  "model": "opus",
  "mode": "auto",
  "run_in_background": false,
  "isolation": "worktree"
}
```

### Agent 도구 파라미터

| 파라미터 | 타입 | 설명 |
|----------|------|------|
| `description` | string | 3-5 단어 작업 설명 (필수) |
| `prompt` | string | 에이전트에게 전달할 작업 지시 (필수) |
| `subagent_type` | string | 에이전트 유형 선택 |
| `model` | string | 모델 오버라이드: `sonnet`, `opus`, `haiku` |
| `mode` | string | 권한 모드: `auto`, `plan`, `default` 등 |
| `run_in_background` | boolean | 백그라운드 실행 |
| `isolation` | string | `"worktree"` - git worktree 격리 |
| `resume` | string | 이전 에이전트 ID로 재개 |
| `name` | string | SendMessage로 주소 지정 가능한 이름 |

### 워크트리 격리

`isolation: "worktree"` 설정 시:

```
┌─────────────────────────────────────────────┐
│  메인 워크스페이스                             │
│  /project/root                               │
│                                              │
│  ┌─── 워크트리 1 ────┐  ┌─── 워크트리 2 ────┐ │
│  │ .claude/worktrees/ │  │ .claude/worktrees/ │ │
│  │ branch: agent-1    │  │ branch: agent-2    │ │
│  │ 독립적 파일 변경     │  │ 독립적 파일 변경     │ │
│  └───────────────────┘  └───────────────────┘ │
│                                              │
│  - 변경 없으면 자동 정리                       │
│  - 변경 있으면 worktree 경로 및 브랜치 반환     │
└─────────────────────────────────────────────┘
```

**워크트리 관리 도구:**
- `EnterWorktree` - 격리된 워크트리 생성, 새 브랜치 생성
- `ExitWorktree` - 워크트리 종료 (`keep` 또는 `remove`)

### 백그라운드 실행

```json
{
  "description": "테스트 실행",
  "prompt": "전체 테스트 스위트를 실행하세요",
  "run_in_background": true
}
```

- 메인 대화와 독립적으로 실행
- 완료 시 자동 알림
- `TaskOutput`으로 결과 확인 가능

### 병렬 에이전트 실행

여러 독립적 에이전트를 동시에 스폰할 수 있다:

```
# 좋은 예: 병렬 실행
단일 메시지에서 여러 Agent 도구 호출:
- Agent 1: 보안 분석 (auth.ts)
- Agent 2: 성능 리뷰 (cache.ts)
- Agent 3: 타입 체크 (utils.ts)

# 나쁜 예: 불필요한 순차 실행
Agent 1 완료 → Agent 2 시작 → Agent 3 시작
```

## MCP 도구 (외부 도구 통합)

### 도구 네이밍

```
mcp__plugin_<plugin-name>_<server-name>__<tool-name>
```

### 도구 스키마

각 MCP 도구는 JSON Schema로 파라미터를 정의한다:

```json
{
  "name": "tool-name",
  "description": "도구 설명",
  "inputSchema": {
    "type": "object",
    "properties": {
      "param1": { "type": "string", "description": "파라미터 설명" },
      "param2": { "type": "number", "description": "숫자 파라미터" }
    },
    "required": ["param1"]
  }
}
```

### 도구 사용 전 검증

1. **스키마 기반** - JSON Schema로 타입, 필수 필드, 범위 검증
2. **PreToolUse 훅** - 런타임 검증 및 입력 수정
3. **커맨드 제한** - `allowed-tools`로 접근 가능 도구 제한
4. **설정 규칙** - allow/ask/deny로 전역 제어

## 팀 및 작업 관리

### 팀 도구

| 도구 | 설명 |
|------|------|
| `TeamCreate` | 팀 생성 |
| `TeamDelete` | 팀 삭제 |
| `SendMessage` | 에이전트 간 메시지 전송 |

### 작업 도구

| 도구 | 설명 |
|------|------|
| `TaskCreate` | 작업 생성 |
| `TaskList` | 작업 목록 조회 |
| `TaskGet` | 작업 상세 조회 |
| `TaskUpdate` | 작업 상태 업데이트 |
| `TaskOutput` | 백그라운드 작업 출력 확인 |
| `TaskStop` | 작업 중지 |

## 멀티에이전트 패턴 예시

### Code Review 플러그인

```
1. haiku 에이전트 → 기본 검사 (빠른 스캔)
2. sonnet 에이전트 → CLAUDE.md 준수 검증 (병렬)
3. opus 에이전트 → 버그 감지 (병렬, 깊은 분석)
4. 검증 서브에이전트 → 발견된 이슈별 확인 (병렬)
```

### Feature Development 플러그인

```
Phase 1: 탐색 에이전트 (병렬) → 코드베이스 분석
Phase 2: 아키텍트 에이전트 → 다중 접근법 제시
Phase 3: 구현 에이전트 → 코드 작성
Phase 4: 리뷰 에이전트 → 다각도 코드 리뷰
Phase 5: 검증 에이전트 → 테스트 및 확인
```

## 모델 라우팅 가이드

| 모델 | 용도 | 특징 |
|------|------|------|
| `haiku` | 빠른 조회, 가벼운 에이전트 | 90% sonnet 성능, 3배 비용 절감 |
| `sonnet` | 표준 개발, 오케스트레이션 | 최고 코딩 모델 |
| `opus` | 아키텍처 결정, 깊은 분석 | 최고 추론 능력 |

**에이전트별 권장 모델:**
- explore → `haiku` (빠른 탐색)
- executor → `sonnet` (구현)
- code-reviewer → `opus` (깊은 리뷰)
- architect → `opus` (아키텍처)
- writer → `haiku` (문서)
- verifier → `sonnet` (검증)
