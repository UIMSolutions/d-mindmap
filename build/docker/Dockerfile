# D-Mindmap server image (browser mode).
#   docker build -f build/docker/Dockerfile -t d-mindmap .
#   docker run -p 8090:8090 -v d-mindmap-data:/data d-mindmap
FROM debian:trixie-slim AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends ldc dub gcc libc6-dev libssl-dev zlib1g-dev ca-certificates \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY . .
RUN dub build -b release -c server --compiler=ldc2 \
 && sh build/scripts/install.sh /usr /out

FROM debian:trixie-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends libssl3t64 zlib1g ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --home /data --create-home mindmap
COPY --from=build /out/usr /usr
USER mindmap
ENV MINDMAP_HOST=0.0.0.0 \
    MINDMAP_PORT=8090 \
    MINDMAP_DATA_DIR=/data/mindmaps \
    MINDMAP_EXPORT_DIR=/data/exports
VOLUME ["/data"]
EXPOSE 8090
HEALTHCHECK --interval=30s --timeout=3s CMD ["/bin/sh", "-c", "exec 3<>/dev/tcp/127.0.0.1/8090"]
ENTRYPOINT ["/usr/bin/d-mindmap"]
