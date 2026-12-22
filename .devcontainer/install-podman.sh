#!/bin/bash
# Install rootless Podman for the Podman variants (shared by the `podman` and
# `opencode-podman` stages). Run as root during the image build.
#
# Podman runs as the node user, without a root daemon and without --privileged, so
# access to it is not root access: the firewall and the sudo policy keep working.

set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

# podman-docker provides `docker` as a wrapper around podman, podman-compose is what
# `podman compose` runs, nftables is used by Podman's own (nested) bridge networks
apt-get update
apt-get install -y --no-install-recommends \
    podman \
    podman-docker \
    podman-compose \
    crun \
    netavark \
    aardvark-dns \
    nftables \
    passt \
    uidmap \
    libcap2-bin
rm -rf /var/lib/apt/lists/*

# The kernel accepts an ID mapping only from the owner of the user namespace (or with
# CAP_SYS_ADMIN, which the container doesn't have). setuid root changes the owner to
# root, so use file capabilities instead, which keep these running as node.
chmod u-s /usr/bin/newuidmap /usr/bin/newgidmap
setcap cap_setuid+ep /usr/bin/newuidmap
setcap cap_setgid+ep /usr/bin/newgidmap

# IDs node may use in its containers. They must not include any ID used in the image.
echo "node:100000:65536" > /etc/subuid
echo "node:100000:65536" > /etc/subgid

# Resolve short names like `alpine` the way Docker does
mkdir -p /etc/containers/registries.conf.d
echo 'unqualified-search-registries = ["docker.io"]' \
    > /etc/containers/registries.conf.d/00-docker-hub.conf

# Don't print "Emulate Docker CLI using podman" on every docker command
touch /etc/containers/nodocker

# Image and container storage. Must be owned by node: a new volume copies it from here.
install -d -o node -g node -m 0755 \
    /home/node/.local /home/node/.local/share /home/node/.local/share/containers
