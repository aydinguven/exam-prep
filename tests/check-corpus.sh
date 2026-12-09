#!/usr/bin/env bash
# Runs every tasks/*/check.sh of an assembled course lab twice against stand-in commands (no
# cluster needed): once the plain way and once with details on. Asking for details must never
# change a check's result.
#
#   tests/check-corpus.sh <lab dir> <result tag> <mode: ok|fail|mix> [details-out-file] [shard k/n]
#
# <lab dir> is a folder written by assembleLab (scripts/courses.mjs); <result tag> is the
# course's tag for detail lines, e.g. XYZ1D.
#
# With a shard, only every n-th task starting at k runs (k counts from 0), so callers can run
# shards side by side.
#
# Prints "OK <tasks> <checks> <failed checks>" or the first problems found, and exits non-zero.
set -u
LAB="$(cd "$1" && pwd)"
TAG="$2"
MODE="$3"
DETAILS_OUT="${4:-/dev/null}"
SHARD="${5:-0/1}"
SHARD_K="${SHARD%/*}" SHARD_N="${SHARD#*/}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK/bin"
# Stand-ins answer the same way for the same arguments, so both runs see the same world.
cat >"$WORK/bin/_stub" <<'EOF'
#!/usr/bin/env bash
case "${STUB_MODE:-ok}" in
  ok) echo True; exit 0 ;;
  fail) echo "stand-in: refused" >&2; exit 1 ;;
  *)
    n="$(printf '%s' "$(basename "$0") $*" | cksum | cut -d' ' -f1)"
    case $((n % 4)) in
      0) echo True; exit 0 ;;
      1) echo False; exit 0 ;;
      2) printf 'first line\nsecond line\n'; exit 0 ;;
      *) echo "Error from server (NotFound): stand-in" >&2; exit 1 ;;
    esac
    ;;
esac
EOF
chmod +x "$WORK/bin/_stub"
# Every command some course's checks call.
for c in kubectl ssh curl wget helm crictl etcdctl etcdutl podman docker jq sudo systemctl journalctl openssl nslookup dig ip ss; do
  cp "$WORK/bin/_stub" "$WORK/bin/$c"
done
printf '#!/usr/bin/env bash\nexit 0\n' >"$WORK/bin/sleep"
chmod +x "$WORK/bin/sleep"

export LAB_DIR="$LAB" STUB_MODE="$MODE" PATH="$WORK/bin:$PATH"
: >"$DETAILS_OUT"
tasks=0 checks=0 failed=0 problems=0 n=-1

for dir in "$LAB"/tasks/*/; do
  id="$(basename "$dir")"
  [ -f "$dir/check.sh" ] || continue
  n=$((n + 1))
  [ $((n % SHARD_N)) -eq "$SHARD_K" ] || continue
  tasks=$((tasks + 1))

  : >"$WORK/plain"
  (unset TRAINER_DETAILS_FILE; TRAINER_BITS_FILE="$WORK/plain" bash "$dir/check.sh") >/dev/null 2>&1 </dev/null

  : >"$WORK/detailed"
  : >"$WORK/lines"
  (TRAINER_BITS_FILE="$WORK/detailed" TRAINER_DETAILS_FILE="$WORK/lines" bash "$dir/check.sh") >/dev/null 2>&1 </dev/null

  plain="$(cat "$WORK/plain")"
  detailed="$(cat "$WORK/detailed")"
  if [ "$plain" != "$detailed" ]; then
    echo "RESULT CHANGED $id: plain=$plain detailed=$detailed"
    problems=$((problems + 1))
  fi
  zeros="$(printf '%s' "$detailed" | tr -cd 0 | wc -c | tr -d ' ')"
  lines="$(wc -l <"$WORK/lines" | tr -d ' ')"
  if [ "$zeros" != "$lines" ]; then
    echo "DETAIL COUNT $id: $zeros failed checks, $lines detail lines"
    problems=$((problems + 1))
  fi
  bad="$(grep -cvE '^[0-9]+ [0-9]+ [01] [A-Za-z0-9+/=-]+ [A-Za-z0-9+/=-]+ [A-Za-z0-9+/=-]+$' "$WORK/lines")"
  if [ "$bad" != "0" ]; then
    echo "MALFORMED $id: $bad detail line(s)"
    problems=$((problems + 1))
  fi
  # Each line's index must point at a 0 in the result.
  while read -r idx _; do
    [ "${detailed:$idx:1}" = "0" ] || { echo "BAD INDEX $id: $idx in $detailed"; problems=$((problems + 1)); }
  done <"$WORK/lines"
  sed "s/^/$TAG $id /" "$WORK/lines" >>"$DETAILS_OUT"
  checks=$((checks + ${#detailed}))
  failed=$((failed + zeros))
done

[ "$problems" -eq 0 ] || exit 1
echo "OK $tasks $checks $failed"
