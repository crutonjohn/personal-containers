ARG VERSION
# n8n 3.x is built on Docker Hardened Images (no package manager), so pull in
# a static ffmpeg/ffprobe build instead of `apk add ffmpeg`.
FROM docker.io/mwader/static-ffmpeg:9.1 AS ffmpeg

FROM docker.io/n8nio/n8n:${VERSION}

COPY --from=ffmpeg /ffmpeg /ffprobe /usr/local/bin/

RUN ffmpeg -version
