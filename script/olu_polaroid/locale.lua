PolaroidLocale = GetConvar('oulu_camera_locale', 'en') == 'zh-CN' and 'zh-CN' or 'en'
local path = ('locales/%s.json'):format(PolaroidLocale)
local messages = json.decode(assert(LoadResourceFile(GetCurrentResourceName(), path), path))

function PolaroidText(key)
    return assert(messages[key], 'Missing camera locale key: ' .. key)
end

if not IsDuplicityVersion() then
    RegisterNUICallback('cameraLocale', function(_, cb)
        cb({ locale = PolaroidLocale })
    end)
end
