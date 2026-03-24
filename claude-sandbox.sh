#!/bin/bash
set -euo pipefail

# ============================================================
# claude-sandbox.sh
# Docker 격리 환경에서 Claude Code CLI 실행
#
# 사용법:
#   ./claude-sandbox.sh "프롬프트"                    # 단순 실행
#   ./claude-sandbox.sh -f json "프롬프트"            # JSON 출력
#   ./claude-sandbox.sh -w /path/to/project "분석해줘" # 워크스페이스 지정
#   ./claude-sandbox.sh -i                            # 대화형 모드
#   ./claude-sandbox.sh -b                            # 빌드만
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
IMAGE_NAME="claude-sandbox"
CONTAINER_NAME="claude-sandbox-$$"

# 기본값
WORKSPACE="${PWD}"
OUTPUT_FORMAT=""
INTERACTIVE=false
BUILD_ONLY=false
ALLOW_ALL=false
ALLOWED_TOOLS=()
EXTRA_ARGS=()

usage() {
  cat <<'EOF'
Usage: claude-sandbox.sh [옵션] [프롬프트]

옵션:
  -w, --workspace DIR     작업 디렉토리 (기본: 현재 디렉토리)
  -f, --format FORMAT     출력 형식: text, json, stream-json
  -a, --allow-all         모든 도구 권한 허용
  -t, --allow-tool TOOL   특정 도구 허용 (반복 가능)
  -i, --interactive       대화형 모드 (tty 연결)
  -b, --build             Docker 이미지 빌드만 수행
  -h, --help              도움말 표시

예시:
  ./claude-sandbox.sh "이 프로젝트 구조를 분석해줘"
  ./claude-sandbox.sh -f json "package.json 의존성 목록"
  ./claude-sandbox.sh -a "나스닥 top10 분석해줘"
  ./claude-sandbox.sh -t WebSearch -t WebFetch "최신 뉴스 검색"
  ./claude-sandbox.sh -w ~/my-project "테스트 작성해줘"
  ./claude-sandbox.sh -i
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
    -h|--help)      usage ;;
    --)             shift; EXTRA_ARGS+=("$@"); break ;;
    -*)             echo "Unknown option: $1"; usage ;;
    *)              EXTRA_ARGS+=("$1"); shift ;;
  esac
done

# 이미지 빌드 (없거나 --build 시)
build_image() {
  echo "==> Docker 이미지 빌드 중..."
  docker build \
    --platform linux/arm64 \
    -t "${IMAGE_NAME}" \
    "${SCRIPT_DIR}"
  echo "==> 빌드 완료: ${IMAGE_NAME}"
}

if [[ "${BUILD_ONLY}" == true ]]; then
  build_image
  exit 0
fi

# 이미지 존재 확인
if ! docker image inspect "${IMAGE_NAME}" &>/dev/null; then
  build_image
fi

# Claude 인증 정보 확인
CLAUDE_CONFIG_DIR="${HOME}/.claude"
CLAUDE_CONFIG_JSON="${HOME}/.claude.json"
if [[ ! -d "${CLAUDE_CONFIG_DIR}" ]]; then
  echo "Error: ${CLAUDE_CONFIG_DIR} 가 없습니다."
  echo "먼저 호스트에서 'claude login' 을 실행해주세요."
  exit 1
fi
if [[ ! -f "${CLAUDE_CONFIG_JSON}" ]]; then
  echo "Error: ${CLAUDE_CONFIG_JSON} 가 없습니다."
  echo "먼저 호스트에서 'claude login' 을 실행해주세요."
  exit 1
fi

# 대화형 여부에 따라 마운트 모드 결정
if [[ "${INTERACTIVE}" == true ]]; then
  MOUNT_MODE="rw"
else
  MOUNT_MODE="ro"
fi

# Docker 실행 인자 구성
DOCKER_ARGS=(
  run --rm
  --name "${CONTAINER_NAME}"
  --platform linux/arm64
  --network host
  -v "${CLAUDE_CONFIG_DIR}:/home/claude/.claude:${MOUNT_MODE}"
  -v "${CLAUDE_CONFIG_JSON}:/home/claude/.claude.json:${MOUNT_MODE}"
  -v "${WORKSPACE}:/workspace"
  --memory=4g
  --memory-swap=4g
  -e "NODE_OPTIONS=--max-old-space-size=3072"
)

# 인증 토큰 전달 (CLAUDE_TOKEN 환경변수 또는 .claude-token 파일)
TOKEN_FILE="${SCRIPT_DIR}/.claude-token"
if [[ -n "${CLAUDE_TOKEN:-}" ]]; then
  DOCKER_ARGS+=(-e "ANTHROPIC_API_KEY=${CLAUDE_TOKEN}")
elif [[ -f "${TOKEN_FILE}" ]]; then
  DOCKER_ARGS+=(-e "ANTHROPIC_API_KEY=$(cat "${TOKEN_FILE}")")
fi

# Claude CLI 인자 구성
CLAUDE_ARGS=()

if [[ "${INTERACTIVE}" == true ]]; then
  # 대화형 모드: bash로 진입 (claude login, claude 등 직접 실행)
  DOCKER_ARGS+=(-it --entrypoint bash)
else
  # 비대화형 모드
  if [[ ${#EXTRA_ARGS[@]} -eq 0 ]]; then
    echo "Error: 프롬프트를 입력하세요. (대화형 모드: -i 옵션)"
    exit 1
  fi
  CLAUDE_ARGS+=(-p "${EXTRA_ARGS[*]}")

  if [[ -n "${OUTPUT_FORMAT}" ]]; then
    CLAUDE_ARGS+=(--output-format "${OUTPUT_FORMAT}")
    # stream-json은 --verbose 필요
    if [[ "${OUTPUT_FORMAT}" == "stream-json" ]]; then
      CLAUDE_ARGS+=(--verbose)
    fi
  fi

  # 도구 권한 설정
  if [[ "${ALLOW_ALL}" == true ]]; then
    CLAUDE_ARGS+=(--permission-mode auto)
  elif [[ ${#ALLOWED_TOOLS[@]} -gt 0 ]]; then
    CLAUDE_ARGS+=(--allowed-tools "${ALLOWED_TOOLS[*]}")
  fi
fi

# 실행
if [[ ${#CLAUDE_ARGS[@]} -gt 0 ]]; then
  docker "${DOCKER_ARGS[@]}" "${IMAGE_NAME}" "${CLAUDE_ARGS[@]}"
else
  docker "${DOCKER_ARGS[@]}" "${IMAGE_NAME}"
fi
