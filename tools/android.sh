#!/usr/bin/env bash
# Exporta el APK de depuración firmado con la keystore del repo (android/debug.keystore)
# y lo instala en el teléfono conectado por adb. Así todas las PCs firman igual y el
# teléfono acepta la actualización sin desinstalar.
#
# Uso:  GODOT=/ruta/a/godot tools/android.sh            (exporta e instala)
#       GODOT=/ruta/a/godot tools/android.sh --solo-apk (solo exporta)
set -euo pipefail
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APK="build/aprendiz-relojero-debug.apk"

export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$ROOT/android/debug.keystore"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey"
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android"

cd "$ROOT/godot"
mkdir -p build
"$GODOT" --headless --path . --export-debug "Android" "$APK"
[ -f "$APK" ] || { echo "No se generó el APK"; exit 1; }
echo "APK: godot/$APK"
[ "${1:-}" = "--solo-apk" ] && exit 0

# --no-incremental: en el POCO la instalación incremental falla.
# Con depuración inalámbrica la conexión a veces se cae: espera y reintenta.
ok=0
for i in 1 2 3; do
  adb wait-for-device
  if adb install -r --no-incremental "$APK"; then ok=1; break; fi
  echo "Reintentando la instalación ($i)…"; sleep 3
done
[ "$ok" = 1 ] || { echo "No se pudo instalar"; exit 1; }
adb shell am force-stop com.yirien.aprendizrelojero
adb shell monkey -p com.yirien.aprendizrelojero -c android.intent.category.LAUNCHER 1 >/dev/null
echo "Instalado y abierto en el teléfono."
