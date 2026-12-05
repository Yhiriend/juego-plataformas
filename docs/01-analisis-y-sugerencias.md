# Juego de plataformas 2.5D — Análisis y sugerencias (v0.1)

> Plataformas de vista lateral (plano 2D, cámara de frente) con arte 3D. Pensado para móvil en horizontal (landscape), con modo solo y cooperativo/versus local. El tema central es la manipulación del tiempo.

---

## 1. Análisis de referentes

| Juego | Qué tomar (mecánica) | Lección de diseño de stages | Qué evitar |
|---|---|---|---|
| **Abe's Oddysee** | Rescatar NPCs que te siguen; acciones contextuales (un botón hace cosas distintas según el sitio); los rescates cambian el final | Pantallas tipo "habitación-puzzle", cada una con un problema que resolver | Controles lentos y muerte por ensayo y error sin aviso |
| **Super Meat Boy** | Reaparición instantánea (menos de 0,5 s), niveles cortos, repetición de todos tus intentos al final | Niveles de 15 a 40 s, una sola idea por nivel y llevada al límite | Una dificultad tan alta que espante al público de móvil |
| **Earthworm Jim** | Humor absurdo, personalidad en las animaciones, niveles "rompe-ritmo" (minijuegos entre mundos) | Variedad: cada mundo cambia la regla del juego | Hitboxes imprecisos |
| **Limbo** | Narración sin texto, atmósfera, puzzles físicos (peso, cuerdas, agua) | El entorno enseña la regla: la primera vez es segura y la segunda es peligrosa | Puzzles cuya solución solo se descubre muriendo |
| **Aladdin** | Movimiento fluido con muchos frames de animación; secciones de huida y persecución con scroll forzado | Alternar exploración tranquila con escapes de alta tensión | — |
| **Braid** | **Rebobinar el tiempo** como mecánica principal; cada mundo con una regla temporal distinta (objetos inmunes al tiempo, tiempo ligado a tu movimiento, la sombra que repite) | Puzzles con pocos elementos y una solución "ajá" | Puzzles demasiado crípticos sin pistas |
| **Castle of Illusion** | Encanto visual, mundos temáticos de fantasía, jefes simples y legibles | Ruta 2.5D con cambios de profundidad (la cámara gira en esquinas) | — |
| **It Takes Two** | **Cooperativo asimétrico**: cada jugador tiene una habilidad distinta que necesita el otro; cada nivel trae un juguete o mecánica nueva | La mecánica nueva se presenta, se explota y se descarta antes de que canse | Que sea obligatorio jugar en pareja (aquí el solo debe funcionar) |
| **Celeste** | Controles muy ajustados (coyote time, buffer de salto); coleccionables opcionales difíciles (las fresas); modo asistencia | Niveles divididos en pantallas con checkpoint en cada una; caras B con remix difícil | — |
| **Astro Bot** | Uso creativo del hardware (giroscopio, vibración háptica, micrófono); coleccionables por todas partes; mucha alegría | Cada nivel es un "juguete" con un gimmick que dura 5 minutos | — |

### Patrones comunes que adoptamos
1. **Reaparición instantánea y checkpoints frecuentes** (Meat Boy, Celeste) → ideal para móvil y sesiones cortas.
2. **Una idea por nivel, presentada en 4 pasos**: enseñar, practicar, complicar y dar un giro final (Mario, Celeste, It Takes Two).
3. **Regla temporal distinta por mundo** (Braid).
4. **Rescatar o coleccionar cosas que afectan la historia** (Abe).
5. **Gimmicks del hardware solo donde suman** (Astro Bot).

---

## 2. Propuestas de mecánica central (el tiempo)

### A) "Dos épocas" — Pasado ↔ Presente ⭐ *recomendada como núcleo*
El nivel existe en dos versiones superpuestas. Un botón cambia de época al instante (la geometría 3D se transforma con una animación).
- Plantas una semilla en el pasado y en el presente hay un árbol que sirve de plataforma.
- Rompes un dique en el pasado y en el presente el valle está inundado (para nadar) o seco (para caminar).
- Un enemigo que es un huevo en el pasado es un dragón en el presente.
- Regla de seguridad: no puedes cambiar de época si quedarías dentro de una pared (el personaje parpadea en rojo).
- **Por qué funciona en 3D**: las dos versiones del escenario lucen espectaculares en la transición, y en 2D plano el efecto sería mucho más pobre.

### B) "Ecos" — grabar y repetir
Grabas unos 5 segundos de acciones y aparece un eco (un fantasma) que las repite en bucle.
- El eco pisa un botón mientras tú cruzas la puerta.
- El eco sirve de plataforma o de cebo para enemigos.
- Sirve para el **modo solo como sustituto del cooperativo**: lo que en coop hace el jugador 2, en solo lo hace tu eco.

### C) "Rebobinar" — perdón en lugar de vidas
Mantener pulsado un botón rebobina los últimos segundos. Funciona como sistema de vidas amable y casual, y es opcional y limitado en los modos difíciles.

### D) "Objetos fuera del tiempo" (variación por mundo)
Objetos con brillo dorado que no cambian al saltar de época o al rebobinar, como una llave que se queda donde la dejaste.

**Combinación sugerida:** A como núcleo durante todo el juego. B se desbloquea a mitad de la aventura (o es la habilidad del jugador 2). C es el sistema de reintento. D sirve como giro de algunos mundos.

---

## 3. Controles mínimos (móvil)

Solo **3 entradas** más el movimiento:

| Entrada | Acción |
|---|---|
| Joystick o flechas a la izquierda | Moverse |
| Botón A | Saltar (mantener = salto más alto) |
| Botón B | **Tiempo**: tocar cambia de época y mantener rebobina |
| *Contextual* | Agarrar, empujar o hablar sucede automáticamente al acercarse (estilo Abe) |

Sin botón de ataque: los enemigos se vencen saltándoles encima, con el entorno o con la época (un enemigo de hielo se derrite en el presente cálido). Asistencias tipo Celeste: coyote time, buffer de salto, auto-agarre de bordes y un modo asistencia opcional.

---

## 4. Uso del celular (con moderación, estilo Astro Bot)

| Función | Uso propuesto |
|---|---|
| **Giroscopio** | Inclinar plataformas o péndulos y hacer rodar esferas en stages puntuales (siempre con una alternativa táctil) |
| **Rotar a vertical** | **Stages "Torre del Reloj"**: ascensos verticales o puzzles de engranajes en portrait. La rotación se anuncia como un evento ("¡la torre se alza!") |
| **Vibración háptica** | Tic-tac al acercarse a un secreto; pulso al cambiar de época |
| **Micrófono** (opcional) | Soplar para mover molinos o apagar velas en puzzles puntuales |
| **Hora real del dispositivo** | Easter egg: una puerta secreta que solo abre a medianoche, o un mundo de día y de noche según la hora real |

Regla: **nunca obligar** a usar el giroscopio o el micrófono en momentos de precisión.

---

## 5. Modos de juego

- **Historia (solo):** el personaje usa Épocas y, más adelante, Ecos.
- **Historia cooperativa (2P local), asimétrica:**
  - El **jugador 1 vive en el Presente** y el **jugador 2 en el Pasado**, en la misma pantalla con capas semitransparentes o en pantalla dividida horizontal.
  - Lo que el jugador 2 hace en el pasado cambia el mundo del jugador 1 en tiempo real (It Takes Two y Braid en uno).
  - Conexión: dos móviles por Wi-Fi local o Bluetooth, **o** un móvil con mando, **o** una tablet con controles para dos personas.
- **Versus (2P):**
  - *Carrera temporal*: los dos recorren el mismo stage y cada uno puede cambiar la época **del rival** un número limitado de veces.
  - *Contrarreloj contra fantasma*: compites con el eco de la mejor partida de tu amigo.
- **Desafíos:** caras B de cada mundo (remix difícil) y contrarreloj con medallas.

---

## 6. Estructura de mundos y stages

Propuesta: **6 mundos con 6 a 8 stages cada uno, más un jefe**. Cada mundo añade **una regla temporal nueva**.

| # | Mundo (época pasado → presente) | Regla nueva | Stage especial |
|---|---|---|---|
| 1 | Bosque: brote → bosque gigante | Cambio de época básico (plantas que crecen) | Tutorial integrado sin texto |
| 2 | Puerto: aldea → ciudad sumergida | Agua: subir y bajar el nivel según la época | Huida de un tsunami con scroll forzado (estilo Aladdin) |
| 3 | Fábrica de relojes | **Ecos** (grabar y repetir) | Torre vertical en portrait |
| 4 | Desierto: oasis → ruinas | Objetos fuera del tiempo (dorados) | Stage con giroscopio: dunas inclinables |
| 5 | Ciudad flotante | Enemigos que existen en ambas épocas a la vez | Persecución por los tejados |
| 6 | El Fin del Tiempo | Todo combinado y tiempo inestable (cambios automáticos) | Ascenso final |

**Anatomía de un stage (unos 3 a 5 minutos en móvil):**
1. Entrada segura con la mecánica presentada.
2. Práctica con un riesgo bajo.
3. Combinación con enemigos o plataformas.
4. Giro final, y después la meta.
5. 3 coleccionables escondidos (uno fácil, uno de exploración y uno de habilidad).

---

## 7. Jefes

Los jefes son **puzzles de tiempo** y no simples esponjas de daño:
- **Jefe 1, el Árbol Ancestral:** en el presente es invulnerable; en el pasado es un brote del que hay que quitar parásitos para debilitar la versión adulta.
- **Jefe 2, el Leviatán del puerto:** subes y bajas el nivel del agua cambiando de época para exponer sus puntos débiles.
- **Jefe 3, el Maestro Relojero:** copia tus ecos y los usa contra ti.
- **Jefe final, el Devorador de Horas:** existe en ambas épocas a la vez y cada fase invierte las reglas. En coop, cada jugador ataca su versión y deben sincronizarse.

---

## 8. Recompensas y progresión

| Recompensa | Cómo se obtiene | Para qué sirve |
|---|---|---|
| **Arena del tiempo** (moneda común) | Repartida por los niveles | Comprar cosméticos (sombreros, estelas, skins de época) |
| **Engranajes dorados** (3 por stage) | Exploración y habilidad | Desbloquean los mundos bonus y las caras B |
| **Ecos perdidos** (NPCs, estilo Abe) | Rescatarlos en cada mundo | Llenan el "pueblo base" y el número rescatado decide el **final bueno** |
| **Medallas de contrarreloj** | Bronce, plata y oro por tiempo | Retos para los jugadores expertos |
| **Repetición final** (estilo Meat Boy) | Al completar un stage | Muestra todos tus intentos a la vez; es divertido y fácil de compartir |

Hub central: **un pueblo o taller del reloj** que crece a medida que rescatas Ecos y que sirve de menú vivo.

---

## 9. Historia (dos premisas a elegir)

**Premisa 1, "La aprendiz del relojero":** una criatura que devora horas ha detenido el reloj que mantiene unidas las épocas. Una aprendiz descubre que puede saltar entre el pasado y el presente. En coop, el jugador 2 es **ella misma en el pasado**, y juntas deben reparar la línea temporal. Tono: fantasía cálida, emotiva y con humor.

**Premisa 2, "Abuelo y nieta":** la nieta (presente) encuentra el reloj de bolsillo de su abuelo, que la conecta con él cuando era niño (pasado). Cooperan a través del tiempo para evitar un desastre. Tono: aventura emotiva, con narración sin texto al estilo Limbo y Astro Bot.

---

## 10. Dirección técnica y de arte (preliminar)

- **Cámara:** perspectiva con un FOV bajo (casi ortográfica) que sigue al jugador lateralmente, con ligeros giros de profundidad en momentos clave (Castle of Illusion, Astro Bot).
- **Arte:** 3D low-poly estilizado, con colores saturados y fáciles de leer en pantalla pequeña. Cada época tiene su propia paleta (el pasado cálido y saturado; el presente frío o con vegetación).
- **Motor:** **Unity** (el más maduro para 3D en móvil, con buen soporte de giroscopio y hápticos) o **Godot 4** (gratuito y ligero, aunque su 3D en móvil es menos probado).
- **Rendimiento:** con dos versiones del escenario cargadas a la vez hay que diseñar con un presupuesto de polígonos ajustado.

---

## 11. Decisiones pendientes

1. ¿Núcleo "Dos épocas" (A), "Ecos" (B) o ambos?
2. ¿Coop en el mismo dispositivo o entre dos dispositivos?
3. ¿Premisa de historia 1, 2 u otra?
4. ¿Motor Unity o Godot?
5. ¿Tono visual: tierno y caricaturesco (Astro Bot, Castle of Illusion) u oscuro y atmosférico (Limbo)?
6. ¿Monetización: pago único, gratis con cosméticos, o sin definir?
