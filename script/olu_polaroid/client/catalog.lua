-- Each body has its own inventory item. Film stock is shared by the character.
local selected='classic';local looks={};local owner,mode,detail
local refreshing=false
local function refreshBindings()
 if not mode then refreshing=false;return end
 PolaroidInput.refreshLabels()
 SetTimeout(650,refreshBindings)
end
function PolaroidHint(who,nextMode,nextDetail)
 if not nextMode and owner~=who then return end
 if owner==who and mode==nextMode and detail==nextDetail then return end
 owner=nextMode and who or nil;mode=nextMode;detail=nextDetail
 if mode and not refreshing then refreshing=true;refreshBindings() end
 SendNUIMessage({type='polaroidHint',mode=mode or false,detail=detail})
end
RegisterNUICallback('polaroidHintsReady',function(_,cb)
 cb(true)
 if mode then PolaroidInput.refreshLabels(true);SendNUIMessage({type='polaroidHint',mode=mode,detail=detail}) end
end)
function PolaroidNotice(message)
 SendNUIMessage({type='polaroidNotice',message=message})
end
function PolaroidModel()return selected end
function PolaroidLook(model)return looks[model] or 0 end
function PolaroidCycle(s)
 local list=PolaroidModels[s.model].filters;local i=1;while i<#list and list[i]~=s.look do i=i+1 end
 s.look=list[i%#list+1];looks[s.model]=s.look;PolaroidLCD.display(s)
end
function PolaroidFinderHint(s)
 if s.stage=='raising' then PolaroidHint(s,'raising');return end
 if s.countdown then PolaroidHint(s,'countdown',tostring(s.seconds));return end
 if s.proof=='view' then PolaroidHint(s,'proof',PolaroidLooks[s.look]);return end
 local step
 if s.strip then step=(PolaroidText('panel_d_4')):format(#s.tiles+1)
 elseif s.split then step=s.firstExposure and PolaroidText('right_half') or PolaroidText('left_half')
 elseif s.double then step=s.firstExposure and PolaroidText('second_exposure') or PolaroidText('first_exposure') end
 PolaroidHint(s,'finder_'..s.model..(s.canReview and '_review' or ''),step or PolaroidLooks[s.look])
end
local order={'classic','pocket','slr'}
function PolaroidOwnsBody(model)
 local body=PolaroidModels[model]
 return body and exports.ox_inventory:GetItemCount(body.item)>0
end
function PolaroidOwnedModel()
 if PolaroidOwnsBody(selected) then return selected end
 for _,id in ipairs(order) do
  if PolaroidOwnsBody(id) then selected=id;return id end
 end
end
function PolaroidChoose(model)
 if PolaroidLiveActive() or PolaroidPaper.pending() or (PolaroidInput.busy() and not PolaroidPaper.active()) then return end
 if model then
  if not PolaroidModels[model] then PolaroidNotice(PolaroidText('unknown_camera_model'));return end
  if not PolaroidOwnsBody(model) then PolaroidNotice(PolaroidText('required_in_inventory')..PolaroidModels[model].title..'。');return end
  selected=model;ExecuteCommand('polaroid_b up');return
 end
 local options={}
 for _,id in ipairs(order) do
  if PolaroidOwnsBody(id) then
   local m=PolaroidModels[id]
   options[#options+1]={title=m.title,description=m.feature..' · '..m.sequence,icon='camera',onSelect=function() PolaroidChoose(id) end}
  end
 end
 if #options==0 then PolaroidNotice(PolaroidText('you_need_an_instant_camera_in_your_inventory'));return end
 if #options==1 then options[1].onSelect();return end
 lib.registerContext({id='olu_camera_case',title=PolaroidText('choose_a_camera'),options=options});lib.showContext('olu_camera_case')
end
RegisterCommand('polaroid_model',function(_,args)PolaroidChoose(args[1])end,false)
AddEventHandler('onResourceStop',function(r)if r==GetCurrentResourceName() and owner then PolaroidHint(owner,nil) end end)
