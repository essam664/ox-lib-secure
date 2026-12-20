-- Public server API. Other resources should use these exports (or import.lua),
-- never reach into OxSecure internals.
local function notify(source, options)
    if not OxSecure.Notifications or not OxSecure.Notifications.Send then return false end
    if type(options) == 'string' then options = { body = options } end
    local done, ok = false, false
    OxSecure.Notifications.Send(source, options or {}, function(success) ok, done = success == true, true end)
    local deadline = GetGameTimer() + 2000
    while not done and GetGameTimer() < deadline do Wait(0) end
    return ok
end
exports('Notify', notify)
exports('NotifySuccess', function(src, title, body) return notify(src, { type = 'success', title = title, body = body }) end)
exports('NotifyError', function(src, title, body) return notify(src, { type = 'error', title = title, body = body }) end)
exports('Broadcast', function(options)
    if type(options) == 'string' then options = { body = options } end
    if OxSecure.Notifications and OxSecure.Notifications.Broadcast then OxSecure.Notifications.Broadcast(options); return true end
    return false
end)
exports('HasPermission', function(src, permission)
    return OxSecure.Permissions and OxSecure.Permissions.HasPermission and OxSecure.Permissions.HasPermission(src, permission) == true or false
end)
exports('GetPlayerRole', function(src)
    if OxSecure.Permissions and OxSecure.Permissions.GetPlayerRole then return OxSecure.Permissions.GetPlayerRole(src) end
    return nil
end)
exports('CheckRateLimit', function(src, bucket)
    if OxSecure.RateLimiter and OxSecure.RateLimiter.Check then return OxSecure.RateLimiter.Check(src, bucket or 'default') end
    return true
end)
exports('IsReady', function() return OxSecure.State and OxSecure.State.booted == true or false end)
exports('GetVersion', function() return OxSecure.Version or '2.1.0' end)
