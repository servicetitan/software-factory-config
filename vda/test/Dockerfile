# Builds the sf/vda layer on the same Ubuntu the sf/base image starts from, for CI and local checks.
# The real sf/base lives in a private registry, so this mirrors only what the layer relies on:
# the pinned ubuntu:24.04, a `box` user (uid 100) with /workspace and /home/box, apt retries.
# Build from the repo root:  docker build -f vda/test/Dockerfile -t sf-vda-test .
FROM ubuntu:24.04@sha256:261d8cb462e9e7dba34577fd5e443220b1d9cc650157958bbab4523a5c5124e2
ENV DEBIAN_FRONTEND=noninteractive HOME=/home/box BOX_WORKSPACE=/workspace DISPLAY=:99
RUN printf 'Acquire::Retries "5";\nAcquire::http::Timeout "30";\nAcquire::https::Timeout "30";\n' > /etc/apt/apt.conf.d/80-retries \
    && apt-get update \
    && apt-get install -y --no-install-recommends bash ca-certificates curl procps tar unzip \
    && rm -rf /var/lib/apt/lists/* \
    && (getent group 100 >/dev/null || groupadd -g 100 box) \
    && (getent passwd 100 >/dev/null && usermod -l box -d /home/box "$(getent passwd 100 | cut -d: -f1)" || useradd -u 100 -g 100 -d /home/box -s /bin/bash box) \
    && mkdir -p /workspace /home/box /artifacts /opt/sf/layers/sf/vda/0.1.0 \
    && chown -R 100:100 /workspace /home/box /artifacts

# The layer's steps, run by the same commands layer.yaml lists (as root, in the layer's folder).
COPY vda /opt/sf/layers/sf/vda/0.1.0
WORKDIR /opt/sf/layers/sf/vda/0.1.0
RUN set -e; \
    apt-get update && apt-get install -y --no-install-recommends ffmpeg \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*; \
    bash ./desktop/install.sh; \
    install -D -m 0644 ./skill/SKILL.md "$HOME/.claude/skills/vda-desktop/SKILL.md"; chown -R 100:100 /home/box; \
    test -x /usr/bin/Xkasmvnc && test -x /usr/bin/google-chrome-stable \
    && command -v box-desktop box-screenshot box-chrome box-terminal xin

USER box
WORKDIR /workspace
