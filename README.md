# Truco — addon para WoW 3.3.5a

Jugá al **Truco argentino** (1 vs 1, a 30 puntos, sin Flor) contra otro jugador que tenga el addon.

## Descarga
**[⬇ Descargar Truco.zip](https://github.com/Javi2597/truco-wow/releases/latest/download/Truco.zip)** (última versión)

Usá ese enlace y no el botón verde "Code": ese baja todo el código fuente, no el addon listo para instalar.

## Instalación
1. Descomprimí `Truco.zip` y copiá la carpeta `Truco` dentro de `World of Warcraft\Interface\AddOns\`
   (tiene que quedar `Interface\AddOns\Truco\Truco.toc`).
2. Entrá al juego y verificá que "Truco" esté activado en la lista de AddOns.
3. Tu rival tiene que hacer lo mismo, con la misma versión.

Si actualizás desde una versión anterior, cerrá el juego y volvé a abrirlo: con `/reload` no se cargan los archivos nuevos.

## Si no sabés jugar
Escribí `/truco bot` y, cuando te toque, apretá **"¿Qué hago?"** (o `/truco consejo`). Te resalta una jugada y te explica por qué; después decidís vos. Solo funciona contra la máquina, y no usa las cartas de ella.

- **Objetivo:** llegar a 30 puntos. Los primeros 15 son "malas" y los otros 15, "buenas".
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
- `/truco bot` (o el botón "Contra la máquina") juega contra la máquina, sin necesidad de otro jugador.
- `/truco mostrar` muestra u oculta la mesa, `/truco abandonar` deja la partida,
  `/truco stats` muestra tus ganadas y perdidas, `/truco sonido` activa o desactiva los sonidos.

Los dos jugadores tienen que estar en el mismo reino y la misma facción (se comunican por susurro de addon).

## Reglas implementadas
- Baraja española de 40 cartas, jerarquía clásica (1 de espadas, 1 de bastos, 7 de espadas, 7 de oro, 3, 2, 1 falsos, 12, 11, 10, 7 falsos, 6, 5, 4).
- Envido solo en primera; "el envido está primero" (se puede responder un Truco con Envido).
- Envido no querido: lo acumulado antes del último canto (mínimo 1). Falta Envido: lo que le falta al que va ganando para llegar a 30.
- Truco 2, Retruco 3, Vale Cuatro 4; solo sube quien aceptó el último canto.
- Pardas: define la baza siguiente; si todo es parda gana la mano.
- Irse al mazo en primera sin envido jugado le da 1 punto extra al rival.

## Qué probar en el juego
1. `/console scriptErrors 1` y `/reload`, para ver cualquier error.
2. `/truco bot`: que se vean las cartas y los fósforos, que los botones respondan y que suenen las jugadas.
3. Con otro jugador: invitar y cancelar (se le cierra el cartel), invitar y rechazar, jugar una partida y abandonar otra.
4. En plena partida, `/reload` de uno de los dos: al otro se le termina la partida en unos 15 segundos.

## Texturas
Las cartas son dibujos propios. Se generan con `tools/generar.js` (`npm install` y `node generar.js` dentro de `tools`). La carpeta `tools` no hace falta para jugar.

## Licencia
[MIT](LICENSE): podés usarlo, modificarlo y compartirlo, manteniendo el aviso de autoría.
