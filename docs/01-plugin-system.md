# 플러그인 시스템 동작 방식

## 개요

Claude Code의 플러그인은 commands, agents, skills, hooks, MCP 서버를 하나의 패키지로 묶어 기능을 확장하는 단위다. 13개의 공식 플러그인이 `.claude-plugin/marketplace.json`에 등록되어 있다.

## 플러그인 디렉토리 구조

```
plugin-name/
├── .claude-plugin/
│   └── plugin.json              # 필수: 플러그인 매니페스트
├── commands/                     # 슬래시 커맨드 (.md 파일)
│   ├── command1.md
│   └── sub-dir/command2.md      # 네임스페이스 지원
├── agents/                       # 서브에이전트 정의 (.md 파일)
│   └── agent1.md
├── skills/                       # 스킬 (하위 디렉토리)
│   └── skill-name/
│       ├── SKILL.md             # 필수
│       ├── scripts/             # 헬퍼 스크립트
│       ├── references/          # 상세 문서
│       └── examples/            # 작동 예제
├── hooks/
│   ├── hooks.json               # 이벤트 핸들러 설정
│   └── scripts/                 # 훅 구현 스크립트
├── .mcp.json                    # MCP 서버 정의 (선택)
└── README.md                    # 플러그인 문서
```

**핵심 규칙:**
- 매니페스트는 반드시 `.claude-plugin/plugin.json` 위치 (루트가 아님)
- 컴포넌트 디렉토리는 플러그인 루트에 위치 (`.claude-plugin/` 안이 아님)
- 실제 사용하는 컴포넌트의 디렉토리만 생성
- 모든 이름은 kebab-case

## 플러그인 매니페스트 (plugin.json)

### 필수 필드

```json
{
  "name": "plugin-name"
}
```

### 전체 필드

```json
{
  "name": "plugin-name",
  "version": "1.0.0",
  "description": "Brief explanation",
  "author": {
    "name": "Author Name",
    "email": "author@example.com"
  },
  "homepage": "https://...",
  "repository": "https://...",
  "license": "MIT",
  "keywords": ["tag1", "tag2"],
  "commands": "./custom-commands",
  "agents": ["./agents", "./specialized-agents"],
  "hooks": "./config/hooks.json",
  "mcpServers": "./.mcp.json"
}
```

**참고:** 커스텀 경로는 기본 경로를 **보충**하지, **대체**하지 않는다.

## 플러그인 수명주기

```
┌─────────────────────────────────────────────────┐
│               Claude Code 시작                    │
├─────────────────────────────────────────────────┤
│  1. 플러그인 디렉토리 스캔                        │
│  2. .claude-plugin/plugin.json 매니페스트 로드      │
│  3. 컴포넌트 자동 발견                             │
│     - commands/ → 슬래시 커맨드 등록               │
│     - agents/ → 서브에이전트 등록                   │
│     - skills/ → 스킬 등록                          │
│     - hooks/ → 이벤트 핸들러 등록                   │
│     - .mcp.json → MCP 서버 시작                    │
│  4. 활성화 - 컴포넌트 사용 가능                     │
├─────────────────────────────────────────────────┤
│               세션 중                              │
│  - 커맨드: /command-name 으로 호출                  │
│  - 에이전트: Agent 도구로 자동 스폰                  │
│  - 스킬: 설명 매칭으로 자동 로드                     │
│  - 훅: 이벤트 발생 시 자동 실행                     │
│  - MCP: mcp__plugin_*__* 도구로 접근               │
├─────────────────────────────────────────────────┤
│               세션 종료                            │
│  - 비활성화: 컴포넌트 언로드                        │
│  - MCP 서버 종료                                  │
└─────────────────────────────────────────────────┘
```

**주의:** 명시적 init/activate/deactivate 함수 없이, Claude Code가 수명주기를 자동 관리한다.

## 컴포넌트 자동 발견

| 컴포넌트 | 위치 | 파일 형식 | 발견 방식 |
|----------|------|----------|----------|
| Commands | `commands/` | `.md` | 디렉토리 내 모든 마크다운 파일 |
| Agents | `agents/` | `.md` | 디렉토리 내 모든 마크다운 파일 |
| Skills | `skills/*/` | `SKILL.md` | 하위 디렉토리의 SKILL.md |
| Hooks | `hooks/` | `hooks.json` | hooks.json 또는 plugin.json 인라인 |
| MCP | 루트 | `.mcp.json` | .mcp.json 또는 mcpServers 필드 |

## MCP 서버 통합

### 서버 유형

| 유형 | 프로토콜 | 용도 |
|------|---------|------|
| stdio | 프로세스 stdin/stdout | 로컬 도구, 커스텀 서버 |
| SSE | HTTP Server-Sent Events | 클라우드 서비스 (Asana, GitHub 등) |
| HTTP | REST API | 커스텀 API 백엔드 |
| WebSocket | WS/WSS 양방향 | 실시간 데이터 스트리밍 |

### 설정 방법

**방법 1: 전용 `.mcp.json` (권장)**

```json
{
  "server-name": {
    "command": "${CLAUDE_PLUGIN_ROOT}/servers/server.js",
    "args": ["--config", "${CLAUDE_PLUGIN_ROOT}/config.json"],
    "env": {
      "API_KEY": "${API_KEY}",
      "DB_URL": "${DB_URL}"
    }
  }
}
```

**방법 2: plugin.json 인라인**

```json
{
  "name": "plugin-name",
  "mcpServers": {
    "server-name": { ... }
  }
}
```

### 도구 네이밍 규칙

```
mcp__plugin_<plugin-name>_<server-name>__<tool-name>
```

예시: `mcp__plugin_asana_asana__asana_create_task`

### 인증 방식

| 방식 | 용도 | 설정 |
|------|------|------|
| OAuth | SSE/HTTP 서버 | 자동 브라우저 흐름 |
| Bearer Token | API 인증 | `"Authorization": "Bearer ${API_TOKEN}"` |
| API Key | 커스텀 서비스 | `"X-API-Key": "${API_KEY}"` |
| Custom Header | 기타 | 환경 변수 참조 |

## 환경 변수

| 변수 | 용도 |
|------|------|
| `${CLAUDE_PLUGIN_ROOT}` | 플러그인 디렉토리 절대 경로 (이식성 보장) |
| `${CLAUDE_PLUGIN_DATA}` | 플러그인 영속 상태 디렉토리 |
| `${CLAUDE_PROJECT_DIR}` | 프로젝트 루트 경로 |
| `${CLAUDE_ENV_FILE}` | SessionStart에서 환경 변수 영속화 |

## 마켓플레이스

`.claude-plugin/marketplace.json`에 13개 공식 플러그인이 등록되어 있다.

**카테고리별 분류:**
- **개발 (5)**: agent-sdk-dev, claude-opus-4-5-migration, feature-dev, plugin-dev, ralph-wiggum
- **생산성 (3)**: code-review, commit-commands, hookify
- **학습 (2)**: explanatory-output-style, learning-output-style
- **디자인 (1)**: frontend-design
- **보안 (1)**: security-guidance
- **리뷰 (1)**: pr-review-toolkit

## 경로 규칙

- 모든 플러그인 내부 경로는 `${CLAUDE_PLUGIN_ROOT}` 사용
- 하드코딩된 절대 경로 금지
- 상대 경로는 `./`로 시작
- 상위 디렉토리 탐색 (`../`) 금지
- 슬래시(`/`)만 사용 (Windows 호환)
