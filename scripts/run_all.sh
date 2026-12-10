#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ -f .env ]]; then
    set -a
    source ./.env
    set +a
fi

mode=${DB_MODE:-docker}
python=${PYTHON:-python3}
psql=${PSQL:-psql}
export PGDATABASE=${PGDATABASE:-agrodrone}
export PGUSER=${PGUSER:-postgres}
export PGHOST=${PGHOST:-127.0.0.1}
export PGPORT=${PGPORT:-5432}
export PGCLIENTENCODING=UTF8
export PGTZ=UTC

require_passwords() {
    : "${POSTGRES_PASSWORD:?Скопируйте .env.example в .env и задайте POSTGRES_PASSWORD}"
    : "${AGRO_ADMIN_PASSWORD:?Задайте AGRO_ADMIN_PASSWORD в .env}"
    : "${AGRO_AGRONOMIST_PASSWORD:?Задайте AGRO_AGRONOMIST_PASSWORD в .env}"
    : "${AGRO_ENGINEER_PASSWORD:?Задайте AGRO_ENGINEER_PASSWORD в .env}"
    : "${AGRO_OPERATOR_PASSWORD:?Задайте AGRO_OPERATOR_PASSWORD в .env}"
    export PGPASSWORD=${PGPASSWORD:-$POSTGRES_PASSWORD}
}

db_client() {
    local db=$1
    shift
    case "$mode" in
        docker) docker compose exec -T -w /project postgres psql -X -v ON_ERROR_STOP=1 -P pager=off -U "$PGUSER" -d "$db" "$@" ;;
        # В Windows служебные строки psql в русской локали могут выводиться в CP1251.
        local) LANGUAGE=C "$psql" -X -v ON_ERROR_STOP=1 -P pager=off -d "$db" "$@" ;;
        *) printf 'Неизвестный DB_MODE %s\n' "$mode" >&2; return 2 ;;
    esac
}

client() {
    db_client "$PGDATABASE" "$@"
}

ensure_db() {
    require_passwords
    db_client postgres -v db="$PGDATABASE" -q <<'SQL'
SELECT format('CREATE DATABASE %I ENCODING %L LC_COLLATE %L LC_CTYPE %L TEMPLATE template0',
              :'db','UTF8','C','C')
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname=:'db')
\gexec
SQL
    client -qAt <<'SQL'
DO $$
BEGIN
    IF current_setting('server_version_num')::integer / 10000 <> 16 THEN
        RAISE EXCEPTION 'Требуется PostgreSQL 16';
    END IF;
    IF current_setting('server_encoding') <> 'UTF8' THEN
        RAISE EXCEPTION 'Требуется кодировка базы UTF8';
    END IF;
END $$;
SQL
}

reset() {
    ensure_db
    client -c 'DROP SCHEMA IF EXISTS stg CASCADE; DROP SCHEMA IF EXISTS agro CASCADE;'
}

schema() {
    ensure_db
    client -f sql/00_roles_and_schema.sql -f sql/01_tables.sql -f sql/02_indexes.sql \
           -f sql/03_triggers.sql -f sql/04_views.sql -f sql/05_grants.sql
}

load() {
    "$python" -X utf8 scripts/prepare_sources.py
    client -f sql/10_staging.sql -f sql/11_load.sql -f sql/12_synthetic.sql \
           -c 'ANALYZE;'
}

catalog() {
    mkdir -p .work
    client -qAt -f scripts/catalog.sql > .work/catalog.json
}

er() {
    catalog
    "$python" -X utf8 scripts/gen_er.py .work/catalog.json
}

check_er() {
    catalog
    "$python" -X utf8 scripts/check_er.py .work/catalog.json
}

tests() {
    client -f tests/01_constraints_test.sql -f tests/02_roles_test.sql -f tests/03_reconcile.sql
    check_er
    "$python" -X utf8 tests/04_er_vs_schema.py .work/catalog.json
}

query_parameter() {
    local key=$1 value=$2
    if [[ ! $key =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ || $value == *$'\n'* || $value == *$'\r'* ]]; then
        printf 'Некорректный параметр psql\n' >&2
        return 2
    fi
    value=${value//\\/\\\\}
    value=${value//\'/\\\'}
    printf "\\\\set %s '%s'\n" "$key" "$value"
}

query() (
    local id=$1
    shift
    if [[ ! $id =~ ^q[0-9][0-9]$ ]]; then
        printf 'Укажите идентификатор запроса qNN\n' >&2
        return 2
    fi
    local -a files=(queries/"$id"_*.sql) extra=()
    if [[ ${#files[@]} != 1 || ! -f ${files[0]} ]]; then
        printf 'Запрос %s отсутствует или неоднозначен\n' "$id" >&2
        return 2
    fi
    mkdir -p .work
    local param_file assignment
    param_file=$(mktemp .work/query.XXXXXXXX)
    trap 'rm -f -- "$param_file"' EXIT
    # В Windows argv psql использует системную кодовую страницу. Файл остаётся в UTF-8.
    {
        query_parameter limit "${limit:-10}"
        query_parameter threshold "${threshold:-0.3}"
        query_parameter field_code "${field_code:-П-08}"
        query_parameter zone_code "${zone_code:-1А}"
        query_parameter as_of "${as_of:-2026-08-31}"
        query_parameter days "${days:-14}"
        query_parameter min_samples "${min_samples:-10}"
        query_parameter drop "${drop:-0.15}"
        while (( $# )); do
            if [[ $1 == -v && $# -ge 2 && $2 == *=* ]]; then
                assignment=$2
                query_parameter "${assignment%%=*}" "${assignment#*=}"
                shift 2
            else
                extra+=("$1")
                shift
            fi
        done
    } > "$param_file"
    client "${extra[@]}" -f "$param_file" -f "${files[0]}"
)


queries() {
    mkdir -p .work
    local file name
    for file in queries/q[0-9][0-9]_*.sql; do
        name=${file##*/}
        printf 'Запрос %s\n' "$name"
        query "${name:0:3}" > ".work/${name%.sql}.txt"
    done
}

one_op() {
    local id=$1
    shift
    if [[ ! $id =~ ^2[1-5]$ ]]; then
        printf 'Укажите идентификатор сценария от 21 до 25\n' >&2
        return 2
    fi
    local -a files=(ops/"$id"_*.sql)
    client "$@" -f "${files[0]}"
}

ops() {
    local id
    for id in 21 22 23 24 25; do
        one_op "$id"
    done
}

all() {
    schema
    load
    er
    tests
    queries
    ops
    printf 'PASS: схема, загрузка, ER, проверки, 11 запросов и 5 сценариев\n'
}

command=${1:-rebuild}
if (( $# > 0 )); then shift; fi
case "$command" in
    up)
        require_passwords
        if [[ $mode == docker ]]; then
            docker compose up -d --wait
        else
            db_client postgres -qAt -c 'SELECT version();'
        fi ;;
    reset) reset ;;
    rebuild) reset; all ;;
    all) all ;;
    schema) schema ;;
    load) require_passwords; load ;;
    test) require_passwords; tests ;;
    er) require_passwords; er ;;
    check-er) require_passwords; check_er ;;
    ops) require_passwords; ops ;;
    op) require_passwords; one_op "$@" ;;
    queries) require_passwords; queries ;;
    query) require_passwords; query "$@" ;;
    profile) require_passwords; client -f scripts/profile.sql ;;
    psql) require_passwords; client "$@" ;;
    dist) "$python" -X utf8 scripts/dist.py "$@" ;;
    *) printf 'Неизвестная команда %s\n' "$command" >&2; exit 2 ;;
esac
