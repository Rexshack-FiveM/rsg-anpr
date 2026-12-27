-- The watch list, the owners of cars, and whether a plate is a hit.
local guarded, fail = A.guarded, A.fail
local list = {}  -- [plate] = { plate, shown, kind, note, officer, created }: put there by officers, saved
local auto = {}  -- [plate] = { plate, shown, kind, note, created, till }: reported by other resources, gone after a restart
local known = {} -- [plate] = { at, cid, name }: owners, kept for a short time
local renamed = {} -- [old plate] = new plate, for as long as a plate in auto was changed
local kinds = {}
for _, k in ipairs(Config.Kinds) do kinds[k] = true end
local OWNER_SECONDS = 120

local function valid(e) return e ~= nil and (Config.ListDays <= 0 or os.time() - e.created < Config.ListDays * 86400) end

function A.loadPlates()
    if Config.ListDays > 0 then MySQL.query.await('DELETE FROM rsg_anpr_plates WHERE created < ?', { os.time() - Config.ListDays * 86400 }) end
    for _, r in ipairs(MySQL.query.await('SELECT plate, shown, kind, note, officer, created FROM rsg_anpr_plates') or {}) do
        r.created = tonumber(r.created) or 0
        list[r.plate] = r
    end
end

-- The registered owner of a car, or nil. Only cars of rsg-dealership have one; they carry the state rsg_owner, so traffic never costs a query.
function A.ownerOf(veh, shown, key)
    if not Entity(veh).state.rsg_owner or not A.up('rsg-dealership') then return nil end
    local k, now = known[key], os.time()
    if not k or now - k.at > OWNER_SECONDS then
        local r = MySQL.single.await('SELECT v.citizenid, c.data FROM rsg_dealership_vehicles v LEFT JOIN rsg_characters c ON c.citizenid = v.citizenid WHERE v.plate = ?', { shown })
        k = { at = now }
        if r and r.citizenid then
            local ok, data = pcall(json.decode, r.data or '')
            local ci = ok and type(data) == 'table' and data.charinfo or {}
            k.cid, k.name = r.citizenid, PlateText(('%s %s'):format(ci.firstname or '-', ci.lastname or ''))
        end
        known[key] = k
    end
    return k.cid and k or nil
end

-- Why the police look for this plate: { kind, note }, or nil. owner: what ownerOf() returned.
function A.hit(key, owner)
    local e = list[key]
    if valid(e) then return { kind = e.kind, note = e.note } end
    e = auto[key]
    if e and os.time() < e.till then return { kind = e.kind, note = e.note } end
    if Config.WantedOwners and owner and A.ask('rsg-police', 'IsWantedCitizen', owner.cid) == true then return { kind = 'wanted', note = L('owner_wanted') } end
end

local function clean()
    local now = os.time()
    for key, e in pairs(auto) do if now >= e.till then auto[key] = nil end end
    for old, new in pairs(renamed) do if not auto[new] then renamed[old] = nil end end
    for key, k in pairs(known) do if now - k.at > OWNER_SECONDS then known[key] = nil end end
    for key, e in pairs(list) do
        if not valid(e) then
            list[key] = nil
            MySQL.update('DELETE FROM rsg_anpr_plates WHERE plate = ?', { key })
        end
    end
end
CreateThread(function()
    while true do
        Wait(60000)
        local ok, err = pcall(clean)
        if not ok then print(('^1[rsg-anpr] %s^0'):format(err)) end
    end
end)

---------------------------------------------------------------- the page
local function view(src)
    local out, now = {}, os.time()
    for _, e in pairs(list) do
        if valid(e) then out[#out + 1] = { plate = e.plate, shown = e.shown, kind = e.kind, note = e.note, officer = e.officer, created = e.created } end
    end
    for key, e in pairs(auto) do
        if now < e.till and not valid(list[key]) then out[#out + 1] = { plate = key, shown = e.shown, kind = e.kind, note = e.note, created = e.created, auto = true } end
    end
    table.sort(out, function(a, b) return a.created > b.created end)
    local _, grade = A.officer(src)
    return { ok = true, list = out, kinds = Config.Kinds, edit = (grade or 0) >= Config.ListGrade, hours = Config.Camera.keepHours, letters = Config.Camera.searchLength, noteLength = Config.NoteLength }
end

guarded('page', function(src)
    if not A.officer(src) then return fail('err_duty') end
    return view(src)
end)

local function editor(src)
    local ok, grade = A.officer(src)
    if not ok then return fail('err_duty') end
    if grade < Config.ListGrade then return fail('err_grade') end
end

guarded('add', function(src, plate, kind, note)
    local bad = editor(src)
    if bad then return bad end
    local key = PlateKey(plate)
    if not key then return fail('err_plate') end
    if type(kind) ~= 'string' or not kinds[kind] then return fail('err_kind') end
    note = A.text(note or '', Config.NoteLength)
    if not note then return fail('err_note') end
    if not list[key] then
        local n = 0
        for _ in pairs(list) do n = n + 1 end
        if n >= Config.ListMax then return fail('err_full') end
    end
    local e = { plate = key, shown = PlateText(plate:upper():gsub('[^A-Z0-9 ]', '')):sub(1, 12), kind = kind, note = note, officer = A.nameOf(src), created = os.time() }
    MySQL.query.await([[INSERT INTO rsg_anpr_plates (plate, shown, kind, note, officer, created) VALUES (?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE shown = VALUES(shown), kind = VALUES(kind), note = VALUES(note), officer = VALUES(officer), created = VALUES(created)]],
        { e.plate, e.shown, e.kind, e.note, e.officer, e.created })
    list[key] = e
    A.log(Config.LogList, 'list_add', { src = src, title = 'Number plate put on the watch list', level = 'info', fields = {
        { name = 'Plate', value = e.shown }, { name = 'Why', value = kind }, { name = 'Note', value = note ~= '' and note or '-' } } })
    return view(src)
end)

guarded('remove', function(src, plate)
    local bad = editor(src)
    if bad then return bad end
    local key = PlateKey(plate)
    local e = key and (list[key] or auto[key])
    if e then
        if list[key] then MySQL.update.await('DELETE FROM rsg_anpr_plates WHERE plate = ?', { key }) end
        list[key], auto[key] = nil, nil
        A.log(Config.LogList, 'list_remove', { src = src, title = 'Number plate taken off the watch list', level = 'info', fields = { { name = 'Plate', value = e.shown }, { name = 'Why', value = e.kind } } })
    end
    return view(src)
end)

---------------------------------------------------------------- for other resources
-- Flag: puts a plate on the list for some minutes. kind: one of Config.Kinds. An entry of an officer is never changed. Returns true or false.
exports('Flag', function(plate, kind, note, minutes)
    local key = PlateKey(plate)
    minutes = tonumber(minutes) or 20
    if not key or not kinds[kind] or minutes <= 0 then return false end
    local now = os.time()
    auto[key] = { plate = key, shown = PlateText(plate):sub(1, 12), kind = kind, note = A.text(note or '', Config.NoteLength) or '', created = now, till = now + math.floor(minutes * 60) }
    return true
end)
-- Unflag: takes off what Flag put there.
exports('Unflag', function(plate)
    local key = PlateKey(plate)
    if key and not auto[key] then key, renamed[key] = renamed[key], nil end
    if not key or not auto[key] then return false end
    auto[key] = nil
    return true
end)
-- A car got another number plate (rsg-dealership): the police keep looking for the car. The old plate is added to the note.
AddEventHandler('rsg-dealership:server:plateChanged', function(old, new)
    local from, to = PlateKey(old), PlateKey(new)
    if not from or not to then return end
    known[from], known[to] = nil, nil
    if from == to then -- only the spaces changed
        for _, e in pairs({ list[to] or false, auto[to] or false }) do if e then e.shown = new end end
        if list[to] then MySQL.update('UPDATE rsg_anpr_plates SET shown = ? WHERE plate = ?', { new, to }) end
        return
    end
    local function follow(e)
        local note = (e.note ~= '' and e.note .. ' ' or '') .. ('(%s)'):format(old)
        e.plate, e.shown = to, new
        if (utf8.len(note) or #note) <= Config.NoteLength then e.note = note end
        return e
    end
    local a, e = auto[from], list[from]
    if a then
        auto[from], auto[to] = nil, follow(a)
        for was, now in pairs(renamed) do if now == from then renamed[was] = to end end
        renamed[to], renamed[from] = nil, to
    end
    if not e then return end
    list[from], list[to] = nil, follow(e)
    MySQL.update.await('DELETE FROM rsg_anpr_plates WHERE plate = ?', { to })
    MySQL.update.await('UPDATE rsg_anpr_plates SET plate = ?, shown = ?, note = ? WHERE plate = ?', { to, e.shown, e.note, from })
end)

-- Check: { kind, note } when the plate is on the list, otherwise nil. Does not look at wanted owners.
exports('Check', function(plate)
    local key = PlateKey(plate)
    return key and A.hit(key) or nil
end)
