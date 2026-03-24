#!/usr/bin/env bash
set -euo pipefail

# ── 설정 ──────────────────────────────────────────────
SANDBOX="${SANDBOX:-claude}"
PROJECT="${PROJECT:-$(pwd)}"

# ── 사용법 ────────────────────────────────────────────
usage() {
  cat <<'USAGE'
Usage:
  ask-claude "나스닥 top10 종목 알려줘"
  ask-claude -r                          # 대화형 모드 (반복 질문)
  echo "질문" | ask-claude               # 파이프 입력

Options:
  -r, --repl    대화형 모드 (quit/exit로 종료)
  -h, --help    도움말
USAGE
  exit 0
}

# ── 질문 실행 ─────────────────────────────────────────
ask() {
  local question="$1"
  "$SANDBOX" -p --verbose --output-format stream-json --include-partial-messages "$question" 2>/dev/null \
    | jq --unbuffered -rj 'select(.type=="stream_event") | .event | select(.type=="content_block_delta") | .delta | select(.type=="text_delta") | .text'
  echo
}

# ── 메인 ──────────────────────────────────────────────
main() {
  # 도움말
  [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && usage

  # 대화형 모드
  if [[ "${1:-}" == "-r" || "${1:-}" == "--repl" ]]; then
    echo "🔮 Claude에게 질문하세요 (quit으로 종료)"
    while true; do
      printf "\n❓ > "
      read -r question
      [[ "$question" == "quit" || "$question" == "exit" || -z "$question" ]] && break
      echo ""
      ask "$question"
    done
    exit 0
  fi

  # 인자로 질문 전달
  if [[ $# -gt 0 ]]; then
    ask "$*"
    exit 0
  fi

  # 파이프 입력
  if [[ ! -t 0 ]]; then
    question=$(cat)
    ask "$question"
    exit 0
  fi

  # 아무것도 없으면 프롬프트
  printf "❓ 질문: "
  read -r question
  [[ -n "$question" ]] && ask "$question"
}

main "$@"
