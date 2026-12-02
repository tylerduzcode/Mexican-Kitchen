-- RestaurantService: plot ownership, unlock visuals, spawning players at home, aprons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))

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
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") then
			d.Enabled = on
		end
	end
	container:SetAttribute("Unlocked", on)
end

function R.Init(registry)
	S = registry
	for _, m in ipairs(workspace:WaitForChild("Plots"):GetChildren()) do
		local i = m:GetAttribute("Index")
		Plots[i] = { Index = i, Model = m, Owner = nil, Crew = {}, Customers = {}, NextSpawn = 0 }
		R.ApplyUnlocks(Plots[i])
		R.SetSign(Plots[i], nil)
	end
end

function R.IsUnlocked(plot, key)
	if not plot or not plot.Owner then
		return false
	end
	local data = S.DataService.Get(plot.Owner)
	if not data then
		return false
	end
	if key == "Stand" then
		return data.tutorial >= #Config.Lessons + 2
	end
	return data.upgrades[key] == true
end

function R.ApplyUnlocks(plot)
	for _, d in ipairs(plot.Model:GetDescendants()) do
		local key = d:GetAttribute("RequiresUnlock")
		if key then
			setVisible(d, R.IsUnlocked(plot, key))
		end
	end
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

function R.TipBonus(plot)
	local bonus = 0
	for _, k in ipairs({ "PapelPicado", "Macetas" }) do
		if R.IsUnlocked(plot, k) then
			bonus += Config.DecorTipBonus
		end
	end
	return bonus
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

function R.ApplyApron(player)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("AbuelaApron")
	if old then
		old:Destroy()
	end
	local data = S.DataService.Get(player)
	if not data or data.tutorial < 1 then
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
