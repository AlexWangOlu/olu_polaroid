# olu_polaroid

[English](README.md) · [下载 v1.0.1](https://github.com/AlexWangOlu/olu_polaroid/releases/tag/v1.0.1) · [服主安装](docs/usage.zh-CN.md) · [玩家指南](docs/play.zh-CN.md)

![洛圣都的即时相纸。封面是一张黄昏棕榈街景的 600C 冲印样片。](docs/gallery/cover.jpg)

在洛圣都的街角按下快门，等手里的相纸慢慢显影。你可以在留白处写上日期，把原片递给同行的人；也可以把一路拍下的照片贴进相册，回家翻开那一页。**olu_polaroid** 是给 FiveM / GTA V Legacy 做的即时摄影玩法，从拍照、接片到装裱收藏，都能由玩家亲手完成。

## 三款相机，各有拍法

| 600 Classic | Pocket Instant | Analog SLR |
| --- | --- | --- |
| ![600 Classic 模型渲染](docs/gallery/classic.webp) | ![Pocket Instant 模型渲染](docs/gallery/pocket.webp) | ![Analog SLR 模型渲染](docs/gallery/slr.webp) |
| 夜里打开闪光灯拍人像，也能分两次拍左右半幅，把两个人放在同一张相纸上。 | 开三秒定时自拍，或连续拍下四个瞬间，拼成一张四格故事。 | 切换标准和人像焦段，也能让同一张相纸曝光两次，把两个场景叠在一起。 |

## 从出片到翻页

| 相机送出相纸 · 模型动效 | 相册翻页 · 界面动效 |
| --- | --- |
| ![相纸沿着 Classic 机身正面的出片口送出](assets/oulu_camera_assets/media/ejection.gif) | ![贴有照片和手记的相册随拖动翻过一页](docs/gallery/page-turn.gif) |

接住相纸，可以署名、写日期，也能把涂鸦画到最下面的白边。把立式相框摆上桌面，拖到哪里就贴在哪里；滚轮旋转，Ctrl 加滚轮缩放。想留给自己，就选一款纯色封皮，把原片和当天的手记放进同一本相册。

## FiveM 实机画面

| 角色双手捧书 | 第一人称低头看封面 |
| --- | --- |
| ![游戏里从侧面看到角色用两只手托住相册](docs/gallery/album-in-hand.webp) | ![游戏里从第一人称看到手中的布纹封皮](docs/gallery/album-first-person.webp) |

[打开完整图集，看同景滤镜对照、相框排版和相纸留白涂鸦 →](docs/gallery.zh-CN.md)

## 下载与安装

| Release 下载 | 用途 |
| --- | --- |
| [Assets 素材包](https://github.com/AlexWangOlu/olu_polaroid/releases/download/v1.0.1/oulu_camera_assets-v1.0.1.zip) | 游戏模型、编译动作和 15 个音效。只想在自己的脚本里复用道具，可以单独安装 `oulu_camera_assets`。 |
| [Script 完整玩法包](https://github.com/AlexWangOlu/olu_polaroid/releases/download/v1.0.1/olu_polaroid-v1.0.1.zip) | 完整玩法需同时安装两个包。含拍摄显影、背包物品、相册、世界相框、NPC 商店、管理员面板和中英文界面。 |

服务器需要 **Qbox、ox_inventory、ox_lib、oxmysql、MariaDB、OneSync** 和兼容 `screenshot-basic` 的截图后端。按安装手册接好背包，再依次启动 `oulu_camera_assets`、`olu_polaroid`。首次启动会自动建表。

[安装与故障排查](docs/usage.zh-CN.md) · [按键和全部十个物品 ID](docs/play.zh-CN.md) · [模型、音效与 Lua 接口](docs/assets.zh-CN.md) · [许可与第三方署名](THIRD_PARTY.md)
