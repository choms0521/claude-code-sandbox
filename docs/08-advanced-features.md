# 고급 기능 및 최신 변경사항

## 개요

Claude Code는 단순한 도구 실행기에서 멀티에이전트 오케스트레이션 플랫폼으로 진화했다. 이 문서는 MCP 확장, 원격 제어, 음성 모드, IDE 통합, 컨텍스트 관리 등 고급 기능을 다룬다.

## MCP (Model Context Protocol) 고급 기능

### MCP Elicitation

MCP 서버가 작업 중 사용자에게 구조화된 입력을 요청할 수 있다.

```
MCP 서버 → Elicitation 요청 → 대화형 다이얼로그 (폼 또는 브라우저 URL)
                                    ↓
                          사용자 입력 → MCP 서버로 반환
```

- 새 훅 이벤트: `Elicitation`, `ElicitationResult`
- 폼 필드 또는 브라우저 URL 방식 지원

### MCP Channels (리서치 프리뷰)

MCP 서버가 세션에 메시지를 푸시할 수 있다.

### MCP OAuth 지원

- Client ID Metadata Document (CIMD / SEP-991)
- Dynamic Client Registration 없는 서버 지원
- 자동 브라우저 인증 흐름

### MCP 도구 결과 축소

```
개별 도구 호출 → 단일 "Queried {server}" 라인으로 축소
Ctrl+O로 확장 가능
```

## 원격 제어 (Remote Control)

### Bridge 세션

```
/remote-control → claude.ai/code 에서 브라우저/폰으로 세션 계속

특징:
- 노트북 절전 후 수 초 내 재연결
- WebSocket 연결 해제 복구
- 세션 제목 표시
- 스폰 모드 선택 가능
```

## 음성 모드 (Voice Mode)

### 지원 언어 (20개)

영어, 스페인어, 프랑스어, 독일어, 이탈리아어, 포르투갈어, 일본어, 한국어, 중국어, 힌디어, 러시아어, 폴란드어, 터키어, 네덜란드어, 우크라이나어, 그리스어, 체코어, 덴마크어, 스웨덴어, 노르웨이어

### 기능

- Push-to-Talk (키바인딩 설정 가능)
- 자동 재시도 (일시적 연결 실패)
- 개발 용어 및 저장소 이름 전사 정확도 개선
- macOS 오디오 입력 권한 자동 요청

## IDE 통합

### VSCode

| 기능 | 설명 |
|------|------|
| 마크다운 플랜 뷰 | 계획을 전체 문서로 표시 + 댓글 지원 |
| MCP 서버 관리 | 채팅 패널 내 네이티브 관리 다이얼로그 |
| URI 핸들러 | `vscode://anthropic.claude-code/open` |
| Spark 아이콘 | 모든 Claude Code 세션 나열 |
| 자동 연결 | tmux/screen 환경 호환 |

### 기타 IDE

- **Cursor IDE** 지원
- **code-server** 지원
- **Git Bash** (Windows) PATH 상속

## 컨텍스트 관리

### 컨텍스트 윈도우

| 모델 | 컨텍스트 크기 |
|------|-------------|
| Opus 4.6 | 1M (Max, Team, Enterprise) |
| Sonnet 4.6 | 기본 |
| Haiku 4.5 | 기본 |

### 출력 토큰 제한

| 모델 | 기본 | 상한 |
|------|------|------|
| Opus 4.6 | 64k | 128k |

### Effort 레벨

`/effort` 커맨드로 모델 추론 수준 제어:

| 레벨 | 심볼 | 설명 |
|------|------|------|
| low | ○ | 빠른 응답, 간단한 작업 |
| medium | ◐ | 기본 수준 |
| high | ● | 깊은 추론, 복잡한 작업 |

### 프롬프트 캐싱

- SDK 레벨 최적화로 입력 토큰 비용 12배 절감
- 캐시 인식 컴팩션 (context compaction)

### 유용한 컨텍스트 커맨드

| 커맨드 | 설명 |
|--------|------|
| `/compact` | 컨텍스트 수동 압축 |
| `/context` | 최적화 제안 포함 컨텍스트 분석 |
| `/effort` | 추론 수준 조절 (low/medium/high) |

## 워크트리 고급 기능

### Sparse Checkout (대규모 모노레포)

```json
{
  "worktree": {
    "sparsePaths": ["packages/my-app/**", "shared/**"]
  }
}
```

- `git sparse-checkout`으로 필요한 경로만 체크아웃
- 대규모 모노레포에서 성능 향상

### 세션 재개

- 세션 재개 시 이전 워크트리로 자동 전환
- 중단된 실행 후 스테일 워크트리 자동 정리
- `ExitWorktree` 도구로 명시적 종료 (`keep` 또는 `remove`)

## 플러그인 고급 기능

### 영속 상태 (Persistent State)

```
${CLAUDE_PLUGIN_DATA} → 업데이트 후에도 유지되는 플러그인 상태 디렉토리
```

### 플러그인 소스 유형

| 소스 | 설명 |
|------|------|
| marketplace | 공식 마켓플레이스 |
| settings | settings.json 인라인 선언 |
| git URL | Git 저장소 (Azure DevOps, AWS CodeCommit 지원) |
| git-subdir | 모노레포 서브디렉토리 |
| local | 로컬 파일시스템 |

### 에이전트 프론트매터 확장

```yaml
---
name: my-agent
model: opus
effort: high
maxTurns: 50
disallowedTools: ["Bash", "Write"]
---
```

### 훅 이벤트 확장

최근 추가된 훅 이벤트:
- `StopFailure` - Stop 실패 시
- `PostCompact` - 컨텍스트 압축 후
- `Elicitation` - MCP 입력 요청 시
- `ElicitationResult` - MCP 입력 결과 시
- `InstructionsLoaded` - CLAUDE.md/규칙 로드 시

## 디버깅 및 개발 도구

| 커맨드 | 설명 |
|--------|------|
| `/debug` | 세션 중 디버그 로깅 토글 |
| `/heapdump` | 메모리 분석용 힙 덤프 |
| `/export` | 대화 내보내기 (공유용) |
| `/color` | 세션 식별 색상 설정 |
| `/loop` | 반복 프롬프트/커맨드 실행 |
| `/context` | 컨텍스트 최적화 제안 |
| `/permissions` | 현재 권한 상태 확인 |
| `/config` | 설정 확인 |
| `/plugin` | 플러그인 상태 확인 |
| `/mcp` | MCP 서버 상태 확인 |
| Ctrl+R | 트랜스크립트 모드 (디버깅) |

## API 프로바이더 지원

| 프로바이더 | 설명 |
|-----------|------|
| Anthropic API | 기본 프로바이더 |
| AWS Bedrock | Amazon 클라우드 |
| Google Vertex AI | Google 클라우드 |
| Microsoft Foundry | Azure 클라우드 |
| OpenAI-compatible | `ANTHROPIC_BASE_URL`로 커스텀 엔드포인트 |

## 성능 최적화

### 시작 성능

- 병렬 키체인 읽기
- 지연 로딩 (deferred loading)
- 네이티브 Bash 명령 파싱 모듈 (메모리 누수 해결)

### 스트리밍

- 라인별 응답 스트리밍
- MCP 도구 결과 축소 (UI 깔끔함)

### 메모리 관리

- 스트리밍 버퍼 메모리 누수 수정
- 훅 완료 메시지 메모리 누수 수정
- 프롬프트 캐시 인식 컴팩션

## 팀 에이전트

| 기능 | 설명 |
|------|------|
| 모델 상속 | 팀 에이전트가 리더의 모델 상속 |
| SendMessage 자동 재개 | 중지된 백그라운드 에이전트 자동 재개 |
| 부분 결과 보존 | 백그라운드 에이전트 종료 시 부분 결과 유지 |
| 에이전트 이름 표시 | 터미널 타이틀에 에이전트 이름 |

## OTEL 메트릭

- Active Time 추적
- 리소스 정보 수집
- 성능 모니터링 지원
