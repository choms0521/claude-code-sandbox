# 훅 시스템 동작 방식

## 개요

훅(Hooks)은 Claude Code의 이벤트 기반 자동화 시스템이다. 도구 실행 전후, 세션 시작/종료, 사용자 입력 등의 이벤트에 반응하여 검증, 수정, 피드백을 수행한다.

## 훅 이벤트 유형

| 이벤트 | 발생 시점 | 주요 용도 |
|--------|----------|----------|
| `PreToolUse` | 도구 실행 전 | 승인/거부/수정 |
| `PostToolUse` | 도구 실행 후 | 피드백, 로깅 |
| `Stop` | 메인 에이전트 정지 시 | 완료 검증, 품질 확인 |
| `SubagentStop` | 서브에이전트 정지 시 | 서브태스크 검증 |
| `UserPromptSubmit` | 사용자 프롬프트 제출 시 | 컨텍스트 추가, 검증 |
| `SessionStart` | 세션 시작 시 | 컨텍스트 로드, 환경 설정 |
| `SessionEnd` | 세션 종료 시 | 정리, 로깅 |
| `PreCompact` | 컨텍스트 압축 전 | 중요 정보 보존 |
| `Notification` | 알림 발생 시 | 알림 반응, 로깅 |

## 훅 유형

### 1. Command Hook (결정적)

Bash 스크립트를 실행하여 빠르고 결정적인 검증을 수행한다.

```json
{
  "type": "command",
  "command": "bash ${CLAUDE_PLUGIN_ROOT}/scripts/validate.sh",
  "timeout": 60
}
```

**종료 코드 의미:**
| 코드 | 의미 | 동작 |
|------|------|------|
| `0` | 성공 | stdout이 트랜스크립트에 표시 |
| `2` | 차단 오류 | stderr가 Claude에 피드백, 작업 거부 |
| 기타 | 비차단 오류 | 경고만 표시 |

### 2. Prompt Hook (권장, LLM 기반)

자연어로 컨텍스트를 인식하는 유연한 검증을 수행한다.

```json
{
  "type": "prompt",
  "prompt": "Evaluate if this tool use is appropriate: $TOOL_INPUT",
  "timeout": 30
}
```

**지원 이벤트:** Stop, SubagentStop, UserPromptSubmit, PreToolUse

**장점:**
- 엣지 케이스 처리 능력 우수
- 유연한 로직
- Bash 스크립팅 불필요

## 훅 설정 위치

### 플러그인 훅 (hooks/hooks.json)

래퍼 형식 사용:

```json
{
  "description": "보안 검증 훅",
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Write|Edit",
        "hooks": [
          {
            "type": "command",
            "command": "bash ${CLAUDE_PLUGIN_ROOT}/hooks/validate.sh",
            "timeout": 60
          }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "*",
        "hooks": [
          {
            "type": "prompt",
            "prompt": "Review the tool output for potential issues"
          }
        ]
      }
    ]
  }
}
```

### 사용자 설정 훅 (.claude/settings.json)

직접 형식 사용 (래퍼 없음):

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "python3 ~/.claude/hooks/bash_validator.py"
          }
        ]
      }
    ]
  }
}
```

## 매처 (Matcher) 패턴

매처는 훅이 반응할 도구를 지정한다.

| 패턴 | 설명 | 예시 |
|------|------|------|
| 정확 매칭 | 특정 도구 | `"Write"` |
| 다중 매칭 | OR 연산 | `"Read\|Write\|Edit"` |
| 와일드카드 | 모든 도구 | `"*"` |
| 정규식 | MCP 패턴 등 | `"mcp__.*__delete.*"` |

**주의:** 매처는 대소문자를 구분한다.

## 훅 실행 흐름

```
┌─────────────────────────────────────────────────┐
│              세션 시작 (1회)                       │
│  1. 플러그인 및 설정에서 모든 훅 로드               │
│  2. JSON 유효성 및 이벤트 타입 검증                 │
│  3. 세션 중 핫스왑 불가 (재시작 필요)               │
├─────────────────────────────────────────────────┤
│                                                   │
│    ┌──── 도구 실행 요청 ────┐                     │
│    │                        │                     │
│    ▼                        │                     │
│  PreToolUse 훅 실행          │                     │
│  (매칭되는 모든 훅 병렬 실행)   │                     │
│    │                        │                     │
│    ├── allow → 도구 실행     │                     │
│    ├── deny → 실행 거부      │                     │
│    └── ask → 사용자에게 확인  │                     │
│    │                        │                     │
│    ▼                        │                     │
│  도구 실행                   │                     │
│    │                        │                     │
│    ▼                        │                     │
│  PostToolUse 훅 실행         │                     │
│  (매칭되는 모든 훅 병렬 실행)   │                     │
│    │                        │                     │
│    ▼                        │                     │
│  결과 반환                   │                     │
│                             │                     │
├─────────────────────────────────────────────────┤
│              세션 종료                             │
│  - Stop 훅: 완료 검증                             │
│  - SessionEnd 훅: 정리                            │
└─────────────────────────────────────────────────┘
```

**핵심:**
- 매칭되는 모든 훅은 **병렬**로 실행됨 (실행 순서 비결정적)
- 차단 훅(block)이 경고 훅(warn)보다 우선
- 각 훅은 독립적 (다른 훅의 출력을 볼 수 없음)

## 훅 입력 (stdin)

훅은 stdin을 통해 JSON 데이터를 수신한다:

```json
{
  "hook_event_name": "PreToolUse",
  "tool_name": "Write",
  "tool_input": {
    "file_path": "/path/to/file.ts",
    "content": "file content..."
  },
  "session_id": "session-abc123",
  "transcript_path": "/path/to/transcript.json",
  "cwd": "/project/root"
}
```

## 훅 출력 형식

### 표준 출력

```json
{
  "continue": true,
  "suppressOutput": false,
  "systemMessage": "Message for Claude"
}
```

### PreToolUse 전용 출력

```json
{
  "hookSpecificOutput": {
    "permissionDecision": "allow",
    "updatedInput": {
      "file_path": "/modified/path.ts"
    }
  },
  "systemMessage": "파일 경로가 수정되었습니다"
}
```

`permissionDecision` 값:
- `"allow"` - 도구 실행 허용
- `"deny"` - 도구 실행 거부
- `"ask"` - 사용자에게 확인 요청

`updatedInput` - 도구 입력 파라미터를 수정할 수 있다.

### Stop 전용 출력

```json
{
  "decision": "block",
  "reason": "테스트가 아직 통과하지 않았습니다",
  "systemMessage": "테스트를 먼저 실행해주세요"
}
```

`decision` 값:
- `"approve"` - 세션 종료 허용
- `"block"` - 세션 종료 방지, 추가 작업 요구

## 고급 조건 (Hookify 패턴)

Hookify 플러그인은 더 세밀한 조건 매칭을 제공한다:

```yaml
---
event: bash
conditions:
  - field: command
    operator: regex_match
    pattern: "rm\\s+-rf"
action: block
message: "rm -rf 명령은 허용되지 않습니다"
---
```

### 조건 필드

| 필드 | 설명 |
|------|------|
| `command` | Bash 명령어 |
| `file_path` | 파일 경로 |
| `new_text` | 새로 작성될 텍스트 |
| `old_text` | 대체될 기존 텍스트 |
| `content` | 파일 내용 |
| `reason` | Stop 이유 |
| `transcript` | 대화 기록 |
| `user_prompt` | 사용자 프롬프트 |

### 조건 연산자

| 연산자 | 설명 |
|--------|------|
| `regex_match` | 정규식 매칭 |
| `contains` | 문자열 포함 |
| `equals` | 정확히 일치 |
| `not_contains` | 문자열 미포함 |
| `starts_with` | 접두사 일치 |
| `ends_with` | 접미사 일치 |

**모든 조건이 매칭되어야 규칙이 트리거된다.**

## 환경 변수

| 변수 | 설명 |
|------|------|
| `$CLAUDE_PROJECT_DIR` | 프로젝트 루트 경로 |
| `$CLAUDE_PLUGIN_ROOT` | 플러그인 디렉토리 (이식성 보장) |
| `$CLAUDE_ENV_FILE` | SessionStart 전용: 환경 변수 영속화 |
| `$CLAUDE_CODE_REMOTE` | 원격 컨텍스트 실행 시 설정됨 |

## 실제 구현 예시

### 보안 알림 훅 (security-guidance 플러그인)

```python
# security_reminder_hook.py
# eval(), dangerouslySetInnerHTML 등 보안 패턴 감지
# 민감 파일 편집 시 경고
# 세션당 중복 경고 방지
# exit code 2로 실행 차단 + 보안 메시지
```

### Ralph 루프 방지 훅 (ralph-wiggum 플러그인)

```bash
# stop-hook.sh
# ralph-loop 활성 시 Stop 이벤트 차단
# 어시스턴트 출력을 새 프롬프트로 재입력
# 완료 프로미스 감지로 루프 종료 판단
# 반복 횟수 및 상태 파일 관리
```

### Hookify 규칙 엔진

```python
# pretooluse.py / posttooluse.py
# .claude/hookify.*.local.md 파일에서 규칙 로드
# YAML 프론트매터 파싱 및 규칙 평가
# 단순 패턴 + 복합 조건 지원
# exit 0으로 항상 허용 (systemMessage로 경고)
```

## 모범 사례

**DO:**
- 복잡한 로직에는 Prompt 훅 사용
- `${CLAUDE_PLUGIN_ROOT}`로 이식성 보장
- 모든 입력 검증
- Bash 변수 인용
- 적절한 타임아웃 설정
- 구조화된 JSON 출력 반환
- 훅을 독립적으로 설계

**DON'T:**
- 하드코딩 경로 사용
- 입력 검증 없이 신뢰
- 장시간 실행 훅 생성
- 훅 실행 순서에 의존
- 전역 상태를 예측 불가능하게 변경
- 민감 정보 로깅
- 세션 중 훅 교체 (재시작 필요)
