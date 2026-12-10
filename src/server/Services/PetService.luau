-- PetService: pets you adopt in the Tienda follow you and boost what you earn.
-- Owned pets: data.pets; following: data.petsOn (at most EconomyService.PetSlots).
-- Models are built from parts here. Each is one unanchored assembly pulled after
-- its owner by AlignPosition/AlignOrientation, with the owner's client simulating it
-- (network owner), so it moves smoothly and never collides with anything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))

local P = {}
local S
local active = {} -- player -> { [petId] = model }
local folder

local SM = Enum.Material
local UP = CFrame.Angles(0, 0, math.rad(90))
local BLACK = Color3.fromRGB(20, 18, 20)
local WHITE = Color3.fromRGB(250, 250, 250)

----------------------------------------------------------------------
-- Model building. Every builder works around a root at the origin facing -Z, with
-- the bottom of the feet at y = -Height/2 of the root (Rest = how high the root sits
-- above the ground).
----------------------------------------------------------------------
local function newPet(name)
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.6, 0.6, 0.6)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Parent = m
	m.PrimaryPart = root
	local function add(shape, size, cf, color, mat)
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat or SM.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		if shape then
			p.Shape = shape
		end
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		return p
	end
	local api = {}
	function api.box(size, cf, color, mat)
		return add(nil, size, cf, color, mat)
	end
	function api.ball(d, cf, color, mat)
		return add(Enum.PartType.Ball, Vector3.new(d, d, d), cf, color, mat)
	end
	-- an egg/ellipsoid: a ball part stretched with a sphere mesh
	function api.egg(size, cf, color, mat)
		local p = add(nil, size, cf, color, mat)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end
	function api.cyl(len, d, cf, color, mat)
		return add(Enum.PartType.Cylinder, Vector3.new(len, d, d), cf * UP, color, mat)
	end
	function api.wedge(size, cf, color, mat)
		local p = add(nil, size, cf, color, mat)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Wedge
		mesh.Parent = p
		return p
	end
	function api.eyes(x, y, z, d)
		for _, sx in ipairs({ -1, 1 }) do
			api.ball(d, CFrame.new(sx * x, y, z), BLACK)
			api.ball(d * 0.35, CFrame.new(sx * x - 0.03 * sx, y + d * 0.2, z - d * 0.4), WHITE, SM.Neon)
		end
	end
	return m, api
end

-- Four-legged base shared by the dogs and the cat.
local function quadruped(api, o)
	local c = o.Color
	api.egg(o.Body, CFrame.new(0, 0, 0), c, o.Mat)
	local legY = -o.Body.Y / 2 - o.Leg / 2 + 0.12
	for _, p in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		api.cyl(o.Leg, o.LegD, CFrame.new(p[1] * o.Body.X * 0.28, legY, p[2] * o.Body.Z * 0.3), o.LegColor or c, o.Mat)
		api.ball(o.LegD * 1.1, CFrame.new(p[1] * o.Body.X * 0.28, legY - o.Leg / 2, p[2] * o.Body.Z * 0.3 - 0.04), o.PawColor or c, o.Mat)
	end
	local head = CFrame.new(0, o.Body.Y * 0.45, -o.Body.Z * 0.5)
	api.ball(o.Head, head, c, o.Mat)
	return head, legY - o.Leg / 2 - o.LegD * 0.55
end

local BUILDERS = {}

-- Chihuahua: tiny fawn dog with huge upright ears and big eyes.
function BUILDERS.Chihuahua(def)
	local m, a = newPet("Chihuahua")
	local c = def.Color
	local head, feet = quadruped(a, { Color = c, Body = Vector3.new(0.75, 0.6, 1.05), Leg = 0.4, LegD = 0.16, Head = 0.84 })
	a.egg(Vector3.new(0.34, 0.26, 0.36), head * CFrame.new(0, -0.1, -0.42), Color3.fromRGB(236, 200, 160))
	a.ball(0.12, head * CFrame.new(0, -0.03, -0.61), BLACK)
	for _, sx in ipairs({ -1, 1 }) do
		a.wedge(Vector3.new(0.08, 0.55, 0.38), head * CFrame.new(sx * 0.27, 0.42, 0.02) * CFrame.Angles(0, 0, math.rad(-sx * 20)), c)
		a.wedge(Vector3.new(0.09, 0.4, 0.22), head * CFrame.new(sx * 0.27, 0.38, -0.02) * CFrame.Angles(0, 0, math.rad(-sx * 20)), Color3.fromRGB(240, 170, 160))
	end
	a.eyes(0.18, head.Y + 0.06, head.Z - 0.36, 0.19)
	a.cyl(0.5, 0.09, CFrame.new(0, 0.38, 0.62) * CFrame.Angles(math.rad(45), 0, 0), c)
	return m, -feet
end

-- Cat: orange tabby with pointy ears, stripes and an upright tail.
function BUILDERS.Gato(def)
	local m, a = newPet("Gato")
	local c = def.Color
	local stripe = Color3.fromRGB(200, 100, 30)
	local head, feet = quadruped(a, { Color = c, Body = Vector3.new(0.8, 0.7, 1.3), Leg = 0.42, LegD = 0.18, Head = 0.88, PawColor = WHITE })
	for k = -1, 1 do
		a.box(Vector3.new(0.82, 0.08, 0.12), CFrame.new(0, 0.2, k * 0.3), stripe)
	end
	for _, sx in ipairs({ -1, 1 }) do
		a.wedge(Vector3.new(0.08, 0.34, 0.3), head * CFrame.new(sx * 0.24, 0.42, 0) * CFrame.Angles(0, 0, math.rad(-sx * 12)), c)
		a.box(Vector3.new(0.3, 0.02, 0.02), head * CFrame.new(sx * 0.34, -0.12, -0.41) * CFrame.Angles(0, 0, math.rad(sx * 10)), WHITE)
	end
	a.egg(Vector3.new(0.4, 0.25, 0.25), head * CFrame.new(0, -0.15, -0.35), WHITE)
	a.ball(0.09, head * CFrame.new(0, -0.05, -0.45), Color3.fromRGB(240, 140, 150))
	a.eyes(0.19, head.Y + 0.08, head.Z - 0.37, 0.18)
	a.cyl(0.9, 0.13, CFrame.new(0, 0.62, 0.72) * CFrame.Angles(math.rad(15), 0, 0), c)
	a.ball(0.15, CFrame.new(0, 1.06, 0.84), stripe)
	return m, -feet
end

-- Xoloitzcuintle: slim, hairless dark-gray dog, long legs, bat ears, a little tuft.
function BUILDERS.Xolo(def)
	local m, a = newPet("Xolo")
	local c = def.Color
	local head, feet = quadruped(a, { Color = c, Body = Vector3.new(0.8, 0.75, 1.6), Leg = 0.62, LegD = 0.2, Head = 0.82, Mat = SM.SmoothPlastic })
	a.egg(Vector3.new(0.32, 0.3, 0.6), head * CFrame.new(0, -0.08, -0.46), c)
	a.ball(0.13, head * CFrame.new(0, -0.02, -0.76), BLACK)
	for _, sx in ipairs({ -1, 1 }) do
		a.wedge(Vector3.new(0.08, 0.6, 0.36), head * CFrame.new(sx * 0.25, 0.45, 0.04) * CFrame.Angles(0, 0, math.rad(-sx * 14)), c)
	end
	a.egg(Vector3.new(0.18, 0.2, 0.4), head * CFrame.new(0, 0.37, 0.05), Color3.fromRGB(30, 30, 32))
	a.eyes(0.17, head.Y + 0.08, head.Z - 0.34, 0.16)
	-- red bandana: a nod to the xolo's place in Día de Muertos
	a.cyl(0.18, 0.6, CFrame.new(0, head.Y - 0.3, head.Z + 0.18) * CFrame.Angles(math.rad(-60), 0, 0), Color3.fromRGB(200, 30, 40), SM.Fabric)
	a.cyl(0.8, 0.09, CFrame.new(0, 0.4, 0.98) * CFrame.Angles(math.rad(60), 0, 0), c)
	return m, -feet
end

-- Scarlet macaw: flies at shoulder height, red body, yellow and blue wings.
function BUILDERS.Guacamaya(def)
	local m, a = newPet("Guacamaya")
	local red = def.Color
	a.egg(Vector3.new(0.6, 0.85, 0.6), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(-20), 0, 0), red)
	local head = CFrame.new(0, 0.55, -0.15)
	a.ball(0.5, head, red)
	a.egg(Vector3.new(0.28, 0.2, 0.22), head * CFrame.new(0, 0.02, -0.18), WHITE)
	a.wedge(Vector3.new(0.14, 0.28, 0.24), head * CFrame.new(0, -0.08, -0.32) * CFrame.Angles(math.rad(180), 0, 0), Color3.fromRGB(40, 36, 36))
	a.wedge(Vector3.new(0.13, 0.12, 0.16), head * CFrame.new(0, 0.07, -0.32), Color3.fromRGB(240, 230, 210))
	a.eyes(0.13, head.Y + 0.04, head.Z - 0.15, 0.09)
	for _, sx in ipairs({ -1, 1 }) do
		local wing = CFrame.new(sx * 0.42, 0.05, 0.05) * CFrame.Angles(0, 0, math.rad(sx * 55))
		a.egg(Vector3.new(0.18, 0.75, 0.42), wing, red)
		a.egg(Vector3.new(0.17, 0.55, 0.4), wing * CFrame.new(0, -0.35, 0), Color3.fromRGB(250, 205, 40))
		a.egg(Vector3.new(0.16, 0.55, 0.36), wing * CFrame.new(0, -0.75, 0), Color3.fromRGB(40, 110, 220))
	end
	-- long tail hanging down and back from the bottom of the body, blue tip
	a.box(Vector3.new(0.18, 0.05, 1.0), CFrame.new(0, -0.62, 0.58) * CFrame.Angles(math.rad(40), 0, 0), red)
	a.box(Vector3.new(0.16, 0.08, 0.6), CFrame.new(0, -1.07, 1.12) * CFrame.Angles(math.rad(40), 0, 0), Color3.fromRGB(40, 110, 220))
	return m, nil -- flies
end

-- Axolotl: pink, smiling, with feathery gills, floating in a glass bubble.
function BUILDERS.Ajolote(def)
	local m, a = newPet("Ajolote")
	local pink = def.Color
	local gill = Color3.fromRGB(235, 70, 120)
	a.egg(Vector3.new(0.6, 0.45, 1.2), CFrame.new(0, 0, 0.1), pink)
	local head = CFrame.new(0, 0.05, -0.55)
	a.egg(Vector3.new(0.85, 0.5, 0.6), head, pink)
	a.eyes(0.28, head.Y + 0.1, head.Z - 0.18, 0.11)
	a.box(Vector3.new(0.28, 0.03, 0.03), head * CFrame.new(0, -0.07, -0.3), Color3.fromRGB(150, 60, 90)) -- the smile
	for _, sx in ipairs({ -1, 1 }) do
		for k = -1, 1 do
			a.box(Vector3.new(0.38, 0.06, 0.08), head * CFrame.new(sx * 0.55, 0.12 + k * 0.12, 0.08) * CFrame.Angles(0, 0, math.rad(sx * (20 + k * 25))), gill, SM.Neon)
		end
		for _, z in ipairs({ -0.25, 0.45 }) do
			a.egg(Vector3.new(0.14, 0.12, 0.3), CFrame.new(sx * 0.35, -0.2, z) * CFrame.Angles(0, 0, math.rad(sx * 30)), pink)
		end
	end
	a.wedge(Vector3.new(0.08, 0.4, 0.8), CFrame.new(0, 0.05, 0.95), Color3.fromRGB(245, 185, 205))
	local bubble = a.ball(2.4, CFrame.new(0, 0, 0.1), Color3.fromRGB(180, 230, 255), SM.Glass)
	bubble.Transparency = 0.75
	return m, nil -- floats
end

----------------------------------------------------------------------
-- Following
----------------------------------------------------------------------
-- Where each following pet walks, relative to the player's root (behind, to the side).
local SLOT_OFFSET = { Vector3.new(2.6, 0, 2.4), Vector3.new(-2.6, 0, 2.4) }
local FLY_HEIGHT = { Guacamaya = 2.2, Ajolote = 0.8 } -- above the player's root

local function rootGroundOffset(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.RigType == Enum.HumanoidRigType.R15 then
		return hum.HipHeight + root.Size.Y / 2
	end
	return 3
end

local function despawn(player, petId)
	local list = active[player]
	if list and list[petId] then
		list[petId]:Destroy()
		list[petId] = nil
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local att = root and root:FindFirstChild("PetSlot_" .. petId)
	if att then
		att:Destroy()
	end
end

local function spawnPet(player, petId, slot)
	local def = Config.PetById[petId]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local builder = BUILDERS[petId]
	if not def or not root or not builder then
		return
	end
	local m, rest = builder(def)
	m.Name = player.Name .. "_" .. petId
	-- target attachment on the player: beside and behind, at the pet's height
	local offset = SLOT_OFFSET[slot] or SLOT_OFFSET[1]
	local y = rest and (rest - rootGroundOffset(char)) or FLY_HEIGHT[petId] or 1
	local target = Instance.new("Attachment")
	target.Name = "PetSlot_" .. petId
	target.Position = Vector3.new(offset.X, y, offset.Z)
	target:SetAttribute("BaseY", y) -- the owner's client bobs the pet around this
	target:SetAttribute("Flies", rest == nil)
	target.Parent = root
	local pr = m.PrimaryPart
	local a0 = Instance.new("Attachment")
	a0.Parent = pr
	local ap = Instance.new("AlignPosition")
	ap.Attachment0 = a0
	ap.Attachment1 = target
	ap.MaxForce = 1e6
	ap.Responsiveness = 18
	ap.Parent = pr
	local ao = Instance.new("AlignOrientation")
	ao.Attachment0 = a0
	ao.Attachment1 = target
	ao.MaxTorque = 1e6
	ao.Responsiveness = 18
	ao.Parent = pr
	-- name tag
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(140, 22)
	tag.StudsOffset = Vector3.new(0, 1.4, 0)
	tag.MaxDistance = 35
	tag.LightInfluence = 0
	tag.Adornee = pr
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	t.Text = def.Name
	t.Parent = tag
	tag.Parent = pr
	m:PivotTo(target.WorldCFrame)
	m.Parent = folder
	pcall(function()
		pr:SetNetworkOwner(player)
	end)
	active[player] = active[player] or {}
	active[player][petId] = m
end

----------------------------------------------------------------------
function P.Init(registry)
	S = registry
	folder = workspace:FindFirstChild("Pets") or Instance.new("Folder")
	folder.Name = "Pets"
	folder.Parent = workspace
end

-- Rebuild the pets that follow this player (on spawn, and when the list changes).
function P.Apply(player)
	local data = S.DataService.Get(player)
	for id in pairs(active[player] or {}) do
		despawn(player, id)
	end
	if not data then
		return
	end
	-- keep the saved list valid: owned pets only, no more than the slots allow
	local slots = S.EconomyService.PetSlots(data)
	local keep = {}
	for _, id in ipairs(data.petsOn) do
		if data.pets[id] and Config.PetById[id] and not table.find(keep, id) and #keep < slots then
			table.insert(keep, id)
		end
	end
	data.petsOn = keep
	for i, id in ipairs(keep) do
		spawnPet(player, id, i)
	end
end

-- Follow you. If every slot is taken, the pet that's been out longest goes home.
function P.Equip(player, petId)
	local data = S.DataService.Get(player)
	if not data or not data.pets[petId] or table.find(data.petsOn, petId) then
		return
	end
	table.insert(data.petsOn, petId)
	while #data.petsOn > S.EconomyService.PetSlots(data) do
		table.remove(data.petsOn, 1)
	end
	P.Apply(player)
end

function P.Unequip(player, petId)
	local data = S.DataService.Get(player)
	local i = data and table.find(data.petsOn, petId)
	if i then
		table.remove(data.petsOn, i)
		P.Apply(player)
	end
end

-- Summed bonuses of the pets following this player: { Coins, Tips, XP } fractions.
function P.Bonus(player)
	local out = { Coins = 0, Tips = 0, XP = 0 }
	local data = S.DataService.Get(player)
	if not data then
		return out
	end
	for _, id in ipairs(data.petsOn) do
		local def = data.pets[id] and Config.PetById[id]
		if def then
			for k, v in pairs(def.Bonus) do
				out[k] += v
			end
		end
	end
	return out
end

function P.OnPlayerRemoving(player)
	for id in pairs(active[player] or {}) do
		despawn(player, id)
	end
	active[player] = nil
end

P.Builders = BUILDERS -- for previews and tests

return P
