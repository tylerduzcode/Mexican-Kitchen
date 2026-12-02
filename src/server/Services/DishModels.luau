-- DishModels: the 3D dishes you carry and that sit on stations. Keys match
-- Recipe.Model in Cooking/Recipes.luau; Validate checks every recipe has a builder.
local DM = {}

local function propPart(parent, size, cf, color, shape)
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

-- Hard-shell taco de asada: a golden folded shell (two half-disc walls leaning
-- apart over a rounded fold) stuffed with carne asada, cilantro and onion that
-- poke out over the rim. Built once around the origin (fold on the X axis,
-- opening up) and cloned for every held dish.
local TACO_R, TACO_LEAN = 0.78, math.rad(20)
local SHELL = Color3.fromRGB(240, 186, 64)
local tacoTemplate

local function tacoRimHeight(x)
	return math.sqrt(math.max(TACO_R * TACO_R - x * x, 0)) * math.cos(TACO_LEAN)
end

local function buildTacoTemplate()
	local m = Instance.new("Model")
	local T = 0.08
	local wallSize = Vector3.new(T, TACO_R * 2, TACO_R * 2)
	local face = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis -> Z, disc in XY plane
	local ok, shell = pcall(function()
		local holder = Instance.new("Folder")
		holder.Parent = workspace
		local a = propPart(holder, wallSize, CFrame.Angles(TACO_LEAN, 0, 0) * CFrame.new(0, 0, -T / 2) * face, SHELL, Enum.PartType.Cylinder)
		local b = propPart(holder, wallSize, CFrame.Angles(-TACO_LEAN, 0, 0) * CFrame.new(0, 0, T / 2) * face, SHELL, Enum.PartType.Cylinder)
		local fold = propPart(holder, Vector3.new(TACO_R * 1.9, 0.2, 0.2), CFrame.new(0, 0.07, 0), SHELL, Enum.PartType.Cylinder)
		local cutter = propPart(holder, Vector3.new(4, 2, 4), CFrame.new(0, -1 - 0.03, 0), SHELL)
		a.Anchored, b.Anchored, fold.Anchored, cutter.Anchored = true, true, true, true
		local u = a:UnionAsync({ b, fold })
		u.Parent = holder
		local s = u:SubtractAsync({ cutter })
		s.UsePartColor = true
		s.Color = SHELL
		s.Material = Enum.Material.SmoothPlastic
		s.CanCollide, s.CanQuery, s.CanTouch, s.Massless, s.Anchored = false, false, false, true, false
		s.Parent = m
		holder:Destroy()
		return s
	end)
	if not ok or not shell then
		-- No CSG available: stack thin slices into the same half-disc walls.
		for i = -6, 6 do
			local x = i / 6 * (TACO_R - 0.06)
			local h = tacoRimHeight(x)
			for _, sgn in ipairs({ -1, 1 }) do
				propPart(m, Vector3.new(TACO_R / 6 + 0.02, h, T),
					CFrame.Angles(sgn * TACO_LEAN, 0, 0) * CFrame.new(x, h / 2, sgn * T / 2), SHELL)
			end
		end
	end

	local MEAT = { Color3.fromRGB(110, 58, 30), Color3.fromRGB(132, 74, 40), Color3.fromRGB(92, 48, 26) }
	local CILANTRO = { Color3.fromRGB(58, 150, 52), Color3.fromRGB(82, 172, 64) }
	local ONION = Color3.fromRGB(248, 246, 236)
	-- packed carne underneath so the shell never looks hollow
	propPart(m, Vector3.new(0.9, 0.26, 0.26), CFrame.new(0, 0.53, 0), MEAT[3], Enum.PartType.Cylinder)
	local rng = Random.new(7)
	for i = 0, 8 do
		local x = -0.44 + i * 0.11
		local y = tacoRimHeight(x) - 0.02 + rng:NextNumber(-0.04, 0.05)
		local s = rng:NextNumber(0.2, 0.27)
		propPart(m, Vector3.new(s, s * 0.85, s), CFrame.new(x, y, rng:NextNumber(-0.06, 0.06))
			* CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 3), rng:NextNumber(-0.6, 0.6)), MEAT[i % 3 + 1])
	end
	for i = 0, 10 do
		local x = -0.55 + i * 0.11
		local y = tacoRimHeight(x) + 0.1 + rng:NextNumber(-0.03, 0.04)
		propPart(m, Vector3.new(0.2, 0.04, 0.13), CFrame.new(x, y, rng:NextNumber(-0.12, 0.12))
			* CFrame.Angles(rng:NextNumber(-0.7, 0.7), rng:NextNumber(0, 3), rng:NextNumber(-0.7, 0.7)), CILANTRO[i % 2 + 1])
	end
	for i = 0, 6 do
		local x = -0.45 + i * 0.15
		local y = tacoRimHeight(x) + 0.08 + rng:NextNumber(-0.02, 0.03)
		propPart(m, Vector3.new(0.09, 0.09, 0.09), CFrame.new(x, y, rng:NextNumber(-0.1, 0.1))
			* CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 1), 0), ONION)
	end
	return m
end

local function getTacoTemplate()
	if not tacoTemplate then
		tacoTemplate = buildTacoTemplate()
	end
	return tacoTemplate
end

local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis X -> Y

local function ellipsoid(parent, size, cf, color)
	local part = propPart(parent, size, cf, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Horchata: a barrel-shaped glass jar of creamy horchata, ridged like a
-- vitrolero, foamy on top, with two cinnamon sticks.
local function buildHorchata(m, base)
	local GLASS = Color3.fromRGB(236, 242, 246)
	local CREAM = { Color3.fromRGB(232, 216, 182), Color3.fromRGB(220, 202, 166) }
	local W, H = 1.1, 1.5
	local function glass(part, t)
		part.Material = Enum.Material.Glass
		part.Transparency = t
		return part
	end
	glass(ellipsoid(m, Vector3.new(W, H, W), base * CFrame.new(0, H / 2, 0), GLASS), 0.62)
	-- liquid in ridged bands that follow the jar's curve
	for i = 0, 4 do
		local y = 0.12 + i * 0.19 + 0.095
		local r = W / 2 * math.sqrt(math.max(1 - ((y - H / 2) / (H / 2)) ^ 2, 0)) * 0.9
		propPart(m, Vector3.new(0.19, r * 2, r * 2), base * CFrame.new(0, y, 0) * UP, CREAM[i % 2 + 1], Enum.PartType.Cylinder)
	end
	local topY = 0.12 + 5 * 0.19
	local rng = Random.new(11)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		local rad = rng:NextNumber(0.05, 0.3)
		propPart(m, Vector3.new(0.12, 0.12, 0.12), base * CFrame.new(math.cos(a) * rad, topY, math.sin(a) * rad),
			Color3.fromRGB(250, 246, 234), Enum.PartType.Ball)
	end
	glass(propPart(m, Vector3.new(0.22, 0.62, 0.62), base * CFrame.new(0, H - 0.06, 0) * UP, GLASS, Enum.PartType.Cylinder), 0.55)
	glass(propPart(m, Vector3.new(0.07, 0.72, 0.72), base * CFrame.new(0, H + 0.07, 0) * UP, Color3.fromRGB(250, 250, 252), Enum.PartType.Cylinder), 0.3)
	for _, s in ipairs({ { -0.06, 8, 0.04 }, { 0.07, -6, -0.03 } }) do
		local stick = propPart(m, Vector3.new(0.9, 0.09, 0.09),
			base * CFrame.new(s[1], H - 0.02, s[3]) * CFrame.Angles(0, 0, math.rad(s[2])) * UP, Color3.fromRGB(96, 52, 28), Enum.PartType.Cylinder)
		stick.Material = Enum.Material.Wood
	end
end

-- Burrito: wrapped in crinkly foil with the top peeled back to show the
-- tortilla and a bite's worth of colorful filling on the front.
local function buildBurrito(m, base)
	local FOIL = Color3.fromRGB(196, 198, 204)
	local TORTILLA = Color3.fromRGB(226, 204, 170)
	local function foil(part)
		part.Material = Enum.Material.Metal
		return part
	end
	foil(ellipsoid(m, Vector3.new(0.86, 0.6, 0.82), base * CFrame.new(0, 0.3, 0), FOIL))
	foil(propPart(m, Vector3.new(0.88, 0.86, 0.86), base * CFrame.new(0, 0.73, 0) * UP, FOIL, Enum.PartType.Cylinder))
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		foil(propPart(m, Vector3.new(0.36, 0.24, 0.04),
			base * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.2, -0.42) * CFrame.Angles(math.rad(-25), 0, 0), FOIL))
	end
	ellipsoid(m, Vector3.new(0.78, 0.9, 0.74), base * CFrame.new(0, 1.3, 0), TORTILLA)
	ellipsoid(m, Vector3.new(0.5, 0.3, 0.62), base * CFrame.new(0.14, 1.68, 0.02) * CFrame.Angles(0, 0, math.rad(-28)), TORTILLA)
	-- the bite: dark filling with rice, beans, salsa and peppers
	ellipsoid(m, Vector3.new(0.32, 0.44, 0.08), base * CFrame.new(0, 1.34, -0.33) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(78, 52, 34))
	local BITS = {
		Color3.fromRGB(70, 160, 60), Color3.fromRGB(210, 50, 40), Color3.fromRGB(240, 150, 40),
		Color3.fromRGB(245, 235, 200), Color3.fromRGB(60, 120, 50), Color3.fromRGB(200, 70, 40),
	}
	local rng = Random.new(5)
	for i = 1, 12 do
		propPart(m, Vector3.new(0.06, 0.06, 0.06),
			base * CFrame.new(rng:NextNumber(-0.11, 0.11), 1.34 + rng:NextNumber(-0.17, 0.17), -0.37)
			* CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 1), 0), BITS[i % #BITS + 1])
	end
end

-- Pozole rojo: a flared clay bowl of red broth with hominy, pork, beans and
-- a pile of fresh greens in the middle.
local function buildPozole(m, base)
	local CLAY = Color3.fromRGB(150, 78, 48)
	local RIM = Color3.fromRGB(172, 94, 60)
	-- flared bowl: stacked bands that widen toward the rim
	for i = 0, 4 do
		propPart(m, Vector3.new(0.13, 1.0 + i * 0.12, 1.0 + i * 0.12), base * CFrame.new(0, 0.06 + i * 0.12, 0) * UP, CLAY, Enum.PartType.Cylinder)
	end
	propPart(m, Vector3.new(0.09, 1.62, 1.62), base * CFrame.new(0, 0.62, 0) * UP, RIM, Enum.PartType.Cylinder)
	local top = 0.68
	propPart(m, Vector3.new(0.04, 1.38, 1.38), base * CFrame.new(0, top, 0) * UP, Color3.fromRGB(196, 32, 24), Enum.PartType.Cylinder)
	local rng = Random.new(3)
	local function at(a, r, y)
		return base * CFrame.new(math.cos(a) * r, top + y, math.sin(a) * r)
	end
	-- hominy: clusters of puffy golden kernels
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.4
		for k = 1, 4 do
			propPart(m, Vector3.new(0.11, 0.11, 0.11), at(a, 0.44, 0.04) * CFrame.new(rng:NextNumber(-0.08, 0.08), rng:NextNumber(0, 0.05), rng:NextNumber(-0.08, 0.08)),
				k % 2 == 0 and Color3.fromRGB(250, 196, 70) or Color3.fromRGB(244, 160, 48), Enum.PartType.Ball)
		end
	end
	-- pork chunks
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 - 0.35
		propPart(m, Vector3.new(0.15, 0.1, 0.15), at(a, 0.47, 0.03) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 3), 0),
			Color3.fromRGB(150, 84, 56))
	end
	-- beans
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + 0.9
		propPart(m, Vector3.new(0.09, 0.09, 0.09), at(a, rng:NextNumber(0.25, 0.58), 0.02), Color3.fromRGB(176, 58, 36), Enum.PartType.Ball)
	end
	-- fresh greens piled in the middle
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local g = i % 2 == 0 and Color3.fromRGB(46, 156, 56) or Color3.fromRGB(30, 112, 40)
		propPart(m, Vector3.new(0.14, 0.04, 0.3), at(a, 0.12, 0.1) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.rad(-35)), g)
	end
	propPart(m, Vector3.new(0.16, 0.16, 0.16), at(0, 0, 0.16) * CFrame.Angles(0.5, 0.7, 0), Color3.fromRGB(70, 176, 70))
end

local function dishModel(modelKey)
	local m = Instance.new("Model")
	m.Name = "HeldDish"
	local up = UP
	local function p(size, cf, color, shape)
		return propPart(m, size, cf, color, shape)
	end
	if modelKey == "Horchata" then
		buildHorchata(m, CFrame.new(0, -0.35, 0))
		m.WorldPivot = CFrame.new()
		return m
	elseif modelKey == "Burrito" then
		buildBurrito(m, CFrame.new(0, -0.35, 0))
		m.WorldPivot = CFrame.new()
		return m
	elseif modelKey == "Pozole" then
		buildPozole(m, CFrame.new())
		m.WorldPivot = CFrame.new()
		return m
	end
	p(Vector3.new(0.12, 1.8, 1.8), up, Color3.fromRGB(245, 245, 240), Enum.PartType.Cylinder)
	if modelKey == "Taco" then
		for _, src in ipairs(getTacoTemplate():GetChildren()) do
			local c = src:Clone()
			c.CFrame = CFrame.new(0, 0.06, 0) * src.CFrame
			c.Parent = m
		end
	elseif modelKey == "Quesadilla" then
		p(Vector3.new(0.25, 1.4, 1.4), CFrame.new(0, 0.15, 0) * up, Color3.fromRGB(226, 180, 90), Enum.PartType.Cylinder)
		p(Vector3.new(0.06, 0.06, 1.4), CFrame.new(0, 0.29, 0), Color3.fromRGB(150, 100, 40))
	else
		p(Vector3.new(1.1, 0.7, 0.7), CFrame.new(0, 0.6, 0) * up, Color3.fromRGB(245, 236, 214), Enum.PartType.Cylinder)
		p(Vector3.new(0.05, 0.6, 0.6), CFrame.new(0, 1.16, 0) * up, Color3.fromRGB(170, 110, 60), Enum.PartType.Cylinder)
		p(Vector3.new(0.08, 1, 0.08), CFrame.new(0.15, 1.4, 0) * CFrame.Angles(0, 0, math.rad(12)), Color3.fromRGB(236, 72, 153))
	end
	m.WorldPivot = CFrame.new()
	return m
end

local function attachVisual(player, modelKey)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("HeldDish")
	if old then
		old:Destroy()
	end
	if not modelKey then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso then
		return
	end
	local m = dishModel(modelKey)
	m:PivotTo(torso.CFrame * CFrame.new(0, -0.5, -1.5))
	for _, part in ipairs(m:GetChildren()) do
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = part
		w.Parent = part
	end
	m.Parent = char
end

DM.Keys = { Taco = true, Quesadilla = true, Horchata = true, Pozole = true, Burrito = true }
DM.Build = dishModel -- (modelKey) -> Model with WorldPivot at the dish's base
DM.Prewarm = getTacoTemplate -- builds the taco CSG once, off the hot path
DM.AttachToCharacter = attachVisual -- (player, modelKey or nil)

return DM
