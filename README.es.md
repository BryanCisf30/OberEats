# Ober Eats (beta)

Trabaja como repartidor de comida en GTA VI: una app en el celular, pedidos de locales reales, una mochila térmica y clientes
que contestan. Mod en Luau para [VISE](https://github.com/letilav0/VISE). **[Read in English](README.md)**

![La app: inicio, metas del día y un pedido](docs/app.png)

> **Es una beta.** Se ha jugado en Tequila, y versiones anteriores en VODKA. Debería funcionar en otros ports con VISE, pero
> todavía nadie lo ha confirmado. Haz una copia de tu partida antes y [cuéntanos](../../issues) lo que encuentres.

## Qué hace

- Pedidos de restaurantes, farmacias y supermercados cercanos, con entregas en casas, oficinas y hoteles de todo el mapa.
- Aceptas o rechazas en pantalla, sin abrir el celular.
- Una mochila térmica que llevas puesta o en el maletero, y una bolsa de papel en la mano al recoger y al entregar.
- La comida se enfría, el tiempo corre y los choques golpean el pedido. La propina depende de las tres cosas.
- Menús de desayuno, almuerzo, cena y madrugada, con horas pico que pagan 25 % más.
- Tres metas al día, cada una con su premio.
- 16 clientes y 2 empleados con voz, y subtítulos en inglés, español, portugués, francés, alemán e italiano.
- Menús en español e inglés, según el idioma del juego.

## Qué necesitas

Un port de GTA VI para PC con **VISE 1.2.0 o más nuevo** ([descargar](https://github.com/letilav0/VISE/releases/latest)). Probado con 1.2.1. Nada más: no necesita ningún otro mod.

## Instalar

1. Cierra el juego.
2. Descarga `OberEats-<versión>.zip` desde [releases](../../releases) y descomprímelo.
3. Ejecuta `Install.bat` y elige la carpeta de tu port, donde están su `.exe` y la carpeta `scripts` de VISE.

A mano, o en Linux: copia las carpetas `scripts` y `mods` dentro de la carpeta del port y combínalas.

Abre el juego, saca el celular y elige **Ober Eats**. La mochila cuesta $35 en efectivo, una sola vez.

**Desinstalar:** borra `scripts/OberEats_*`, `scripts/OberEats-*`, `scripts/lib/OberEats_*`, `scripts/media/oe_cast`,
`scripts/media/oe_paid.wav`, `scripts/media/oe_od_*`, `scripts/media/ober_eats_icon.png`, `mods/stream/addon/ober_eats_*` y `mods/textures/OberEats`.

## Controles

| | Teclado | Xbox | PlayStation |
| --- | --- | --- | --- |
| Recoger o entregar un pedido | F | Y | Triángulo |
| Guardar el pedido en la mochila o sacarlo | K | RB + X | R1 + Cuadrado |
| Menú de la mochila | Z | RB + Abajo | R1 + Abajo |
| Guardar o sacar la mochila del maletero | P | RB + Abajo | R1 + Abajo |
| Abrir la app con el celular en la mano | O | LB + Y | L1 + Triángulo |

## Problemas conocidos

- La mochila y la bolsa necesitan reiniciar el juego por completo después de instalar.
- Jason y Lucía contestan solo con subtítulos.
- El registro está en español.

## Reportar un problema

Abre un [issue](../../issues) con tu port y su versión, la versión de VISE, qué estabas haciendo y las líneas con
`[OberEats]` de `vise.log`.

## Créditos y licencia

Código: [MIT](LICENSE). Incluye y adapta código de **Ober Driver** de armaku y **Fish Basket** de Patasnijak, y corre sobre **VISE** de
letilav0. Los archivos de los modelos llevan datos del juego que la licencia MIT no cubre, y la lista de direcciones es CC BY 4.0. Lista completa en [CREDITS.md](CREDITS.md).

Parodia gratuita hecha por fans, sin relación con Uber, Rockstar Games ni Take-Two.
