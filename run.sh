#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
WORK="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$WORK/config.env"
mkdir -p "$WORK/out" "$WORK/backups" "$WORK/logs"
LOG="$WORK/logs/run.log"
STAMP="$(date +%Y%m%d_%H%M%S)"
log() { printf '%s [%s] %s\n' "$(date -Is)" "$1" "$2" >> "$LOG"; }
trap 'rc=$?; log ERROR "exit=$rc"; exit "$rc"' ERR

export PGPASSFILE="$AUTH"
db_query() {
    "$CLIENT" -X -w -h "$DB_HOST" -p "$DB_PORT" -U admin -d "$DB" -v ON_ERROR_STOP=1 -A -t -c "$1"
}
dump_db() {
    "$DUMP" -w -h "$DB_HOST" -p "$DB_PORT" -U admin -d "$DB" -Fc -f "$1"
}

run_task() {
    count=$(db_query "SELECT COUNT(*) FROM bookings WHERE event_at >= timestamp '$CHECK_TIME' - interval '1 hour' AND event_at <= timestamp '$CHECK_TIME';")
    printf '%s count=%s\n' "$CHECK_TIME" "$count" >> "$WORK/out/fresh_bookings.log"
    log INFO "fresh_bookings=$count"
}

check_threshold() {
    local min="${MIN_FRESH_BOOKINGS:-1}"
    if (( count < min )); then
        printf '%s WARN check_time="%s" count=%s min=%s\n' "$(date -Is)" "$CHECK_TIME" "$count" "$min" >> "$WORK/out/alerts.log"
        log WARN "fresh_bookings=$count below min=$min"
    else
        log INFO "threshold_check=OK count=$count min=$min"
    fi
}

log INFO "START db=$DB"
run_task
check_threshold
log INFO "END result=OK"
exit 0
