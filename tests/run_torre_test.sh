#!/usr/bin/env bash
# Prueba del stage coop de la torre (escalada cooperativa con ascensores) con dos procesos de Godot.
# Uso: GODOT=/ruta/a/godot tests/run_causa_test.sh
set -u
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
cd "$ROOT/godot"
"$GODOT" --headless --path . -s "$ROOT/tests/coop_torre_test.gd" -- host "$TMP" > "$TMP/host.log" 2>&1 &
sleep 2
"$GODOT" --headless --path . -s "$ROOT/tests/coop_torre_test.gd" -- client "$TMP" > "$TMP/client.log" 2>&1
wait
grep -hE "PASS|FAIL|FIN" "$TMP/host.log" "$TMP/client.log"
! grep -q "FAIL" "$TMP/host.log" "$TMP/client.log"
