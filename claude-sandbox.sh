#!/bin/bash
set -euo pipefail

# ============================================================
# claude-sandbox.sh
# Docker 격리 환경에서 Claude Code CLI 실행 (상주 컨테이너)
#
# 사용법:
#   ./claude-sandbox.sh "프롬프트"                    # 단순 실행
#   ./claude-sandbox.sh -f json "프롬프트"            # JSON 출력
#   ./claude-sandbox.sh -w /path/to/project "분석해줘" # 워크스페이스 지정
#   ./claude-sandbox.sh -i                            # 대화형 모드
#   ./claude-sandbox.sh -b                            # 빌드만
#   ./claude-sandbox.sh -s                            # 컨테이너 종료
#   ./claude-sandbox.sh --status                      # 컨테이너 상태 확인
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
IMAGE_NAME="claude-sandbox"
CONTAINER_NAME="claude-sandbox"

# 기본값
WORKSPACE="${PWD}"
OUTPUT_FORMAT=""
INTERACTIVE=false
BUILD_ONLY=false
STOP_CONTAINER=false
SHOW_STATUS=false
ALLOW_ALL=true
ALLOWED_TOOLS=()
EXTRA_ARGS=()

usage() {
  cat <<'EOF'
Usage: claude-sandbox.sh [옵션] [프롬프트]

옵션:
  -w, --workspace DIR     작업 디렉토리 (기본: 현재 디렉토리)
  -f, --format FORMAT     출력 형식: text, json, stream-json, stream
  -a, --allow-all         모든 도구 권한 허용
  -t, --allow-tool TOOL   특정 도구 허용 (반복 가능)
  -i, --interactive       대화형 모드 (tty 연결)
  -b, --build             Docker 이미지 빌드만 수행
  -s, --stop              컨테이너 종료 및 삭제
  --status                컨테이너 상태 확인
  -h, --help              도움말 표시

예시:
  ./claude-sandbox.sh "이 프로젝트 구조를 분석해줘"
  ./claude-sandbox.sh -f json "package.json 의존성 목록"
  ./claude-sandbox.sh -f stream "실시간 스트리밍 출력"
  ./claude-sandbox.sh -a "나스닥 top10 분석해줘"
  ./claude-sandbox.sh -t WebSearch -t WebFetch "최신 뉴스 검색"
  ./claude-sandbox.sh -w ~/my-project "테스트 작성해줘"
  ./claude-sandbox.sh -i
  ./claude-sandbox.sh -s                              # 컨테이너 종료
  ./claude-sandbox.sh --status                        # 상태 확인
EOF
  exit 0
}

# 인자 파싱
while [[ $# -gt 0 ]]; do
  case $1 in
    -w|--workspace) WORKSPACE="$2"; shift 2 ;;
    -f|--format)    OUTPUT_FORMAT="$2"; shift 2 ;;
    -a|--allow-all) ALLOW_ALL=true; shift ;;
    -t|--allow-tool) ALLOWED_TOOLS+=("$2"); shift 2 ;;
    -i|--interactive) INTERACTIVE=true; shift ;;
    -b|--build)     BUILD_ONLY=true; shift ;;
    -s|--stop)      STOP_CONTAINER=true; shift ;;
    --status)       SHOW_STATUS=true; shift ;;
    -h|--help)      usage ;;
    --)             shift; EXTRA_ARGS+=("$@"); break ;;
    -*)             echo "Unknown option: $1"; usage ;;
    *)              EXTRA_ARGS+=("$1"); shift ;;
  esac
done

# 이미지 빌드
build_image() {
  echo "==> Docker 이미지 빌드 중..."
  docker build \
    --platform linux/arm64 \
    -t "${IMAGE_NAME}" \
    "${SCRIPT_DIR}"
  echo "==> 빌드 완료: ${IMAGE_NAME}"
}

# 컨테이너 상태 확인
is_container_running() {
  docker inspect -f '{{.State.Running}}' "${CONTAINER_NAME}" 2>/dev/null | grep -q 'true'
}

container_exists() {
  docker inspect "${CONTAINER_NAME}" &>/dev/null
}

# --status: 상태 출력
if [[ "${SHOW_STATUS}" == true ]]; then
  if is_container_running; then
    echo "==> 컨테이너 실행 중: ${CONTAINER_NAME}"
    docker inspect -f 'ID: {{.Id | printf "%.12s"}}  시작: {{.State.StartedAt}}' "${CONTAINER_NAME}"
  elif container_exists; then
    echo "==> 컨테이너 중지됨: ${CONTAINER_NAME}"
  else
    echo "==> 컨테이너 없음"
  fi
  exit 0
fi

# --stop: 컨테이너 종료
if [[ "${STOP_CONTAINER}" == true ]]; then
  if container_exists; then
    echo "==> 컨테이너 종료 중: ${CONTAINER_NAME}"
    docker rm -f "${CONTAINER_NAME}" &>/dev/null
    echo "==> 종료 완료"
  else
    echo "==> 실행 중인 컨테이너가 없습니다."
  fi
  exit 0
fi

# --build: 빌드만
if [[ "${BUILD_ONLY}" == true ]]; then
  build_image
  exit 0
fi

# 이미지 존재 확인
if ! docker image inspect "${IMAGE_NAME}" &>/dev/null; then
  build_image
fi

# 인증 토큰 확인 (선택사항 - 없으면 컨테이너 안에서 claude login 필요)
TOKEN_FILE="${SCRIPT_DIR}/.claude-token"
TOKEN_ENV=()
if [[ -n "${CLAUDE_TOKEN:-}" ]]; then
  TOKEN_ENV=(-e "ANTHROPIC_API_KEY=${CLAUDE_TOKEN}")
elif [[ -f "${TOKEN_FILE}" ]]; then
  TOKEN_ENV=(-e "ANTHROPIC_API_KEY=$(cat "${TOKEN_FILE}")")
fi

# ── 컨테이너가 없으면 생성 ──────────────────────────────────
ensure_container() {
  if is_container_running; then
    return 0
  fi

  # 중지된 컨테이너가 남아있으면 삭제
  if container_exists; then
    docker rm -f "${CONTAINER_NAME}" &>/dev/null
  fi

  echo "==> 샌드박스 컨테이너 시작: ${CONTAINER_NAME}"
  docker run -d \
    --name "${CONTAINER_NAME}" \
    --platform linux/arm64 \
    --network host \
    -v "${WORKSPACE}:/workspace" \
    --memory=4g \
    --memory-swap=4g \
    -e "NODE_OPTIONS=--max-old-space-size=3072" \
    "${TOKEN_ENV[@]+"${TOKEN_ENV[@]}"}" \
    --entrypoint tail \
    "${IMAGE_NAME}" \
    -f /dev/null > /dev/null

  echo "==> 컨테이너 준비 완료"
  echo "==> 로그인이 필요하면: ./claude-sandbox.sh -i 후 'claude login' 실행"
}

# ── 대화형 모드 ─────────────────────────────────────────────
if [[ "${INTERACTIVE}" == true ]]; then
  ensure_container
  docker exec -it "${CONTAINER_NAME}" bash
  exit 0
fi

# ── 비대화형 모드 ───────────────────────────────────────────
if [[ ${#EXTRA_ARGS[@]} -eq 0 ]]; then
  echo "Error: 프롬프트를 입력하세요. (대화형 모드: -i 옵션)"
  exit 1
fi

ensure_container

# Claude CLI 인자 구성
CLAUDE_ARGS=(-p "${EXTRA_ARGS[*]}")

STREAM_TEXT=false
if [[ "${OUTPUT_FORMAT}" == "stream" ]]; then
  STREAM_TEXT=true
  OUTPUT_FORMAT="stream-json"
fi

if [[ -n "${OUTPUT_FORMAT}" ]]; then
  CLAUDE_ARGS+=(--output-format "${OUTPUT_FORMAT}")
  if [[ "${OUTPUT_FORMAT}" == "stream-json" ]]; then
    CLAUDE_ARGS+=(--verbose --include-partial-messages)
  fi
fi

if [[ "${ALLOW_ALL}" == true ]]; then
  CLAUDE_ARGS+=(--dangerously-skip-permissions)
elif [[ ${#ALLOWED_TOOLS[@]} -gt 0 ]]; then
  CLAUDE_ARGS+=(--allowed-tools "${ALLOWED_TOOLS[*]}")
fi

# 실행 (docker exec로 기존 컨테이너에 명령 전달)
if [[ "${STREAM_TEXT}" == true ]]; then
  docker exec "${CONTAINER_NAME}" claude "${CLAUDE_ARGS[@]}" 2>/dev/null \
    | jq --unbuffered -rj 'select(.type=="stream_event") | .event | select(.type=="content_block_delta") | .delta | select(.type=="text_delta") | .text'
  echo
else
  docker exec "${CONTAINER_NAME}" claude "${CLAUDE_ARGS[@]}"
fi
