# OULU 拍立得

[English](README.md) · [服主安装与排错](docs/usage.zh-CN.md) · [玩家玩法及物品 ID](docs/play.zh-CN.md) · [素材接口](docs/assets.zh-CN.md)

为 FiveM / GTA V Legacy 制作的即时摄影玩法，作者 **OULU**。三款相机有各自的出片口、声音和拍摄模式。玩家可以交换原片、在相纸留白署名、把照片贴进世界相框，也能双手捧起相册写下一天的回忆。

![600 Classic 出片过程](assets/oulu_camera_assets/media/ejection.gif)

| 下载 | 内容 |
| --- | --- |
| [Assets · 素材包](https://github.com/AlexWangOlu/oulu-instant-camera-assets/releases/download/v1.0.0/oulu_camera_assets-v1.0.0.zip) | 已编译的相机、相纸、立式相框、八色相册、两套动作字典、15 个 WAV 及出片预览。可单独用于其他脚本。 |
| [Script · 完整玩法](https://github.com/AlexWangOlu/oulu-instant-camera-assets/releases/download/v1.0.0/olu_polaroid-v1.0.0.zip) | 玩家拍摄和持久化、背包接入、书页和相框编辑、NPC 商店与管理台。含中英 locale、十个物品定义和图标。安装完整玩法需要两个包。 |

服务器使用 Qbox、ox_inventory、ox_lib、oxmysql、OneSync、MariaDB 和截图后端。先按[安装手册](docs/usage.zh-CN.md)完成背包接入，依次启动 `oulu_camera_assets`、`olu_polaroid`，首次启动自动建表。进服使用相机物品拍第一张。语言通过 `setr oulu_camera_locale "zh-CN"` 设置。

[下载及 SHA-256 校验](https://github.com/AlexWangOlu/oulu-instant-camera-assets/releases/tag/v1.0.0) · [许可与第三方说明](THIRD_PARTY.md)
