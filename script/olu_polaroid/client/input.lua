PolaroidInput={}
local I=PolaroidInput
local owner,mode,focused
local pending={}
local commands={proof='polaroid_proof',sequence='polaroid_sequence',frame='+polaroid_frame_interact',shop='+polaroid_shop_interact'}
local allowed={
    finder={shutter=true,up=true,down=true,filter=true,feature=true,review=true,back=true},
    hand={near=true,write=true,use=true,back=true},zoom={near=true,write=true,use=true,back=true},
    album={prev=true,next=true,back=true},place={up=true,down=true,use=true,back=true},eject={use=true}
}

function I.claim(s,nextMode)
    if owner==s and mode==nextMode then return end
    owner,mode,pending=s,nextMode,{}
    local editor=mode=='editor' or mode=='bookText'
    if editor or focused then SetNuiFocus(editor,mode=='editor') end
    if mode=='bookText' then SetNuiFocusKeepInput(false) end
    focused=editor
end
function I.release(s)
    if not owner or owner~=s then return end
    if focused then SetNuiFocus(false,false) end
    owner,mode,focused,pending=nil,nil,false,{}
end
function I.busy() return owner~=nil end
function I.pressed(s,action)
    if owner~=s then return false end
    local time=pending[action]
    pending[action]=nil
    return time~=nil and GetGameTimer()-time<250
end
function I.motion(s)
    if owner~=s or mode~='finder' then return 0,0 end
    local scale=IsUsingKeyboard(0) and 8 or 135*GetFrameTime()
    return GetDisabledControlNormal(0,1)*scale,GetDisabledControlNormal(0,2)*scale
end
function I.canUseBinding()
    return not IsPauseMenuActive() and not IsNuiFocused()
end
local function dispatch(action,down)
    if not owner or (down and not I.canUseBinding()) then return end
    if mode=='book' then owner.action(action,down)
    elseif down and allowed[mode] and allowed[mode][action] then pending[action]=GetGameTimer() end
end
local function bind(action,title,mapper,key,hold)
    local name='polaroid_'..action
    local command=hold and '+'..name or name
    commands[action]=command
    RegisterCommand(command,function() dispatch(action,true) end,false)
    if hold then RegisterCommand('-'..name,function() dispatch(action,false) end,false) end
    RegisterKeyMapping(command,PolaroidText('instant_camera')..title,mapper,key)
end
bind('shutter',PolaroidText('take_photo_handle_page'),'MOUSE_BUTTON','MOUSE_LEFT',true)
bind('near',PolaroidText('inspect_print_or_album'),'MOUSE_BUTTON','MOUSE_RIGHT')
bind('up',PolaroidText('increase_exposure_rotate_up'),'MOUSE_WHEEL','IOM_WHEEL_UP')
bind('down',PolaroidText('decrease_exposure_rotate_down'),'MOUSE_WHEEL','IOM_WHEEL_DOWN')
bind('filter',PolaroidText('change_filter'),'keyboard','G')
bind('feature',PolaroidText('camera_feature'),'keyboard','H')
bind('review',PolaroidText('review_photo'),'keyboard','R')
bind('write',PolaroidText('write_on_a_photo'),'keyboard','F')
bind('use',PolaroidText('collect_print_place_frame'),'keyboard','E')
bind('back',PolaroidText('back_put_away'),'keyboard','BACK')
bind('prev',PolaroidText('previous_page'),'keyboard','LEFT')
bind('next',PolaroidText('next_page'),'keyboard','RIGHT')
bind('cursor',PolaroidText('toggle_album_editing'),'keyboard','LMENU',true)

local glyphs={
    [100]=PolaroidText('left_click'),[101]=PolaroidText('right_click'),[102]=PolaroidText('middle_click'),[115]=PolaroidText('scroll_down'),[116]=PolaroidText('scroll_up'),
    [194]='↑',[195]='↓',[196]='←',[197]='→',[198]='Del',[199]='Esc',[200]='Ins',
    [210]='Del',[211]='Ins',[212]='End',[1000]=PolaroidText('left_shift'),[1001]=PolaroidText('right_shift'),
    [1002]='Tab',[1003]='Enter',[1004]=PolaroidText('backspace'),[1008]='Home',[1009]='PgUp',[1010]='PgDn',
    [1012]='Caps Lock',[1013]=PolaroidText('left_ctrl'),[1014]=PolaroidText('right_ctrl'),[1015]=PolaroidText('left_alt'),[1016]=PolaroidText('right_alt'),
    [1055]='Home',[1056]='PgUp',[2000]=PolaroidText('space'),[130]=PolaroidText('numpad_minus'),[131]=PolaroidText('numpad_plus')
}
for n=0,9 do glyphs[136+n]=PolaroidText('numpad')..n end
for n=1,12 do glyphs[169+n]='F'..n end
for n=1,8 do glyphs[102+n]=PolaroidText('mouse_side_button')..n end
local labels={}
function I.refreshLabels(force)
    local changed=false
    for action,command in pairs(commands) do
        local raw=GetControlInstructionalButton(0,joaat(command)|0x80000000,true) or ''
        local label=raw:match('^t_(.+)') or glyphs[tonumber(raw:match('^b_(%d+)$'))]
        if not label then label=(raw=='' or raw=='NULL' or raw=='t_') and PolaroidText('unbound') or raw end
        if labels[action]~=label then labels[action]=label;changed=true end
    end
    if changed or force then SendNUIMessage({type='polaroidBindings',keys=labels}) end
end
AddEventHandler('onClientResourceStop',function(name)
    if name==GetCurrentResourceName() then I.release(owner) end
end)
