local realTypeof = typeof
local function typeof(value)
    if type(value) == "table" and rawget(value, "__kind") then return rawget(value, "__kind") end
    return realTypeof(value)
end

local vectorMeta = {}
local function vector(x, y, z)
    return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __kind = "Vector3" }, vectorMeta)
end
vectorMeta.__index = function(value, key)
    if key == "Magnitude" then
        return math.sqrt(value.X * value.X + value.Y * value.Y + value.Z * value.Z)
    end
end
local Vector3 = { new = vector }
local services = {
    Players = {},
    CollectionService = {},
    ReplicatedStorage = {},
}
local game = {
    GetService = function(_, name) return services[name] end,
}
local workspace = {}
local environment = { __AZ_LowSpec = false }
local function getgenv() return environment end
local SeaCombat

-- INSERT_SEA_COMBAT_FACTORY

local normalized = SeaCombat.Normalize({ ["Sea Beast"] = true, Ship = true, ["Fish Crew Member"] = true })
assert(table.find(normalized, "Sea Beast"), "boolean-map Sea Beast was dropped")
assert(table.find(normalized, "Ship"), "boolean-map Ship was dropped")
assert(table.find(normalized, "Fish Crew Member"), "boolean-map crew selection was dropped")
assert(SeaCombat.Selected({ "Shark" }, { Name = "Fish Crew Member" }, "Shark", false), "crew alias was not selected")
assert(SeaCombat.Selected({ "Pirate Grand Brigade" }, { Name = "Pirate Grand Brigade" }, "Ship", true), "brigade was not selected")
assert(not SeaCombat.Selected({ "Grand Brigade" }, { Name = "Grand Brigade" }, "Ship", true), "non-brigade ship passed the filter")
assert(SeaCombat.Schema.HeadStandY == 140, "Leviathan head height changed")
assert(SeaCombat.Schema.SegmentStandY == 142, "Leviathan segment height changed")
return 6
