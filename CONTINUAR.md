# Continuar el proyecto desde otra PC

**La Aprendiz del Relojero**: plataformas 2.5D para Android hecho en Godot 4.
Última actualización: 2026-12-05.

## 1. Estado actual

| Fase | Estado |
|---|---|
| Diseño | ✅ `docs/01-analisis-y-sugerencias.md` y `docs/02-gdd.md` (GDD v0.3) |
| **Fase 0**: movimiento y Dos Épocas | ✅ Probado en el teléfono (POCO X7 Pro). Los controles se sienten bien. |
| **Fase 1**: Ecos, rebobinado y stage de sombra | ✅ Implementado y probado en el teléfono |
| **Fase 2**: cooperativo entre 2 teléfonos (Wi-Fi local) | ⏭️ Siguiente |
| Fase 3: vertical slice del Mundo 1 con arte final | Pendiente |

### Decisiones tomadas (no volver a discutirlas)
- **Mecánicas:** Dos Épocas + Ecos + rebobinado.
- **Multijugador:** cooperativo entre 2 teléfonos.
- **Historia:** "La Aprendiz del Relojero".
- **Tono:** punto medio, con stages oscuros intercalados.
- **Plataforma:** Godot y, para el MVP, solo Android.
- **Stage de sombra:** la luz es un **halo** alrededor de Lía (opción C). Mantener el botón agranda el halo, que es el Pasado; un toque corto lanza un destello que aturde a las sombras.
  - Se **descartó** la linterna dirigida con stick doble (twin-stick): era demasiado sensible en pantalla táctil.
  - Se quitó la ayuda de puntería.
  - La velocidad de Lía en top-down es 3.0.
- **Joystick lateral:** su posición de reposo se separó del borde a pedido. Ahora está en `r*3.0` en `touch_controls.gd`.

### Pendiente de recibir del usuario (tras probar la última versión)
- ¿El tamaño máximo del halo y el gasto de energía se sienten bien?
- ¿Distingue con facilidad el toque corto (destello) de mantener el botón (halo)?
- En el stage de Ecos, el cambio de época ocurre al **soltar** el botón (para distinguir toque de mantener). ¿Se nota el retraso?
- ¿El gesto de rebobinar (deslizar a la izquierda en la mitad derecha de la pantalla) es cómodo?

## 2. Preparar la PC nueva

### Mac
```bash
brew install --cask godot          # Godot 4.7.2 (usar la misma versión del proyecto)
```
Necesitas además:
- **JDK 17**, por ejemplo Temurin 17.
- **Android SDK**: con Android Studio basta, o solo las command-line tools. Requiere platform-tools, build-tools y una plataforma reciente.

### Windows o Linux
Descarga Godot 4.7.2 desde https://godotengine.org/download/archive/ e instala JDK 17 y el Android SDK.

### Plantillas de exportación (necesarias para el APK)
- **Desde el editor:** menú *Editor → Manage Export Templates → Download and Install*.
- **Manual en Mac:**
  ```bash
  curl -L -o templates.tpz https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz
  unzip templates.tpz
  mkdir -p "$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable"
  cp -R templates/* "$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable/"
  ```
  En Windows la carpeta es `%APPDATA%\Godot\export_templates\4.7.2.stable\`.

### Rutas de Android en Godot
En *Editor → Editor Settings → Export → Android*:
- `Java SDK Path`: la carpeta del JDK 17.
- `Android SDK Path`: por ejemplo `~/Library/Android/sdk` en Mac o `%LOCALAPPDATA%\Android\Sdk` en Windows.
- La debug keystore la genera Godot automáticamente.

## 3. Abrir, jugar e instalar en el teléfono
```bash
git clone git@github.com:Yhiriend/juego-plataformas.git
cd juego-plataformas/godot
godot -e .                                   # abre el editor (F5 = jugar)
```
Con el editor abierto, pulsa F5 para jugar.

Para instalar en el POCO por **depuración inalámbrica**:
1. El teléfono ya estaba vinculado con la Mac original. En una PC nueva hay que vincularlo una vez:
   - en el teléfono, ve a *Depuración inalámbrica → Vincular dispositivo con código*;
   - en la PC:
     ```bash
     adb pair IP:PUERTO_DE_VINCULACION CODIGO
     ```
2. Exporta e instala:
   ```bash
   adb devices                                   # debe aparecer el teléfono
   godot --headless --path . --export-debug "Android" build/aprendiz-relojero-debug.apk
   adb install -r build/aprendiz-relojero-debug.apk
   ```

Ten en cuenta:
- **Aviso de MIUI:** puede mostrar uno al instalar; hay que aceptarlo en el teléfono.
- **Toques simulados:** MIUI bloquea `adb shell input` (los toques simulados). Para revisar lo visual se renderizan capturas en la PC con un script `-s` (ver la sección 5).

## 4. Mapa del código
Ver `godot/README.md`. Lo principal:
- **Niveles:** archivos de texto en `godot/levels/`, con la leyenda dentro de cada archivo. Las directivas (`@ecos`, `@modo topdown`, `@siguiente`, `@titulo`) configuran el stage.
- **Menú:** los niveles que aparecen están en `LEVELS` dentro de `godot/scripts/core/game.gd`.
- **Stage lateral:** `scripts/stage/stage.gd` y `scripts/stage/level_builder.gd`.
- **Stage top-down:** `scripts/stage/topdown_stage.gd`.
- **Jugador:**
  - lateral: `scripts/player/player.gd` (épocas, ecos e historial de rebobinado);
  - top-down: `scripts/player/topdown_player.gd` (halo).
- **Ajustes de "feel":** son las constantes al principio de cada script, como `RUN_SPEED`, `JUMP_HEIGHT`, `HALO_MAX` o `DRAIN_*`.

## 5. Cómo se probó (para repetir)
- **Errores de script:**
  ```bash
  godot --headless --path godot --quit-after 60
  ```
- **Pruebas de mecánicas:** un script `extends SceneTree` que instancia el stage, simula acciones con `Input.action_press(...)` y espera varios `physics_frame`. Se ejecuta con:
  ```bash
  godot --headless --path godot -s ruta/al/test.gd
  ```
- **Capturas:** el mismo tipo de script, **sin** `--headless`, guardando `root.get_texture().get_image().save_png(...)`. En modo headless no hay imagen y el script se cuelga.

## 6. Siguiente paso: Fase 2 (cooperativo entre 2 teléfonos)
Plan según el GDD, sección 5:
1. **Lobby:** el anfitrión crea la partida con `ENetMultiplayerPeer` y el invitado se une.
   - El invitado la descubre por broadcast UDP en la red local, más un código de sala de 4 dígitos.
2. **Roles:** el jugador 1 es Lía del Presente y el jugador 2 es Lía del Pasado. Cada uno queda fijo en su época.
   - Cada teléfono renderiza su época y muestra la del otro como "fantasma".
3. **Sincronización:**
   - `MultiplayerSynchronizer` para la posición de los jugadores;
   - RPCs fiables para los eventos: botones, puertas y causalidad.
   - El anfitrión es autoritativo.
4. **Stage de prueba de coop:** puntos donde los dos jugadores deben sincronizarse.

Requisito: los dos teléfonos en la misma red Wi-Fi.
