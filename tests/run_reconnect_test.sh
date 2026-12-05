#!/usr/bin/env bash
# Prueba de reconexión del cooperativo (4 procesos de Godot en esta PC).
# Uso: GODOT=/ruta/a/godot tests/run_reconnect_test.sh
set -u
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
cd "$ROOT/godot"
run() { "$GODOT" --headless --path . -s "$ROOT/tests/reconnect_test.gd" -- "$1" "$TMP" > "$TMP/$1.log" 2>&1; }
run host & HOST=$!
sleep 2
run client1 &
for i in $(seq 1 600); do [ -f "$TMP/kill1" ] && break; sleep 0.1; done
sleep 2   # client1 se termina de golpe al ver la marca
run client2 &
for i in $(seq 1 600); do [ -f "$TMP/start3" ] && break; sleep 0.1; done
run client3 &
wait $HOST
wait
grep -hE "PASS|FAIL|FIN|ventana|Net:" "$TMP"/host.log "$TMP"/client1.log "$TMP"/client2.log "$TMP"/client3.log
! grep -q "FAIL" "$TMP"/*.log
