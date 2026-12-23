# Truco y póker — addon para WoW 3.3.5a

Jugá al **Truco argentino** (1 vs 1, sin Flor), en partidas amistosas a 30 puntos o clasificatorias a 15, contra otro jugador que tenga el addon. Desde la versión 1.4 también trae [póker](#póker) (Texas Hold'em, 1 vs 1).

## Descarga
**[⬇ Descargar Truco.zip](https://github.com/Gow2597/truco-wow/releases/latest/download/Truco.zip)** (última versión)

Usá ese enlace y no el botón verde "Code": ese baja todo el código fuente, no el addon listo para instalar.

## Instalación
1. Descomprimí `Truco.zip` y copiá la carpeta `Truco` dentro de `World of Warcraft\Interface\AddOns\`
   (tiene que quedar `Interface\AddOns\Truco\Truco.toc`).
2. Entrá al juego y verificá que "Truco" esté activado en la lista de AddOns.
3. Tu rival tiene que hacer lo mismo, con la misma versión.

Si actualizás desde una versión anterior, cerrá el juego y volvé a abrirlo: con `/reload` no se cargan los archivos nuevos.

## Si no sabés jugar
Escribí `/truco bot` y, cuando te toque, apretá **"¿Qué hago?"** (o `/truco consejo`). Te resalta una jugada y te explica por qué; después decidís vos. Funciona contra la máquina y contra otros jugadores, también en clasificatoria, y nunca usa las cartas del rival.

A la izquierda de la mesa está siempre a la vista el valor de cada carta, de la más fuerte a la más débil.

- **Objetivo:** llegar a 30 puntos (15 en clasificatoria). En las partidas a 30, los primeros 15 son "malas" y los otros 15, "buenas".
- **La mano:** cada uno recibe 3 cartas y se juegan de a una. Cada ronda de una carta es una *baza*; el que gana dos se lleva la mano. Un empate es una *parda*.
- **Qué carta gana:** no va por número. De mayor a menor: 1 de espadas, 1 de bastos, 7 de espadas, 7 de oro, los 3, los 2, los otros 1, 12, 11, 10, los otros 7, 6, 5 y 4.
- **Truco:** apostás a que ganás la mano. Vale 2 puntos en lugar de 1, y se puede subir a Retruco (3) y Vale Cuatro (4). El otro quiere o no quiere, y se puede mentir.
- **Envido:** otra apuesta, antes de jugar tu primera carta. Dos cartas del mismo palo suman sus números más 20 (10, 11 y 12 valen 0). El máximo es 33, con 7 y 6.
- **Mazo:** te rendís en esa mano.

## Cómo jugar
- `/truco invitar Nombre` (o `/truco Nombre`, o con el jugador en objetivo: `/truco invitar`).
- Al rival le aparece un cartel para aceptar. El que invita reparte.
- Hacé clic en una carta para jugarla; usá los botones para cantar Truco/Retruco/Vale Cuatro,
  Envido/Real Envido/Falta Envido, Quiero/No quiero o irte al mazo.
- `/truco clasificatoria Nombre` (o el botón "Clasificatoria", con el jugador en objetivo) invita a una clasificatoria.
- `/truco bot` (o el botón "Contra la máquina") juega contra la máquina, sin necesidad de otro jugador.
- `/truco mostrar` muestra u oculta la mesa, `/truco abandonar` deja la partida,
  `/truco stats` muestra tus ganadas y perdidas, `/truco sonido` activa o desactiva los sonidos.

Los dos jugadores tienen que estar en el mismo reino y la misma facción (se comunican por susurro de addon).

## Clasificatoria
- Se juega a 15 puntos, solo contra otra persona. Los dos necesitan la versión 1.3 o posterior.
- Las ganadas y perdidas se cuentan aparte de las amistosas (`/truco stats`).
- El que abandona, hace `/reload` o se desconecta pierde, y el otro gana.
- Cada uno guarda su registro en su PC: no hay un servidor que lo controle. Si el juego se cierra de golpe, esa derrota puede no anotarse.

## Póker
Texas Hold'em, 1 contra 1 y con fichas de mentira: no se apuesta oro ni nada del juego. Se abre con `/poker` o con el botón "Ir al póker". Los dos jugadores necesitan la versión 1.4 o posterior.

### Si no sabés jugar
Escribí `/poker bot` y, cuando te toque, apretá **"¿Qué hago?"**: te resalta una jugada, te prepara el monto y te explica por qué. A la izquierda están todas las jugadas, de la más fuerte a la más débil, con la tuya resaltada.

- **Objetivo:** quedarte con todas las fichas. Cada uno empieza con 1000.
- **La mano:** recibís 2 cartas que solo ves vos. En la mesa se van mostrando 5 para los dos: primero tres (*flop*), después una (*turn*) y otra (*river*). Tu jugada son las 5 mejores entre las 7.
- **Apuestas:** hay una ronda antes de las cartas de la mesa y otra después de cada paso. Podés *pasar* si nadie apostó, *igualar*, *subir* o *no ir* (perdés lo que ya pusiste). Se puede mentir: si el otro no va, ganás sin mostrar.
- **Ciegas:** son dos apuestas obligatorias al empezar cada mano, 10 y 20. Se van duplicando para que la partida termine.
- **Con todo:** apostás todas tus fichas. Si el otro tiene más, solo se juega lo que podés cubrir.

### Comandos
Los mismos que en el Truco, con `/poker`: `/poker Nombre`, `/poker clasificatoria Nombre`, `/poker bot`, `/poker consejo`, `/poker abandonar`, `/poker stats`, `/poker ayuda`. Si otro addon ya usa `/poker`, sirve `/truco poker bot`, etc.

### Reglas
- El que reparte cambia en cada mano, pone la ciega chica y habla primero antes del flop; después habla último.
- Las ciegas se duplican cada 10 manos; en clasificatoria, cada 5.
- La suba mínima es igual a la última suba (o a la ciega grande). No hay máximo.
- Si empatan, se divide el pozo; si sobra una ficha, es para el que no repartió.
- La clasificatoria funciona igual que la del Truco, con su propio registro de ganadas y perdidas.

## Reglas del Truco
- Baraja española de 40 cartas, jerarquía clásica (1 de espadas, 1 de bastos, 7 de espadas, 7 de oro, 3, 2, 1 falsos, 12, 11, 10, 7 falsos, 6, 5, 4).
- Envido solo en primera; "el envido está primero" (se puede responder un Truco con Envido).
- Envido no querido: lo acumulado antes del último canto (mínimo 1). Falta Envido: lo que le falta al que va ganando para llegar al final de la partida (30 o 15).
- Truco 2, Retruco 3, Vale Cuatro 4; solo sube quien aceptó el último canto.
- Pardas: define la baza siguiente; si todo es parda gana la mano.
- Irse al mazo en primera sin envido jugado le da 1 punto extra al rival.

## Qué probar en el juego
1. `/console scriptErrors 1` y `/reload`, para ver cualquier error.
2. `/truco bot`: que se vean las cartas y los fósforos, que los botones respondan y que suenen las jugadas.
3. Que el panel de valores se lea bien y se mueva junto con la mesa.
4. Con otro jugador: invitar y cancelar (se le cierra el cartel), invitar y rechazar, jugar una partida y abandonar otra.
5. Pedir un consejo contra otro jugador, desde las dos cuentas.
6. Una clasificatoria completa y otra en la que uno haga `/reload`: al otro se le termina en unos 15 segundos. Revisar `/truco stats` en los dos.

7. `/poker bot`: que se vean las cartas, que la barra y los atajos cambien el monto, y que los botones apuesten lo que dicen.
8. Una partida de póker con otro jugador y una clasificatoria, abandonando una de las dos.

## Texturas
Las cartas son dibujos propios. Se generan con `tools/generar.js` (`npm install` y `node generar.js` dentro de `tools`). La carpeta `tools` no hace falta para jugar.

## Licencia
[MIT](LICENSE): podés usarlo, modificarlo y compartirlo, manteniendo el aviso de autoría.
