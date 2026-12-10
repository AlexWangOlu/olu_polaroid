# Server installation and operations

[简体中文](usage.zh-CN.md) · [Player guide](play.en.md) · [Asset reference](assets.en.md)

## 1. Prepare the server

Start with a working Qbox character, ox inventory and a MariaDB connection. Log in and move an ordinary item before installing the camera. The resource reads Qbox citizen IDs and cash/bank balances. It requires OneSync, the ox_lib callback/keybind APIs and the client `requestScreenshot(options, callback)` export under `screenshot-basic`. Pick one screenshot provider. If using `screencapture` with `provide 'screenshot-basic'`, start it under its own resource name. A compatible stock inventory needs the two small hooks below.

Upstream downloads and setup: [Qbox](https://docs.qbox.re/installation) · [ox_inventory](https://github.com/overextended/ox_inventory/releases) · [ox_lib](https://github.com/overextended/ox_lib/releases) · [oxmysql](https://github.com/overextended/oxmysql/releases) · [screenshot-basic](https://github.com/citizenfx/screenshot-basic). Use compiled releases where offered. Keep your Qbox recipe’s framework selection, database settings and dependency order.

## 2. Unpack both downloads

Extract the two release ZIPs into `resources/[local]/`. Each archive contains one resource folder. Check these exact paths, including case:

```text
resources/[local]/oulu_camera_assets/fxmanifest.lua
resources/[local]/oulu_camera_assets/stream/cam_body.ydr
resources/[local]/olu_polaroid/fxmanifest.lua
resources/[local]/olu_polaroid/install/
resources/[local]/olu_polaroid/prints/
```

From a Git clone, copy the inner folders `assets/oulu_camera_assets` and `script/olu_polaroid` to the same destinations. Retain the resource names. The old combined resource and the assets pack stream identical archetypes. When upgrading, stop the old resource, back up its data, install the new script without its old `stream/` directory, and restore `prints/`.

## 3. Register inventory items and bridge

Use a maintenance window and save player inventories before restarting. Files below are relative to the gameplay resource unless prefixed by `ox_inventory/`.

1. Open `install/items.en.lua` or `install/items.zh-CN.lua`. Copy the **ten entries inside** its `return { ... }` into the existing table in `ox_inventory/data/items.lua`. Replace any older entries with the same keys. Keep every other item. Copy the ten PNGs from `install/images/` to `ox_inventory/web/images/`.
2. In `ox_inventory/modules/items/containers.lua`, immediately **before** `return containers`, register the album once:
   ```lua
   setContainerProperties('polaroid_album', { slots = 24, maxWeight = 120, whitelist = { 'polaroid_photo' } })
   ```
3. In the item-use handler in `ox_inventory/client.lua`, find the branch that opens containers. Change `if item.metadata.container then` to `if item.metadata.container and item.name ~= 'polaroid_album' then`. Keep the following `elseif data.client then` branch. The album now reaches its item export. If your fork already supports the included `useAsItem=true` flag on this branch, keep that implementation. For custom inventory UIs that intercept container clicks, also route album use through the normal use-slot action. The item's **Read album** context action provides another entry point.
4. In `ox_inventory/modules/inventory/server.lua`, paste `install/persist.lua` immediately **after the complete definition** of `Inventory.Save`. Register the export only once. The supported Qbox branch calls `db.savePlayer` and waits for the DB update. Check that your fork retains this behavior. A stub returning true can acknowledge a print before the inventory is durable.
5. Keep these changes in your inventory fork when updating it. If you use a customized slot/menu renderer, check both use and right-click actions on a freshly issued album.

## 4. Configure, start and verify

Place the locale setting before starting the gameplay resource. Integrate these lines with the existing Qbox start order:

```cfg
setr oulu_camera_locale "en"
ensure oxmysql
ensure ox_lib
ensure qbx_core
ensure ox_inventory
ensure screenshot-basic
ensure oulu_camera_assets
ensure olu_polaroid
add_ace group.admin olu_polaroid.admin allow
```

Use `zh-CN` for Chinese. The replicated locale controls gameplay messages, HUD, world album, admin UI and binding descriptions. The inventory item language comes from the item file selected in step 3. The ACE example applies to players already assigned to `group.admin`. Grant it only to camera administrators. Shop payments default to `cash`; set `PolaroidShop.account` in `config.lua` to `bank` for bank payments.

The database itself and Qbox character schema must already exist. At startup the script creates or updates `olu_film_packs`, `olu_film_prints`, `olu_photo_frames` and `olu_film_vendors`. Give the application user create/alter and read/write privileges on its database. The migrations use MariaDB's `ADD COLUMN IF NOT EXISTS`. The FXServer process must be able to create and write `olu_polaroid/prints/`. No SQL import or public photo host is required.

Restart the inventory and game resources through an orderly server restart after the merge. Watch the **server console** for dependency, export or SQL errors and **client F8** for screenshot/CEF errors. Use the inventory administrator command, substituting a connected server ID for 12:

```text
giveitem 12 polaroid_camera 1
giveitem 12 polaroid_film_600_color 1
giveitem 12 polaroid_frame 1
giveitem 12 polaroid_album 1
```

Take two real pictures. Mount one on a frame and put the other into an album. Reconnect and verify both placements. Have a second player in the same routing bucket walk up to the frame and inspect it. From an authorized account open `/polaroid_admin`, create a shop and confirm a non-admin can buy an enabled item at the displayed price.

## 5. Operating a shop and maintaining saves

Stand at the intended counter facing customers. In `/polaroid_admin`, open Shops, add at the current position, enter a name, select a clerk, enable products, enter whole-number prices (1–1,000,000) and save. Nearby players use E. Edit a shop to change stock or price. The Frames tab shows a count and paginated list with teleport and delete actions. Deletion archives a populated frame; the original owner can free inventory slots and use `/polaroid_recover` for its photos.

Back up the four camera tables, the player inventories and stashes/containers, and the entire `prints/` directory together during a maintenance window. JPEGs, thumbnails and ink sidecars are keyed by photo UUID. Albums store design, notes and poses in item metadata. Restore the same snapshot for all three stores. When updating, retain the print directory and the inventory integration. Keep secrets and player files outside version control.

## 6. Troubleshooting

| Symptom | Check and remedy |
| --- | --- |
| Resource missing / dependency failed | Run `refresh` after copying. Check folder depth, exact names, OneSync and the dependency's own startup errors. Open the upstream release links in step 1 for missing components. |
| Item unknown / blank icon | Merge all ten entries, copy same-name PNGs, restart ox_inventory, reconnect. A restart of the camera alone does not reload item definitions. |
| Album opens as a storage grid | Check the container-use branch and custom UI routing in step 3. Try Read album from the item context menu. An album created before registration may lack container metadata; test with a newly issued empty album. Preserve any existing player's album. |
| Shutter fails / never produces a print | Check the screenshot export, loaded camera item, film count, pending print and flash recharge. Look for SQL/permission errors and verify the server can write both JPEGs. Free one inventory slot and press E to retry a pending handoff. |
| Missing PersistFilmInventory | Install step 3.4 in the inventory module, save and restart ox_inventory. After a crash with a photo in `claiming`, reconcile its unique ID against the owner's persisted inventory before attempting recovery. |
| Frame or book invisible | Check that the assets resource started and is the only provider of these models. Check YTYP files and the two animation dictionaries. For remote frames, test nearby in the same routing bucket. |
| Frame exists but photos are blank | Verify the original and thumbnail files survived the update, the mount was saved and the owner moved close enough to stream the board. Reopen the editor after a revision conflict. |
| Shop missing / management denied | Check the ACE on the connected player's principal. Place a clerk in the same bucket, enable at least one product, move within 3 m, refresh after another admin edits prices. |
| Silent camera | Check the GTA/FiveM audio mix, exact assets resource name and its `audio/wav/` files. F8 reports sample loading failures. |
| Database or disk error | Check oxmysql connectivity, MariaDB DDL support, schema permissions and FXServer write access. Restore missing media from a matching backup. |
| Controls or language are wrong | Set the replicated locale before start and reconnect. Rebind under Settings → Key Bindings → FiveM. If another script owns the same key, choose a free binding. |
| Download incomplete | Get both ZIPs and `SHA256SUMS.txt` from the same release. Use `sha256sum -c SHA256SUMS.txt` or compare `Get-FileHash -Algorithm SHA256 <zip>` in PowerShell. |
