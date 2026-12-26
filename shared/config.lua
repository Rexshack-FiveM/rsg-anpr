Config = {}
Config.AutoDatabase = true   -- create the tables on start (false: import sql/rsg-anpr.sql yourself)
Config.Job = 'police'        -- with rsg-police only officers on duty count, without it everybody working this job
Config.Command = 'anpr'      -- opens the page (false for none). It is also in the tablet of rsg-police
Config.Ace = 'rsg.admin'
Config.StaffCommand = 'anpradmin' -- false for none

-- The reader in a patrol car. It works for the driver and the front passenger.
-- Default keys, players can rebind them ('' = no key). toggle: reader on or off. lock: holds what it shows.
Config.Keys = { toggle = 'K', lock = 'I' }
Config.Reader = {
    range = 35.0,            -- metres in front of and behind the patrol car
    width = 5.0,             -- metres to each side next to the car. It gets wider with the distance
    every = 400,             -- ms between two looks
    remember = 30,           -- seconds before the same plate is checked again
    hold = 10,               -- seconds a plate on the watch list stays on the display
    position = 'top',        -- 'top', 'left', 'right' or 'bottom'
}
-- Vehicles that have a reader. Add a new patrol car here.
Config.Vehicles = { 'police', 'police2', 'police3', 'police4', 'police5', 'policeb', 'policet', 'polbuffalo', 'polbuffalo6', 'polterminus', 'polfaction2',
    'polcaracara', 'polcoquette4', 'polignus', 'polgauntlet', 'sheriff', 'sheriff2', 'pranger', 'fbi', 'fbi2', 'riot' }

-- The watch list.
Config.ListGrade = 0         -- lowest police rank that may change it
Config.ListDays = 7          -- entries older than this go (0: never)
Config.ListMax = 200         -- most entries at the same time
Config.NoteLength = 80
Config.WantedOwners = true   -- the car of somebody on the wanted list of rsg-police is a hit as well
-- Why a plate is on the list. The name is the text kind_<id> in the locales. Other resources can use them too (export Flag).
Config.Kinds = { 'stolen', 'wanted', 'danger', 'check' }

-- The cameras along the roads. They read every car, bike or truck that a player drives past them.
Config.Camera = {
    every = 500,             -- ms between two looks
    radius = 30.0,           -- metres from the point. Less than 20 can miss a fast car
    height = 10.0,           -- metres above and below it, so a bridge has its own camera
    repeatSeconds = 60,      -- the same plate at the same camera is saved once in this time
    alertSeconds = 20,       -- the police hear about the same plate once in this time
    keepHours = 24,          -- how long a plate that went past is kept
    blipSeconds = 60,        -- how long the place of a hit stays on the map
    rows = 40,               -- rows in a search
    searchLength = 3,        -- characters needed to search
}
Config.IgnoreModels = { 'bmx', 'cruiser', 'scorcher', 'fixter', 'tribike', 'tribike2', 'tribike3', 'inductor', 'inductor2' } -- no plates
Config.CameraBlip = { sprite = 604, colour = 38, scale = 0.6 } -- where the cameras are, only on the map of officers (false for none)
Config.HitBlip = { sprite = 225, colour = 47, scale = 1.1 }
-- The pole. Every game puts it at the side of the road by itself. It has no collision, so it is never in the way (false for none).
Config.Pole = { model = 'prop_cctv_pole_01a', turn = 0.0, distance = 120.0 }

-- Where the cameras are: a point on the road. Most points come from public speed camera scripts and the game's own races; the ones marked
-- "estimate" are next to the road. Staff can add more in game with /anpradmin. The key is kept with every plate, so do not change it.
Config.Cameras = {
    lapuerta = { label = 'La Puerta Freeway', at = vector3(-524.26, -1776.36, 21.34) },
    pillbox = { label = 'Pillbox Hill', at = vector3(262.11, -584.34, 43.04) },
    olympic = { label = 'Olympic Freeway', at = vector3(421.51, -1184.21, 39.71) },
    littleseoul = { label = 'Little Seoul', at = vector3(-627.43, -582.93, 33.63) },
    delperro = { label = 'Del Perro', at = vector3(-1755.93, -441.19, 41.29) },
    airport = { label = 'Los Santos Airport', at = vector3(-846.84, -2324.70, 16.99) },
    vinewood = { label = 'East Vinewood', at = vector3(981.00, 407.42, 92.24) },
    tataviam = { label = 'Tataviam Mountains', at = vector3(1258.20, 789.42, 103.22) },
    elburro = { label = 'El Burro Heights', at = vector3(1584.93, -993.46, 59.39) },
    palomino = { label = 'Palomino Freeway', at = vector3(2442.20, -134.60, 88.78) },
    route68 = { label = 'Grand Senora Desert', at = vector3(2173.89, 2736.88, 46.89) },
    senora = { label = 'Senora Freeway', at = vector3(2871.80, 3540.58, 53.09) },
    sandy = { label = 'Sandy Shores, Grapeseed road', at = vector3(2506.07, 4145.24, 38.11) },
    chiliad = { label = 'Mount Chiliad, north', at = vector3(1551.86, 6416.44, 23.96) },
    paletobay = { label = 'Paleto Bay', at = vector3(-113.00, 6265.50, 30.88) },
    paletoforest = { label = 'Paleto Forest', at = vector3(-900.21, 5433.85, 35.95) },
    zancudo = { label = 'Fort Zancudo', at = vector3(-2262.74, 3401.10, 31.30) },         -- estimate
    pacificbluffs = { label = 'Pacific Bluffs', at = vector3(-2164.99, -386.31, 12.26) }, -- estimate
}

-- Discord log (rsg-core webhook channel "anpr").
Config.LogList = true        -- plates put on the watch list or taken off
Config.LogHits = true        -- a plate on the list went past a camera
Config.LogAdmin = true       -- cameras added or removed by staff

-- The plate as it is compared: capitals and digits without spaces. nil when that is not a number plate.
function PlateKey(text)
    if type(text) ~= 'string' or #text > 24 then return nil end
    local key = text:upper():gsub('[^A-Z0-9]', '')
    return #key >= 1 and #key <= 8 and key or nil
end
function PlateText(text) return (tostring(text or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

local function set(list)
    local out = {}
    for _, name in ipairs(list) do out[joaat(name) & 0xFFFFFFFF] = true end
    return out
end
local readers, ignored = set(Config.Vehicles), set(Config.IgnoreModels)
function HasReader(model) return readers[(tonumber(model) or 0) & 0xFFFFFFFF] == true end
function HasPlate(model) return not ignored[(tonumber(model) or 0) & 0xFFFFFFFF] end
