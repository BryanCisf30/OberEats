# Credits / Créditos

The code of Ober Eats is [MIT](LICENSE). It stands on the work of these projects.
El código de Ober Eats es [MIT](LICENSE). Se apoya en el trabajo de estos proyectos.

## Using this code / Usar este código

Ober Eats is by **BryanCisf** (https://github.com/BryanCisf30). If you take any of its code, you must keep the copyright notice and the
license text with it, as the MIT license requires. Please name it where you publish: *"Ober Eats by BryanCisf"*, with a link.

Ober Eats es de **BryanCisf**. Si tomas algo de su código, debes conservar el aviso de copyright y el texto de la licencia, como exige la
licencia MIT. Nómbralo donde publiques: *«Ober Eats de BryanCisf»*, con un enlace.

## Code used or adapted / Código usado o adaptado

| Project | Author | License | What Ober Eats takes from it |
| --- | --- | --- | --- |
| [Fish Basket](https://github.com/Patasnijak/fish-basket) | Patasnijak | MIT | Adapted: how the backpack is picked up, carried and placed in the trunk. One pickup location. |
| [Ober Driver](https://github.com/armaku-mods/OberDriver) 0.8.0 | armaku | MIT | **Included** as `scripts/lib/OberEats_OD_*.luau`: the phone screen renderer, walking, finding passers-by and the reader of the drop points, with modules and images renamed. Also its phone drawings, `scripts/media/oe_od_*.png`. Adapted: how customers are asked to speak and made friendly, the trip panel. |
| [VISE](https://github.com/letilav0/VISE) | letilav0 | MIT | The runtime it all runs on. The shops, in the fixed routes and in `OberEats_Shops.luau`, come from its place catalog (v1.1.0). |

Their copyright notices are kept in [LICENSE](LICENSE). Nobody listed here has reviewed or endorsed this mod.

Ober Eats does not need Fish Basket or Ober Driver installed, and can be installed next to them.
Ober Eats no necesita tener instalados Fish Basket ni Ober Driver, y puede convivir con ellos.

## Included under other licenses / Incluido con otras licencias

- **Drop point list** (`scripts/lib/OberEats_OD_drops_1` to `_6` and `_all`): **"Ober Driver by armaku"**,
  https://github.com/armaku-mods/OberDriver, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Some positions by
  gtadb.org and all contributors, CC BY 4.0. Unchanged but for the file names.
- **Characters** in `oe_od_glyphs.png`: [Inter](https://github.com/rsms/inter), SIL Open Font License 1.1
  ([text](scripts/media/oe_od_Inter-LICENSE.txt)).
- **Characters** in `oe_od_cjk.png`: Noto Sans CJK, SIL Open Font License 1.1
  ([text](scripts/media/oe_od_NotoSansCJK-LICENSE.txt)).

Ober Driver's drawing into the phone's display follows the way [VICEHUSTLING](https://github.com/Sylvester404/VICEHUSTLING)
by Sylvester404 showed.

VISE's own libraries (`body_prop`, `game_ui`, `phone_app`, `vise_helpers`) come with VISE and are not included.

## Tools / Herramientas

- VISE's `stream-prop` and `stream-texture` (MIT), to turn the models and textures into game files.
- [OpenRAGE](https://github.com/Two-Play/openRAGE) (AGPL-3.0), to read the base model. Not included.
- Blender, for the backpack and the paper bag.

## Media

- **Models** (`mods/stream/addon/`): the shapes of the backpack and the bag were made for this mod. VISE's tool builds them on
  top of a stock prop, so these files also contain structure and data from the game's `prop_am_camera_action_01a` and its
  type list. **Those parts belong to Rockstar Games and are not covered by the MIT license.**
- **Textures** (`mods/textures/OberEats/`), **icon** and **payment sound**: made for this mod, MIT.
- **Voices** (`scripts/media/oe_cast/`): AI-generated with Google's Gemini text to speech from lines written for this mod.
  They are fictional characters, not recordings or copies of real people.
- **Picture in the README** (`docs/app.png`): drawn from the mod's own screens; uses Ober Driver's street drawing by armaku (MIT) and the Inter typeface (OFL 1.1).

- **Screenshots** (`docs/screenshots/`): taken in the game by BryanCisf. The game shown in them belongs to Rockstar Games.

## Trademarks / Marcas

Ober Eats is a free fan-made parody. It is not affiliated with, endorsed by or connected to Uber Technologies, Rockstar Games
or Take-Two Interactive. No game copy or runner is included.

Ober Eats es una parodia gratuita hecha por fans. No tiene relación con Uber Technologies, Rockstar Games ni Take-Two Interactive.
