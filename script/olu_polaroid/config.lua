PolaroidA = {
    -- 来自 GEN8 YTYP、YDR 与外部 YTD 的交叉回读，不是 Blender 材质显示名。
    screen = { txd = 'olu_polaroid', diffuse = 'polaroid_screen_d', emissive = 'polaroid_screen_e' },
    width = 512, height = 384, -- 与 68 × 51 mm 的实体面等比；静态图没有推帧。
    distance = 0.46,          -- 模型离当前游戏镜头的距离（米）；减小可近看像素。
    loadTimeout = 7000,       -- 流资产或 CEF 超时时放弃本次并回收，不留半成品。
    idleMs = 3000,            -- 最后一个引用离开便撤销替换；闲置槽最多保温三秒。
    auditMs = 30000,          -- 有活跃/闲置 DUI 时打印账目；平时不逐帧轮询。
    parts = {
        { 'cam_shutter', -0.04169316, -0.03506355, 0.04616112 },
        { 'cam_dial',     0.03728414, -0.03515763, 0.04600380 },
        { 'cam_hatch',    0.0,        -0.068,      0.002 },
    },
}
-- B：焦距固定，非玩家变焦；距离单位为米。
PolaroidB = { fov=57, blendMs=680, breathDegrees=.09 }
PolaroidShop = { account='cash', adminAce='olu_polaroid.admin' } -- Qbox cash or bank
PolaroidPhoto = { frame='classic' } -- ID from dui/frames.js; the image never contains the border.

PolaroidD = { developSeconds=90, warmFactor=.7, coldFactor=1.8, ejectMs=1200, motorDelay=400, pullMs=800, holdMs=450, wallDistance=12.0 }

-- Server and client share the same catalog; modes are gameplay designs, not manufacturer specs.
PolaroidModels = {
 classic={item='polaroid_camera',title='600 Classic',body='cam_body',outlet={x=0,y=-.070,z=.018,pitch=0},frame='classic',fov=57,feature=PolaroidText('flash_switch'),sequence=PolaroidText('side_by_side'),filters={0,1,2,4,7,8,9}},
 pocket={item='polaroid_camera_pocket',title='Pocket Instant',body='olu_cam_pocket',outlet={x=0,y=-.0835,z=-.0353,pitch=0},frame='cream',fov=65,feature=PolaroidText('3_second_self_timer'),sequence=PolaroidText('four_panel_story'),filters={0,1,3,5,9,10,12}},
 slr={item='polaroid_camera_slr',title='Analog SLR',body='olu_cam_slr',outlet={x=0,y=-.068,z=-.0484,pitch=24},frame='graphite',fov=52,feature=PolaroidText('standard_portrait_focal_length'),sequence=PolaroidText('double_exposure'),filters={0,2,3,4,5,6,7,8,10,11,12}},
}
PolaroidLooks = {[0]=PolaroidText('original'),[1]=PolaroidText('warm_amber'),[2]=PolaroidText('tungsten_blue'),[3]=PolaroidText('soft_diffusion'),[4]=PolaroidText('red_filter_monochrome'),[5]=PolaroidText('cross_process'),[6]=PolaroidText('high_contrast_silver')}
PolaroidLooks[7]=PolaroidText('cyanotype')
PolaroidLooks[8]=PolaroidText('bleach_bypass')
PolaroidLooks[9]=PolaroidText('redscale')
PolaroidLooks[10]=PolaroidText('false_color_violet')
PolaroidLooks[11]=PolaroidText('four_point_star')
PolaroidLooks[12]=PolaroidText('selective_vermilion')
