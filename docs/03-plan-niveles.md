# Plan de diseño de niveles

**La Aprendiz del Relojero** · v1 · 2026-12-06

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

## 5. Mundos siguientes (resumen; detalle cuando se diseñen)

| Mundo | Regla nueva (GDD) | Cómo se enseña |
|---|---|---|
| 2 · Puerto de las Mareas | Nivel del agua según la época | Stage 1: el agua alta del Presente tapa un camino que en el Pasado está seco. |
| 3 · Fábrica de Relojes | Ecos (grabar a la Lía del Pasado) | Stage 1: un botón que hay que mantener pisado mientras pasas por la puerta. |
| 4 · Desierto de Arena Lenta | Objetos fuera del tiempo (dorados) | Un objeto dorado que se queda igual en las dos épocas sirve de ancla. |
| 5 · Ciudad Flotante | Enemigos en las dos épocas | Primero un enemigo lento en un pasillo ancho; después en espacios estrechos. |
| 6 · El Fin del Tiempo | Cambios de época automáticos | Ritmo visible (un péndulo) antes de cada cambio. |

---

## 6. Lista de comprobación para cada stage nuevo

- [ ] Presenta como mucho **una** idea nueva, y primero en un sitio seguro.
- [ ] Hay un checkpoint antes de cada reto nuevo.
- [ ] Todo lo necesario para resolver un puzzle se puede **ver** antes de moverse (en una u otra época).
- [ ] Saltos +2 / huecos ≤ 2; nada encima de un salto del camino.
- [ ] 3 engranajes y 1 Eco perdido, en desvíos más difíciles que el camino.
- [ ] Tiene un test que lo recorre con saltos reales.
- [ ] Se probó en el teléfono con los controles táctiles.
