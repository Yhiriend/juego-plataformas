#!/usr/bin/env bash
# Prueba de los stages coop F (Dos mareas) y G (Prensas a cuatro manos) con dos procesos de Godot.
# Uso: GODOT=/ruta/a/godot tests/run_coop_fg_test.sh [mareas|prensas]
set -u
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/godot"
ok=0
for which in ${1:-mareas prensas}; do
	TMP="$(mktemp -d)"
	"$GODOT" --headless --path . -s "$ROOT/tests/coop_fg_test.gd" -- host "$TMP" "$which" > "$TMP/host.log" 2>&1 &
	sleep 2
	"$GODOT" --headless --path . -s "$ROOT/tests/coop_fg_test.gd" -- client "$TMP" "$which" > "$TMP/client.log" 2>&1
	wait
	echo "== $which"
	grep -hE "PASS|FAIL|FIN|SCRIPT ERROR" "$TMP/host.log" "$TMP/client.log"
	grep -q "FAIL\|SCRIPT ERROR" "$TMP/host.log" "$TMP/client.log" && ok=1
done
exit $ok
