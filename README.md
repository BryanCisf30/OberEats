# Ober Eats

Work as a food courier in GTA VI: a phone app, orders from real shops, a thermal backpack, customers who talk back.
A Luau mod for [VISE](https://github.com/letilav0/VISE). **[Leer en español](README.es.md)**

![The app: home, daily goals and an order](docs/app.png)

> It has been played on Tequila, and earlier versions on VODKA. Other ports that run VISE should work, but
> nobody has confirmed it yet. Back up your save first, and please [report](../../issues) what you find.

| Pick up | Choose an order | Deliver |
| --- | --- | --- |
| ![Pick up](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/07-pickup.webp) | ![Choose an order](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/04-new-order.webp) | ![Deliver](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/09-delivery.webp) |

| Thermal backpack | Daily goals | Receipt |
| --- | --- | --- |
| ![Thermal backpack](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/01-backpack.webp) | ![Daily goals](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/06-daily-goals.webp) | ![Receipt](https://raw.githubusercontent.com/BryanCisf30/OberEats/main/docs/screenshots/10-receipt.webp) |

## How a delivery works

1. **Find orders** in the app. Offers come up on screen, and you accept or decline without taking the phone out.
2. **Pick up** at the shop. The clerk hands it over and you carry it in a paper bag.
3. **Stow it** in the thermal backpack, on your back or in the trunk.
4. **Drive** with the green route on the GPS. Watch the time, the heat and the potholes.
5. **Deliver** at the door. The customer comes out, talks to you, takes the bag and walks away with it. If nobody can come out, you leave it at the door.
6. **Get paid** in cash, with a receipt and maybe a tip. The next order comes by itself, if you want it to.

## Everything it brings

### Orders, shops and food

- **330 pickup points**: restaurants, cafes, bakeries, burger and hot dog stands, tacos, pizza, barbecue, seafood, Asian and Italian food,
  ice cream, juice bars, fruit stands, liquor stores, pharmacies and supermarkets.
- **Over 1,000 destinations**: houses, shops, hotels and offices all over the map.
- **Over 80 dishes and errands** that change with the hour of the game: breakfast, lunch, afternoon, dinner, night and small hours.
- Orders come from nearby, usually within 1,200 m, and the last addresses are not repeated while there are others.
- **Demand goes up and down.** Rush hours (7-9, 12-14 and 19-22), weekend nights and some surprise hours pay **25% more**.
- Pharmacy and supermarket errands pay extra. They do not cool down, but they can be damaged.

### The app on the phone

It runs on the screen of the phone your character holds, with its own icon:

- Home, with the demand of the hour and the orders. You can compare several offers before you choose.
- The order in progress: map, distance, time, heat, condition of the food and what you will earn.
- Receipt, earnings and tips, latest deliveries, daily goals, fines and a short guide.

### Backpack and paper bag: original 3D models

- **Thermal backpack** with fabric, reflective bands, a mesh pocket, straps and the Ober Eats logo. Wear it, carry it in your hands, leave
  it on the ground or store it in a trunk. If the trunk has no room, it goes on the roof.
- With it on your back you can ride **motorbikes and bicycles**. For a car, store it in the trunk first.
- **Paper bag** with handles, logo and the order inside: a box, wrapped food and napkins. It hangs from your hand, **your fingers close
  around the handles**, and the customer takes it when you hand it over.
- Both have their own textures. In VISE's menu you can adjust the height of the backpack, its distance from the body and a wider camera.

### Customers who talk

- **16 characters with a voice**, 25 lines each: a surfer, a Cuban mom and dad, a sweet Southern grandma, a busy executive, a gamer, a goth, a
  gym coach, a grumpy old man, a very proper Englishman and more.
- **2 clerks**, a woman and a man, who hand you the order at the counter.
- **410 recorded lines** in all. What they say depends on how you did: hot and on time, late, damaged, with a tip, from the pharmacy or the
  supermarket, at breakfast or late at night.
- Voices come from where the person is standing. Speech is in English, with **subtitles in English, Spanish, Portuguese, French, German and
  Italian**, on the game's own subtitle line.
- **Jason and Lucia answer** too, in subtitles.

### Heat, time and tips

- Food cools down on the way, and every order has a time limit that depends on the distance.
- **Tips of up to half the fare**: the full tip in the first half of the time, less after that, and none if you are late.
- Arrive late and the fare goes down too. Five minutes past the limit, the customer cancels.

### Crashes and damaged food

| Crash | Speed lost at once, about | Damage |
| --- | --- | --- |
| Light | 14 to 28 km/h | 2 to 5% |
| Hard | 28 to 57 km/h | 8 to 18% |
| Severe | over 57 km/h | The order is lost |

Hits **add up**. Hard braking and sharp turns do not count. Falling off the bike with the backpack on does. A card on screen shows the
condition of the food and the fine you are heading for.

### Fines

| Reason | Fine |
| --- | --- |
| Light damage, 1 to 5% | $2 + 5% of the fare |
| Medium damage, 6 to 12% | $4 + 12% |
| Serious damage, 13 to 20% | $7 + 25% |
| Order ruined, over 20% or a severe crash | $10 + 50% |
| Order not delivered in time | $10 + 50% |
| Cancelling with the food on you | $10 + 40% |
| Not picking up the order | $8 |
| Cancelling before the pickup | $5, free in the first minute |

- Serious faults in a row raise the next fines by 25% each, up to double. A good delivery clears one.
- What you cannot pay stays as a debt and is taken from your next deliveries.

### Daily goals

Three a day, each with its own cash bonus, new at 5 am: deliveries before 9 pm, without a hit, quick ones, at rush hour, tips, earnings or
errands. The app shows how far you are.

### And also

- Objectives on screen, map markers and a route to each place.
- Works with keyboard, Xbox and PlayStation controllers, with the right button names.
- The order in progress, your earnings, goals and fines are kept in **your story save**.
- Orders stop during missions.
- App and menus in English and Spanish, by the game's language.

## You need

A PC port of GTA VI that runs **VISE 1.2.0 or newer** ([download](https://github.com/letilav0/VISE/releases/latest)). Tested with 1.2.1 and 1.2.2. Nothing else: no other mod is needed.

## Install

1. Close the game.
2. Download `OberEats-<version>.zip` from the [releases](../../releases) and unzip it.
3. Run `Install.bat`. It finds the ports on your computer and lets you choose one. If yours is not on the list, choose its folder yourself.

If the port is open, the installer tells you: close it and try again, or let the installer close it.

By hand, or on Linux: copy the `scripts` and `mods` folders into the port's folder and merge them.

Start the game, open the phone and choose **Ober Eats**. The backpack costs $35 in cash, once.

**Uninstall:** run `Uninstall.bat` and choose the port. It takes out only the files of Ober Eats. Your save, with your progress in it, and your
settings stay. Files that are not in the package, such as another version, are kept in an `OberEats-backup-…` folder.

By hand: delete `scripts/OberEats_*`, `scripts/OberEats-*`, `scripts/lib/OberEats_*`, `scripts/media/oe_cast`,
`scripts/media/oe_paid.wav`, `scripts/media/oe_od_*`, `scripts/media/ober_eats_icon.png`, `mods/stream/addon/ober_eats_*` and `mods/textures/OberEats`.

## Controls

| | Keyboard | Xbox | PlayStation |
| --- | --- | --- | --- |
| Pick up or hand over an order | F | Y | Triangle |
| Put the order in the backpack or take it out | K | RB + X | R1 + Square |
| Backpack menu | Z | Hold RB + Down | Hold R1 + Down |
| Store or take the backpack at the trunk | P | Hold RB + Down | Hold R1 + Down |
| Open the app with the phone out | O | LB + Y | L1 + Triangle |

The backpack menu opens standing or walking, not running. Then press G / X / Square to take the backpack off or put it down,
E / A / Cross to put it on, or R / Y / Triangle to see what is inside. Stand still to take it off or put it on.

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

A free fan-made parody.
