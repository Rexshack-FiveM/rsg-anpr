-- Who may use it, the tables and the shared helpers. The other server files use the table A.
A = { core = exports['rsg-core'], ready = false }
local core = A.core
local busy, last = {}, {} -- cleared on logout: Enhanced reuses server IDs

function A.fail(err, arg) return { ok = false, err = err, arg = arg } end
local fail = A.fail
function A.notify(src, key, kind, ...) core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'shield' }) end
function A.log(on, event, data) if on then core:Log('anpr', event, data) end end
function A.up(name) return GetResourceState(name) == 'started' end
-- Asks another resource. nil when it is not running or something goes wrong there.
function A.ask(resource, fn, ...)
    if not A.up(resource) then return nil end
    local args = table.pack(...)
    local ok, res = pcall(function() return exports[resource][fn](exports[resource], table.unpack(args, 1, args.n)) end)
    if ok then return res end
end

function A.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    local name = PlateText(('%s %s'):format(ci.firstname or '', ci.lastname or ''))
    return name ~= '' and name:sub(1, 60) or '-'
end

-- Typed by a player: one line, without control characters.
function A.text(value, max)
    if type(value) ~= 'string' or #value > max * 4 then return nil end
    value = value:gsub('%c', ' '):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
    local n = utf8.len(value)
    return n and n <= max and value or nil
end

-- An officer who can act, and the rank.
function A.officer(src)
    local job = core:GetJob(src)
    if type(job) ~= 'table' or job.name ~= Config.Job or core:IsDead(src) ~= false then return false end
    if A.up('rsg-police') and A.ask('rsg-police', 'IsOnDuty', src) ~= true then return false end
    return true, tonumber(job.grade) or 0
end
function A.officers()
    local list = {}
    for _, id in ipairs(GetPlayers()) do if (A.officer(tonumber(id))) then list[#list + 1] = tonumber(id) end end
    return list
end

-- True when the player did not do the same thing within the last ms.
function A.slow(src, what, ms)
    local now = GetGameTimer()
    last[src] = last[src] or {}
    if last[src][what] and now - last[src][what] < ms then return false end
    last[src][what] = now
    return true
end

-- One request of a kind at a time per player: most of them wait for the database.
function A.guarded(name, fn)
    Callback.register(name, function(src, ...)
        if not A.ready then return fail('err_generic') end
        busy[src] = busy[src] or {}
        local mine = busy[src]
        if mine[name] then return fail('err_busy') end
        mine[name] = true
        local ok, res = pcall(fn, src, ...)
        mine[name] = nil
        if not ok then print(('^1[rsg-anpr] %s failed: %s^0'):format(name, res)) return fail('err_generic') end
        return res
    end)
end

CreateThread(function()
    if Config.AutoDatabase then
        for query in LoadResourceFile(GetCurrentResourceName(), 'sql/rsg-anpr.sql'):gmatch('[^;]+') do
            if query:find('%S') then MySQL.query.await(query) end
        end
    end
    A.loadPlates()
    A.loadCameras()
    A.ready = true
end)

local function gone(src)
    busy[src], last[src] = nil, nil
    A.forget(src)
end
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('rsg-core:server:playerUnloaded', gone)
