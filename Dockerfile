FROM --platform=linux/arm64 node:20-slim

ARG CLAUDE_CODE_VERSION=latest

# 시스템 의존성 + Playwright 브라우저 의존성 설치
RUN apt-get update && apt-get install -y --no-install-recommends \
  git \
  curl \
  jq \
  ripgrep \
  ca-certificates \
  # Playwright Chromium 의존성
  libnss3 \
  libnspr4 \
  libdbus-1-3 \
  libatk1.0-0 \
  libatk-bridge2.0-0 \
  libcups2 \
  libdrm2 \
  libxkbcommon0 \
  libatspi2.0-0 \
  libxcomposite1 \
  libxdamage1 \
  libxfixes3 \
  libxrandr2 \
  libgbm1 \
  libpango-1.0-0 \
  libcairo2 \
  libasound2 \
  libwayland-client0 \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

# non-root 사용자 설정
ARG USERNAME=claude
RUN useradd -m -s /bin/bash ${USERNAME}

# 작업 디렉토리
RUN mkdir -p /workspace /home/${USERNAME}/.claude && \
  chown -R ${USERNAME}:${USERNAME} /workspace /home/${USERNAME}/.claude

WORKDIR /workspace

# Claude Code + Playwright 설치
USER ${USERNAME}
ENV NPM_CONFIG_PREFIX=/home/${USERNAME}/.npm-global
ENV PATH=$PATH:/home/${USERNAME}/.npm-global/bin
RUN npm install -g @anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}
RUN npm install -g playwright
RUN npx playwright install chromium

# 기본 엔트리포인트
ENTRYPOINT ["claude"]
