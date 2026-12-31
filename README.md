# Ober Eats (beta)

Work as a food courier in GTA VI: a phone app, orders from real shops, a thermal backpack, customers who talk back.
A Luau mod for [VISE](https://github.com/letilav0/VISE). **[Leer en español](README.es.md)**

![The app: home, daily goals and an order](docs/app.png)

> **This is a beta.** It has been played on Tequila, and earlier versions on VODKA. Other ports that run VISE should work, but
> nobody has confirmed it yet. Back up your save first, and please [report](../../issues) what you find.

| Pick up | Choose an order | Deliver |
| --- | --- | --- |
| ![Pick up](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/07-pickup.webp) | ![Choose an order](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/04-new-order.webp) | ![Deliver](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/09-delivery.webp) |

## What it does

- Orders from 330 pickup points near you: restaurants, ice cream shops, juice bars, liquor stores, pharmacies and supermarkets, delivered to
  over 1,000 houses, shops and offices all over the map.
- Accept or decline on screen, without opening the phone.
- A thermal backpack you wear, or that rides in the trunk, and a paper bag in your hand at each pickup and delivery.
- Food cools down, time runs, crashes damage the order. The tip depends on all three.
- Every hit damages the food and they add up. Up to 20% damage you can still deliver, for a fine in three levels; beyond that, or after a
  severe crash, the order is lost. Cancelling and not delivering are fined too.
- Breakfast, lunch, dinner and late night menus, with rush hours that pay 25% more.
- Three daily goals with a bonus each.
- 16 customers and 2 clerks with recorded lines, and subtitles in English, Spanish, Portuguese, French, German and Italian.
- Menus in English and Spanish, chosen by the game's language.

## You need

A PC port of GTA VI that runs **VISE 1.2.0 or newer** ([download](https://github.com/letilav0/VISE/releases/latest)). Tested with 1.2.1 and 1.2.2. Nothing else: no other mod is needed.

## Install

1. Close the game.
2. Download `OberEats-<version>.zip` from the [releases](../../releases) and unzip it.
3. Run `Install.bat` and choose the folder of your port, the one with its `.exe` and VISE's `scripts` folder.

By hand, or on Linux: copy the `scripts` and `mods` folders into the port's folder and merge them.

Start the game, open the phone and choose **Ober Eats**. The backpack costs $35 in cash, once.

**Uninstall:** delete `scripts/OberEats_*`, `scripts/OberEats-*`, `scripts/lib/OberEats_*`, `scripts/media/oe_cast`,
`scripts/media/oe_paid.wav`, `scripts/media/oe_od_*`, `scripts/media/ober_eats_icon.png`, `mods/stream/addon/ober_eats_*` and `mods/textures/OberEats`.

## Controls

| | Keyboard | Xbox | PlayStation |
| --- | --- | --- | --- |
| Pick up or hand over an order | F | Y | Triangle |
| Put the order in the backpack or take it out | K | RB + X | R1 + Square |
| Backpack menu | Z | RB + Down | R1 + Down |
| Store or take the backpack at the trunk | P | RB + Down | R1 + Down |
| Open the app with the phone out | O | LB + Y | L1 + Triangle |

## Known issues

- The backpack and the bag need a full restart of the game after installing.
- Jason and Lucia answer in subtitles only.
- How hard a crash has to be is still being tuned. If one was judged wrong, send the `Choque` lines of the log.
- Crashes and fines have only been tested in simulation so far.
- After loading, the mod shows nothing of its own until you move.
- The log is in Spanish.

## Reporting a problem

Open an [issue](../../issues) with your port and its version, the VISE version, what you were doing, and the lines with
`[OberEats]` from `vise.log`.

## Credits and license

By **BryanCisf**. Code: [MIT](LICENSE). You can use and change it, but **if you take code from it you must credit BryanCisf**: keep the copyright
notice and the license, and link to this repository.

It includes and adapts code from **Ober Driver** by armaku and **Fish Basket** by Patasnijak, and runs on **VISE** by
letilav0. The model files contain data from the game that the MIT license does not cover, and the address list is CC BY 4.0. Full list in [CREDITS.md](CREDITS.md).

A free fan-made parody, not affiliated with Uber, Rockstar Games or Take-Two.
