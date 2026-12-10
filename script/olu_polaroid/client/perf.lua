-- Same-scene frame sampler. Nothing runs unless explicitly started from F8.
local sampling=false
RegisterCommand('polaroid_fps',function(_,args)
 local label=args[1];if sampling or (label~='baseline' and label~='finder') then return end
 local expected=label=='finder';if PolaroidLiveActive()~=expected then print('[polaroid:perf] wrong view for '..label);return end;sampling=true
 CreateThread(function() local frames=0;local start=GetGameTimer();while GetGameTimer()-start<30000 do Wait(0);if PolaroidLiveActive()~=expected or IsPauseMenuActive() then sampling=false;print('[polaroid:perf] invalidated');return end;frames=frames+1 end;print(('[polaroid:perf] %s %.2f FPS frames=%d elapsed=%dms'):format(label,frames*1000/(GetGameTimer()-start),frames,GetGameTimer()-start));sampling=false end)
end,false)
