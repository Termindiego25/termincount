#!/usr/bin/env bash
# Dedicated TerminCount Compose stack. Never run against a shared database.
set -Eeuo pipefail
umask 077
die() { echo "$*" >&2; exit 1; }
dc() { docker compose -f docker-compose.yaml "$@"; }
[[ -f docker-compose.yaml && -f postgresql.env && -f termincount.env ]] || die "Run from the live TerminCount deployment directory"
base=$(pwd -P)
mkdir -p backups
exec 9>backups/.pg19-lock
flock -n 9 || die "Another migration is running"
db() {
  docker exec -i "$1" sh -ec 'exec psql -XqAt -v ON_ERROR_STOP=1 -U "$(cat /run/secrets/db_username)" -d "$(cat /run/secrets/db_database)"'
}
dump() {
  docker exec termincount_db sh -ec 'exec pg_dump -Fc -U "$(cat /run/secrets/db_username)" -d "$(cat /run/secrets/db_database)"' > "$1"
  chmod 600 "$1"
  test -s "$1"
}
restore() {
  docker exec -i "$1" sh -ec 'exec pg_restore --single-transaction --exit-on-error -U "$(cat /run/secrets/db_username)" -d "$(cat /run/secrets/db_database)"' < "$2"
}
fingerprint() {
  db "$1" <<'SQL' | sha256sum | cut -d' ' -f1
SET TIME ZONE 'UTC';
SELECT current_database(), current_user, pg_encoding_to_char(encoding), datlocprovider, datcollate, datctype FROM pg_database WHERE datname=current_database();
SELECT 'polls',to_jsonb(t) FROM polls t ORDER BY id COLLATE "C";
SELECT 'options',to_jsonb(t) FROM poll_options t ORDER BY id;
SELECT 'votes',to_jsonb(t) FROM vote_events t ORDER BY id;
SELECT 'receipts',to_jsonb(t) FROM mutation_receipts t ORDER BY poll_id COLLATE "C",request_id COLLATE "C";
SELECT to_jsonb(s) FROM pg_sequences s WHERE schemaname='public' ORDER BY sequencename COLLATE "C";
SQL
}
ready() {
  for ((i=0;i<90;i++)); do
    if docker exec "$1" sh -ec 'test "$(cat /proc/1/comm)" = postgres && pg_isready -q -h 127.0.0.1' 2>/dev/null; then return; fi
    sleep 2
  done
  die "PostgreSQL no esta listo: $1"
}

src=termincount_db
app=termincount_app
mount_path() { docker inspect -f '{{range .Mounts}}{{if eq .Destination "/var/lib/postgresql"}}{{.Source}}{{end}}{{end}}' "$1"; }
current=$(mount_path "$src")
[[ $(realpath data) == "$base/data" && "$current" == "$base/data/"* && $(realpath "$current") == "$current" ]] || die "Unsupported source mount"
for service in "$src" "$app"; do
  [[ $(docker inspect -f '{{.State.Health.Status}}' "$service") == healthy ]] || die "$service is not healthy"
  ref=$(dc config --format json | python3 -c 'import json,sys; print(json.load(sys.stdin)["services"][sys.argv[1]]["image"])' "$service")
  [[ $(docker image inspect -f '{{.Id}}' "$ref") == "$(docker inspect -f '{{.Image}}' "$service")" ]] || die "Compose/image mismatch: $service"
done
[[ $(db "$src" <<< 'SHOW server_version_num;') =~ ^(18|19)[0-9]{4}$ ]] || die "Only PG18/19 supported"
[[ $(db "$src" <<< "SELECT count(*) FROM pg_database WHERE NOT datistemplate AND datname NOT IN ('postgres',current_database());") == 0 ]] || die "Other databases present"
if [[ $(db "$src" <<< 'SELECT current_database();') != postgres ]]; then
  # Bootstrap objects have reserved OIDs. Large objects need a separate check.
  aux=$(docker exec -i "$src" sh -ec 'exec psql -XqAt -v ON_ERROR_STOP=1 -U "$(cat /run/secrets/db_username)" -d postgres' <<'SQL'
SELECT EXISTS (SELECT FROM pg_depend WHERE objid >= 16384)
    OR EXISTS (SELECT FROM pg_largeobject_metadata);
SQL
  )
  [[ "$aux" == f ]] || die "Auxiliary postgres database contains user objects; migration refused"
fi
[[ $(db "$src" <<< "SELECT count(*) FROM pg_roles WHERE rolname !~ '^pg_' AND rolname <> current_user;") == 0 ]] || die "Other roles present"
locale=$(db "$src" <<< "SELECT datcollate FROM pg_database WHERE datname=current_database() AND datlocprovider='c' AND encoding=6 AND datcollate=datctype;")
[[ "$locale" =~ ^[a-zA-Z0-9_.-]+$ ]] || die "Unsupported locale"
space=$(df -PB1 data | awk 'END {print $4}')
bytes=$(db "$src" <<< 'SELECT pg_database_size(current_database());')
((space > 3*bytes+268435456)) || die "Insufficient free space for restore and backup"
db_image=termindiego25/termincount:postgres-19.0-2.0.1
app_image=termindiego25/termincount:2.0.1
case "${1:-}" in
  '') docker pull "$db_image"; docker pull "$app_image" ;;
  --local-images) docker image inspect "$db_image" "$app_image" >/dev/null ;;
  *) die "Usage: bash migrate-pg19.sh [--local-images]" ;;
esac
work=$(mktemp -d backups/pg19-cutover.XXXXXXXX)
dest=$(mktemp -d "$base/data/pg19.XXXXXXXX")
cp -p docker-compose.yaml "$work/original.yaml"
cp -p postgresql.env termincount.env "$work/"
cp -a secrets "$work/"
if [[ -f .env ]]; then cp -p .env "$work/"; fi
docker inspect -f '{{.Image}}' "$src" > "$work/old-db.id"
docker inspect -f '{{.Image}}' "$app" > "$work/old-app.id"
echo "Checkpoint: $work ; new database: $dest"
# Modify only the standard short-form image, socket and bind entries. Verify the
# rendered configuration before using it; do not serialize secrets to stdout.
python3 - "$work" "$current" "$dest" "$app_image" "$db_image" <<'PY'
import pathlib, re, sys
work, old, new, app, db = sys.argv[1:]
s = pathlib.Path(work, 'original.yaml').read_text()
for name, ref in [('termincount_app',app), ('termincount_db',db)]:
    s,n = re.subn(r'(?m)^(  '+name+r':\s*\n(?:    [^\n]*\n)*?    image: )[^\n]+',lambda m:m[1]+ref,s)
    if n!=1: sys.exit('Nonstandard service: '+name)
old='./'+str(pathlib.Path(old).relative_to(pathlib.Path.cwd()))
new='./'+str(pathlib.Path(new).relative_to(pathlib.Path.cwd()))
if s.count(old+':/var/lib/postgresql')!=1: sys.exit('Nonstandard database bind')
s=s.replace(old+':/var/lib/postgresql',new+':/var/lib/postgresql')
s=re.sub(r'/var/run/postgresql:uid=\d+,gid=\d+,mode=3775','/var/run/postgresql:uid=999,gid=999,mode=3775',s)
pathlib.Path(work,'target.yaml').write_text(s)
PY
target() { docker compose --project-directory "$base" -f "$work/target.yaml" "$@"; }
target config --format json | python3 -c 'import json,sys
s=json.load(sys.stdin)["services"]; d=s["termincount_db"]
assert d["image"]==sys.argv[1] and s["termincount_app"]["image"]==sys.argv[2]
assert [v["source"] for v in d["volumes"] if v["target"]=="/var/lib/postgresql"]==[sys.argv[3]]' "$db_image" "$app_image" "$dest"
docker run --rm --network none --read-only --user 0:0 --cap-drop ALL --cap-add CHOWN --cap-add FOWNER --cap-add DAC_OVERRIDE \
  --mount "type=bind,src=$dest,dst=/var/lib/postgresql" --entrypoint sh "$db_image" -ec '
  cd /var/lib/postgresql; test -z "$(ls -A)"; chmod 711 .; mkdir -m 700 19; chown postgres:postgres 19'
printf '%s\n' 'services:' '  termincount_db:' '    networks: !reset []' '    network_mode: none' > "$work/offline.yaml"
stage=''; stopped=0; switched=0; writers=0
recover() {
  status=$?; trap - EXIT; set +e
  if [[ -n $stage ]]; then docker stop -t 60 "$stage" >/dev/null && docker rm "$stage" >/dev/null; fi
  if ((status && stopped && !writers)); then
    echo 'Restoring previous stack before admitting writes' >&2
    if ((switched)); then cp "$work/original.yaml" docker-compose.yaml || exit 1; fi
    dc up -d --pull never --wait --wait-timeout 150 || echo 'Rollback health not confirmed' >&2
  fi
  exit "$status"
}
trap recover EXIT
stage=$(docker compose --project-directory "$base" -p "tc19-$$" -f "$work/target.yaml" -f "$work/offline.yaml" \
  run -d --no-deps --pull never -e "POSTGRES_INITDB_ARGS=--lc-collate=$locale --lc-ctype=$locale" "$src")
[[ $(docker inspect -f '{{.HostConfig.NetworkMode}}' "$stage") == none && $(mount_path "$stage") == "$dest" ]]
ready "$stage"
sql="SELECT current_database(), current_user, encoding, datlocprovider, datcollate, datctype, datlocale FROM pg_database WHERE datname=current_database();"
[[ $(db "$src" <<< "$sql") == "$(db "$stage" <<< "$sql")" ]] || die "Cluster identity/locale mismatch"
stopped=1
dc stop -t 60 "$app"
dump "$work/final.dump"
fingerprint "$src" > "$work/before"
restore "$stage" "$work/final.dump"
fingerprint "$stage" > "$work/restored"
cmp "$work/before" "$work/restored"
docker stop -t 60 "$stage" >/dev/null
docker rm "$stage" >/dev/null
stage=''
switched=1
cp "$work/target.yaml" docker-compose.yaml
dc up -d --pull never --no-deps --wait --wait-timeout 150 "$src"
ready "$src"
[[ $(mount_path "$src") == "$dest" ]]
fingerprint "$src" > "$work/after"
cmp "$work/before" "$work/after"
docker exec "$src" postgres --version
writers=1
dc up -d --pull never --no-deps --wait --wait-timeout 150 "$app"
dc ps
echo "MIGRATION_OK; keep $work and $current"
