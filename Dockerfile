# syntax=docker/dockerfile:1

FROM --platform=$BUILDPLATFORM ghcr.io/openasy/base-build:0.1.0 AS build
ARG TARGETARCH
COPY . .
# VictoriaLogs for the platform being built, checked against the checksum pinned in the script (ADR 0027, 0035).
RUN --mount=type=cache,target=/root/.npm node scripts/victorialogs.ts linux "$TARGETARCH" /app/vendor \
  && DATA_OWNER=1000 openasy-build vendor/victoria-logs

# openssl makes the syslog certificate on first start; everything else is Node and VictoriaLogs. Node runs the
# TypeScript sources directly; only production dependencies are copied.
FROM ghcr.io/openasy/base-agent:0.1.0
RUN apt-get update && apt-get install -y --no-install-recommends openssl && rm -rf /var/lib/apt/lists/*
COPY --from=build /out /
# SQLite and VictoriaLogs' storage live in /data, openssl's scratch files in /tmp (tmpfs in compose), so the root
# filesystem can be read-only (ADR 0022).
ENV PORT=8080 LOGS_DATA=/data
VOLUME /data
# 8080 UI, API and ingest; 6514 syslog over TLS; 1514 plain syslog over TCP and UDP, for sources that allow it.
EXPOSE 8080 6514 1514 1514/udp
USER node
CMD ["node", "server/main.ts"]
