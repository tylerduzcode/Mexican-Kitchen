-- RestaurantService: plot ownership, unlock visuals, spawning players at home, aprons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))
local Decor = require(script.Parent:WaitForChild("Decor"))

local R = {}
local S
local Plots = {}
local ownerPlot = {}
R.Plots = Plots

local function setVisible(container, on)
	local list = container:GetDescendants()
	table.insert(list, container)
	for _, d in ipairs(list) do
		if d:IsA("BasePart") then
			if d:GetAttribute("OrigT") == nil then
				d:SetAttribute("OrigT", d.Transparency)
				d:SetAttribute("OrigC", d.CanCollide)
				d:SetAttribute("OrigQ", d.CanQuery)
			end
			d.Transparency = on and d:GetAttribute("OrigT") or 1
			d.CanCollide = on and d:GetAttribute("OrigC") or false
			d.CanQuery = on and d:GetAttribute("OrigQ") or false
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("Light") then
			d.Enabled = on
		end
	end
	container:SetAttribute("Unlocked", on)
end

function R.Init(registry)
	S = registry
	for _, m in ipairs(workspace:WaitForChild("Plots"):GetChildren()) do
		local i = m:GetAttribute("Index")
		Plots[i] = { Index = i, Model = m, Owner = nil, Crew = {}, Customers = {}, NextSpawn = 0, Jar = 0 }
		Decor.Build(Plots[i])
		R.ApplyUnlocks(Plots[i])
		R.SetSign(Plots[i], nil)
	end
end

-- key: "Stand", an upgrade Id, or several joined with "+" (all must be unlocked).
function R.IsUnlocked(plot, key)
	if not plot or not plot.Owner then
		return false
	end
	local data = S.DataService.Get(plot.Owner)
	if not data then
		return false
	end
	for k in string.gmatch(key, "[^+]+") do
		if k == "Stand" then
			if data.graduated ~= true then
				return false
			end
		elseif data.upgrades[k] ~= true then
			return false
		end
	end
	return true
end

function R.ApplyUnlocks(plot)
	for _, d in ipairs(plot.Model:GetDescendants()) do
		local key = d:GetAttribute("RequiresUnlock")
		if key then
			setVisible(d, R.IsUnlocked(plot, key))
		end
	end
	Decor.Apply(plot, S, function(key)
		return R.IsUnlocked(plot, key)
	end)
end

function R.SetSign(plot, player)
	local sign = plot.Model:FindFirstChild("Sign")
	if not sign then
		return
	end
	local text = player and ("La cocina de " .. player.DisplayName) or "Cocina disponible"
	for _, g in ipairs(sign:GetChildren()) do
		if g:IsA("SurfaceGui") and g:FindFirstChild("Label") then
			g.Label.Text = text
		end
	end
end

function R.Claim(player)
	for i = 1, #Plots do
		local plot = Plots[i]
		if not plot.Owner then
			plot.Owner = player
			plot.Crew = {}
			plot.NextSpawn = os.clock() + 3
			ownerPlot[player] = plot
			plot.Model:SetAttribute("OwnerId", player.UserId)
			plot.Model:SetAttribute("OwnerName", player.DisplayName)
			R.SetSign(plot, player)
			R.ApplyUnlocks(plot)
			player:SetAttribute("PlotIndex", i)
			S.AbuelaService.SpawnAbuela(plot)
			S.MultiplayerService.OnPlotClaimed(plot)
			return plot
		end
	end
	S.Net.Notify(player, "All kitchens on this server are taken. Ask someone at their gate if you can help!", "warn")
	return nil
end

function R.Release(player)
	local plot = ownerPlot[player]
	if not plot then
		return
	end
	S.CustomerService.ClearPlot(plot)
	S.MultiplayerService.Disband(plot)
	S.AbuelaService.RemoveAbuela(plot)
	plot.Owner = nil
	plot.Jar = 0
	ownerPlot[player] = nil
	plot.Model:SetAttribute("OwnerId", nil)
	plot.Model:SetAttribute("OwnerName", nil)
	R.SetSign(plot, nil)
	R.ApplyUnlocks(plot)
end

function R.GetOwnedPlot(player)
	return ownerPlot[player]
end

function R.CanWork(player, plot)
	return plot.Owner ~= nil and (plot.Owner == player or plot.Crew[player] == true)
end

function R.IncomeMultiplier(plot)
	return 1 + (R.IsUnlocked(plot, "Stand") and Config.StandBonus or 0)
end

-- Sum of one bonus field (Tips / Patience / Spawn) over the owner's upgrades.
local function upgradeBonus(plot, field)
	local data = plot and plot.Owner and S.DataService.Get(plot.Owner)
	if not data then
		return 0
	end
	local bonus = 0
	for _, u in ipairs(Config.Upgrades) do
		if u[field] and data.upgrades[u.Id] then
			bonus += u[field]
		end
	end
	return bonus
end

function R.TipBonus(plot)
	return upgradeBonus(plot, "Tips")
end

-- Customers wait this much longer (fraction).
function R.PatienceBonus(plot)
	return upgradeBonus(plot, "Patience")
end

-- Multiplier on the time between customers (lower = they come faster).
function R.SpawnMultiplier(plot)
	return math.max(0.5, 1 - upgradeBonus(plot, "Spawn"))
end

function R.TeleportToPlot(player, plot)
	local char = player.Character
	if char and char:FindFirstChild("HumanoidRootPart") then
		char:PivotTo(plot.Model.PlotSpawn.CFrame + Vector3.new(0, 3.2, 0))
	end
end

function R.IsNearPlot(player, plot, radius)
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local c = plot.Model.Ground.Position
	return Vector3.new(root.Position.X - c.X, 0, root.Position.Z - c.Z).Magnitude <= (radius or 60)
end

-- Hide (or bring back) the avatar's own hats and hair so the sombrero sits cleanly.
local function setAvatarHatsHidden(char, hidden)
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") and (acc.AccessoryType == Enum.AccessoryType.Hat or acc.AccessoryType == Enum.AccessoryType.Hair) then
			local h = acc:FindFirstChild("Handle")
			if h and h:IsA("BasePart") then
				if hidden then
					if h:GetAttribute("SombreroOrigT") == nil then
						h:SetAttribute("SombreroOrigT", h.Transparency)
					end
					h.Transparency = 1
				elseif h:GetAttribute("SombreroOrigT") ~= nil then
					h.Transparency = h:GetAttribute("SombreroOrigT")
					h:SetAttribute("SombreroOrigT", nil)
				end
			end
		end
	end
end

-- Straw sombrero: striped crown with a green top, wide brim with a green
-- edge and an upturned band reading "VIVA MEXICO" across the front.
local function buildSombrero(head)
	local s = math.max(head.Size.Y, 1) / 1.2
	local base = head.CFrame * CFrame.new(0, head.Size.Y * 0.32, 0)
	local up = CFrame.Angles(0, 0, math.rad(90))
	local STRAW = Color3.fromRGB(214, 192, 146)
	local GREEN = Color3.fromRGB(28, 120, 60)
	local RED = Color3.fromRGB(206, 30, 36)
	local model = Instance.new("Model")
	model.Name = "AbuelaHat"
	local function piece(size, cf, color, shape)
		local p = Instance.new("Part")
		p.Size = size * s
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.Fabric
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = head
		wc.Part1 = p
		wc.Parent = p
		return p
	end
	local function at(y)
		return base * CFrame.new(0, y * s, 0)
	end
	-- brim: green underside edge, straw on top
	piece(Vector3.new(0.08, 3.3, 3.3), at(-0.02) * up, GREEN, Enum.PartType.Cylinder)
	piece(Vector3.new(0.1, 3.12, 3.12), at(0.04) * up, STRAW, Enum.PartType.Cylinder)
	-- crown stripes, tapering upward
	local y = 0.09
	for _, band in ipairs({ { 0.3, 1.56, STRAW }, { 0.34, 1.46, RED }, { 0.22, 1.36, STRAW }, { 0.16, 1.26, GREEN } }) do
		piece(Vector3.new(band[1], band[2], band[2]), at(y + band[1] / 2) * up, band[3], Enum.PartType.Cylinder)
		y += band[1]
	end
	local dome = piece(Vector3.new(1.26, 0.56, 1.26), at(y), GREEN)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = dome
	-- upturned edge band with lettering across the front (front = head's -Z)
	local N, R = 30, 1.6
	local step = math.pi * 2 / N
	local text = "VIVA MEXICO"
	local first = -(#text - 1) / 2
	for i = 0, N - 1 do
		local k = (i + N / 2) % N - N / 2 -- -15..14, 0 = straight ahead
		local seg = piece(Vector3.new(2 * math.pi * R / N * 1.08, 0.34, 0.06),
			base * CFrame.Angles(0, k * step, 0) * CFrame.new(0, 0.2 * s, -R * s) * CFrame.Angles(math.rad(-18), 0, 0), STRAW)
		local idx = k - first + 1
		if idx >= 1 and idx <= #text and text:sub(idx, idx) ~= " " then
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 120
			gui.LightInfluence = 1
			gui.Parent = seg
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Text = text:sub(idx, idx)
			lbl.TextScaled = true
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextColor3 = idx <= 4 and GREEN or RED
			lbl.Parent = gui
		end
	end
	return model
end

function R.ApplyHat(player)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("AbuelaHat")
	if old then
		old:Destroy()
	end
	local data = S.DataService.Get(player)
	local head = char:FindFirstChild("Head")
	if not data or not head then
		return
	end
	local wearing = data.hat == "VivaMexico"
	setAvatarHatsHidden(char, wearing)
	if wearing then
		buildSombrero(head).Parent = char
	end
end

-- Green fútbol jersey: torso shell with an Aztec sun-stone print, red V
-- collar and cuffs, white shoulder stripes, "MÉXICO 10" on the back.
local function buildJersey(char)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso then
		return nil
	end
	local isR15 = torso.Name == "UpperTorso"
	local GREEN = Color3.fromRGB(22, 104, 64)
	local DARK = Color3.fromRGB(12, 70, 42)
	local RED = Color3.fromRGB(170, 24, 30)
	local WHITE = Color3.fromRGB(245, 245, 245)
	local model = Instance.new("Model")
	model.Name = "AbuelaJersey"
	local function piece(attach, size, cf, color)
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.Fabric
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Parent = model
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = attach
		wc.Part1 = p
		wc.Parent = p
		return p
	end
	local function gui(part, face)
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 100
		g.LightInfluence = 1
		g.Parent = part
		return g
	end
	local function circle(parent, size, pos, fill, strokeColor, thick)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = pos
		f.Size = size
		f.BackgroundColor3 = fill or DARK
		f.BackgroundTransparency = fill and 0 or 1
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		if strokeColor then
			local st = Instance.new("UIStroke")
			st.Color = strokeColor
			st.Thickness = thick or 3
			st.Parent = f
		end
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.Parent = f
		f.Parent = parent
		return f
	end
	local function text(parent, str, size, pos, color, font)
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = pos
		l.Size = size
		l.BackgroundTransparency = 1
		l.Text = str
		l.TextScaled = true
		l.Font = font or Enum.Font.GothamBlack
		l.TextColor3 = color
		l.Parent = parent
		return l
	end

	-- torso shell
	local shell = piece(torso, torso.Size + Vector3.new(0.1, 0.06, 0.06), torso.CFrame, GREEN)
	local lower = char:FindFirstChild("LowerTorso")
	if isR15 and lower then
		piece(lower, lower.Size + Vector3.new(0.1, 0, 0.06), lower.CFrame, GREEN)
	end
	-- front print: Aztec sun stone in darker green, with little glyph blocks around it
	local front = gui(shell, Enum.NormalId.Front)
	local sun = Vector2.new(0.42, 0.6)
	local cpos = UDim2.fromScale(sun.X, sun.Y)
	circle(front, UDim2.fromScale(0.95, 0.95), cpos, nil, DARK, 7)
	circle(front, UDim2.fromScale(0.7, 0.7), cpos, nil, DARK, 5)
	circle(front, UDim2.fromScale(0.42, 0.42), cpos, nil, DARK, 4)
	circle(front, UDim2.fromScale(0.2, 0.2), cpos, DARK)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Size = UDim2.fromScale(0.06, 0.08)
		b.Position = UDim2.fromScale(sun.X + math.cos(a) * 0.29, sun.Y + math.sin(a) * 0.36)
		b.Rotation = math.deg(a)
		b.BackgroundColor3 = DARK
		b.BorderSizePixel = 0
		b.Parent = front
	end
	text(front, "MÉXICO", UDim2.fromScale(0.3, 0.09), UDim2.fromScale(0.77, 0.2), WHITE)
	-- back: name and number
	local back = gui(shell, Enum.NormalId.Back)
	text(back, "MÉXICO", UDim2.fromScale(0.8, 0.18), UDim2.fromScale(0.5, 0.22), WHITE)
	text(back, "10", UDim2.fromScale(0.6, 0.55), UDim2.fromScale(0.5, 0.62), WHITE)
	-- red V collar
	local half = shell.Size / 2
	for _, sgn in ipairs({ -1, 1 }) do
		piece(torso, Vector3.new(0.1, 0.5, 0.04),
			torso.CFrame * CFrame.new(sgn * 0.13, half.Y - 0.22, -half.Z - 0.01) * CFrame.Angles(0, 0, math.rad(-sgn * 28)), RED)
	end
	piece(torso, Vector3.new(0.9, 0.09, 0.04), torso.CFrame * CFrame.new(0, half.Y - 0.05, half.Z + 0.01), RED)
	-- sleeves with red cuffs and white stripes on the outside
	for _, side in ipairs({ { "RightUpperArm", "Right Arm", 1 }, { "LeftUpperArm", "Left Arm", -1 } }) do
		local arm = char:FindFirstChild(isR15 and side[1] or side[2])
		if arm then
			local L = arm.Size.Y * (isR15 and 0.8 or 0.45)
			local top = arm.CFrame * CFrame.new(0, arm.Size.Y / 2 - L / 2 + 0.04, 0)
			piece(arm, Vector3.new(arm.Size.X + 0.1, L, arm.Size.Z + 0.1), top, GREEN)
			piece(arm, Vector3.new(arm.Size.X + 0.13, 0.1, arm.Size.Z + 0.13), top * CFrame.new(0, -L / 2 + 0.05, 0), RED)
			for _, z in ipairs({ -0.14, 0, 0.14 }) do
				piece(arm, Vector3.new(0.02, L - 0.14, 0.06), top * CFrame.new(side[3] * (arm.Size.X / 2 + 0.06), 0.05, z), WHITE)
			end
		end
	end
	return model
end

function R.ApplyJersey(player)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("AbuelaJersey")
	if old then
		old:Destroy()
	end
	local data = S.DataService.Get(player)
	if data and data.jersey == "Verde" then
		local m = buildJersey(char)
		if m then
			m.Parent = char
		end
	end
end

function R.ApplyApron(player)
	local char = player.Character
	if not char then
		return
	end
	R.ApplyHat(player)
	R.ApplyJersey(player)
	local old = char:FindFirstChild("AbuelaApron")
	if old then
		old:Destroy()
	end
	local data = S.DataService.Get(player)
	if not data or not data.met then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso then
		return
	end
	local a = Config.ApronById[data.apron] or Config.Aprons[1]
	local isR15 = torso.Name == "UpperTorso"
	local w, h = torso.Size.X * 0.82, isR15 and 2.3 or 2.1
	local model = Instance.new("Model")
	model.Name = "AbuelaApron"
	local function piece(name, size, cf, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Parent = model
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = torso
		wc.Part1 = p
		wc.Parent = p
		return p
	end
	local mat = a.Material and Enum.Material[a.Material] or Enum.Material.Fabric
	local apronCF = torso.CFrame * CFrame.new(0, isR15 and -0.75 or -0.4, -(torso.Size.Z / 2 + 0.07))
	piece("Apron", Vector3.new(w, h, 0.12), apronCF, a.Color, mat)
	piece("Pocket", Vector3.new(w * 0.55, 0.45, 0.06), apronCF * CFrame.new(0, -0.35, -0.08), a.Trim, Enum.Material.Fabric)
	piece("Strap", Vector3.new(w * 0.9, 0.18, 0.06), apronCF * CFrame.new(0, h / 2 - 0.1, -0.08), a.Trim, Enum.Material.Fabric)
	model.Parent = char
end

return R
