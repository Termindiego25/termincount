#!/bin/sh
set -eu
case "${1:-}" in
    postgres|-*)
        for version_file in /var/lib/postgresql/PG_VERSION /var/lib/postgresql/data/PG_VERSION /var/lib/postgresql/*/docker/PG_VERSION "$PGDATA/PG_VERSION"; do
            if [ -f "$version_file" ] && [ "$(cat "$version_file")" != "$PG_MAJOR" ]; then
                echo >&2 'Legacy PostgreSQL data detected: verified dump/restore to a new directory required.'
                exit 1
            fi
        done
        ;;
esac
exec /usr/local/bin/docker-entrypoint.sh "$@"
