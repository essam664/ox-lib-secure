-- ox_lib_secure client notifications.
-- Bridge: Config.NotifyBridge (config/client.lua) routes normal notifications
-- to exports['a3mk_notify']:Notify(data) when that resource is started;
-- otherwise the internal black/red glass NUI renders them. Critical stays
-- internal because it is a modal. Convar override (replicated):
--   setr ox_lib_secure_notify_bridge "internal" | "a3mk_notify"
OxSecure = OxSecure or {}
OxSecure.ClientNotifications = OxSecure.ClientNotifications or {}
local N = OxSecure.ClientNotifications

local VALID_TYPES = {
    info = true, success = true, warning = true, warn = true,
    error = true, critical = true, system = true
}
local VALID_POSITIONS = {
    top = true, ['top-right'] = true, ['top-left'] = true,
    bottom = true, ['bottom-right'] = true, ['bottom-left'] = true,
    left = true, right = true, center = true,
    ['center-left'] = true, ['center-right'] = true
}

local function clean(v, max)
    if type(v) == 'number' then v = tostring(v) end
    if type(v) ~= 'string' then return '' end
    return v:sub(1, max or 500)
end

local function bridgeResource()
    local override = GetConvar('ox_lib_secure_notify_bridge', '')
    if override == 'internal' or override == 'off' then return nil end
    if override ~= '' then return override end
    local cfg = Config.NotifyBridge or {}
    if cfg.Enabled == false then return nil end
    return cfg.Resource or 'a3mk_notify'
end

-- Normalise ox_lib-style {title, description, type, duration, position, icon}
-- and the internal {title, body, durationMs, designStyle} into one shape.
local function normalize(data)
    local ntype = clean(data.type or 'info', 20):lower()
    if ntype == 'warn' then ntype = 'warning' end
    if not VALID_TYPES[ntype] then ntype = 'info' end
    local duration = tonumber(data.durationMs or data.duration) or 5000
    if duration < 1000 then duration = 1000 elseif duration > 15000 then duration = 15000 end
    local position = clean(data.position or (Config.Client and Config.Client.DefaultPosition) or 'top-right', 20)
    if not VALID_POSITIONS[position] then position = 'top-right' end
    return {
        id = clean(data.id or GetGameTimer(), 64),
        type = ntype,
        title = clean(data.title or 'إشعار', 120),
        body = clean(data.body or data.description or data.message, 500),
        description = clean(data.description or data.body or data.message, 500),
        position = position,
        icon = clean(data.icon, 40),
        duration = duration,
        durationMs = duration,
        sound = data.sound ~= false,
        soundName = clean(data.soundName or ntype, 30)
    }
end

function N.Show(data)
    if type(data) ~= 'table' then return false end
    local n = normalize(data)

    if n.type ~= 'critical' then
        local bridge = bridgeResource()
        if bridge and GetResourceState(bridge) == 'started' then
            local ok = pcall(function()
                exports[bridge]:Notify({
                    id = n.id, title = n.title, description = n.description,
                    type = n.type, duration = n.duration, position = n.position,
                    icon = n.icon ~= '' and n.icon or nil
                })
            end)
            if ok then return true end
            -- fall through to the internal UI if the bridge errors
        end
    end

    if n.type == 'critical' and OxSecure.UI and OxSecure.UI.AcquireFocus then
        OxSecure.UI.AcquireFocus('critical')
    end
    SendNUIMessage({
        action = n.type == 'critical' and 'showCritical' or 'showNotification',
        notification = n
    })
    return true
end

function N.ClearAll()
    SendNUIMessage({ action = 'clearAll' })
    local bridge = bridgeResource()
    if bridge and GetResourceState(bridge) == 'started' then
        pcall(function() exports[bridge]:Clear() end)
    end
end

RegisterNUICallback('criticalClosed', function(_, cb)
    if OxSecure.UI and OxSecure.UI.ReleaseFocus then
        OxSecure.UI.ReleaseFocus('critical')
    end
    cb({ ok = true })
end)

-- RegisterNetEvent (not AddEventHandler): the server sends these with
-- TriggerClientEvent, which never reaches a plain local handler.
RegisterNetEvent('oxsecure:client:showNotification', function(data) N.Show(data) end)
RegisterNetEvent('ox_lib_secure:client:notify', function(data) N.Show(data) end)

exports('Notify', function(data) return N.Show(data) end)
exports('ClearNotifications', function() N.ClearAll() return true end)
