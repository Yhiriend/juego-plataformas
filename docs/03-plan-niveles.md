# Plan de diseño de niveles

**La Aprendiz del Relojero** · v2 · 2026-12-07

Este documento fija cómo se enseña cada mecánica y cómo sube la dificultad de un stage al siguiente. Complementa al GDD (`02-gdd.md`), que define los mundos y las mecánicas.

---

## 1. Principios

1. **Una idea nueva por stage.** Cada stage presenta como mucho una mecánica nueva. El resto del stage repasa las anteriores o las combina.
2. **Enseñar, probar, girar, combinar.** Cada mecánica aparece en cuatro tiempos:
   - **Enseñar:** primera aparición en un sitio seguro (si fallas no mueres, o el checkpoint está al lado).
   - **Probar:** la misma idea con un poco de riesgo.
   - **Girar:** la idea usada de una forma inesperada.
   - **Combinar:** junto a otra mecánica, para que haya que pensar en las dos a la vez.
3. **Sin texto largo.** El título del stage da la única pista escrita (p. ej. *"En el Pasado, pulsa abajo sobre la semilla"*). Lo demás se aprende jugando.
4. **Cada puzzle tiene un "¡ajá!".** Si un reto solo se supera probando al azar, está mal diseñado. Antes de resolverlo, el jugador tiene que poder **ver** todo lo que necesita.
5. **El castigo es corto.** Hay un checkpoint antes de cada reto nuevo. Con vidas, el fallo devuelve al checkpoint; sin vidas, el stage empieza de nuevo.
6. **Lo opcional es más difícil que lo obligatorio.** Los 3 engranajes y el Eco perdido de cada stage piden más precisión o pensar más que el camino a la meta.

### Reglas técnicas de diseño (comprobadas en el teléfono y en los tests)
- Saltos de **+2 de alto** y huecos de **hasta 2** casillas. 3 es el máximo y en el teléfono es muy justo.
- **Nada encima de un salto del camino.** Una repisa sobre el sitio desde donde se salta hace que Lía se golpee la cabeza.
- **Ninguna copa de árbol encima de otra**, porque tapa el salto. Los árboles se hacen en escalera.
- Un botón que abre una puerta debe estar **a 3 casillas o más** de ella; si no, basta con pisarlo y correr.
- Cada stage tiene un test que lo recorre con saltos reales. Si un stage no se puede pasar en el test, no se publica.

---

## 2. Curva de dificultad

| Nivel de reto | Qué se le pide al jugador | Muertes esperadas (primera vez) |
|---|---|---|
| 1 · Aprender | Una acción a la vez, sin presión | 0–1 |
| 2 · Practicar | Encadenar dos acciones | 1–3 |
| 3 · Pensar | Planear antes de moverse (orden de los pasos) | 2–5 |
| 4 · Dominar | Planear y ejecutar con precisión o con tiempo | 4–8 |
| 5 · Examen | Todo lo aprendido en el mundo, sin ayuda | 5–10 |

---

## 3. Mundo 1 · Bosque del Brote (la escuela)

Objetivo del mundo: que al terminar el jugador domine **las Dos Épocas** y entienda que **lo que haces en el Pasado cambia el Presente**.

| # | Stage | Mecánica nueva | Qué aprende el jugador | Reto |
|---|---|---|---|---|
| 1 | **El brote** (tutorial) | Moverse, saltar, cambiar de época | Lo que es sólido en una época es fantasma en la otra. Muros del Presente que en el Pasado no están; puentes del Pasado que en el Presente no están. Checkpoints y engranajes. | 1 |
| 2 | **Zarzas y raíces** | Peligros de una sola época | Elegir la época **antes** de pisar. Cambiar de época en el aire. | 2 |
| 3 | **El roble hueco** (escalada) | Palanca y ascensor | Subir en vertical alternando épocas; activar algo y subirse a tiempo. | 2 |
| 4 | **Madriguera de raíces** (sombra) | Halo de luz (cenital) | Mantener = Pasado alrededor de Lía; tocar = destello. Explorar a oscuras. | 3 |
| 5 | **Lo que siembras** | Semillas y cajas | Causalidad: plantar en el Pasado crea un árbol en el Presente; una caja empujada en el Pasado sigue ahí en el Presente. | 3 |
| 6 | **El aserradero** | Botones y puertas, pila de cajas | Planear el orden: qué caja va a qué botón y cuál hace de escalón. | 3 |
| 7 | **El montacargas** (escalada) | Llevar una caja en el ascensor | Combinar caja + palanca + ascensor + botón de una época. | 4 |
| 8 | **¡Huye de la carcoma!** | Persecución | Ejecutar lo aprendido sin tiempo para pensar. | 4 |
| 9 | **El Árbol Ancestral** (jefe) | — | Examen: semillas en el Pasado, subir en el Presente, esquivar ataques. | 5 |

**El stage 1 es el tutorial completo de lo básico.** Su orden interno:
1. Correr y saltar un escalón (sin riesgo).
2. Un muro del Presente que no se puede saltar → cambiar al Pasado para cruzarlo (enseña ⌛).
3. Un puente del Pasado sobre un hoyo → volver al Pasado para cruzar.
4. Una escalera del Presente → combinar las dos épocas.
5. Plataformas alternas (Pasado, Presente, Pasado) sobre pinchos → cambiar de época en el aire.
6. Engranajes en sitios que piden un salto extra, y un Eco perdido en un desvío.

---

## 3b. Mundo 2 · Puerto de las Mareas

Pasado: una aldea de pescadores con el agua baja. Presente: la ciudad sumergida, con el agua alta. Objetivo del mundo: que el jugador use **el nivel del agua** como herramienta. El agua alta del Presente es un **ascensor** (nadando se sube a donde no llega un salto) y a la vez una **barrera** (un túnel inundado no se cruza sin aire). El agua baja del Pasado deja caminar por el fondo.

**Reglas del agua** (`@agua <presente> <pasado>`: altura de la superficie en cada época):
- **Nadar:** mantener ▲ sube; al llegar a la superficie, Lía sale de un salto corto: los pies llegan a ~2 sobre el agua, así que alcanza repisas hasta **+1,5 sobre el agua**. Abajo bucea rápido. Sin tocar nada, se hunde despacio.
- **Barriles** (`B`; varios seguidos = una balsa): flotan con la tabla 0,3 sobre el agua de la época, o se apoyan en el suelo si el agua está más baja. Al cambiar de época suben o bajan (solo en vertical) y llevan a Lía encima. Desde un barril se salta un salto entero: repisas hasta **+2,5 sobre el agua**.
- **Medusas** (`m`; varias seguidas = una, en su centro): peligro del Presente que flota en el agua. En rejilla cada 2 casillas, no dejan nadar; dejar libre la columna de cada balsa y 1 casilla a cada lado.
- **Aliento:** con la cabeza bajo el agua aguanta **5 s** (burbujas sobre la cabeza; rojas al final). Nadando a 4,5 casillas/s, un tramo sumergido de **más de ~20 casillas** no se cruza.
- **Marca de la otra época:** una línea discontinua muestra hasta dónde llegará el agua al cambiar de época.
- Cambiar de época bajo el agua del Presente al Pasado te deja caer al fondo seco; al revés, te deja bajo el agua (cuenta el aliento).

| # | Stage | Mecánica nueva | Qué aprende el jugador | Reto | Estado |
|---|---|---|---|---|---|
| 1 | **La marea** | Agua según la época, nadar, aliento | 1) Del muelle a la repisa solo se llega nadando en el Presente. 2) Un túnel de 30 casillas está inundado en el Presente (te ahogas) y seco en el Pasado; al salir, el pozo solo se sube con el agua del Presente. 3) Una poza de pinchos: en el Pasado es un foso; en el Presente se nada por encima y se bucea bajo un muro hundido (pegada a su base, por encima de los pinchos). Eco: salir del agua de un salto y cambiar al Pasado en lo alto para aterrizar en una repisa del Pasado. | 1 | ✅ Hecho (`w2_1_marea.txt`, test `tests/w2_1_test.gd`) |
| 2 | **Barriles a flote** | Barriles que flotan en la superficie de la época; medusas | 1) Desde el barril se llega a una repisa que saliendo del agua no se alcanza. 2) Puente de balsas sobre medusas: en el Presente flotan todas a ras del agua; en el Pasado cada una se queda a otra altura (sobre pilares o en el fondo, con zarzas). 3) Ascensor de marea: las medusas no dejan nadar hasta la balsa, así que se sube a ella en el Pasado (fondo seco) y se cambia al Presente. Eco: bajar con una balsa en el Pasado entre las medusas y volver a subir con ella. | 2 | ✅ Hecho (`w2_2_barriles.txt`, test `tests/w2_2_test.gd`) |
| 3 | **El faro** (escalada) | Escalada con agua | Empieza en el sótano seco del Pasado (`@empieza pasado`). 1) Escalones del Pasado hasta una ventana; en el Presente el pozo izquierdo ahoga (techo cerrado) y la ventana tiene medusa. Al otro lado, cambiar al Presente y subir nadando a la repisa. 2) Escalera de caracol con escalones de cada época (cambiar en el aire). 3) Ascensor del faro: la palanca solo se mueve en el Pasado; arriba, el último escalón es del Presente. Eco: en el fondo del pozo derecho (bajar en el Pasado, subir nadando en el Presente con 5 s de aire). | 2 | ✅ Hecho (`w2_3_faro.txt`, test `tests/w2_3_test.gd`) |
| 4 | **Las bodegas** (sombra) | Laberinto cenital inundado | Casillas de agua `~` del Presente: sin luz se va más despacio y se gasta el aire (4 s); el halo (el Pasado) seca el agua alrededor y deja respirar (lleno en 1 s). Pero los muros del Pasado solo se cruzan a oscuras: aguantando el aire. 1) Pasillo inundado demasiado largo para una bocanada; el engranaje, tras un muro del Pasado bajo el agua (respirar al otro lado, apagar antes de volver). 2) Rejas en el agua y una sombra en una cámara seca con el engranaje; el Eco tras una reja inundada, junto al farol de la sala 3. 3) Pasillo de agua con dos muros del Pasado y un farol a mitad; el engranaje, al fondo de un pasillo seco con una sombra. | 3 | ✅ Hecho (`w2_4_bodegas.txt`, test `tests/w2_4_test.gd`) |
| 5 | **Las esclusas** | Compuertas (`@esclusa_<q\|w\|e> col0 col1`) | Su palanca cierra la esclusa y, cerrada, guarda el agua de la época en que se cerró; la palanca la vuelve a abrir (deshacer). 1) Cerrarla en el Presente (agua alta) y nadar en el Pasado hasta un escalón del Pasado; cerrada en el Pasado no sirve. 2) Un túnel largo, inundado en el Presente (ahoga) y con un muro del Pasado: cerrar en el Pasado (palanca en el fondo, seca) y cruzar en el Presente. Eco en un nicho que solo se alcanza nadando con la esclusa abierta. 3) Balsa: cerrar la esclusa con el agua alta desde el bloque de la palanca, subir a la balsa y saltar a la meta en el Pasado (en el Presente tiene pinchos). | 3 | ✅ Hecho (`w2_5_esclusas.txt`, test `tests/w2_5_test.gd`) |
| 6 | **Corrientes** | Corrientes (`> <` Presente, `) (` Pasado) y surtidores (`A` Presente, `U` Pasado) | Empujan a 8 (se nada a 4,5: no se nada en contra) y solo existen en su época: cambiar de época para salir de una. Los surtidores suben dentro y fuera del agua. 1) Túnel de 20 casillas bajo el agua en las dos épocas: solo la corriente del Presente lo cruza a tiempo, y un surtidor sube a la salida. 2) Piscina bajo un techo con tramos alternos de corriente de cada época (con una columna neutra entre tramos): en cada tramo, la otra época. 3) En el Presente una corriente te empuja contra la pared (y te ahogas si no cambias); en el Pasado el surtidor sube a la meta. Eco: en un nicho junto al surtidor (pegarse a la pared al subir). | 4 | ✅ Hecho (`w2_6_corrientes.txt`, test `tests/w2_6_test.gd`) |
| 7 | **¡El tsunami!** | Persecución (`@persecucion 5.5 ola`) | La ola (5,5) persigue a Lía: corriendo (7) se le saca ventaja, nadando (4,5) se pierde, y en el Presente los muelles están inundados. Así que se corre en el Pasado y se nada en el Presente solo donde hace falta, con corrientes y surtidores que van más rápido que la ola. 1) Muelle y canal con zarzas del Pasado: cruzarlo con la corriente del Presente. 2) Peligros del Presente en el muelle (correr en el Pasado), un muro del Pasado (nadar un tramo en el Presente) y el surtidor del Presente al espigón. 3) Dársena: corriente del Presente sobre zarzas del Pasado; engranaje en la zambullida y Eco en el fondo. 4) Último muelle con peligros del Presente. El test lo hace todo con 4,8 casillas de ventaja mínima. | 4 | ✅ Hecho (`w2_7_tsunami.txt`, test `tests/w2_7_test.gd`) |
| 8 | **El Leviatán** (jefe) | — (`@jefe leviatan`) | Cuatro agallas (`K`) acorazadas mientras están bajo el agua de la época; se rompen al tocarlas al aire. Dos están entre las dos aguas: nadar hasta ellas en el Presente y cambiar al Pasado (el agua baja y quedan al aire; una, rodeada de medusas, se alcanza desde arriba). Las otras dos, por encima del agua del Presente: saltando desde el agua y desde una balsa. Ataca con coletazos desde el fondo donde está Lía (remolino de aviso, en las dos épocas), cada vez más seguidos. | 5 | ✅ Hecho (`w2_jefe.txt`, test `tests/w2_jefe_test.gd`) |

## 3c. Mundo 3 · Fábrica de Relojes

Una fábrica de relojes: engranajes, prensas y cintas. Objetivo del mundo: que el jugador use **sus ecos** (`@ecos`) como una segunda Lía. Se abre al vencer al Leviatán.

**Reglas del eco:**
- **Grabar:** mantener ⌛ (más de 0,28 s) graba hasta **5 s**; al soltar, el eco repite lo grabado en bucle (aparece en el punto de partida, 0,35 s quieto; al acabar, 0,7 s y vuelve a empezar). Solo hay un eco: grabar otro sustituye al anterior.
- **Botones:** el eco pisa los botones compartidos (`q w e`) y solo los de **la época en que se grabó** (`1 2 3` del Pasado, `4 5 6` del Presente). Las puertas se cierran 0,25 s después de soltar el botón.
- **Plataforma:** el eco es sólido; Lía puede ponerse de pie en su cabeza (1,5 sobre el suelo).
- **Diseño:** una puerta debe estar a más de ~3 casillas del botón, para que sola no se llegue a tiempo. Grabarse quieta junto a algo y apartarse al final (si el eco empieza donde está Lía, la empuja).

| # | Stage | Mecánica nueva | Qué aprende el jugador | Reto | Estado |
|---|---|---|---|---|---|
| 1 | **El primer eco** | Grabar un eco | 1) Un botón y una puerta lejos: sola no se llega; grabarse pisando el botón y cruzar mientras el eco lo pisa. 2) El botón aún más lejos y engranajes en dos plataformas: grabarse más rato. 3) Un botón del Pasado y zarzas del Pasado: grabarse en el Pasado y cruzar en el Presente (un eco del Presente no sirve). Eco: sobre un pilar, subiéndose a la cabeza del propio eco. | 1 | ✅ Hecho (`w3_1_eco.txt`, test `tests/w3_1_test.gd`) |
| 2 | **Subirse al eco** | Eco como plataforma | Sola, el salto sube 3,2; desde la cabeza del eco, 1,5 más. 1) Un muro de 4: grabarse quieta al pie y apartarse. 2) Un muro de 6: el eco al pie no basta, tiene que estar de pie en el escalón. 3) Un solo eco para dos cosas: primero escalón junto al muro y después pisa el botón de la puerta, que está detrás del muro. Eco: en una repisa alta, con el eco en el escalón de abajo. | 2 | ✅ Hecho (`w3_2_subirse.txt`, test `tests/w3_2_test.gd`) |
| 3 | **El eco del Pasado** | Grabar en una época, aprovecharlo en la otra | El eco repite su camino en las dos épocas: grabado en el Pasado sobre suelo del Pasado, en el Presente sigue en el aire. 1) Foso de 7 con puente y muro del Pasado: grabarse en medio del puente (y volver), y en el Presente saltar a su cabeza (engranaje encima). 2) Plataforma del Pasado: en el Presente su eco es el escalón hasta una repisa del Presente. 3) Foso de 10: grabarse en el Pasado cruzando el puente y volviendo; en el Presente se cruza montada en el eco. Eco: saltar desde el eco en marcha (avanzando con él) y volver a caer en su cabeza. | 2 | ✅ Hecho (`w3_3_pasado.txt`, test `tests/w3_3_test.gd`) |
| 4 | **La torre de engranajes** (escalada) | Ascensor de botón con eco | Un ascensor solo se mueve mientras su botón está pisado (tiembla 1 s antes). 1) El ascensor está arriba y **baja** con el botón, que está en la otra punta: sola, cuando llegas ya ha vuelto a subir. Grabarse pisándolo un rato y apartándose: el eco lo tiene abajo mientras llegas y, al apartarse, te sube (recorrido de 5: bajar y subir caben en el bucle del eco). 2) Muro de 4 desde la cabeza del eco. 3) Plataforma del Pasado: en el Presente su eco es el escalón a la repisa del Presente. 4) La cima: un eco para dos cosas (escalón junto al bloque y botón de la puerta). Eco: hace falta un eco de pie en lo alto del bloque: grabarse subiendo con la ayuda del eco anterior (mientras se graba, el viejo sigue ahí). | 3 | ✅ Hecho (`w3_4_torre.txt`, test `tests/w3_4_test.gd`) |
| 5 | **La sala de máquinas** (cenital) | Ecos en vista cenital: botones y rejas | Con `@ecos` no hay halo: ⌛ graba. 1) Un botón tras un tabique y la reja en la otra punta: grabarse pisándolo. 2) Dos rejas seguidas y un solo eco: grabarse pisando q y después w, y cruzar cada reja a su tiempo. 3) El botón e está dentro de un armario cuya reja abre w: con un eco en w, grabarse yendo de w a e (el viejo sigue mientras grabas); salir cuando el eco vuelve a w y cruzar la reja E cuando llega a e. Eco: tras otra reja E. | 3 | ✅ Hecho (`w3_5_maquinas.txt`, test `tests/w3_5_test.gd`) |
| 6 | **Las prensas** | Prensas con ritmo (`0` sin botón, `7 8 9` del canal q w e; `@compas`, `@prensa_paso`) | Tiemblan, bajan de golpe, esperan 0,5 s y suben despacio; aplastan al bajar y, si te suben encima, contra la viga. 1) Prensas sueltas con huecos seguros: pasar al ritmo; engranaje en un hoyo bajo una prensa. 2) Una ola de 10 prensas que viene hacia ti: sola no se cruza en ninguna fase (comprobado); el eco en q las sube. 3) Un eco para dos cosas: w sostiene las prensas y después e abre la puerta. Eco: subirse a una prensa alta cuando está abajo, dejar que te suba y saltar a la repisa. | 4 | ✅ Hecho (`w3_6_prensas.txt`, test `tests/w3_6_test.gd`) |
| 7 | **¡La cadena de montaje!** | Persecución (`@persecucion 3.0 cadena`) y cintas (`}` derecha, `{` izquierda) | La cadena retrocede a 9 casillas en cada bandera. 1) Cintas a favor y en contra. 2) Botón lejos de la puerta: con el eco se cruza corriendo. 3) Eco como escalón al pie de un muro, sobre una cinta que empuja hacia él; Eco perdido en la repisa. 4) Un eco para dos cosas: escalón y botón w. | 4 | ✅ Hecho (`w3_7_cadena.txt`, test `tests/w3_7_test.gd`) |
| 8 | **El Maestro Relojero** (jefe) | `@jefe relojero` (`K` muelles, `F` cara) | Copia los ecos de Lía: una copia de cuerda recorre el camino del eco 1,5 s después y mata (su cabeza es más baja: de pie sobre el eco no te toca). Deja caer engranajes donde estás (sombra de aviso, caen hasta lo primero sólido; más seguidos por muelle roto). 3 muelles, ninguno al alcance sin el eco: 1) desde la cabeza del eco; 2) un eco para dos cosas: escalón al andamio y después pisa q (abre la jaula); al soltar hay que volver corriendo antes de que el eco eche a andar; 3) eco de pie en la torre. | 5 | ✅ Hecho (`w3_jefe.txt`, test `tests/w3_jefe_test.gd`) |

---

## 4. Mundo bonus · Ruinas del Bromista (trampas)

Un mundo de **trampas que se esconden**, al estilo de los plataformas "troll": suelos que se caen, bloques invisibles, pinchos que salen de golpe, bloques que caen del techo y una meta que huye. Los stages, los mapas y las trampas son propios.

**El giro de este juego: el Pasado delata las trampas.** En el Presente las ruinas se ven inocentes; en el Pasado, cuando las trampas aún se estaban construyendo, se ven tal como son. Así las trampas no son solo prueba y error: el jugador que mira en el Pasado antes de avanzar las descubre. La primera vez sorprenden; desde la segunda se convierten en un puzzle de observación.

- **Se abre** al completar *Zarzas y raíces* (el jugador ya sabe cambiar de época).
- **Vidas:** 5 por stage (`@vidas 5`), porque morir por sorpresa es parte del género.
- **Checkpoints** muy seguidos: antes de cada trampa nueva.

### Trampas

| Carácter | Trampa | En el Presente | En el Pasado | Cómo funciona |
|---|---|---|---|---|
| `v` | **Suelo que se desmorona** | Bloque normal | Bloque agrietado (rojizo) | Al pisarlo tiembla 0,35 s y cae. Vuelve a los 3 s. |
| `f` | **Suelo falso** | Bloque normal | Contorno rojo transparente | No tiene colisión: se atraviesa. |
| `h` | **Bloque escondido** | No se ve | Contorno tenue | Aparece al golpearlo desde abajo con la cabeza. Luego es un bloque sólido (sirve de escalón). |
| `!` | **Pinchos que saltan** | Suelo liso | Pinchos visibles | Salen al acercarse Lía y se esconden a los 1,2 s. Tardan 1 s en rearmarse: se pueden provocar y cruzar después. |
| `V` | **Bloque que cae** | Bloque normal | Columna roja que marca su caída | Cae al pasar Lía por debajo. Aplasta, pero al caer se queda como bloque: sirve de escalón y **pisa botones**. |
| `X` | **Meta que huye** | Igual que la meta | Meta gris, agrietada | Al acercarse, sale volando hasta la meta de verdad `G`, que hasta entonces no se ve. |

### Stages

| # | Stage | Trampa nueva | Puzzle / reto principal | Reto |
|---|---|---|---|---|
| 1 | **Suelo de confianza** | `v`, `f` | Enseña a mirar en el Pasado: el primer suelo falso está sobre un hoyo poco profundo (no mata). Después, un pasillo de suelos que se desmoronan sobre pinchos que obliga a no parar. | 2 |
| 2 | **Lo que no se ve** | `h` | Un salto sobre un foso con un bloque escondido que te corta el salto (la sorpresa). Después, una repisa inalcanzable: hay que descubrir una escalera de bloques escondidos golpeándolos desde abajo, en el orden correcto. | 3 |
| 3 | **Pinchos impacientes** | `!` | Provocar los pinchos, retroceder y cruzar en la ventana de 1 s. Un pasillo con dos grupos de pinchos obliga a provocarlos por separado. | 3 |
| 4 | **Cuidado arriba** | `V` | Un bloque que cae se usa a propósito: hay que hacerlo caer **sobre un botón** para abrir una puerta, y otro sirve de escalón para subir una pared. | 4 |
| 5 | **La broma final** | `X` | Examen: todas las trampas, más cajas, botones de una época y la meta que huye hasta lo alto. | 5 |

Cada stage tiene 3 engranajes y un Eco perdido.

---

## 5. Torre del Reloj · los mundos de prueba

El Mundo 1 es una escuela: cada stage enseña una cosa y es fácil a propósito. Falta un sitio donde se **demuestre** lo aprendido. La Torre del Reloj es ese sitio: un mundo de retos sin mecánicas nuevas, en el que cada stage pide pensar **y** ejecutar.

### 5.1 Estructura
- **Un piso de la Torre por mundo.** El Piso 1 (*Pruebas del Bosque*) se abre al vencer al Árbol Ancestral. Cada mundo siguiente añade un piso que se abre al vencer a su jefe.
- **Cada piso tiene 10 stages:** 6 laterales, 3 **laberintos cenitales** intercalados (stages 2, 5 y 8) y un Guardián al final.
- **Ritmo:** lateral → laberinto → lateral → lateral → laberinto… Así el jugador alterna "ejecutar" (lateral) y "orientarse y planear" (laberinto), y ningún tipo de reto cansa.

### 5.2 Reglas de diseño de un stage de prueba
Son las de §1, con estos cambios:

1. **Ninguna mecánica nueva.** Solo se combinan las del mundo que se pone a prueba, **al menos dos a la vez** en cada sala.
2. **Tres salas por stage**, cada una con un "¡ajá!" y una ejecución exigente, y un checkpoint al empezar cada sala (no dentro).
3. **Sin pistas.** El título solo da el nombre, no dice qué hacer.
4. **El orden importa.** Al menos una sala por stage tiene una solución "obvia" que no funciona: hacer las cosas en otro orden, o en la otra época, deja el puzzle sin salida. Para que no sea una trampa injusta, **siempre hay forma de deshacer** (la caja vuelve a su sitio al caer al foso, la semilla se puede replantar, o hay una salida para reintentar la sala).
5. **Reto 4 o 5** de la curva de §2. Muertes esperadas la primera vez: 4–10.
6. **Engranajes de maestría:** uno por sala, y cada uno pide hacer la sala "bien" (más rápido, sin tocar un botón, en una sola época, etc.).
7. **Sello del Relojero** (opcional, para rejugar): terminar el stage sin morir y por debajo de un tiempo objetivo. Se muestra en el menú del mundo.

### 5.3 Laberintos cenitales
Los laberintos usan la vista cenital del stage de sombra, pero el reto es **orientarse a oscuras y administrar la luz**, no esquivar sombras.

| Elemento | En el mapa | Qué exige |
|---|---|---|
| Rejas del Presente | `n` | Abrirlas con el halo encendido. Cuesta energía. |
| Muros del Pasado | `p` | Cruzarlos **con la luz apagada**, a oscuras y con las sombras cerca. |
| Puentes sobre el abismo | `=` sobre `_` | Mantener el halo todo el cruce. Si te quedas sin energía, te caes. |
| Faroles | `L` | El único sitio donde se recarga. Hay pocos y deciden la ruta. |
| Sombras | `E` | Castigan quedarse a oscuras. Se ahuyentan con el destello. |

**Reglas técnicas de los laberintos:**
- Tamaño de 31×17 a 39×21 casillas. A oscuras solo se ven unas 2 casillas alrededor de Lía, así que el mapa entero nunca se ve de golpe.
- **Exigir la mecánica:** sin el halo no se llega a la meta. Si el laberinto tiene muros del Pasado, tampoco se llega sin apagar la luz.
- **La energía decide la ruta, pero con margen:** con un gasto de 4 por casilla (el máximo real), el mejor camino debe llegar a la meta con al menos 25 de energía de sobra.
- Una reja o un puente nunca está pegado a un muro del Pasado: entre ellos debe haber una casilla normal para apagar o encender la luz.
- Los 3 engranajes y el Eco perdido van en **callejones sin salida**; el Eco, además, detrás de una reja o de un muro del Pasado.
- Ninguna sombra empieza a menos de 5 casillas del inicio ni de un farol.
- `tests/maze_test.gd` comprueba todo esto sobre el mapa y carga el stage.

### 5.4 Piso 1 · Pruebas del Bosque

Pone a prueba: las Dos Épocas, los peligros de una época, la palanca y el ascensor, el halo, las semillas, las cajas, los botones de época y la persecución.

| # | Stage | Tipo | Combina | El reto (las 3 salas) | Reto | Estado |
|---|---|---|---|---|---|---|
| T1 | **El péndulo de espinas** | Lateral | Épocas en el aire + peligros de una época | 1) *Espinas colgantes:* una columna de espinas en cada foso. Hay que cruzarla en la época en que no existe y, en dos de los cinco saltos, volver a cambiar antes de aterrizar (doble cambio en un salto). 2) *El pasillo de lectura:* un túnel de techo bajo (no se puede saltar) con espinas de las dos épocas en el suelo; se cambia de época en los huecos, y los dos últimos huecos son de una sola casilla. Un agujero en el techo lleva a una cámara con un engranaje y el Eco. 3) *La subida del péndulo:* las espinas son de la época de la repisa a la que vas, así que hay que cambiar tarde, ya pasada la columna. | 4 | ✅ Hecho (`t1_pendulo.txt`, test `tests/t1_test.gd`) |
| T2 | **Laberinto: las rejas** | Cenital | Halo + energía + oscuridad | La meta está tras unas rejas del Presente. El atajo (un pasillo de rejas) cuesta energía; el camino largo cuesta tiempo y sombras. El Eco está tras una reja en un callejón. | 4 | ✅ Hecho (`t2_lab_rejas.txt`) |
| T3 | **La raíz equivocada** | Lateral | Semillas + cajas + **arrancar brotes** | Nueva regla: en el Pasado, pulsar abajo sobre una semilla plantada la arranca (el árbol desaparece del Presente). 1) Sala 1: la copa alta del árbol es la única escalera al estante de la caja; hay que empujarla en el Pasado hasta el botón del Presente que abre la puerta. 2) Sala 2: la caja tiene que cruzar la rendija de espinas antes de plantar; si plantas primero, la copa tapa el salto y la caja se queda atrás (una caja que cae en espinas vuelve a su origen). 3) Sala 3: la semilla A sirve de escalera para subir al saliente, pero la copa de la semilla B tapa el túnel hacia la meta: hay que volver al Pasado y arrancar B. | 3 | ✅ Hecho (`t3_raiz.txt`, test `tests/t3_test.gd`) |
| T4 | **El montacargas sin red** | Lateral (escalada) | Palanca + ascensor + épocas | Escalada de 3 tramos sobre un foso de pinchos. En los huecos de los ascensores cuelgan zarzas de una época: hay que cambiar de época **sobre el ascensor en marcha**, y en las filas mixtas (`xzx`, `zxx`, `zzx`) además colocarse en el lado bueno. 1) Palanca normal y 3 filas alternas. 2) **Palanca solo del Pasado** en lo alto de un pilar al que se sube por un escalón del Presente; tras moverla hay que volver al Presente para caer al ascensor a través de una zarza del Pasado. 3) Puente del Pasado hasta una isla con la **palanca solo del Presente**; filas a 3 casillas (cambios seguidos). Engranajes: saltando desde el ascensor en marcha a repisas laterales. Eco: repisa del Pasado sobre el hueco 2. 5 vidas; al morir, palancas y ascensores vuelven a su sitio. | 4 | ✅ Hecho (`t4_montacargas.txt`, test `tests/t4_test.gd`) |
| T5 | **Laberinto: puentes en la oscuridad** | Cenital | Puentes con luz + muros del Pasado a oscuras | El abismo divide el laberinto. Se cruza un muro del Pasado a oscuras con sombras al lado, después un puente corto con luz, y la meta está en un islote al que se llega por un puente largo en zigzag que sale junto a un farol. | 4 | ✅ Hecho (`t5_lab_puentes.txt`) |
| T6 | **Pesos y contrapesos** | Lateral | Cajas + botones de época + pila de cajas | 1) *Tres botones, dos cajas:* la salida (Q y W) está lejos de sus botones, así que las dos cajas tienen que sostenerlos. Una va a `q`; la otra se deja sobre la trampilla `E` y cae al botón `w` de la cámara de abajo cuando tú pisas un momento el botón del Presente que la abre (tú eres el tercer peso). 2) *La pila:* las dos cajas se empujan en el Pasado por un túnel de techo bajo hasta una ranura de 2 de hondo. Sobre una caja sola te alcanza la zarza del Presente (de pie) o la del Pasado (al saltar); solo sobre la pila y en el Presente se sube a la repisa. 3) *El hueco:* la caja cae de una losa, cruza un puente del Pasado sobre zarzas del Presente y hay que pararla sobre el botón `e` justo antes del foso; si cae, vuelve a la losa. Engranajes: saltando desde una caja (uno por sala). Eco: en el foso, solo en el Presente. | 5 | ✅ Hecho (`t6_pesos.txt`, test `tests/t6_test.gd`) |
| T7 | **La carcoma sube** | Lateral (persecución vertical) | Persecución + épocas + ascensor | La carcoma sube desde abajo como un suelo (`@persecucion 1.7 arriba`). 1) *Escalera de épocas:* cinco peldaños en diagonal que alternan Pasado y Presente: se cambia de época en cada salto, en el aire. 2) *El ascensor:* la palanca está al final del último peldaño; se mueve al pasar, sin pararse, y se salta al ascensor junto a la pared, con zarzas de una época en el hueco. El engranaje y el Eco piden colocarse a un lado u otro del ascensor entre dos filas. 3) *Zarzas encima:* plataformas con zarzas del Presente (aterrizar en el Pasado) y del Pasado (aterrizar en el Presente). 5 vidas. | 5 | ✅ Hecho (`t7_carcoma.txt`, test `tests/t7_test.gd`) |
| T8 | **Laberinto: el corazón de la torre** | Cenital (examen) | Todo lo cenital | Rejas para pasar de la zona de salida al centro, muros del Pasado custodiados por sombras y una bolsa cerrada con el último farol, del que sale un puente de 17 casillas en zigzag con la energía justa. | 5 | ✅ Hecho (`t8_lab_corazon.txt`) |
| T9 | **El último engranaje** | Lateral | Trampas que delata el Pasado + épocas | El regreso del Bromista, ahora "en serio". 1) *El puente de mentira:* sobre un foso de pinchos, un puente que mezcla suelo falso, suelo que se desmorona, pinchos que saltan y tramos de una sola época: hay que cruzarlo corriendo y cambiando de época sobre la marcha (el Pasado delata las trampas, pero también quita los tramos del Presente). 2) *El bloque que cae:* un bloque cae sobre el botón q que abre la puerta; bajo él hay zarzas del Presente, así que solo se pasa por debajo en el Pasado y sin pararse, o te aplasta. Pisar tú el botón no basta: la puerta se cierra antes de llegar. 3) *La meta que huye:* la meta sale volando a lo alto de una escalada en zigzag con un bloque escondido (golpearlo desde abajo), suelos que se desmoronan y peldaños de las dos épocas. El Eco espera tras dos bloques escondidos. *Cambio sobre el plan:* "usar el bloque como escalón en la otra época" no cabía con el margen de salto (3,2), así que el bloque se usa como peso sobre el botón. 5 vidas. | 5 | ✅ Hecho (`t9_ultimo.txt`, test `tests/t9_test.gd`) |
| G1 | **Guardián: el Autómata del Péndulo** | Lateral (jefe) | Todo el Bosque | Un autómata cuyo péndulo larguísimo barre el escenario: el brazo es una barra casi vertical que cruza de lado a lado, y la bola pasa baja (por el suelo se pasa por debajo, pero no se puede saltar a su paso). En el Pasado el autómata está en construcción y no ataca: el péndulo se ve en fantasma para saber cuándo volver. Para vencerlo hay que poner sus 3 frenos: una caja sobre cada botón del Presente (tu peso no basta). En cada freno se planta en el Pasado una semilla, se trepa por las copas en el Presente entre dos pasadas del péndulo y se empuja la caja en el Pasado para que caiga al freno. 1) *Izquierda:* cuatro saltos seguidos por las copas, sobre zarzas del Pasado (cambiar de época en una copa te tira a ellas). 2) *Derecha:* copa, andamio del Pasado y copa, con cambios de época en el aire; en el andamio se descansa. 3) *Centro:* una columna que alterna copas y andamios, por donde el brazo cruza en cada vaivén; hay que cambiar en lo alto del salto para no darse con el andamio de encima. Cada freno acelera el péndulo (6 → 5 → 4,5 s por vaivén). 5 vidas, sin engranajes ni Eco (como el jefe del Mundo 1). | 5 | ✅ Hecho (`g1_automata.txt`, test `tests/g1_test.gd`) |

### 5.5 Pisos siguientes (uno por mundo)
Cada piso tiene la misma estructura (6 laterales, 3 laberintos y un Guardián) y combina lo del mundo nuevo con todo lo anterior. Sus laberintos añaden la mecánica del mundo a la vista cenital:

| Piso | Se abre al vencer | Laberintos (cenital) |
|---|---|---|
| 2 · Pruebas del Puerto | Mundo 2 | El agua sube y baja según la época: con el halo, las zonas inundadas del Presente se secan. |
| 3 · Pruebas de la Fábrica | Mundo 3 | Grabar un eco que sostenga una reja abierta mientras cruzas por otro lado. |
| 4 · Pruebas del Desierto | Mundo 4 | Objetos dorados (fuera del tiempo) como faros fijos en el laberinto. |
| 5 · Pruebas de la Ciudad | Mundo 5 | Sombras distintas en cada época: la luz ahuyenta a unas y despierta a otras. |
| 6 · La cima | Mundo 6 | El halo cambia solo a ritmo de péndulo: hay que moverse al compás. |

### 5.6 Laberintos fuera de la Torre
Para que la vista cenital no quede solo en la Torre, **cada mundo de la campaña lleva también un stage de laberinto propio** (en el Mundo 1 lo cumple *Madriguera de raíces*). Va en la segunda mitad del mundo y es de reto 3: enseña la versión cenital de la mecánica del mundo antes de que la Torre la ponga a prueba.

---

## 6. Mundos siguientes (resumen; detalle cuando se diseñen)

| Mundo | Regla nueva (GDD) | Cómo se enseña |
|---|---|---|
| 2 · Puerto de las Mareas | Nivel del agua según la época | Ver §3b. |
| 3 · Fábrica de Relojes | Ecos (grabar a la Lía del Pasado) | Ver §3c. |
| 4 · Desierto de Arena Lenta | Objetos fuera del tiempo (dorados) | Un objeto dorado que se queda igual en las dos épocas sirve de ancla. |
| 5 · Ciudad Flotante | Enemigos en las dos épocas | Primero un enemigo lento en un pasillo ancho; después en espacios estrechos. |
| 6 · El Fin del Tiempo | Cambios de época automáticos | Ritmo visible (un péndulo) antes de cada cambio. |

---

## 7. Lista de comprobación para cada stage nuevo

- [ ] Presenta como mucho **una** idea nueva, y primero en un sitio seguro.
- [ ] Hay un checkpoint antes de cada reto nuevo.
- [ ] Todo lo necesario para resolver un puzzle se puede **ver** antes de moverse (en una u otra época).
- [ ] Saltos +2 / huecos ≤ 2; nada encima de un salto del camino.
- [ ] 3 engranajes y 1 Eco perdido, en desvíos más difíciles que el camino.
- [ ] Tiene un test que lo recorre con saltos reales.
- [ ] Se probó en el teléfono con los controles táctiles.
