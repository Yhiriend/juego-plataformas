# La Aprendiz del Relojero — Documento de diseño (GDD v0.2)

> Plataformas 2.5D (vista lateral con arte 3D) para móvil en horizontal. Tiene modo solo y cooperativo/versus entre 2 teléfonos. Motor: **Godot 4**.
> Nombre provisional del proyecto.

## Decisiones tomadas
| Tema | Decisión |
|---|---|
| Mecánica central | **Dos Épocas** (Pasado ↔ Presente) **+ Ecos** (grabar y repetir) + rebobinado como sistema de reintento |
| Multijugador | Cooperativo y versus local **entre 2 teléfonos** (Wi-Fi local) |
| Historia | **La Aprendiz del Relojero** |
| Tono | **Punto medio**: mundos cálidos y coloridos, con stages oscuros y atmosféricos intercalados (laberintos top-down con linterna) |
| Motor | **Godot 4** |

---

## 1. Premisa

El **Gran Reloj** mantiene unidas las épocas del mundo. El **Devorador de Horas**, una criatura que se alimenta del tiempo, lo detiene y lo rompe en piezas. Así, el pasado y el presente quedan desincronizados.

**Lía**, la aprendiz del viejo relojero, recibe un **reloj de bolsillo roto** que le permite saltar entre épocas. Al viajar se encuentra con **su propia versión del pasado**, más joven e impulsiva. Las dos deben recuperar las piezas del Gran Reloj y rescatar a los **Ecos perdidos**: habitantes atrapados entre dos tiempos.

- **En solo:** controlas a Lía y alternas entre épocas. Desde el Mundo 3, la Lía del pasado aparece como **Eco** que puedes grabar.
- **En coop:** el jugador 1 es **Lía del Presente** y el jugador 2 es **Lía del Pasado**.
- **Tema emocional:** aceptar los errores del pasado y aprender de ellos. Encaja con la mecánica de rebobinar y con la relación entre las dos Lías.
- **Narración:** mínima, sin texto. Usa animaciones, gestos y escenas cortas, como Limbo o Astro Bot. Así no hay que traducir y se mantiene el ritmo en móvil.

---

## 2. Mecánicas

### 2.1 Dos Épocas
- **Tocar el botón de Tiempo** transforma el escenario 3D al instante (unos 0,3 s, con un efecto de onda radial).
- Cada stage tiene **dos capas**: una geometría de Pasado y otra de Presente, con partes compartidas.
- **Seguridad:** si al cambiar quedarías dentro de una pared, el cambio se bloquea. Lía parpadea y suena un "clic" de reloj.
- **Causalidad:** algunos objetos del pasado tienen efecto en el presente. Ejemplos:
  - Una semilla plantada se convierte en un árbol.
  - Un dique roto deja el valle inundado.
  - Una caja empujada en el pasado aparece en otra posición en el presente.

### 2.2 Ecos (desde el Mundo 3)
- **Mantener el botón de Tiempo** graba unos 5 s. Al soltarlo, un fantasma azul repite esas acciones en bucle.
- Solo puede haber **un eco activo** a la vez (quizá 2 en el mundo final).
- El eco pisa botones, sostiene palancas, sirve de plataforma y atrae a los enemigos.

### 2.3 Rebobinar
- **Gesto de deslizar a la izquierda** sobre la zona derecha de la pantalla, o reaparición automática al morir: retrocede unos 3 s.
- Ilimitado en el modo normal, limitado en las caras B y desactivado en el contrarreloj.

> **Conflicto de controles:** tocar = época y mantener = eco ocupan ya el botón de Tiempo. Por eso el rebobinado va en un gesto aparte o es automático al morir. Hay que validarlo en un prototipo.

### 2.4 Luz del Tiempo (solo en stages oscuros) ⭐ *v0.3: halo en lugar de linterna dirigida*
- En los stages de sombra, Lía lleva un **farol**. No hay que apuntarlo: la luz es un **halo alrededor de ella**.
- **Sin pulsar:** una brasa pequeña que solo ilumina. No altera el tiempo y no gasta energía.
- **Mantener el botón:** el halo crece de 1 a 4.5 bloques. **Dentro del halo es el Pasado:**
  - un puente que solo existió en el pasado es transitable mientras queda dentro del halo;
  - un muro del presente desaparece;
  - un muro del pasado se vuelve sólido.
- **Toque corto:** destello que aturde a las sombras cercanas.
- **Las sombras son enemigos:** no pueden entrar en el halo, pero mantenerlo gasta energía, más cuanto más grande es. Los faroles la recargan.
- **Tensión central:** algunos pasos exigen **soltar la luz**, por ejemplo para cruzar un muro del pasado, y quedar a merced de las sombras.
- *Descartado tras probarlo en el teléfono:* una linterna dirigida con un stick doble (twin-stick). Era demasiado exigente en pantalla táctil.

### 2.5 Controles (móvil)
| Zona | Acción |
|---|---|
| Joystick virtual (izquierda) | Moverse; en top-down, mover en 8 direcciones |
| Botón A | Saltar (mantener = salto más alto) |
| Botón B (Tiempo) | Tocar = cambiar de época · Mantener = grabar eco |
| Automático | Agarrar bordes, empujar y hablar |
| Top-down | Botón de luz: mantener = halo del tiempo · tocar = destello |

Asistencias: coyote time (unos 0,1 s), buffer de salto (unos 0,12 s), auto-agarre de bordes y un modo asistencia opcional (velocidad al 70 %, invencibilidad).

---

## 3. Tono y estructura de stages: luz y sombra

Cada mundo tiene **stages de luz** (plataformas laterales, coloridos) y **1 o 2 stages de sombra** que cambian la perspectiva o el ambiente:

| Tipo de stage | Cámara | Sensación | Referencia |
|---|---|---|---|
| **Luz** (la mayoría) | Lateral 2.5D | Alegre, colorido, de ritmo ágil | Astro Bot, Castle of Illusion |
| **Sombra: laberinto** | **Top-down** (cenital) | Tenso, silencioso, de exploración con linterna | Limbo (atmósfera) |
| **Sombra: lateral oscuro** | Lateral, iluminación mínima | Puzzles físicos y siluetas | Limbo, Abe's Oddysee |
| **Persecución** | Lateral con scroll forzado | Adrenalina | Aladdin |
| **Torre del Reloj** | Lateral **en vertical** (portrait) | Ascenso y precisión | Celeste |

**Transición a top-down:** la cámara se eleva y gira por encima de Lía con una animación de unos 1,5 s, por ejemplo al entrar en una cueva o un sótano. Como todo es 3D, se usa el mismo motor y los mismos assets; solo cambian la cámara y el controlador.

**Curva emocional:** luz, luz, sombra, luz, persecución, sombra y jefe. La oscuridad crece en los mundos finales (5 y 6).

---

## 4. Mundos

| # | Mundo | Pasado → Presente | Regla nueva | Stage de sombra | Jefe |
|---|---|---|---|---|---|
| 1 | **Bosque del Brote** | Brotes → árboles gigantes | Dos Épocas básico | Madriguera de raíces (top-down, primera linterna) | Árbol Ancestral |
| 2 | **Puerto de las Mareas** | Aldea → ciudad sumergida | Nivel del agua según la época | Bodegas del barco hundido (lateral oscuro) | Leviatán |
| 3 | **Fábrica de Relojes** | Taller → fábrica abandonada | **Ecos** | Sala de máquinas (top-down con engranajes) | Maestro Relojero (copia tus ecos) |
| 4 | **Desierto de Arena Lenta** | Oasis → ruinas | Objetos fuera del tiempo (dorados) | Pirámide-laberinto (top-down) | Escarabajo de Arena |
| 5 | **Ciudad Flotante** | En construcción → en ruinas | Enemigos que existen en ambas épocas | Alcantarillas (top-down) y persecución | Gemelos Temporales |
| 6 | **El Fin del Tiempo** | Ambas épocas fragmentadas | Tiempo inestable (cambios automáticos) | Laberinto de Sombras | **Devorador de Horas** |

Cada mundo tiene **6 a 8 stages y un jefe**, más **caras B** desbloqueables. Cada stage dura unos 3 a 5 minutos.

---

## 5. Multijugador entre 2 teléfonos

### 5.1 Coop asimétrico (historia)
- El **jugador 1 (anfitrión)** es la Lía del Presente y el **jugador 2** es la Lía del Pasado. Cada uno queda fijo en su época.
- Cada teléfono muestra **su propia época**, con una "ventana" semitransparente de la época del otro alrededor de su personaje. Así, cada jugador sabe qué hace el otro sin dividir la pantalla.
- Lo que hace el jugador 2 en el pasado modifica el mundo del jugador 1 en tiempo real.
- Mismo stage que en solo, con **puntos de diseño específicos de coop**: lugares donde los dos tienen que sincronizarse.
- En los stages de sombra coop, **solo una Lía tiene la linterna** y la otra la guía.

### 5.2 Versus
- **Carrera Temporal:** los dos recorren el mismo stage. Tres veces por carrera puedes **cambiar la época del rival**.
- **Fantasma:** contrarreloj contra el eco grabado de tu amigo (asíncrono, sin necesidad de estar conectados).

### 5.3 Técnica (Godot)
- **Red:** API de multijugador de alto nivel de Godot con `ENetMultiplayerPeer` en Wi-Fi local. El anfitrión es autoritativo.
- **Descubrimiento:** broadcast UDP en la red local para que el invitado encuentre la partida sin escribir una IP, con un código de sala de 4 dígitos.
- **Sincronización:**
  - `MultiplayerSynchronizer` para la posición de los personajes.
  - RPCs fiables para los eventos de causalidad, como "semilla plantada", "palanca activada" o "cambio de época del rival".
- **Implementado en la Fase 2** (ver `CONTINUAR.md`):
  - Cada teléfono simula a su propia Lía y envía la posición por RPC no fiable a 30 Hz, en lugar de usar `MultiplayerSynchronizer`. Así el control táctil no tiene retraso.
  - El anfitrión es autoritativo en el inicio, el reinicio y la meta.
  - El código de sala lleva el último octeto de la IP del anfitrión, como alternativa si el broadcast no llega.
- **Futuro:** Bluetooth requiere plugins nativos por plataforma, así que queda fuera del MVP. Si se quiere online más adelante, se puede añadir WebRTC o un relay.

---

## 6. Recompensas y progresión
- **Arena del tiempo** (moneda): cosméticos como sombreros, estelas y skins de época.
- **Engranajes dorados** (3 por stage): desbloquean los mundos bonus y las caras B.
- **Ecos perdidos** (NPCs que se rescatan): pueblan el **Taller del Relojero** (el hub). El total rescatado decide el **final bueno**: reparar el Gran Reloj **y** reunir a las dos Lías.
- **Medallas de contrarreloj** y **repetición de todos tus intentos** al terminar un stage, para compartir.

---

## 7. Dirección de arte
- **3D low-poly estilizado**, legible en pantalla pequeña.
- **Pasado:** cálido, con tonos dorados y vegetación joven. **Presente:** más frío y desgastado, con niebla.
- **Stages de sombra:** casi negros, con la linterna como única fuente de luz real. El haz deja ver los colores cálidos del Pasado, lo que crea un contraste visual muy reconocible.
- Personaje con silueta clara: una bufanda larga que indica la dirección y una lupa de relojero en la frente.

---

## 8. Arquitectura técnica (Godot 4)
- **Renderer:** Mobile (Vulkan), con fallback a Compatibility (GL ES 3) para gama baja.
- **Física:** `CharacterBody3D` con movimiento bloqueado en el eje Z en los stages laterales y libre en el plano XZ en top-down.
- **Épocas:** dos nodos por stage (`Pasado` y `Presente`) que alternan visibilidad y **capas de colisión**. La transición se hace con un shader de disolución radial.
- **Linterna:** un `SpotLight3D` más un área de detección en forma de cono que activa las colisiones de la época Pasado solo dentro del haz.
- **Ecos:** grabar el estado del personaje (posición, animación y entradas) en cada frame de física y reproducirlo.
- **Rebobinar:** un buffer circular con unos 3 s de estado de los objetos marcados como `Rewindable`.
- **Datos de causalidad:** recursos (`.tres`) que vinculan un objeto del pasado con su consecuencia en el presente.

### Estructura de carpetas propuesta
```
juego-plataformas/
├── docs/                 # diseño
└── godot/                # proyecto Godot
    ├── scenes/
    │   ├── player/       # Lía, eco
    │   ├── stages/       # w1_s1.tscn ...
    │   ├── objects/      # palancas, semillas, cajas, faroles
    │   └── ui/           # controles táctiles, HUD
    ├── scripts/
    │   ├── core/         # TimeManager, RewindBuffer, EchoRecorder
    │   └── net/          # Lobby, descubrimiento LAN
    └── assets/
```

---

## 9. Plan de desarrollo

| Fase | Objetivo | Entregable |
|---|---|---|
| **0. Prototipo de la mecánica** | Validar que es divertido | Un stage con cubos grises: movimiento ajustado, Dos Épocas y controles táctiles |
| **1. Mecánicas completas** | Ecos, rebobinado, linterna y cámara top-down | 3 stages de prueba (luz, sombra y ecos) |
| **2. Red** | Coop entre 2 teléfonos en LAN | Lobby, descubrimiento y un stage coop sincronizado |
| **3. Vertical slice** | Mundo 1 completo con arte final | 6 stages, un stage de sombra y el jefe Árbol Ancestral |
| **4. Producción** | Mundos 2 a 6 | — |

## 10. Pendiente por decidir
- Monetización: pago único, gratis con cosméticos, o sin definir.
- Plataformas objetivo: Android, iOS o ambas (iOS requiere Mac y Xcode para exportar desde Godot).
- Arte: ¿assets propios, packs low-poly o una mezcla para el prototipo?
