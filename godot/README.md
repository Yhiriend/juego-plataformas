# La Aprendiz del Relojero — Prototipo (Godot 4.7)

Prototipo con cubos grises de las mecánicas principales:
- **Fase 0:** el movimiento y el cambio de época.
- **Fase 1:** los Ecos, el rebobinado, la Linterna del Tiempo y el stage top-down.
- **Fase 2:** cooperativo entre 2 teléfonos en la misma Wi-Fi.

- **Fase 3 (en curso):** el Mundo 1 · Bosque del Brote, con 6 stages y el jefe, todavía con cubos.

El menú principal tiene tres tarjetas (**Campaña**, que abre la lista de mundos, **Taller** y **Cooperativo**), más Prototipos y Compartir:
- **Mundo 1 · Bosque del Brote:** la campaña (`Game.WORLDS`), con progreso guardado. Ver `CONTINUAR.md`.
- **Cooperativo:** 2 teléfonos (abajo, punto 4).
- **Torre del Reloj:** el mundo de retos; se abre al vencer al jefe del Mundo 1. Ver `docs/03-plan-niveles.md` §5.
- **Compartir el juego por WhatsApp** (solo en Android): envía el APK instalado.
- **Prototipos:** los 3 stages de prueba de las fases 0-2 (y un avance de los laberintos de la Torre):
1. **Luz — Dos Épocas** (`levels/w0_prototipo.txt`)
2. **Ecos** (`levels/w0_ecos.txt`): botones, puertas y el eco como plataforma.
3. **Sombra** (`levels/w0_sombra_entrada.txt` → `levels/w0_sombra.txt`): entras a una cueva y la cámara pasa a vista cenital, con linterna y sombras.
4. **Cooperativo** (`levels/w0_coop.txt`):
   - Un teléfono crea la partida y es la Lía del Presente; el otro se une con el código de 4 dígitos y es la del Pasado.
   - Cada una solo pisa los bloques de su época y deben sostenerse los botones para abrir las puertas.
   - En coop, tocar ⌛ manda una señal a la compañera. En los stages con `@ecos`, mantenerlo graba un eco que también existe en el teléfono de la compañera.
   - El anfitrión elige el stage: `w0_coop` (puertas con relevo), `w0_coop_ecos` (ecos para dos) `w0_coop_sombra` o `w0_coop_causa`.
   - En `w0_coop_causa`, la Lía del Pasado planta semillas (en el Presente son árboles) y empuja cajas (en el Presente siguen donde las dejó y sirven de escalón).
   - En `w0_coop_sombra`, la Lía del Presente lleva el farol a oscuras. La del Pasado es la guía: ve la cueva iluminada y el suelo falso, avisa con señales y enciende los faroles apagados.

## Abrir y jugar en la Mac
1. Abre Godot (`/Applications/Godot.app`), elige **Importar** y selecciona `godot/project.godot`.
2. Pulsa **F5** para jugar.
   - Teclado:
     - **A/D** o flechas: moverse (**W/S** también en top-down)
     - **Espacio/W:** saltar
     - **Shift/E:** tiempo (tocar = cambiar de época, mantener = grabar un eco) y linterna en top-down
     - **R:** reiniciar
     - **Esc:** volver al menú
   - Con el ratón puedes probar los controles táctiles, porque los clics emulan toques.

## Instalar en Android
**Lo más cómodo:** desde la raíz del repo, `GODOT=/ruta/a/godot tools/android.sh` exporta el APK firmado con la keystore compartida (`android/debug.keystore`), lo instala y lo abre.

1. En el teléfono, activa las **Opciones de desarrollador** y la **Depuración USB**, y conéctalo por cable.
2. Exporta e instala el APK:
   ```bash
   cd godot
   godot --headless --export-debug "Android" build/aprendiz-relojero-debug.apk
   ~/Library/Android/sdk/platform-tools/adb install -r build/aprendiz-relojero-debug.apk
   ```
   Otra opción: con el teléfono conectado y el proyecto abierto en el editor, pulsa el botón de Android (arriba a la derecha) para hacer un *deploy* directo.

## Controles táctiles
- **Mitad izquierda:** joystick que aparece donde pones el dedo.
- **Botón grande ▲:** saltar (mantenerlo pulsado da un salto más alto).
- **Botón ⌛:**
  - **Tocar:** cambiar de época (Pasado ↔ Presente).
  - **Mantener:** grabar un eco durante un máximo de 5 s, solo en los stages que lo permiten (`@ecos`).
- **Vidas:** cada stage empieza con 3. Al morir con vidas, Lía vuelve al último checkpoint (o farol); al morir sin vidas, el stage empieza de nuevo desde el principio (sin los engranajes recogidos). En coop no hay vidas: siempre se vuelve al checkpoint.
- **Top-down (Luz del Tiempo en halo):**
  - **Pulgar izquierdo:** caminar en todas las direcciones.
  - **Mantener el botón de luz:** el halo crece alrededor de Lía. Dentro del halo es el Pasado:
    - los muros azules desaparecen;
    - aparecen los puentes ámbar y los muros ámbar;
    - las sombras no pueden entrar.

    Gasta energía, más cuanto más grande es el halo. Al soltar, el halo se encoge.
  - **Toque corto:** destello que aturde a las sombras cercanas durante 2.5 s. Cuesta 20 de energía.
  - **Sin pulsar:** una brasa pequeña que solo ilumina, no altera el tiempo y no gasta energía.
  - Los faroles recargan la energía y sirven de checkpoint.
- **Arriba a la derecha:** ☰ vuelve al menú y ↻ reinicia el stage.

## Cómo diseñar niveles
Los niveles son archivos de texto en `levels/`; la leyenda está al principio de cada archivo. Cada carácter es un bloque:

| Carácter | Significado |
|---|---|
| `#` | Bloque compartido |
| `p` | Bloque del Pasado |
| `n` | Bloque del Presente |
| `g` | Hojas del Presente (sólidas) |
| `t` | Tronco del Presente (decorativo) |
| `^` | Pinchos |
| `x` | Zarzas del Pasado |
| `z` | Peligro del Presente |
| `S` | Inicio |
| `C` | Checkpoint |
| `G` | Meta |
| `o` | Engranaje |
| `R` | Eco perdido: habitante atrapado entre dos tiempos (uno por stage, en un desvío). Se guarda al tocarlo |
| `v` | Trampa: suelo que se desmorona (en el Pasado se ve agrietado) |
| `f` | Trampa: suelo falso, se atraviesa |
| `h` | Trampa: bloque escondido, aparece al golpearlo desde abajo |
| `!` | Trampa: pinchos que salen al acercarse |
| `V` | Trampa: bloque que cae al pasar por debajo; caído pisa botones |
| `X` | Trampa: meta falsa que huye hasta la `G` (que no se ve hasta entonces) |
| `q w e` | Botón compartido: abre la puerta `Q W E` mientras alguien lo pisa |
| `1 2 3` | Botón del **Pasado**: solo existe y se pisa en el Pasado (abre `Q W E`) |
| `4 5 6` | Botón del **Presente**: solo existe y se pisa en el Presente (abre `Q W E`) |
| `Q W E` | Puertas (compartidas) |
| `>` `<` / `)` `(` | Corriente del Presente / del Pasado (Mundo 2): en el agua empuja más de lo que se nada; solo existe en su época |
| `A` / `U` | Surtidor del Presente / del Pasado: empuja hacia arriba, dentro y fuera del agua |
| `B` | Barril (varios seguidos = una balsa): flota en la superficie del agua de la época (`@agua`) o se apoya en el suelo; lleva a Lía al subir y bajar |
| `m` | Medusa: peligro del Presente que flota en el agua (varias seguidas = una, en el centro) |
| `s` | Semilla: la planta la Lía del Pasado pulsando abajo encima; en el Presente crecen el tronco y las copas `a`. En solitario (no en coop ni jefe), pulsar abajo sobre una ya plantada la arranca |
| `a` | Copa del árbol: plataforma del Presente que aparece al plantar la semilla más cercana |
| `b` | Caja: la empuja la Lía del Pasado; en el Presente sigue donde la dejó, sirve de escalón y pisa botones |
| `j k l` | Palanca de los canales `q w e` (compartida): se mueve pulsando abajo junto a ella y se queda puesta |
| `u i y` | Ascensor de los canales `q w e`: con el canal activo sube (tras temblar 1 s), si no, vuelve abajo. Lleva las cajas que tenga encima |

Las directivas al principio del archivo configuran el stage:
- `@titulo <texto>`: título que aparece al empezar.
- `@ecos`: permite grabar ecos.
- `@siguiente <ruta>`: stage al que lleva la cueva `M`.
- `@modo topdown`: stage con vista cenital, con su propia leyenda: `n p _ = L E`, `~` (agua del Presente: sin luz se gasta el aire; el halo la seca) y, para el coop, `%` (suelo falso) y `l` (farol apagado).
- `@coop`: stage pensado para el cooperativo. Es informativo: lo que aparece en el lobby es la lista `Game.COOP_LEVELS`.
- `@coop_siguiente <ruta>`: stage coop al que se pasa al completar este.
- `@esclusa_<q|w|e> <col0> <col1>`: esclusa entre esas columnas (con `@agua`). Su canal (palanca `j k l` o botón) la cierra, y cerrada guarda el agua de la época en que se cerró.
- `@persecucion <velocidad> ola`: la persecución con aspecto de ola (Mundo 2).
- `@empieza pasado`: el stage empieza en el Pasado (por defecto, en el Presente; en coop manda la época de cada jugadora).
- `@agua <presente> <pasado>`: altura de la superficie del agua en cada época (Mundo 2). Lía nada (mantener ▲ sube, abajo bucea) y aguanta 5 s con la cabeza bajo el agua.
- `@persecucion <velocidad> [arriba]`: un muro de carcoma persigue a Lía (con `arriba`, sube desde abajo como un suelo). Si la alcanza, vuelve al checkpoint.
- `@ascensor_q|w|e <n>`: cuánto sube el ascensor de ese canal (4 por defecto; negativo = baja).
- `@palanca_q|w|e pasado|presente`: las palancas de ese canal solo existen (y se mueven) en esa época; en la otra se ven como un fantasma.
- `@palancas_reinician`: en solitario, al morir, las palancas vuelven abajo y los ascensores a su sitio.
- `@vidas <n>`: vidas del stage (3 por defecto).
- `@taller`: el hub; `H` marca el sitio de cada Eco rescatado.
- `@jefe arbol`: el Árbol Ancestral. Usa los marcadores `K` (corazones) y `F` (cara del tronco).
- `@jefe leviatan` (con `@agua`): el Leviatán, jefe del Mundo 2. Sus agallas `K` se rompen al tocarlas al aire (no bajo el agua de la época); `F` es su cabeza.
- `@jefe pendulo` + `@pendulo <x> <y> <largo> <amplitud°>`: el Autómata del Péndulo (Guardián de la Torre). El péndulo mata en el Presente; se vence con una caja sobre cada botón del Presente `4 5 6`.

Para que un nivel nuevo aparezca en el menú, agrégalo a `LEVELS` en `scripts/core/game.gd`.

## Estructura
```
scripts/core/time_manager.gd   época actual y capas de física
scripts/core/game.gd           mapa de entradas, mundos de la campaña y progreso guardado
scripts/core/net.gd            cooperativo: lobby ENet, código de sala, broadcast, RPCs
scripts/player/player.gd       movimiento lateral, épocas, grabación de ecos, historial para rebobinar
scripts/player/echo.gd         eco que repite la grabación (plataforma, pisa botones)
scripts/player/remote_player.gd  posición de la compañera en el cooperativo (invisible: las Lías no se ven)
scripts/player/topdown_player.gd  Lía cenital con el halo de la Luz del Tiempo
scripts/enemies/shadow.gd      sombra: persigue en la oscuridad, huye de la luz
scripts/enemies/ancestral_tree.gd  jefe del Mundo 1: raíces, bellotas y corazones
scripts/enemies/pendulum_automaton.gd  Guardián del piso 1 de la Torre: péndulo y frenos
scripts/stage/chase_wall.gd    muro de la persecución
scripts/stage/topdown_stage.gd stage de sombra: luz, muros y puentes de época, faroles
scripts/stage/level_builder.gd construye el nivel desde el .txt
scripts/stage/stage.gd         cámara, ambiente por época, checkpoints, meta
scripts/ui/                    HUD, controles táctiles, menú y lobby del cooperativo
```

## Ajustes de movimiento
Las constantes están al principio de `player.gd`: `RUN_SPEED`, `JUMP_HEIGHT`, `GRAVITY_UP/DOWN`, `COYOTE_TIME` y `JUMP_BUFFER`.

## Créditos

- Modelos 3D: **Platformer Kit** de Kenney (https://kenney.nl), licencia CC0. Ver `assets/kenney/License.txt`.
