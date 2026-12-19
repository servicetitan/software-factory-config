# Builds the sf/dotnet-sdk layer on the same Ubuntu the sf/base image starts from, for CI and local checks.
# The real sf/base lives in a private registry, so this mirrors only what the layer relies on:
# the pinned ubuntu:24.04 and a `box` user (uid 100) with /workspace and /home/box.
# Build from the repo root:  docker build -f dotnet-sdk/test/Dockerfile -t sf-dotnet-sdk-test .
FROM ubuntu:24.04@sha256:261d8cb462e9e7dba34577fd5e443220b1d9cc650157958bbab4523a5c5124e2
ENV DEBIAN_FRONTEND=noninteractive HOME=/home/box
RUN apt-get update \
    && apt-get install -y --no-install-recommends bash ca-certificates curl tar libicu74 \
    && rm -rf /var/lib/apt/lists/* \
    && (getent group 100 >/dev/null || groupadd -g 100 box) \
    && (getent passwd 100 >/dev/null && usermod -l box -d /home/box "$(getent passwd 100 | cut -d: -f1)" || useradd -u 100 -g 100 -d /home/box -s /bin/bash box) \
    && mkdir -p /workspace /home/box \
    && chown -R 100:100 /workspace /home/box
# The layer itself is applied at run time by test/run-layer.py (its own env and steps), as the box user, like a box does.
USER box
WORKDIR /workspace
