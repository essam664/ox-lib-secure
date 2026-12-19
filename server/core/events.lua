-- Client -> server surface is intentionally tiny and rate limited.
-- Clients can only acknowledge UI readiness; they cannot trigger
-- notifications, permissions or security actions.
local lastAck = {}
RegisterNetEvent('oxsecure:server:uiReady', function()
    local src = source
    local now = GetGameTimer()
    if lastAck[src] and now - lastAck[src] < 5000 then return end
    lastAck[src] = now
end)
AddEventHandler('playerDropped', function() lastAck[source] = nil end)
