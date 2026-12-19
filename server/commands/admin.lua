RegisterCommand('oxsecure', function(src, args)
    if src ~= 0 and not IsPlayerAceAllowed(src, 'ox_lib_secure.admin') then
        TriggerClientEvent('oxsecure:client:showError', src, { title = 'صلاحية', body = 'ليس لديك صلاحية.' })
        return
    end
    local sub = args[1] or 'status'
    if sub == 'status' then
        print(('[ox_lib_secure] version=%s booted=%s dbReady=%s'):format(OxSecure.Version or '?', tostring(OxSecure.State and OxSecure.State.booted), tostring(OxSecure.State and OxSecure.State.dbReady)))
    elseif sub == 'test' and src ~= 0 then
        exports[GetCurrentResourceName()]:Notify(src, { type = 'success', title = 'ox_lib_secure', body = 'الإشعارات شغالة.' })
    else
        print('[ox_lib_secure] usage: /oxsecure status|test')
    end
end, false)
