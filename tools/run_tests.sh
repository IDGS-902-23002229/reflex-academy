#!/usr/bin/env bash
# Pruebas automáticas de Reflex Academy (Godot 4.7.2 en modo headless).
# Uso:  bash tools/run_tests.sh        (o  GODOT=/ruta/a/godot.exe bash tools/run_tests.sh)
# Copia el proyecto a una carpeta temporal con otro nombre de usuario de Godot,
# así las pruebas NUNCA tocan tu partida guardada (%APPDATA%\Godot\app_userdata\Reflex Academy).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$USERPROFILE/Desktop/Godot_v4.7.2-stable_win64.exe}"
TMP="${TMPDIR:-/tmp}/reflex_tests"
SCENES="menu main rooms/room_precision rooms/room_tracking rooms/room_reflejos rooms/omega_run"

if [ ! -f "$GODOT" ]; then echo "No encuentro Godot en: $GODOT (usa GODOT=...)"; exit 2; fi
mkdir -p "$TMP"
# Se conserva .godot/ entre corridas para no reimportar todo cada vez
find "$TMP" -mindepth 1 -maxdepth 1 ! -name .godot -exec rm -rf {} +
cd "$ROOT"
git ls-files -co --exclude-standard -z | tar --null --ignore-failed-read -cf - -T - 2>/dev/null | tar -xf - -C "$TMP"
printf '[application]\n\nconfig/name="Reflex Academy Tests"\n' > "$TMP/override.cfg"
LOG="$TMP/_logs"; mkdir -p "$LOG"

"$GODOT" --headless --path "$TMP" --import > "$LOG/import.log" 2>&1

fail=0
"$GODOT" --headless --path "$TMP" res://tests/test_runner.tscn > "$LOG/tests.log" 2>&1
grep -E "^(PASS|FAIL)|^RESULTADO" "$LOG/tests.log"
if grep -qE "SCRIPT ERROR|Parse Error" "$LOG/tests.log"; then
	echo "--- errores de script en las pruebas:"; grep -A2 -E "SCRIPT ERROR|Parse Error" "$LOG/tests.log" | head -40; fail=1
fi
if ! grep -qE "^RESULTADO: [0-9]+ ok, 0 fallos" "$LOG/tests.log"; then fail=1; fi

for sc in $SCENES; do
	[ -f "$TMP/scenes/$sc.tscn" ] || continue
	out="$LOG/scene_$(echo "$sc" | tr '/' '_').log"
	"$GODOT" --headless --path "$TMP" "res://scenes/$sc.tscn" --quit-after 400 > "$out" 2>&1
	if grep -qE "SCRIPT ERROR|Parse Error" "$out"; then
		echo "ESCENA $sc: ERROR"; grep -A2 -E "SCRIPT ERROR|Parse Error" "$out" | head -20; fail=1
	else
		echo "ESCENA $sc: ok"
	fi
done

if [ $fail -eq 0 ]; then echo "TODO EN VERDE"; else echo "HAY FALLOS (logs en $LOG)"; fi
exit $fail
