#!/usr/bin/env bash
# lib.sh — helpers compartidos para las suites E2E (bash + psql, port desde PowerShell + MySQL)
# NO usar shebangs: Termux no tiene /usr/bin/env. Ejecutar siempre: bash tests/e2e/test-<nombre>.sh

# grep -P exige locale unibyte o UTF-8: en Windows/Git Bash LANG/LC_ALL vienen
# vacíos y grep -P falla con "supports only unibyte and UTF-8 locales", lo que
# rompía la extracción del CSRF y el login de TODAS las suites (R1).
export LC_ALL="${LC_ALL:-C.UTF-8}"
export LANG="${LANG:-C.UTF-8}"

E2E_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
E2E_ROOT="$(cd "$E2E_LIB_DIR/../.." && pwd)"
E2E_BASE="${E2E_BASE:-http://127.0.0.1:8000}"
E2E_TMP="${E2E_TMP:-$HOME/.tmp}"
E2E_SUITE="${E2E_SUITE:-e2e}"
E2E_PUB="$E2E_ROOT/storage/app/public"
PGPASSWORD_FILE="${PGPASSWORD_FILE:-$HOME/.portalpg2026_password}"
DB_HOST="${DB_HOST:-127.0.0.1}"
DB_USER="${DB_USER:-portalpg}"
DB_NAME="${DB_NAME:-portalpg2026}"

mkdir -p "$E2E_TMP"
BODY_FILE="$E2E_TMP/e2e-body-${E2E_SUITE}.html"
COOKIE_JAR=""

# La BD de producción es LATIN9 y psql debe hablar UTF8 con ella (si no,
# con locale C hereda SQL_ASCII y los acentos se guardan rotos o fallan).
# PGOPTIONS se envía al servidor con sintaxis -c nombre=valor.
# timezone=America/Caracas: el servidor está en GMT y la app (config/app.php)
# compara/escribe published_at con hora de Caracas; un now() de psql en UTC
# hacía que las filas insertadas por las suites parecieran "programadas a
# futuro" y las consultas live() devolvieran 404 (test-wysiwyg).
export PGOPTIONS="${PGOPTIONS:+$PGOPTIONS }-c client_encoding=UTF8 -c timezone=America/Caracas"

sql() {
  PGPASSWORD="$(cat "$PGPASSWORD_FILE")" psql -h "$DB_HOST" -U "$DB_USER" -d "$DB_NAME" -At -c "$1" 2>&1 | tr -d '\r'
}
sqlt() {
  PGPASSWORD="$(cat "$PGPASSWORD_FILE")" psql -h "$DB_HOST" -U "$DB_USER" -d "$DB_NAME" -At -F $'\t' -c "$1" 2>&1 | tr -d '\r'
}

# --- Transporte UTF-8 hacia procesos NATIVOS de Windows ---------------------
# Windows crea los procesos nativos (curl.exe, psql.exe) con los argumentos
# convertidos al codepage ANSI (cp1252): "¿Cómo" llega como bf43f3 y
# Latin9::sanitize reduce esos bytes inválidos a "Cmo" (o psql falla con
# 22021). Los programas del propio MSYS (bash, grep, sed) sí conservan UTF-8.
# Dos helpers ASCII-only para cruzar esa frontera:

# utf8_field NAME VALUE — argumentos --data-urlencode con el valor leído desde
# un fichero temporal (curl lee el archivo en binario; el valor no pasa por
# argv). Imprime: --data-urlencode NAME@FILE (dos palabras, sin espacios).
utf8_field() {
  local name="$1" value="$2" file
  file="$E2E_TMP/e2e-field-${E2E_SUITE}-$$-${RANDOM}"
  printf '%s' "$value" > "$file"
  printf -- '--data-urlencode %s@%s' "$name" "$file"
}

# sqlv TEXT — literal SQL ASCII seguro para comparar un texto UTF-8:
#   WHERE question=$(sqlv "$Q1")  →  convert_from(decode('c2bf…','hex'),'UTF8')
sqlv() {
  local hex
  hex=$(printf '%s' "$1" | od -An -tx1 -v | tr -d ' \n')
  printf "convert_from(decode('%s','hex'),'UTF8')" "$hex"
}

# curl nativo de Windows (mingw64/system32) no entiende rutas MSYS (/c/…):
# 1) Git Bash traduce automáticamente args con "/" (p. ej.
#    --data-urlencode 'nav…=/documentos/x' → 'C:/Program Files/Git/…'),
#    rompiendo la validación; 2) los args file=@/c/… no se traducen y curl
#    falla con "error 26". El wrapper desactiva la conversión (EXCL) para ESTA
#    invocación y traduce él mismo las rutas que sí son de ficheros (-o y @…).
# Sin cygpath (Termux/WSL) se delega tal cual.
curl() {
  if ! command -v cygpath >/dev/null 2>&1; then
    command curl "$@"
    return
  fi
  local out=() a prev='' pre rest path suffix
  for a in "$@"; do
    case "$prev" in
      -o|--output|-b|-c|--cookie|--cookie-jar)
        case "$a" in /*) a=$(cygpath -m "$a") ;; esac ;;
    esac
    if [[ "$a" == *@/* ]]; then
      pre="${a%%@*}"
      rest="${a#*@}"
      path="${rest%%;*}"
      suffix=''
      case "$rest" in *';'*) suffix=";${rest#*;}" ;; esac
      case "$path" in /*) path=$(cygpath -m "$path") ;; esac
      a="${pre}@${path}${suffix}"
    fi
    out+=("$a")
    prev="$a"
  done
  MSYS2_ARG_CONV_EXCL='*' command curl "${out[@]}"
}

OK=0
FAILN=0
ok()  { echo "  [OK] $1"; OK=$((OK+1)); }
bad() { echo "  [FAIL] $1"; FAILN=$((FAILN+1)); }
check() { # $1 = condicion (eval), $2 = mensaje OK, $3 = mensaje FAIL
  if eval "$1" >/dev/null 2>&1; then ok "$2"; else bad "$3"; fi
}
summary() { # $1 = etiqueta final
  echo ''
  if [ "$FAILN" -eq 0 ]; then
    echo "=== $1: TODAS LAS PRUEBAS EN VERDE ==="
    return 0
  else
    echo "=== $1: $FAILN FALLAS ==="
    return 1
  fi
}
re_escape() { printf '%s' "$1" | sed -e 's/[][\.^$*+?(){}|\\]/\\&/g'; }

get_token() { # $1 = archivo html
  grep -oP 'name="_token"\s+value="\K[^"]+' "$1" | head -1
}
require_token() {
  local t; t=$(get_token "$1")
  if [ -z "$t" ]; then echo 'CSRF token no encontrado' >&2; exit 1; fi
  printf '%s' "$t"
}

# http URL [args-curl...]
# - Sigue redirects (-L), usa COOKIE_JAR si esta definida.
# - Sin -f: captura cuerpo de 4xx/5xx.
# - Setea HTTP_STATUS, HTTP_FINAL (url final) y HTTP_BODY (archivo del cuerpo).
# - Para POST usar --data/--data-urlencode (implicitamente POST); para DELETE -X DELETE.
http() {
  local url="$1"; shift
  local args=(-s -o "$BODY_FILE" -w $'%{http_code}\t%{url_effective}' -L --max-time 60)
  if [ -n "$COOKIE_JAR" ]; then args+=(-b "$COOKIE_JAR" -c "$COOKIE_JAR"); fi
  local out
  out=$(curl "${args[@]}" "$@" "$url") || out=$'000\t'"$url"
  HTTP_STATUS="${out%%$'\t'*}"
  HTTP_FINAL="${out#*$'\t'}"
  HTTP_BODY="$BODY_FILE"
}

# login EMAIL [sufijo-jar] — GET login, extrae token, POST credenciales; setea COOKIE_JAR
login() {
  local email="$1" suffix="${2:-}"
  local jar="$E2E_TMP/e2e-${E2E_SUITE}-$(printf '%s' "$email" | tr -c 'A-Za-z0-9' '_')${suffix}.jar"
  rm -f "$jar"
  COOKIE_JAR="$jar"
  http "$E2E_BASE/admin/login"
  local t; t=$(require_token "$HTTP_BODY")
  http "$E2E_BASE/admin/login" \
    --data-urlencode "email=$email" \
    --data-urlencode "password=password" \
    --data-urlencode "_token=$t"
}

# --- Snapshot de settings (multi-linea seguro) via tabla auxiliar ---
social_snapshot_save() {
  sql "DROP TABLE IF EXISTS _e2e_social_snapshot;
CREATE TABLE _e2e_social_snapshot AS SELECT \"key\", \"value\" FROM settings WHERE \"key\" LIKE 'social_%';" >/dev/null
}
social_snapshot_restore() {
  sql "DELETE FROM settings s WHERE s.\"key\" LIKE 'social_%' AND NOT EXISTS (SELECT 1 FROM _e2e_social_snapshot t WHERE t.\"key\" = s.\"key\");
UPDATE settings s SET \"value\" = t.\"value\" FROM _e2e_social_snapshot t WHERE s.\"key\" = t.\"key\";" >/dev/null
}
social_snapshot_mismatches() { # filas que NO coinciden con el snapshot
  sql "SELECT (SELECT COUNT(*) FROM _e2e_social_snapshot) - (SELECT COUNT(*) FROM settings s JOIN _e2e_social_snapshot t ON s.\"key\" = t.\"key\" WHERE s.\"value\" IS NOT DISTINCT FROM t.\"value\");"
}
social_snapshot_drop() { sql "DROP TABLE IF EXISTS _e2e_social_snapshot;" >/dev/null; }

contact_snapshot_save() {
  sql "DROP TABLE IF EXISTS _e2e_contact_snapshot;
CREATE TABLE _e2e_contact_snapshot AS SELECT \"key\", \"value\" FROM settings WHERE \"key\" LIKE 'contact_%';" >/dev/null
}
contact_snapshot_restore() {
  sql "DELETE FROM settings s WHERE s.\"key\" LIKE 'contact_%' AND NOT EXISTS (SELECT 1 FROM _e2e_contact_snapshot t WHERE t.\"key\" = s.\"key\");
UPDATE settings s SET \"value\" = t.\"value\" FROM _e2e_contact_snapshot t WHERE s.\"key\" = t.\"key\";" >/dev/null
}
contact_snapshot_mismatches() {
  sql "SELECT (SELECT COUNT(*) FROM _e2e_contact_snapshot) - (SELECT COUNT(*) FROM settings s JOIN _e2e_contact_snapshot t ON s.\"key\" = t.\"key\" WHERE s.\"value\" IS NOT DISTINCT FROM t.\"value\");"
}
contact_snapshot_count() { sql "SELECT COUNT(*) FROM _e2e_contact_snapshot;"; }
contact_snapshot_get() { # $1 = key
  sql "SELECT \"value\" FROM _e2e_contact_snapshot WHERE \"key\" = '$1';"
}
contact_snapshot_drop() { sql "DROP TABLE IF EXISTS _e2e_contact_snapshot;" >/dev/null; }
