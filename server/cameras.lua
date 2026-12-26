-- The cameras along the roads. The server looks at the positions of the cars itself, so nothing here depends on a player's game.
local core, guarded, fail = A.core, A.guarded, A.fail
local C = Config.Camera
local cams = {}    -- [key] = { key, label, at, row }
local inside = {}  -- [src] = the camera this driver is in front of, and the car: 'key|entity'
local seen = {}    -- [plate|camera] = os.time() it was saved
local alerted = {} -- [plate] = os.time() the police heard about it
local testing = {} -- [src] = os.time() until which the next camera reports this staff member
local TYPES = { automobile = true, bike = true }

for key, c in pairs(Config.Cameras) do cams[key] = { key = key, label = c.label, at = c.at } end

local function listFor()
    local out = {}
    for key, c in pairs(cams) do out[#out + 1] = { key = key, label = c.label, x = c.at.x, y = c.at.y, z = c.at.z } end
    return out
end
local function send(target) TriggerClientEvent('rsg-anpr:client:cams', target, listFor()) end

function A.loadCameras()
    for _, r in ipairs(MySQL.query.await('SELECT id, label, x, y, z FROM rsg_anpr_cameras') or {}) do
        cams['c' .. r.id] = { key = 'c' .. r.id, label = r.label, at = vector3(r.x + 0.0, r.y + 0.0, r.z + 0.0), row = r.id }
    end
    send(-1)
end
RegisterNetEvent('rsg-anpr:server:hello', function() if A.slow(source, 'hello', 5000) then send(source) end end)

function A.forget(src) inside[src], testing[src] = nil, nil end

---------------------------------------------------------------- a car goes past
local function at(pos)
    for key, c in pairs(cams) do
        if math.abs(pos.z - c.at.z) <= C.height and #(pos.xy - c.at.xy) <= C.radius then return key end
    end
end

-- 0 north, 1 north-east ... 7 north-west. The game counts headings the other way round.
local function direction(heading) return math.floor((360.0 - heading) % 360.0 / 45.0 + 0.5) % 8 end

local function pass(src, cam, veh, test)
    local shown = PlateText(GetVehicleNumberPlateText(veh))
    local key, now = PlateKey(shown), os.time()
    if not key then return end
    local id = key .. '|' .. cam.key
    if not test and seen[id] and now - seen[id] < C.repeatSeconds then return end
    seen[id] = now
    local model, dir = GetEntityModel(veh) & 0xFFFFFFFF, direction(GetEntityHeading(veh))
    local owner = A.ownerOf(veh, shown, key)
    local hit = A.hit(key, owner) or test and { kind = 'check', note = L('test_note') } or nil
    MySQL.insert('INSERT INTO rsg_anpr_passes (plate, shown, model, camera, dir, hit, created) VALUES (?, ?, ?, ?, ?, ?, ?)', { key, shown:sub(1, 12), model, cam.key, dir, hit and hit.kind or '', now })
    if not hit or (not test and alerted[key] and now - alerted[key] < C.alertSeconds) then return end
    alerted[key] = now
    local data = { plate = shown, model = model, kind = hit.kind, note = hit.note, owner = owner and owner.name or nil, label = cam.label, x = cam.at.x, y = cam.at.y, z = cam.at.z, dir = dir }
    for _, id2 in ipairs(A.officers()) do TriggerClientEvent('rsg-anpr:client:hit', id2, data) end
    A.log(Config.LogHits, 'hit', { src = src, title = 'Number plate on the watch list seen', level = 'info', fields = {
        { name = 'Plate', value = shown }, { name = 'Why', value = hit.kind }, { name = 'Camera', value = cam.label } } })
end

local function look()
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local ped = GetPlayerPed(src)
        local veh = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
        local key
        if veh ~= 0 and GetPlayerRoutingBucket(src) == 0 and GetPedInVehicleSeat(veh, -1) == ped and TYPES[GetVehicleType(veh)] and HasPlate(GetEntityModel(veh)) then
            key = at(GetEntityCoords(veh))
        end
        local now = key and key .. '|' .. veh or nil
        if key and inside[src] ~= now then
            local test = testing[src] and os.time() < testing[src]
            testing[src] = nil
            -- Officers on duty are not followed around.
            if test or not A.officer(src) then
                CreateThread(function()
                    local ok, err = pcall(pass, src, cams[key], veh, test)
                    if not ok then print(('^1[rsg-anpr] %s^0'):format(err)) end
                end)
            end
        end
        inside[src] = now
    end
end

CreateThread(function()
    while true do
        Wait(C.every)
        if A.ready then
            local ok, err = pcall(look)
            if not ok then print(('^1[rsg-anpr] %s^0'):format(err)) end
        end
    end
end)

CreateThread(function()
    while not A.ready do Wait(500) end
    while true do
        local now = os.time()
        MySQL.update('DELETE FROM rsg_anpr_passes WHERE created < ?', { now - C.keepHours * 3600 })
        for id, t in pairs(seen) do if now - t > C.repeatSeconds then seen[id] = nil end end
        for id, t in pairs(alerted) do if now - t > C.alertSeconds then alerted[id] = nil end end
        Wait(600000)
    end
end)

---------------------------------------------------------------- where was this car?
-- Without a plate: only the hits, so nobody can look through where everybody drove.
guarded('passes', function(src, text)
    if not A.officer(src) then return fail('err_duty') end
    if not A.slow(src, 'passes', 700) then return fail('err_busy') end
    local key = type(text) == 'string' and #text <= 24 and text:upper():gsub('[^A-Z0-9]', '') or ''
    if key ~= '' and #key < C.searchLength then return fail('err_letters', C.searchLength) end
    if key == '' and type(text) == 'string' and text:find('%S') then return fail('err_plate') end
    local where, args = "hit <> ''", { os.time() - C.keepHours * 3600 }
    if key ~= '' then where, args[2] = 'plate LIKE ?', '%' .. key .. '%' end
    local rows = MySQL.query.await(('SELECT shown, model, camera, dir, hit, created FROM rsg_anpr_passes WHERE created >= ? AND %s ORDER BY id DESC LIMIT %d'):format(where, C.rows), args) or {}
    local out = {}
    for i, r in ipairs(rows) do
        local c = cams[r.camera]
        out[i] = { shown = r.shown, model = r.model, dir = r.dir, hit = r.hit ~= '' and r.hit or nil, created = r.created, label = c and c.label or '-', x = c and c.at.x, y = c and c.at.y }
    end
    return { ok = true, rows = out, searched = key ~= '' }
end)

---------------------------------------------------------------- staff
-- /anpradmin add [name] | delete | test
if Config.StaffCommand then
    RegisterCommand(Config.StaffCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return A.notify(src, 'err_staff', 'error') end
        if not A.ready then return A.notify(src, 'err_generic', 'warn') end
        local ped = GetPlayerPed(src)
        local pos, what = ped and ped ~= 0 and GetEntityCoords(ped), args[1]
        if not pos then return end
        if what == 'test' then
            testing[src], inside[src] = os.time() + 600, nil
            return A.notify(src, 'test_ready', 'info')
        elseif what == 'add' then
            local label = A.text(table.concat(args, ' ', 2), 40)
            if not label or label == '' then return A.notify(src, 'usage', 'info', Config.StaffCommand) end
            if GetPlayerRoutingBucket(src) ~= 0 then return A.notify(src, 'err_generic', 'warn') end
            for _, c in pairs(cams) do if #(c.at - pos) < C.radius * 2 then return A.notify(src, 'err_close', 'warn', c.label) end end
            local id = MySQL.insert.await('INSERT INTO rsg_anpr_cameras (label, x, y, z) VALUES (?, ?, ?, ?)', { label, pos.x, pos.y, pos.z })
            if not id then return A.notify(src, 'err_generic', 'error') end
            cams['c' .. id] = { key = 'c' .. id, label = label, at = pos, row = id }
            A.log(Config.LogAdmin, 'admin', { src = src, title = 'ANPR camera added by staff', level = 'admin', fields = { { name = 'Place', value = label } } })
        elseif what == 'delete' then
            local best, dist
            for _, c in pairs(cams) do
                local d = #(c.at - pos)
                if d <= C.radius * 1.5 and (not dist or d < dist) then best, dist = c, d end
            end
            if not best then return A.notify(src, 'err_no_camera', 'warn') end
            if not best.row then return A.notify(src, 'err_config', 'warn') end
            MySQL.update.await('DELETE FROM rsg_anpr_cameras WHERE id = ?', { best.row })
            cams[best.key] = nil
            A.log(Config.LogAdmin, 'admin', { src = src, title = 'ANPR camera removed by staff', level = 'admin', fields = { { name = 'Place', value = best.label } } })
        else
            return A.notify(src, 'usage', 'info', Config.StaffCommand)
        end
        send(-1)
        A.notify(src, 'done', 'success')
    end, false)
end
