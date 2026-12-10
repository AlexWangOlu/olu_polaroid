# olu_polaroid

[简体中文](README.zh-CN.md) · [Download v1.0.1](https://github.com/AlexWangOlu/olu_polaroid/releases/tag/v1.0.1) · [Installation](docs/usage.en.md) · [Player guide](docs/play.en.md)

![Los Santos on instant film. A 600C test print of palms at dusk.](docs/gallery/cover.jpg)

Take a picture on a street in Los Santos and wait for it to develop in your hand. Write a date on the margin, pass the original to a friend, or tape it into an album you can open together at the end of the night. **olu_polaroid** brings instant photography to FiveM / GTA V Legacy, with physical prints, world frames and player-owned memory books.

## Three cameras

| 600 Classic | Pocket Instant | Analog SLR |
| --- | --- | --- |
| ![600 Classic model render](docs/gallery/classic.webp) | ![Pocket Instant model render](docs/gallery/pocket.webp) | ![Analog SLR model render](docs/gallery/slr.webp) |
| Switch the flash on for a night portrait. Shoot the left and right halves separately to make a paired print. | Set the three-second timer or shoot four moments in sequence for a single four-panel print. | Switch to portrait framing or expose the same sheet twice to layer two scenes. |

## From the camera to the album

| Film ejection · model animation | Turning a page · album interface |
| --- | --- |
| ![A sheet advancing through the Classic camera's front film slot](assets/oulu_camera_assets/media/ejection.gif) | ![A player turns an album page with mounted photos and journal entries](docs/gallery/page-turn.gif) |

Catch the sheet after the shutter fires. Sign the print or draw on the white border. On a standing frame, drag prints where you want them, rotate with the wheel and resize with Ctrl + wheel. In the album, pick a cover, arrange the originals and write a note beside them.

## In FiveM

| Holding the album | First-person view |
| --- | --- |
| ![In-game side view of the character supporting the book with both hands](docs/gallery/album-in-hand.webp) | ![In-game view looking down at the closed clothbound album](docs/gallery/album-first-person.webp) |

[Open the photo gallery for filter samples, the frame editor and handwritten margins →](docs/gallery.en.md)

## Install

| Release download | What to install |
| --- | --- |
| [Assets ZIP](https://github.com/AlexWangOlu/olu_polaroid/releases/download/v1.0.1/oulu_camera_assets-v1.0.1.zip) | Stream-ready models, compiled animations and 15 sound effects. Install `oulu_camera_assets` to reuse the props in another resource. |
| [Full gameplay ZIP](https://github.com/AlexWangOlu/olu_polaroid/releases/download/v1.0.1/olu_polaroid-v1.0.1.zip) | Install both ZIPs for playable cameras, inventory items, albums, frames, NPC shops and the admin panel. Includes English and Simplified Chinese. |

The gameplay resource runs on **Qbox, ox_inventory, ox_lib, oxmysql, MariaDB and OneSync**, with a `screenshot-basic`-compatible provider. Complete the inventory integration before starting `oulu_camera_assets` and then `olu_polaroid`. The script creates its database tables at startup.

[Server setup and troubleshooting](docs/usage.en.md) · [Controls and all ten item IDs](docs/play.en.md) · [Models, sounds and Lua API](docs/assets.en.md) · [Licenses and credits](THIRD_PARTY.md)
