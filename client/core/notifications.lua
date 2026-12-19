OxSecure = OxSecure or {}
OxSecure.ClientNotifications = OxSecure.ClientNotifications or {}
local N = OxSecure.ClientNotifications
local function clean(v, max) v = tostring(v or ''); return v:sub(1, max or 500) end
function N.Show(data)
    if type(data) ~= 'table' then return false end
    local duration = tonumber(data.durationMs or data.duration) or 5000
    if duration < 1000 then duration = 1000 elseif duration > 15000 then duration = 15000 end
    SendNUIMessage({ action = data.type == 'critical' and 'showCritical' or 'showNotification', notification = {
        id = clean(data.id or GetGameTimer(), 64), type = clean(data.type or 'info', 20),
        title = clean(data.title or 'إشعار', 120), body = clean(data.body or data.message or data.description, 500),
        position = clean(data.position or 'top', 20), designStyle = clean(data.designStyle or 'default', 30),
        durationMs = duration, sound = data.sound ~= false, soundName = clean(data.soundName or 'default', 30) } })
    return true
end
function N.ClearAll() SendNUIMessage({ action = 'clearAll' }) end
AddEventHandler('oxsecure:client:showNotification', function(data) N.Show(data) end)
exports('Notify', function(data) return N.Show(data) end)
exports('ClearNotifications', function() N.ClearAll(); return true end)
