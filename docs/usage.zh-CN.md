# 服主安装与运维手册

[English](usage.en.md) · [玩家玩法](play.zh-CN.md) · [素材接口](assets.zh-CN.md)

## 1. 准备依赖

先确认服务器可以正常登录 Qbox 角色，普通物品能拖动、保存，oxmysql 能连接 MariaDB。脚本使用 Qbox 的角色 ID 和现金／银行账户，需要 OneSync、ox_lib、oxmysql、qbx_core、ox_inventory，以及提供客户端 `requestScreenshot(options, callback)` 的 `screenshot-basic`。如果使用声明了 `provide 'screenshot-basic'` 的 `screencapture`，启动该资源自己的名字。两种截图后端选一种。

下载与安装入口：[Qbox](https://docs.qbox.re/installation) · [ox_inventory](https://github.com/overextended/ox_inventory/releases) · [ox_lib](https://github.com/overextended/ox_lib/releases) · [oxmysql](https://github.com/overextended/oxmysql/releases) · [screenshot-basic](https://github.com/citizenfx/screenshot-basic)。有编译发行包的依赖优先选发行包。沿用 Qbox 配方中的背包框架设置、数据库连接和依赖启动顺序。

## 2. 解压两个下载包

把两个 ZIP 都解压到 `resources/[local]/`。确认路径长这样：

```text
resources/[local]/oulu_camera_assets/fxmanifest.lua
resources/[local]/oulu_camera_assets/stream/cam_body.ydr
resources/[local]/olu_polaroid/fxmanifest.lua
resources/[local]/olu_polaroid/install/
resources/[local]/olu_polaroid/prints/
```

如果下载的是仓库源码，取出 `assets/oulu_camera_assets` 和 `script/olu_polaroid` 两个内层目录。保留资源名。老服升级时先停旧版并备份。新脚本和素材分开放，旧脚本内的同名 `stream/` 不要一起启动；把玩家的 `prints/` 恢复到新脚本目录。

## 3. 接入背包

选择维护窗口，让在线角色正常保存物品。下列 `install/` 路径位于 `olu_polaroid/` 内。

1. 打开 `install/items.zh-CN.lua`（英文服使用 `items.en.lua`）。只复制 `return { ... }` **内部十条物品定义**到 `ox_inventory/data/items.lua` 的现有表里。同名旧条目就地替换，保留其他物品。把 `install/images/` 中十张 PNG 复制到 `ox_inventory/web/images/`。
2. 在 `ox_inventory/modules/items/containers.lua` 最后的 `return containers` **之前**加入一次：
   ```lua
   setContainerProperties('polaroid_album', { slots = 24, maxWeight = 120, whitelist = { 'polaroid_photo' } })
   ```
3. 在 `ox_inventory/client.lua` 找到物品使用逻辑，把打开容器的条件 `if item.metadata.container then` 改成 `if item.metadata.container and item.name ~= 'polaroid_album' then`。保留其后 `elseif data.client then` 的物品导出逻辑。这样使用相册才会双手捧起。如果你的分支已用 `data.useAsItem` 判断这个条件，包里的相册定义已配置该标记。自定义背包前端若自行拦截容器点击，也要让相册走普通使用物品流程。背包右键菜单「翻阅相册」是另一个入口。
4. 在 `ox_inventory/modules/inventory/server.lua` 中找到完整的 `function Inventory.Save(inv) ... end`，把 `install/persist.lua` 的内容粘贴到这个函数**之后**。同名导出保留一份。脚本通过它确认照片领取时玩家库存已经保存。适配的 Qbox 分支会等待 `db.savePlayer` 写入完成；自定义背包要保留这个行为。
5. 把这几处接入记入自己的背包分支，后续更新时一起合并。改过背包交互的服务器，进服后分别测试相册的「使用」和右键「翻阅」。

## 4. 配置、启动与首次验收

按已有 Qbox 启动顺序加入以下设置。中文 locale 放在脚本启动之前：

```cfg
setr oulu_camera_locale "zh-CN"
ensure oxmysql
ensure ox_lib
ensure qbx_core
ensure ox_inventory
ensure screenshot-basic
ensure oulu_camera_assets
ensure olu_polaroid
add_ace group.admin olu_polaroid.admin allow
```

英文界面使用 `setr oulu_camera_locale "en"`。语言设置覆盖游戏提示、实体相册、编辑界面、管理台和按键名称；背包条目的语言取决于第三步复制的文件。ACE 示例适用于已经加入 `group.admin` 的账号。店铺默认扣现金，需要扣银行卡就把 `config.lua` 中的 `PolaroidShop.account` 设为 `bank`。

数据库和 Qbox 角色表要先能使用。启动时脚本自动创建或更新 `olu_film_packs`、`olu_film_prints`、`olu_photo_frames` 和 `olu_film_vendors`。数据库用户需要本库的建表、改表及读写权限，迁移用到 MariaDB 的 `ADD COLUMN IF NOT EXISTS`。FXServer 进程需要能写入 `olu_polaroid/prints/`。无需手动导入 SQL，也无需配置外部图床。

维护完成后正常重启服务器，让背包重新载入物品。服务端控制台检查依赖、SQL 和导出报错，客户端 F8 检查截图和 CEF。管理员在控制台执行以下命令，把 12 换成在线玩家的服务器 ID：

```text
giveitem 12 polaroid_camera 1
giveitem 12 polaroid_film_600_color 1
giveitem 12 polaroid_frame 1
giveitem 12 polaroid_album 1
```

拍两张真实照片，一张贴相框，另一张放相册。重新连接确认位置、笔迹和书页仍然存在。让同路由桶的第二位玩家走近相框查看。管理员创建一个店铺，再用普通玩家按标价购买一件商品。

## 5. 管理与备份

管理员站到预定柜台后面，面向顾客执行 `/polaroid_admin`。进入店铺页，选择「在当前位置设店」，填写名称和店员外观，勾选商品并设置 1 到 1,000,000 的整数价格，保存。玩家靠近按 E 购买。管理页可调整价格、下架商品、撤店。相框页可查看世界总数、分页列表、传送或删除。删除有照片的相框会归档；原主人腾出背包空间后使用 `/polaroid_recover` 领回照片。

停服备份时一起保存四张相机表、角色背包及 stash／容器记录、整个 `prints/`。原图、缩略图和涂鸦文件按照片 UUID 关联；相册封面、手记和纸张位置保存在物品元数据里。还原时选同一时间点的三部分。更新资源保留照片目录和背包补丁。

## 6. 常见故障

| 看到的现象 | 排查与处理 |
| --- | --- |
| 找不到资源或依赖 | 解压后运行 `refresh`，检查多套了一层目录、资源名、OneSync 和依赖自身的启动错误。从第一步的上游入口补齐缺件。 |
| 刷不出物品／没有图标 | 合并十条定义，复制同名 PNG，重启背包并重新进服。仅重载相机不会重载物品表。 |
| 用相册只打开储物格 | 检查第三步的容器判断和前端点击逻辑，试右键「翻阅相册」。注册前发放的空相册可能缺少容器元数据，另发一本新空册验证；保留玩家已有相册。 |
| 按快门无结果或领不到照片 | 检查截图导出、持有机型、余量、闪光灯充电和上次待领取相纸。确认服务端能写入原图和缩略图，检查 SQL 日志；背包满时腾一个空格按 E 重试。 |
| 缺少 PersistFilmInventory | 按第三步第 4 项接好导出并重载背包。硬断电后若状态为 `claiming`，先核对这张照片的 UUID 是否已在角色库存，避免重复发放。 |
| 模型或捧书动作加载失败 | 确认素材资源已启动且相同模型只由一个资源加载。检查 YTYP 和两个 YCD。查看其他人的相框时站在同路由桶并走近。 |
| 相框可见、照片空白 | 检查原图与缩略图是否随升级保留下来，确认照片已贴上，走近等待背板加载；提示数据已变更时重新打开编辑器。 |
| 无管理权限／看不到 NPC | 核对当前账号的 ACE。确保店员和角色同桶、至少上架一件商品，走到 3 米内；有其他管理员改价时重新打开商店。 |
| 快门无声 | 检查游戏音量、素材资源名和 `audio/wav/` 文件。F8 可看到音频加载错误。 |
| 建表或保存失败 | 核对 oxmysql 连接、MariaDB 迁移语法、建表改表权限和照片目录的写权限；旧照片缺失需从匹配备份恢复。 |
| 按键冲突／语言没变 | 在设置 → 按键绑定 → FiveM 修改动作键，重连检查。先设置复制到客户端的 locale 再启动脚本；检查背包条目使用的语言文件。 |
| 怀疑 ZIP 损坏 | 从同一 Release 下载两份 ZIP 和 `SHA256SUMS.txt`。Linux 用 `sha256sum -c SHA256SUMS.txt`，PowerShell 用 `Get-FileHash -Algorithm SHA256 <zip>` 比对。 |
