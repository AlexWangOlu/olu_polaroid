-- Copy the ten entries inside your inventory item table.
return {
    ['polaroid_camera']={label='拍立得 · 600 Classic',weight=620,stack=false,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_camera.png',export='olu_polaroid.useCamera'}},
    ['polaroid_camera_pocket']={label='拍立得 · Pocket Instant',weight=620,stack=false,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_camera_pocket.png',export='olu_polaroid.useCamera'}},
    ['polaroid_camera_slr']={label='拍立得 · Analog SLR',weight=620,stack=false,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_camera_slr.png',export='olu_polaroid.useCamera'}},
    ['polaroid_photo']={label='即时相纸',weight=4,stack=false,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_photo.png',export='olu_polaroid.viewItem'},buttons={{label='贴在面前的墙上',action=function(slot) local it=exports.ox_inventory:GetPlayerItems()[slot];if it and it.metadata and it.metadata.photo_id then exports.olu_polaroid:wallItem(it.metadata.photo_id) end end}}},
    ['polaroid_frame']={label='立式相框',weight=540,stack=false,consume=0,description='摆在地面或桌面，贴上你的即时照片。',client={image='https://cfx-nui-ox_inventory/web/images/polaroid_frame.png',export='olu_polaroid.useFrame'}},
    ['polaroid_album']={label='相册 · 24 张',weight=280,stack=false,consume=0,useAsItem=true,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_album.png',export='olu_polaroid.viewItem'},buttons={{label='翻阅相册',action=function(slot) TriggerServerEvent('olu:film:view',slot,1) end}}},
    ['polaroid_film_600_color']={label='600 彩色片盒 · 8 张',weight=120,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_film_600_color.png',export='olu_polaroid.loadPack'}},
    ['polaroid_film_600_bw']={label='600 黑白片盒 · 8 张',weight=120,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_film_600_bw.png',export='olu_polaroid.loadPack'}},
    ['polaroid_film_duotone']={label='Duotone 片盒 · 8 张',weight=120,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_film_duotone.png',export='olu_polaroid.loadPack'}},
    ['polaroid_film_sx70']={label='SX-70 片盒 · 8 张',weight=120,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_film_sx70.png',export='olu_polaroid.loadPack'}},
}
