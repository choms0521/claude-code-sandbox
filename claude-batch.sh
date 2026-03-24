#!/bin/bash
set -euo pipefail

# ============================================================
# claude-batch.sh
# 여러 프롬프트를 순차/병렬로 실행하고 결과를 수집
#
# 사용법:
#   ./claude-batch.sh prompts.txt                # 순차 실행
#   ./claude-batch.sh -p 3 prompts.txt           # 3개 병렬
#   ./claude-batch.sh -o results/ prompts.txt    # 결과 저장
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SANDBOX="${SCRIPT_DIR}/claude-sandbox.sh"

# 기본값
PARALLEL=1
OUTPUT_DIR=""
WORKSPACE="${PWD}"
FORMAT="json"

usage() {
  cat <<'EOF'
Usage: claude-batch.sh [옵션] <prompts-file>

prompts-file: 한 줄에 하나의 프롬프트가 담긴 텍스트 파일

옵션:
  -p, --parallel N       동시 실행 수 (기본: 1)
  -o, --output DIR       결과 저장 디렉토리
  -w, --workspace DIR    작업 디렉토리 (기본: 현재)
  -f, --format FORMAT    출력 형식: text, json (기본: json)
  -h, --help             도움말

예시:
  echo "이 코드를 분석해줘" > prompts.txt
  echo "테스트를 작성해줘" >> prompts.txt
  ./claude-batch.sh -p 2 -o results/ prompts.txt
EOF
  exit 0
}

# 인자 파싱
while [[ $# -gt 0 ]]; do
  case $1 in
    -p|--parallel)  PARALLEL="$2"; shift 2 ;;
    -o|--output)    OUTPUT_DIR="$2"; shift 2 ;;
    -w|--workspace) WORKSPACE="$2"; shift 2 ;;
    -f|--format)    FORMAT="$2"; shift 2 ;;
    -h|--help)      usage ;;
    *)              PROMPTS_FILE="$1"; shift ;;
  esac
done

if [[ -z "${PROMPTS_FILE:-}" ]]; then
  echo "Error: prompts 파일을 지정하세요."
  usage
fi

if [[ ! -f "${PROMPTS_FILE}" ]]; then
  echo "Error: ${PROMPTS_FILE} 파일이 없습니다."
  exit 1
fi

# 출력 디렉토리 생성
if [[ -n "${OUTPUT_DIR}" ]]; then
  mkdir -p "${OUTPUT_DIR}"
fi

# 프롬프트 실행
run_prompt() {
  local idx="$1"
  local prompt="$2"
  local padded_idx
  padded_idx=$(printf "%03d" "${idx}")

  echo "[${padded_idx}] 시작: ${prompt:0:60}..."

  local output
  if output=$("${SANDBOX}" -w "${WORKSPACE}" -f "${FORMAT}" "${prompt}" 2>&1); then
    echo "[${padded_idx}] 완료"
  else
    echo "[${padded_idx}] 실패"
    output="{\"error\": \"execution failed\", \"prompt\": \"${prompt}\"}"
  fi

  if [[ -n "${OUTPUT_DIR}" ]]; then
    echo "${output}" > "${OUTPUT_DIR}/result-${padded_idx}.${FORMAT}"
    echo "[${padded_idx}] 저장: ${OUTPUT_DIR}/result-${padded_idx}.${FORMAT}"
  else
    echo "--- [${padded_idx}] 결과 ---"
    echo "${output}"
    echo "---"
  fi
}

# 실행
IDX=0
PIDS=()

while IFS= read -r prompt || [[ -n "$prompt" ]]; do
  # 빈 줄, 주석 건너뛰기
  [[ -z "$prompt" || "$prompt" == \#* ]] && continue

  IDX=$((IDX + 1))

  if [[ "${PARALLEL}" -le 1 ]]; then
    # 순차 실행
    run_prompt "${IDX}" "${prompt}"
  else
    # 병렬 실행
    run_prompt "${IDX}" "${prompt}" &
    PIDS+=($!)

    # 병렬 수 제한
    if [[ ${#PIDS[@]} -ge ${PARALLEL} ]]; then
      wait "${PIDS[0]}"
      PIDS=("${PIDS[@]:1}")
    fi
  fi
done < "${PROMPTS_FILE}"

# 남은 병렬 작업 대기
for pid in "${PIDS[@]}"; do
  wait "${pid}"
done

echo ""
echo "==> 전체 ${IDX}개 프롬프트 처리 완료"
if [[ -n "${OUTPUT_DIR}" ]]; then
  echo "==> 결과: ${OUTPUT_DIR}/"
fi
