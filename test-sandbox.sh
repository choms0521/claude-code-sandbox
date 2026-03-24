#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SANDBOX="${SCRIPT_DIR}/claude-sandbox.sh"

echo "=== Claude Sandbox 테스트 ==="
echo ""

# 1. 컨테이너 상태
echo "[1/4] 컨테이너 상태 확인"
"${SANDBOX}" --status
echo ""

# 2. Claude CLI 버전
echo "[2/4] Claude CLI 버전"
docker exec claude-sandbox claude --version 2>/dev/null || echo "  ❌ 컨테이너 미실행 - 먼저 ./claude-sandbox.sh -i 로 시작하세요"
echo ""

# 3. Playwright 설치 확인
echo "[3/4] Playwright 설치 확인"
docker exec claude-sandbox npx playwright --version 2>/dev/null || echo "  ❌ Playwright 없음"
echo ""

# 4. Chromium 브라우저 테스트
echo "[4/4] Chromium 브라우저 테스트"
docker exec claude-sandbox node -e "
const { chromium } = require('playwright');
(async () => {
  const browser = await chromium.launch({ headless: true });
  const page = await browser.newPage();
  await page.goto('https://example.com');
  const title = await page.title();
  console.log('  페이지 제목: ' + title);
  console.log('  ✅ Chromium 정상 작동');
  await browser.close();
})().catch(e => console.log('  ❌ ' + e.message));
" 2>/dev/null
echo ""

echo "=== 테스트 완료 ==="
