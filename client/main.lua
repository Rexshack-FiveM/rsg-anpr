-- The cameras along the roads as players see them, and hits. The other client files use the table A.
A = { player = GetResourceState('rsg-core') == 'started' and exports['rsg-core']:GetPlayerData() or nil }
AddEventHandler('rsg-core:client:dataChanged', function(data) A.player = data end)

local cams, poles, blips = {}, {}, {} -- poles: [key] = entity
local hits = {} -- [plate] = blip

function A.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind or 'info', icon = 'shield' }) end
function A.request(name, ...)
    local res = Callback.await(name, ...) or { ok = false, err = 'err_generic' }
    if res.ok then return res end
    A.notify(res.err or 'err_generic', 'warn', res.arg)
end

-- Working for the police, and on duty when rsg-police runs. The server checks this again.
function A.officer()
    local p = A.player
    if not p or not p.job or p.job.name ~= Config.Job then return false end
    if GetResourceState('rsg-police') ~= 'started' then return true end
    local ok, on = pcall(function() return exports['rsg-police']:IsOnDuty() end)
    return ok and on == true
end

function A.carName(model)
    local label = GetLabelText(GetDisplayNameFromVehicleModel(model))
    return label ~= 'NULL' and label or nil
end

local function blip(x, y, z, look, text)
    local b = AddBlipForCoord(x, y, z)
    SetBlipSprite(b, look.sprite)
    SetBlipColour(b, look.colour)
    SetBlipScale(b, look.scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(b)
    return b
end
local function unblip(b) if b and DoesBlipExist(b) then RemoveBlip(b) end end

---------------------------------------------------------------- poles
local function removePole(key)
    if poles[key] and DoesEntityExist(poles[key]) then DeleteEntity(poles[key]) end
    poles[key] = nil
end

-- At the side of the road closest to the point of the camera. The game only knows roads that are loaded, so this can take a few tries.
local function putPole(key, c)
    local found, node, heading = GetClosestVehicleNodeWithHeading(c.x, c.y, c.z, 1, 3.0, 0)
    if not found or #(node - vector3(c.x, c.y, c.z)) > 40.0 then return end
    local ok, side = GetRoadBoundaryUsingHeading(node.x, node.y, node.z, heading)
    if not ok or type(side) ~= 'vector3' or #(side - node) < 1.0 or #(side - node) > 40.0 then return end
    local out = (side - node) / #(side - node)
    local spot = side + out * 1.0
    local model = joaat(Config.Pole.model)
    if not IsModelInCdimage(model) then return end
    RequestModel(model)
    local limit = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < limit do Wait(0) end
    if not HasModelLoaded(model) or not cams[key] then return end
    local obj = CreateObjectNoOffset(model, spot.x, spot.y, spot.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if obj == 0 then return end
    SetEntityHeading(obj, math.deg(math.atan(spot.x - node.x, node.y - spot.y)) + Config.Pole.turn) -- looks at the road
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetEntityCollision(obj, false, false)
    poles[key] = obj
end

RegisterNetEvent('rsg-anpr:client:cams', function(list)
    if type(list) ~= 'table' then return end
    local new = {}
    for _, c in ipairs(list) do new[c.key] = c end
    for key in pairs(poles) do if not new[key] then removePole(key) end end
    for key, b in pairs(blips) do unblip(b) blips[key] = nil end
    cams = new
end)

CreateThread(function()
    Wait(1000)
    TriggerServerEvent('rsg-anpr:server:hello')
    while true do
        Wait(2000)
        local pos = GetEntityCoords(PlayerPedId())
        local on = Config.CameraBlip and A.officer()
        for key, c in pairs(cams) do
            local d = #(pos - vector3(c.x, c.y, c.z))
            if Config.Pole then
                if d <= Config.Pole.distance and not (poles[key] and DoesEntityExist(poles[key])) then putPole(key, c)
                elseif d > Config.Pole.distance + 30.0 and poles[key] then removePole(key) end
            end
            if on and not blips[key] then
                blips[key] = blip(c.x, c.y, c.z, Config.CameraBlip, L('blip_camera'))
                SetBlipAsShortRange(blips[key], true)
            elseif not on and blips[key] then
                unblip(blips[key])
                blips[key] = nil
            end
        end
    end
end)

---------------------------------------------------------------- a hit
function A.beep() PlaySoundFrontend(-1, 'Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', true) end

RegisterNetEvent('rsg-anpr:client:hit', function(d)
    if type(d) ~= 'table' then return end
    local text = L('hit_seen', d.plate, A.carName(d.model) or L('unknown_car'), L('kind_' .. d.kind), d.label, L('dir_' .. d.dir))
    if d.owner then text = text .. ' ' .. L('owner', d.owner) end
    if d.note and d.note ~= '' then text = text .. ' (' .. d.note .. ')' end
    exports['rsg-core']:Notify({ title = L('title'), description = text, type = 'warn', icon = 'car', duration = 12000 })
    A.beep()
    unblip(hits[d.plate])
    local b = blip(d.x, d.y, d.z, Config.HitBlip, L('blip_hit', d.plate))
    SetBlipFlashes(b, true)
    hits[d.plate] = b
    SetTimeout(Config.Camera.blipSeconds * 1000, function()
        unblip(b)
        if hits[d.plate] == b then hits[d.plate] = nil end
    end)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for key in pairs(poles) do removePole(key) end
    for _, b in pairs(blips) do unblip(b) end
    for _, b in pairs(hits) do unblip(b) end
end)
