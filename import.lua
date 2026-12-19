-- =============================================================
-- ox_lib_secure import.lua  (v2.0.0)
-- One line in the consumer fxmanifest:
--     shared_script '@ox_lib_secure/import.lua'
-- Defines `SecureLib` always. Defines `lib` (ox_lib-compatible subset)
-- only when nothing else defined it in this resource, so it works alone
-- AND next to the official ox_lib without overwriting it.
-- Policy override: OX_SECURE_LIB_ALIAS = 'never'|'force' before the import,
-- or replicated convar: setr ox_lib_secure_lib_alias "never"
-- Full compatibility table: see README.md. This is NOT 100% ox_lib.
-- =============================================================

local RESOURCE = 'ox_lib_secure'
local IS_SERVER = IsDuplicityVersion()
local CURRENT = GetCurrentResourceName()

local SecureLib = { name = 'ox_lib_secure', version = '2.0.0' }

local function started(name)
    return GetResourceState(name) == 'started'
end

local function debugLog(...)
    if GetConvar('ox_lib_secure_debug', '0') == '1' then
        print('[ox_lib_secure:import]', ...)
    end
end

SecureLib.print = {
    info = function(...) print(('[%s]'):format(CURRENT), ...) end,
    warn = function(...) print(('^3[%s]^7'):format(CURRENT), ...) end,
    error = function(...) print(('^1[%s]^7'):format(CURRENT), ...) end,
    debug = debugLog
}

-- -------------------------------------------------------------
-- Notifications: ox_lib_secure renders (and bridges to a3mk_notify
-- from its config); direct a3mk_notify fallback if it is stopped.
-- -------------------------------------------------------------
local function notifyData(data)
    if type(data) == 'string' then data = { description = data } end
    if type(data) ~= 'table' then return nil end
    return {
        id = data.id,
        title = data.title,
        description = data.description or data.body or data.message,
        body = data.body or data.description or data.message,
        type = data.type or 'info',
        duration = data.duration or data.durationMs,
        position = data.position,
        icon = data.icon,
        sound = data.sound
    }
end

if IS_SERVER then
    -- lib.notify(source, data)  (ox_lib server signature)
    function SecureLib.notify(source, data)
        local n = notifyData(data)
        if not n or not tonumber(source) then return false end
        if started(RESOURCE) then
            local ok, res = pcall(function() return exports[RESOURCE]:Notify(source, n) end)
            if ok then return res == true end
        end
        if started('a3mk_notify') then
            local ok, res = pcall(function() return exports['a3mk_notify']:Notify(source, n) end)
            if ok then return res == true end
        end
        return false
    end
else
    -- lib.notify(data)  (ox_lib client signature)
    function SecureLib.notify(data)
        local n = notifyData(data)
        if not n then return false end
        if started(RESOURCE) then
            local ok, res = pcall(function() return exports[RESOURCE]:Notify(n) end)
            if ok then return res == true end
        end
        if started('a3mk_notify') then
            local ok, res = pcall(function() return exports['a3mk_notify']:Notify(n) end)
            if ok then return res == true end
        end
        return false
    end
end

-- -------------------------------------------------------------
-- Callbacks (client <-> server), ox_lib-style signatures.
-- Transport events are namespaced ox_lib_secure:cb:* and filtered by
-- consumer resource name, so several consumers never cross-talk and
-- the official ox_lib transport is untouched.
-- Server handlers MUST validate source/args: client input is untrusted.
-- -------------------------------------------------------------
local cbSeq = 0
local function nextId()
    cbSeq = cbSeq + 1
    return ('%s:%d:%d'):format(CURRENT, GetGameTimer(), cbSeq)
end

local function pack(...)
    return { n = select('#', ...), ... }
end

local function argsSane(args)
    if args.n > 10 then return false end
    for i = 1, args.n do
        local v = args[i]
        if type(v) == 'string' and #v > 2000 then return false end
        if type(v) == 'table' then
            local count = 0
            for _ in pairs(v) do count = count + 1 if count > 100 then return false end end
        end
    end
    return true
end

local callback = {}

if IS_SERVER then
    local handlers = {}
    local pending = {} -- reqId -> { resolve, deadline }
    local buckets = {} -- source -> { count, windowStart }

    local function rateOk(source)
        local now = GetGameTimer()
        local b = buckets[source]
        if not b or now - b.windowStart >= 10000 then
            buckets[source] = { count = 1, windowStart = now }
            return true
        end
        b.count = b.count + 1
        return b.count <= 30
    end

    AddEventHandler('playerDropped', function() buckets[source] = nil end)

    -- lib.callback.register(name, function(source, ...) return ... end)
    function callback.register(name, handler)
        if type(name) == 'string' and type(handler) == 'function' then
            handlers[name] = handler
        end
    end

    RegisterNetEvent('ox_lib_secure:cb:reqServer', function(resource, name, reqId, ...)
        local src = source
        if resource ~= CURRENT or type(name) ~= 'string' or type(reqId) ~= 'string' then return end
        if not rateOk(src) then return end
        local handler = handlers[name]
        if not handler then return end
        local args = pack(...)
        if not argsSane(args) then return end
        CreateThread(function()
            local results = pack(pcall(handler, src, table.unpack(args, 1, args.n)))
            if results[1] then
                TriggerClientEvent('ox_lib_secure:cb:resClient', src, CURRENT, reqId,
                    table.unpack(results, 2, results.n))
            else
                debugLog('callback error', name, tostring(results[2]))
                TriggerClientEvent('ox_lib_secure:cb:resClient', src, CURRENT, reqId, nil)
            end
        end)
    end)

    RegisterNetEvent('ox_lib_secure:cb:resServer', function(resource, reqId, ...)
        -- `source` here is the answering client; only the request we sent
        -- to that exact player may resolve.
        if resource ~= CURRENT or type(reqId) ~= 'string' then return end
        local entry = pending[reqId]
        if not entry or entry.target ~= source then return end
        pending[reqId] = nil
        entry.resolve(pack(...))
    end)

    local function requestClient(name, target, ...)
        local reqId = nextId()
        local p = promise.new()
        pending[reqId] = { target = target, resolve = function(v) p:resolve(v) end }
        TriggerClientEvent('ox_lib_secure:cb:reqClient', target, CURRENT, name, reqId, ...)
        SetTimeout(10000, function()
            if pending[reqId] then
                pending[reqId] = nil
                p:resolve(pack(nil))
            end
        end)
        return p
    end

    -- lib.callback.await(name, source, ...)
    function callback.await(name, target, ...)
        if type(name) ~= 'string' or not tonumber(target) then return nil end
        local results = Citizen.Await(requestClient(name, target, ...))
        return table.unpack(results, 1, results.n)
    end

    setmetatable(callback, {
        __call = function(_, name, target, cb, ...)
            -- lib.callback(name, source, cb, ...)
            if type(cb) ~= 'function' then return end
            local args = pack(...)
            CreateThread(function()
                local results = Citizen.Await(requestClient(name, target, table.unpack(args, 1, args.n)))
                cb(table.unpack(results, 1, results.n))
            end)
        end
    })
else
    local handlers = {}
    local pending = {}
    local lastTrigger = {}

    -- lib.callback.register(name, function(...) return ... end) -- server -> client
    function callback.register(name, handler)
        if type(name) == 'string' and type(handler) == 'function' then
            handlers[name] = handler
        end
    end

    RegisterNetEvent('ox_lib_secure:cb:resClient', function(resource, reqId, ...)
        if resource ~= CURRENT or type(reqId) ~= 'string' then return end
        local entry = pending[reqId]
        if not entry then return end
        pending[reqId] = nil
        entry(pack(...))
    end)

    RegisterNetEvent('ox_lib_secure:cb:reqClient', function(resource, name, reqId, ...)
        if resource ~= CURRENT or type(name) ~= 'string' or type(reqId) ~= 'string' then return end
        local handler = handlers[name]
        if not handler then return end
        local args = pack(...)
        CreateThread(function()
            local results = pack(pcall(handler, table.unpack(args, 1, args.n)))
            if results[1] then
                TriggerServerEvent('ox_lib_secure:cb:resServer', CURRENT, reqId,
                    table.unpack(results, 2, results.n))
            else
                TriggerServerEvent('ox_lib_secure:cb:resServer', CURRENT, reqId, nil)
            end
        end)
    end)

    local function requestServer(name, delay, ...)
        if type(delay) == 'number' and delay > 0 then
            local now = GetGameTimer()
            if lastTrigger[name] and now - lastTrigger[name] < delay then
                return nil -- throttled (ox_lib delay semantics, simplified)
            end
            lastTrigger[name] = now
        end
        local reqId = nextId()
        local p = promise.new()
        pending[reqId] = function(v) p:resolve(v) end
        TriggerServerEvent('ox_lib_secure:cb:reqServer', CURRENT, name, reqId, ...)
        SetTimeout(10000, function()
            if pending[reqId] then
                pending[reqId] = nil
                p:resolve(pack(nil))
            end
        end)
        return p
    end

    -- lib.callback.await(name, delay, ...)
    function callback.await(name, delay, ...)
        if type(name) ~= 'string' then return nil end
        local p = requestServer(name, delay, ...)
        if not p then return nil end
        local results = Citizen.Await(p)
        return table.unpack(results, 1, results.n)
    end

    setmetatable(callback, {
        __call = function(_, name, delay, cb, ...)
            -- lib.callback(name, delay, cb, ...)
            if type(cb) ~= 'function' then return end
            local args = pack(...)
            CreateThread(function()
                local p = requestServer(name, delay, table.unpack(args, 1, args.n))
                if not p then cb(nil) return end
                local results = Citizen.Await(p)
                cb(table.unpack(results, 1, results.n))
            end)
        end
    })
end

SecureLib.callback = callback

-- -------------------------------------------------------------
-- Client-only UI + helpers
-- -------------------------------------------------------------
if not IS_SERVER then
    local uiSeq = 0
    local uiPending = {}

    AddEventHandler('ox_lib_secure:lib:result', function(resource, reqId, value)
        if resource ~= CURRENT then return end
        local entry = uiPending[reqId]
        if not entry then return end
        uiPending[reqId] = nil
        entry(value)
    end)

    local function uiRequest(kind, payload)
        if not started(RESOURCE) then return nil end
        uiSeq = uiSeq + 1
        local reqId = ('%s:ui:%d:%d'):format(CURRENT, GetGameTimer(), uiSeq)
        local p = promise.new()
        uiPending[reqId] = function(v) p:resolve(v) end
        TriggerEvent('ox_lib_secure:lib:request', {
            resource = CURRENT, id = reqId, kind = kind, payload = payload
        })
        return Citizen.Await(p)
    end

    -- lib.inputDialog(title, rows, options?) -> table|nil
    function SecureLib.inputDialog(title, rows, options)
        return uiRequest('inputDialog', { title = title, rows = rows, options = options })
    end

    -- lib.alertDialog({header, content, centered, cancel, labels}) -> 'confirm'|'cancel'|nil
    function SecureLib.alertDialog(data)
        return uiRequest('alertDialog', data)
    end

    -- Context menus: onSelect/event stay in this resource; only serialisable
    -- descriptors cross to the NUI engine.
    local contexts = {}
    local contextOpen = false

    function SecureLib.registerContext(data)
        if type(data) == 'table' and type(data.id) == 'string' then
            contexts[data.id] = data
        end
    end

    local function showContext(id, history)
        local menu = contexts[id]
        if not menu then return end
        contextOpen = true
        local options = {}
        local raw = type(menu.options) == 'table' and menu.options or {}
        for i = 1, #raw do
            local o = raw[i]
            if type(o) == 'table' then
                options[i] = {
                    title = o.title, description = o.description, icon = o.icon,
                    disabled = o.disabled, readOnly = o.readOnly, arrow = o.arrow,
                    menu = o.menu, metadata = o.metadata, progress = o.progress
                }
            end
        end
        local value = uiRequest('context', {
            title = menu.title, options = options, canBack = #history > 0 or menu.menu ~= nil
        })
        contextOpen = false
        if type(value) ~= 'table' then return end
        if value.action == 'back' then
            local parent = table.remove(history) or menu.menu
            if parent then showContext(parent, history) end
            return
        end
        local chosen = raw[tonumber(value.index) or 0]
        if type(chosen) ~= 'table' or chosen.disabled or chosen.readOnly then return end
        if chosen.menu and contexts[chosen.menu] then
            history[#history + 1] = id
            showContext(chosen.menu, history)
            return
        end
        if type(chosen.onSelect) == 'function' then
            local ok, err = pcall(chosen.onSelect, chosen.args)
            if not ok then debugLog('context onSelect error', tostring(err)) end
        elseif type(chosen.event) == 'string' then
            if chosen.serverEvent then
                TriggerServerEvent(chosen.event, chosen.args)
            else
                TriggerEvent(chosen.event, chosen.args)
            end
        end
    end

    -- lib.showContext(id) -- non-blocking, like ox_lib
    function SecureLib.showContext(id)
        CreateThread(function() showContext(id, {}) end)
    end

    function SecureLib.hideContext()
        TriggerEvent('ox_lib_secure:lib:cancelContext', CURRENT)
        contextOpen = false
    end

    function SecureLib.getOpenContext()
        return contextOpen and true or nil
    end

    -- Progress
    local progressActive = false
    local function progress(kind, data)
        if type(data) ~= 'table' then return false end
        progressActive = true
        local result = uiRequest(kind, data)
        progressActive = false
        return result == true
    end
    function SecureLib.progressBar(data) return progress('progressBar', data) end
    function SecureLib.progressCircle(data) return progress('progressCircle', data) end
    function SecureLib.progressActive() return progressActive end
    function SecureLib.cancelProgress()
        TriggerEvent('ox_lib_secure:lib:cancelProgress')
    end

    -- lib.skillCheck(difficulty, inputs?) -> boolean (client-side only)
    function SecureLib.skillCheck(difficulty, inputs)
        return uiRequest('skillCheck', { difficulty = difficulty, inputs = inputs }) == true
    end

    -- Text UI
    local textUIOpen = false
    function SecureLib.showTextUI(text, options)
        options = type(options) == 'table' and options or {}
        textUIOpen = true
        TriggerEvent('ox_lib_secure:lib:textUI', {
            text = text, position = options.position, icon = options.icon
        })
    end
    function SecureLib.hideTextUI()
        textUIOpen = false
        TriggerEvent('ox_lib_secure:lib:textUI', { hide = true })
    end
    function SecureLib.isTextUIOpen() return textUIOpen end

    function SecureLib.setClipboard(text)
        TriggerEvent('ox_lib_secure:lib:clipboard', tostring(text or ''))
    end

    -- Asset request helpers with timeout (ox_lib signatures, simplified)
    local function requestAsset(requestFn, loadedFn, asset, timeout)
        requestFn(asset)
        local deadline = GetGameTimer() + (tonumber(timeout) or 5000)
        while not loadedFn(asset) do
            if GetGameTimer() > deadline then return false end
            Wait(10)
        end
        return true
    end
    function SecureLib.requestAnimDict(dict, timeout)
        return requestAsset(RequestAnimDict, HasAnimDictLoaded, dict, timeout)
    end
    function SecureLib.requestAnimSet(set, timeout)
        return requestAsset(RequestAnimSet, HasAnimSetLoaded, set, timeout)
    end
    function SecureLib.requestModel(model, timeout)
        if type(model) == 'string' then model = GetHashKey(model) end
        return requestAsset(RequestModel, HasModelLoaded, model, timeout)
    end
    function SecureLib.requestTextureDict(dict, timeout)
        return requestAsset(RequestStreamedTextureDict, HasStreamedTextureDictLoaded, dict, timeout)
    end
    function SecureLib.requestNamedPtfxAsset(asset, timeout)
        return requestAsset(RequestNamedPtfxAsset, HasNamedPtfxAssetLoaded, asset, timeout)
    end
    function SecureLib.requestWeaponAsset(weapon, timeout)
        if type(weapon) == 'string' then weapon = GetHashKey(weapon) end
        RequestWeaponAsset(weapon, 31, 0)
        local deadline = GetGameTimer() + (tonumber(timeout) or 5000)
        while not HasWeaponAssetLoaded(weapon) do
            if GetGameTimer() > deadline then return false end
            Wait(10)
        end
        return true
    end

    -- Keybind (ox_lib addKeybind, simplified)
    function SecureLib.addKeybind(data)
        if type(data) ~= 'table' or type(data.name) ~= 'string' then return end
        local command = ('+oxsecure_%s_%s'):format(CURRENT, data.name)
        RegisterCommand(command, function()
            if type(data.onPressed) == 'function' then pcall(data.onPressed, data) end
        end, false)
        RegisterCommand(('-oxsecure_%s_%s'):format(CURRENT, data.name), function()
            if type(data.onReleased) == 'function' then pcall(data.onReleased, data) end
        end, false)
        RegisterKeyMapping(command, tostring(data.description or data.name),
            tostring(data.defaultMapper or 'keyboard'), tostring(data.defaultKey or ''))
    end

    -- ---------------------------------------------------------
    -- Zones & points (simple polling versions; inside/nearby fire
    -- on the poll tick, not every frame -- see README)
    -- ---------------------------------------------------------
    local zones = {}
    local points = {}
    local pollStarted = false

    local function toVec(v)
        if type(v) ~= 'table' and type(v) ~= 'vector3' then return nil end
        return { x = tonumber(v.x) or 0.0, y = tonumber(v.y) or 0.0, z = tonumber(v.z) or 0.0 }
    end

    local function zoneContains(zone, coords)
        if zone.kind == 'sphere' then
            local dx, dy, dz = coords.x - zone.coords.x, coords.y - zone.coords.y, coords.z - zone.coords.z
            return (dx * dx + dy * dy + dz * dz) <= zone.radius * zone.radius
        elseif zone.kind == 'box' then
            local dx, dy, dz = coords.x - zone.coords.x, coords.y - zone.coords.y, coords.z - zone.coords.z
            if zone.rotation ~= 0 then
                local rad = math.rad(-zone.rotation)
                local cos, sin = math.cos(rad), math.sin(rad)
                dx, dy = dx * cos - dy * sin, dx * sin + dy * cos
            end
            return math.abs(dx) <= zone.size.x / 2
                and math.abs(dy) <= zone.size.y / 2
                and math.abs(dz) <= zone.size.z / 2
        elseif zone.kind == 'poly' then
            if math.abs(coords.z - zone.coords.z) > zone.thickness / 2 then return false end
            local inside = false
            local pts = zone.points
            local j = #pts
            for i = 1, #pts do
                local xi, yi, xj, yj = pts[i].x, pts[i].y, pts[j].x, pts[j].y
                if ((yi > coords.y) ~= (yj > coords.y))
                    and (coords.x < (xj - xi) * (coords.y - yi) / (yj - yi) + xi) then
                    inside = not inside
                end
                j = i
            end
            return inside
        end
        return false
    end

    local function ensurePoll()
        if pollStarted then return end
        pollStarted = true
        CreateThread(function()
            while true do
                local coords = GetEntityCoords(PlayerPedId())
                local c = { x = coords.x, y = coords.y, z = coords.z }
                for zone in pairs(zones) do
                    local inside = zoneContains(zone, c)
                    if inside and not zone.isInside then
                        zone.isInside = true
                        if zone.onEnter then pcall(zone.onEnter, zone) end
                    elseif not inside and zone.isInside then
                        zone.isInside = false
                        if zone.onExit then pcall(zone.onExit, zone) end
                    elseif inside and zone.inside then
                        pcall(zone.inside, zone)
                    end
                end
                for point in pairs(points) do
                    local dx, dy, dz = c.x - point.coords.x, c.y - point.coords.y, c.z - point.coords.z
                    local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                    point.currentDistance = dist
                    local near = dist <= point.distance
                    if near and not point.isNear then
                        point.isNear = true
                        if point.onEnter then pcall(point.onEnter, point) end
                    elseif not near and point.isNear then
                        point.isNear = false
                        if point.onExit then pcall(point.onExit, point) end
                    elseif near and point.nearby then
                        pcall(point.nearby, point)
                    end
                end
                Wait(200)
            end
        end)
    end

    local function makeZone(kind, data)
        if type(data) ~= 'table' then return nil end
        local zone = {
            kind = kind,
            coords = toVec(data.coords),
            radius = tonumber(data.radius) or 2.0,
            size = toVec(data.size) or { x = 2.0, y = 2.0, z = 2.0 },
            rotation = tonumber(data.rotation) or 0.0,
            thickness = tonumber(data.thickness) or 4.0,
            onEnter = data.onEnter, onExit = data.onExit, inside = data.inside,
            isInside = false
        }
        if kind == 'poly' then
            zone.points = {}
            if type(data.points) == 'table' then
                for i = 1, #data.points do
                    local p = toVec(data.points[i])
                    if p then zone.points[#zone.points + 1] = p end
                end
            end
            if #zone.points < 3 then return nil end
            if not zone.coords then zone.coords = zone.points[1] end
        end
        if not zone.coords then return nil end
        function zone:remove() zones[self] = nil end
        function zone:contains(coords)
            local c = toVec(coords)
            return c ~= nil and zoneContains(self, c)
        end
        zones[zone] = true
        ensurePoll()
        return zone
    end

    SecureLib.zones = {
        sphere = function(data) return makeZone('sphere', data) end,
        box = function(data) return makeZone('box', data) end,
        poly = function(data) return makeZone('poly', data) end
    }

    SecureLib.points = {
        new = function(data)
            if type(data) ~= 'table' then return nil end
            local point = {
                coords = toVec(data.coords),
                distance = tonumber(data.distance) or 5.0,
                onEnter = data.onEnter, onExit = data.onExit, nearby = data.nearby,
                currentDistance = nil, isNear = false
            }
            if not point.coords then return nil end
            function point:remove() points[self] = nil end
            points[point] = true
            ensurePoll()
            return point
        end
    }
end

-- -------------------------------------------------------------
-- Server-only extras
-- -------------------------------------------------------------
if IS_SERVER then
    -- lib.addCommand(name, {help, params, restricted}, cb) -- simplified
    function SecureLib.addCommand(name, props, cb)
        if type(props) == 'function' then cb, props = props, {} end
        if type(name) ~= 'string' or type(cb) ~= 'function' then return end
        props = type(props) == 'table' and props or {}
        RegisterCommand(name, function(source, args)
            if props.restricted and source ~= 0
                and not IsPlayerAceAllowed(source, ('command.%s'):format(name)) then
                return
            end
            local ok, err = pcall(cb, source, args)
            if not ok then debugLog('addCommand error', name, tostring(err)) end
        end, props.restricted == true)
    end
end

-- -------------------------------------------------------------
-- Backwards-compatible OxSecure surface (v1)
-- -------------------------------------------------------------
OxSecure = OxSecure or {}
if IS_SERVER then
    function OxSecure.Notify(source, options) return SecureLib.notify(source, options) end
    function OxSecure.HasPermission(source, permission)
        if not started(RESOURCE) then return false end
        return exports[RESOURCE]:HasPermission(source, permission) == true
    end
else
    function OxSecure.NotifyClient(options) return SecureLib.notify(options) end
end

-- -------------------------------------------------------------
-- Publish: SecureLib always; lib only per policy, never silently
-- overwriting the official ox_lib table.
-- -------------------------------------------------------------
_G.SecureLib = SecureLib

local policy = _G.OX_SECURE_LIB_ALIAS or GetConvar('ox_lib_secure_lib_alias', 'auto')
if policy == 'force' then
    _G.lib = SecureLib
elseif policy ~= 'never' and _G.lib == nil then
    _G.lib = SecureLib
end
