# Assets and gameplay API

[Server setup](usage.en.md)

## Props and offsets

| Key | Body archetype | Print exit (local metres X, Y, Z) | Pitch |
| --- | --- | --- | --- |
| `classic` | `cam_body` | 0, −0.0700, +0.0180 | 0° |
| `pocket` | `olu_cam_pocket` | 0, −0.0835, −0.0353 | 0° |
| `slr` | `olu_cam_slr` | 0, −0.0680, −0.0484 | 24° |

Classic parts attach to the body at `cam_shutter (-0.04169316,-0.03506355,0.04616112)`, `cam_dial (0.03728414,-0.03515763,0.04600380)` and `cam_hatch (0,-0.068,0.002)`, with zero rest rotation. Use the exact values in `config.lua` when building a rig. Pocket and SLR are single drawables.

`paper` is 88.9 × 107.9 mm and faces local +Z. The leading edge advances towards local −Y. `paper_waste` is the darkslide. The Classic body and paper use `olu_polaroid.ytd`; the diffuse, emitter and paper image textures are `polaroid_screen_d`, `polaroid_screen_e` and `polaroid_image`. Replacing a named texture affects every instance sharing that name on the client. The optional Classic observer drawables `olu_cam_obs1`, `olu_cam_obs2`, `olu_cam_obs3` have separate screen names such as `obs1_polaroid_screen_d` in `olu_observers.ytd`.

Use `olu_table_frame` for the standing frame. Album names follow `olu_album_<binding>_<pose>`. Bindings are `linen`, `leather`, `indigo`, `clay`, `cream`, `graphite`, `lilac`, `ochre`. Poses are `closed` and `open`. Example: `olu_album_indigo_open`.


## Animation dictionaries

| Runtime dictionary | Clips in the streamed YCD |
| --- | --- |
| `olu_film_hands_v2` | `raise`, `aim`, `lower`, `brace`, `extract`, `lift`, `retrieve`, `read`, `pocket` |
| `olu_album_reading` | `closed`, `open` |

```lua
CreateThread(function()
    local dict, clip = 'olu_film_hands_v2', 'extract'
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 5000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < deadline do Wait(0) end
    if not HasAnimDictLoaded(dict) then RemoveAnimDict(dict); return end
    local ms = math.floor(GetAnimDuration(dict, clip) * 1000)
    TaskPlayAnim(PlayerPedId(), dict, clip, 4.0, -4.0, ms, 48, 1.0, false, false, false)
    Wait(ms)
    RemoveAnimDict(dict)
end)
```

## Sound effects

Import files from the assets resource's `audio/wav/` into your editor or play them from your script. All 15 are mono PCM, 48 kHz, 16-bit. Each camera has its own shutter and motor. Use `<model>-shutter.wav` at exposure, `<model>-motor.wav` at first feed and `pull.wav` at extraction. Other cues are `selector`, `advance`, `timer`, `timerLast`, `page`, `bookCover`, `ratchet` and `pressPaper`. The finished ejection loop is available as `media/ejection.gif`.


## Lua API

On the client, call `exports.olu_polaroid:IsHoldingCamera()` to check the finder and `exports.olu_polaroid:TakePhoto()` to request a shot while the finder is active. Capture completes asynchronously. `GetLastCameraPhoto()` returns the latest session snapshot. Trusted server resources can call `exports.olu_polaroid:GetPhotoById(id)`. 
