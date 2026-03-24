FROM --platform=linux/arm64 node:20-slim

ARG CLAUDE_CODE_VERSION=latest

# 최소 의존성만 설치
RUN apt-get update && apt-get install -y --no-install-recommends \
  git \
  curl \
  jq \
  ripgrep \
  ca-certificates \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

# non-root 사용자 설정
ARG USERNAME=claude
RUN useradd -m -s /bin/bash ${USERNAME}

# 작업 디렉토리
RUN mkdir -p /workspace /home/${USERNAME}/.claude && \
  chown -R ${USERNAME}:${USERNAME} /workspace /home/${USERNAME}/.claude

WORKDIR /workspace

# Claude Code 설치
USER ${USERNAME}
ENV NPM_CONFIG_PREFIX=/home/${USERNAME}/.npm-global
ENV PATH=$PATH:/home/${USERNAME}/.npm-global/bin
RUN npm install -g @anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}

# 기본 엔트리포인트
ENTRYPOINT ["claude"]
