-- Copy the ten entries inside your inventory item table.
return {
    ['polaroid_camera']={label='Instant Camera · 600 Classic',weight=620,stack=false,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_camera.png',export='olu_polaroid.useCamera'}},
    ['polaroid_camera_pocket']={label='Instant Camera · Pocket Instant',weight=620,stack=false,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_camera_pocket.png',export='olu_polaroid.useCamera'}},
    ['polaroid_camera_slr']={label='Instant Camera · Analog SLR',weight=620,stack=false,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_camera_slr.png',export='olu_polaroid.useCamera'}},
    ['polaroid_photo']={label='Instant Print',weight=4,stack=false,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_photo.png',export='olu_polaroid.viewItem'},buttons={{label='Mount on the wall',action=function(slot) local it=exports.ox_inventory:GetPlayerItems()[slot];if it and it.metadata and it.metadata.photo_id then exports.olu_polaroid:wallItem(it.metadata.photo_id) end end}}},
    ['polaroid_frame']={label='Standing Frame',weight=540,stack=false,consume=0,description='Place on a floor or table and mount your prints.',client={image='https://cfx-nui-ox_inventory/web/images/polaroid_frame.png',export='olu_polaroid.useFrame'}},
    ['polaroid_album']={label='Memory Album · 24 Prints',weight=280,stack=false,consume=0,useAsItem=true,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_album.png',export='olu_polaroid.viewItem'},buttons={{label='Read album',action=function(slot) TriggerServerEvent('olu:film:view',slot,1) end}}},
    ['polaroid_film_600_color']={label='600 Color · 8 Exposures',weight=120,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_film_600_color.png',export='olu_polaroid.loadPack'}},
    ['polaroid_film_600_bw']={label='600 B&W · 8 Exposures',weight=120,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_film_600_bw.png',export='olu_polaroid.loadPack'}},
    ['polaroid_film_duotone']={label='Duotone · 8 Exposures',weight=120,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_film_duotone.png',export='olu_polaroid.loadPack'}},
    ['polaroid_film_sx70']={label='SX-70 · 8 Exposures',weight=120,consume=0,client={image='https://cfx-nui-ox_inventory/web/images/polaroid_film_sx70.png',export='olu_polaroid.loadPack'}},
}
