#!/usr/bin/env bash
# Veor Crew: the nightly backup (stage 4). Run by .github/workflows/nightly-backup.yml,
# and locally by the test kit.
#
#   1. reads the database as backup_reader (read-only) and the CV files (Storage, S3),
#   2. checks the copy really restores: a fresh Postgres without network, all migrations,
#      then the night's data; the row counts must match the live database,
#   3. packs it, encrypts it with age (only the owner's private key opens it),
#   4. uploads it to Backblaze B2 with a write-only key,
#   5. tells Healthchecks.io: started / done / failed (no "done" → e-mail + Telegram).
#
# Settings (environment). Required: BACKUP_DB_URL, AGE_RECIPIENT.
#   STORAGE_S3_ENDPOINT, STORAGE_S3_REGION, STORAGE_S3_KEY_ID, STORAGE_S3_SECRET  the CV files
#   B2_S3_ENDPOINT, B2_KEY_ID, B2_APP_KEY, B2_BUCKET                              where it goes
#   HEALTHCHECK_URL                                                               the ping address
#   PG_DOCKER=1        use postgres:<server major> in Docker for the tools and the check (CI)
#   KEEP_DIR=…         keep the encrypted file here (local test; CI uploads instead)
#   CHECK_URL=…        local check: an empty database to restore into (instead of Docker)
#   REPO=…             the repository (migrations, stub); default: two levels up
#   FILES_FROM=…       local test: take the "Storage" files from this folder
set -euo pipefail
umask 077

: "${BACKUP_DB_URL:?BACKUP_DB_URL is not set}"
: "${AGE_RECIPIENT:?AGE_RECIPIENT is not set}"
REPO=${REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
HERE=$REPO/scripts/backup
STAMP=$(date -u +%Y-%m-%dT%H%MZ)
NAME=veorcrew-$STAMP
WORK=$(mktemp -d)
OUT=$WORK/$NAME
mkdir -p "$OUT/files"
LOG=$WORK/log.txt
CHECK_NAME=veorcrew-restore-check-$$

ping_hc() {   # $1 = "" | /start | /fail, $2 = message
  [ -n "${HEALTHCHECK_URL:-}" ] || return 0
  curl -fsS -m 15 --retry 3 -o /dev/null --data-raw "${2:-}" "${HEALTHCHECK_URL}$1" || true
}
cleanup() {
  [ -n "${PG_DOCKER:-}" ] && docker rm -f "$CHECK_NAME" >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
fail() {
  echo "BACKUP FAILED: $*" | tee -a "$LOG" >&2
  # only the short reason leaves for Healthchecks: the log may hold a line with somebody's data
  # (an e-mail inside a Postgres error). The whole log stays in the GitHub Actions run.
  ping_hc /fail "backup failed: $* (details: the log of this run in GitHub Actions)"
  exit 1
}
trap 'fail "line $LINENO"' ERR
trap cleanup EXIT
say() { echo "$(date -u +%H:%M:%S) $*" | tee -a "$LOG"; }

ping_hc /start

# ---- the tools: the same Postgres major version as the server ----
if [ -n "${PG_DOCKER:-}" ]; then
  num=$(docker run --rm -e PGCONNECT_TIMEOUT=20 postgres:17 psql "$BACKUP_DB_URL" -Atc "show server_version_num")
  MAJOR=$(( num / 10000 ))
  IMG=postgres:$MAJOR
  pg() { docker run --rm -i -u "$(id -u):$(id -g)" -v "$WORK:$WORK" -e PGCONNECT_TIMEOUT=20 "$IMG" "$@"; }
else
  pg() { "$@"; }
  MAJOR=$(( $(psql "$BACKUP_DB_URL" -Atc "show server_version_num") / 10000 ))
fi
say "server: Postgres $MAJOR"

# row counts of every table we restore; taken before and after the dump.
# Live, the logins are read through backup_export (migration 43); restored, they are real tables.
count_sql() {   # $1 = where the logins are: "live" or "restored"
  local auth="n.nspname = 'auth' and c.relname in ('users','identities')"
  local label="n.nspname"
  if [ "$1" = live ]; then
    auth="n.nspname = 'backup_export' and c.relname like 'auth\\_%'"
    label="case when n.nspname = 'backup_export' then 'auth' else n.nspname end"
  fi
  echo "select string_agg(format('%s.%s=%s', $label, case when n.nspname = 'backup_export' then substr(c.relname, 6) else c.relname end,
    (xpath('/row/n/text()', query_to_xml(format('select count(*) as n from %I.%I', n.nspname, c.relname), false, true, '')))[1]::text), ',' order by 1)
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r','p','v') and ((n.nspname in ('public','private') and c.relkind <> 'v') or ($auth))"
}
before=$(pg psql "$BACKUP_DB_URL" -Atc "$(count_sql live)")

# ---- 1. the database ----
say "dumping the data"
pg pg_dump "$BACKUP_DB_URL" -Fc --data-only --schema=public --schema=private -f "$OUT/data.dump"
# the logins (auth.users, auth.identities) as CSV, through the read windows of migration 43
for v in $(pg psql "$BACKUP_DB_URL" -Atc "select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'backup_export' and c.relname like 'auth\\_%' order by 1"); do
  pg psql "$BACKUP_DB_URL" -v ON_ERROR_STOP=1 -qc "\\copy (select * from backup_export.$v) to '$OUT/$v.csv' with (format csv, header)"
done
# for reference: the schema as it was (a restore builds it from the migrations of this commit)
pg pg_dump "$BACKUP_DB_URL" --schema-only --schema=public --schema=private -f "$OUT/schema.sql"
after=$(pg psql "$BACKUP_DB_URL" -Atc "$(count_sql live)")
files_expected=$(pg psql "$BACKUP_DB_URL" -Atc "select coalesce(string_agg(format('%s=%s', bucket_id, n), ',' order by bucket_id), '') from (select bucket_id, count(*) n from backup_export.storage_objects group by 1) x")

# ---- the CV files ----
if [ -n "${FILES_FROM:-}" ]; then
  cp -r "$FILES_FROM"/. "$OUT/files/"
elif [ -n "${STORAGE_S3_ENDPOINT:-}" ]; then
  say "downloading the files"
  cfg=$WORK/aws.cfg
  printf '[default]\nregion = %s\ns3 =\n  addressing_style = path\n' "${STORAGE_S3_REGION:-eu-central-1}" > "$cfg"
  for b in $(pg psql "$BACKUP_DB_URL" -Atc "select id from backup_export.storage_buckets order by 1"); do
    AWS_CONFIG_FILE=$cfg AWS_ACCESS_KEY_ID=$STORAGE_S3_KEY_ID AWS_SECRET_ACCESS_KEY=$STORAGE_S3_SECRET \
      aws s3 sync "s3://$b" "$OUT/files/$b" --endpoint-url "$STORAGE_S3_ENDPOINT" --only-show-errors
  done
else
  say "no Storage settings: files are not in this copy"
fi
files_got=$(for d in "$OUT"/files/*/; do n=$(find "$d" -type f 2>/dev/null | wc -l); [ "$n" -gt 0 ] && printf '%s=%s,' "$(basename "$d")" "$n"; done; true)
files_got=${files_got%,}

# ---- 2. does it restore? ----
say "checking the copy restores"
if [ -n "${PG_DOCKER:-}" ]; then
  docker run -d --name "$CHECK_NAME" --network none -e POSTGRES_PASSWORD=check -e POSTGRES_HOST_AUTH_METHOD=trust \
    -v "$OUT:/backup:ro" -v "$REPO/supabase/migrations:/migrations:ro" -v "$HERE:/scripts:ro" "$IMG" >/dev/null
  # the image starts a temporary server for its first set-up, then the real one: wait for the real one
  for i in $(seq 1 90); do
    docker logs "$CHECK_NAME" 2>&1 | grep -q "PostgreSQL init process complete" \
      && docker exec "$CHECK_NAME" pg_isready -U postgres -q 2>/dev/null && break
    sleep 1
  done
  docker exec -e TARGET=postgres://postgres@localhost/postgres -e MIGRATIONS=/migrations -e STUB=/scripts/check_stub.sql \
    "$CHECK_NAME" bash /scripts/restore_data.sh /backup --prepare >> "$LOG" 2>&1 || fail "the copy did not restore (see the log)"
  restored=$(docker exec "$CHECK_NAME" psql -U postgres -Atc "$(count_sql restored)")
else
  : "${CHECK_URL:?CHECK_URL (an empty database for the check) is not set}"
  TARGET=$CHECK_URL MIGRATIONS=$REPO/supabase/migrations STUB=$HERE/check_stub.sql \
    bash "$HERE/restore_data.sh" "$OUT" --prepare >> "$LOG" 2>&1 || fail "the copy did not restore (see the log)"
  restored=$(psql "$CHECK_URL" -Atc "$(count_sql restored)")
fi

# every table: the restored count lies between the count before and after the dump
bad=$(python3 - "$before" "$after" "$restored" <<'PY'
import sys
parse = lambda s: dict(x.split("=") for x in s.split(",") if x)
b, a, r = map(parse, sys.argv[1:4])
out = []
for t in sorted(set(b) | set(a)):
    lo, hi = sorted((int(b.get(t, 0)), int(a.get(t, 0))))
    got = int(r.get(t, -1))
    if not lo <= got <= hi:
        out.append(f"{t}: live {lo}..{hi}, restored {got}")
print("; ".join(out))
PY
)
[ -z "$bad" ] || fail "restored row counts differ: $bad"
[ "$files_got" = "$files_expected" ] || [ -z "${STORAGE_S3_ENDPOINT:-}${FILES_FROM:-}" ] \
  || say "WARNING files: expected $files_expected, got $files_got"

cat > "$OUT/manifest.txt" <<EOF
Veor Crew backup $STAMP
postgres_major=$MAJOR
commit=${GITHUB_SHA:-local}
rows=$after
files_expected=$files_expected
files_in_copy=$files_got
restore_check=ok
migrations=$(ls "$REPO/supabase/migrations" | tail -1)
EOF

# ---- 3. pack and encrypt ----
FILE=$WORK/$NAME.tar.gz.age
tar -C "$WORK" -czf - "$NAME" | age -r "$AGE_RECIPIENT" -o "$FILE"
size=$(du -h "$FILE" | cut -f1)
say "encrypted: $NAME.tar.gz.age ($size)"

# ---- 4. upload (write-only key: it cannot read or delete older copies) ----
if [ -n "${B2_BUCKET:-}" ]; then
  case "$B2_S3_ENDPOINT" in http*://*) ep=$B2_S3_ENDPOINT ;; *) ep=https://$B2_S3_ENDPOINT ;; esac
  region=$(echo "$ep" | sed -n 's|^https://s3\.\([a-z0-9-]*\)\.backblazeb2\.com.*|\1|p')
  AWS_ACCESS_KEY_ID=$B2_KEY_ID AWS_SECRET_ACCESS_KEY=$B2_APP_KEY AWS_DEFAULT_REGION=${region:-eu-central-003} \
    aws s3api put-object --bucket "$B2_BUCKET" --key "backups/$NAME.tar.gz.age" --body "$FILE" \
      --endpoint-url "$ep" > /dev/null
  say "uploaded to B2: backups/$NAME.tar.gz.age"
fi
if [ -n "${KEEP_DIR:-}" ]; then cp "$FILE" "$KEEP_DIR/"; fi

ping_hc "" "ok $NAME ($size); rows: $after; files: ${files_got:-none}"
say "done"
