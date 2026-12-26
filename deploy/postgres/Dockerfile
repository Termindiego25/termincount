# syntax=docker/dockerfile:1
FROM postgres:19.0-trixie@sha256:a3b48114862b375a73475637947e96ac529f8833eb805f85e9b3c7257e5f03e8

RUN apt-get update && apt-get -y upgrade && rm -rf /var/lib/apt/lists/* \
    && dpkg --compare-versions "$(dpkg-query -W -f='${Version}' libc6)" ge '2.41-12+deb13u6' \
    && test "$(postgres -V | cut -d' ' -f3)" = '19.0' && test "$(id -u postgres)" = 999
# Use Debian's own privilege dropper rather than the Go runtime bundled in gosu.
RUN set -eu; ep=/usr/local/bin/docker-entrypoint.sh; \
    test "$(grep -c 'exec gosu postgres ' "$ep")" = 1; \
    command -v setpriv; \
    sed -i 's/exec gosu postgres /exec setpriv --reuid=postgres --regid=postgres --init-groups -- /' "$ep"; \
    rm "$(command -v gosu)"; \
    test "$(setpriv --reuid=postgres --regid=postgres --init-groups -- id -u)" = 999
# Ship the merged official filesystem, not deleted executables in vendor layers.
FROM scratch
COPY --from=0 / /
ENV LANG=en_US.utf8 PG_MAJOR=19 PGDATA=/var/lib/postgresql/19/docker \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/lib/postgresql/19/bin
VOLUME ["/var/lib/postgresql"]
EXPOSE 5432
STOPSIGNAL SIGINT
COPY --chmod=755 deploy/postgres/entrypoint.sh /usr/local/bin/termincount-postgres-entrypoint
ENTRYPOINT ["/usr/local/bin/termincount-postgres-entrypoint"]
CMD ["postgres"]

ARG VERSION=2.0.2
ARG VCS_REF=unknown
ARG BUILD_DATE=unknown
LABEL org.opencontainers.image.title="TerminCount PostgreSQL" \
      org.opencontainers.image.description="Official PostgreSQL 19 Debian image with legacy directory guard" \
      org.opencontainers.image.authors="Termindiego25" \
      org.opencontainers.image.source="https://github.com/Termindiego25/termincount" \
      org.opencontainers.image.documentation="https://github.com/Termindiego25/termincount/blob/master/docs/OPERATIONS.md" \
      org.opencontainers.image.version="19.0" \
      org.opencontainers.image.revision="${VCS_REF}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.licenses="PostgreSQL" \
      es.diegosr.termincount.release="${VERSION}"
