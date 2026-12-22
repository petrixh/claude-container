# Coding Agent Development Container
# Based on the official reference implementation with Java 25 support
# Multi-stage build supporting base (Claude Code), opencode, and their
# Docker-in-Docker (dind, opencode-dind) and rootless Podman (podman,
# opencode-podman) variants

ARG NODE_VERSION=22
ARG VARIANT=base

# ========================================
# BASE-COMMON STAGE (shared dependencies)
# Agent-agnostic: tools, Java, Playwright, browsers.
# Agent CLIs (Claude Code, OpenCode) are added in downstream stages.
# ========================================
FROM node:${NODE_VERSION}-trixie AS base-common

ARG TZ=Europe/Helsinki

ENV TZ=${TZ} \
    DEBIAN_FRONTEND=noninteractive \
    NODE_PATH=/usr/local/lib/node_modules \
    PLAYWRIGHT_BROWSERS_PATH=/opt/playwright-browsers \
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1

# Install base dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    gnupg \
    jq \
    less \
    lsb-release \
    openssh-client \
    sudo \
    nano \
    vim \
    wget \
    zsh \
    screen \
    htop \
    # Firewall tools
    iptables \
    dnsutils \
    iputils-ping \
    apt-transport-https \
    # Process tools (ps aux needed by CDP proxy monitor)
    procps \
    # Port forwarding for Playwright CDP (headless shell only binds to localhost)
    socat \
    # Playwright browser dependencies (for Java Playwright)
    libxcursor1 \
    libgtk-3-0 \
    && rm -rf /var/lib/apt/lists/*

# Install GitHub CLI
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg \
    && chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | tee /etc/apt/sources.list.d/github-cli.list > /dev/null \
    && apt-get update \
    && apt-get install -y gh \
    && rm -rf /var/lib/apt/lists/*

# Install Java 25 (Eclipse Temurin/Adoptium)
RUN mkdir -p /etc/apt/keyrings \
    && wget -qO - https://packages.adoptium.net/artifactory/api/gpg/key/public | gpg --dearmor -o /etc/apt/keyrings/adoptium.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/adoptium.gpg] https://packages.adoptium.net/artifactory/deb $(lsb_release -cs) main" | tee /etc/apt/sources.list.d/adoptium.list \
    && apt-get update \
    && apt-get install -y temurin-25-jdk \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Set JAVA_HOME (create symlink for architecture independence)
RUN ln -s /usr/lib/jvm/temurin-25-jdk-* /usr/lib/jvm/temurin-25-jdk
ENV JAVA_HOME=/usr/lib/jvm/temurin-25-jdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"

# Install Playwright globally with Chromium browser (full + headless shell)
# Pre-install browsers so they're included in the image and don't need to be downloaded at runtime
# Create VERSION file documenting compatibility for Java Playwright users
#
# The npm global directories and the browsers must be owned by node: Claude self-updates,
# and Playwright writes to the browsers directory at runtime (__dirlock, .links,
# DEPENDENCIES_VALIDATED). If it can't, it fails or downloads the browsers again.
# Ownership is set in the same RUN that installs the files, because a chown in a later
# layer stores a second copy of every file (1.7 GB for these).
RUN npm install -g playwright \
    && mkdir -p /opt/playwright-browsers \
    && PLAYWRIGHT_BROWSERS_PATH=/opt/playwright-browsers npx playwright install --with-deps chromium \
    && PLAYWRIGHT_VERSION=$(npx playwright --version | sed 's/Version //') \
    && echo "# Playwright Browser Compatibility Info" > /opt/playwright-browsers/VERSION \
    && echo "# Generated at build time - do not edit" >> /opt/playwright-browsers/VERSION \
    && echo "" >> /opt/playwright-browsers/VERSION \
    && echo "PLAYWRIGHT_VERSION=${PLAYWRIGHT_VERSION}" >> /opt/playwright-browsers/VERSION \
    && echo "CHROMIUM_BUILD=$(ls -d /opt/playwright-browsers/chromium-* | head -1 | xargs basename)" >> /opt/playwright-browsers/VERSION \
    && echo "" >> /opt/playwright-browsers/VERSION \
    && echo "# Java Playwright Compatibility:" >> /opt/playwright-browsers/VERSION \
    && echo "# Use com.microsoft.playwright version matching PLAYWRIGHT_VERSION above" >> /opt/playwright-browsers/VERSION \
    && echo "# Example Maven dependency:" >> /opt/playwright-browsers/VERSION \
    && echo "#   <artifactId>playwright</artifactId>" >> /opt/playwright-browsers/VERSION \
    && echo "#   <version>${PLAYWRIGHT_VERSION}</version>" >> /opt/playwright-browsers/VERSION \
    && chown -R node:node /usr/local/lib/node_modules /usr/local/bin /opt/playwright-browsers \
    && chmod -R 755 /opt/playwright-browsers

# Install the Playwright Agent CLI (@playwright/cli) and its required browser.
# Coding agents drive the browser with `playwright-cli` shell commands and concise
# output (no tool schemas / page snapshots held in context), which is fast and
# token-efficient. It bundles its own, newer playwright-core, so it needs its own
# chromium build pre-installed here to avoid a runtime download (which the firewall
# would block). The agent-facing skill is installed further down, once the node
# user's home directory exists.
#
# The final chown/chmod only touches what this step added (still owned by root): even a
# no-op chown of the files from the step above would copy them into this layer.
RUN npm install -g @playwright/cli \
    && CLI_PACKAGE_VERSION=$(npm list -g @playwright/cli --json 2>/dev/null | jq -r '.dependencies["@playwright/cli"].version // empty') \
    && PLAYWRIGHT_BROWSERS_PATH=/opt/playwright-browsers playwright-cli install-browser chromium --with-deps \
    && echo "" >> /opt/playwright-browsers/VERSION \
    && echo "# Playwright Agent CLI (for agent browser automation via shell commands):" >> /opt/playwright-browsers/VERSION \
    && echo "CLI_PACKAGE_VERSION=${CLI_PACKAGE_VERSION}" >> /opt/playwright-browsers/VERSION \
    && echo "CLI_CHROMIUM_BUILD=$(ls -dt /opt/playwright-browsers/chromium-* | head -1 | xargs basename)" >> /opt/playwright-browsers/VERSION \
    && find /opt/playwright-browsers ! -user node ! -type l -exec chmod 755 {} + \
    && find /usr/local/lib/node_modules /usr/local/bin /opt/playwright-browsers \
         ! -user node -exec chown -h node:node {} +

# Configure node user with sudo access
RUN echo "node ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers.d/node \
    && chmod 0440 /etc/sudoers.d/node

# Scripts that run as root live in /usr/local/sbin: /usr/local/bin is writable by
# node (see above), so anything root runs from there could be replaced by the agent.
# container-init narrows the sudo access above at container start if SUDO_* is set.
COPY sudoers-container-init /etc/sudoers.d/container-init
RUN chmod 0440 /etc/sudoers.d/container-init \
    && mkdir -p /usr/local/sbin /usr/local/etc /var/lib/claude-container \
    && chown root:root /usr/local/sbin /usr/local/etc /var/lib/claude-container \
    && chmod 0755 /usr/local/sbin /usr/local/etc /var/lib/claude-container

# Optional SSH server, started by container-init (via setup-ssh) only when
# SSH_PUBLIC_KEY holds at least one valid key. Listens on 2222 for the node user,
# public key login only: password and keyboard-interactive login are disabled,
# so a sudo password (SUDO_PASSWORD_HASH) can't be used over SSH. The drop-in
# sorts first because sshd keeps the first value it reads for each setting.
# Authorized keys come only from SSH_PUBLIC_KEY, in a root-owned file, so the
# agent can't add keys of its own. Host keys are removed so each container
# generates its own on first start instead of sharing the ones in the image.
RUN apt-get update && apt-get install -y --no-install-recommends openssh-server \
    && rm -rf /var/lib/apt/lists/* \
    && rm -f /etc/ssh/ssh_host_* \
    && printf '%s\n' \
        '# Container SSH policy (see setup-ssh). Do not weaken: setup-ssh refuses to' \
        '# start sshd unless public key is the only allowed login method.' \
        'Port 2222' \
        'AuthorizedKeysFile /etc/ssh/authorized_keys/%u' \
        'AuthenticationMethods publickey' \
        'PubkeyAuthentication yes' \
        'PasswordAuthentication no' \
        'KbdInteractiveAuthentication no' \
        'PermitEmptyPasswords no' \
        'PermitRootLogin no' \
        'AllowUsers node' \
        > /etc/ssh/sshd_config.d/00-container.conf \
    && mkdir -p /etc/ssh/authorized_keys \
    && chmod 0755 /etc/ssh/authorized_keys
COPY setup-ssh /usr/local/sbin/setup-ssh
RUN chmod 0755 /usr/local/sbin/setup-ssh

# Create directories for the node user
# ~/.cache/ms-playwright is where Playwright looks when PLAYWRIGHT_BROWSERS_PATH is not
# set (e.g. in a `su - node` shell). Pointing it at the pre-installed browsers means they
# are found there too, instead of being downloaded again.
RUN mkdir -p /home/node/.claude /home/node/.config/gh /home/node/.cache /commandhistory \
    && chown -R node:node /home/node /commandhistory \
    && ln -s /opt/playwright-browsers /home/node/.cache/ms-playwright \
    && chown -h node:node /home/node/.cache/ms-playwright

# Install the Playwright Agent CLI skill into the node user's personal skills
# directory. `playwright-cli install --skills claude` writes to ~/.claude/skills.
# Claude Code reads ~/.claude/skills, and OpenCode also discovers skills there
# (in addition to ~/.config/opencode/skills), so this single copy serves the
# base, opencode and dind variants alike. Baking it into the image keeps it out
# of the user's mounted workspace (no repo pollution) and available everywhere.
#
# `su -` clears the environment, so the browsers path is passed explicitly: without it
# this step doesn't see the pre-installed browsers and downloads its own copy.
RUN su - node -c "PLAYWRIGHT_BROWSERS_PATH=${PLAYWRIGHT_BROWSERS_PATH} playwright-cli install --skills claude"

# Install Oh My Zsh for the node user
USER node
RUN sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended

# Configure zsh with useful aliases
RUN echo '\n# Claude Code aliases' >> /home/node/.zshrc \
    && echo 'alias firewall-reload="sudo /usr/local/sbin/init-firewall.sh"' >> /home/node/.zshrc \
    && echo 'alias firewall-status="sudo /usr/local/sbin/firewall-status"' >> /home/node/.zshrc \
    && echo 'alias playwright-info="playwright-info"' >> /home/node/.zshrc \
    && echo '\n# History settings for persistent history' >> /home/node/.zshrc \
    && echo 'HISTFILE=/commandhistory/.zsh_history' >> /home/node/.zshrc \
    && echo 'HISTSIZE=10000' >> /home/node/.zshrc \
    && echo 'SAVEHIST=10000' >> /home/node/.zshrc \
    # SSH logins don't inherit the container env; load the snapshot setup-ssh writes
    && echo '[[ -n "$SSH_CONNECTION" && -r /var/lib/claude-container/ssh-env ]] && source /var/lib/claude-container/ssh-env' >> /home/node/.zshenv

# ========================================
# BASE STAGE (Claude Code)
# ========================================
FROM base-common AS base

# CLAUDE_CODE_VERSION: pass "latest" (default), "stable", or a specific
# version like "2.1.126". The installer always downloads the newest binary
# and uses this value to set the active launcher target.
ARG CLAUDE_CODE_VERSION=latest
ENV CLAUDE_CODE_VERSION=${CLAUDE_CODE_VERSION}

USER root

# Install Claude Code via the official bash installer.
# Runs as `node` so the binary lands in /home/node/.local/share/claude/...
# with a symlink at /home/node/.local/bin/claude. We add a second symlink
# in /usr/local/bin so the CLI is on PATH for any user.
RUN if [ "${CLAUDE_CODE_VERSION}" = "latest" ]; then \
      su - node -c "curl -fsSL https://claude.ai/install.sh | bash"; \
    else \
      su - node -c "curl -fsSL https://claude.ai/install.sh | bash -s -- ${CLAUDE_CODE_VERSION}"; \
    fi \
    && ln -sf /home/node/.local/bin/claude /usr/local/bin/claude

# Copy firewall, entrypoint, and helper scripts. Root-run scripts go to the
# root-owned /usr/local/sbin; the /usr/local/bin links keep the old paths working.
COPY init-firewall.sh container-init firewall-status entrypoint.sh /usr/local/sbin/
COPY playwright-info.sh /usr/local/bin/playwright-info
COPY allowed-domains.conf /usr/local/etc/allowed-domains.conf
RUN chmod 0755 /usr/local/sbin/init-firewall.sh /usr/local/sbin/container-init \
               /usr/local/sbin/firewall-status /usr/local/sbin/entrypoint.sh \
    && chmod +x /usr/local/bin/playwright-info \
    && ln -sf /usr/local/sbin/init-firewall.sh /usr/local/bin/init-firewall.sh \
    && ln -sf /usr/local/sbin/entrypoint.sh /usr/local/bin/entrypoint.sh

# Set working directory and ensure node user owns it
RUN mkdir -p /workspace && chown node:node /workspace
WORKDIR /workspace

# Switch to node user
USER node

# Set entrypoint and default command
ENTRYPOINT ["/usr/local/sbin/entrypoint.sh"]
CMD ["/bin/zsh"]

# ========================================
# OPENCODE STAGE (sst/opencode)
# ========================================
FROM base-common AS opencode

# OPENCODE_CHANNEL: "v2" (default) or "v1". V2 and V1 ship from different
# installer URLs; keeping this as a build arg means a V1 image is still one
# build away. See OPENCODE_V2_UPGRADE.md.
ARG OPENCODE_CHANNEL=v2
# OPENCODE_VERSION: pass "latest" (default) or a specific version like "2.1.2"
ARG OPENCODE_VERSION=latest
ENV OPENCODE_VERSION=${OPENCODE_VERSION}

# Keep a pinned image from replacing the binary this build just resolved.
ENV OPENCODE_DISABLE_AUTOUPDATE=1

USER root

# Install OpenCode via the official bash installer.
# Runs as `node` so the binary lands in /home/node/.opencode/bin/opencode.
# /usr/local/bin/opencode is a launcher script (opencode-launcher.sh, copied
# below) that puts it on PATH for every user and shell.
# Tar is already provided by the node:trixie base image.
#
# "latest" is resolved explicitly against the update API rather than left to the
# installer. Early V2 scripts hardcoded the frozen `beta` channel and silently
# built an old release; the current script reads `latest` itself, but resolving
# here keeps that from regressing and logs the exact version baked in.
#
# --no-modify-path suppresses the installer's .zshrc PATH edit. The launcher in
# /usr/local/bin is what puts opencode on PATH for every user and shell.
RUN set -eu; \
    if [ "${OPENCODE_CHANNEL}" = "v2" ]; then \
      INSTALL_URL=https://opencode.ai/v2/install; \
      CHANNEL_URL=https://opencode.ai/update/api/latest/cli/npm; \
    else \
      INSTALL_URL=https://opencode.ai/install; \
      CHANNEL_URL=; \
    fi; \
    VERSION="${OPENCODE_VERSION}"; \
    if [ "${VERSION}" = "latest" ] && [ -n "${CHANNEL_URL}" ]; then \
      VERSION="$(curl -fsSL "${CHANNEL_URL}" | jq -r '.version')"; \
      if [ -z "${VERSION}" ] || [ "${VERSION}" = "null" ]; then \
        echo "Failed to resolve the latest opencode version from ${CHANNEL_URL}" >&2; \
        exit 1; \
      fi; \
    fi; \
    echo "Installing opencode ${VERSION} from ${INSTALL_URL}"; \
    if [ "${VERSION}" = "latest" ]; then \
      su - node -c "curl -fsSL ${INSTALL_URL} | bash -s -- --no-modify-path"; \
    else \
      su - node -c "curl -fsSL ${INSTALL_URL} | bash -s -- --no-modify-path --version ${VERSION}"; \
    fi

# Consolidate OpenCode's four XDG directories into a single .opencode folder in
# the mounted project, so sessions, credentials and config travel with the code
# and survive `docker system prune` and container rebuilds.
#
# The link targets are not created here: /workspace is a mount point, so anything
# written to it at build time is shadowed once the bind mount lands. The symlinks
# are dangling in the image by design. The opencode launcher creates the targets
# on every launch (the entrypoint alone is not enough: dev containers and
# `docker run --entrypoint` skip it).
RUN su - node -c 'set -eu; \
      rm -rf ~/.config/opencode ~/.local/share/opencode ~/.local/state/opencode ~/.cache/opencode; \
      mkdir -p ~/.config ~/.local/share ~/.local/state ~/.cache; \
      ln -s /workspace/.opencode/config ~/.config/opencode; \
      ln -s /workspace/.opencode/data   ~/.local/share/opencode; \
      ln -s /workspace/.opencode/state  ~/.local/state/opencode; \
      ln -s /workspace/.opencode/cache  ~/.cache/opencode'

# Copy firewall, entrypoint, and helper scripts. Root-run scripts go to the
# root-owned /usr/local/sbin; the /usr/local/bin links keep the old paths working.
COPY init-firewall.sh container-init firewall-status /usr/local/sbin/
COPY entrypoint-opencode.sh /usr/local/sbin/entrypoint.sh
COPY opencode-launcher.sh /usr/local/bin/opencode
COPY playwright-info.sh /usr/local/bin/playwright-info
COPY allowed-domains.conf /usr/local/etc/allowed-domains.conf
RUN chmod 0755 /usr/local/sbin/init-firewall.sh /usr/local/sbin/container-init \
               /usr/local/sbin/firewall-status /usr/local/sbin/entrypoint.sh \
    && chmod +x /usr/local/bin/opencode /usr/local/bin/playwright-info \
    && ln -sf /usr/local/sbin/init-firewall.sh /usr/local/bin/init-firewall.sh \
    && ln -sf /usr/local/sbin/entrypoint.sh /usr/local/bin/entrypoint.sh

# Set working directory and ensure node user owns it
RUN mkdir -p /workspace && chown node:node /workspace
WORKDIR /workspace

# Switch to node user
USER node

# Set entrypoint and default command
ENTRYPOINT ["/usr/local/sbin/entrypoint.sh"]
CMD ["/bin/zsh"]

# ========================================
# DIND STAGE (Claude Code + Docker-in-Docker)
# ========================================
FROM base AS dind

USER root

# Install Docker CE and configure the daemon (shared with opencode-dind).
COPY install-docker.sh /usr/local/bin/install-docker.sh
RUN chmod +x /usr/local/bin/install-docker.sh && /usr/local/bin/install-docker.sh

# Add node user to docker group
RUN usermod -aG docker node

# Copy the DinD entrypoint (other scripts were installed by the base stage).
# container-init starts the Docker daemon unless DIND_ENABLED=0.
COPY entrypoint-dind.sh /usr/local/sbin/entrypoint-dind.sh
RUN chmod 0755 /usr/local/sbin/entrypoint-dind.sh \
    && ln -sf /usr/local/sbin/entrypoint-dind.sh /usr/local/bin/entrypoint-dind.sh

# Set working directory and ensure node user owns it
RUN mkdir -p /workspace && chown node:node /workspace
WORKDIR /workspace
USER node

ENTRYPOINT ["/usr/local/sbin/entrypoint-dind.sh"]
CMD ["/bin/zsh"]

# ========================================
# OPENCODE-DIND STAGE (OpenCode + Docker-in-Docker)
# ========================================
# Same Docker-in-Docker setup as the `dind` stage, but on top of the OpenCode
# agent instead of Claude Code. The DinD entrypoint is agent-agnostic: it execs
# /usr/local/sbin/entrypoint.sh — which the opencode stage already installed as
# the OpenCode entrypoint — and container-init starts dockerd.
FROM opencode AS opencode-dind

USER root

# Install Docker CE and configure the daemon (shared with dind).
COPY install-docker.sh /usr/local/bin/install-docker.sh
RUN chmod +x /usr/local/bin/install-docker.sh && /usr/local/bin/install-docker.sh

# Add node user to docker group
RUN usermod -aG docker node

# Copy the DinD entrypoint (other scripts were installed by the opencode stage,
# whose entrypoint-opencode.sh already lives at /usr/local/sbin/entrypoint.sh).
COPY entrypoint-dind.sh /usr/local/sbin/entrypoint-dind.sh
RUN chmod 0755 /usr/local/sbin/entrypoint-dind.sh \
    && ln -sf /usr/local/sbin/entrypoint-dind.sh /usr/local/bin/entrypoint-dind.sh

WORKDIR /workspace
USER node

ENTRYPOINT ["/usr/local/sbin/entrypoint-dind.sh"]
CMD ["/bin/zsh"]

# ========================================
# PODMAN STAGE (Claude Code + rootless Podman)
# ========================================
# Containers without a root daemon or --privileged. The entrypoint is the one of the
# base stage; container-init prepares Podman when it is installed.
FROM base AS podman

USER root

COPY install-podman.sh /usr/local/sbin/install-podman.sh
RUN bash /usr/local/sbin/install-podman.sh

# container-init creates the runtime directory and starts the API socket in it, as node.
# Published ports are on localhost, not on the bridge gateway Testcontainers would use.
ENV XDG_RUNTIME_DIR=/run/user/1000 \
    DOCKER_HOST=unix:///run/user/1000/podman/podman.sock \
    TESTCONTAINERS_HOST_OVERRIDE=localhost

# Podman's overlay storage can't sit on the container's own overlay filesystem, so
# this gives it an anonymous volume if none is mounted
VOLUME /home/node/.local/share/containers

WORKDIR /workspace
USER node

# ========================================
# OPENCODE-PODMAN STAGE (OpenCode + rootless Podman)
# ========================================
# Same Podman setup as the `podman` stage, on top of the OpenCode agent.
FROM opencode AS opencode-podman

USER root

COPY install-podman.sh /usr/local/sbin/install-podman.sh
RUN bash /usr/local/sbin/install-podman.sh

# container-init creates the runtime directory and starts the API socket in it, as node.
# Published ports are on localhost, not on the bridge gateway Testcontainers would use.
ENV XDG_RUNTIME_DIR=/run/user/1000 \
    DOCKER_HOST=unix:///run/user/1000/podman/podman.sock \
    TESTCONTAINERS_HOST_OVERRIDE=localhost

# Podman's overlay storage can't sit on the container's own overlay filesystem, so
# this gives it an anonymous volume if none is mounted
VOLUME /home/node/.local/share/containers

WORKDIR /workspace
USER node
