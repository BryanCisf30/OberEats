# Ober Eats

Trabaja como repartidor de comida en GTA VI: una app en el celular, pedidos de locales reales, una mochila térmica y clientes
que contestan. Mod en Luau para [VISE](https://github.com/letilav0/VISE). **[Read in English](README.md)**

![La app: inicio, metas del día y un pedido](docs/app.png)

> Se ha jugado en Tequila, y versiones anteriores en VODKA. Debería funcionar en otros ports con VISE, pero
> todavía nadie lo ha confirmado. Haz una copia de tu partida antes y [cuéntanos](../../issues) lo que encuentres.

| Recoger | Elegir un pedido | Entregar |
| --- | --- | --- |
| ![Recoger](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/07-pickup.webp) | ![Elegir un pedido](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/04-new-order.webp) | ![Entregar](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/09-delivery.webp) |

| Mochila térmica | Metas del día | Recibo |
| --- | --- | --- |
| ![Mochila térmica](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/01-backpack.webp) | ![Metas del día](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/06-daily-goals.webp) | ![Recibo](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/10-receipt.webp) |

## Cómo es una entrega

1. **Busca pedidos** en la app. Las ofertas salen en pantalla y las aceptas o rechazas sin sacar el celular.
2. **Recoge** en el local. El empleado te lo entrega y lo llevas en una bolsa de papel.
3. **Guárdalo** en la mochila térmica, en la espalda o en el maletero.
4. **Conduce** con la ruta verde en el GPS. Cuida el tiempo, el calor y los baches.
5. **Entrega** en la puerta. El cliente sale, te habla, toma la bolsa y se va con ella. Si nadie puede salir, la dejas en la entrada.
6. **Cobra** en efectivo, con recibo y quizá propina. El siguiente pedido llega solo, si quieres.

## Todo lo que trae

### Pedidos, locales y comida

- **330 puntos de recogida**: restaurantes, cafés, panaderías, hamburguesas, perros calientes, tacos, pizza, parrilla, mariscos, comida
  asiática e italiana, heladerías, jugos, fruterías, licorerías, farmacias y supermercados.
- **Más de 1000 destinos**: casas, negocios, hoteles y oficinas de todo el mapa.
- **Más de 80 platos y encargos** que cambian con la hora del juego: desayuno, almuerzo, tarde, cena, noche y madrugada.
- Los pedidos salen cerca de ti, normalmente a menos de 1200 m, y no se repiten las últimas direcciones mientras haya otras.
- **La demanda sube y baja.** Las horas pico (de 7 a 9, de 12 a 14 y de 19 a 22), las noches de fin de semana y algunas horas sorpresa pagan
  un **25 % más**.
- Los encargos de farmacia y supermercado pagan un extra. No se enfrían, pero sí se pueden dañar.

### La app en el celular

Funciona en la pantalla del celular que sostiene tu personaje, con su propio icono:

- Inicio, con la demanda de la hora y los pedidos. Puedes comparar varias ofertas antes de elegir.
- El pedido en curso: mapa, distancia, tiempo, calor, estado de la comida y lo que vas a cobrar.
- Recibo, ganancias y propinas, últimas entregas, metas del día, multas y una guía corta.

### Mochila y bolsa de papel: modelos 3D propios

- **Mochila térmica** con tela, bandas reflectivas, bolsillo de malla, correas y el logo de Ober Eats. Puedes llevarla puesta, cargarla en
  las manos, dejarla en el suelo o guardarla en un maletero. Si en el maletero no cabe, va en el techo.
- Con ella en la espalda puedes ir en **moto o bicicleta**. Para ir en carro, guárdala antes en el maletero.
- **Bolsa de papel** con asas, logo y el pedido adentro: una caja, comida envuelta y servilletas. Cuelga de tu mano, **los dedos se cierran
  sobre las asas** y el cliente la recibe cuando se la entregas.
- Las dos tienen texturas propias. En el menú de VISE puedes ajustar la altura de la mochila, su distancia al cuerpo y una cámara más amplia.

### Clientes que hablan

- **16 personajes con voz**, con 25 frases cada uno: un surfista, una mamá y un papá cubanos, una abuela sureña muy dulce, una ejecutiva con
  prisa, un gamer, una gótica, un entrenador de gimnasio, un viejo gruñón, un inglés muy correcto y más.
- **2 empleados**, una mujer y un hombre, que te entregan el pedido en el mostrador.
- **410 frases grabadas** en total. Lo que dicen depende de cómo te fue: caliente y a tiempo, tarde, golpeado, con propina, de farmacia o
  supermercado, en el desayuno o de madrugada.
- La voz sale de donde está la persona. Hablan en inglés, con **subtítulos en español, inglés, portugués, francés, alemán e italiano**, en la
  línea de subtítulos del propio juego.
- **Jason y Lucía también contestan**, con subtítulos.

### Calor, tiempo y propinas

- La comida se enfría en el camino y cada pedido tiene un plazo según la distancia.
- **Propinas de hasta la mitad de la tarifa**: completa en la primera mitad del plazo, menos después, y ninguna si llegas tarde.
- Si te retrasas, la tarifa también baja. A los cinco minutos de vencer el plazo, el cliente cancela.

### Choques y comida dañada

| Golpe | Velocidad perdida de golpe, aprox. | Daño |
| --- | --- | --- |
| Leve | de 14 a 28 km/h | 2 a 5 % |
| Fuerte | de 28 a 57 km/h | 8 a 18 % |
| Muy fuerte | más de 57 km/h | Se pierde el pedido |

Los golpes **se suman**. Frenar a fondo o girar fuerte no cuenta. Caerte de la moto con la mochila puesta, sí. Una tarjeta en pantalla
muestra el estado de la comida y la multa que llevas.

### Multas

| Motivo | Multa |
| --- | --- |
| Daño leve, de 1 a 5 % | $2 + 5 % de la tarifa |
| Daño medio, de 6 a 12 % | $4 + 12 % |
| Daño grave, de 13 a 20 % | $7 + 25 % |
| Pedido arruinado, más de 20 % o golpe muy fuerte | $10 + 50 % |
| Pedido sin entregar a tiempo | $10 + 50 % |
| Cancelar con la comida encima | $10 + 40 % |
| No recoger el pedido | $8 |
| Cancelar antes de recoger | $5, gratis el primer minuto |

- Las faltas serias seguidas suben un 25 % cada una las próximas multas, hasta el doble. Una entrega buena borra una.
- Lo que no puedas pagar queda como deuda y se descuenta de tus próximas entregas.

### Metas del día

Tres por día, cada una con su premio en efectivo, nuevas a las 5 de la mañana: entregas antes de las 21 h, sin golpes, rápidas, en hora pico,
propinas, ganancias o encargos. La app muestra cuánto te falta.

### Y además

- Objetivos en pantalla, marcadores en el mapa y ruta a cada sitio.
- Funciona con teclado y con controles de Xbox y PlayStation, cada uno con el nombre de sus botones.
- El pedido en curso, tus ganancias, las metas y las multas se guardan en **tu partida**.
- Los pedidos se detienen durante las misiones.
- App y menús en español e inglés, según el idioma del juego.

## Qué necesitas

Un port de GTA VI para PC con **VISE 1.2.0 o más nuevo** ([descargar](https://github.com/letilav0/VISE/releases/latest)). Probado con 1.2.1 y 1.2.2. Nada más: no necesita ningún otro mod.

## Instalar

1. Cierra el juego.
2. Descarga `OberEats-<versión>.zip` desde [releases](../../releases) y descomprímelo.
3. Ejecuta `Install.bat`. Encuentra los ports de tu equipo y te deja elegir uno. Si el tuyo no sale en la lista, elige tú la carpeta.

Si el port está abierto, el instalador te avisa: ciérralo y vuelve a intentar, o deja que lo cierre el instalador.

A mano, o en Linux: copia las carpetas `scripts` y `mods` dentro de la carpeta del port y combínalas.

Abre el juego, saca el celular y elige **Ober Eats**. La mochila cuesta $35 en efectivo, una sola vez.

**Desinstalar:** ejecuta `Uninstall.bat` y elige el port. Quita solo los archivos de Ober Eats. Se quedan tu partida, con tu progreso, y tus
ajustes. Lo que no venga en el paquete, como otra versión, se guarda en una carpeta `OberEats-backup-…`.

A mano: borra `scripts/OberEats_*`, `scripts/OberEats-*`, `scripts/lib/OberEats_*`, `scripts/media/oe_cast`,
`scripts/media/oe_paid.wav`, `scripts/media/oe_od_*`, `scripts/media/ober_eats_icon.png`, `mods/stream/addon/ober_eats_*` y `mods/textures/OberEats`.

## Controles

| | Teclado | Xbox | PlayStation |
| --- | --- | --- | --- |
| Recoger o entregar un pedido | F | Y | Triángulo |
| Guardar el pedido en la mochila o sacarlo | K | RB + X | R1 + Cuadrado |
| Menú de la mochila | Z | Mantén RB + Abajo | Mantén R1 + Abajo |
| Guardar o sacar la mochila del maletero | P | Mantén RB + Abajo | Mantén R1 + Abajo |
| Abrir la app con el celular en la mano | O | LB + Y | L1 + Triángulo |

El menú de la mochila se abre quieto o caminando, no corriendo. Después pulsa G / X / Cuadrado para quitarte la mochila o
dejarla, E / A / Cruz para ponértela, o R / Y / Triángulo para ver qué llevas. Quédate quieto para quitártela o ponértela.

## Problemas conocidos

- La mochila y la bolsa necesitan reiniciar el juego por completo después de instalar.
- Jason y Lucía contestan solo con subtítulos.
- La fuerza de cada nivel de choque aún se está ajustando. Si uno se juzgó mal, envía las líneas `Choque` del registro.
- Los choques y las multas, por ahora, solo se han probado en simulación.
- Al cargar partida, el mod no muestra nada propio hasta que te mueves.
- El registro está en español.

## Reportar un problema

Abre un [issue](../../issues) con tu port y su versión, la versión de VISE, qué estabas haciendo y las líneas con
`[OberEats]` de `vise.log`.

## Créditos y licencia

De **BryanCisf**. Código: [MIT](LICENSE). Puedes usarlo y cambiarlo, pero **si tomas algo del código debes dar créditos a BryanCisf**: conserva el
aviso de copyright y la licencia, y enlaza a este repositorio.

Incluye y adapta código de **Ober Driver** de armaku y **Fish Basket** de Patasnijak, y corre sobre **VISE** de
letilav0. Los archivos de los modelos llevan datos del juego que la licencia MIT no cubre, y la lista de direcciones es CC BY 4.0. Lista completa en [CREDITS.md](CREDITS.md).

Parodia gratuita hecha por fans.
