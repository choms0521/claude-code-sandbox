# 설정 및 구성 시스템

## 개요

Claude Code의 설정은 5단계 계층 구조로 동작하며, 상위 설정이 하위 설정을 오버라이드한다. 권한, 샌드박싱, 훅, 마켓플레이스 등 모든 동작을 제어할 수 있다.

## 설정 계층 (우선순위)

```
Enterprise Managed (최고 우선순위)
  ↓ 오버라이드
Organization Settings
  ↓ 오버라이드
User Settings (~/.claude/settings.json)
  ↓ 오버라이드
Project Settings (.claude/settings.json)
  ↓ 오버라이드
Local Overrides (.claude/settings.local.json)  ← 개발자 로컬
```

## 설정 프로파일 예제

### Lax (관대한 설정)

```json
{
  "permissions": {
    "disableBypassPermissionsMode": "disable"
  },
  "strictKnownMarketplaces": []
}
```

- `--dangerously-skip-permissions` 플래그 비활성화
- 마켓플레이스 제한 없음

### Strict (엔터프라이즈급 제한)

```json
{
  "permissions": {
    "disableBypassPermissionsMode": "disable",
    "ask": ["Bash"],
    "deny": ["WebSearch", "WebFetch"]
  },
  "allowManagedPermissionRulesOnly": true,
  "allowManagedHooksOnly": true,
  "strictKnownMarketplaces": [],
  "sandbox": {
    "autoAllowBashIfSandboxed": false,
    "excludedCommands": [],
    "network": {
      "allowUnixSockets": [],
      "allowAllUnixSockets": false,
      "allowLocalBinding": false,
      "allowedDomains": [],
      "httpProxyPort": null,
      "socksProxyPort": null
    },
    "enableWeakerNestedSandbox": false
  }
}
```

- Bash 실행 시 사용자 확인 필요
- WebSearch/WebFetch 완전 차단
- 사용자/프로젝트 정의 권한 규칙 무시 (관리자 규칙만 적용)
- 사용자/프로젝트 정의 훅 차단

### Bash Sandbox (샌드박스 전용)

```json
{
  "allowManagedPermissionRulesOnly": true,
  "sandbox": {
    "enabled": true,
    "autoAllowBashIfSandboxed": false,
    "allowUnsandboxedCommands": false,
    "excludedCommands": [],
    "network": {
      "allowUnixSockets": [],
      "allowAllUnixSockets": false,
      "allowLocalBinding": false,
      "allowedDomains": [],
      "httpProxyPort": null,
      "socksProxyPort": null
    },
    "enableWeakerNestedSandbox": false
  }
}
```

- 전체 샌드박스 격리 활성화
- `dangerouslyDisableSandbox` 탈출 차단

## 권한 시스템 (Permissions)

### 기본 구조

```json
{
  "permissions": {
    "disableBypassPermissionsMode": "disable",
    "allow": ["Read", "Glob", "Grep"],
    "ask": ["Write", "Edit", "Bash"],
    "deny": ["mcp__*__delete*", "WebSearch"]
  }
}
```

### 도구 필터링 패턴

| 패턴 | 설명 |
|------|------|
| `Bash(git:*)` | git 명령만 허용 |
| `Bash(npm:*)` | npm 명령만 허용 |
| `Bash(docker:*)` | docker 명령만 허용 |
| `Bash(grep:*)` | grep 명령만 허용 |
| `Bash(*)` | 모든 bash 명령 허용 |
| `Read(/path/**)` | 특정 경로 파일 읽기 제한 |
| `mcp__plugin_*__*` | MCP 도구 필터링 |
| `mcp__servername__*` | 특정 서버 도구 필터링 |

### 권한 모드

| 모드 | 설명 |
|------|------|
| `auto` | 자동 승인 (기본) |
| `ask` | 매번 사용자 확인 |
| `plan` | 계획 승인 후 실행 |
| `bypassPermissions` | 관리자 오버라이드 |

## Bash 샌드박스 설정

### 전체 스키마

```json
{
  "sandbox": {
    "enabled": true,
    "autoAllowBashIfSandboxed": false,
    "allowUnsandboxedCommands": false,
    "excludedCommands": ["lsof", "pgrep"],
    "filesystem": {
      "denyRead": ["/etc/passwd"],
      "denyWrite": ["/system/**", "/etc/**"],
      "allowRead": ["/usr/share/**"],
      "allowWrite": ["/tmp/**"]
    },
    "network": {
      "allowUnixSockets": ["/var/run/docker.sock"],
      "allowAllUnixSockets": false,
      "allowLocalBinding": false,
      "allowedDomains": ["github.com", "npm.org"],
      "httpProxyPort": 8080,
      "socksProxyPort": 1080
    },
    "enableWeakerNestedSandbox": false,
    "enableWeakerNetworkIsolation": false
  }
}
```

### 필드 설명

| 필드 | 타입 | 설명 |
|------|------|------|
| `enabled` | boolean | 샌드박스 마스터 스위치 |
| `autoAllowBashIfSandboxed` | boolean | 샌드박스 내 Bash 자동 승인 |
| `allowUnsandboxedCommands` | boolean | `dangerouslyDisableSandbox` 허용 |
| `excludedCommands` | string[] | 샌드박싱 제외 명령어 |
| `filesystem.denyRead` | string[] | 읽기 차단 경로 |
| `filesystem.denyWrite` | string[] | 쓰기 차단 경로 |
| `filesystem.allowRead` | string[] | denyRead 내 재허용 경로 |
| `filesystem.allowWrite` | string[] | denyWrite 내 재허용 경로 |
| `network.allowUnixSockets` | string[] | 허용 Unix 소켓 |
| `network.allowAllUnixSockets` | boolean | 모든 Unix 소켓 허용 |
| `network.allowLocalBinding` | boolean | localhost 바인딩 허용 |
| `network.allowedDomains` | string[] | 화이트리스트 도메인 |
| `network.httpProxyPort` | number | HTTP 프록시 포트 |
| `network.socksProxyPort` | number | SOCKS 프록시 포트 |
| `enableWeakerNestedSandbox` | boolean | 약한 격리 모드 |
| `enableWeakerNetworkIsolation` | boolean | macOS TLS 인증서 검증용 |

## 엔터프라이즈 관리 설정

| 설정 | 설명 |
|------|------|
| `allowManagedPermissionRulesOnly` | `true` 시 관리자 권한 규칙만 적용 |
| `allowManagedHooksOnly` | `true` 시 관리자 훅만 실행 |
| `strictKnownMarketplaces` | 승인된 마켓플레이스 도메인 목록 |
| `disableBypassPermissionsMode` | `"disable"` 시 권한 우회 차단 |

## DevContainer 설정

```json
{
  "name": "Claude Code Sandbox",
  "build": {
    "dockerfile": "Dockerfile",
    "args": {
      "TZ": "${localEnv:TZ:America/Los_Angeles}",
      "CLAUDE_CODE_VERSION": "latest"
    }
  },
  "customizations": {
    "vscode": {
      "extensions": [
        "anthropic.claude-code",
        "dbaeumer.vscode-eslint",
        "esbenp.prettier-vscode",
        "eamodio.gitlens"
      ]
    }
  },
  "containerEnv": {
    "NODE_OPTIONS": "--max-old-space-size=4096"
  }
}
```

- Node.js 20 기반
- 4GB 힙 메모리
- VSCode 확장 사전 설치
- 방화벽 초기화 스크립트 (`init-firewall.sh`)
- 허용 도메인: GitHub, npm, Anthropic API, Sentry, Statsig

## 프로젝트 로컬 설정 예시

`.claude/settings.local.json`:

```json
{
  "permissions": {
    "allow": [
      "Bash(grep:*)",
      "Bash(find:*)",
      "Read(/path/to/project/**)"
    ]
  }
}
```

`.gitignore`에 포함하여 개인 설정 유지.
