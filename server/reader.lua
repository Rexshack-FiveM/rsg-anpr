-- The reader in a patrol car. The officer's game says which vehicles are in front of its cameras; the server checks that and reads the plates itself.
local R = Config.Reader

-- The patrol car the officer sits in the front of, or nil.
local function patrolCar(src)
    local ped = GetPlayerPed(src)
    local veh = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    if veh == 0 or not HasReader(GetEntityModel(veh)) then return end
    if GetPedInVehicleSeat(veh, -1) == ped or GetPedInVehicleSeat(veh, 0) == ped then return veh end
end

A.guarded('scan', function(src, nets)
    if type(nets) ~= 'table' or not A.slow(src, 'scan', R.every - 150) then return A.fail('err_busy') end
    local mine = A.officer(src) and patrolCar(src)
    if not mine then return A.fail('err_duty') end
    local pos, world, out = GetEntityCoords(mine), GetEntityRoutingBucket(mine), {}
    for i = 1, math.min(#nets, 8) do
        local net = nets[i]
        local veh = math.type(net) == 'integer' and net > 0 and NetworkGetEntityFromNetworkId(net) or 0
        -- Both cars move while the request is under way, hence the extra metres.
        if veh and veh ~= 0 and veh ~= mine and DoesEntityExist(veh) and GetEntityType(veh) == 2 and GetEntityRoutingBucket(veh) == world
            and #(GetEntityCoords(veh) - pos) <= R.range + 30.0 and HasPlate(GetEntityModel(veh)) then
            local shown = PlateText(GetVehicleNumberPlateText(veh))
            local key, model = PlateKey(shown), GetEntityModel(veh)
            if key then
                local owner = A.ownerOf(veh, shown, key)
                out[#out + 1] = { net = net, plate = shown, model = model, owner = owner and owner.name or nil, hit = A.hit(key, owner) }
            end
        end
    end
    return { ok = true, list = out }
end)
