# claude-code-sandbox

Docker 격리 환경에서 Claude Code CLI를 안전하게 실행하기 위한 도구 모음.

## 구성

```
├── claude-sandbox.sh   # Docker 컨테이너에서 Claude Code 실행
├── ask-claude.sh       # Claude Code CLI 래퍼 (스트리밍 출력)
├── claude-batch.sh     # 여러 프롬프트를 순차/병렬로 일괄 실행
├── Dockerfile          # Claude Code 격리 환경 이미지
└── docs/               # Claude Code 내부 구조 분석 문서
```

## 요구사항

- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code) 설치
- Docker (sandbox 모드 사용 시)
- `jq` (`brew install jq`)

## 사용법

### 1. Docker Sandbox 실행 (`claude-sandbox.sh`)

호스트와 격리된 Docker 컨테이너에서 Claude Code를 실행합니다. 워크스페이스는 읽기 전용으로 마운트되며, 인증 정보는 호스트의 `~/.claude`에서 자동 전달됩니다.

```bash
# 프롬프트 실행
./claude-sandbox.sh "이 프로젝트 구조를 분석해줘"

# JSON 출력
./claude-sandbox.sh -f json "package.json 의존성 목록"

# 워크스페이스 지정
./claude-sandbox.sh -w ~/my-project "테스트 작성해줘"

# 모든 도구 권한 허용
./claude-sandbox.sh -a "나스닥 top10 분석해줘"

# 특정 도구만 허용
./claude-sandbox.sh -t WebSearch -t WebFetch "최신 뉴스 검색"

# 대화형 모드 (bash 진입)
./claude-sandbox.sh -i

# 이미지 빌드만
./claude-sandbox.sh -b
```

### 2. 간편 질문 (`ask-claude.sh`)

Claude Code CLI를 직접 호출하는 경량 래퍼. 실시간 스트리밍 출력을 지원합니다.

```bash
# 직접 질문
./ask-claude.sh "파이썬으로 피보나치 함수 짜줘"

# 파이프 입력
cat question.txt | ./ask-claude.sh

# 대화형 모드 (반복 질문, quit으로 종료)
./ask-claude.sh -r
```

### 3. 배치 실행 (`claude-batch.sh`)

프롬프트 파일을 읽어 순차 또는 병렬로 일괄 실행합니다.

```bash
# prompts.txt 작성 (한 줄에 하나의 프롬프트)
echo "이 코드를 분석해줘" > prompts.txt
echo "테스트를 작성해줘" >> prompts.txt

# 순차 실행
./claude-batch.sh prompts.txt

# 3개 병렬 실행 + 결과 저장
./claude-batch.sh -p 3 -o results/ prompts.txt
```

## 인증

호스트에서 먼저 `claude login`을 완료해야 합니다. Sandbox는 `~/.claude`와 `~/.claude.json`을 컨테이너에 마운트합니다.

API 키를 직접 사용할 경우:

```bash
# 환경변수
CLAUDE_TOKEN=sk-xxx ./claude-sandbox.sh "질문"

# 또는 파일
echo "sk-xxx" > .claude-token
./claude-sandbox.sh "질문"
```

## docs/

`docs/` 디렉토리에는 Claude Code의 내부 구조를 분석한 문서가 포함되어 있습니다:

- 플러그인, 스킬, 훅, 에이전트 시스템
- 설정 및 보안 모델
- CI/CD 자동화 패턴
