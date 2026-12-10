# Player guide

[简体中文](play.zh-CN.md) · [Server setup](usage.en.md)

## Take your first print

Buy a camera and film from a configured clerk (E) or ask an administrator for the items below. Stand on foot, use the camera from your inventory and aim inside the square finder. Left click takes the shot. The camera feeds the sheet, your character catches it and the print develops. Right click inspects the print; E puts it away. Use the photo item later to hold it again or give it to another player through inventory. Load a film pack from inventory when you need more exposures. Each pack holds eight. A fresh character's camera pack starts with eight exposures.

| Camera | H: body feature | J: sequence |
| --- | --- | --- |
| 600 Classic | Toggle flash | Take the left and right halves |
| Pocket Instant | Three-second self-timer | Fill four panels in order |
| Analog SLR | Standard or portrait focal length | Combine two exposures |

Scroll changes exposure. G cycles the looks available on that body. L opens/closes a test print and R reviews the latest photo. Backspace goes back or lowers the camera. After changing a binding in Settings → Key Bindings → FiveM, follow the key shown on the left-side hints. Use the camera item if the raise/lower shortcut is unbound.

## Sign, mount and share

- **Sign a print.** Hold a photo, press F, enter a signature/date and pick the image or bottom margin. Draw over the sheet with black or white ink. Undo a stroke or save your changes. The mounted print carries the same ink.
- **Stand a frame.** Use the standing frame item, aim at a flat floor or table, scroll to rotate and press E to place it. Approach and press the indicated interaction key. Drag a loose print from the tray onto the board; release at the intended spot. Scroll rotates, Shift + scroll fine-tunes, Ctrl + scroll resizes and arrow keys nudge. Add prints until the remaining space is too small. As the owner you can rearrange or retrieve prints, move the frame, or pack it once empty. Nearby visitors can view it. To place a single loose print on a wall, use its inventory context action facing a nearby vertical surface.
- **Keep a memory book.** Use the album. Right click to look down at the book, turn pages with the arrow keys and tap Left Alt to toggle mouse editing. Click or drag a page edge to turn it. Select an empty mount and choose a loose print. Drag a mounted print and scroll to rotate it. Open Book design to choose among eight covers, change paper, title, lettering or a mounted cover photo. Add page notes, press Enter to finish, Shift + Enter for a line break or Escape to cancel. Tap Alt to leave editing; Backspace puts the album away. Each book has twelve pages and twenty-four photo slots.

## Inventory IDs

| ID | Item |
| --- | --- |
| `polaroid_camera` | 600 Classic |
| `polaroid_camera_pocket` | Pocket Instant |
| `polaroid_camera_slr` | Analog SLR |
| `polaroid_film_600_color` | 600 Color pack |
| `polaroid_film_600_bw` | 600 B&W pack |
| `polaroid_film_duotone` | Duotone pack |
| `polaroid_film_sx70` | SX-70 pack |
| `polaroid_photo` | Exposed print (created by taking a photo) |
| `polaroid_album` | Memory album |
| `polaroid_frame` | Standing frame |

A usable original print needs its unique ID, saved media and inventory metadata. Take a picture when testing this item. If an administrator removes a populated frame, free inventory slots and use `/polaroid_recover` to retrieve the originals.
