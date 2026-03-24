# ask-claude.sh

Claude Code CLI를 간편하게 사용하기 위한 래퍼 스크립트.

## 설치

```bash
chmod +x ./sandbox/ask-claude.sh

# (선택) PATH에 추가
ln -s "$(pwd)/sandbox/ask-claude.sh" /usr/local/bin/ask-claude
```

## 사용법

### 1. 직접 질문

```bash
./sandbox/ask-claude.sh "나스닥 top10 종목 알려줘"
./sandbox/ask-claude.sh "파이썬으로 피보나치 함수 짜줘"
```

### 2. 파이프 입력

```bash
echo "1+1은?" | ./sandbox/ask-claude.sh
cat question.txt | ./sandbox/ask-claude.sh
```

### 3. 대화형 모드 (REPL)

연속으로 질문하고 싶을 때 사용. `quit` 또는 `exit`로 종료.

```bash
./sandbox/ask-claude.sh -r
```

```
🔮 Claude에게 질문하세요 (quit으로 종료)

❓ > 리액트 useEffect 설명해줘
(응답...)

❓ > quit
```

### 4. 프롬프트 모드

인자 없이 실행하면 질문을 입력받음.

```bash
./sandbox/ask-claude.sh
❓ 질문: 도커 컨테이너 목록 보는 명령어는?
```

## 옵션

| 옵션 | 설명 |
|------|------|
| `-r`, `--repl` | 대화형 모드 (반복 질문) |
| `-h`, `--help` | 도움말 출력 |

## 환경변수

| 변수 | 기본값 | 설명 |
|------|--------|------|
| `SANDBOX` | `claude` | 사용할 CLI 명령어 |
| `PROJECT` | 현재 디렉토리 | 프로젝트 경로 |

```bash
# 예시: 다른 CLI 명령어 사용
SANDBOX=/usr/local/bin/claude ./sandbox/ask-claude.sh "질문"
```

## 특징

- 실시간 스트리밍 출력 (토큰 단위로 응답이 바로 표시됨)
- `jq` 기반 stream-json 파싱

## 요구사항

- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code) 설치 필요
- `jq` 설치 필요 (`brew install jq`)
