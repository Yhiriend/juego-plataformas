#!/usr/bin/env bash
# Prueba del cooperativo con dos procesos de Godot (anfitrión + invitada) en esta PC.
# Uso: GODOT=/ruta/a/godot tests/run_coop_test.sh
set -u
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
cd "$ROOT/godot"
"$GODOT" --headless --path . -s "$ROOT/tests/coop_test.gd" -- host "$TMP/code.txt" > "$TMP/host.log" 2>&1 &
sleep 2
"$GODOT" --headless --path . -s "$ROOT/tests/coop_test.gd" -- client "$TMP/code.txt" > "$TMP/client.log" 2>&1
wait
grep -hE "PASS|FAIL|FIN|Net:" "$TMP/host.log" "$TMP/client.log"
! grep -q "FAIL" "$TMP/host.log" "$TMP/client.log"
