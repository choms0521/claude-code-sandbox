# Claude Code 워크스페이스 개요

## 프로젝트 소개

Claude Code는 터미널에서 동작하는 에이전틱 코딩 도구로, 자연어 명령을 통해 개발자의 코딩 작업을 지원한다. npm, Homebrew, 네이티브 인스톨러로 배포된다.

- **최신 버전**: 2.1.81
- **라이선스**: Anthropic PBC Commercial Terms

## 저장소 구조

```
claude-code/
├── plugins/                    # 13개 공식 플러그인
├── examples/                   # 설정 및 훅 예제
├── scripts/                    # GitHub 자동화 스크립트
├── .claude/                    # Claude Code 프로젝트 설정
├── .claude-plugin/             # 플러그인 마켓플레이스 매니페스트
├── .github/                    # CI/CD 워크플로우
├── .devcontainer/              # 개발 컨테이너 설정
├── README.md                   # 메인 문서
├── CHANGELOG.md                # 변경 이력 (2442줄)
├── SECURITY.md                 # 보안 보고 정보
└── LICENSE.md                  # Anthropic 상용 라이선스
```

## 핵심 디렉토리

### plugins/ - 플러그인 생태계

13개의 공식 플러그인이 포함되어 있으며, 각 플러그인은 표준 구조를 따른다.

| 플러그인 | 목적 | 유형 |
|---------|------|------|
| agent-sdk-dev | Agent SDK 프로젝트 스캐폴딩 및 검증 | Commands + Agents |
| claude-opus-4-5-migration | 구 모델에서 자동 마이그레이션 | Skill |
| code-review | 자동 PR 리뷰 (5개 에이전트) | Commands |
| commit-commands | Git 워크플로우 자동화 | Commands |
| explanatory-output-style | 코드 패턴 교육적 인사이트 | Hooks |
| feature-dev | 7단계 기능 개발 워크플로우 | Commands + Agents |
| frontend-design | 고품질 프론트엔드 UI 생성 | Skill |
| hookify | 사용자 설정 가능 훅 | Hooks + Commands + Skills |
| learning-output-style | 대화형 학습 모드 | Hooks |
| plugin-dev | 플러그인 개발 툴킷 (7개 스킬) | Commands + Agents + Skills |
| pr-review-toolkit | PR 리뷰 전문 에이전트 (6개) | Commands + Agents |
| ralph-wiggum | 반복 자기참조 AI 루프 | Commands + Hooks |
| security-guidance | 보안 이슈 감지 훅 | Hooks |

### examples/ - 설정 템플릿

```
examples/
├── settings/
│   ├── settings-lax.json           # 관대한 설정
│   ├── settings-strict.json        # 엔터프라이즈급 제한
│   └── settings-bash-sandbox.json  # 샌드박스 Bash 실행
└── hooks/
    └── bash_command_validator_example.py  # 훅 구현 예시
```

### scripts/ - GitHub 자동화

TypeScript 및 셸 스크립트로 구성:
- 중복 이슈 자동 닫기
- 이슈 라벨 관리
- PR 자동화

### .github/ - CI/CD

12개 GitHub Actions 워크플로우:
- Claude AI 기반 이슈 트리아지 및 중복 감지
- 이슈 수명주기 관리 및 자동 닫기
- PR 자동화

## 설정 시스템 계층

우선순위 (낮은 순 → 높은 순):

1. Enterprise managed settings
2. Organization settings
3. User settings (`~/.claude/settings.json`)
4. Project settings (`.claude/settings.json`)
5. Local overrides (`.claude/settings.local.json`)

## 배포 방식

| 방식 | 명령어/경로 |
|------|------------|
| Homebrew | `brew install claude-code` |
| Native Installer | macOS/Linux/Windows 전용 설치 프로그램 |
| NPM (레거시) | `npm install -g @anthropic-ai/claude-code` |
| Install Script | curl/PowerShell 기반 설치 |

## 핵심 기능

- 터미널 기반 에이전틱 코딩 인터페이스
- 자연어 명령 처리
- 코드베이스 이해 및 분석
- Git 워크플로우 자동화
- 플러그인 생태계 확장
- 멀티에이전트 병렬 실행
- MCP (Model Context Protocol) 서버 통합
- Bash 샌드박싱 및 권한 제어
- 음성 모드, 원격 제어 세션

## 관련 문서

- [01-plugin-system.md](./01-plugin-system.md) - 플러그인 시스템 동작 방식
- [02-skill-system.md](./02-skill-system.md) - 스킬 및 슬래시 커맨드 시스템
- [03-hook-system.md](./03-hook-system.md) - 훅 시스템 동작 방식
- [04-agent-tool-system.md](./04-agent-tool-system.md) - 에이전트 및 도구 시스템
- [05-settings-configuration.md](./05-settings-configuration.md) - 설정 및 구성 시스템
- [06-security-model.md](./06-security-model.md) - 보안 모델
- [07-ci-cd-automation.md](./07-ci-cd-automation.md) - CI/CD 및 GitHub 자동화
- [08-advanced-features.md](./08-advanced-features.md) - 고급 기능 및 최신 변경사항
