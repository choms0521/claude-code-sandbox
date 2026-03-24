# 보안 모델

## 개요

Claude Code는 다층 방어(Defense in Depth) 원칙에 따라 권한 시스템, Bash 샌드박싱, 이벤트 훅, 보안 가이드 플러그인의 4중 보안 계층을 구현한다.

## 보안 계층 구조

```
┌─────────────────────────────────────────────┐
│  1. Permission System (권한 시스템)           │
│     - allow / ask / deny 규칙                │
│     - 5단계 설정 계층 (Enterprise → Local)    │
│     - 도구별, 명령별, 경로별 필터링             │
├─────────────────────────────────────────────┤
│  2. Bash Sandbox (Bash 격리)                 │
│     - 파일시스템 읽기/쓰기 제한                │
│     - 네트워크 도메인 화이트리스트              │
│     - Unix 소켓 제어                          │
├─────────────────────────────────────────────┤
│  3. Hook System (이벤트 기반 검증)             │
│     - PreToolUse: 실행 전 검증/차단            │
│     - PostToolUse: 실행 후 피드백              │
│     - 커맨드 훅 (결정적) + 프롬프트 훅 (LLM)   │
├─────────────────────────────────────────────┤
│  4. Security Guidance Plugin (패턴 감지)      │
│     - 12개 보안 안티패턴 자동 감지              │
│     - 파일 편집 시 실시간 경고                  │
│     - 세션별 중복 경고 방지                    │
└─────────────────────────────────────────────┘
```

## 취약점 보고

- **프로그램**: HackerOne VDP (Vulnerability Disclosure Program)
- **보고 경로**: https://hackerone.com/anthropic-vdp
- **관리 주체**: Anthropic

## Security Guidance 플러그인

### 감지하는 12가지 보안 안티패턴

| # | 패턴 | 감지 대상 | 권장 대안 |
|---|------|----------|----------|
| 1 | GitHub Actions 명령 주입 | `.github/workflows/*.yml`의 `run:` | 환경 변수 방식 |
| 2 | Child Process Exec 주입 | `child_process.exec()`, `execSync()` | `execFileNoThrow` 유틸리티 |
| 3 | 동적 코드 평가 | `new Function()` | 정적 코드 실행 |
| 4 | Eval 주입 | `eval()` | `JSON.parse()` 등 |
| 5 | React XSS | `dangerouslySetInnerHTML` | DOMPurify 등 HTML 새니타이저 |
| 6 | DOM 기반 XSS | `document.write()`, `.innerHTML =` | DOM 조작 메서드 |
| 7 | Pickle 역직렬화 | `pickle` | 안전한 직렬화 포맷 |
| 8 | OS 명령 주입 | `os.system()` | `subprocess.run()` with list args |

### 훅 동작 방식

```python
# security_reminder_hook.py 동작 흐름
1. stdin으로 도구 입력 JSON 수신
2. 파일 경로 및 내용에서 보안 패턴 매칭
3. 세션 상태 파일 확인 (중복 경고 방지)
4. 매칭 시:
   - exit code 2 → 도구 실행 차단 + 보안 메시지
   - 세션 상태에 경고 기록
5. 30일 이상 된 상태 파일 자동 정리
```

## 보호 디렉토리

`bypassPermissions` 모드에서도 보호되는 디렉토리:

| 디렉토리 | 보호 수준 |
|----------|----------|
| `.git/` | 쓰기 불가 (추가 프롬프트 필요) |
| `.claude/` | 쓰기 불가 (추가 프롬프트 필요) |

## 탈출 장치 (Escape Hatches) 관리

Claude Code는 명시적 `dangerously*` 접두사로 탈출 장치를 제공하되, 엔터프라이즈에서 차단 가능하다.

| 탈출 장치 | 설명 | 차단 방법 |
|-----------|------|----------|
| `--dangerously-skip-permissions` | 권한 확인 우회 | `disableBypassPermissionsMode: "disable"` |
| `bypassPermissions` 모드 | 관리자 오버라이드 | Enterprise managed settings |
| `dangerouslyDisableSandbox` | Bash 도구의 샌드박스 비활성화 | `allowUnsandboxedCommands: false` |

## Bash 커맨드 검증 예시

`bash_command_validator_example.py`:

```python
# PreToolUse 훅으로 Bash 명령 검증
# stdin으로 JSON 수신 → tool_input.command 분석

# 종료 코드:
# 0 → 성공 (도구 진행)
# 1 → 비차단 오류 (stderr → 사용자에게만 표시)
# 2 → 차단 오류 (stderr → Claude에게 피드백, 도구 차단)

# 예시 규칙:
# grep → rg (ripgrep) 대체 제안
# find -name → rg --files 대체 제안
```

## 주요 보안 수정 이력

| 이슈 | 설명 | 수정 내용 |
|------|------|----------|
| PreToolUse 우회 | `allow` 반환이 `deny` 규칙 우회 | deny 규칙 우선 적용 |
| 샌드박스 무음 비활성화 | 의존성 누락 시 경고 없이 비활성화 | 시작 시 가시적 경고 표시 |
| 중첩 스킬 발견 | `node_modules`에서 스킬 로드 | `.gitignore` 디렉토리 제외 |
| Bash 명령 파싱 | Heredoc, 개행, 와일드카드 | 네이티브 파싱 모듈로 교체 |
| MCP 서버 거부 | deny 규칙이 도구 목록에 미반영 | 모델 전송 전 도구 제거 |
| 파일 접근 | 절대 경로로 `allowWrite` 미작동 | 절대 경로 지원 추가 |

## 보안 설계 원칙

1. **다층 방어**: 권한 + 샌드박스 + 훅 + 플러그인
2. **최소 권한**: deny-by-default, 명시적 allow
3. **투명한 탈출 장치**: `dangerously*` 접두사로 위험성 표시
4. **세션 범위 상태**: 보안 훅 상태는 세션 단위
5. **무음 실패 금지**: 비활성화된 보안 기능은 가시적 경고
6. **결정적 검증**: 커맨드 훅으로 빠르고 신뢰성 있는 검사
7. **유연한 검증**: 프롬프트 훅으로 컨텍스트 인식 판단
8. **환경 격리**: 엔터프라이즈는 managed-only 설정 강제
9. **훅 투명성**: 권한 프롬프트에 훅 출처 표시
10. **훅 핫스왑 방지**: 세션 시작 시 1회 로드 (악용 방지)
