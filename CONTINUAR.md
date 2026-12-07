# Continuar el proyecto desde otra PC

**La Aprendiz del Relojero**: plataformas 2.5D para Android hecho en Godot 4.
Última actualización: 2026-12-06.

## 1. Estado actual

| Fase | Estado |
|---|---|
| Diseño | ✅ `docs/01-analisis-y-sugerencias.md` y `docs/02-gdd.md` (GDD v0.3) |
| **Fase 0**: movimiento y Dos Épocas | ✅ Probado en el teléfono (POCO X7 Pro). Los controles se sienten bien. |
| **Fase 1**: Ecos, rebobinado y stage de sombra | ✅ Implementado y probado en el teléfono |
| **Fase 2**: cooperativo entre 2 teléfonos (Wi-Fi local) | ✅ Probado y aprobado entre la PC y el POCO, incluida la reconexión |
| **Fase 3**: vertical slice del Mundo 1 | 🚧 Niveles del Mundo 1 hechos con cubos (pendiente de probar en el teléfono). El arte se decide después. |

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

### Cooperativo (Fase 2): cómo quedó
- **Menú → 4 · Cooperativo.** Quien pulsa *Crear partida* es el jugador 1 (Lía del **Presente**) y ve un código de 4 dígitos. Quien pulsa *Unirse* (Lía del **Pasado**) lo escribe en el teclado numérico.
  - Al conectar, el anfitrión **elige el stage**; la lista está en `Game.COOP_LEVELS`.
  - Al completar un stage, saltar lleva al siguiente (`@coop_siguiente`) o lo repite si no hay siguiente.
- **Stages coop:**
  - `w0_coop`: puertas con relevo.
  - `w0_coop_sombra`: stage de sombra cooperativo. Ver la sección siguiente.
  - `w0_coop_causa`: causalidad. Ver la sección "Causalidad".
  - `w0_coop_ecos`: ecos para dos. Un eco sostiene el único botón de la puerta. En el muro alto, el eco de la Lía del Pasado sobre su pedestal es el escalón de las dos; la del Presente no puede cruzarlo sola ni con su propio eco, y eso está comprobado por simulación.
- **Sombra cooperativa** (`w0_coop_sombra`, vista cenital):
  - **La Lía del Presente lleva el farol.** Juega como en solo, con el halo, el destello y las sombras. Simula las sombras y envía sus posiciones a la guía.
  - **La Lía del Pasado es la guía.**
    - Ve la cueva iluminada, porque en su época estaba habitada.
    - Ve las sombras tenues (no le hacen daño) y la **luz** del farol de su compañera, pero no a ella.
    - El botón manda señales, que en la oscuridad del Presente se ven como un destello de luz.
  - **`%` suelo falso:** en el Presente se hundió, parece suelo normal y quien lleva el farol se cae. En el Pasado está entero, así que la guía lo ve agrietado y camina por él.
  - **`l` farol apagado:** solo lo enciende la guía al acercarse. Encendido en el Pasado también alumbra en el Presente: recarga, sirve de checkpoint y ahuyenta sombras.
  - Al reaparecer junto a un farol se busca una celda segura cercana (no un muro, el vacío ni suelo falso).
  - La meta exige a las dos. También funciona la reconexión, que recupera los faroles encendidos y los engranajes.
- **Causalidad** (`w0_coop_causa`, vista lateral; orden A → B → C → D por `@coop_siguiente`):
  - Lo que hace la Lía del Pasado deja huella en el Presente. Al revés no, porque sería una paradoja.
  - **`s` semilla:** la Lía del Pasado la pisa y la planta. En el Pasado se ve un brote; en el Presente crecen el tronco y las copas `a` más cercanas, que son plataformas solo del Presente. La Lía del Pasado las ve como fantasma.
  - **`b` caja:** existe en las dos épocas (capa compartida) y sirve de escalón a las dos.
    - Solo la empuja la Lía del Pasado: su teléfono la simula y envía la posición a 15 Hz. En el Presente aparece donde la dejaron, vieja y con musgo, y no se mueve.
    - Pisa botones de cualquier época, así que puede sostener un botón del Presente que la Lía del Pasado no ve.
    - Si cae a un foso, vuelve a su sitio.
  - El stage tiene 3 partes:
    1. Plantar la semilla: la del Presente sube por el árbol al muro alto. La del Pasado tiene su propia escalera, y otra para volver si cruza sin plantar.
    2. Empujar la caja hasta un muro de 4 bloques, que solo se sube desde la caja (comprobado por simulación).
    3. La del Presente señala dónde está su botón `5` y la del Pasado deja la otra caja encima: la puerta W queda abierta para siempre.
  - Al reconectar se recuperan las semillas plantadas y la posición de las cajas.
- **Botones por época:** `1 2 3` son del Pasado y `4 5 6` del Presente, y abren las puertas `Q W E`.
  - Un botón solo existe en su época: la otra Lía no lo ve ni lo puede pisar, ni ella ni su eco. Un eco pisa los botones de la época en la que se grabó.
  - `q w e` siguen siendo botones compartidos, que se usan en los stages en solo.
  - En solo, al cambiar de época se recalcula qué botones estás pisando.
- **Ecos en coop** (en los stages con `@ecos`):
  - Mantener ⌛ graba un eco y tocarlo manda una señal.
  - El eco se envía al otro teléfono: pisa botones para las dos y sirve de plataforma a la compañera.
  - Cada eco tiene el color de la época de quien lo grabó.
  - Al reconectar, también se recuperan los ecos.
- **Código de sala:** el último octeto de la IP del anfitrión (3 dígitos) más 1 dígito al azar.
  - El invitado busca primero el anuncio por broadcast UDP (puerto 7778) durante 1,5 s.
  - Si no llega (algunos Android filtran el broadcast), deduce la IP a partir del código. Esto requiere una red /24, que es lo normal en casa.
  - Un código equivocado se rechaza.
- **Red:** ENet en el puerto 7777. Todas las RPC pasan por el autoload `Net` (`scripts/core/net.gd`).
  - **Cada teléfono simula a su propia Lía**, por la respuesta táctil, y envía su posición a 30 Hz.
  - El anfitrión decide el inicio, el reinicio y la meta, que termina cuando las dos están dentro.
  - Los botones de presión se combinan: un botón pisado en cualquiera de los teléfonos abre la puerta en los dos.
  - Los engranajes son compartidos.
- **En pantalla:**
  - **Las Lías no se ven entre sí.** Solo se ven las **señales** (tocar ⌛: un anillo en los dos teléfonos y una vibración en el otro) y los **ecos** de la otra.
  - Si una señal llega desde fuera de cámara, aparece durante 2,5 s una flecha en el borde que apunta a donde se envió.
  - Internamente se sigue la posición de la compañera para no cerrar puertas encima de ella y para la reconexión. Para depurar, `RemotePlayer.show_body = true` la vuelve a dibujar como fantasma.
  - El rebobinado sigue funcionando, cada una en su propia línea de tiempo.
- **Todavía no:**
  - la "ventana" de la otra época alrededor del personaje: por ahora se ven sus bloques como fantasma, igual que en solo;
- **Desconexiones (la sala sigue abierta en el anfitrión):**
  - **Anfitrión:** si la invitada se corta o sale, ve "La Lía del Pasado se desconectó (o salió de la partida). Esperando a que vuelva a conectarse…" junto con el código de sala. Su partida queda en pausa y puede salir al menú, lo que cierra la sala. La sala se vuelve a anunciar por broadcast.
  - **Invitada:**
    - Si se corta, ve "Se perdió la conexión con la sala" con los botones *Volver a la partida* y *Salir al menú*.
    - Al volver, sigue en el mismo stage, donde estaba.
    - Si fue al menú o cerró la app, el lobby le ofrece **"Volver a la sala XXXX"** durante 2 horas. La sala queda guardada en `user://ultima_sala.cfg`.
    - Al volver desde el lobby, el anfitrión le manda el stage, su última posición, los engranajes recogidos, el tiempo y los botones pisados.
  - **Salir a propósito:** se envía un "adiós" antes de cortar, para distinguirlo de un corte.
    - Si sale la invitada, olvida la sala.
    - Si sale el anfitrión, la invitada ve "La Lía del Presente cerró la sala".
  - **Detección de cortes:** ENet tarda unos 3-6 s en detectarlos (`set_timeout(32, 3000, 6000)`).
  - Si se corta el **anfitrión**, la sala desaparece con él. La invitada puede reintentar, pero solo vuelve si la app del anfitrión sigue abierta.

### Mundo 1 · Bosque del Brote (Fase 3, con cubos)
- **Decisión:** primero los niveles con los cubos actuales; el arte se decide después.
- **Menú:** *Mundo 1* (con candados, engranajes y mejor tiempo), *Cooperativo* y *Prototipos* (los stages de las fases 0-2).
  - El progreso se guarda en `user://progreso.cfg`: completado, máximo de engranajes y mejor tiempo por stage. Un stage se abre al completar el anterior (o si ya se había completado, para que añadir stages no cierre los jugados).
  - Al terminar un stage, saltar (o la luz, en top-down) lleva al siguiente. Tras el jefe se vuelve al menú del mundo.
  - La lista está en `Game.WORLDS`. Los stages de varias partes (entrada lateral y cueva) guardan el progreso con la ruta de la entrada (`Game.stage_key`).
- **Stages** (`levels/w1_*.txt`, 3 engranajes cada uno; la curva es luz, luz, sombra, luz, luz, persecución y jefe):
  1. `w1_1_brote`, **El brote:** tutorial de las Dos Épocas (muro del Presente, puente del Pasado, escalera del Presente, plataformas alternas sobre pinchos).
  2. `w1_2_zarzas`, **Zarzas y raíces:** peligros de una sola época (`x` en el Pasado, `z` en el Presente), una subida alternando épocas y un final con tramos de peligros seguidos.
  3. `w1_3_roble`, **El roble hueco** (escalada vertical, 26×34):
     - escalones alternos de Pasado y Presente (con cambio de época en el aire);
     - una palanca `j` que activa un ascensor `u` (`@ascensor_q 5`);
     - repisas en zigzag y, arriba, una semilla cuyas copas llevan a la meta.
  4. `w1_3_madriguera_entrada` → `w1_3_madriguera`, **Madriguera de raíces:** el stage de sombra (cenital). Tiene raíces del Presente que se abren con el halo, un abismo con un puente del Pasado y un ramal a un islote, y un muro del Pasado que solo se cruza a oscuras.
  5. `w1_4_semillas`, **Lo que siembras:** causalidad en solitario.
     - Plantar la semilla en el Pasado (abajo) hace crecer un árbol en el Presente para subir un muro.
     - Una caja sirve de escalón.
     - Otra caja va sobre un botón del Presente, que en el Pasado no se ve.
     - Una segunda semilla hace crecer copas sobre un campo de pinchos.
  6. `w1_5_aserradero`, **El aserradero:**
     - una caja sobre un botón compartido;
     - una pila de dos cajas: una cae desde una repisa encima de la otra;
     - bajar una caja del altillo hasta otro botón.
  7. `w1_6_montacargas`, **El montacargas** (escalada 2, 26×28, `@ascensor_w 8`):
     - una caja al botón compartido `q` abre la puerta `Q` (un tope la para justo encima);
     - otra caja se sube al montacargas `i` (palanca `k`) y arriba se empuja hasta el botón del Presente `6`, que abre la puerta `E`;
     - el botón está a 3 casillas de la puerta para que pisarlo y correr no baste (la puerta se cierra a los 0,25 s).
  8. `w1_6_persecucion`, **¡Huye de la carcoma!:** persecución con la directiva `@persecucion <velocidad>` (4.0).
  9. `w1_jefe`, **El Árbol Ancestral** (`@jefe arbol`):
     - En el Presente lanza raíces desde el suelo, con aviso, y le caen bellotas, con sombra. En el Pasado es un brote y no ataca.
     - Para vencerlo: plantar las 3 semillas en el Pasado; en el Presente, cada árbol (una escalera de 3 copas) lleva a un corazón `K` que cuelga de la copa y que se rompe al tocarlo.
     - Cada corazón roto acelera los ataques. Con los 3, el árbol sana y el stage termina.
- **Ecos perdidos** (`R` en el mapa): un habitante translúcido que parpadea, escondido en un desvío opcional de cada stage del Mundo 1 (8 en total; el jefe no tiene).
  - Se guarda en cuanto se toca (`Game.record_eco`), aunque no se termine el stage. Si ya se rescató, al volver queda como contorno tenue.
  - El menú del mundo muestra `· Eco` / `· Eco ?` por stage y el total. Servirán para poblar el hub (el Taller) y decidir el final bueno.
  - Regla de diseño: la repisa del Eco **no puede quedar encima de un salto del camino** (Lía se golpea la cabeza). En el roble se resolvió con una repisa del Pasado junto a las copas del Presente.
  - Test: `tests/ecos_test.gd` llega a cada Eco con saltos reales.
- **Mecánicas nuevas:**
  - **Persecución** (`scripts/stage/chase_wall.gd`): el muro de carcoma avanza tras 1,2 s.
    - Si alcanza a Lía, ella vuelve al checkpoint y el muro reaparece 9 unidades detrás.
  - **Jefe** (`scripts/enemies/ancestral_tree.gd`): lee los marcadores del mapa `K` (corazones) y `F` (cara) desde `LevelBuilder.markers`.
  - **Palancas y ascensores** (`level_builder.gd`): la palanca activa su canal igual que un botón (también abre puertas). El ascensor tiembla 1 s antes de moverse para dar tiempo a subirse y no baja si Lía está debajo.
  - **Cajas apiladas:** la simulación usa sondas finas (`_crate_probe`) además de `cast_motion`, que no ve las formas que ya se tocan. Antes, una caja apoyada justo sobre otra la atravesaba poco a poco.
  - **Escalada:** regla de diseño: saltos de +2 de alto y huecos de hasta 2 (3 es el máximo y en el teléfono es muy justo).
  - **Copas de árbol:** cada copa pertenece a la semilla más cercana en x. Regla de diseño: **ninguna copa encima de otra**, porque tapa el salto (lo detectó el test). Por eso los árboles se hacen en escalera.
- **Coop E · La torre** (`levels/w0_coop_torre.txt`, escalada cooperativa, tras la D):
  - Cada una pisa el botón de **su** época para subir a la otra en un ascensor; los botones de la otra época no se ven, así que hay que avisarse.
  - Tramo 1: botón 4 (Presente) sube a la del Pasado en `u`; botón 2 (Pasado) sube a la del Presente en `i`.
  - Tramo 2: botón 3 (Pasado) sube a la del Presente en `y`; botón 6 (Presente) lo vuelve a subir con la del Pasado.
  - Test con dos procesos: `tests/run_torre_test.sh`.
- **Tests:**
  - `tests/climb_test.gd` recorre las dos escaladas enteras con saltos reales (épocas, palanca, ascensor, semilla).
  - `tests/world1_load_test.gd` carga los stages y comprueba los engranajes.
  - `tests/world1_mechanics_test.gd` cubre el progreso, la persecución, la caja sobre el botón invisible, la subida por el árbol con saltos reales, la pila de cajas (y que sin ella no se sube), y el jefe: subir a cada árbol con saltos reales y romper los 3 corazones. Hace copia del progreso real de la PC y lo restaura al terminar.

### Mundo bonus · Ruinas del Bromista (trampas)
- **Diseño:** `docs/03-plan-niveles.md` (el plan de niveles de todo el juego: principios, curva de dificultad, orden del tutorial y la tabla de trampas).
- **Se abre** al completar *Zarzas y raíces* (`Game.WORLDS`, clave `requires`). El menú principal lista todos los mundos; los cerrados salen desactivados con "(completa X)".
- **El giro:** en el Presente las trampas parecen inocentes; **en el Pasado se ven en rojo**. Mirar en el Pasado antes de avanzar convierte la sorpresa en un puzzle de observación.
- **Trampas** (`scripts/stage/traps.gd`, clase `Traps`, la crea `LevelBuilder.build()`):
  - `v` suelo que se desmorona (tiembla 0,35 s, vuelve a los 3 s);
  - `f` suelo falso (sin colisión);
  - `h` bloque escondido (aparece al golpearlo con la cabeza, luego es sólido);
  - `!` pinchos que saltan al acercarse (se esconden a los 1,2 s y tardan 1 s en rearmarse);
  - `V` bloque que cae al pasar por debajo (aplasta; caído es un escalón y **pisa botones**);
  - `X` meta que huye hasta la meta de verdad `G`, que hasta entonces no se ve.
  - Al morir, `reset_traps()` repone los suelos y esconde los pinchos; los bloques descubiertos o caídos se quedan.
- **Stages** (`levels/b1_suelo` … `b5_broma`, `@vidas 5`): suelo de confianza, lo que no se ve, pinchos impacientes, cuidado arriba y la broma final.
- **Tests:** `tests/traps_test.gd` (cada trampa en un mapa de prueba) y `tests/bonus_test.gd` (recorre los 5 stages con saltos reales; `ONLY=b3` para uno solo).

### Hub · El Taller del Relojero
- `levels/taller.txt` (`@taller`): botón del menú principal "Taller del Relojero · Ecos x/y".
- Cada Eco rescatado aparece en su sitio (`H`); un reloj grande avanza con el total. Sin contadores en el HUD.

### Arte low-poly
- **Kenney Platformer Kit** (CC0, https://kenney.nl) en `godot/assets/kenney/` (con su `License.txt`).
- `scripts/core/art.gd` (clase `Art`): carga los modelos, une las piezas en una malla, materiales teñidos y personajes animados.
- Los bloques del mapa se dibujan con `MultiMeshInstance3D` por grupo (rendimiento en el teléfono): `block-grass` arriba, tierra dentro, tinte por época (Pasado cálido, Presente frío).
- Personajes: Lía `character-oopi` (lateral y cenital), eco `character-oozi`, compañera de red `character-ooli`, Ecos perdidos `character-oobi` translúcido.
- Decoración (hierba, flores, rocas, árboles) elegida por hash de la casilla: siempre igual, sin colisión.

### Pendiente de recibir del usuario (tras probar la última versión)
- **Mundo 1:** ¿la dificultad y la duración de cada stage se sienten bien? ¿Se entiende qué hacer en cada uno sin explicación? ¿La velocidad de la carcoma (4.0) es justa?
- **Coop:** queda probarlo entre 2 teléfonos de verdad. Ya se probó entre la PC y el POCO, y funcionó.
- ¿El tamaño máximo del halo y el gasto de energía se sienten bien?
- ¿Distingue con facilidad el toque corto (destello) de mantener el botón (halo)?
- En el stage de Ecos, el cambio de época ocurre al **soltar** el botón (para distinguir toque de mantener). ¿Se nota el retraso?
- **Vidas (nuevo):** se quitó el rebobinado (manual y al morir) a petición del usuario. Ahora hay 3 vidas por stage: con vidas, al checkpoint; sin vidas, el stage se reinicia. ¿3 vidas es la cantidad justa?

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

En la PC Windows de casa ya está todo instalado:
- Godot: `C:\Users\DELL\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe` (usa el `_console` para la línea de comandos).
- Las plantillas de exportación 4.7.2.
- Android SDK en `%LOCALAPPDATA%\Android\Sdk`.
- JDK configurado en los Editor Settings.

Si git avisa *dubious ownership* en el disco D:, ejecuta `git config --global --add safe.directory D:/proyectos-godot/juego-plataformas`.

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

**Lo más cómodo:** el script `tools/android.sh` exporta, instala y abre el juego en un solo paso:
```bash
GODOT=/ruta/a/godot tools/android.sh
```

Ten en cuenta:
- **Firma del APK:** la keystore de depuración está **en el repo** (`android/debug.keystore`, ver `android/README.md`). Así todas las PCs firman igual y el teléfono acepta las actualizaciones.
  - `tools/android.sh` la usa automáticamente.
  - Para el botón de Android del editor, apunta *Editor Settings → Export → Android → Debug Keystore* a ese archivo. En la PC Windows ya está hecho.
  - Si el teléfono tiene una versión firmada con otra clave, `adb install` falla con `INSTALL_FAILED_UPDATE_INCOMPATIBLE`. Ejecuta `adb uninstall com.yirien.aprendizrelojero` una vez y reinstala.
- **Instalación incremental:** en el POCO falla, así que usa `adb install -r --no-incremental` (el script ya lo hace).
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
- **Tests guardados en `tests/`**, fuera del proyecto para que no entren en el APK:
  - `tests/run_coop_test.sh`: lanza dos procesos de Godot, anfitrión e invitada, que se conectan por la red local. Comprueba la conexión, los roles, la posición, los botones y puertas, los engranajes, la meta, el reinicio y la desconexión. Se ejecuta con:
    ```bash
    GODOT=/ruta/godot tests/run_coop_test.sh
    ```
  - `tests/coop_echo_test.gd`: ecos por red con dos procesos (`host` y `client` con un directorio común). Comprueba que el eco de la compañera pisa el botón y sirve de escalón.
  - `tests/echo_wall_test.gd`: simula con entradas reales que el muro de `w0_coop_ecos` solo se cruza con el eco del Pasado.
  - `tests/coop_shadow_test.gd`: stage de sombra coop con dos procesos (`host` lleva el farol y `client` es la guía). Comprueba la luz, los faroles, la señal, las sombras, el suelo falso y la meta.
  - `tests/run_causa_test.sh`: stage de causalidad con dos procesos. La invitada (Pasado) planta y empuja con entradas reales. El anfitrión (Presente) comprueba el árbol, que el muro no se sube sin la caja y sí con ella, y la caja sobre el botón.
  - `tests/era_plates_test.gd`: botones por época (visibilidad, quién los pisa y cambio de época en solo).
  - `tests/coop_time_button_test.gd`: comprueba que en coop tocar ⌛ manda una señal y mantenerlo graba.
  - `tests/run_reconnect_test.sh`: 4 procesos (anfitrión y tres invitadas). Cubre un corte y la vuelta desde el stage, una app cerrada de golpe y la vuelta desde el lobby, la salida voluntaria y el cierre de la sala.
  - `tests/solo_test.gd`: carga los stages en solo.
  - `tests/wrong_code_test.gd`: comprueba el rechazo de un código equivocado. Necesita un proceso `host` y otro `client`.
- **Probar el coop en una sola PC con ventanas:** abre dos instancias de Godot con `godot --path godot` y crea la partida en una y únete en la otra.

## 6. Siguiente paso
- Probar el Mundo 1 en el teléfono y ajustar la dificultad.
- Después:
  - música y sonido;
  - Mundo 2 (Puerto de las Mareas) según `docs/03-plan-niveles.md`.
