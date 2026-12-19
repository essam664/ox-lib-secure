-- ox_lib_secure client UI shell + single owner of NUI focus.
-- Every modal (dialog/context/critical/legacy panel) acquires focus through
-- here so closing one layer never drops focus while another is still open,
-- and focus is always released when the resource stops.
OxSecure = OxSecure or {}
OxSecure.UI = OxSecure.UI or {}
local UI = OxSecure.UI

local focusHolders = {}
local legacyOpen = false
local uiReady = false

local function refreshFocus()
    local any = legacyOpen
    if not any then
        for _ in pairs(focusHolders) do any = true break end
    end
    SetNuiFocus(any, any)
end

function UI.AcquireFocus(key)
    focusHolders[tostring(key)] = true
    refreshFocus()
end

function UI.ReleaseFocus(key)
    focusHolders[tostring(key)] = nil
    refreshFocus()
end

function UI.ReleaseAllFocus()
    focusHolders = {}
    legacyOpen = false
    SetNuiFocus(false, false)
end

function UI.Initialize()
    SendNUIMessage({
        action = 'setPosition',
        position = (Config.Client and Config.Client.DefaultPosition) or 'top-right'
    })
end

function UI.IsOpen() return legacyOpen end
function UI.IsReady() return uiReady end

function UI.Open(data)
    legacyOpen = true
    refreshFocus()
    SendNUIMessage({ action = 'openUI', data = data })
end

function UI.Close()
    legacyOpen = false
    refreshFocus()
    SendNUIMessage({ action = 'closeUI' })
end

function UI.Update(data)
    SendNUIMessage({ action = 'updateData', data = data })
end

RegisterNUICallback('uiReady', function(_, cb)
    uiReady = true
    cb({ ok = true })
end)

RegisterNUICallback('closeUI', function(_, cb)
    -- Legacy panel close only; lib modals close through libResult.
    if legacyOpen then UI.Close() end
    cb({ ok = true })
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() then UI.ReleaseAllFocus() end
end)
