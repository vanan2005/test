local realTypeof = typeof
local function typeof(value)
    if type(value) == "table" and rawget(value, "__kind") then return rawget(value, "__kind") end
    return realTypeof(value)
end

local vectorMeta = {}
local function vector(x, y, z)
    return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __kind = "Vector3" }, vectorMeta)
end
vectorMeta.__add = function(a, b) return vector(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
vectorMeta.__sub = function(a, b) return vector(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vectorMeta.__unm = function(a) return vector(-a.X, -a.Y, -a.Z) end
vectorMeta.__mul = function(a, b)
    if type(b) == "number" then return vector(a.X * b, a.Y * b, a.Z * b) end
    return vector(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
vectorMeta.__index = function(a, key)
    local length = math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
    if key == "Magnitude" then return length end
    if key == "Unit" then return vector(a.X / length, a.Y / length, a.Z / length) end
    if key == "Cross" then return function(_, b)
        return vector(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
    end end
end
local Vector3 = { new = vector, zero = vector() }
local cframeMeta = { __mul = function(a, b) return { Position = a.Position + b.Position } end }
local CFrame = { new = function(x, y, z)
    return setmetatable({ Position = typeof(x) == "Vector3" and x or vector(x, y, z) }, cframeMeta)
end }

local methods = {}
local instanceMeta = {}
instanceMeta.__index = function(self, key)
    if methods[key] then return methods[key] end
    local properties = rawget(self, "Properties")
    if key == "Occupant" and properties.ClassName ~= "Seat" and properties.ClassName ~= "VehicleSeat" then
        error("Occupant is not a valid member of " .. properties.ClassName)
    end
    return properties[key]
end
instanceMeta.__newindex = function(self, key, value)
    local properties = rawget(self, "Properties")
    properties[key] = value
    if key == "CFrame" then properties.Position = value.Position end
end
local function instance(className, name, parent)
    return setmetatable({ __kind = "Instance", Children = {}, Attributes = {}, Tags = {}, Properties = {
        ClassName = className, Name = name, Parent = parent, Position = vector(), CFrame = CFrame.new(),
        Disabled = false, Health = 100, Anchored = false,
    } }, instanceMeta)
end
local function child(parent, className, name)
    local result = instance(className, name, parent)
    parent.Children[#parent.Children + 1] = result
    return result
end
function methods:IsA(className)
    return self.ClassName == className or className == "Instance"
        or className == "BasePart" and (self.ClassName == "Part" or self.ClassName == "Seat" or self.ClassName == "VehicleSeat")
end
function methods:IsDescendantOf(parent)
    local cursor = self.Parent
    while cursor do
        if cursor == parent then return true end
        cursor = cursor.Parent
    end
    return false
end
function methods:GetChildren() return self.Children end
function methods:GetDescendants()
    local result = {}
    local function visit(parent)
        for _, item in ipairs(parent.Children) do
            if item.Parent == parent then result[#result + 1] = item; visit(item) end
        end
    end
    visit(self)
    return result
end
function methods:FindFirstChild(name, recursive)
    for _, item in ipairs(self.Children) do
        if item.Parent == self and item.Name == name then return item end
    end
    if recursive then
        for _, item in ipairs(self:GetDescendants()) do if item.Name == name then return item end end
    end
    return nil
end
function methods:FindFirstChildWhichIsA(className, recursive)
    for _, item in ipairs(recursive and self:GetDescendants() or self.Children) do
        if item:IsA(className) then return item end
    end
end
methods.FindFirstChildOfClass = methods.FindFirstChildWhichIsA
function methods:GetAttribute(name) return self.Attributes[name] end
function methods:SetAttribute(name, value) self.Attributes[name] = value end
function methods:ChangeState(_) end
function methods:Sit(humanoid)
    assert(self:IsA("Seat") or self:IsA("VehicleSeat"), "local Sit used on a plain server part")
    self.Occupant = humanoid
    humanoid.SeatPart, humanoid.Sit = self, true
    child(self, "Weld", "SeatWeld")
end
local Enum = { HumanoidStateType = { Jumping = "Jumping" }, RaycastFilterType = { Exclude = "Exclude" } }
local RaycastParams = { new = function() return {} end }
local clock, onWait, environment, services, localPlayer, host, character, humanoid, root
local workspace, game, BoatTravel, HubCore
local Leviathan, Players2, v4, andepzaiHub
local os = { clock = function() return clock end }
local function getgenv() return environment end
local function require(module)
    module.Calls = (module.Calls or 0) + 1
    if module.Fails then error("module not ready") end
    return module.Exports
end
local task = { wait = function(duration)
    clock += duration or 0.1
    if onWait then onWait(duration) end
end }
local function v3(_) end
local function fn31(...) return BoatTravel.Board(...) end
local function findBoatSeat(...) return BoatTravel.ResolveSeat(...) end
local function fn30(position, _)
    if onWait == nil then root.Position = position end
    return { Stop = function() end }
end
local function factory()
    -- INSERT_BOAT_TRAVEL_FACTORY
    return BoatTravel
end
local function installFeatures()
    -- INSERT_LEVIATHAN_FEATURES
end
local function reset()
    clock, onWait = 10, nil
    environment, services, HubCore = { __AZ_ZAlive = true, __NuBfFarm = "token" }, {}, {}
    workspace = instance("Workspace", "Workspace")
    child(workspace, "Folder", "Boats")
    child(workspace, "Folder", "Map")
    localPlayer, host = instance("Player", "Local"), instance("Player", "Host")
    localPlayer.UserId, host.UserId = 123, 456
    character = child(workspace, "Model", "Character")
    humanoid = child(character, "Humanoid", "Humanoid")
    root = child(character, "Part", "HumanoidRootPart")
    localPlayer.Character = character
    services.Players = { LocalPlayer = localPlayer, GetPlayerFromCharacter = function(_, value)
        if value == character then return localPlayer end
    end, FindFirstChild = function(_, name) if name == host.Name then return host end end }
    services.CollectionService = { HasTag = function(_, value, tag) return value.Tags[tag] == true end }
    services.ReplicatedStorage = instance("Folder", "ReplicatedStorage")
    services.RunService = { Heartbeat = { Connect = function(_, callback)
        return { Disconnect = function(self) self.Disconnected = true end, Callback = callback }
    end } }
    game = { GetService = function(_, name) return assert(services[name], name) end }
    workspace.Raycast = function() return nil end
    Players2, v4 = services.Players, workspace
    andepzaiHub = {
        GetBody = function() return character, humanoid, root end,
        IsOn = function(name) return environment.DisabledFeature ~= name end,
        Wait = function() end,
    }
    Leviathan = {
        LeviSettings = { Host = "Host", AutoHarpoon = false },
        LeviathanTarget = function() return nil end,
        FindReady = function() return 60 end,
    }
    installFeatures()
    return factory()
end
local function module(name, exports)
    local parent = services.ReplicatedStorage
    for index, key in ipairs(BoatTravel.Schema.Modules[name]) do
        local item = parent:FindFirstChild(key)
        if not item then item = child(parent, index == #BoatTravel.Schema.Modules[name] and "ModuleScript" or "Folder", key) end
        parent = item
    end
    parent.Exports = exports
    return parent
end
local function boat(owner, name)
    local model = child(workspace:FindFirstChild("Boats"), "Model", name or "Boat")
    child(model, "ObjectValue", "Owner").Value = owner or localPlayer
    local helm = child(model, "VehicleSeat", "VehicleSeat")
    return model, helm
end
local function cannon(model, plain)
    local mount = child(model, "Model", "Cannon")
    local seat = child(mount, plain and "Part" or "Seat", "Seat")
    if plain then seat.Tags.ServerSeat = true end
    return seat
end
local function remote(acknowledge)
    local modules = child(services.ReplicatedStorage, "Folder", "Modules")
    local net = child(modules, "ModuleScript", "Net")
    local event = child(net, "RemoteEvent", "RE/ServerSeat")
    event.Events = {}
    event.FireServer = function(_, action, seat)
        event.Events[#event.Events + 1] = { Action = action, Seat = seat }
        if acknowledge then
            if action == "Sit" then
                humanoid.SeatPart = seat
                character.Tags.ServerSeated = true
                seat.Attributes.ServerSeatOccupant = localPlayer.UserId
            else
                if humanoid.SeatPart then humanoid.SeatPart.Attributes.ServerSeatOccupant = nil end
                humanoid.SeatPart, character.Tags.ServerSeated = nil, nil
            end
        end
    end
    return event
end
local count = 0
local function test(name, run)
    reset()
    local ok, reason = pcall(run)
    if not ok then error("[FAIL] " .. name .. ": " .. tostring(reason), 0) end
    count += 1
    print("[PASS] " .. name)
end

test("preserves requested passenger instead of substituting helm", function()
    local model = boat()
    local seat = cannon(model, true)
    assert(BoatTravel.ResolveSeat(model, seat) == seat)
end)
test("rejects a preferred seat on another boat", function()
    local first, helm = boat()
    local second = boat()
    assert(BoatTravel.ResolveSeat(first, cannon(second, true)) == helm)
end)
test("finds tagged plain cannon without reading Occupant", function()
    local model = boat(host)
    local seat = cannon(model, true)
    assert(BoatTravel.FreeSeat(model, humanoid) == seat)
end)
test("skips another player's cannon", function()
    local model = boat(host)
    local taken, free = cannon(model, true), cannon(model, true)
    taken.Attributes.ServerSeatOccupant = host.UserId
    assert(BoatTravel.FreeSeat(model, humanoid) == free)
end)
test("excludes helm and harpoon from passenger selection", function()
    local model = boat(host)
    child(child(model, "Model", "Harpoon"), "Seat", "Seat")
    assert(BoatTravel.FreeSeat(model, humanoid) == nil)
end)
test("owner matching supports supplied ObjectValue and string forms", function()
    local model = boat(host)
    assert(BoatTravel.FindBoat(host) == model)
    model:FindFirstChild("Owner").Value = host.Name
    assert(BoatTravel.FindBoat(host) == model)
    model:FindFirstChild("Owner").Value = host.UserId
    assert(BoatTravel.FindBoat(host) == model)
end)
test("exact boat key does not choose another owned boat", function()
    boat(localPlayer, "Wrong")
    local selected = boat(localPlayer, "Selected")
    assert(BoatTravel.FindBoat(localPlayer, "Selected") == selected)
    assert(BoatTravel.FindBoat(localPlayer, "Missing") == nil)
end)
test("missing boat folder is retryable", function()
    workspace.Children = {}
    assert(BoatTravel.FindBoat(localPlayer) == nil)
end)
test("destroyed boat health is rejected", function()
    local model = boat()
    child(model, "NumberValue", "Humanoid").Value = 0
    assert(BoatTravel.FindBoat(localPlayer) == nil)
end)
test("nearby ServerSeated tag alone is not confirmation", function()
    local model = boat()
    local seat = cannon(model, true)
    character.Tags.ServerSeated = true
    assert(not BoatTravel.IsSeated(character, humanoid, seat, root))
end)
test("BoatUtil receives character and identifies exact current seat", function()
    local model = boat()
    local seat = cannon(model, true)
    seat.Attributes.ServerSeatOccupant = localPlayer.UserId
    module("BoatUtil", { getSeatPart = function(value) assert(value == character); return seat end })
    assert(BoatTravel.IsSeated(character, humanoid, seat, root))
end)
test("late-streamed module is retried rather than disabled forever", function()
    assert(BoatTravel.Module("SeatUtil") == nil)
    local expected = {}
    module("SeatUtil", expected)
    clock += 6
    assert(BoatTravel.Module("SeatUtil") == expected)
end)
test("legacy native seat fallback confirms a weld", function()
    local model, helm = boat()
    local ok, reason = BoatTravel.Board(model, helm, humanoid, root)
    assert(ok, reason)
    assert(helm:FindFirstChild("SeatWeld"))
end)
test("plain server seat sends Sit to the selected cannon", function()
    local model = boat(host)
    local seat = cannon(model, true)
    local event = remote(true)
    local ok, reason = BoatTravel.Board(model, seat, humanoid, root)
    assert(ok, reason)
    assert(event.Events[1].Action == "Sit" and event.Events[1].Seat == seat)
end)
test("missing remote visibly gates server-seat boarding", function()
    local model = boat()
    local ok, reason = BoatTravel.Board(model, cannon(model, true), humanoid, root)
    assert(not ok and reason == "ServerSeat Remote Missing", reason)
end)
test("disabled seat is never requested", function()
    local model, helm = boat()
    helm.Disabled = true
    local ok, reason = BoatTravel.Board(model, helm, humanoid, root)
    assert(not ok and reason == "Seat Disabled", reason)
end)
test("no server acknowledgement expires after three attempts", function()
    local model = boat()
    local event = remote(false)
    local ok, reason = BoatTravel.Board(model, cannon(model, true), humanoid, root)
    assert(not ok and reason == "Seat Unconfirmed", reason)
    assert(#event.Events == 3 and clock < 16)
end)
test("job change cancels before emitting Sit", function()
    local model = boat()
    local seat = cannon(model, true)
    seat.Position = vector(100, 0, 0)
    local event = remote(true)
    onWait = function() environment.__NuBfFarm = "replacement" end
    local ok, reason = BoatTravel.Board(model, seat, humanoid, root)
    assert(not ok and reason == "Board Cancelled", reason)
    assert(#event.Events == 0)
end)
test("respawn cancels stale character boarding", function()
    local model = boat()
    local seat = cannon(model, true)
    seat.Position = vector(100, 0, 0)
    onWait = function() localPlayer.Character = instance("Model", "Respawn") end
    local ok, reason = BoatTravel.Board(model, seat, humanoid, root)
    assert(not ok and reason == "Board Cancelled", reason)
end)
test("boat disappearance releases the boarding lock", function()
    local model = boat()
    local seat = cannon(model, true)
    seat.Position = vector(100, 0, 0)
    onWait = function() model.Parent = nil end
    local ok = BoatTravel.Board(model, seat, humanoid, root)
    assert(not ok and not BoatTravel.Boarding)
end)
test("seat taken during approach prevents Sit", function()
    local model = boat()
    local seat = cannon(model, true)
    seat.Position = vector(100, 0, 0)
    local event = remote(true)
    onWait = function() seat.Attributes.ServerSeatOccupant = host.UserId end
    local ok, reason = BoatTravel.Board(model, seat, humanoid, root)
    assert(not ok and reason == "Seat Taken", reason)
    assert(#event.Events == 0)
end)
test("seat switch stands on server before requesting new seat", function()
    local model = boat()
    local first, second = cannon(model, true), cannon(model, true)
    local event = remote(true)
    first.Attributes.ServerSeatOccupant, humanoid.SeatPart = localPlayer.UserId, first
    character.Tags.ServerSeated = true
    local ok, reason = BoatTravel.Board(model, second, humanoid, root)
    assert(ok, reason)
    assert(event.Events[1].Action == "Stand" and event.Events[2].Action == "Sit")
    assert(event.Events[2].Seat == second)
end)
test("legacy boats retain their existing sailing path", function()
    local model = boat()
    assert(not BoatTravel.Sail(vector(1000, 0, 0), "token", { Boat = model }))
end)

local function nativeBoat()
    local model, helm = boat()
    model.Attributes.ServerSim = true
    helm.Tags.ServerSeat = true
    remote(true)
    module("Controller", { getDrivenBoat = function() return model end })
    local driven = { params = {} }
    module("Driving", { get = function() return driven end })
    local pose = { position = vector(), speed = 10, yaw = 0, steer = 0, tick = 1 }
    module("Boats", { getCurrent = function() return pose, {} end })
    local original = function() return 0, 0 end
    local input = { sampleAxes = original }
    module("Input", input)
    module("Sim", { wrapAngle = function(angle) return angle end, getMaxSpeed = function() return 100 end })
    module("Steering", { turnRate = function() return 1 end, inputToward = function() return 0.5 end })
    module("Config", { DT = 1 / 60 })
    return model, input, original, pose
end
test("server sailing restores sampleAxes on event stop", function()
    local model, input, original = nativeBoat()
    local handled, reason = BoatTravel.Sail(vector(1000, 0, 0), "token", {
        Boat = model, StaysSeated = true, ShouldStop = function() return clock >= 10.3 end,
    })
    assert(handled and reason == "Event", reason)
    assert(input.sampleAxes == original and BoatTravel.Sailing == nil and HubCore.Sailing == false)
end)
test("steering errors roll back the input hook", function()
    local model, input, original = nativeBoat()
    module("Steering", { turnRate = function() error("steering rejected") end, inputToward = function() return 0 end })
    local handled, reason = BoatTravel.Sail(vector(1000, 0, 0), "token", { Boat = model })
    assert(handled and string.find(reason, "steering rejected", 1, true), reason)
    assert(input.sampleAxes == original and BoatTravel.Sailing == nil)
end)
test("unload cancels native sailing and releases input", function()
    local model, input, original = nativeBoat()
    onWait = function() environment.__AZ_ZAlive = false end
    local _, reason = BoatTravel.Sail(vector(1000, 0, 0), "token", { Boat = model })
    assert(reason == "Sail Cancelled", reason)
    assert(input.sampleAxes == original)
end)
test("cleanup preserves a later input wrapper", function()
    local model, input = nativeBoat()
    local replacement = function() return 0, 1 end
    onWait = function() input.sampleAxes = replacement end
    BoatTravel.Sail(vector(1000, 0, 0), "token", { Boat = model })
    assert(input.sampleAxes == replacement)
end)
test("invalid orbit stops cleanly", function()
    local model, input, original = nativeBoat()
    local _, reason = BoatTravel.Sail(vector(1000, 0, 0), "token", {
        Boat = model, Orbit = { Center = vector(), Radius = 0 },
    })
    assert(reason == "Invalid Boat Orbit", reason)
    assert(input.sampleAxes == original)
end)
test("Multi Leviathan boards the host's tagged cannon end to end", function()
    local model = boat(host)
    local seat = cannon(model, true)
    local event = remote(true)
    Leviathan.MultiLeviathan({ Token = "token", Log = function() end })
    assert(#event.Events == 1 and event.Events[1].Seat == seat)
    assert(BoatTravel.IsSeated(character, humanoid, seat, root))
end)
test("Multi Leviathan preserves a confirmed ride without reboarding", function()
    local model = boat(host)
    local seat = cannon(model, true)
    local event = remote(true)
    assert(BoatTravel.Board(model, seat, humanoid, root))
    local before = #event.Events
    Leviathan.MultiLeviathan({ Token = "token", Log = function() end })
    assert(#event.Events == before)
end)
test("Auto Find yields to Multi while the host occupies the helm", function()
    local _, helm = boat(host)
    helm.Attributes.ServerSeatOccupant = host.UserId
    assert(not Leviathan.FindDrives())
end)
test("Auto Find may drive a vacant host helm", function()
    boat(host)
    assert(Leviathan.FindDrives())
end)
test("turning Multi off during boarding prevents a Sit request", function()
    local model = boat(host)
    local seat = cannon(model, true)
    seat.Position = vector(20, 0, 0)
    local event = remote(true)
    onWait = function() environment.DisabledFeature = "Start Multi Leviathan" end
    Leviathan.MultiLeviathan({ Token = "token", Log = function() end })
    assert(#event.Events == 0)
end)
test("empty server util result does not hide a native occupant", function()
    local _, helm = boat(host)
    local stranger = instance("Humanoid", "Stranger")
    helm.Occupant = stranger
    module("SeatUtil", { getOccupantUserId = function() return nil end })
    assert(BoatTravel.Occupant(helm) ~= nil)
end)
test("unconfirmed Stand never snaps into a second seat", function()
    local model = boat()
    local first, second = cannon(model, true), cannon(model, true)
    local event = remote(false)
    first.Attributes.ServerSeatOccupant = localPlayer.UserId
    humanoid.SeatPart, character.Tags.ServerSeated = first, true
    local ok, reason = BoatTravel.Board(model, second, humanoid, root)
    assert(not ok and reason == "Stand Unconfirmed", reason)
    for _, request in ipairs(event.Events) do assert(request.Action == "Stand") end
end)
test("stale occupant attribute cannot override a different current seat", function()
    local model = boat()
    local first, second = cannon(model, true), cannon(model, true)
    first.Attributes.ServerSeatOccupant = localPlayer.UserId
    second.Attributes.ServerSeatOccupant = localPlayer.UserId
    humanoid.SeatPart, character.Tags.ServerSeated = first, true
    assert(not BoatTravel.IsSeated(character, humanoid, second, root))
end)
test("missing character components visibly gate boarding", function()
    local model, helm = boat()
    local ok, reason = BoatTravel.Board(model, helm, nil, root)
    assert(not ok and reason == "Character Unavailable", reason)
end)
test("Stop releases the legacy sailing cleanup exactly once", function()
    local released = 0
    BoatTravel.LegacyStop = function() released += 1 end
    BoatTravel.Stop("Unload")
    BoatTravel.Stop("Unload")
    assert(released == 1 and BoatTravel.LegacyStop == nil)
end)
return count
