# The box user's world, like sf/base: pinned ubuntu:24.04, a `box` user (uid 100) with /workspace and /home/box, and the tools
# sf/base has that the layer uses (bash, curl, tar, ca-certificates). No libicu and no python, as in sf/base.
# Build from the repo root:  docker build -f tests/dotnet-sdk/Dockerfile -t sf-dotnet-sdk-test .
FROM ubuntu:24.04@sha256:261d8cb462e9e7dba34577fd5e443220b1d9cc650157958bbab4523a5c5124e2
ENV DEBIAN_FRONTEND=noninteractive HOME=/home/box
RUN apt-get update \
    && apt-get install -y --no-install-recommends bash ca-certificates curl tar \
    && rm -rf /var/lib/apt/lists/* \
    && (getent group 100 >/dev/null || groupadd -g 100 box) \
    && (getent passwd 100 >/dev/null && usermod -l box -d /home/box "$(getent passwd 100 | cut -d: -f1)" || useradd -u 100 -g 100 -d /home/box -s /bin/bash box) \
    && mkdir -p /workspace /home/box \
    && chown -R 100:100 /workspace /home/box
# The layer's files are mounted at /opt/sf/layers/sf/dotnet-sdk at run time, read-only, as ${{ layer.path }}.
USER box
WORKDIR /workspace
