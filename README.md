This container is based on: https://code.claude.com/docs/en/devcontainer and https://github.com/anthropics/claude-code/tree/main/.devcontainer but somewhat heavily modified. 

# TL;DR - just get me claude in a container, I'll think of security later!

Make a folder with a workspace folder inside it: 

```
mkdir -p claude-container-instance/workspace claude-container-instance/dot-claude claude-container-instance/m2-cache 
```
go into the folder and create a .env file

```
cd claude-container-instance
nano .env
```

in the env file copy the following (.env.example): 

```
# Claude Container Environment Variables
# Copy this file to .env and customize as needed
# Usage: docker run --env-file .env ...

# Claude configuration directory (inside container)
CLAUDE_CONFIG_DIR=/home/node/.claude

# GitHub Personal Access Token for gh CLI
# GH_TOKEN=ghp_your_token_here

# Git identity (used for commits inside the container)
# GIT_USER_NAME=Your Name
# GIT_USER_EMAIL=your.email@example.com

# Timezone (defaults to Europe/Helsinki if not set)
# TZ=America/New_York

# ---- Security: see "Security: Firewall and Sudo" in the README ----
# 1 = firewall OFF. Set to 0 to only allow whitelisted hosts.
SKIP_FIREWALL=1

# By default the agent can run anything with sudo, including turning the firewall off.
# Uncomment one or both to restrict it.
#
# Commands allowed without a password: comma-separated absolute paths, or "none".
# This example lets the agent reload the firewall and list NAT rules, nothing else:
# SUDO_ALLOWED_COMMANDS=/usr/local/sbin/init-firewall.sh,/usr/sbin/iptables -t nat -L -n -v
#
# Require a password for all other sudo commands. Paste the HASH printed by
# "openssl passwd -6", not the password itself, and keep the single quotes:
# SUDO_PASSWORD_HASH='$6$...'

# Docker-in-Docker images only: 0 = don't start Docker (Docker access equals root access)
# DIND_ENABLED=1

# Playwright browsers path (pre-installed in image)
PLAYWRIGHT_BROWSERS_PATH=/opt/playwright-browsers

# Skip Playwright browser downloads (browsers are pre-installed)
PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1

# Notification URL (e.g., ntfy.sh) - called when Claude is idle or needs permission
# Supports any URL that accepts POST requests (ntfy.sh, webhooks, etc.)
# NOTIFICATION_URL=https://ntfy.sh/your-topic-here

# Vaadin Pro/Commercial key (for Charts, Board, Acceleration Kits, etc.)
# Alternatively, mount a ~/.vaadin/proKey file into the container
# VAADIN_PRO_KEY=your-pro-key-here

# SSH public key (optional) - when set, an SSH server is started inside the
# container on port 2222 for user "node". Public key login only: password login
# is always disabled, also when SUDO_PASSWORD_HASH sets a password. Publish the
# port with e.g. -p 2222:2222 and connect with: ssh -p 2222 node@localhost
# Generate a key pair on Linux/macOS with:
#   ssh-keygen -t ed25519 -f ~/.ssh/claude-container -N "" && cat ~/.ssh/claude-container.pub
# SSH_PUBLIC_KEY=ssh-ed25519 AAAA... you@example.com

# Node.js memory limit
NODE_OPTIONS=--max-old-space-size=4096
```

For a first test the above config disables the firewall and leaves sudo unrestricted (the container prints a warning about both at startup), enables chrome CDP debugging on port 9222 (if enabled inside the container etc). Ready to think of security? See [Locked-Down Setup](#locked-down-setup). 

* If you want to commit inside the container, you probably want to set the `GIT_USER` related params
* If you want to use Vaadin commercial components, either set your `proKey` (just the value starting with `pro-`) in the environment variable, or later inside the container `mkdir -p ~/.vaadin && nano ~/.vaadin/proKey` and copy your entire prokey from a different system (or follow the browser process to sign in...)
* `GH_TOKEN` is there if you want to use Github fine grained PATs for limited access to GH from within the container
* (Optional) If you want to SSH into the container (e.g. from another machine or your IDE's remote-SSH), generate a key pair and put the public key in `SSH_PUBLIC_KEY`. One-liner for Linux/macOS that creates the key and prints the line to paste into `.env`:
  ```
  ssh-keygen -t ed25519 -f ~/.ssh/claude-container -N "" && echo "SSH_PUBLIC_KEY=$(cat ~/.ssh/claude-container.pub)"
  ```
* etc..


then run the prebuilt container with (caches the .m2 folder on the host for less downloads on second try): 

```
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  --env-file .env \
  -v "./dot-claude:/home/node/.claude" \
  -v "./m2-cache:/home/node/.m2" \
  -v "./workspace:/workspace" \
  -p 9222:9222 \
  ghcr.io/petrixh/claude-container:latest

# Firewall on and your own whitelist? Add this line to the command above:
#  -v "$HOME/.config/claude-container:/etc/claude-container:ro" \
```

(Optional) If you set `SSH_PUBLIC_KEY`, also publish the SSH port by adding `-p 2222:2222 \` to the command above (change the first number to use a different host port, e.g. when running several containers), then connect from the host with:

```
ssh -i ~/.ssh/claude-container -p 2222 node@localhost
```

See [SSH Access](#ssh-access) for details.


Clone your projects under `/workspace`, run claude do stuff :) 

Read what the `entrypoint.sh` command tells you about versions if you want to use built-in predownloaded browsers, the Playwright Agent CLI etc. Or don't... you can re-run the entrypoint inside the container terminal by just typing `entrypoint.sh` to get to the info later also (should be fine to rerun). To update claude run `claude update` as new versions are being pushed constantly... 

# TL;DR I just want a devcontainer from my IDE/Codespaces optionally with docker-in-docker fully understanding the risks it might bring

Start by checking out your project in a directory, then inside that directory, minimally you only need the `.devcontainer` directory, but the others reduce future downloads, preserves things etc. 

```
mkdir .devcontainer dot-claude m2-cache 
```

then create a devcontainer file under `.devcontainer/devcontainer.json` with the content: 

```
{
  "name": "Claude Code Sandbox",
  "image": "ghcr.io/petrixh/claude-container:latest",
  "runArgs": [
    "--cap-add=NET_ADMIN",
    "--cap-add=NET_RAW",
    "--env-file=.devcontainer/.env", //if desired to setup vars in a file instead, comment out containerEnv-entries if used
    // "--publish=2222:2222", // optional SSH access when SSH_PUBLIC_KEY is set, change the first number for a different host port
  ],
// If you want to bring env variables from your current environment to the devcontainer
  // "containerEnv": {
  //   "SKIP_FIREWALL": "1", // "0" = firewall on
  //   // Restrict sudo, one or both (see "Sudo Policy" in the README):
  //   //"SUDO_ALLOWED_COMMANDS": "/usr/local/sbin/init-firewall.sh,/usr/sbin/iptables -t nat -L -n -v",
  //   //"SUDO_PASSWORD_HASH": "${localEnv:SUDO_PASSWORD_HASH}", // output of: openssl passwd -6
  //   //"DIND_ENABLED": "0", // -dind images only: don't start Docker
  //   "GH_TOKEN": "${localEnv:GH_TOKEN}",
  //   "GIT_USER_NAME": "${localEnv:GIT_USER_NAME}",
  //   "GIT_USER_EMAIL": "${localEnv:GIT_USER_EMAIL}",
  //   "NODE_OPTIONS": "--max-old-space-size=4096",
  //   "CLAUDE_CONFIG_DIR": "/home/node/.claude",
  //   "PLAYWRIGHT_BROWSERS_PATH": "/opt/playwright-browsers",
  //   "PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD": "1",
  //   //"VAADIN_PRO_KEY": "${localEnv:VAADIN_PRO_KEY}",
  //   "NOTIFICATION_URL": "${localEnv:NOTIFICATION_URL}",
  //   "SSH_PUBLIC_KEY": "${localEnv:SSH_PUBLIC_KEY}",
  // },
  "customizations": {
    "vscode": {
      "extensions": [
        "vscjava.vscode-java-pack",
        "vscjava.vscode-maven"
      ],
      "settings": {
        "terminal.integrated.defaultProfile.linux": "zsh",
        "editor.formatOnSave": true,
        "java.configuration.detectJdksAtStart": true
      }
    }
  },
// If you need containers inside the dev container, consider the -podman image (see "Podman Usage" in the README).
// This adds real Docker instead, does open up options for the AI to do all kinds of things...
//  "features": {
//    "ghcr.io/devcontainers/features/docker-in-docker:3": {
//      "version": "latest",
//      "enableNonRootDocker": "true",
//      "moby": "false"
//    }
//  },
  "remoteUser": "node",
  "mounts": [
    "source=./m2-cache,target=/home/node/.m2,type=bind,consistency=cached",
    //     "source=claude-code-bashhistory-${devcontainerId},target=/commandhistory,type=volume",
    // Your own firewall whitelist: must be readonly, and outside the project (see "Customizing the Domain Whitelist" in the README)
    //     "source=${localEnv:HOME}/.config/claude-container,target=/etc/claude-container,type=bind,readonly",
    "source=./dot-claude,target=/home/node/.claude,type=bind,consistency=cached"
  ],
  "forwardPorts": [
    9222
  ],
  "portsAttributes": {
    "9222": {
      "label": "Playwright CDP",
      "onAutoForward": "silent"
    }
  },
  "workspaceMount": "source=${localWorkspaceFolder},target=/workspace,type=bind,consistency=delegated",
  "workspaceFolder": "/workspace",
  "waitFor": "postStartCommand",
  "postStartCommand": "/usr/local/sbin/entrypoint.sh"
}
```

create an `.env` file under `.devcontainer` and add it to .gitignore immediately! Or create it somewhere else and map it at the top in the `runArgs` section. Inside the .env file look at `.env.example` or just copy paste: 

```
# Claude Container Environment Variables
# Copy this file to .env and customize as needed
# Usage: docker run --env-file .env ...

# Claude configuration directory (inside container)
CLAUDE_CONFIG_DIR=/home/node/.claude

# GitHub Personal Access Token for gh CLI
# GH_TOKEN=ghp_your_token_here

# Git identity (used for commits inside the container)
# GIT_USER_NAME=Your Name
# GIT_USER_EMAIL=your.email@example.com

# Timezone (defaults to Europe/Helsinki if not set)
# TZ=America/New_York

# ---- Security: see "Security: Firewall and Sudo" in the README ----
# 1 = firewall OFF. Set to 0 to only allow whitelisted hosts.
SKIP_FIREWALL=1

# By default the agent can run anything with sudo, including turning the firewall off.
# Uncomment one or both to restrict it.
#
# Commands allowed without a password: comma-separated absolute paths, or "none".
# This example lets the agent reload the firewall and list NAT rules, nothing else:
# SUDO_ALLOWED_COMMANDS=/usr/local/sbin/init-firewall.sh,/usr/sbin/iptables -t nat -L -n -v
#
# Require a password for all other sudo commands. Paste the HASH printed by
# "openssl passwd -6", not the password itself, and keep the single quotes:
# SUDO_PASSWORD_HASH='$6$...'

# Docker-in-Docker images only: 0 = don't start Docker (Docker access equals root access)
# DIND_ENABLED=1

# Playwright browsers path (pre-installed in image)
PLAYWRIGHT_BROWSERS_PATH=/opt/playwright-browsers

# Skip Playwright browser downloads (browsers are pre-installed)
PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1

# Notification URL (e.g., ntfy.sh) - called when Claude is idle or needs permission
# Supports any URL that accepts POST requests (ntfy.sh, webhooks, etc.)
# NOTIFICATION_URL=https://ntfy.sh/your-topic-here

# Vaadin Pro/Commercial key (for Charts, Board, Acceleration Kits, etc.)
# Alternatively, mount a ~/.vaadin/proKey file into the container
# VAADIN_PRO_KEY=your-pro-key-here

# SSH public key (optional) - when set, an SSH server is started inside the
# container on port 2222 for user "node". Public key login only: password login
# is always disabled, also when SUDO_PASSWORD_HASH sets a password. Publish the
# port with e.g. -p 2222:2222 and connect with: ssh -p 2222 node@localhost
# Generate a key pair on Linux/macOS with:
#   ssh-keygen -t ed25519 -f ~/.ssh/claude-container -N "" && cat ~/.ssh/claude-container.pub
# SSH_PUBLIC_KEY=ssh-ed25519 AAAA... you@example.com

# Node.js memory limit
NODE_OPTIONS=--max-old-space-size=4096
```

If you had the folder open in VS Code, it should have already prompted you that a devcontainer config was found. If not open the command palette and with > at the front look for "Dev Containers: Rebuild and Reopen in Container". It will download the internet and reopen the folder inside the devcontainer in VS Code. 

Read what the `entrypoint.sh` command tells you about versions if you want to use built-in predownloaded browsers, the Playwright Agent CLI etc. Or don't... you can re-run the entrypoint inside the container terminal by just typing `entrypoint.sh` to get to the info later also (should be fine to rerun). To update claude run `claude update` as new versions are being pushed constantly... 

## Separate devcontainer and workspaces

```
mkdir workspace
```

Then clone your project(s) under `workspace`

After starting the devcontainer in VS Code use the command palette (top center) and with > at the beginning look for "File: Open Folder" and then navigate to `/workspace/workspace/your-project`. Now your devcontainer config and project are separate, but all still runs inside the devcontainer. To get back to your devcontainer config do the same open but select `/workspace` instead. 
 
To keep your devcontainer and workspace permanently separate change the `workspaceMount` entry, use: `-v "${localWorkspaceFolder}/workspace/:/workspace" ` for the bind mount instead. 

# TL;DR - OpenCode instead of Claude Code

Same setup as above with the `-opencode` image (`-opencode-podman` or `-opencode-dind` if you want containers inside). What differs:

* No `dot-claude` folder. OpenCode V2 keeps **everything** (config, sessions, credentials, cache) in a `.opencode` folder inside whatever you mount at `/workspace`:

  | On the host               | In the container           | What's in it                          |
  | ------------------------- | -------------------------- | ------------------------------------- |
  | `<workspace>/.opencode/config/` | `~/.config/opencode`  | `opencode.json` (your global config)  |
  | `<workspace>/.opencode/data/`   | `~/.local/share/opencode` | `opencode.db` = sessions **and credentials**, logs |
  | `<workspace>/.opencode/state/`  | `~/.local/state/opencode` | background server info           |
  | `<workspace>/.opencode/cache/`  | `~/.cache/opencode`   | downloaded tools and packages         |

  The container creates these folders when `opencode` first runs.
* `.env`: use the same file as above but drop `CLAUDE_CONFIG_DIR` and `NOTIFICATION_URL` (Claude only; no OpenCode notifications yet). The OpenCode-only options are at the bottom of [`.env.example`](.env.example).

**Docker run:**

```
mkdir -p opencode-instance/workspace/.opencode/config opencode-instance/m2-cache
cd opencode-instance
nano .env   # see above

docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  --env-file .env \
  -v "./m2-cache:/home/node/.m2" \
  -v "./workspace:/workspace" \
  -p 9222:9222 \
  ghcr.io/petrixh/claude-container-opencode:latest

# Firewall on and your own whitelist? Add this line to the command above:
#  -v "$HOME/.config/claude-container:/etc/claude-container:ro" \
```

Clone your project under `/workspace`, `cd` into it, run `opencode` and use `/connect` to log in to a provider.

**Devcontainer** (`.devcontainer/devcontainer.json` in your project):

```
{
  "name": "OpenCode Sandbox",
  "image": "ghcr.io/petrixh/claude-container-opencode:latest",
  "runArgs": [
    "--cap-add=NET_ADMIN",
    "--cap-add=NET_RAW",
    "--env-file=.devcontainer/.env" // firewall and sudo settings go here too, see above
  ],
  "remoteUser": "node",
  "mounts": [
    // Your own firewall whitelist: must be readonly, and outside the project (see "Customizing the Domain Whitelist" in the README)
    //     "source=${localEnv:HOME}/.config/claude-container,target=/etc/claude-container,type=bind,readonly",
    "source=${localWorkspaceFolder}/m2-cache,target=/home/node/.m2,type=bind,consistency=cached"
  ],
  "forwardPorts": [9222],
  "workspaceMount": "source=${localWorkspaceFolder},target=/workspace,type=bind,consistency=delegated",
  "workspaceFolder": "/workspace",
  "waitFor": "postStartCommand",
  "postStartCommand": "/usr/local/sbin/entrypoint.sh"
}
```

Here `.opencode` ends up in your project root, so **gitignore the runtime folders right away**, since `data/` holds your credentials. Don't ignore all of `.opencode/`: the folder also holds project config (`opencode.json`, `agents/`, `commands/`, `skills/`) you may want to commit.

```
cat >> .gitignore <<'GITIGNORE'
.devcontainer/.env
m2-cache/
.opencode/config/
.opencode/data/
.opencode/state/
.opencode/cache/
GITIGNORE
```

**Config** goes in `.opencode/config/opencode.json` (the V2 format, which differs from V1). A starting point with the Vaadin docs MCP:

```
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "servers": {
      "vaadin": {
        "type": "remote",
        "url": "https://mcp.vaadin.com/docs",
        "oauth": false
      }
    }
  }
}
```

Bring your own model (an OpenAI-compatible endpoint) by adding a `providers` block next to `mcp`. Spell out `limit` and `capabilities`: the firewall blocks the model catalog, so OpenCode can't look them up (see [Custom models need explicit limits](#custom-models-need-explicit-limits)):

```
  "providers": {
    "acme": {
      "name": "Acme",
      "package": "aisdk:@ai-sdk/openai-compatible",
      "settings": { "baseURL": "https://llm.example.com/v1", "apiKey": "{env:ACME_API_KEY}" },
      "models": {
        "acme-1": {
          "modelID": "acme-1",
          "capabilities": { "tools": true, "input": ["text", "image"], "output": ["text"] },
          "limit": { "context": 128000, "output": 8192 }
        }
      }
    }
  }
```

Then pick it with `/models` in OpenCode, set `"model": "acme/acme-1"` at the top level of `opencode.json`, or use `opencode run -m acme/acme-1 "..."`. Check what OpenCode actually loaded with `opencode debug config`, `opencode mcp list` and `opencode models`.

Notes:
* **No Playwright MCP needed.** The Playwright Agent CLI skill is pre-installed and OpenCode picks it up automatically.
* **Firewall on?** Remote MCP servers and custom provider hosts need to be in `allowed-domains.conf` (e.g. `mcp.vaadin.com`, `llm.example.com`). See [Customizing the Domain Whitelist](#customizing-the-domain-whitelist).
* **Coming from a V1 config?** `provider` → `providers`, `mcp.<name>` → `mcp.servers.<name>`, `enabled` → `disabled`, `npm` → `package`, `options` → `settings`. Details are in [`OPENCODE_V2_UPGRADE.md`](OPENCODE_V2_UPGRADE.md) §6.

# The not TL;DR version

Below is a more comprehensive example with instructions etc... Reading through them can give you insight into the whats and the whys... 

# Claude Container

A Docker devcontainer for running Claude Code in a sandboxed environment with:
- Node.js 22
- Java 25 (Eclipse Temurin)
- Playwright with headless Chromium (arm64/amd64)
- GitHub CLI with PAT authentication
- [Whitelist firewall](#firewall) for domains, IPs and subnets (default deny, LAN and IPv6 blocked)
- Optional [sudo restrictions](#sudo-policy), so an agent can't turn the firewall off
- Configurable Claude config directory for subscription authentication
- Optional container support: [rootless Podman](#podman-usage), which works with the firewall and sudo restrictions, or Docker-in-Docker (DinD)

## Prerequisites

Before running the container, ensure:

1. **Claude config directory** exists on your Docker host for persisting authentication:
   ```bash
   mkdir -p /path/to/claude-container-config
   ```
2. **GitHub PAT** (optional) - set the `GH_TOKEN` environment variable:
   ```bash
   export GH_TOKEN=ghp_your_token_here
   ```

## Container Variants

This repository provides Claude Code and OpenCode variants. The Claude Code variants:

| Variant | Size | Docker | Best For | Limitations |
|---------|------|--------|----------|-------------|
| **`claude`** (base) ⭐ | 3.47GB | ❌ No | General Claude Code development | No Docker support |
| **`claude-docker-host`** | 3.92GB | ✅ Via host | Docker development, testing | Requires host Docker |
| **`claude-dind`** | 3.92GB | ✅ Isolated | CI/CD, full Docker compatibility | Privileged; its containers bypass the firewall |
| **`claude-podman`** | ~3.6GB | ✅ Rootless Podman | Containers with the firewall and sudo restrictions in effect | Not everything Docker can do, see [Podman Usage](#podman-usage) |

The OpenCode variants swap Claude Code for [OpenCode](https://opencode.ai) but share the
same base (Java, Playwright, firewall, Playwright Agent CLI skill). They ship **OpenCode
V2** — see [OpenCode V2 in this container](#opencode-v2-in-this-container) for what that
changes, and [`OPENCODE_V2_UPGRADE.md`](OPENCODE_V2_UPGRADE.md) for the full analysis:

| Variant | Docker | Best For | Limitations |
|---------|--------|----------|-------------|
| **`opencode`** | ❌ No | General OpenCode development | No Docker support |
| **`opencode-dind`** | ✅ Isolated | OpenCode + isolated Docker daemon | Privileged; its containers bypass the firewall |
| **`opencode-podman`** | ✅ Rootless Podman | OpenCode + containers with the firewall and sudo restrictions in effect | Not everything Docker can do, see [Podman Usage](#podman-usage) |

**Quick test of `opencode-dind`** — pull the published image and drop into a shell with a working, isolated Docker daemon:

```bash
docker run --rm -it --privileged \
  -v claude-docker-data:/var/lib/docker \
  -e SKIP_FIREWALL=1 \
  ghcr.io/petrixh/claude-container-opencode-dind:latest zsh
```

Then, inside the container, confirm the nested daemon works:

```bash
docker run --rm alpine:latest echo "Hello from Docker-in-Docker"
```

Notes:
- `--privileged` + the `claude-docker-data` volume are required for the inner daemon — the volume gives `/var/lib/docker` a non-overlay backing filesystem, otherwise `overlay2` can't mount on an overlay-backed container rootfs.
- `SKIP_FIREWALL=1` makes sure the daemon can pull from Docker Hub. With the firewall on, some of its CDN domains can be blocked (see [Known Limitations](#known-limitations-and-workarounds)); for real Docker development use the host-socket approach instead.

### Quick Decision Guide

**Choose `claude` (base) if:** ⭐ RECOMMENDED
- General development (Java, Node.js, etc.)
- You don't need Docker inside the container
- You want the smallest, fastest container

**Choose `claude-docker-host` if:**
- You need Docker and have Docker on your host
- You want to pull from Docker Hub
- You want lower resource usage than DinD

**Choose `claude-podman` if:**
- You need containers, and the firewall and sudo restrictions should hold against the agent
- You don't want to run a privileged container

**Choose `claude-dind` if:**
- You need real Docker, separate from the host's Docker
- You accept that the agent can get around the firewall and sudo restrictions

## Quick Start

### Most Common Use Cases

**Standard Development (recommended):**
```bash
docker compose up -d claude
docker compose exec claude zsh
claude --version
```

**Docker Development (host socket):**
```bash
docker compose up -d claude-docker-host
docker compose exec claude-docker-host zsh
docker pull alpine  # Works without firewall issues!
```

**Isolated Docker Environment:**
```bash
docker compose up -d claude-dind
docker compose exec claude-dind zsh
```

**Containers in a Locked-Down Environment (rootless Podman):**
```bash
docker compose up -d claude-podman
docker compose exec claude-podman zsh
docker run --rm alpine echo "Hello from Podman"  # docker is an alias for podman
```

### Build the Images

```bash
# Base variant (default)
docker build -t claude-container:base --target base .devcontainer/

# DinD variant (both claude-dind and claude-docker-host use this)
docker build -t claude-container:dind --target dind .devcontainer/

# Podman variant (rootless)
docker build -t claude-container:podman --target podman .devcontainer/

# OpenCode variant
docker build -t claude-container:opencode --target opencode .devcontainer/

# OpenCode DinD variant (isolated Docker daemon)
docker build -t claude-container:opencode-dind --target opencode-dind .devcontainer/

# OpenCode Podman variant (rootless)
docker build -t claude-container:opencode-podman --target opencode-podman .devcontainer/
```

### Option 1: Docker Compose (Recommended)

Start an interactive development environment:

```bash
# Start container in background and attach
docker compose up -d && docker compose exec claude zsh

# Or start and attach directly (container removed on exit)
docker compose run --rm claude

# Stop the container
docker compose down

# DinD variant with separate Docker daemon
docker compose up -d claude-dind && docker compose exec claude-dind zsh

# DinD variant mounting host Docker socket
docker compose up -d claude-docker-host && docker compose exec claude-docker-host zsh

# Podman variant (rootless)
docker compose up -d claude-podman && docker compose exec claude-podman zsh

# OpenCode variant
docker compose up -d opencode && docker compose exec opencode zsh

# OpenCode DinD variant (separate Docker daemon)
docker compose up -d opencode-dind && docker compose exec opencode-dind zsh

# OpenCode Podman variant (rootless)
docker compose up -d opencode-podman && docker compose exec opencode-podman zsh
```

### Option 2: Interactive Shell (Docker Run)

```bash
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  -v "/path/to/claude-container-config:/home/node/.claude" \
  -e CLAUDE_CONFIG_DIR="/home/node/.claude" \
  -w /workspace \
  claude-container:base
```

> **Note:** The `CLAUDE_CONFIG_DIR` environment variable tells Claude where to store authentication credentials. Mount a host directory to persist login across container restarts.

### Option 2b: Docker Run with Environment File

For easier management of environment variables, use a `.env` file:

```bash
# Copy the example env file and edit with your settings
cp .env.example .env
vim .env

# Minimal: just env file
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  --env-file .env \
  claude-container:base
```

**Add Maven cache** to avoid re-downloading dependencies:

```bash
mkdir -p ~/.m2-cache

docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  --env-file .env \
  -v "${HOME}/.m2-cache:/home/node/.m2" \
  claude-container:base
```

**Add workspace** to work on a project:

```bash
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  --env-file .env \
  -v "${HOME}/.m2-cache:/home/node/.m2" \
  -v "$(pwd):/workspace" \
  claude-container:base
```

**Full setup** with all common mounts:

```bash
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  --env-file .env \
  -v "${HOME}/.claude:/home/node/.claude" \
  -v "${HOME}/.m2-cache:/home/node/.m2" \
  -v "${HOME}/.npm-cache:/home/node/.npm" \
  -v "${HOME}/.config/gh:/home/node/.config/gh" \
  -v "${HOME}/.config/claude-container:/etc/claude-container:ro" \
  -v "$(pwd):/workspace" \
  -p 9222:9222 \
  claude-container:base
```

**Volume mounts explained:**

| Host Path | Container Path | Purpose |
|-----------|----------------|---------|
| `~/.claude` | `/home/node/.claude` | Claude authentication and config |
| `~/.m2-cache` | `/home/node/.m2` | Maven local repository cache |
| `~/.npm-cache` | `/home/node/.npm` | NPM cache |
| `~/.config/gh` | `/home/node/.config/gh` | GitHub CLI authentication |
| `~/.config/claude-container` | `/etc/claude-container` (read-only) | Your own [firewall whitelist](#customizing-the-domain-whitelist). Without an `allowed-domains.conf` in it, the default one is used |
| `$(pwd)` | `/workspace` | Your project directory |

### Option 3: Run a One-Off Claude Prompt

Execute a single prompt and exit:

```bash
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  -v "/path/to/claude-container-config:/claude-container-config" \
  -e CLAUDE_CONFIG_DIR="/claude-container-config" \
  -w /workspace \
  claude-container \
  claude -p "Your prompt here"
```

## VS Code Dev Container

The firewall is on and sudo is unrestricted in these configurations. To use your own whitelist or restrict sudo, see [Security: Firewall and Sudo](#security-firewall-and-sudo).

### Base Variant
1. Open this repository in VS Code
2. Install the "Dev Containers" extension
3. Run **"Dev Containers: Reopen in Container"** from the command palette

### DinD Variant
Use the alternative configuration for Docker-in-Docker support:

```bash
# Using devcontainer CLI
devcontainer up --workspace-folder . \
  --config .devcontainer/devcontainer-dind.json

# Or rename the config (backup original first)
mv .devcontainer/devcontainer.json .devcontainer/devcontainer-base.json
mv .devcontainer/devcontainer-dind.json .devcontainer/devcontainer.json
```

### Podman Variant
Same as above with `devcontainer-podman.json`, for [rootless Podman](#podman-usage):

```bash
devcontainer up --workspace-folder . \
  --config .devcontainer/devcontainer-podman.json
```

### OpenCode Variants
Use the OpenCode configurations to run [OpenCode](https://opencode.ai) instead of Claude Code:

```bash
# OpenCode (no Docker)
devcontainer up --workspace-folder . \
  --config .devcontainer/devcontainer-opencode.json

# OpenCode with Docker-in-Docker (isolated daemon)
devcontainer up --workspace-folder . \
  --config .devcontainer/devcontainer-opencode-dind.json

# OpenCode with rootless Podman
devcontainer up --workspace-folder . \
  --config .devcontainer/devcontainer-opencode-podman.json
```

### OpenCode V2 in this container

The OpenCode variants run **V2**. Three things differ from a stock install.

#### All state lives in `./.opencode` in your project

Config, sessions, credentials and cache are consolidated into one folder next to your
code, instead of being scattered across four XDG directories:

```
myproject/
├── .opencode/
│   ├── config/     # opencode.json, cli.json, service password
│   ├── data/       # opencode.db (sessions AND credentials), logs, repos
│   ├── state/
│   └── cache/
├── src/
└── ...
```

It rides along on the existing workspace mount — there is no separate volume or bind to
configure — so it survives `docker system prune` and container rebuilds, and moving or
copying the project takes your session history with it. The container creates the folder
on first start.

> **⚠️ Add these to your project's `.gitignore`.** `.opencode/data/opencode.db` stores
> your provider credentials.
>
> ```gitignore
> .opencode/config/
> .opencode/data/
> .opencode/state/
> .opencode/cache/
> ```
>
> Ignore those four subdirectories rather than `.opencode/` wholesale: the same folder is
> where OpenCode looks for *project* config — `opencode.json`, `agents/`, `commands/`,
> `skills/` — which is meant to be committed. The container warns on startup if the
> runtime folders are not ignored.

Because state is per project, you authenticate once per project rather than once per
machine. Run `opencode` and use `/connect`, or `opencode auth login`.

#### V2 runs a background server

V2 shares one background server per container instead of starting a process per session:

```bash
opencode service status      # is it running, and on which loopback port
opencode service stop        # stop it
opencode run --standalone …  # use a private server instead (good for scripts and CI)
```

It binds loopback only, so the firewall needs no changes and nothing is exposed outside
the container.

#### Custom models need explicit limits

The firewall blocks `models.opencode.ai` by default, which is where OpenCode fetches
model metadata. Models you configure yourself therefore need their limits and
capabilities spelled out in `opencode.json`, or you get premature compaction and rejected
image attachments with no error message:

```jsonc
{
  "providers": {
    "acme": {
      "package": "aisdk:@ai-sdk/openai-compatible",
      "settings": { "baseURL": "https://llm.example.com/v1", "apiKey": "{env:ACME_API_KEY}" },
      "models": {
        "acme-1": {
          "modelID": "acme-1",
          "capabilities": { "tools": true, "input": ["text", "image"], "output": ["text"] },
          "limit": { "context": 128000, "input": 120000, "output": 8192 }
        }
      }
    }
  }
}
```

Allow `models.opencode.ai` in your [whitelist](#customizing-the-domain-whitelist) to fetch the
catalog instead. Note that `opencode.ai` itself is allowed by default and doubles as the
OpenCode Zen inference endpoint used by the built-in free models — comment it out for an
inference-free sandbox, at the cost of OAuth provider login.

#### Pinning the version

`OPENCODE_VERSION` defaults to `latest`, which the build resolves against OpenCode's
update API. Pin a specific release, or build a V1 image, with build args:

```bash
# A specific V2 release
docker build --target opencode --build-arg OPENCODE_VERSION=2.1.2 \
  -t claude-container:opencode .devcontainer/

# Stay on V1
docker build --target opencode \
  --build-arg OPENCODE_CHANNEL=v1 --build-arg OPENCODE_VERSION=1.18.30 \
  -t claude-container:opencode-v1 .devcontainer/
```

**Upgrading from V1?** Your config needs migrating — `provider` → `providers`,
`mcp.<name>` → `mcp.servers.<name>`, `permission` → `permissions`, and more. See
[`OPENCODE_V2_UPGRADE.md`](OPENCODE_V2_UPGRADE.md) §6 and the
[official guide](https://opencode.ai/v2/docs/migrate-v1/).

## Docker-in-Docker Usage

> **⚠️ Important:** In the Docker variants, the firewall and sudo restrictions don't hold against the agent: Docker access is root access, and traffic of containers started in `claude-dind` isn't filtered by the firewall. Use [`claude-podman`](#podman-usage) if they should.

### When to Use Each Variant

**Base Variant (`claude`)** ⭐ Recommended
- ✅ Standard Claude Code development
- ✅ Smallest image size (3.47GB)
- ✅ Fastest startup (~2 seconds)
- ✅ Lowest resource usage
- Use when: General development without Docker needs (most users)

**Host Socket Variant (`claude-docker-host`)** - For Docker development
- ✅ Access to Docker without firewall issues
- ✅ Shares host Docker daemon and images
- ✅ Lower resource usage than separate daemon
- ✅ No privileged mode required
- ⚠️  Can affect host Docker state
- ⚠️  Requires host Docker installation
- Use when: You need Docker and trust your environment

**Separate Daemon Variant (`claude-dind`)** - For isolated environments
- ✅ Full isolation from host Docker
- ✅ Persistent Docker cache in container
- ✅ Works without host Docker
- ⚠️  Requires privileged mode
- ⚠️  Higher resource usage (+100-200MB RAM)
- ⚠️  Containers bypass the firewall
- ⚠️  Docker Hub pulls can fail with the firewall on (see below)
- ⚠️  Slower startup (~8 seconds)
- Use when: You need real Docker, separate from the host's

### Testing Docker Inside Container

```bash
# Enter DinD container
docker compose exec claude-dind zsh

# Verify Docker installation
docker version
docker compose version

# Note: Docker Hub image pulls can fail with the firewall on
# See "Known Limitations" section below for workarounds
```

### Known Limitations and Workarounds

#### Docker Hub Image Pulls with Firewall

**Issue:** Docker Hub serves images from several CDNs. `production.cloudfront.docker.com` and `production.cloudflare.docker.com` are whitelisted, but it can also use Cloudflare R2 storage with dynamic subdomains, which can't be. CDN addresses also change, while the firewall resolves them only when it loads. Pulls can therefore fail when the firewall is enabled. In that case, first try `firewall-reload`.

**Symptoms:**
```
failed to do request: Get "https://docker-images-prod.*.r2.cloudflarestorage.com/...":
dial tcp 172.64.66.1:443: connect: connection refused
```

**Workarounds:**

**Option 1: Disable Firewall for DinD Container**
```bash
docker run -it --rm --privileged \
  -v claude-docker-data:/var/lib/docker \
  -e SKIP_FIREWALL=1 \
  claude-container:dind
```

**Option 2: Use Host Docker Socket (Recommended)**

The `claude-docker-host` variant mounts the host's Docker socket, bypassing the firewall issue:
```bash
docker compose up -d claude-docker-host
docker compose exec claude-docker-host zsh

# Now use host's Docker (images, containers shared with host)
docker pull alpine
docker images  # Shows host images
```

**Option 3: Pre-pull Images on Host**

Pull images on your host machine, then they're available inside DinD:
```bash
# On host
docker pull alpine:latest
docker pull node:20

# In claude-docker-host container
docker images  # Images available immediately
```

**Option 4: Use Google's Docker Hub Mirror**

Add `mirror.gcr.io` to your [whitelist](#customizing-the-domain-whitelist). It has the popular Docker Hub images; official ones are under `library/`:
```bash
docker pull mirror.gcr.io/library/alpine
```

**Option 5: Use Local/Private Registry**

Add a registry with known domain names to your [whitelist](#customizing-the-domain-whitelist), e.g. `registry.mycompany.com`, then:
```bash
firewall-reload
docker pull registry.mycompany.com/myimage:latest
```

**Option 6: Build Images Locally**

Build images inside the container without pulling from Docker Hub:
```bash
# Inside DinD container
cat > Dockerfile <<'EOF'
FROM scratch
COPY ./myapp /app
CMD ["/app/myapp"]
EOF

docker build -t myapp:latest .
docker run myapp:latest
```

## Podman Usage

The Podman variants (`claude-podman`, `opencode-podman`) run containers with [rootless Podman](https://podman.io): as the `node` user, without a root daemon and without `--privileged`. Unlike with Docker, the [firewall and sudo restrictions](#security-firewall-and-sudo) stay in effect:

| | `claude-podman` | `claude-dind` | `claude-docker-host` |
|---|---|---|---|
| Firewall applies to the containers | ✅ Yes | ❌ No | ❌ No |
| Sudo restrictions hold | ✅ Yes | ❌ No, Docker access is root access | ❌ No, and it is root on the host |
| Runs without `--privileged` | ✅ Yes | ❌ No | ✅ Yes |

```bash
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  --security-opt seccomp=unconfined \
  --security-opt apparmor=unconfined \
  --security-opt systempaths=unconfined \
  --device /dev/net/tun \
  --env-file .env \
  -v claude-podman-data:/home/node/.local/share/containers \
  -v "./dot-claude:/home/node/.claude" \
  -v "./workspace:/workspace" \
  ghcr.io/petrixh/claude-container-podman:latest
```

Inside, use `podman`, or `docker`, which runs the same thing. `docker compose` works through `podman-compose`. Podman also provides the Docker API at `DOCKER_HOST`, so tools like Testcontainers work without extra settings.

**Restrict sudo.** The four extra flags let `node` create containers, but they also remove protections that matter once the agent is root. With unrestricted sudo (the default), `systempaths=unconfined` lets it change the host's kernel settings and so take over the Docker host. The [startup check](#startup-security-check) warns about this. See [Locked-Down Setup](#locked-down-setup).

**Limitations:**

- Memory and CPU limits (`docker run -m`) are ignored.
- `docker run --privileged` only works together with `--network host`. Neither gives access outside the container.
- `docker compose` is `podman-compose`, which doesn't support every Compose feature. There is no `docker buildx`; `docker build` uses Podman's own builder.
- Docker Hub pulls can fail with the firewall on, see [Docker Hub Image Pulls with Firewall](#docker-hub-image-pulls-with-firewall).
- Don't add `podman` or `docker` to `SUDO_ALLOWED_COMMANDS`: run as root, they give root access.

## Security: Firewall and Sudo

Two layers limit what an agent in the container can do:

- **Firewall:** outbound traffic is blocked, except to a whitelist of domains, IPs and subnets. On by default; it needs `--cap-add=NET_ADMIN --cap-add=NET_RAW`.
- **Sudo policy:** whether the `node` user, and therefore the agent, can become root. **Unrestricted by default**, so the agent could simply turn the firewall off.

The firewall only holds against the agent itself if sudo is restricted too.

### Locked-Down Setup

1. Create your own whitelist on the host, **outside the project**, starting from the image's default:

   ```bash
   mkdir -p ~/.config/claude-container
   docker run --rm --entrypoint cat ghcr.io/petrixh/claude-container:latest \
     /usr/local/etc/allowed-domains.conf > ~/.config/claude-container/allowed-domains.conf
   ```

2. In your `.env`, turn the firewall on and restrict sudo, either with a password only you know or by denying it completely:

   ```bash
   SKIP_FIREWALL=0

   # Either: every sudo command needs your password. Paste the output of: openssl passwd -6
   SUDO_PASSWORD_HASH='$6$...'

   # Or: no sudo at all
   # SUDO_ALLOWED_COMMANDS=none
   ```

3. Start the container with the whitelist mounted **read-only** (for dev containers and compose, see [Customizing the Domain Whitelist](#customizing-the-domain-whitelist)):

   ```bash
   docker run -it --rm \
     --cap-add=NET_ADMIN \
     --cap-add=NET_RAW \
     --env-file .env \
     -v "$HOME/.config/claude-container:/etc/claude-container:ro" \
     -v "./dot-claude:/home/node/.claude" \
     -v "./workspace:/workspace" \
     ghcr.io/petrixh/claude-container:latest
   ```

   If the agent needs containers, use the [Podman image and flags](#podman-usage). The Docker variants give it root access.

4. Check that startup ends with:

   ```
   Security check:
     OK: firewall is active
     OK: sudo is restricted
   ```

### Startup Security Check

As its last step, startup checks what is actually in effect (not just what was configured) and prints a warning for each problem:

| Warning | Meaning |
|---------|---------|
| `FIREWALL IS OFF` | `SKIP_FIREWALL=1` is set |
| `FIREWALL IS ENABLED BUT NOT ACTIVE` | It should be on, but the rules are not in place, e.g. because `--cap-add=NET_ADMIN` is missing |
| `FIREWALL IS NOT FULLY APPLIED` | Loading stopped halfway, or the rules were changed afterwards |
| `FIREWALL DOES NOT COVER IPv6` | The container has IPv6, but it could not be blocked |
| `SUDO IS UNRESTRICTED` | `node` can run anything as root, including turning the firewall off |
| `SUDO IS UNRESTRICTED DESPITE THE SUDO SETTINGS` | Sudo settings are present, but `node` can still get a root shell, e.g. because a shell is in `SUDO_ALLOWED_COMMANDS` |
| `SUDO IS RESTRICTED, BUT DOCKER GIVES ROOT ACCESS` | `node` can use Docker, which is equivalent to root |
| `~/.ssh IS A WRITABLE MOUNT` | `/home/node/.ssh` is mounted writable. If it is your host's `~/.ssh`, the agent can read its private keys and add a key that logs in to the host (see [SSH Access](#ssh-access)) |
| `~/.ssh IS A MOUNT (READ-ONLY)` | As above, but the agent can only read the keys |

With [SSH access](#ssh-access) enabled, the sudo and Docker warnings also say that the agent can authorize its own SSH keys. The `~/.ssh` check only covers a mount at exactly `/home/node/.ssh`, not a host `.ssh` mounted elsewhere or inside a mounted home folder.

With `systempaths=unconfined` (needed by the [Podman variants](#podman-usage)) or `--privileged`, the sudo warnings also say that root can change the host's kernel settings.

The container starts anyway. In dev containers the output is in the `postStartCommand` log, not in your terminal. To repeat the check at any time, run `sudo /usr/local/sbin/container-init`; it works under every sudo policy and changes nothing after the first run.

### Firewall

- Blocked connections are rejected immediately ("connection refused"), they don't hang until a timeout.
- All outbound IPv6 traffic is blocked, except loopback.
- LAN and other private ranges are blocked by default (see [LAN and Docker Host Access](#lan-and-docker-host-access)).
- Always allowed: loopback, DNS (port 53, to any resolver), outbound SSH (port 22) to public hosts and, in the DinD variants, the containers of the Docker daemon running inside the container (`docker0` and `br-*` bridges).
- Containers started with [Podman](#podman-usage) are covered by the same rules. Traffic of containers started in the DinD variants is not filtered.
- Domains are resolved once, when the firewall loads. If a domain's IPs change (common with CDNs), run `firewall-reload`.

#### Customizing the Domain Whitelist

The firewall uses the first whitelist it finds:

1. `/etc/claude-container/allowed-domains.conf` (read-only mount from the host, recommended)
2. `/workspace/.devcontainer/allowed-domains.conf` (ignored when [sudo is restricted](#sudo-policy): the agent can edit it)
3. `/usr/local/etc/allowed-domains.conf` (baked-in default)

> **Mount your whitelist read-only.** When sudo is restricted, a whitelist the `node` user can modify is ignored and the next one in the list is used, usually the baked-in default. Your own entries are then blocked, and the startup log shows `Ignoring /etc/claude-container/allowed-domains.conf: writable by node`.

Create the whitelist on the host as in step 1 of the [locked-down setup](#locked-down-setup), then mount its **directory**:

**Docker run:**

```bash
-v "$HOME/.config/claude-container:/etc/claude-container:ro"
```

**Dev container** - add it to `mounts` in `devcontainer.json` (`readonly` is the important part) and rebuild the container. On a Windows host, use `${localEnv:USERPROFILE}` instead of `${localEnv:HOME}`:

```jsonc
"mounts": [
  // ...your other mounts
  "source=${localEnv:HOME}/.config/claude-container,target=/etc/claude-container,type=bind,readonly"
]
```

**Docker Compose** - add it to the service's `volumes`:

```yaml
volumes:
  - ${HOME}/.config/claude-container:/etc/claude-container:ro
```

- Keep the directory **outside the project**. If it is also reachable through the writable `/workspace` mount, the agent can edit it there, and the firewall can't detect that.
- Mount the directory rather than the single file: most editors save by writing a new file and renaming it, and a single-file bind mount keeps showing the old version until the container restarts.
- After editing the file on the host, run `firewall-reload` inside the container.

#### Whitelist Entry Format

One entry per line; `#` starts a comment (whole line or after an entry):

| Entry | Allows |
|-------|--------|
| `github.com` | TCP 80 and 443 to the domain's resolved IPs |
| `github.com:22` | Only TCP 22 (ports replace the 80/443 default) |
| `github.com:22,80,443` | A comma-separated list of TCP ports |
| `192.168.1.123` | All ports and protocols to that IP |
| `192.168.1.123:8080` | Only TCP 8080 (comma-separated lists work here too) |
| `192.168.1.0/24` | The whole subnet, all ports (ports are not supported for subnets) |

Rules add up: listing both `github.com` and `github.com:22` allows 22, 80 and 443. Invalid lines and IPv6 entries are skipped with a warning.

#### Allowed by Default

The full list is in [`allowed-domains.conf`](.devcontainer/allowed-domains.conf):

- Claude API, login and updates (`api.anthropic.com`, `claude.ai`, ...)
- NPM registry, Maven Central, GitHub
- Playwright browser downloads, VS Code marketplace
- Docker Hub's fixed hosts (image pulls can still fail, see [Docker Hub Image Pulls with Firewall](#docker-hub-image-pulls-with-firewall))
- `opencode.ai` (OpenCode login, and the inference endpoint of its free models)

Not allowed, but often needed. Most are in the file already, commented out:

| For | Add |
|-----|-----|
| Vaadin commercial components | `maven.vaadin.com`, `tools.vaadin.com`, `vaadin.com`, `cdn.vaadin.com` |
| Vaadin docs MCP server | `mcp.vaadin.com` |
| Other remote MCP servers | Their host, e.g. `mcp.example.com` |
| OpenCode model catalog | `models.opencode.ai` |
| Other LLM providers | Their API host, e.g. `api.openai.com` |
| Gradle, Python | `plugins.gradle.org`, `services.gradle.org`; `pypi.org`, `files.pythonhosted.org` |
| Private Docker registry | Its host, e.g. `registry.mycompany.com` |

#### LAN and Docker Host Access

Private address ranges are blocked unless you whitelist them, so an agent in the container cannot reach your LAN, the Docker host or cloud metadata endpoints:

| Range | Typically |
|-------|-----------|
| `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16` | LAN, Docker host and other containers on the host's Docker networks |
| `169.254.0.0/16` | Link-local, cloud metadata (`169.254.169.254`) |
| `100.64.0.0/10` | CGNAT, Tailscale |

To allow something, add it to the whitelist, ideally with a port:

```
192.168.1.50:11434           # ollama on a LAN machine
host.docker.internal:8080    # a service on the Docker host
172.17.0.0/16                # host's default Docker bridge (host-socket variant: sibling containers, Testcontainers)
```

`host.docker.internal` resolves out of the box on Docker Desktop; on Linux, start the container with `--add-host=host.docker.internal:host-gateway`.

#### Firewall Commands

Inside the container:

```bash
# View current firewall rules (works under every sudo policy)
firewall-status

# Reload the firewall after editing the whitelist
firewall-reload
```

`firewall-reload` follows the [sudo policy](#sudo-policy): with the default passwordless sudo the agent can reload too; with a password set it needs the password (a human); with an allowlist it works only if `/usr/local/sbin/init-firewall.sh` is listed.

#### When Something Is Blocked

**Symptom:** "Connection refused" for a host that should work.

1. Find out which whitelist was used: the startup log shows `Loading allowed domains from: ...`. If it also shows `Ignoring ...: writable by node`, mount yours [read-only](#customizing-the-domain-whitelist).
2. Add the host to that whitelist and run `firewall-reload`.
3. Already listed? Its IPs may have changed since the firewall loaded: run `firewall-reload`. A `Could not resolve` warning means the name didn't resolve at all.

For a quick test with unrestricted sudo and no whitelist of your own, you can also add it to the baked-in list. It is gone when the container is recreated:

```bash
echo "mydomain.com" | sudo tee -a /usr/local/etc/allowed-domains.conf
firewall-reload
```

#### Turning the Firewall Off

Set `SKIP_FIREWALL=1` in your `.env` or with `-e SKIP_FIREWALL=1`. The compose file doesn't pass this variable on, so there add `SKIP_FIREWALL=1` to the service's `environment` first.

### Sudo Policy

Two environment variables restrict what `node` can do with sudo. They can be combined:

| `SUDO_ALLOWED_COMMANDS` | `SUDO_PASSWORD_HASH` | Result |
|---|---|---|
| unset | unset | Passwordless sudo for everything (default) |
| set | unset | Only the listed commands, no password; everything else denied |
| unset | set | Every command requires the password |
| set | set | Listed commands without password, everything else requires the password |

Settings apply at container start. Changing them requires recreating the container.

#### Setting a Sudo Password

Generate a hash of a password you choose. It prompts for the password and prints `$6$...`:

```bash
openssl passwd -6
```

```bash
# .env - keep the single quotes, compose would treat the $ signs as variables otherwise
SUDO_PASSWORD_HASH='$6$...'
```

- Set the hash, never the password itself.
- **Use a strong password that you don't use anywhere else.** The agent can read the hash from the container's environment, and could try to guess a weak password from it.
- The password is never cached, so an agent can't reuse a password you just typed.
- An invalid hash fails closed: only the allowed commands work.

#### Allowing Specific Commands

`SUDO_ALLOWED_COMMANDS` is a comma-separated list of absolute paths, or `none` for no commands:

```bash
# One command: let the agent reload the firewall
SUDO_ALLOWED_COMMANDS=/usr/local/sbin/init-firewall.sh

# Several commands
SUDO_ALLOWED_COMMANDS=/usr/local/sbin/init-firewall.sh,/usr/sbin/iptables -t nat -L -n -v
```

- Without arguments, the command may be run with any arguments. With arguments, only with exactly those. A trailing `""` forbids arguments (`/usr/bin/stat ""`).
- Commands `node` can modify (anything in `/usr/local/bin` or the home directory) are refused with a warning, because allowing them would grant root.
- Avoid commands that can start a shell or write files as root (`apt-get`, `vim`, `less`, `find`, `tee`, `cp`, `npm`, `docker`, ...): allowing one of them is the same as allowing everything.
- `firewall-status` and `container-init` are always allowed without a password.

#### Where to Set Them

- **Docker run:** in the `.env` file passed with `--env-file`.
- **Docker Compose:** in the `.env` file next to `docker-compose.yml`.
- **Dev container:** in the `.env` file passed with `--env-file` in `runArgs`, or in `containerEnv`. The `devcontainer*.json` files in this repository don't set them, so add them there:

  ```jsonc
  "containerEnv": {
    // ...your other variables
    "SUDO_ALLOWED_COMMANDS": "/usr/local/sbin/init-firewall.sh",
    "SUDO_PASSWORD_HASH": "${localEnv:SUDO_PASSWORD_HASH}"
  }
  ```

#### How It Works

- At container start, `container-init` (run as root by the entrypoint, or by `postStartCommand` in the dev containers) starts the Docker daemon (DinD) or prepares Podman, loads the firewall, installs the sudo policy, then runs the [security check](#startup-security-check). It does this once per container start: calling it again later only repeats the check, so the agent can't re-run it with its own settings.
- Scripts that run as root live in the root-owned `/usr/local/sbin`. `/usr/local/bin` is writable by `node`, so the old paths there are only links kept for compatibility. Point your own configs at `/usr/local/sbin/...`.

### Security Limits

- **Docker access is root access.** In the DinD variants `node` is in the `docker` group and can run privileged containers. Set `DIND_ENABLED=0` to not start the Docker daemon. In the `claude-docker-host` variant the host's Docker socket is mounted, which is root on the host. The [Podman variants](#podman-usage) don't have this problem.
- **Kernel attack surface in the Podman variants.** They run without Docker's seccomp and AppArmor profiles, so the agent can reach more of the host's kernel, and a kernel vulnerability is easier to exploit than in the base variant.
- **The container configuration itself.** If your `devcontainer.json` or `.env` lives inside the workspace, the agent can edit it, and the changes apply on the next rebuild. Keep them outside the workspace, or review changes to them.
- **Whitelisted hosts are fully reachable.** Data can leave through any of them, for example through a push to GitHub.

## Environment Variables

| Variable | Description |
|----------|-------------|
| `CLAUDE_CONFIG_DIR` | Directory for Claude authentication and config (mount from host for persistence) |
| `GH_TOKEN` | GitHub Personal Access Token for `gh` CLI authentication |
| `GIT_USER_NAME` | Git author/committer name (sets `git config --global user.name`) |
| `GIT_USER_EMAIL` | Git author/committer email (sets `git config --global user.email`) |
| `TZ` | Timezone (default: `Europe/Helsinki`). Pass `-e TZ=$TZ` to inherit from host |
| `CLAUDE_CODE_VERSION` | Claude Code version to install (default: `latest`) |
| `SKIP_FIREWALL` | Set to `1` to [turn the firewall off](#turning-the-firewall-off) |
| `SUDO_ALLOWED_COMMANDS` | Commands `node` may run with sudo without a password, or `none` (see [Sudo Policy](#sudo-policy)) |
| `SUDO_PASSWORD_HASH` | Hash from `openssl passwd -6`; all other sudo commands then require that password (see [Sudo Policy](#sudo-policy)) |
| `DIND_ENABLED` | DinD variants: set to `0` to not start the Docker daemon (default: `1`). Docker access is equivalent to root |
| `DOCKER_HOST` | Docker daemon socket (default: `unix:///var/run/docker.sock`; Podman variants: `unix:///run/user/1000/podman/podman.sock`) |
| `PLAYWRIGHT_BROWSERS_PATH` | Path to pre-installed Playwright browsers (default: `/opt/playwright-browsers`) |
| `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD` | Set to `1` to skip browser downloads (default: `1`, browsers are pre-installed) |
| `NOTIFICATION_URL` | URL to POST notifications to when Claude is idle or needs permission (e.g., `https://ntfy.sh/your-topic`) |
| `VAADIN_PRO_KEY` | Vaadin Pro/Commercial subscription key for commercial components (Charts, Board, etc.) and Acceleration Kits |
| `SSH_PUBLIC_KEY` | Optional SSH public key(s), one per line. When set, sshd starts on container port 2222 with public key login only (no passwords) as `node` (see [SSH Access](#ssh-access)) |

## Notifications

The container can notify you when Claude needs attention via any URL that accepts POST requests (e.g., [ntfy.sh](https://ntfy.sh), Slack webhooks, custom endpoints).

### Setup

Set the `NOTIFICATION_URL` environment variable:
```bash
# In .env file
NOTIFICATION_URL=https://ntfy.sh/your-topic-here

# Or via docker run
docker run -it --rm \
  -e NOTIFICATION_URL=https://ntfy.sh/your-topic-here \
  claude-container:base
```

The entrypoint automatically configures Claude Code hooks in `settings.json` for these events:

| Event | Message |
|-------|---------|
| `idle_prompt` | Claude finished and is waiting for your input (60+ seconds idle) |
| `permission_prompt` | Claude needs your permission to proceed |
| `elicitation_dialog` | Claude is asking a question and waiting for your answer |

### Additional Hook Events

You can manually add more hooks to `~/.claude/settings.json` for these events:

| Matcher / Event | Description |
|-----------------|-------------|
| `auth_success` | Authentication completed |
| `Stop` (event, not matcher) | Claude finished responding (fires every time) |
| `TaskCompleted` (event) | A task was marked as completed |

See the [Claude Code hooks documentation](https://docs.anthropic.com/en/docs/claude-code/hooks) for the full reference.

## SSH Access

All variants can optionally run an SSH server, so you can connect from another terminal, another machine, or an IDE's remote-SSH feature. It is **off by default** and only starts when `SSH_PUBLIC_KEY` is set.

### Setup

1. Generate a key pair on your host (Linux/macOS one-liner, prints the line to paste into `.env`):
   ```bash
   ssh-keygen -t ed25519 -f ~/.ssh/claude-container -N "" && echo "SSH_PUBLIC_KEY=$(cat ~/.ssh/claude-container.pub)"
   ```
2. Add the printed `SSH_PUBLIC_KEY=...` line to your `.env` file (or pass it with `-e SSH_PUBLIC_KEY="$(cat ~/.ssh/claude-container.pub)"`).
3. Publish the SSH port. The container always listens on **2222**; choose any host port:
   ```bash
   docker run -it --rm \
     --cap-add=NET_ADMIN \
     --cap-add=NET_RAW \
     --env-file .env \
     -v "$(pwd):/workspace" \
     -p 2222:2222 \
     claude-container:base
   ```
   With Docker Compose, uncomment the `# - "2222:2222"` line under the service's `ports:`. With the dev container configs, uncomment `"appPort"`.
4. Connect:
   ```bash
   ssh -i ~/.ssh/claude-container -p 2222 node@localhost
   ```

### Details

- **Public key login only**, as the `node` user. Password, keyboard-interactive and root logins are disabled, so the password set with [`SUDO_PASSWORD_HASH`](#setting-a-sudo-password) can't be used to log in over SSH. Before starting sshd, the container checks its effective configuration (`sshd -T`) and does not start it if any other login method could be possible.
- `SSH_PUBLIC_KEY` may contain several keys separated by newlines; invalid lines are skipped with a warning. The keys are written to `/etc/ssh/authorized_keys/node`, which is owned by root, and only that file is used: keys in `~/.ssh/authorized_keys` are ignored. To change the keys, change `SSH_PUBLIC_KEY` and recreate the container.
- **Restrict sudo to keep the agent from authorizing its own keys.** With a restricted [sudo policy](#sudo-policy), `node` can't change the key file or the sshd configuration. With the default unrestricted sudo, or any other route to root such as Docker access, the agent can change both.
- **Why not mount an `authorized_keys` file read-only instead?** It would add little protection. Without root, the agent already can't write the key file. With root, it doesn't need to: it can point sshd at a different file. A mount also ties the container to a file on your host, and if it is ever mounted without `:ro`, changes made in the container land in that host file. `setup-ssh` rewrites `/etc/ssh/authorized_keys/node` at every start, so mounting over it is not supported.
- **Never mount your host's `~/.ssh` writable into the container.** The agent could add its own key to your host's `authorized_keys` and, if your host runs an SSH server, log in to the **host**. A read-only mount still lets the agent read your private keys, so avoid that too.
- sshd is started by `container-init` before the [sudo policy](#sudo-policy) is applied, so it works with restricted sudo too.
- SSH sessions get the same environment as the container (`GH_TOKEN`, `CLAUDE_CONFIG_DIR`, `JAVA_HOME`, `PATH`, ...) and use zsh, so `claude`/`opencode`, `java`, `gh` etc. work as in `docker exec`.
- **Running several containers:** give each one a different host port, e.g. `-p 2223:2222`, and connect with `ssh -p 2223 ...`.
- **Host keys** are generated when the container starts, so a new container (e.g. after `--rm`) has new host keys and `ssh` warns about a changed host key. For local throwaway containers you can skip host key checks with an entry in `~/.ssh/config`:
  ```
  Host claude-container
    HostName localhost
    Port 2222
    User node
    IdentityFile ~/.ssh/claude-container
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
  ```
  Then just `ssh claude-container`.
- The firewall only restricts **outbound** traffic, so it doesn't block incoming SSH. To accept connections from your own machine only, publish the port on loopback: `-p 127.0.0.1:2222:2222`.

## Vaadin Commercial Components

The container supports [Vaadin commercial components](https://vaadin.com/components) (Charts, Board, Grid Pro, etc.) and Acceleration Kits via the `VAADIN_PRO_KEY` environment variable.

### Providing the Pro Key

There are two ways to provide your Vaadin Pro subscription key:

**Option 1: Environment variable (recommended for containers)**

Set `VAADIN_PRO_KEY` in your `.env` file or pass it directly:
```bash
# In .env file
VAADIN_PRO_KEY=your-pro-key-here

# Or via docker run
docker run -it --rm \
  -e VAADIN_PRO_KEY=your-pro-key-here \
  claude-container:base
```

**Option 2: Mount a proKey file**

If you prefer file-based configuration, mount your `~/.vaadin/proKey` file from the host:
```bash
docker run -it --rm \
  -v "${HOME}/.vaadin:/home/node/.vaadin:ro" \
  claude-container:base
```

### Firewall Domains

With the firewall on, allow these hosts in your [whitelist](#customizing-the-domain-whitelist) (they are in the default file, commented out):
```
maven.vaadin.com
tools.vaadin.com
vaadin.com
cdn.vaadin.com
```

## Playwright

The container includes Playwright with Chromium pre-installed, ready to use with both Node.js and Java Playwright libraries.

### Pre-installed Browsers

The container includes **multiple versions** of Chromium to support different use cases:

- **Standard Playwright Chromium** (e.g., `chromium-1208`) - For Java Playwright and direct Node.js Playwright usage
- **Agent CLI Chromium** (e.g., `chromium-1210`) - For the Playwright Agent CLI (`@playwright/cli`), used by agents for browser automation
- **FFmpeg** (for video recording)

Pre-installing each ensures the browser automation tooling works without downloading browsers at runtime.

Browsers are installed at `/opt/playwright-browsers` and owned by the `node` user (writable for lock files).

### Browser Automation for Agents (Playwright Agent CLI)

Agents drive a browser with the [Playwright Agent CLI](https://playwright.dev/agent-cli/introduction) (`@playwright/cli`): the agent runs plain `playwright-cli` shell commands with concise output and loads skills on demand. Because tool schemas and page snapshots don't sit in the context window, it's **fast and token-efficient**.

**Pre-installed skill (no setup needed).** The agent-facing skill is baked into the image at `~/.claude/skills/playwright-cli`. Claude Code loads personal skills from `~/.claude/skills`, and OpenCode also discovers skills there, so both agents pick it up automatically in any project — without touching your mounted workspace.

**Quick use:**
```bash
playwright-cli open                         # launch the browser (headless by default)
playwright-cli goto https://example.com     # navigate
playwright-cli snapshot                      # accessibility snapshot with element refs
playwright-cli click e15                     # interact using a ref from the snapshot
playwright-cli close
playwright-cli --help                        # full command list
```

To instead install the skill into a specific project (committed to the repo), run `playwright-cli install --skills claude` (or `--skills agents` for the agent-agnostic `.agents/skills` location).

### Java Playwright

The container is configured to work with Java Playwright out of the box:

- `PLAYWRIGHT_BROWSERS_PATH` points to pre-installed browsers
- `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1` prevents unnecessary download attempts
- Required GUI libraries (`libgtk-3`, `libXcursor`) are pre-installed

**Important:** Match your Java Playwright version to the container's Playwright version to use pre-installed browsers.

**Check compatibility info:**
```bash
# Inside the container, run:
playwright-info

# Or check the VERSION file directly:
cat /opt/playwright-browsers/VERSION
```

Example output:
```
Standard Playwright: 1.58.1
  Chromium:          chromium-1208

Agent CLI:           @playwright/cli@0.1.14
  Chromium:          chromium-1210
  Skill:             ~/.claude/skills/playwright-cli
```

Use this version in your Maven `pom.xml`:
```xml
<dependency>
    <groupId>com.microsoft.playwright</groupId>
    <artifactId>playwright</artifactId>
    <version>1.58.1</version>  <!-- Match PLAYWRIGHT_VERSION -->
</dependency>
```

### Remote Debugging (CDP)

You can attach your local Chrome DevTools to a browser that the agent drives inside the container.

#### The two gotchas

To expose a working CDP endpoint, the browser must launch with **both** of these flags:

| Flag | Why |
|------|-----|
| `--remote-debugging-port=9222` | Playwright launches Chromium with `--remote-debugging-pipe` by default, which exposes **no TCP port**. You must force a fixed port. |
| `--remote-allow-origins=*` | Chrome 111+ returns **HTTP 403** on the DevTools WebSocket if the request origin isn't allow-listed. |

**Binding to loopback is sufficient** — no `socat` or `0.0.0.0` bridge is needed. A forwarder that connects from inside the container's network namespace (VS Code Dev Containers port forwarding, `ssh -L`) reaches `127.0.0.1:9222` directly, and Chrome rewrites the debugger URL host to match the forwarded request.

> If you instead publish the port with plain `docker run -p 9222:9222`, also add `--remote-debugging-address=0.0.0.0` so Chrome binds beyond loopback.

#### How to launch with CDP enabled

Hand this to your agent — it just needs to add the two flags wherever it launches the browser:

- **Playwright Agent CLI** — put the flags in the config's `browser.launchOptions.args`:
  ```json
  { "browser": { "launchOptions": { "args": ["--remote-debugging-port=9222", "--remote-allow-origins=*"] } } }
  ```
  ```bash
  playwright-cli open --config=cdp.config.json
  ```

- **Raw Playwright (Node/Java)** — pass them to the launch args:
  ```js
  await chromium.launch({ args: ['--remote-debugging-port=9222', '--remote-allow-origins=*'] });
  ```

#### Connect from your local Chrome

1. Forward port 9222 to your machine. In VS Code Dev Containers this is automatic; otherwise tunnel from inside the container's namespace, e.g. `ssh -L 9222:localhost:9222 user@docker-host`.
2. Open `chrome://inspect`, click **Configure…**, and add `localhost:9222`.
3. The agent-controlled browser appears as a remote target.

> **Note:** Earlier images relied on the Playwright MCP plus a `cdp-proxy-monitor` socat bridge. Both have been removed in favor of the Agent CLI and the fixed-port approach above.

#### Security Note

Remote debugging exposes browser internals. Only enable when needed and do not expose port 9222 to untrusted networks.

## Troubleshooting

### Docker Hub Pulls Fail in DinD

The firewall can block Docker Hub's image storage. See [Docker Hub Image Pulls with Firewall](#docker-hub-image-pulls-with-firewall) for workarounds.

### Docker Daemon Fails to Start

**Symptom:** "Error: Docker daemon failed to start"

**Check logs:**
```bash
# Inside container
cat /var/log/docker.log

# Common issues:
# - Missing privileged mode: Add --privileged flag
# - Missing SYS_ADMIN capability: Add --cap-add=SYS_ADMIN
```

**Solution:** Ensure proper flags:
```bash
docker run --rm --privileged \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  --cap-add=SYS_ADMIN \
  claude-container:dind
```

### Podman Can't Run Containers

If startup prints `Podman can't run containers`, a flag from [Podman Usage](#podman-usage) is usually missing; the message includes Podman's own error.

Ubuntu 23.10 and later restrict user namespaces with AppArmor. If all flags are set and it still fails on such a host, check whether this is the cause by lifting the restriction on the host until the next reboot:

```bash
sudo sysctl kernel.apparmor_restrict_unprivileged_userns=0
```

### Connection Refused or a Domain Is Blocked

See [When Something Is Blocked](#when-something-is-blocked).

### Sudo Asks for a Password or Is Denied

The [sudo policy](#sudo-policy) is restricted. Run `sudo -l` to list what is allowed. If a command from `SUDO_ALLOWED_COMMANDS` is missing, the startup log says why it was refused.

### Permission Denied Errors

**Symptom:** "Permission denied" when accessing Docker socket

**For host socket variant:**
```bash
# Ensure your user is in docker group on host
sudo usermod -aG docker $USER
newgrp docker

# Or run container with your user's UID
docker run --rm -u $(id -u):$(getent group docker | cut -d: -f3) \
  -v /var/run/docker.sock:/var/run/docker.sock \
  claude-container:dind
```

### Overlay2 Storage Driver Issues

**Symptom:** "invalid argument" when running nested containers

**Solution:** Use a named volume for `/var/lib/docker`:
```bash
docker run --rm --privileged \
  -v claude-docker-data:/var/lib/docker \
  claude-container:dind
```

## Rebuilding

After modifying the Dockerfile:

```bash
# Docker Compose (base variant)
docker compose build --no-cache claude

# Docker Compose (DinD variants)
docker compose build --no-cache claude-dind
docker compose build --no-cache claude-docker-host

# Docker Compose (Podman variant)
docker compose build --no-cache claude-podman

# Docker directly
docker build --no-cache -t claude-container:base --target base .devcontainer/
docker build --no-cache -t claude-container:dind --target dind .devcontainer/
```

## Quick Reference (Docker Remote)

For Docker remote setups where the Docker daemon runs on a separate host, use absolute paths on the Docker host:

```bash
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --cap-add=NET_RAW \
  -v "/home/deb/claude-container-config:/claude-container-config" \
  -w /workspace \
  -e CLAUDE_CONFIG_DIR="/claude-container-config" \
  claude-container
```
