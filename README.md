# claude-code-sandbox

Docker 격리 환경에서 Claude Code CLI를 안전하게 실행하기 위한 도구 모음.

## 동작 원리

```
┌─────────────────────────────────────────────────────────┐
│ 호스트 (macOS/Linux)                                     │
│                                                         │
│  ./claude-sandbox.sh "질문"                              │
│       │                                                 │
│       ├─ 컨테이너 없으면 → docker run -d (상주 컨테이너 생성) │
│       │                                                 │
│       └─ docker exec claude-sandbox claude -p "질문"     │
│             │                                           │
│  ┌──────────▼──────────────────────────────────────┐    │
│  │ Docker 컨테이너 (claude-sandbox)                  │    │
│  │                                                  │    │
│  │  Node.js 20 + Claude Code CLI + Playwright       │    │
│  │                                                  │    │
│  │  /workspace ← 호스트 작업 디렉토리 마운트           │    │
│  │                                                  │    │
│  │  claude -p "질문" --dangerously-skip-permissions  │    │
│  │       │                                          │    │
│  │       └─→ Anthropic API 호출 → 응답 반환           │    │
│  │                                                  │    │
│  └──────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────┘
```

1. **상주 컨테이너**: 첫 실행 시 `docker run -d`로 컨테이너를 생성하고 `tail -f /dev/null`로 유지. 이후 요청은 `docker exec`로 기존 컨테이너에 명령을 전달하여 매번 컨테이너를 생성하는 오버헤드를 제거.
2. **격리 실행**: Claude Code는 컨테이너 내부에서 실행되므로 호스트 파일시스템에 직접 접근 불가. `/workspace`로 마운트된 디렉토리만 접근 가능.
3. **전체 권한 기본 허용**: 샌드박스 특성상 `--dangerously-skip-permissions`를 기본 적용. 컨테이너 안에서는 파일 쓰기, 명령 실행, 웹 검색 등 모든 도구를 자동 승인.
4. **인증**: 컨테이너 안에서 `claude login`으로 직접 로그인. 호스트 인증 정보와 분리되어 호스트 설정 파일 손상 방지.

## 구성

```
├── claude-sandbox.sh   # Docker 컨테이너에서 Claude Code 실행 (상주 컨테이너)
├── ask-claude.sh       # Claude Code CLI 래퍼 (스트리밍 출력, Docker 불필요)
├── claude-batch.sh     # 여러 프롬프트를 순차/병렬로 일괄 실행
├── Dockerfile          # Claude Code + Playwright + Chromium 격리 환경 이미지
└── docs/               # Claude Code 내부 구조 분석 문서
```

## 요구사항

- Docker
- `jq` (`brew install jq`) - 스트리밍 출력 시 필요
- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code) - `ask-claude.sh` 사용 시 필요

## 시작하기

### 1. 이미지 빌드

```bash
./claude-sandbox.sh -b
```

### 2. 컨테이너 접속 및 로그인

```bash
./claude-sandbox.sh -i       # 컨테이너 bash 진입
claude login                  # Claude 계정 로그인
exit                          # 나오기
```

### 3. 사용

```bash
./claude-sandbox.sh "이 프로젝트 구조를 분석해줘"
```

로그인 상태는 컨테이너를 종료(`-s`)하기 전까지 유지됩니다.

## 사용법

### Docker Sandbox (`claude-sandbox.sh`)

```bash
# 기본 실행
./claude-sandbox.sh "질문"

# 출력 형식 지정
./claude-sandbox.sh -f json "한국의 수도는?"         # JSON 결과
./claude-sandbox.sh -f stream "피보나치 함수 짜줘"   # 실시간 텍스트 스트리밍
./claude-sandbox.sh -f stream-json "질문"            # JSON 스트림 (raw)

# 워크스페이스 지정
./claude-sandbox.sh -w ~/my-project "테스트 작성해줘"

# 특정 도구만 허용
./claude-sandbox.sh -t WebSearch -t WebFetch "최신 뉴스 검색"

# 컨테이너 관리
./claude-sandbox.sh -i          # 대화형 모드 (bash 진입)
./claude-sandbox.sh --status    # 컨테이너 상태 확인
./claude-sandbox.sh -s          # 컨테이너 종료 및 삭제
./claude-sandbox.sh -b          # 이미지 재빌드
```

### 간편 질문 (`ask-claude.sh`)

Docker 없이 호스트의 Claude Code CLI를 직접 호출하는 경량 래퍼. 실시간 스트리밍 출력을 지원합니다.

```bash
./ask-claude.sh "파이썬으로 피보나치 함수 짜줘"      # 직접 질문
cat question.txt | ./ask-claude.sh                   # 파이프 입력
./ask-claude.sh -r                                   # 대화형 모드 (quit으로 종료)
```

### 배치 실행 (`claude-batch.sh`)

프롬프트 파일을 읽어 순차 또는 병렬로 일괄 실행합니다.

```bash
# prompts.txt 작성 (한 줄에 하나의 프롬프트)
echo "이 코드를 분석해줘" > prompts.txt
echo "테스트를 작성해줘" >> prompts.txt

./claude-batch.sh prompts.txt                  # 순차 실행
./claude-batch.sh -p 3 -o results/ prompts.txt # 3개 병렬 + 결과 저장
```

## 인증

**방법 1: 컨테이너 내부 로그인 (권장)**

```bash
./claude-sandbox.sh -i
claude login
exit
```

**방법 2: API 키 사용**

```bash
CLAUDE_TOKEN=sk-xxx ./claude-sandbox.sh "질문"

# 또는 파일
echo "sk-xxx" > .claude-token
./claude-sandbox.sh "질문"
```

## Playwright

Docker 이미지에 Playwright와 Chromium이 사전 설치되어 있어 컨테이너 안에서 브라우저 자동화가 가능합니다.

```bash
# 컨테이너 접속 후 테스트
./claude-sandbox.sh -i
npx playwright --version
node -e "const{chromium}=require('playwright');(async()=>{const b=await chromium.launch();const p=await b.newPage();await p.goto('https://example.com');console.log(await p.title());await b.close()})()"
```

## docs/

`docs/` 디렉토리에는 Claude Code의 내부 구조를 분석한 문서가 포함되어 있습니다:

- 플러그인, 스킬, 훅, 에이전트 시스템
- 설정 및 보안 모델
- CI/CD 자동화 패턴
