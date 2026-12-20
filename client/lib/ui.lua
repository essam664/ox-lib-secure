-- ox_lib_secure lib UI engine (client).
-- Renders the ox_lib-compatible surfaces (inputDialog, alertDialog, context,
-- progressBar/Circle, skillCheck, textUI) in the black/red glass NUI.
-- Consumer resources reach it through import.lua events or the callback-style
-- exports below; names are namespaced ox_lib_secure so it can run next to the
-- official ox_lib without collisions. One modal at a time, FIFO queue.
OxSecure = OxSecure or {}
OxSecure.LibUI = OxSecure.LibUI or {}
local LibUI = OxSecure.LibUI

local queue = {}
local active = nil -- { id, kind, resource, reply = function(value) end }
local seq = 0
local textUIState = { open = false, text = nil }
local progressCancelRequested = false

local function clean(v, max)
    if type(v) == 'number' then v = tostring(v) end
    if type(v) ~= 'string' then return '' end
    return v:sub(1, max or 500)
end

local function clamp(v, lo, hi, default)
    v = tonumber(v)
    if not v then return default end
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

-- ---------------------------------------------------------------
-- Sanitizers: everything reaching the NUI is capped and whitelisted.
-- The NUI renders text with textContent only, so markup stays inert.
-- ---------------------------------------------------------------
local ROW_TYPES = {
    input = true, number = true, checkbox = true, select = true,
    slider = true, color = true, date = true, time = true, textarea = true
}

local function sanitizeRows(rows)
    local out = {}
    if type(rows) ~= 'table' then return out end
    for i = 1, math.min(#rows, 20) do
        local r = rows[i]
        if type(r) == 'table' and ROW_TYPES[r.type] then
            local row = {
                type = r.type,
                label = clean(r.label, 120),
                description = clean(r.description, 300),
                required = r.required == true,
                disabled = r.disabled == true,
                placeholder = clean(r.placeholder, 120),
                default = nil,
                min = tonumber(r.min), max = tonumber(r.max), step = tonumber(r.step),
                format = clean(r.format, 30)
            }
            if type(r.default) == 'string' then row.default = r.default:sub(1, 500)
            elseif type(r.default) == 'number' or type(r.default) == 'boolean' then row.default = r.default end
            if r.type == 'select' and type(r.options) == 'table' then
                row.options = {}
                for j = 1, math.min(#r.options, 50) do
                    local o = r.options[j]
                    if type(o) == 'table' then
                        row.options[#row.options + 1] = {
                            value = clean(o.value, 100),
                            label = clean(o.label or o.value, 120)
                        }
                    end
                end
            end
            out[#out + 1] = row
        end
    end
    return out
end

local function sanitizeOptions(options)
    local out = {}
    if type(options) ~= 'table' then return out end
    for i = 1, math.min(#options, 100) do
        local o = options[i]
        if type(o) == 'table' then
            local meta = {}
            if type(o.metadata) == 'table' then
                for j = 1, math.min(#o.metadata, 8) do
                    local m = o.metadata[j]
                    if type(m) == 'table' then
                        meta[#meta + 1] = { label = clean(m.label, 60), value = clean(m.value, 120) }
                    elseif type(m) == 'string' then
                        meta[#meta + 1] = { label = clean(m, 120), value = '' }
                    end
                end
            end
            out[#out + 1] = {
                index = i,
                title = clean(o.title, 140),
                description = clean(o.description, 400),
                icon = clean(o.icon, 40),
                disabled = o.disabled == true,
                readOnly = o.readOnly == true,
                arrow = o.arrow == true or o.menu ~= nil,
                menu = o.menu ~= nil and clean(o.menu, 80) or nil,
                metadata = meta,
                progress = o.progress ~= nil and clamp(o.progress, 0, 100, 0) or nil
            }
        end
    end
    return out
end

-- ---------------------------------------------------------------
-- Queue / lifecycle
-- ---------------------------------------------------------------
local startNext

local function finishActive(value)
    if not active then return end
    local done = active
    active = nil
    if OxSecure.UI and OxSecure.UI.ReleaseFocus then
        OxSecure.UI.ReleaseFocus('lib:' .. done.id)
    end
    SendNUIMessage({ action = 'libClose', id = done.id })
    if done.reply then
        local ok, err = pcall(done.reply, value)
        if not ok and Config.Debug then print('[ox_lib_secure] lib reply error: ' .. tostring(err)) end
    end
    startNext()
end

local function runProgress(req)
    local data = req.payload
    local duration = clamp(data.duration, 100, 60000, 3000)
    progressCancelRequested = false
    SendNUIMessage({
        action = 'libProgress',
        id = req.id,
        circle = req.kind == 'progressCircle',
        label = clean(data.label, 140),
        duration = duration
    })

    local ped = PlayerPedId()
    local anim = type(data.anim) == 'table' and data.anim or nil
    local prop = type(data.prop) == 'table' and data.prop or nil
    local propEntity = nil

    CreateThread(function()
        if anim and anim.dict and anim.clip then
            local dict = clean(anim.dict, 80)
            RequestAnimDict(dict)
            local deadline = GetGameTimer() + 3000
            while not HasAnimDictLoaded(dict) and GetGameTimer() < deadline do Wait(10) end
            if HasAnimDictLoaded(dict) then
                TaskPlayAnim(ped, dict, clean(anim.clip, 80), 3.0, 3.0, duration,
                    tonumber(anim.flag) or 49, 0, false, false, false)
            end
        end
        if prop and prop.model then
            local model = type(prop.model) == 'number' and prop.model or GetHashKey(clean(prop.model, 60))
            RequestModel(model)
            local deadline = GetGameTimer() + 3000
            while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(10) end
            if HasModelLoaded(model) then
                local coords = GetEntityCoords(ped)
                propEntity = CreateObject(model, coords.x, coords.y, coords.z, true, true, false)
                local pos = type(prop.pos) == 'table' and prop.pos or {}
                local rot = type(prop.rot) == 'table' and prop.rot or {}
                AttachEntityToEntity(propEntity, ped,
                    GetPedBoneIndex(ped, tonumber(prop.bone) or 60309),
                    tonumber(pos.x) or 0.0, tonumber(pos.y) or 0.0, tonumber(pos.z) or 0.0,
                    tonumber(rot.x) or 0.0, tonumber(rot.y) or 0.0, tonumber(rot.z) or 0.0,
                    true, true, false, true, 1, true)
                SetModelAsNoLongerNeeded(model)
            end
        end
    end)

    local disable = type(data.disable) == 'table' and data.disable or {}
    local startedAt = GetGameTimer()
    CreateThread(function()
        local result = true
        while GetGameTimer() - startedAt < duration do
            if progressCancelRequested then result = false break end
            if data.canCancel and IsControlJustPressed(0, 73) then -- X
                result = false break
            end
            if not data.useWhileDead and IsEntityDead(ped) then result = false break end
            if disable.move then
                DisableControlAction(0, 30, true) DisableControlAction(0, 31, true)
                DisableControlAction(0, 32, true) DisableControlAction(0, 33, true)
                DisableControlAction(0, 34, true) DisableControlAction(0, 35, true)
                DisableControlAction(0, 21, true) DisableControlAction(0, 22, true)
            end
            if disable.car then
                DisableControlAction(0, 63, true) DisableControlAction(0, 64, true)
                DisableControlAction(0, 71, true) DisableControlAction(0, 72, true)
            end
            if disable.combat then
                DisablePlayerFiring(PlayerId(), true)
                DisableControlAction(0, 24, true) DisableControlAction(0, 25, true)
                DisableControlAction(0, 37, true) DisableControlAction(0, 45, true)
            end
            if disable.mouse then
                DisableControlAction(0, 1, true) DisableControlAction(0, 2, true)
            end
            Wait(0)
        end
        if propEntity and DoesEntityExist(propEntity) then DeleteEntity(propEntity) end
        if anim and anim.dict then StopAnimTask(ped, clean(anim.dict, 80), clean(anim.clip, 80), 1.0) end
        if active and active.id == req.id then finishActive(result) end
    end)
end

local SKILL_KEYS = { e = 38, q = 44, r = 45, f = 23, space = 22, w = 32, a = 34, s = 33, d = 35 }

local function runSkillCheck(req)
    local stages = {}
    local difficulty = req.payload.difficulty
    if type(difficulty) == 'string' then
        local presets = {
            easy = { areaSize = 50, speedMultiplier = 1 },
            medium = { areaSize = 40, speedMultiplier = 1.5 },
            hard = { areaSize = 25, speedMultiplier = 2 }
        }
        stages[1] = presets[difficulty] or presets.medium
    elseif type(difficulty) == 'table' then
        for i = 1, math.min(#difficulty, 10) do
            local d = difficulty[i]
            if type(d) == 'table' then
                stages[#stages + 1] = {
                    areaSize = clamp(d.areaSize, 5, 90, 40),
                    speedMultiplier = clamp(d.speedMultiplier, 0.25, 4, 1)
                }
            elseif type(d) == 'string' then
                local presets = { easy = 50, medium = 40, hard = 25 }
                stages[#stages + 1] = { areaSize = presets[d] or 40, speedMultiplier = 1 }
            end
        end
    end
    if #stages == 0 then stages[1] = { areaSize = 40, speedMultiplier = 1 } end

    local inputs = {}
    if type(req.payload.inputs) == 'table' then
        for i = 1, math.min(#req.payload.inputs, 6) do
            local key = clean(req.payload.inputs[i], 10):lower()
            if SKILL_KEYS[key] then inputs[#inputs + 1] = key end
        end
    end
    if #inputs == 0 then inputs = { 'e' } end

    SendNUIMessage({
        action = 'libSkillCheck', id = req.id, stages = stages, inputs = inputs
    })

    -- No NUI focus: poll the configured controls and forward presses; the NUI
    -- owns the marker animation and decides hit/miss. Client-side only, so a
    -- result is never proof of honest play for the server.
    CreateThread(function()
        while active and active.id == req.id do
            for _, key in ipairs(inputs) do
                if IsControlJustPressed(0, SKILL_KEYS[key]) then
                    SendNUIMessage({ action = 'libSkillPress', id = req.id, key = key })
                end
            end
            Wait(0)
        end
    end)
    -- Safety timeout so a stuck check cannot block the queue forever.
    SetTimeout(60000, function()
        if active and active.id == req.id then finishActive(false) end
    end)
end

startNext = function()
    if active or #queue == 0 then return end
    active = table.remove(queue, 1)
    local req = active
    local data = req.payload or {}

    if req.kind == 'inputDialog' then
        if OxSecure.UI then OxSecure.UI.AcquireFocus('lib:' .. req.id) end
        SendNUIMessage({
            action = 'libInput', id = req.id,
            title = clean(data.title, 140),
            rows = sanitizeRows(data.rows),
            options = { allowCancel = not (type(data.options) == 'table' and data.options.allowCancel == false) }
        })
    elseif req.kind == 'alertDialog' then
        if OxSecure.UI then OxSecure.UI.AcquireFocus('lib:' .. req.id) end
        local labels = type(data.labels) == 'table' and data.labels or {}
        SendNUIMessage({
            action = 'libAlert', id = req.id,
            header = clean(data.header, 140),
            content = clean(data.content, 1500),
            centered = data.centered == true,
            cancel = data.cancel ~= false,
            labels = {
                confirm = clean(labels.confirm or 'تأكيد', 40),
                cancel = clean(labels.cancel or 'إلغاء', 40)
            }
        })
    elseif req.kind == 'context' then
        if OxSecure.UI then OxSecure.UI.AcquireFocus('lib:' .. req.id) end
        SendNUIMessage({
            action = 'libContext', id = req.id,
            title = clean(data.title, 140),
            canBack = data.canBack == true,
            options = sanitizeOptions(data.options)
        })
    elseif req.kind == 'progressBar' or req.kind == 'progressCircle' then
        runProgress(req)
    elseif req.kind == 'skillCheck' then
        runSkillCheck(req)
    else
        finishActive(nil)
    end
end

local function enqueue(kind, payload, resource, reply)
    seq = seq + 1
    local req = {
        id = ('sl_%d_%d'):format(GetGameTimer(), seq),
        kind = kind,
        payload = type(payload) == 'table' and payload or {},
        resource = resource,
        reply = reply
    }
    queue[#queue + 1] = req
    startNext()
    return req.id
end

-- ---------------------------------------------------------------
-- NUI result: only the active request id is honoured.
-- ---------------------------------------------------------------
RegisterNUICallback('libResult', function(data, cb)
    cb({ ok = true })
    if not active or type(data) ~= 'table' or data.id ~= active.id then return end
    if active.kind == 'progressBar' or active.kind == 'progressCircle' then return end
    finishActive(data.value)
end)

-- ---------------------------------------------------------------
-- import.lua transport (local events, filtered by resource + id)
-- ---------------------------------------------------------------
AddEventHandler('ox_lib_secure:lib:request', function(req)
    if type(req) ~= 'table' or type(req.kind) ~= 'string' then return end
    local resource = clean(req.resource, 80)
    local reqId = clean(req.id, 80)
    if resource == '' or reqId == '' then return end
    enqueue(req.kind, req.payload, resource, function(value)
        TriggerEvent('ox_lib_secure:lib:result', resource, reqId, value)
    end)
end)

AddEventHandler('ox_lib_secure:lib:cancelContext', function(resource)
    resource = clean(resource, 80)
    for i = #queue, 1, -1 do
        if queue[i].kind == 'context' and queue[i].resource == resource then
            local req = table.remove(queue, i)
            if req.reply then pcall(req.reply, nil) end
        end
    end
    if active and active.kind == 'context' and active.resource == resource then
        finishActive(nil)
    end
end)

AddEventHandler('ox_lib_secure:lib:cancelProgress', function()
    progressCancelRequested = true
end)

AddEventHandler('ox_lib_secure:lib:textUI', function(data)
    if type(data) ~= 'table' then return end
    if data.hide then
        textUIState = { open = false, text = nil }
        SendNUIMessage({ action = 'libTextUI', hide = true })
        return
    end
    local position = clean(data.position or 'right-center', 30)
    local valid = {
        ['right-center'] = true, ['left-center'] = true,
        ['top-center'] = true, ['bottom-center'] = true
    }
    if not valid[position] then position = 'right-center' end
    textUIState = { open = true, text = clean(data.text, 300) }
    SendNUIMessage({
        action = 'libTextUI', text = textUIState.text,
        position = position, icon = clean(data.icon, 40)
    })
end)

AddEventHandler('ox_lib_secure:lib:clipboard', function(text)
    SendNUIMessage({ action = 'libClipboard', text = clean(text, 2000) })
end)

-- Character switch (same account, different citizenid): close every
-- lib surface and cancel queued requests so a dialog/context/progress
-- opened for the previous character never carries into the next one.
-- Replies get nil, exactly like a cancel.
local function closeAllForCharacterSwitch()
    local queued = queue
    queue = {}
    progressCancelRequested = true
    if textUIState.open then
        textUIState = { open = false, text = nil }
        SendNUIMessage({ action = 'libTextUI', hide = true })
    end
    for _, req in ipairs(queued) do
        if req.reply then pcall(req.reply, nil) end
    end
    if active then finishActive(nil) end
end
LibUI.CloseAllForCharacterSwitch = closeAllForCharacterSwitch

for _, eventName in ipairs({
    'QBCore:Client:OnPlayerLoaded',
    'QBCore:Client:OnPlayerUnload',
    'qbx_core:client:playerLoaded',
    'qbx_core:client:playerLoggedOut',
    'esx:playerLoaded',
    'esx:onPlayerLogout',
    'ND:characterLoaded',
}) do
    RegisterNetEvent(eventName, closeAllForCharacterSwitch)
end

-- A stopping consumer must not leave a modal blocking the queue.
AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        queue = {}
        active = nil
        progressCancelRequested = true
        if OxSecure.UI then OxSecure.UI.ReleaseAllFocus() end
        return
    end
    for i = #queue, 1, -1 do
        if queue[i].resource == resource then table.remove(queue, i) end
    end
    if active and active.resource == resource then finishActive(nil) end
end)

-- ---------------------------------------------------------------
-- Callback-style exports for direct use without import.lua
-- ---------------------------------------------------------------
local function exportWithCallback(kind)
    return function(payload, cb)
        if type(cb) ~= 'function' then return false end
        enqueue(kind, payload, GetInvokingResource() or 'export', cb)
        return true
    end
end

exports('InputDialog', function(title, rows, options, cb)
    if type(options) == 'function' then cb, options = options, nil end
    if type(cb) ~= 'function' then return false end
    enqueue('inputDialog', { title = title, rows = rows, options = options },
        GetInvokingResource() or 'export', cb)
    return true
end)
exports('AlertDialog', exportWithCallback('alertDialog'))
exports('ShowContext', exportWithCallback('context'))
exports('ProgressBar', exportWithCallback('progressBar'))
exports('ProgressCircle', exportWithCallback('progressCircle'))
exports('SkillCheck', function(difficulty, inputs, cb)
    if type(inputs) == 'function' then cb, inputs = inputs, nil end
    if type(cb) ~= 'function' then return false end
    enqueue('skillCheck', { difficulty = difficulty, inputs = inputs },
        GetInvokingResource() or 'export', cb)
    return true
end)
exports('ShowTextUI', function(text, options)
    options = type(options) == 'table' and options or {}
    TriggerEvent('ox_lib_secure:lib:textUI', {
        text = text, position = options.position, icon = options.icon
    })
    return true
end)
exports('HideTextUI', function()
    TriggerEvent('ox_lib_secure:lib:textUI', { hide = true })
    return true
end)
exports('IsTextUIOpen', function() return textUIState.open end)
exports('CancelProgress', function() progressCancelRequested = true return true end)
exports('GetLibVersion', function() return Config.Version or '2.1.0' end)
