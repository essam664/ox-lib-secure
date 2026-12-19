-- One-line linking for other resources:
--   shared_script '@ox_lib_secure/import.lua'
-- then OxSecure.Notify(...) on server / OxSecure.NotifyClient(...) on client.
OxSecure = OxSecure or {}
local resource = 'ox_lib_secure'
if IsDuplicityVersion() then
    function OxSecure.Notify(source, options)
        if GetResourceState(resource) ~= 'started' then return false end
        return exports[resource]:Notify(source, options)
    end
    function OxSecure.HasPermission(source, permission)
        if GetResourceState(resource) ~= 'started' then return false end
        return exports[resource]:HasPermission(source, permission)
    end
else
    function OxSecure.NotifyClient(options)
        if GetResourceState(resource) ~= 'started' then return false end
        return exports[resource]:Notify(options)
    end
end
