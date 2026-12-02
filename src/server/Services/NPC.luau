-- NPC: builds simple R15 characters for Abuela and customers and moves them
-- with tweens (anchored root, so they never get pushed around).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local NPC = {}
local template
local rootOffset = 3
local tracks = setmetatable({}, { __mode = "k" })
local ANIMS = {
	Walk = "rbxassetid://913402848",
	Idle = "rbxassetid://507766666",
}

local SKIN = { "Head", "LeftHand", "RightHand" }
local SHIRT = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }
local PANTS = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }
local SHOES = { "LeftFoot", "RightFoot" }

local function weld(part, target)
	local w = Instance.new("WeldConstraint")
	w.Part0 = target
	w.Part1 = part
	w.Parent = part
end

local function fallbackRig()
	local m = Instance.new("Model")
	local function p(name, size, offset)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CanCollide = false
		part.CFrame = CFrame.new(offset)
		part.Parent = m
		return part
	end
	local root = p("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero)
	root.Transparency = 1
	root.Anchored = true
	local parts = {
		p("UpperTorso", Vector3.new(2, 2, 1), Vector3.zero),
		p("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0)),
		p("LeftUpperLeg", Vector3.new(0.9, 2, 1), Vector3.new(-0.5, -2, 0)),
		p("RightUpperLeg", Vector3.new(0.9, 2, 1), Vector3.new(0.5, -2, 0)),
		p("LeftUpperArm", Vector3.new(0.8, 2, 1), Vector3.new(-1.4, 0, 0)),
		p("RightUpperArm", Vector3.new(0.8, 2, 1), Vector3.new(1.4, 0, 0)),
	}
	for _, part in ipairs(parts) do
		weld(part, root)
	end
	Instance.new("Humanoid").Parent = m
	m.PrimaryPart = root
	return m
end

local function buildTemplate()
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[NPC] Using fallback rig: " .. tostring(model))
		rootOffset = 3
		return fallbackRig()
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.Anchored = false
		elseif d:IsA("BodyColors") or d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	root.Anchored = true
	model.PrimaryPart = root
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	if not hum:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = hum
	end
	rootOffset = hum.HipHeight + root.Size.Y / 2
	return model
end

local function getTemplate()
	if not template then
		template = buildTemplate()
	end
	return template
end

local function colorize(m, names, color)
	if not color then
		return
	end
	for _, n in ipairs(names) do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			p.Color = color
		end
	end
end

local function accessory(m, name, size, color, cf, attachTo, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(1, 1, 1)
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = size
	mesh.Parent = p
	p.CFrame = cf
	p.Parent = m
	weld(p, attachTo)
	return p
end

-- opts: Name, Skin, Shirt, Pants, Shoes, Hair, Bun, Shawl
function NPC.Create(opts)
	local m = getTemplate():Clone()
	m.Name = opts.Name or "NPC"
	colorize(m, SKIN, opts.Skin)
	colorize(m, SHIRT, opts.Shirt)
	colorize(m, PANTS, opts.Pants)
	colorize(m, SHOES, opts.Shoes or Color3.fromRGB(40, 30, 25))
	local head = m:FindFirstChild("Head")
	if head and opts.Hair then
		local hs = head.Size
		local w = math.min(hs.X, hs.Z) * 1.1
		accessory(m, "Hair", Vector3.new(w, hs.Y * 0.6, w * 1.02), opts.Hair, head.CFrame * CFrame.new(0, hs.Y * 0.28, 0.05), head)
		if opts.Bun then
			accessory(m, "Bun", Vector3.new(w * 0.45, w * 0.45, w * 0.45), opts.Hair, head.CFrame * CFrame.new(0, hs.Y * 0.4, w * 0.5), head)
		end
	end
	local torso = m:FindFirstChild("UpperTorso")
	if torso and opts.Shawl then
		local ts = torso.Size
		accessory(m, "Rebozo", Vector3.new(ts.X * 1.15, ts.Y * 0.6, ts.Z * 1.25), opts.Shawl, torso.CFrame * CFrame.new(0, ts.Y * 0.25, 0), torso, Enum.Material.Fabric)
	end
	return m
end

function NPC.RootOffset()
	getTemplate()
	return rootOffset
end

function NPC.PlaceAt(m, groundCF)
	m:PivotTo(groundCF * CFrame.new(0, NPC.RootOffset(), 0))
end

local function getTrack(m, kind)
	local cache = tracks[m]
	if not cache then
		cache = {}
		tracks[m] = cache
	end
	if cache[kind] then
		return cache[kind]
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = ANIMS[kind]
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and track then
		track.Looped = true
		cache[kind] = track
		return track
	end
	return nil
end

function NPC.Play(m, kind)
	local cache = tracks[m]
	if cache then
		for k, t in pairs(cache) do
			if k ~= kind and t.IsPlaying then
				t:Stop(0.2)
			end
		end
	end
	local t = getTrack(m, kind)
	if t and not t.IsPlaying then
		t:Play(0.2)
	end
	return t
end

-- Walks (tweens) to a ground-level CFrame and ends facing its direction. Yields.
function NPC.WalkTo(m, groundCF, speed)
	local root = m.PrimaryPart
	if not root or not m.Parent then
		return
	end
	local target = groundCF.Position + Vector3.new(0, NPC.RootOffset(), 0)
	local from = root.Position
	local delta = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
	local dist = delta.Magnitude
	if dist > 0.2 then
		local facing = CFrame.lookAt(from, from + delta)
		root.CFrame = facing
		NPC.Play(m, "Walk")
		local tween = TweenService:Create(root, TweenInfo.new(dist / (speed or 10), Enum.EasingStyle.Linear), {
			CFrame = facing.Rotation + target,
		})
		tween:Play()
		tween.Completed:Wait()
	end
	if m.Parent and root.Parent then
		root.CFrame = groundCF.Rotation + target
		NPC.Play(m, "Idle")
	end
end

return NPC
