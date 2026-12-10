# 素材与脚本接口

[服主安装](usage.zh-CN.md)

## 模型与挂点

| 机型参数 | 机身模型 | 出片口局部坐标 X、Y、Z（米） | 倾角 |
| --- | --- | --- | --- |
| `classic` | `cam_body` | 0，−0.0700，+0.0180 | 0° |
| `pocket` | `olu_cam_pocket` | 0，−0.0835，−0.0353 | 0° |
| `slr` | `olu_cam_slr` | 0，−0.0680，−0.0484 | 24° |

Classic 的三个动件分别是快门 `cam_shutter`（−0.04169316，−0.03506355，0.04616112）、拨轮 `cam_dial`（0.03728414，−0.03515763，0.04600380）和舱盖 `cam_hatch`（0，−0.068，0.002）。在机身局部坐标挂接，初始旋转为零。精确值见 `config.lua`。Pocket 和 SLR 单个模型即可装配。

`paper` 的外沿为 88.9 × 107.9 毫米，纸面向局部 +Z，出片向局部 −Y。`paper_waste` 是遮光片。Classic 和相纸共用 `olu_polaroid.ytd`，屏幕漫反射、发光和相纸影像的纹理名依次为 `polaroid_screen_d`、`polaroid_screen_e`、`polaroid_image`。客户端替换同名纹理会影响所有共享该名字的实体。三套观察者机身 `olu_cam_obs1` 至 `olu_cam_obs3` 在 `olu_observers.ytd` 内有独立屏幕名，例如 `obs1_polaroid_screen_d`。

立式相框模型为 `olu_table_frame`。相册名按 `olu_album_<封皮>_<姿态>` 组合，封皮参数为 `linen`、`leather`、`indigo`、`clay`、`cream`、`graphite`、`lilac`、`ochre`；合上用 `closed`，展开用 `open`。例如 `olu_album_indigo_open` 是展开的靛蓝相册。


## 动作字典

| 游戏内动作字典 | 动作名 |
| --- | --- |
| `olu_film_hands_v2` | `raise` 举机、`aim` 瞄准、`lower` 放低、`brace` 托稳、`extract` 抽纸、`lift` 举起、`retrieve` 取出、`read` 阅读、`pocket` 收起 |
| `olu_album_reading` | `closed` 双手捧合上的书、`open` 双手捧展开的书 |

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

## 音效

成品素材的 `audio/wav/` 里有 15 个单声道 48 kHz、16 位 PCM WAV，可直接拖入剪辑软件或由脚本播放。三款机身分别使用自己的 `<机型>-shutter.wav` 和 `<机型>-motor.wav`，对应曝光瞬间和开始送纸；手抽出相纸时使用 `pull.wav`。其余提示音为 `selector`、`advance`、`timer`、`timerLast`、`page`、`bookCover`、`ratchet` 和 `pressPaper`。成品出片循环动画在 `media/ejection.gif`。


## Lua API

在客户端用 `exports.olu_polaroid:IsHoldingCamera()` 查询是否举机，正常举机时调用 `exports.olu_polaroid:TakePhoto()` 走标准快门流程。拍摄异步完成，`GetLastCameraPhoto()` 返回本次连接最近一张照片的快照。可信服务端资源可以按照片 ID 调用 `exports.olu_polaroid:GetPhotoById(id)`。
