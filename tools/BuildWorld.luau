-- Abuela's Kitchen: world generator.
-- Run once in Studio (Command Bar or as a plugin script) to (re)build the city
-- and the six restaurant plots. It deletes and recreates Workspace.Plots and Workspace.City.

local Lighting = game:GetService("Lighting")
local SM = Enum.Material

for _, n in ipairs({ "Plots", "Plaza", "City" }) do
	local o = workspace:FindFirstChild(n)
	if o then
		o:Destroy()
	end
end

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function part(parent, name, size, cf, color, mat, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or SM.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in pairs(props) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local UP = CFrame.Angles(0, 0, math.rad(90))
local function cyl(parent, name, height, diameter, cf, color, mat, props)
	local p = part(parent, name, Vector3.new(height, diameter, diameter), cf * UP, color, mat, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent, name, d, cf, color, mat)
	local p = part(parent, name, Vector3.new(d, d, d), cf, color, mat)
	p.Shape = Enum.PartType.Ball
	return p
end

local HIDDEN = { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }
local function marker(parent, name, cf, size)
	return part(parent, name, size or Vector3.new(1, 1, 1), cf, Color3.new(1, 1, 1), SM.SmoothPlastic, HIDDEN)
end

local function sign(p, text, face, textColor)
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.2
	local t = Instance.new("TextLabel")
	t.Name = "Label"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextColor3 = textColor or Color3.new(1, 1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = t
	t.Parent = g
	g.Parent = p
	return g
end

local function folder(parent, name, unlockKey)
	local m = Instance.new("Model")
	m.Name = name
	if unlockKey then
		m:SetAttribute("RequiresUnlock", unlockKey)
	end
	m.Parent = parent
	return m
end

----------------------------------------------------------------------
-- Palette
----------------------------------------------------------------------
local C = {
	sand = Color3.fromRGB(226, 205, 168),
	tile = Color3.fromRGB(196, 110, 72),
	tileLight = Color3.fromRGB(214, 160, 112),
	wood = Color3.fromRGB(128, 86, 54),
	darkwood = Color3.fromRGB(86, 56, 36),
	white = Color3.fromRGB(246, 241, 230),
	talavera = Color3.fromRGB(38, 78, 168),
	metal = Color3.fromRGB(48, 48, 52),
	coal = Color3.fromRGB(255, 108, 36),
	adobe = Color3.fromRGB(212, 168, 118),
	roof = Color3.fromRGB(176, 78, 50),
	green = Color3.fromRGB(72, 140, 72),
	cactus = Color3.fromRGB(78, 140, 88),
	glass = Color3.fromRGB(200, 230, 240),
	chalk = Color3.fromRGB(42, 58, 48),
	stone = Color3.fromRGB(198, 186, 168),
	water = Color3.fromRGB(80, 170, 210),
	jacaranda = Color3.fromRGB(150, 110, 205),
}
local WALLS = {
	Color3.fromRGB(232, 118, 160), Color3.fromRGB(64, 186, 186), Color3.fromRGB(240, 196, 70),
	Color3.fromRGB(90, 130, 215), Color3.fromRGB(240, 140, 60), Color3.fromRGB(150, 200, 85),
}
local FLAGS = {
	Color3.fromRGB(236, 72, 153), Color3.fromRGB(249, 115, 22), Color3.fromRGB(250, 204, 21),
	Color3.fromRGB(34, 197, 94), Color3.fromRGB(59, 130, 246), Color3.fromRGB(168, 85, 247),
}
local CLOTHS = { Color3.fromRGB(236, 72, 153), Color3.fromRGB(250, 204, 21), Color3.fromRGB(59, 130, 246), Color3.fromRGB(34, 197, 94) }

local Plots = Instance.new("Folder")
Plots.Name = "Plots"
Plots.Parent = workspace

----------------------------------------------------------------------
-- One kitchen plot. Local frame: -Z faces the plaza (gate side),
-- +Z is the back where Abuela's house stands.
----------------------------------------------------------------------
local function buildPlot(i, base)
	local m = Instance.new("Model")
	m.Name = "Plot" .. i
	m:SetAttribute("Index", i)
	local wallC = WALLS[i]
	local function L(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local FACE_KITCHEN = CFrame.Angles(0, math.pi, 0) -- turn to face +Z

	local ground = part(m, "Ground", Vector3.new(64, 0.4, 64), L(0, 0.2, 0), C.sand, SM.Sand)
	m.PrimaryPart = ground
	part(m, "Patio", Vector3.new(48, 0.1, 22), L(0, 0.45, 5), C.tile, SM.Slate)
	part(m, "DiningFloor", Vector3.new(48, 0.1, 12), L(0, 0.45, -11), C.tileLight, SM.Slate)

	-- Adobe fence with a gate toward the plaza
	local fence = folder(m, "Fence")
	-- Side walls fit between the front and back walls, and so do their caps, so no
	-- two pieces share a face at the corners (shared faces flicker: z-fighting).
	local walls = {
		{ Vector3.new(27, 3.5, 1), L(-18.5, 2.15, -31.5), Vector3.new(27.3, 0.4, 1.3) },
		{ Vector3.new(27, 3.5, 1), L(18.5, 2.15, -31.5), Vector3.new(27.3, 0.4, 1.3) },
		{ Vector3.new(1, 3.5, 62), L(-31.5, 2.15, 0), Vector3.new(1.3, 0.4, 61.7) },
		{ Vector3.new(1, 3.5, 62), L(31.5, 2.15, 0), Vector3.new(1.3, 0.4, 61.7) },
		{ Vector3.new(64, 3.5, 1), L(0, 2.15, 31.5), Vector3.new(64.3, 0.4, 1.3) },
	}
	for _, f in ipairs(walls) do
		part(fence, "Wall", f[1], f[2], C.adobe, SM.Plaster)
		part(fence, "Cap", f[3], f[2] * CFrame.new(0, 1.95, 0), wallC, SM.Plaster)
	end
	part(m, "GatePillar", Vector3.new(1.6, 9, 1.6), L(-5.3, 4.9, -31.5), wallC, SM.Plaster)
	part(m, "GatePillar", Vector3.new(1.6, 9, 1.6), L(5.3, 4.9, -31.5), wallC, SM.Plaster)
	part(m, "GateBeam", Vector3.new(12.4, 1.2, 1.8), L(0, 9.9, -31.5), C.darkwood, SM.Wood)
	local signPart = part(m, "Sign", Vector3.new(9.6, 2, 0.4), L(0, 8.1, -31.5), C.white, SM.Wood)
	sign(signPart, "Cocina disponible", Enum.NormalId.Front, Color3.fromRGB(150, 50, 40))
	sign(signPart, "Cocina disponible", Enum.NormalId.Back, Color3.fromRGB(150, 50, 40))
	marker(m, "Gate", L(0, 3.4, -31.5), Vector3.new(8, 6, 1))

	-- Abuela's house (back of the plot). You start inside it.
	local house = folder(m, "House")
	part(house, "BackWall", Vector3.new(44, 13, 1), L(0, 6.9, 30.5), wallC, SM.Plaster)
	-- side walls sit between the front and back walls (no shared faces at the corners)
	part(house, "SideWall", Vector3.new(1, 13, 12.5), L(-21.5, 6.9, 23.75), wallC, SM.Plaster)
	part(house, "SideWall", Vector3.new(1, 13, 12.5), L(21.5, 6.9, 23.75), wallC, SM.Plaster)
	part(house, "FrontWall", Vector3.new(19, 13, 1), L(-12.5, 6.9, 17), wallC, SM.Plaster)
	part(house, "FrontWall", Vector3.new(19, 13, 1), L(12.5, 6.9, 17), wallC, SM.Plaster)
	part(house, "Lintel", Vector3.new(6, 4, 1), L(0, 11.4, 17), wallC, SM.Plaster)
	part(house, "Floor", Vector3.new(42, 0.1, 13), L(0, 0.45, 24), C.tileLight, SM.Slate)
	local roof = part(house, "Roof", Vector3.new(46, 0.8, 16), L(0, 13.8, 24), C.roof, SM.Slate, { CanQuery = false })
	roof:SetAttribute("FadeInside", true)
	local parapet = part(house, "Parapet", Vector3.new(46.2, 1, 0.7), L(0, 14.6, 16.25), wallC, SM.Plaster, { CanQuery = false })
	parapet:SetAttribute("FadeInside", true)
	part(house, "TalaveraBand", Vector3.new(44, 0.8, 0.15), L(0, 12.8, 16.42), C.talavera, SM.SmoothPlastic, { CanCollide = false })
	local houseSign = part(house, "HouseSign", Vector3.new(8, 1.6, 0.2), L(0, 10.9, 16.35), C.white, SM.Wood, { CanCollide = false })
	sign(houseSign, "Casa de Abuela", Enum.NormalId.Front, Color3.fromRGB(150, 50, 40))
	for _, x in ipairs({ -12, 12 }) do
		part(house, "Window", Vector3.new(5, 4, 0.2), L(x, 7.8, 16.4), Color3.fromRGB(40, 60, 90), SM.Glass, { Transparency = 0.2 })
		part(house, "Shutter", Vector3.new(1.5, 4.2, 0.2), L(x - 3.3, 7.8, 16.35), C.talavera, SM.Wood)
		part(house, "Shutter", Vector3.new(1.5, 4.2, 0.2), L(x + 3.3, 7.8, 16.35), C.talavera, SM.Wood)
		part(house, "Sill", Vector3.new(5.6, 0.4, 0.6), L(x, 5.6, 16.2), C.white, SM.Plaster)
	end
	-- interior: family table, ofrenda shelf with marigolds and candles
	part(house, "DiningTable", Vector3.new(6, 0.4, 3.5), L(-12, 3.1, 25), C.wood, SM.Wood)
	part(house, "TableBase", Vector3.new(1, 2.6, 1), L(-12, 1.7, 25), C.darkwood, SM.Wood)
	for _, dx in ipairs({ -2.2, 2.2 }) do
		part(house, "Chair", Vector3.new(1.6, 2, 1.6), L(-12 + dx, 1.4, 27.8), C.wood, SM.Wood)
	end
	part(house, "Shelf", Vector3.new(7, 0.4, 1.4), L(12, 4.4, 29.6), C.wood, SM.Wood)
	part(house, "Photo", Vector3.new(2.2, 2.8, 0.1), L(12, 7.4, 29.95), Color3.fromRGB(90, 60, 40), SM.Wood)
	for k = -2, 2 do
		cyl(house, "Candle", 0.8, 0.35, L(12 + k * 1.2, 5, 29.6), Color3.fromRGB(255, 240, 210))
		ball(house, "Flame", 0.25, L(12 + k * 1.2, 5.55, 29.6), Color3.fromRGB(255, 170, 60), SM.Neon)
	end
	for _, dx in ipairs({ -3.2, 3.2 }) do
		ball(house, "Cempasuchil", 0.8, L(12 + dx, 5, 29.4), Color3.fromRGB(250, 140, 20), SM.Grass)
	end
	marker(m, "HouseZone", L(0, 6.9, 24), Vector3.new(42, 13, 13))

	-- Kitchen counters along the house front (open-air patio kitchen)
	local kitchen = folder(m, "Kitchen")
	for _, x in ipairs({ -12, 12 }) do
		part(kitchen, "Counter", Vector3.new(16, 3.2, 3), L(x, 2, 15), C.white, SM.Plaster)
		part(kitchen, "CounterTop", Vector3.new(16.4, 0.3, 3.4), L(x, 3.75, 15), C.tile, SM.Slate)
		part(kitchen, "CounterTrim", Vector3.new(16, 0.6, 0.1), L(x, 2.9, 13.46), C.talavera, SM.SmoothPlastic, { CanCollide = false })
		for k = -3, 3 do
			part(kitchen, "Azulejo", Vector3.new(1.1, 1.1, 0.08), L(x + k * 2.2, 1.6, 13.46), C.talavera, SM.SmoothPlastic, { CanCollide = false })
		end
	end

	-- Grill + comal
	local grill = part(kitchen, "Station", Vector3.new(6, 0.8, 2.6), L(-14, 4.3, 15), C.metal, SM.DiamondPlate)
	grill:SetAttribute("StationType", "Grill")
	part(kitchen, "Coals", Vector3.new(5.4, 0.12, 2.2), L(-14, 4.76, 15), C.coal, SM.Neon)
	for k = -2, 2 do
		part(kitchen, "Grate", Vector3.new(0.12, 0.12, 2.4), L(-14 + k * 1.2, 4.9, 15), Color3.fromRGB(30, 30, 30), SM.Metal)
	end
	part(kitchen, "Carne", Vector3.new(1.6, 0.25, 0.9), L(-15.2, 5.05, 15), Color3.fromRGB(112, 62, 36))
	part(kitchen, "Carne", Vector3.new(1.4, 0.25, 0.9), L(-12.9, 5.05, 14.8), Color3.fromRGB(120, 66, 38))
	cyl(kitchen, "Comal", 0.2, 2.6, L(-9.5, 4, 15), Color3.fromRGB(35, 35, 38), SM.Metal)
	cyl(kitchen, "Tortilla", 0.08, 1.8, L(-9.5, 4.14, 15), Color3.fromRGB(236, 214, 150))
	cyl(kitchen, "Tortillero", 0.9, 1.7, L(-18.4, 4.35, 15), Color3.fromRGB(200, 60, 60), SM.Fabric)
	marker(grill, "CamPoint", CFrame.lookAt(L(-14, 9.6, 8.2).Position, L(-14, 4.6, 15).Position))
	marker(m, "GrillWork", L(-14, 0.5, 11.6) * FACE_KITCHEN)
	local bowls = {
		{ Color3.fromRGB(245, 245, 238), -7.3, 14.2 }, { Color3.fromRGB(58, 140, 58), -6, 14.2 },
		{ Color3.fromRGB(196, 40, 30), -4.7, 14.2 }, { Color3.fromRGB(120, 165, 60), -6.6, 15.6 },
		{ Color3.fromRGB(150, 205, 70), -5.3, 15.6 },
	}
	for _, b in ipairs(bowls) do
		cyl(kitchen, "Bowl", 0.5, 1.1, L(b[2], 4.15, b[3]), Color3.fromRGB(190, 110, 70), SM.Slate)
		cyl(kitchen, "Topping", 0.1, 0.9, L(b[2], 4.42, b[3]), b[1])
	end

	-- Aguas frescas counter
	local drinks = {
		{ "Horchata", Color3.fromRGB(245, 236, 214), 8.6 },
		{ "Jamaica", Color3.fromRGB(150, 22, 56), 11.4 },
		{ "Tamarindo", Color3.fromRGB(150, 96, 50), 14.2 },
	}
	for _, d in ipairs(drinks) do
		cyl(kitchen, d[1] .. "Jar", 2.6, 2, L(d[3], 5.2, 15), C.glass, SM.Glass, { Transparency = 0.6 })
		cyl(kitchen, d[1] .. "Liquid", 2, 1.8, L(d[3], 4.95, 15), d[2])
		cyl(kitchen, d[1] .. "Lid", 0.25, 1.6, L(d[3], 6.6, 15), C.talavera)
	end
	local drinkStation = part(kitchen, "Station", Vector3.new(8, 3, 2.6), L(11.4, 5.2, 15), Color3.new(1, 1, 1), SM.SmoothPlastic, HIDDEN)
	drinkStation:SetAttribute("StationType", "Drinks")
	marker(drinkStation, "CamPoint", CFrame.lookAt(L(11.4, 9.2, 8.6).Position, L(11.4, 5.2, 15).Position))
	marker(m, "DrinksWork", L(11.4, 0.5, 11.6) * FACE_KITCHEN)
	cyl(kitchen, "Cups", 1.4, 0.8, L(17.6, 4.6, 15), C.white)

	-- Tienda (shop) board
	local board = part(kitchen, "ShopBoard", Vector3.new(5, 3.6, 0.3), L(18.6, 7.8, 16.25), C.chalk, SM.Slate)
	part(kitchen, "BoardFrame", Vector3.new(5.5, 4.1, 0.2), L(18.6, 7.8, 16.42), C.wood, SM.Wood)
	sign(board, "🛒 TIENDA\nMejoras", Enum.NormalId.Front, Color3.fromRGB(250, 240, 200))

	-- Pergola over the patio
	local pergola = folder(m, "Pergola")
	for _, x in ipairs({ -23.5, 23.5 }) do
		for _, z in ipairs({ -5.5, 15.5 }) do
			part(pergola, "Post", Vector3.new(0.8, 10, 0.8), L(x, 5.4, z), C.darkwood, SM.Wood)
		end
		part(pergola, "Beam", Vector3.new(0.7, 0.7, 22), L(x, 10.6, 5), C.darkwood, SM.Wood)
	end
	for _, z in ipairs({ -5.5, 15.5 }) do
		part(pergola, "Beam", Vector3.new(48, 0.7, 0.7), L(0, 10.75, z), C.darkwood, SM.Wood)
	end

	-- Papel picado (upgrade)
	local pp = folder(m, "PapelPicado", "PapelPicado")
	for row, z in ipairs({ -1.5, 4.5, 10.5 }) do
		part(pp, "String", Vector3.new(47, 0.08, 0.08), L(0, 10.2, z), Color3.fromRGB(240, 240, 240), SM.SmoothPlastic, { CanCollide = false })
		for k = 1, 11 do
			part(pp, "Flag", Vector3.new(1.7, 2, 0.05), L(-21 + (k - 1) * 4.2, 9.15, z), FLAGS[(k + row) % #FLAGS + 1], SM.SmoothPlastic, { CanCollide = false })
		end
	end

	-- Dining tables (3 and 4 are upgrades) and customer spots
	local spots = Instance.new("Folder")
	spots.Name = "Spots"
	spots.Parent = m
	local tableX = { -15, -5, 5, 15 }
	for k, x in ipairs(tableX) do
		local key = (k == 3 and "ExtraTable1") or (k == 4 and "ExtraTable2") or nil
		local t = folder(m, "Table" .. k, key)
		cyl(t, "Leg", 2.6, 0.6, L(x, 1.8, -10), C.darkwood, SM.Wood)
		cyl(t, "Top", 0.3, 4.4, L(x, 3.2, -10), CLOTHS[k], SM.Fabric)
		cyl(t, "SalsaRoja", 0.8, 0.35, L(x + 0.8, 3.75, -9.6), Color3.fromRGB(200, 30, 30))
		cyl(t, "SalsaVerde", 0.8, 0.35, L(x + 1.2, 3.75, -10.2), Color3.fromRGB(70, 150, 50))
		cyl(t, "Servilletero", 0.5, 0.7, L(x - 0.9, 3.6, -10), C.white)
		local s = marker(spots, "Spot" .. k, L(x, 0.5, -13.6) * FACE_KITCHEN)
		s:SetAttribute("RequiresUnlock", key or "Stand")
	end

	-- Street taco stand (unlocked when you graduate from Abuela's lessons)
	local stand = folder(m, "Stand", "Stand")
	part(stand, "Body", Vector3.new(8, 3.2, 3), L(-20, 2, -23), wallC, SM.Wood)
	part(stand, "Top", Vector3.new(8.4, 0.3, 3.4), L(-20, 3.75, -23), C.white, SM.Marble)
	for _, p in ipairs({ { -23.8, -24.5 }, { -16.2, -24.5 }, { -23.8, -21.5 }, { -16.2, -21.5 } }) do
		part(stand, "Post", Vector3.new(0.3, 5, 0.3), L(p[1], 6.3, p[2]), C.darkwood, SM.Wood)
	end
	for k = 0, 5 do
		local w = 8.6 / 6
		part(stand, "Awning", Vector3.new(w, 0.2, 4.4), L(-24.3 + w * (k + 0.5), 8.9, -23) * CFrame.Angles(math.rad(-8), 0, 0),
			k % 2 == 0 and Color3.fromRGB(220, 40, 40) or C.white, SM.Fabric)
	end
	local standSign = part(stand, "StandSign", Vector3.new(6, 1.4, 0.2), L(-20, 9.9, -25.3), C.white, SM.Wood)
	sign(standSign, "🌮 TACOS", Enum.NormalId.Front, Color3.fromRGB(200, 40, 40))
	local standGrill = part(stand, "Station", Vector3.new(3, 0.6, 2), L(-20, 4.2, -22.6), C.metal, SM.DiamondPlate)
	standGrill:SetAttribute("StationType", "Grill")
	part(stand, "Coals", Vector3.new(2.6, 0.1, 1.6), L(-20, 4.55, -22.6), C.coal, SM.Neon)
	marker(standGrill, "CamPoint", CFrame.lookAt(L(-20, 8.5, -16.5).Position, L(-20, 4.2, -22.6).Position))
	for k, x in ipairs({ -22, -17.5 }) do
		local s = marker(spots, "Spot" .. (4 + k), L(x, 0.4, -28.2) * FACE_KITCHEN)
		s:SetAttribute("RequiresUnlock", "Stand")
	end

	-- Potted plants (upgrade)
	local plants = folder(m, "Macetas", "Macetas")
	for _, p in ipairs({ { -22.5, -3 }, { 22.5, -3 }, { -22.5, 11 }, { 22.5, 11 }, { -27, -16 }, { 27, -16 } }) do
		cyl(plants, "Pot", 1.6, 1.8, L(p[1], 1.2, p[2]), C.roof, SM.Slate)
		ball(plants, "Plant", 2.4, L(p[1], 2.7, p[2]), C.green, SM.Grass)
		ball(plants, "Flower", 0.7, L(p[1] + 0.5, 3.7, p[2] - 0.3), FLAGS[1])
		ball(plants, "Flower", 0.6, L(p[1] - 0.6, 3.5, p[2] + 0.2), FLAGS[3])
	end

	-- Cacti
	for _, p in ipairs({ { -27, -27 }, { 27, -25 }, { 27, -6 } }) do
		cyl(m, "Cactus", 5, 1.3, L(p[1], 2.9, p[2]), C.cactus, SM.Grass)
		ball(m, "CactusTop", 1.3, L(p[1], 5.4, p[2]), C.cactus, SM.Grass)
		part(m, "CactusArm", Vector3.new(1.6, 0.8, 0.8), L(p[1] + 1, 3, p[2]), C.cactus, SM.Grass)
		cyl(m, "CactusArmUp", 1.8, 0.8, L(p[1] + 1.5, 4, p[2]), C.cactus, SM.Grass)
	end

	-- You spawn inside the house; Abuela waits by the door
	marker(m, "PlotSpawn", L(0, 0.5, 26.5))
	marker(m, "AbuelaSpot", L(0, 0.5, 20.5) * FACE_KITCHEN)

	local customers = Instance.new("Folder")
	customers.Name = "Customers"
	customers.Parent = m

	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Station" then
			d:SetAttribute("PlotIndex", i)
		end
	end
	m.Parent = Plots
	return m
end

----------------------------------------------------------------------
-- City layout, inspired by Mexico City's Centro Histórico.
-- Blocks sit on a grid. The Zócalo fills the centre 3x3 blocks, the six
-- restaurants face it from the south and west, the cathedral closes the north
-- side and the Palacio the east. Around that: colourful colonial blocks, parks,
-- a market, the Ángel, a skyline, low sprawl and the volcanoes on the horizon.
----------------------------------------------------------------------
local PITCH = 120 -- one block plus one street
local HALF = 44 -- half-size of a block's building footprint
local WALK = 52 -- half-size of a block's sidewalk (streets are 16 studs wide)
local DETAIL = 3 -- detailed colonial blocks out to this ring
local SKYLINE = 4 -- towers on this ring
local SPRAWL = 7 -- simple low buildings out to this ring

local PLOT_SLOTS = { -- block i, block j, direction the restaurant gate faces
	{ 0, 2, Vector3.new(0, 0, -1) },
	{ -1, 2, Vector3.new(0, 0, -1) },
	{ 1, 2, Vector3.new(0, 0, -1) },
	{ -2, 0, Vector3.new(1, 0, 0) },
	{ -2, -1, Vector3.new(1, 0, 0) },
	{ -2, 1, Vector3.new(1, 0, 0) },
}

local function blockCenter(i, j)
	return Vector3.new(i * PITCH, 0, j * PITCH)
end

-- The restaurant sits at the street edge of its block, gate toward the Zócalo.
local function plotBase(slot)
	local c = blockCenter(slot[1], slot[2]) + slot[3] * (HALF - 32) + Vector3.new(0, 0.3, 0)
	return CFrame.lookAt(c, c + slot[3])
end

local function buildCity()
	local City = Instance.new("Model")
	City.Name = "City"
	-- Streaming is on, so without this a client only loads the city near the
	-- player and the rest of the map looks empty. Persistent: the whole city,
	-- outskirts and mountains are sent once at join and never unloaded.
	City.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	City.Parent = workspace
	local rng = Random.new(1325) -- fixed seed: the same city on every rebuild

	local FACADES = {
		Color3.fromRGB(190, 82, 62), Color3.fromRGB(232, 172, 84), Color3.fromRGB(228, 120, 150),
		Color3.fromRGB(62, 150, 150), Color3.fromRGB(240, 226, 200), Color3.fromRGB(204, 140, 92),
		Color3.fromRGB(112, 150, 200), Color3.fromRGB(245, 204, 96), Color3.fromRGB(150, 188, 120),
		Color3.fromRGB(176, 72, 84), Color3.fromRGB(250, 160, 110),
	}
	local AWNINGS = {
		Color3.fromRGB(228, 0, 124), Color3.fromRGB(40, 140, 70), Color3.fromRGB(214, 69, 65),
		Color3.fromRGB(38, 78, 168), Color3.fromRGB(245, 190, 50),
	}
	local SHOPS = {
		"Farmacia", "Tortillería", "Panadería", "Papelería", "Abarrotes", "Lavandería", "Zapatería",
		"Ferretería", "Cafetería", "Dulcería", "Mercería", "Jugos y Licuados", "Paletería", "Peluquería",
	}
	local ROSA = Color3.fromRGB(228, 0, 124) -- rosa mexicano: street-stall tarps and taxis
	local CONCRETE = Color3.fromRGB(196, 190, 180)
	local STONE = Color3.fromRGB(184, 172, 156)
	local TEZONTLE = Color3.fromRGB(150, 62, 48)
	local GOLD = Color3.fromRGB(232, 184, 64)
	local DARK = Color3.fromRGB(45, 52, 64)

	local function pickOne(t)
		return t[rng:NextInteger(1, #t)]
	end
	local function group(parent, name)
		local m = Instance.new("Model")
		m.Name = name
		m.Parent = parent
		return m
	end

	-- A colonial building. cf is ground level at the centre; its LookVector faces the street.
	local function building(parent, cf, w, d, floors, color, opts)
		opts = opts or {}
		local m = group(parent, opts.Name or "Edificio")
		local h = 10 + 8 * (floors - 1)
		local front = -d / 2 - 0.15
		part(m, "Body", Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), color, SM.Plaster)
		part(m, "Cornice", Vector3.new(w + 0.8, 1, d + 0.8), cf * CFrame.new(0, h + 0.5, 0), C.white, SM.Plaster)
		part(m, "Plinth", Vector3.new(w + 0.3, 1.2, d + 0.3), cf * CFrame.new(0, 0.6, 0), color:Lerp(Color3.new(0, 0, 0), 0.35), SM.Plaster)
		local cols = math.max(1, math.floor(w / 8))
		local spacing = w / cols
		for f = 2, floors do
			local y = 10 + 8 * (f - 2) + 4
			for k = 1, cols do
				local x = -w / 2 + spacing * (k - 0.5)
				part(m, "Window", Vector3.new(2.8, 4.4, 0.3), cf * CFrame.new(x, y, front), DARK, SM.Glass)
				if opts.balconies then
					part(m, "Balcony", Vector3.new(3.8, 0.9, 1.2), cf * CFrame.new(x, y - 2.4, front - 0.5), Color3.fromRGB(30, 30, 30), SM.Metal)
				end
			end
		end
		if opts.shop then
			part(m, "Shopfront", Vector3.new(w * 0.7, 6.5, 0.3), cf * CFrame.new(0, 3.75, front), Color3.fromRGB(70, 60, 55), SM.Glass)
			part(m, "Awning", Vector3.new(w * 0.75, 0.3, 3.2), cf * CFrame.new(0, 7.4, front - 1.5) * CFrame.Angles(math.rad(-12), 0, 0),
				opts.awning or pickOne(AWNINGS), SM.Fabric, { CanCollide = false })
			local s = part(m, "ShopSign", Vector3.new(math.max(6, w * 0.6), 1.6, 0.2), cf * CFrame.new(0, 9, front - 0.1), C.white, SM.SmoothPlastic)
			sign(s, opts.shop, Enum.NormalId.Front, Color3.fromRGB(60, 40, 30))
		else
			part(m, "Door", Vector3.new(4, 7, 0.3), cf * CFrame.new(0, 4.1, front), C.darkwood, SM.Wood)
		end
		if opts.tinaco then -- black rooftop water tank, a Mexico City classic
			cyl(m, "Tinaco", 3, 3.2, cf * CFrame.new(w / 2 - 2.5, h + 2.5, d / 2 - 3), Color3.fromRGB(25, 25, 28))
		end
		return m
	end

	local function jacaranda(parent, pos, s)
		s = s or 1
		cyl(parent, "Trunk", 7 * s, 0.9 * s, CFrame.new(pos + Vector3.new(0, 3.5 * s, 0)), Color3.fromRGB(95, 70, 50), SM.Wood)
		ball(parent, "Canopy", 8 * s, CFrame.new(pos + Vector3.new(0, 8.5 * s, 0)), C.jacaranda, SM.Grass).CanCollide = false
		ball(parent, "Canopy", 5.5 * s, CFrame.new(pos + Vector3.new(2 * s, 8 * s, 1.2 * s)), Color3.fromRGB(175, 135, 225), SM.Grass).CanCollide = false
	end

	local function lamp(parent, pos)
		cyl(parent, "LampPost", 9, 0.5, CFrame.new(pos + Vector3.new(0, 4.5, 0)), Color3.fromRGB(35, 35, 35), SM.Metal)
		local bulb = ball(parent, "Lamp", 1.3, CFrame.new(pos + Vector3.new(0, 9.4, 0)), Color3.fromRGB(255, 220, 150), SM.Neon)
		local light = Instance.new("PointLight")
		light.Range = 20
		light.Brightness = 1.2
		light.Color = Color3.fromRGB(255, 210, 150)
		light.Parent = bulb
	end

	local function puesto(parent, cf, tarp)
		local m = group(parent, "Puesto")
		part(m, "Table", Vector3.new(6, 3, 3), cf * CFrame.new(0, 1.5, 0), Color3.fromRGB(200, 190, 170), SM.Wood)
		for _, o in ipairs({ { -3, -1.8 }, { 3, -1.8 }, { -3, 1.8 }, { 3, 1.8 } }) do
			part(m, "Pole", Vector3.new(0.2, 7, 0.2), cf * CFrame.new(o[1], 3.5, o[2]), Color3.fromRGB(80, 80, 80), SM.Metal)
		end
		part(m, "Tarp", Vector3.new(7, 0.2, 4.6), cf * CFrame.new(0, 7.1, 0), tarp or ROSA, SM.Fabric)
		part(m, "Goods", Vector3.new(5, 0.6, 2), cf * CFrame.new(0, 3.3, 0), pickOne(FLAGS), SM.SmoothPlastic)
	end

	-- Classic VW Beetle; taxis are pink and white like CDMX cabs.
	local function vocho(parent, cf, taxi)
		local m = group(parent, taxi and "Taxi" or "Vocho")
		local body = taxi and ROSA or pickOne(FACADES)
		local top = taxi and Color3.fromRGB(245, 245, 245) or body
		part(m, "Body", Vector3.new(4.4, 2.2, 8.4), cf * CFrame.new(0, 2, 0), body)
		part(m, "Cabin", Vector3.new(3.8, 1.9, 4.4), cf * CFrame.new(0, 4.05, 0.5), top)
		part(m, "Glass", Vector3.new(3.9, 1.3, 4.5), cf * CFrame.new(0, 4, 0.5), Color3.fromRGB(40, 50, 60), SM.Glass)
		for _, w in ipairs({ { -2.1, -2.7 }, { 2.1, -2.7 }, { -2.1, 2.7 }, { 2.1, 2.7 } }) do
			part(m, "Wheel", Vector3.new(0.9, 2, 2), cf * CFrame.new(w[1], 1, w[2]), Color3.fromRGB(25, 25, 25), SM.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
		end
	end

	local function streetSign(parent, pos, text)
		cyl(parent, "SignPost", 9, 0.4, CFrame.new(pos + Vector3.new(0, 4.5, 0)), Color3.fromRGB(40, 40, 40), SM.Metal)
		local s = part(parent, "StreetSign", Vector3.new(9, 1.6, 0.2), CFrame.new(pos + Vector3.new(0, 8.4, 0)) * CFrame.Angles(0, math.rad(45), 0), C.white, SM.SmoothPlastic)
		sign(s, text, Enum.NormalId.Front, Color3.fromRGB(20, 20, 20))
		sign(s, text, Enum.NormalId.Back, Color3.fromRGB(20, 20, 20))
	end

	local function cornerTrees(parent, c)
		for _, o in ipairs({ { -48, -48 }, { 48, -48 }, { -48, 48 }, { 48, 48 } }) do
			jacaranda(parent, c + Vector3.new(o[1], 0.5, o[2]))
		end
	end

	------------------------------------------------------------------
	-- Block types
	------------------------------------------------------------------
	local function fillerBlock(parent, c)
		local blk = group(parent, "Manzana")
		local X, Z = Vector3.xAxis, Vector3.zAxis
		local function row(face, along, from, to)
			local x = from
			while to - x > 8 do
				local w = math.min(rng:NextInteger(16, 28), to - x)
				if to - x - w < 10 then
					w = to - x
				end
				local pos = c + along * (x + w / 2) + face * (HALF - 11) + Vector3.new(0, 0.5, 0)
				building(blk, CFrame.lookAt(pos, pos + face), w, 22, rng:NextInteger(2, 4), pickOne(FACADES), {
					shop = rng:NextNumber() < 0.6 and pickOne(SHOPS) or nil,
					balconies = rng:NextNumber() < 0.4,
					tinaco = rng:NextNumber() < 0.7,
				})
				x += w
			end
		end
		row(-Z, X, -HALF, HALF)
		row(Z, X, -HALF, HALF)
		row(-X, Z, -HALF + 22, HALF - 22)
		row(X, Z, -HALF + 22, HALF - 22)
		cornerTrees(blk, c)
		lamp(blk, c + Vector3.new(48, 0.5, 0))
		lamp(blk, c + Vector3.new(-48, 0.5, 0))
	end

	-- Neighbours around a restaurant plot: one on each side and one behind.
	local function restaurantBlock(parent, c, dir)
		local blk = group(parent, "Manzana")
		local right = dir:Cross(Vector3.yAxis)
		for _, s in ipairs({ -1, 1 }) do
			local pos = c + right * (s * 38) + Vector3.new(0, 0.5, 0)
			building(blk, CFrame.lookAt(pos, pos + dir), 12, 88, rng:NextInteger(2, 4), pickOne(FACADES), { shop = pickOne(SHOPS), tinaco = true })
		end
		local back = c - dir * 33 + Vector3.new(0, 0.5, 0)
		building(blk, CFrame.lookAt(back, back - dir), 64, 22, rng:NextInteger(2, 3), pickOne(FACADES), { shop = pickOne(SHOPS), balconies = true, tinaco = true })
		cornerTrees(blk, c)
	end

	local function skylineBlock(parent, c)
		local blk = group(parent, "Torres")
		for _, o in ipairs({ { -22, -22 }, { 22, -22 }, { -22, 22 }, { 22, 22 } }) do
			local glass = rng:NextNumber() < 0.4
			local h = glass and rng:NextInteger(50, 110) or rng:NextInteger(24, 56)
			local pos = c + Vector3.new(o[1], 0.5 + h / 2, o[2])
			part(blk, glass and "Torre" or "Edificio", Vector3.new(38, h, 38), CFrame.new(pos),
				glass and Color3.fromRGB(120, 150, 175) or pickOne(FACADES), glass and SM.Glass or SM.Concrete)
			if not glass then
				cyl(blk, "Tinaco", 3, 3.2, CFrame.new(pos + Vector3.new(12, h / 2 + 1.5, 12)), Color3.fromRGB(25, 25, 28))
			end
		end
	end

	local function sprawlBlock(parent, c)
		for k = 1, 3 do
			-- a different small fraction per house, so overlapping houses never share a
			-- wall or roof plane (z-fighting)
			local w, d, h = rng:NextInteger(26, 44) + k * 0.03, rng:NextInteger(26, 44) + k * 0.03, rng:NextInteger(10, 26) + k * 0.07
			local pos = c + Vector3.new(rng:NextInteger(-HALF + 22, HALF - 22) + k * 0.13, 0.2 + h / 2, rng:NextInteger(-HALF + 22, HALF - 22) + k * 0.17)
			part(parent, "Casa", Vector3.new(w, h, d), CFrame.new(pos), pickOne(FACADES), SM.Plaster)
		end
	end

	local function park(parent, c, name)
		local m = group(parent, name)
		part(m, "Lawn", Vector3.new(HALF * 2, 0.3, HALF * 2), CFrame.new(c + Vector3.new(0, 0.65, 0)), Color3.fromRGB(96, 150, 72), SM.Grass)
		-- paths stop just short of the lawn edge and differ in height (no shared faces)
		part(m, "Path", Vector3.new(8, 0.32, HALF * 2 - 0.1), CFrame.new(c + Vector3.new(0, 0.66, 0)), Color3.fromRGB(214, 196, 160), SM.Sand)
		part(m, "Path", Vector3.new(HALF * 2 - 0.1, 0.36, 8), CFrame.new(c + Vector3.new(0, 0.66, 0)), Color3.fromRGB(214, 196, 160), SM.Sand)
		for _, o in ipairs({ { 16, 30 }, { -16, 30 }, { 16, -30 }, { -16, -30 }, { 30, 16 }, { -30, 16 }, { 30, -16 }, { -30, -16 }, { 30, 30 }, { -30, 30 }, { 30, -30 }, { -30, -30 } }) do
			jacaranda(m, c + Vector3.new(o[1], 0.8, o[2]), 1.2)
		end
		if name == "Alameda" then
			cyl(m, "FountainBase", 1.4, 18, CFrame.new(c + Vector3.new(0, 1.4, 0)), STONE, SM.Limestone)
			cyl(m, "FountainWater", 0.3, 16, CFrame.new(c + Vector3.new(0, 2.1, 0)), C.water, SM.Glass, { Transparency = 0.3 })
			cyl(m, "FountainPillar", 4, 2, CFrame.new(c + Vector3.new(0, 3.5, 0)), STONE, SM.Limestone)
		else
			cyl(m, "KioskBase", 1.6, 18, CFrame.new(c + Vector3.new(0, 1.6, 0)), C.white, SM.Marble)
			for k = 0, 7 do
				local a = math.rad(k * 45)
				part(m, "KioskPost", Vector3.new(0.5, 8, 0.5), CFrame.new(c + Vector3.new(math.sin(a) * 7.5, 6.4, math.cos(a) * 7.5)), C.white, SM.Marble)
			end
			cyl(m, "KioskRoof", 1, 19, CFrame.new(c + Vector3.new(0, 10.9, 0)), Color3.fromRGB(62, 150, 150), SM.Metal)
			ball(m, "KioskDome", 6, CFrame.new(c + Vector3.new(0, 11.6, 0)), Color3.fromRGB(62, 150, 150), SM.Metal)
		end
		local s = part(m, "ParkSign", Vector3.new(14, 2.4, 0.4), CFrame.new(c + Vector3.new(0, 2.2, HALF + 2)), C.white, SM.Wood)
		sign(s, name == "Alameda" and "Alameda Central" or "Parque México", Enum.NormalId.Back, Color3.fromRGB(40, 100, 50))
	end

	local function zocalo(parent)
		local z = group(parent, "Zocalo")
		local half = PITCH + WALK
		part(z, "Plaza", Vector3.new(half * 2, 0.5, half * 2), CFrame.new(0, 0.25, 0), Color3.fromRGB(206, 196, 182), SM.Concrete)
		-- the giant flag in the middle of the square
		cyl(z, "FlagBase", 3, 14, CFrame.new(0, 2, 0), STONE, SM.Limestone)
		cyl(z, "Flagpole", 62, 1.2, CFrame.new(0, 34.5, 0), Color3.fromRGB(220, 220, 225), SM.Metal)
		local stripes = { Color3.fromRGB(0, 104, 71), Color3.fromRGB(245, 245, 245), Color3.fromRGB(206, 17, 38) }
		for k, col in ipairs(stripes) do
			part(z, "Flag", Vector3.new(7, 13, 0.25), CFrame.new(4.1 + (k - 1) * 7, 58, 0), col, SM.Fabric, { CanCollide = false })
		end
		part(z, "FlagEmblem", Vector3.new(0.4, 4, 4), CFrame.new(11.1, 58, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(150, 110, 50), SM.SmoothPlastic,
			{ Shape = Enum.PartType.Cylinder, CanCollide = false })
		local titleAnchor = marker(z, "TitleAnchor", CFrame.new(0, 72, 0))
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(40, 0, 10, 0)
		bb.MaxDistance = 600
		bb.LightInfluence = 0
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.7)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.Text = "¡Abuela's Kitchen!"
		title.TextColor3 = Color3.fromRGB(255, 214, 80)
		title.TextStrokeColor3 = Color3.fromRGB(110, 40, 30)
		title.TextStrokeTransparency = 0
		title.Parent = bb
		local subtitle = title:Clone()
		subtitle.Text = "Zócalo · Ciudad de México"
		subtitle.TextColor3 = Color3.new(1, 1, 1)
		subtitle.Position = UDim2.fromScale(0.1, 0.7)
		subtitle.Size = UDim2.fromScale(0.8, 0.3)
		subtitle.Parent = bb
		bb.Parent = titleAnchor
		for t = -4, 4 do
			local e = half - 4
			lamp(z, Vector3.new(t * 38, 0.5, e))
			lamp(z, Vector3.new(t * 38, 0.5, -e))
			lamp(z, Vector3.new(e, 0.5, t * 38))
			lamp(z, Vector3.new(-e, 0.5, t * 38))
		end
		-- a row of pink-tarp street stalls along the restaurant side
		for x = -120, 120, 30 do
			puesto(z, CFrame.new(x, 0.5, half - 20))
		end
		-- Metro entrance
		local metro = Vector3.new(-half + 20, 0.5, half - 30)
		part(z, "MetroRail", Vector3.new(10, 3, 0.4), CFrame.new(metro + Vector3.new(0, 1.5, -4)), Color3.fromRGB(240, 130, 30), SM.Metal)
		part(z, "MetroRail", Vector3.new(0.4, 3, 8), CFrame.new(metro + Vector3.new(-5, 1.5, 0)), Color3.fromRGB(240, 130, 30), SM.Metal)
		part(z, "MetroRail", Vector3.new(0.4, 3, 8), CFrame.new(metro + Vector3.new(5, 1.5, 0)), Color3.fromRGB(240, 130, 30), SM.Metal)
		part(z, "MetroStairs", Vector3.new(9.6, 0.3, 8), CFrame.new(metro + Vector3.new(0, 0.1, 0)), Color3.fromRGB(60, 60, 60), SM.Concrete)
		cyl(z, "MetroPole", 10, 0.5, CFrame.new(metro + Vector3.new(6.5, 5, -4)), Color3.fromRGB(40, 40, 40), SM.Metal)
		local ms = part(z, "MetroSign", Vector3.new(5, 5, 0.4), CFrame.new(metro + Vector3.new(6.5, 11, -4)), Color3.fromRGB(240, 130, 30), SM.SmoothPlastic)
		sign(ms, "M\nZócalo", Enum.NormalId.Front, Color3.new(1, 1, 1))
		sign(ms, "M\nZócalo", Enum.NormalId.Back, Color3.new(1, 1, 1))
		streetSign(z, Vector3.new(-half + 2, 0.5, -half + 2), "Av. 5 de Mayo")
		streetSign(z, Vector3.new(half - 2, 0.5, -half + 2), "Moneda")
		streetSign(z, Vector3.new(-half + 2, 0.5, half - 2), "Francisco I. Madero")
		streetSign(z, Vector3.new(half - 2, 0.5, half - 2), "Av. 20 de Noviembre")
	end

	-- Cathedral on the north side of the Zócalo, facing it.
	local function catedral(parent, c)
		local m = group(parent, "Catedral")
		local cf = CFrame.lookAt(c + Vector3.new(0, 0.5, 0), c + Vector3.new(0, 0.5, 1))
		local light = Color3.fromRGB(204, 194, 178)
		part(m, "Nave", Vector3.new(56, 30, 80), cf * CFrame.new(0, 15, 4), STONE, SM.Limestone)
		part(m, "Facade", Vector3.new(60, 40, 4), cf * CFrame.new(0, 20, -38), light, SM.Limestone)
		part(m, "Relief", Vector3.new(16, 12, 0.5), cf * CFrame.new(0, 27, -40.2), Color3.fromRGB(220, 210, 192), SM.Limestone)
		part(m, "Portal", Vector3.new(8, 14, 0.4), cf * CFrame.new(0, 7, -40.3), C.darkwood, SM.Wood)
		for _, x in ipairs({ -12, 12 }) do
			part(m, "Portal", Vector3.new(5, 10, 0.4), cf * CFrame.new(x, 5, -40.3), C.darkwood, SM.Wood)
		end
		for _, x in ipairs({ -24, 24 }) do
			part(m, "Tower", Vector3.new(14, 50, 14), cf * CFrame.new(x, 25, -34), light, SM.Limestone)
			part(m, "Belfry", Vector3.new(11, 12, 11), cf * CFrame.new(x, 56, -34), light, SM.Limestone)
			for _, dx in ipairs({ -2.5, 2.5 }) do
				part(m, "BelfryOpening", Vector3.new(2.6, 7, 0.3), cf * CFrame.new(x + dx, 56, -39.6), Color3.fromRGB(40, 36, 34), SM.SmoothPlastic)
			end
			ball(m, "BellTop", 10, cf * CFrame.new(x, 63, -34), STONE, SM.Limestone)
			cyl(m, "Lantern", 3, 2.6, cf * CFrame.new(x, 68.5, -34), light, SM.Limestone)
			part(m, "Cross", Vector3.new(0.5, 4, 0.5), cf * CFrame.new(x, 72, -34), GOLD, SM.Foil)
			part(m, "Cross", Vector3.new(2.4, 0.5, 0.6), cf * CFrame.new(x, 72.6, -34), GOLD, SM.Foil)
		end
		cyl(m, "Drum", 8, 18, cf * CFrame.new(0, 34, 20), light, SM.Limestone)
		ball(m, "Dome", 18, cf * CFrame.new(0, 38, 20), Color3.fromRGB(200, 170, 120), SM.Slate)
		cyl(m, "DomeLantern", 4, 4, cf * CFrame.new(0, 48.5, 20), light, SM.Limestone)
		part(m, "Cross", Vector3.new(0.5, 4, 0.5), cf * CFrame.new(0, 52.5, 20), GOLD, SM.Foil)
		part(m, "Cross", Vector3.new(2.4, 0.5, 0.6), cf * CFrame.new(0, 53.1, 20), GOLD, SM.Foil)
		for _, x in ipairs({ -22, 22 }) do -- atrium railings, with a gap for the doors
			part(m, "AtriumFence", Vector3.new(28, 3, 0.8), cf * CFrame.new(x, 1.5, -49), Color3.fromRGB(40, 40, 40), SM.Metal)
		end
	end

	-- Palacio Nacional: a long red tezontle palace along the east side.
	local function palacio(parent)
		local m = group(parent, "PalacioNacional")
		local c = Vector3.new(2 * PITCH, 0, 0)
		part(m, "Sidewalk", Vector3.new(WALK * 2, 0.5, (PITCH + WALK) * 2), CFrame.new(c + Vector3.new(0, 0.25, 0)), CONCRETE, SM.Concrete)
		local base = c + Vector3.new(-22, 0.5, 0)
		local cf = CFrame.lookAt(base, base - Vector3.xAxis)
		local len, h = 328, 26
		part(m, "Body", Vector3.new(len, h, 40), cf * CFrame.new(0, h / 2, 0), TEZONTLE, SM.Slate)
		part(m, "Cornice", Vector3.new(len + 1, 1.2, 41), cf * CFrame.new(0, h + 0.6, 0), Color3.fromRGB(215, 200, 175), SM.Limestone)
		part(m, "Plinth", Vector3.new(len + 0.4, 1.4, 40.4), cf * CFrame.new(0, 0.7, 0), Color3.fromRGB(215, 200, 175), SM.Limestone)
		for k = 0, 31 do
			local x = -len / 2 + 5 + k * 10
			for _, y in ipairs({ 14, 22 }) do
				part(m, "WindowFrame", Vector3.new(4, 6, 0.2), cf * CFrame.new(x, y, -20.1), Color3.fromRGB(215, 200, 175), SM.Limestone)
				part(m, "Window", Vector3.new(2.8, 4.6, 0.2), cf * CFrame.new(x, y, -20.25), DARK, SM.Glass)
			end
			if k % 3 == 1 and math.abs(x) > 12 then
				part(m, "Door", Vector3.new(4, 7, 0.3), cf * CFrame.new(x, 4.1, -20.2), C.darkwood, SM.Wood)
			end
		end
		part(m, "MainPortal", Vector3.new(9, 11, 0.4), cf * CFrame.new(0, 6, -20.3), C.darkwood, SM.Wood)
		part(m, "Balcony", Vector3.new(12, 0.6, 2.4), cf * CFrame.new(0, 11.95, -21.2), Color3.fromRGB(30, 30, 30), SM.Metal) -- not level with a window edge
		part(m, "BellTower", Vector3.new(7, 9, 7), cf * CFrame.new(0, h + 5.5, -14), Color3.fromRGB(215, 200, 175), SM.Limestone)
		ball(m, "Bell", 3, cf * CFrame.new(0, h + 6, -17.6), GOLD, SM.Foil)
		cyl(m, "Flagpole", 14, 0.5, cf * CFrame.new(0, h + 17, -14), Color3.fromRGB(220, 220, 225), SM.Metal)
		local stripes = { Color3.fromRGB(0, 104, 71), Color3.fromRGB(245, 245, 245), Color3.fromRGB(206, 17, 38) }
		for k, col in ipairs(stripes) do
			part(m, "Flag", Vector3.new(0.2, 4, 2), cf * CFrame.new(0, h + 21.5, -14 + 1.3 + (k - 1) * 2), col, SM.Fabric, { CanCollide = false })
		end
	end

	-- El Ángel de la Independencia on its glorieta.
	local function angel(parent, c)
		local m = group(parent, "AngelDeLaIndependencia")
		cyl(m, "Glorieta", 0.6, 84, CFrame.new(c + Vector3.new(0, 0.8, 0)), STONE, SM.Limestone)
		cyl(m, "Flowers", 0.4, 60, CFrame.new(c + Vector3.new(0, 1.2, 0)), Color3.fromRGB(250, 140, 20), SM.Grass)
		cyl(m, "Steps", 2, 28, CFrame.new(c + Vector3.new(0, 2.1, 0)), Color3.fromRGB(215, 208, 192), SM.Limestone)
		part(m, "Pedestal", Vector3.new(12, 10, 12), CFrame.new(c + Vector3.new(0, 8.1, 0)), Color3.fromRGB(205, 198, 182), SM.Limestone)
		cyl(m, "Column", 52, 4.4, CFrame.new(c + Vector3.new(0, 39.1, 0)), Color3.fromRGB(225, 220, 205), SM.Marble)
		part(m, "Capital", Vector3.new(6.5, 2, 6.5), CFrame.new(c + Vector3.new(0, 66.1, 0)), GOLD, SM.Foil)
		ball(m, "AngelBody", 2.6, CFrame.new(c + Vector3.new(0, 69, 0)), GOLD, SM.Foil)
		ball(m, "AngelHead", 1.2, CFrame.new(c + Vector3.new(0, 70.8, 0)), GOLD, SM.Foil)
		for _, s in ipairs({ -1, 1 }) do
			part(m, "Wing", Vector3.new(0.3, 3.2, 2.4), CFrame.new(c + Vector3.new(s * 1.5, 69.8, 0.7)) * CFrame.Angles(0, 0, math.rad(-s * 25)), GOLD, SM.Foil)
		end
		part(m, "Arm", Vector3.new(0.4, 2.6, 0.4), CFrame.new(c + Vector3.new(0.7, 71.6, 0)) * CFrame.Angles(0, 0, math.rad(-15)), GOLD, SM.Foil)
		cyl(m, "Wreath", 0.3, 1.6, CFrame.new(c + Vector3.new(1.1, 73.1, 0)), GOLD, SM.Foil)
	end

	local function mercado(parent, c)
		local m = group(parent, "Mercado")
		local cf = CFrame.lookAt(c + Vector3.new(0, 0.5, 0), c + Vector3.new(0, 0.5, -1))
		part(m, "Hall", Vector3.new(80, 14, 70), cf * CFrame.new(0, 7, 4), Color3.fromRGB(245, 214, 120), SM.Concrete)
		part(m, "Roof", Vector3.new(82, 1.2, 72), cf * CFrame.new(0, 14.6, 4), Color3.fromRGB(62, 150, 150), SM.Metal)
		part(m, "Entrance", Vector3.new(16, 10, 0.4), cf * CFrame.new(0, 5, -31.2), Color3.fromRGB(60, 50, 45), SM.SmoothPlastic)
		local s = part(m, "MercadoSign", Vector3.new(30, 4, 0.4), cf * CFrame.new(0, 12, -31.4), C.white, SM.SmoothPlastic)
		sign(s, "MERCADO MUNICIPAL", Enum.NormalId.Front, Color3.fromRGB(200, 40, 40))
		for x = -36, 36, 12 do
			puesto(m, cf * CFrame.new(x, 0, -42), pickOne({ ROSA, ROSA, Color3.fromRGB(38, 78, 168), Color3.fromRGB(245, 190, 50) }))
		end
	end

	local function volcano(parent, name, pos, radius, height, snow)
		local layers = 18 -- more, thinner layers: smoother slopes
		for k = 0, layers - 1 do
			local t = k / layers
			local r = radius * (1 - t * 0.92)
			local snowy = t >= 1 - snow
			local col = snowy and Color3.fromRGB(240, 244, 250) or Color3.fromRGB(110, 100, 96):Lerp(Color3.fromRGB(86, 110, 80), 1 - t)
			cyl(parent, name, height / layers + 2, r * 2, CFrame.new(pos + Vector3.new(0, height * t + height / layers / 2, 0)), col, snowy and SM.Snow or SM.Rock)
		end
	end

	------------------------------------------------------------------
	-- Build it
	------------------------------------------------------------------
	local function blockKind(i, j)
		local r = math.max(math.abs(i), math.abs(j))
		if r <= 1 then
			return "Zocalo"
		end
		for _, s in ipairs(PLOT_SLOTS) do
			if s[1] == i and s[2] == j then
				return "Plot", s
			end
		end
		if i == 0 and j == -2 then
			return "Catedral"
		elseif i == 2 and math.abs(j) <= 1 then
			return "Palacio"
		elseif i == 3 and j == -3 then
			return "Angel"
		elseif i == 3 and j == 3 then
			return "Mercado"
		elseif i == -3 and j == -3 then
			return "Alameda"
		elseif i == -3 and j == 3 then
			return "Parque"
		elseif r <= DETAIL then
			return "Filler"
		elseif r == SKYLINE then
			return "Skyline"
		end
		return "Sprawl"
	end

	local streets = group(City, "Streets")
	local span = (2 * SPRAWL + 1) * PITCH
	part(streets, "Asphalt", Vector3.new(span, 0.2, span), CFrame.new(0, 0.1, 0), Color3.fromRGB(62, 62, 66), SM.Asphalt)
	for k = -SPRAWL, SPRAWL - 1 do
		local s = (k + 0.5) * PITCH
		part(streets, "LaneLine", Vector3.new(0.4, 0.05, span), CFrame.new(s, 0.225, 0), Color3.fromRGB(240, 200, 60), SM.SmoothPlastic, { CanCollide = false })
		part(streets, "LaneLine", Vector3.new(span, 0.05, 0.4), CFrame.new(0, 0.225, s), Color3.fromRGB(240, 200, 60), SM.SmoothPlastic, { CanCollide = false })
	end

	local blocks = group(City, "Blocks")
	local sprawl = group(City, "Sprawl")
	for i = -SPRAWL, SPRAWL do
		for j = -SPRAWL, SPRAWL do
			local kind, slot = blockKind(i, j)
			local c = blockCenter(i, j)
			if kind ~= "Zocalo" and kind ~= "Sprawl" and kind ~= "Palacio" then
				part(blocks, "Sidewalk", Vector3.new(WALK * 2, 0.5, WALK * 2), CFrame.new(c + Vector3.new(0, 0.25, 0)), CONCRETE, SM.Concrete)
			end
			if kind == "Zocalo" and i == 0 and j == 0 then
				zocalo(City)
			elseif kind == "Palacio" and j == 0 then
				palacio(City)
			elseif kind == "Plot" then
				restaurantBlock(blocks, c, slot[3])
			elseif kind == "Catedral" then
				catedral(City, c)
			elseif kind == "Angel" then
				angel(City, c)
			elseif kind == "Mercado" then
				mercado(City, c)
			elseif kind == "Alameda" or kind == "Parque" then
				park(City, c, kind)
			elseif kind == "Filler" then
				fillerBlock(blocks, c)
			elseif kind == "Skyline" then
				skylineBlock(blocks, c)
			elseif kind == "Sprawl" then
				sprawlBlock(sprawl, c)
			end
		end
		task.wait()
	end

	-- Parked vochos and pink-and-white taxis
	local cars = group(City, "Cars")
	local placed = 0
	while placed < 36 do
		local alongX = rng:NextNumber() < 0.5
		local s = (rng:NextInteger(-DETAIL - 1, DETAIL) + 0.5) * PITCH
		local a = rng:NextInteger(-DETAIL, DETAIL) * PITCH + rng:NextInteger(-28, 28)
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local pos = alongX and Vector3.new(a, 0.2, s + side * 5) or Vector3.new(s + side * 5, 0.2, a)
		if math.max(math.abs(pos.X), math.abs(pos.Z)) > PITCH + WALK + 2 then
			local dir = alongX and Vector3.new(side, 0, 0) or Vector3.new(0, 0, -side)
			vocho(cars, CFrame.lookAt(pos, pos + dir), rng:NextNumber() < 0.55)
			placed += 1
		end
	end

	-- The Valley of Mexico is ringed by mountains; the volcanoes rise to the southeast.
	-- Kept within ~1000-1250 studs of the centre so they stay inside the client's
	-- draw distance even on low graphics settings.
	local MOUNTAINS = {
		{ "Popocatepetl", Vector3.new(1230, -60, 1560), 760, 520, 0.3 },
		{ "Iztaccihuatl", Vector3.new(330, -61.3, 1890), 820, 380, 0.25 },
		{ "Ajusco", Vector3.new(-1230, -60, 1400), 650, 260, 0 },
		{ "SierraDeGuadalupe", Vector3.new(0, -60, -1780), 700, 180, 0 },
		{ "SierraOeste", Vector3.new(-1600, -60, -420), 600, 220, 0 },
		{ "SierraEste", Vector3.new(1600, -60, -340), 600, 200, 0 },
	}
	local scenery = group(City, "Mountains")
	for _, mt in ipairs(MOUNTAINS) do
		volcano(scenery, mt[1], mt[2], mt[3], mt[4], mt[5])
	end

	------------------------------------------------------------------
	-- Outskirts: the land between the city and the mountains, so the map
	-- never just stops. Ground all the way out, the Periférico ring road,
	-- then colonias (dense, colourful one- and two-storey houses with water
	-- tanks on the roofs) and scattered trees up to the foot of the mountains.
	------------------------------------------------------------------
	local GROUND = Color3.fromRGB(140, 132, 96)
	local land = group(City, "Land")
	-- 8 tiles of 2048 around the 2048 baseplate: ground out to ±3072, past every
	-- mountain. Tops at y = 0 like the baseplate; tiles only touch edge to edge.
	for ti = -1, 1 do
		for tj = -1, 1 do
			if ti ~= 0 or tj ~= 0 then
				part(land, "Ground", Vector3.new(2048, 16, 2048), CFrame.new(ti * 2048, -8, tj * 2048), GROUND, SM.Ground)
			end
		end
	end

	-- Periférico: a ring road just outside the city's last blocks.
	local ROAD_IN, ROAD_OUT = 906, 946
	local mid, width = (ROAD_IN + ROAD_OUT) / 2, ROAD_OUT - ROAD_IN
	local ring = group(City, "Periferico")
	for _, sgn in ipairs({ -1, 1 }) do
		-- north/south pieces run the full width; east/west fit between them
		part(ring, "Asphalt", Vector3.new(ROAD_OUT * 2, 0.2, width), CFrame.new(0, 0.1, sgn * mid), Color3.fromRGB(62, 62, 66), SM.Asphalt)
		part(ring, "Asphalt", Vector3.new(width, 0.2, ROAD_IN * 2), CFrame.new(sgn * mid, 0.1, 0), Color3.fromRGB(62, 62, 66), SM.Asphalt)
		part(ring, "LaneLine", Vector3.new(ROAD_OUT * 2 - 4, 0.05, 0.4), CFrame.new(0, 0.225, sgn * mid), Color3.fromRGB(240, 200, 60), SM.SmoothPlastic, { CanCollide = false })
		part(ring, "LaneLine", Vector3.new(0.4, 0.05, ROAD_IN * 2 - 4), CFrame.new(sgn * mid, 0.225, 0), Color3.fromRGB(240, 200, 60), SM.SmoothPlastic, { CanCollide = false })
	end
	task.wait()

	local function inMountain(x, z, margin)
		for _, mt in ipairs(MOUNTAINS) do
			local c = mt[2]
			if (Vector2.new(x, z) - Vector2.new(c.X, c.Z)).Magnitude < mt[3] + margin then
				return true
			end
		end
		return false
	end

	-- Colonias on a grid of 44-stud lots. Every 4th row and column is a street
	-- (left as bare ground), houses never cross their lot, so no two overlap.
	local colonias = group(City, "Colonias")
	local CELL, START, LIMIT = 44, ROAD_OUT + 14, 2050
	local n = math.floor(LIMIT / CELL)
	local TREE = Color3.fromRGB(86, 122, 64)
	for gx = -n, n do
		for gz = -n, n do
			local x, z = gx * CELL, gz * CELL
			local edge = math.max(math.abs(x), math.abs(z))
			if edge - CELL / 2 >= START and edge <= LIMIT and not inMountain(x, z, 30) then
				local street = gx % 4 == 0 or gz % 4 == 0
				local far = (edge - START) / (LIMIT - START) -- 0 next to the city, 1 at the edge
				if street then
					if rng:NextNumber() < 0.08 then
						cyl(colonias, "Trunk", 6, 1, CFrame.new(x, 3, z), Color3.fromRGB(95, 70, 50), SM.Wood)
						ball(colonias, "Canopy", 9, CFrame.new(x, 8, z), TREE, SM.Grass)
					end
				elseif rng:NextNumber() < 0.95 - far * 0.25 then
					local w, d = rng:NextInteger(24, 38), rng:NextInteger(24, 38)
					local h = rng:NextInteger(6, far < 0.4 and 18 or 12)
					local ox = rng:NextNumber(-1, 1) * (CELL - 4 - w) / 2
					local oz = rng:NextNumber(-1, 1) * (CELL - 4 - d) / 2
					local pos = Vector3.new(x + ox, h / 2 - 0.5, z + oz) -- sunk 0.5 into the ground
					part(colonias, "Casa", Vector3.new(w, h, d), CFrame.new(pos), pickOne(FACADES), SM.Plaster)
					if rng:NextNumber() < 0.22 then
						cyl(colonias, "Tinaco", 3, 3, CFrame.new(pos + Vector3.new(w / 2 - 3, h / 2 + 1.5, d / 2 - 3)), Color3.fromRGB(25, 25, 28), SM.Plastic)
					end
				elseif rng:NextNumber() < 0.5 then
					cyl(colonias, "Trunk", 6, 1, CFrame.new(x, 3, z), Color3.fromRGB(95, 70, 50), SM.Wood)
					ball(colonias, "Canopy", 10, CFrame.new(x, 8.5, z), TREE, SM.Grass)
				end
			end
		end
		if gx % 4 == 0 then
			task.wait()
		end
	end
end

for k, slot in ipairs(PLOT_SLOTS) do
	buildPlot(k, plotBase(slot))
	task.wait()
end
buildCity()

----------------------------------------------------------------------
-- Ground, spawn and lighting
----------------------------------------------------------------------
local baseplate = workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate.Color = Color3.fromRGB(140, 132, 96)
	baseplate.Material = SM.Ground
	for _, t in ipairs(baseplate:GetChildren()) do
		if t:IsA("Texture") then
			t.Transparency = 1
		end
	end
end
local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
if spawn then
	spawn.CFrame = CFrame.new(0, 1, 140)
end

Lighting.ClockTime = 15.2
Lighting.Brightness = 2.4
Lighting.OutdoorAmbient = Color3.fromRGB(150, 130, 120)
Lighting.Ambient = Color3.fromRGB(90, 80, 80)
local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atm.Density = 0.36 -- a little smog: the far edge fades out instead of ending
atm.Color = Color3.fromRGB(255, 225, 190)
atm.Decay = Color3.fromRGB(200, 150, 120)
atm.Haze = 1.4
atm.Parent = Lighting
local cc = Lighting:FindFirstChild("AbuelaColor") or Instance.new("ColorCorrectionEffect")
cc.Name = "AbuelaColor"
cc.Saturation = 0.12
cc.TintColor = Color3.fromRGB(255, 246, 236)
cc.Parent = Lighting

local count = 0
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		count += 1
	end
end
return ("World built: CDMX-style city with 6 restaurants, %d parts in Workspace"):format(count)
