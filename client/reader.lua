-- The reader in a patrol car: which vehicles are in front of and behind it, and the display. The server reads the plates.
local R = Config.Reader
local on = GetResourceKvpString('reader') ~= 'off' -- kept on the player's own computer
local mine, locked, asking = nil, false, false
local known = {}               -- [net id] = { at, plate, model, owner, hit }: what the server said
local beeped = {}              -- [plate] = GetGameTimer() of the last warning
local show = {}                -- front and rear: { net, plate, model, owner, hit, ready, till }
local shown                    -- the last thing sent to the page
local SKIP = { [13] = true, [14] = true, [15] = true, [16] = true, [21] = true } -- bicycles, boats, helicopters, planes, trains
A.recent = {}                  -- the last plates, for the form of the page

local function yes(v) return v == true or v == 1 end

local function patrolCar()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or IsEntityDead(ped) or not HasReader(GetEntityModel(veh)) or not NetworkGetEntityIsNetworked(veh) then return end
    if (GetPedInVehicleSeat(veh, -1) == ped or GetPedInVehicleSeat(veh, 0) == ped) and A.officer() then return veh end
end

-- Every vehicle the two cameras can see, the closest first: { veh, net, side, dist }.
local function inView()
    local out, pos = {}, GetEntityCoords(mine)
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        local at = GetEntityCoords(veh)
        local dist = #(at - pos)
        if veh ~= mine and dist <= R.range and not SKIP[GetVehicleClass(veh)] and HasPlate(GetEntityModel(veh)) and NetworkGetEntityIsNetworked(veh) then
            local off = GetOffsetFromEntityGivenWorldCoords(mine, at.x, at.y, at.z)
            local ahead = math.abs(off.y)
            if ahead > 2.0 and math.abs(off.x) <= R.width + ahead * 0.1 and math.abs(off.z) < 5.0 and yes(HasEntityClearLosToEntity(mine, veh, 17)) then
                out[#out + 1] = { veh = veh, net = NetworkGetNetworkIdFromEntity(veh), side = off.y > 0 and 'front' or 'rear', dist = dist }
            end
        end
    end
    table.sort(out, function(a, b) return a.dist < b.dist end)
    return out
end

-- What the server said about a vehicle, unless that is too old or the number belongs to another vehicle now.
local function info(v)
    local k = known[v.net]
    if k and GetGameTimer() - k.at < R.remember * 1000 and k.plate == PlateText(GetVehicleNumberPlateText(v.veh)) then return k end
end

local function remember(k)
    for i, r in ipairs(A.recent) do if r.plate == k.plate then table.remove(A.recent, i) break end end
    table.insert(A.recent, 1, { plate = k.plate, car = A.carName(k.model) })
    A.recent[9] = nil
end

local function ask(list)
    local nets = {}
    for _, v in ipairs(list) do if #nets < 8 and not info(v) then nets[#nets + 1] = v.net end end
    if #nets == 0 or asking then return end
    asking = true
    CreateThread(function()
        local res = Callback.await('scan', nets)
        asking = false
        if not res or not res.ok then return end
        for _, k in ipairs(res.list) do
            k.at = GetGameTimer()
            known[k.net] = k
        end
    end)
end

local function set(side, v, k)
    show[side] = { net = v.net, plate = PlateText(GetVehicleNumberPlateText(v.veh)), model = GetEntityModel(v.veh), owner = k and k.owner, hit = k and k.hit, ready = k ~= nil, till = show[side] and show[side].till }
end

local function look()
    local list, now = inView(), GetGameTimer()
    ask(list)
    if locked then return end
    for _, side in ipairs({ 'front', 'rear' }) do
        local s, first, wanted = show[side], nil, nil
        for _, v in ipairs(list) do
            if v.side == side then
                first = first or v
                local k = info(v)
                if k and k.hit and not wanted then wanted = v end
            end
        end
        -- A plate on the watch list goes before a closer car, and stays for a while after it is out of sight.
        if wanted then
            local k = info(wanted)
            set(side, wanted, k)
            show[side].till = now + R.hold * 1000
            if not beeped[k.plate] or now - beeped[k.plate] > 60000 then
                beeped[k.plate] = now
                remember(k)
                A.beep()
                A.notify('reader_hit', 'warn', k.plate, L('kind_' .. k.hit.kind))
            end
        elseif not (s and s.hit and s.till and now < s.till) then
            show[side] = nil
            if first then
                local k = info(first)
                set(side, first, k)
                if k and not (s and s.ready and s.plate == k.plate) then remember(k) end
            end
        end
    end
end

---------------------------------------------------------------- the display
local function row(side)
    local s = show[side]
    local r = { label = L('side_' .. side) }
    if not s then return r end
    r.plate, r.car = s.plate, A.carName(s.model)
    if s.hit then
        r.hit, r.text = true, L('kind_' .. s.hit.kind)
        if s.hit.note and s.hit.note ~= '' then r.text = r.text .. ': ' .. s.hit.note end
    elseif s.ready then r.text = s.owner and L('owner', s.owner) or L('no_entry') end
    return r
end

local function draw()
    local d = { action = 'reader', visible = false }
    if mine and on and not IsPauseMenuActive() and IsScreenFadedIn() then
        d = { action = 'reader', visible = true, position = R.position, title = L('title'), locked = locked and L('locked') or nil, rows = { row('front'), row('rear') } }
    end
    local key = json.encode(d)
    if key == shown then return end
    shown = key
    SendNUIMessage(d)
end
RegisterNUICallback('ready', function(_, cb) shown = nil cb({}) end)

CreateThread(function()
    while true do
        local veh = patrolCar()
        if veh ~= mine then mine, locked, show, known = veh, false, {}, {} end
        if mine and on then
            local ok, err = pcall(look)
            if not ok then print(('[rsg-anpr] %s'):format(err)) end
        end
        draw()
        Wait(mine and on and R.every or 1000)
    end
end)

---------------------------------------------------------------- keys
local function key(name, fn)
    local command = 'anpr' .. name
    RegisterCommand(command, function()
        if not mine or IsNuiFocused() or IsPauseMenuActive() then return end
        PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        fn()
        draw()
    end, false)
    RegisterKeyMapping(command, L('key_' .. name), 'keyboard', Config.Keys[name] or '')
end
key('toggle', function()
    on, locked, show = not on, false, {}
    SetResourceKvp('reader', on and 'on' or 'off')
    A.notify(on and 'reader_on' or 'reader_off')
end)
key('lock', function() if on and (locked or show.front or show.rear) then locked = not locked end end)
