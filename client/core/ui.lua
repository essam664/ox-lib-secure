OxSecure = OxSecure or {}
OxSecure.UI = OxSecure.UI or {}
local UI = OxSecure.UI
local isOpen, uiReady = false, false
function UI.Initialize() SendNUIMessage({ action = 'setPosition', position = (Config.Client and Config.Client.DefaultPosition) or 'top' }) end
function UI.IsOpen() return isOpen end
function UI.Open(data) isOpen = true; SetNuiFocus(true, true); SendNUIMessage({ action = 'openUI', data = data }) end
function UI.Close() isOpen = false; SetNuiFocus(false, false); SendNUIMessage({ action = 'closeUI' }) end
function UI.Update(data) SendNUIMessage({ action = 'updateData', data = data }) end
RegisterNUICallback('uiReady', function(_, cb) uiReady = true; cb({ ok = true }) end)
RegisterNUICallback('closeUI', function(_, cb) UI.Close(); cb({ ok = true }) end)
AddEventHandler('onClientResourceStop', function(r) if r == GetCurrentResourceName() then SetNuiFocus(false, false) end end)
