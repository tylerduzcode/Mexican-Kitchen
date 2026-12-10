-- Decor: the things Comedor and Puesto upgrades add to a kitchen plot.
-- Built once per plot when the server starts, in the plot's local frame (the same
-- frame tools/BuildWorld.luau uses: -Z faces the plaza, +Z is Abuela's house).
-- Each piece is a Model with a RequiresUnlock key, so RestaurantService.ApplyUnlocks
-- shows and hides it like the world's own upgrade props. "A+B" keys need both.
-- The mariachi is an NPC, so he is spawned and removed instead (Decor.Apply).
local Decor = {}

local SM = Enum.Material
local UP = CFrame.Angles(0, 0, math.rad(90))
local FLAGS = {
	Color3.fromRGB(236, 72, 153), Color3.fromRGB(249, 115, 22), Color3.fromRGB(250, 204, 21),
	Color3.fromRGB(34, 197, 94), Color3.fromRGB(59, 130, 246), Color3.fromRGB(168, 85, 247),
}
local WOOD = Color3.fromRGB(128, 86, 54)
local DARKWOOD = Color3.fromRGB(86, 56, 36)

local function part(parent, name, size, cf, color, mat, collide)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or SM.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = collide == true
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function cyl(parent, name, height, diameter, cf, color, mat, collide)
	local p = part(parent, name, Vector3.new(height, diameter, diameter), cf * UP, color, mat, collide)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent, name, d, cf, color, mat)
	local p = part(parent, name, Vector3.new(d, d, d), cf, color, mat)
	p.Shape = Enum.PartType.Ball
	return p
end

local function model(parent, name, key)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("RequiresUnlock", key)
	m:SetAttribute("Decor", true)
	m.Parent = parent
	return m
end

-- Local-frame helper for one plot (BuildWorld's L(): Ground sits at y = 0.2).
local function frameOf(plot)
	local ground = plot.Model:FindFirstChild("Ground")
	local base = ground.CFrame * CFrame.new(0, -0.2, 0)
	return function(x, y, z)
		return base * CFrame.new(x, y, z)
	end
end

----------------------------------------------------------------------
-- Pieces
----------------------------------------------------------------------
local TABLE_X = { -15, -5, 5, 15 } -- BuildWorld dining tables, at z = -10
local TABLE_KEY = { "Sillas", "Sillas", "Sillas+ExtraTable1", "Sillas+ExtraTable2" }

local function chair(m, cf, color)
	part(m, "Seat", Vector3.new(1.7, 0.3, 1.7), cf * CFrame.new(0, 1.9, 0), color, SM.Wood, true)
	part(m, "Back", Vector3.new(1.7, 1.9, 0.25), cf * CFrame.new(0, 3, 0.78), color, SM.Wood, true)
	for _, o in ipairs({ { -0.7, -0.7 }, { 0.7, -0.7 }, { -0.7, 0.7 }, { 0.7, 0.7 } }) do
		part(m, "Leg", Vector3.new(0.22, 1.8, 0.22), cf * CFrame.new(o[1], 0.95, o[2]), DARKWOOD, SM.Wood)
	end
end

local function buildChairs(plot, L)
	for k, x in ipairs(TABLE_X) do
		local m = model(plot.Model, "Sillas" .. k, TABLE_KEY[k])
		-- one chair each side of the table, facing it
		chair(m, L(x - 3.4, 0.4, -10) * CFrame.Angles(0, math.rad(-90), 0), FLAGS[(k * 2) % #FLAGS + 1])
		chair(m, L(x + 3.4, 0.4, -10) * CFrame.Angles(0, math.rad(90), 0), FLAGS[(k * 2 + 1) % #FLAGS + 1])
	end
end

local function buildLights(plot, L)
	local m = model(plot.Model, "Luces", "Luces")
	local warm = { Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 120, 90), Color3.fromRGB(120, 220, 255), Color3.fromRGB(180, 255, 140) }
	local n = 0
	local function bulbs(from, to, count)
		for i = 0, count do
			local t = i / count
			local p = from:Lerp(to, t)
			local sag = math.sin(t * math.pi) * 0.6 -- a little droop between the posts
			n += 1
			ball(m, "Bulb", 0.42, L(p.X, p.Y - sag, p.Z), warm[n % #warm + 1], SM.Neon)
		end
		local mid = from:Lerp(to, 0.5)
		part(m, "Wire", Vector3.new((to - from).Magnitude, 0.06, 0.06), CFrame.lookAt(L(mid.X, mid.Y + 0.15, mid.Z).Position, L(to.X, to.Y + 0.15, to.Z).Position) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(40, 40, 40))
	end
	-- along the front beam (leaving the middle free for the piñata), the back beam
	-- and both sides
	bulbs(Vector3.new(-23.5, 10.2, -5.5), Vector3.new(-3, 10.2, -5.5), 9)
	bulbs(Vector3.new(3, 10.2, -5.5), Vector3.new(23.5, 10.2, -5.5), 9)
	bulbs(Vector3.new(-23.5, 10.2, 15.5), Vector3.new(23.5, 10.2, 15.5), 20)
	bulbs(Vector3.new(-23.5, 10.2, -5.5), Vector3.new(-23.5, 10.2, 15.5), 9)
	bulbs(Vector3.new(23.5, 10.2, -5.5), Vector3.new(23.5, 10.2, 15.5), 9)
	-- a soft glow over the tables
	for _, x in ipairs({ -12, 12 }) do
		local anchor = part(m, "Glow", Vector3.new(0.2, 0.2, 0.2), L(x, 9.6, -5.5), Color3.new(1, 1, 1))
		anchor.Transparency = 1
		anchor:SetAttribute("OrigT", 1)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 210, 150)
		light.Range = 16
		light.Brightness = 1.2
		light.Parent = anchor
	end
end

local function buildPinata(plot, L)
	local m = model(plot.Model, "Pinata", "Pinata")
	part(m, "Rope", Vector3.new(0.08, 1.6, 0.08), L(0, 9.75, -5.5), Color3.fromRGB(220, 200, 150))
	local center = L(0, 8.1, -5.5)
	ball(m, "Body", 1.9, center, Color3.fromRGB(236, 72, 153), SM.Foil)
	-- seven spikes, with a tassel at each tip
	local spikes = {
		Vector3.new(0, 1, 0), Vector3.new(0, -1, 0), Vector3.new(1, 0.25, 0), Vector3.new(-1, 0.25, 0),
		Vector3.new(0.6, -0.5, 0.6), Vector3.new(-0.6, -0.5, 0.6), Vector3.new(0, 0.3, -1),
	}
	for i, dir in ipairs(spikes) do
		dir = dir.Unit
		local color = FLAGS[i % #FLAGS + 1]
		local mid = center.Position + center:VectorToWorldSpace(dir) * 1.5
		local tip = center.Position + center:VectorToWorldSpace(dir) * 2.3
		part(m, "Spike", Vector3.new(0.55, 0.55, 1.9), CFrame.lookAt(mid, tip), color, SM.Foil)
		for t = 1, 3 do
			part(m, "Tassel", Vector3.new(0.08, 0.9, 0.08), CFrame.new(tip + Vector3.new((t - 2) * 0.15, -0.45, 0)), FLAGS[(i + t) % #FLAGS + 1], SM.Fabric)
		end
	end
end

local function buildSign(plot, L)
	local m = model(plot.Model, "Letrero", "Stand+Letrero")
	local board = part(m, "NeonSign", Vector3.new(6.4, 1.3, 0.25), L(-20, 11.35, -25.3), Color3.fromRGB(255, 70, 160), SM.Neon)
	part(m, "Frame", Vector3.new(6.8, 1.6, 0.15), L(-20, 11.35, -25.17), Color3.fromRGB(40, 30, 40))
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0
	g.Parent = board
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "¡ABIERTO!"
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = g
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 90, 170)
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = board
end

-- The tip jar on the stand counter. EconomyService fills it and wires the prompt.
local function buildTipJar(plot, L)
	local m = model(plot.Model, "TipJar", "Stand+Alcancia")
	local jarCF = L(-23, 4.55, -23.6)
	local jar = cyl(m, "Jar", 1.3, 1.1, jarCF, Color3.fromRGB(200, 235, 245), SM.Glass)
	jar.Transparency = 0.45
	cyl(m, "Lid", 0.15, 1.15, jarCF * CFrame.new(0, 0.72, 0), Color3.fromRGB(230, 180, 60), SM.Metal)
	cyl(m, "Coins", 0.1, 0.95, jarCF * CFrame.new(0, -0.55, 0), Color3.fromRGB(250, 200, 50), SM.Foil)
	local label = Instance.new("BillboardGui")
	label.Name = "JarLabel"
	label.Size = UDim2.fromOffset(120, 34)
	label.StudsOffset = Vector3.new(0, 1.6, 0)
	label.MaxDistance = 40
	label.LightInfluence = 0
	label.Adornee = jar
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 230, 120)
	t.TextStrokeTransparency = 0.2
	t.Text = "🫙 0 💰"
	t.Parent = label
	label.Parent = jar
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "JarPrompt"
	pr.ActionText = "Collect tips"
	pr.ObjectText = "Alcancía"
	pr.MaxActivationDistance = 9
	pr.RequiresLineOfSight = false
	pr.HoldDuration = 0
	pr.Parent = jar
end

----------------------------------------------------------------------
-- Mariachi (an NPC, spawned while the owner has the upgrade)
----------------------------------------------------------------------
local function charroHat(m, head)
	local s = math.max(head.Size.Y, 1) / 1.2
	local black = Color3.fromRGB(25, 22, 24)
	local gold = Color3.fromRGB(220, 180, 70)
	local function piece(size, cf, color)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = size * s
		p.CFrame = cf
		p.Color = color
		p.Material = SM.Fabric
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Parent = m
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = head
		wc.Part1 = p
		wc.Parent = p
	end
	local base = head.CFrame * CFrame.new(0, head.Size.Y * 0.35, 0)
	piece(Vector3.new(0.1, 3.2, 3.2), base * UP, black)
	piece(Vector3.new(0.12, 3.25, 3.25), base * CFrame.new(0, -0.03, 0) * UP, gold)
	piece(Vector3.new(0.9, 1.3, 1.3), base * CFrame.new(0, 0.45 * s, 0) * UP, black)
	piece(Vector3.new(0.18, 1.34, 1.34), base * CFrame.new(0, 0.2 * s, 0) * UP, gold)
end

local function guitar(m, torso)
	local function piece(name, size, cf, color, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = SM.Wood
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		if shape then
			p.Shape = shape
		end
		p.Parent = m
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = torso
		wc.Part1 = p
		wc.Parent = p
	end
	local front = torso.CFrame * CFrame.new(0.1, -0.35, -(torso.Size.Z / 2 + 0.35)) * CFrame.Angles(0, 0, math.rad(-35))
	piece("GuitarBody", Vector3.new(0.35, 1.6, 1.6), front * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(196, 130, 60), Enum.PartType.Cylinder)
	piece("GuitarHole", Vector3.new(0.37, 0.45, 0.45), front * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(40, 25, 15), Enum.PartType.Cylinder)
	piece("GuitarNeck", Vector3.new(0.25, 0.25, 2.1), front * CFrame.new(1.6, 0, 0) * CFrame.Angles(0, math.rad(90), 0), DARKWOOD)
end

function Decor.SpawnMariachi(plot, S)
	if plot.Mariachi and plot.Mariachi.Parent then
		return
	end
	local L = frameOf(plot)
	local m = S.NPC.Create({
		Name = "Mariachi",
		Skin = Color3.fromRGB(176, 120, 84),
		Shirt = Color3.fromRGB(28, 24, 28),
		Pants = Color3.fromRGB(28, 24, 28),
		Hair = Color3.fromRGB(25, 20, 18),
	})
	local head = m:FindFirstChild("Head")
	local torso = m:FindFirstChild("UpperTorso")
	if head then
		charroHat(m, head)
	end
	if torso then
		guitar(m, torso)
	end
	m.Parent = plot.Model
	local spot = L(21, 0.5, -15)
	S.NPC.PlaceAt(m, CFrame.lookAt(spot.Position, L(0, 0.5, -10).Position))
	S.NPC.Play(m, "Idle")
	plot.Mariachi = m
end

function Decor.RemoveMariachi(plot)
	if plot.Mariachi then
		plot.Mariachi:Destroy()
		plot.Mariachi = nil
	end
end

----------------------------------------------------------------------
function Decor.Build(plot)
	local L = frameOf(plot)
	buildChairs(plot, L)
	buildLights(plot, L)
	buildPinata(plot, L)
	buildSign(plot, L)
	buildTipJar(plot, L)
end

-- After unlocks change: the mariachi comes and goes with the owner's upgrade.
function Decor.Apply(plot, S, unlocked)
	if unlocked("Mariachi") then
		Decor.SpawnMariachi(plot, S)
	else
		Decor.RemoveMariachi(plot)
	end
end

return Decor
