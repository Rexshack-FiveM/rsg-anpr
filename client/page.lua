-- The page: the watch list and where a car was seen. The server decides everything; the page only asks.
local isOpen, opening = false, false
local GENERIC = { ok = false, err = 'err_generic' }

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function open()
    if isOpen or opening or IsPauseMenuActive() or IsNuiFocused() or IsEntityDead(PlayerPedId()) then return end
    opening = true
    local data = A.request('page')
    opening = false
    if not data or isOpen or IsNuiFocused() then return end
    isOpen = true
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', data = data, recent = A.recent, labels = LocaleTable() })
    CreateThread(function()
        while isOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if IsEntityDead(PlayerPedId()) then close() end
            Wait(0)
        end
    end)
end
exports('Open', function() CreateThread(open) end)
if Config.Command then RegisterCommand(Config.Command, function() if isOpen then close() else open() end end, false) end

RegisterNUICallback('close', function(_, cb) close() cb({ ok = true }) end)
-- While a text box has the cursor the game gets no keys.
RegisterNUICallback('typing', function(data, cb)
    cb({})
    if isOpen then SetNuiFocusKeepInput(not (type(data) == 'table' and data.on == true)) end
end)
RegisterNUICallback('map', function(data, cb)
    local x, y = type(data) == 'table' and tonumber(data.x), type(data) == 'table' and tonumber(data.y)
    if isOpen and x and y then SetNewWaypoint(x + 0.0, y + 0.0) end
    cb({ ok = x ~= nil and y ~= nil })
end)

local ASKS = { add = { 'plate', 'kind', 'note' }, remove = { 'plate' }, passes = { 'text' } }
for name, fields in pairs(ASKS) do
    RegisterNUICallback(name, function(data, cb)
        if not isOpen or type(data) ~= 'table' then return cb(GENERIC) end
        local res = Callback.await(name, data[fields[1]], data[fields[2]], data[fields[3]]) or GENERIC
        for _, r in ipairs(res.rows or {}) do r.car = A.carName(r.model) end
        cb(res)
    end)
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and isOpen then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end)
