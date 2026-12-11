# syntax=docker/dockerfile:1

FROM --platform=$BUILDPLATFORM oven/bun:1.4.5-alpine@sha256:da816670775f4c2b4e990b6b1847cf5540dcdc721a42033dd331ce7a88ba6a3b AS installer
FROM --platform=$BUILDPLATFORM node:26.15.0-alpine3.25 AS base
WORKDIR /app
COPY --from=installer /usr/local/bin/bun /usr/local/bin/bun
RUN apk upgrade --no-cache && apk add --no-cache 'musl>=1.2.6-r7' \
    && rm -rf /usr/local/lib/node_modules/npm \
    && rm -f /usr/local/bin/npm /usr/local/bin/npx \
    && test "$(bun --version)" = "1.4.5"

FROM base AS dependencies
COPY package.json bun.lock ./
RUN bun install --frozen-lockfile --ignore-scripts

FROM dependencies AS build

COPY . .
RUN bun run build

FROM base AS production-dependencies

ENV NODE_ENV=production

COPY package.json bun.lock ./
RUN bun install --frozen-lockfile --production --ignore-scripts

FROM node:26.15.0-alpine3.25 AS runtime-base
RUN apk upgrade --no-cache && apk add --no-cache 'musl>=1.2.6-r7'

FROM scratch AS runtime

WORKDIR /app

ARG VERSION=2.0.1
ARG VCS_REF=unknown
ARG BUILD_DATE=unknown

LABEL org.opencontainers.image.title="TerminCount" \
      org.opencontainers.image.description="Shareable live vote counter web app built with SvelteKit and PostgreSQL" \
      org.opencontainers.image.authors="Termindiego25" \
      org.opencontainers.image.vendor="Termindiego25" \
      org.opencontainers.image.documentation="https://github.com/Termindiego25/termincount#readme" \
      org.opencontainers.image.url="https://termincount.diegosr.es" \
      org.opencontainers.image.source="https://github.com/Termindiego25/termincount" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.revision="${VCS_REF}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.licenses="GPL-3.0"

ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=3000 \
    SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    BODY_SIZE_LIMIT=16K \
    TERMINCOUNT_RETENTION_DAYS=7 \
    TERMINCOUNT_CLEANUP_INTERVAL_MINUTES=60

COPY --from=runtime-base /usr/local/bin/node /usr/local/bin/node
COPY --from=runtime-base /lib/ld-musl-*.so.1 /lib/
COPY --from=runtime-base /usr/lib/libgcc_s.so.1 /usr/lib/
COPY --from=runtime-base /usr/lib/libatomic.so.1* /usr/lib/
COPY --from=runtime-base /usr/lib/libstdc++.so.6* /usr/lib/
COPY --from=runtime-base /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
COPY --from=production-dependencies /app/node_modules ./node_modules
COPY --from=build /app/build ./build
COPY package.json ./
COPY tools/server.mjs tools/fetch-runtime.mjs ./tools/
COPY src/lib/server/public-origin.ts ./src/lib/server/public-origin.ts

EXPOSE 3000

USER 10001:10001

HEALTHCHECK --interval=30s --timeout=8s --start-period=20s --retries=3 CMD ["/usr/local/bin/node", "--import", "./tools/fetch-runtime.mjs", "-e", "fetch(`http://127.0.0.1:${process.env.PORT || 3000}/healthz`, { signal: AbortSignal.timeout(7000) }).then((r)=>process.exit(r.status===204?0:1)).catch(()=>process.exit(1))"]

CMD ["/usr/local/bin/node", "tools/server.mjs"]
