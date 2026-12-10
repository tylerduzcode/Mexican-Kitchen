-- Abuela's Kitchen: client. HUD, Abuela's dialogue, cooking minigames, shop, co-op.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))
local CookingShared = ReplicatedStorage.AbuelaShared:WaitForChild("Cooking")
local Mastery = require(CookingShared:WaitForChild("Mastery"))
local Quality = require(CookingShared:WaitForChild("Quality"))
local Remotes = ReplicatedStorage:WaitForChild("AbuelaRemotes")
local function remote(name)
	return Remotes:WaitForChild(name)
end

----------------------------------------------------------------------
-- Theme + helpers
----------------------------------------------------------------------
local T = {
	cream = Color3.fromRGB(255, 247, 232),
	ink = Color3.fromRGB(64, 38, 28),
	sub = Color3.fromRGB(130, 95, 75),
	red = Color3.fromRGB(214, 69, 65),
	green = Color3.fromRGB(46, 160, 90),
	yellow = Color3.fromRGB(245, 190, 50),
	pink = Color3.fromRGB(232, 92, 150),
	teal = Color3.fromRGB(40, 160, 160),
	dark = Color3.fromRGB(52, 36, 30),
	gray = Color3.fromRGB(160, 150, 140),
	white = Color3.new(1, 1, 1),
}
local TITLE, BODY, BOLD = Enum.Font.FredokaOne, Enum.Font.GothamMedium, Enum.Font.GothamBold
local LEFT, TOP = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top

local function new(class, props, children)
	local o = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			o[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = o
	end
	if parent then
		o.Parent = parent
	end
	return o
end
local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 12) })
end
local function stroke(c, t)
	return new("UIStroke", { Color = c or T.ink, Thickness = t or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
local function padding(p)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, p), PaddingRight = UDim.new(0, p), PaddingTop = UDim.new(0, p), PaddingBottom = UDim.new(0, p),
	})
end
local function label(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or BODY
	props.TextColor3 = props.TextColor3 or T.ink
	props.TextSize = props.TextSize or 16
	return new("TextLabel", props)
end
local function button(props)
	props.Font = props.Font or TITLE
	props.TextColor3 = props.TextColor3 or T.white
	props.TextSize = props.TextSize or 18
	props.BackgroundColor3 = props.BackgroundColor3 or T.red
	props.AutoButtonColor = true
	return new("TextButton", props, { corner(10) })
end

local gui = new("ScreenGui", {
	Name = "AbuelaUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui"),
})

local scales = {}
local function scaleFactor()
	local vp = workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(vp.X / 900, vp.Y / 560), 0.55, 1)
end
local function addScale(frame)
	local s = new("UIScale", { Scale = scaleFactor(), Parent = frame })
	table.insert(scales, s)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	local f = scaleFactor()
	for _, s in ipairs(scales) do
		s.Scale = f
	end
end)

----------------------------------------------------------------------
-- HUD: stats, objective, held dish, crew, challenge timer, toasts
----------------------------------------------------------------------
local stats = new("Frame", { Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(230, 84), BackgroundColor3 = T.cream, Parent = gui }, { corner(14), stroke(T.ink, 2) })
addScale(stats)
local coinsLbl = label({ Text = "💰 0", Font = TITLE, TextSize = 26, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 28), TextXAlignment = LEFT, Parent = stats })
local levelLbl = label({ Text = "Nivel 1", Font = TITLE, TextSize = 18, Position = UDim2.fromOffset(12, 40), Size = UDim2.new(0.5, -12, 0, 20), TextXAlignment = LEFT, Parent = stats })
local xpLbl = label({ Text = "", Font = BOLD, TextSize = 13, TextColor3 = T.sub, Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.new(0.5, -12, 0, 20), TextXAlignment = Enum.TextXAlignment.Right, Parent = stats })
local xpBar = new("Frame", { Position = UDim2.fromOffset(12, 64), Size = UDim2.new(1, -24, 0, 10), BackgroundColor3 = Color3.fromRGB(232, 214, 192), Parent = stats }, { corner(5) })
local xpFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.green, Parent = xpBar }, { corner(5) })

local crew = new("Frame", { Position = UDim2.fromOffset(12, 102), Size = UDim2.fromOffset(230, 40), BackgroundColor3 = T.teal, Visible = false, Parent = gui }, { corner(12) })
addScale(crew)
local crewLbl = label({ Text = "", TextColor3 = T.white, Font = BOLD, TextSize = 13, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -80, 1, 0), TextXAlignment = LEFT, TextWrapped = true, Parent = crew })
local crewLeave = button({ Text = "Leave", TextSize = 14, BackgroundColor3 = T.dark, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -66, 0.5, 0), Size = UDim2.fromOffset(58, 28), Parent = crew })
crewLeave.Activated:Connect(function()
	remote("LeaveCrew"):FireServer()
end)

local obj = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(470, 60), BackgroundColor3 = T.dark, BackgroundTransparency = 0.08, Parent = gui }, { corner(14), stroke(T.yellow, 2) })
addScale(obj)
label({ Text = "OBJETIVO", Font = BOLD, TextSize = 12, TextColor3 = T.yellow, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 14), TextXAlignment = LEFT, Parent = obj })
local objLbl = label({ Text = "", Font = TITLE, TextSize = 17, TextColor3 = T.white, Position = UDim2.fromOffset(14, 21), Size = UDim2.new(1, -28, 0, 34), TextXAlignment = LEFT, TextYAlignment = TOP, TextWrapped = true, Parent = obj })

local timer = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 78), Size = UDim2.fromOffset(320, 46), BackgroundColor3 = T.red, Visible = false, Parent = gui }, { corner(14), stroke(T.white, 2) })
addScale(timer)
local timerLbl = label({ Text = "", Font = TITLE, TextSize = 22, TextColor3 = T.white, Size = UDim2.fromScale(1, 1), Parent = timer })

local hand = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(400, 60), BackgroundColor3 = T.cream, Visible = false, Parent = gui }, { corner(14), stroke(T.ink, 2) })
addScale(hand)
label({ Text = "EN LA MANO · walk to a customer and press E to serve", Font = BOLD, TextSize = 11, TextColor3 = T.sub, Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -120, 0, 12), TextXAlignment = LEFT, Parent = hand })
local handLbl = label({ Text = "", Font = BOLD, TextSize = 14, Position = UDim2.fromOffset(12, 19), Size = UDim2.new(1, -124, 0, 36), TextXAlignment = LEFT, TextYAlignment = TOP, TextWrapped = true, Parent = hand })
local discard = button({ Text = "🗑️ Tirar", TextSize = 15, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(96, 38), Parent = hand })
discard.Activated:Connect(function()
	remote("Discard"):FireServer()
end)

local toasts = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(300, 500), BackgroundTransparency = 1, Parent = gui }, {
	new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder }),
})
addScale(toasts)
local KIND = {
	info = T.cream, success = Color3.fromRGB(214, 245, 220), warn = Color3.fromRGB(255, 236, 190),
	coins = Color3.fromRGB(255, 244, 200), unlock = Color3.fromRGB(250, 214, 235), abuela = Color3.fromRGB(240, 225, 250),
}
local toastOrder = 0
local function toast(text, kind)
	if not text or text == "" then
		return
	end
	toastOrder += 1
	local f = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = KIND[kind] or T.cream, LayoutOrder = toastOrder, Parent = toasts }, { corner(10), stroke(T.ink, 1.5), padding(10) })
	local l = label({ Text = text, Font = BOLD, TextSize = 14, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextXAlignment = LEFT, Parent = f })
	task.delay(4.5, function()
		if not f.Parent then
			return
		end
		TweenService:Create(f, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		local st = f:FindFirstChildOfClass("UIStroke")
		if st then
			TweenService:Create(st, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		end
		task.wait(0.45)
		f:Destroy()
	end)
	local frames = {}
	for _, c in ipairs(toasts:GetChildren()) do
		if c:IsA("Frame") then
			table.insert(frames, c)
		end
	end
	if #frames > 5 then
		table.sort(frames, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		frames[1]:Destroy()
	end
end

local function floatText(text, color, size, y)
	y = y or 0.42
	local l = label({
		Text = text, Font = TITLE, TextSize = size or 30, TextColor3 = color or T.yellow, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y), Size = UDim2.fromOffset(700, 60), TextStrokeTransparency = 0, TextStrokeColor3 = T.dark, Parent = gui,
	})
	TweenService:Create(l, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, y - 0.1) }):Play()
	task.delay(1, function()
		TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	task.delay(1.7, function()
		l:Destroy()
	end)
end

local function confetti()
	local colors = { T.red, T.yellow, T.green, T.pink, T.teal }
	for _ = 1, 60 do
		local f = new("Frame", {
			Size = UDim2.fromOffset(math.random(8, 14), math.random(10, 18)), Position = UDim2.new(math.random(), 0, 0, -20),
			BackgroundColor3 = colors[math.random(1, #colors)], Rotation = math.random(0, 360), BorderSizePixel = 0, Parent = gui,
		})
		local t = TweenService:Create(f, TweenInfo.new(math.random(18, 32) / 10, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(f.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.1, 0), Rotation = f.Rotation + math.random(-360, 360),
		})
		t:Play()
		t.Completed:Connect(function()
			f:Destroy()
		end)
	end
end

----------------------------------------------------------------------
-- Dialogue
----------------------------------------------------------------------
local dlg = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -90), Size = UDim2.fromOffset(660, 170), BackgroundColor3 = T.cream, Visible = false, Parent = gui }, { corner(18), stroke(T.ink, 3) })
addScale(dlg)
local portrait = new("Frame", { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(84, 84), BackgroundColor3 = T.pink, Parent = dlg }, { corner(42), stroke(T.ink, 2) })
label({ Text = "👵", TextSize = 52, Size = UDim2.fromScale(1, 1), Parent = portrait })
local dlgName = label({ Text = "Abuela", Font = TITLE, TextSize = 22, TextColor3 = T.red, Position = UDim2.fromOffset(112, 10), Size = UDim2.new(1, -126, 0, 26), TextXAlignment = LEFT, Parent = dlg })
local dlgText = label({ Text = "", Font = BOLD, TextSize = 17, Position = UDim2.fromOffset(112, 38), Size = UDim2.new(1, -126, 0, 74), TextXAlignment = LEFT, TextYAlignment = TOP, TextWrapped = true, Parent = dlg })
local dlgButtons = new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -12), Size = UDim2.new(1, -126, 0, 40), BackgroundTransparency = 1, Parent = dlg }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 8) }),
})
local dlgState

local function closeDialogue()
	dlgState = nil
	dlg.Visible = false
end

local function showLine()
	local st = dlgState
	if not st then
		return
	end
	for _, c in ipairs(dlgButtons:GetChildren()) do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local text = st.Lines[st.Index] or ""
	dlgText.Text = text
	dlgText.MaxVisibleGraphemes = 0
	st.Typing = true
	local token = {}
	st.TypeToken = token
	task.spawn(function()
		local n = utf8.len(text) or #text
		for i = 1, n do
			if dlgState ~= st or st.TypeToken ~= token then
				return
			end
			dlgText.MaxVisibleGraphemes = i
			task.wait(0.014)
		end
		dlgText.MaxVisibleGraphemes = -1
		st.Typing = false
	end)
	if st.Index < #st.Lines then
		local b = button({ Text = "Siguiente ▶", Size = UDim2.fromOffset(150, 38), BackgroundColor3 = T.teal, TextSize = 17, Parent = dlgButtons })
		b.Activated:Connect(function()
			if st.Typing then
				st.TypeToken = nil
				st.Typing = false
				dlgText.MaxVisibleGraphemes = -1
				return
			end
			st.Index += 1
			showLine()
		end)
	elseif st.Actions and #st.Actions > 0 then
		for _, a in ipairs(st.Actions) do
			local b = button({
				Text = a.Label, Size = UDim2.fromOffset(math.max(150, utf8.len(a.Label) * 10), 38),
				BackgroundColor3 = a.Primary == false and T.dark or T.green, TextSize = 16, Parent = dlgButtons,
			})
			b.Activated:Connect(function()
				closeDialogue()
				if a.Id and a.Id ~= "Close" then
					remote("AbuelaAction"):FireServer(a.Id)
				end
			end)
		end
	else
		local b = button({ Text = "¡Va! 👍", Size = UDim2.fromOffset(110, 38), BackgroundColor3 = T.green, TextSize = 17, Parent = dlgButtons })
		b.Activated:Connect(closeDialogue)
		if st.AutoClose then
			task.delay(7, function()
				if dlgState == st then
					closeDialogue()
				end
			end)
		end
	end
end

local function showDialogue(data)
	dlgState = { Lines = data.Lines or {}, Actions = data.Actions, AutoClose = data.AutoClose, Index = 1 }
	dlgName.Text = data.Speaker or "Abuela"
	dlg.Visible = true
	showLine()
end
remote("Dialogue").OnClientEvent:Connect(showDialogue)

----------------------------------------------------------------------
-- Cooking station + minigames
----------------------------------------------------------------------
local station = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromOffset(580, 370), BackgroundColor3 = T.cream, Visible = false, Parent = gui }, { corner(18), stroke(T.ink, 3) })
addScale(station)
local stTitle = label({ Text = "", Font = TITLE, TextSize = 26, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -80, 0, 30), TextXAlignment = LEFT, Parent = station })
local stHint = label({ Text = "", Font = BODY, TextSize = 14, TextColor3 = T.sub, Position = UDim2.fromOffset(18, 44), Size = UDim2.new(1, -36, 0, 18), TextXAlignment = LEFT, TextWrapped = true, Parent = station })
local stClose = button({ Text = "X", TextSize = 20, BackgroundColor3 = T.dark, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(38, 38), Parent = station })
local content = new("Frame", { Position = UDim2.fromOffset(18, 72), Size = UDim2.new(1, -36, 1, -88), BackgroundTransparency = 1, Parent = station })

local cooking -- { Token, Data, Recipe, Busy, Cancelled, SpaceAction }
local spaceHeld = false
local frozen

local function clearContent()
	for _, c in ipairs(content:GetChildren()) do
		c:Destroy()
	end
end
local function setStep(title, hint)
	stTitle.Text = title
	stHint.Text = hint or ""
end
local function alive(c)
	return cooking == c and not c.Cancelled
end

local function freeze(on)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if on and not frozen then
		frozen = { hum.WalkSpeed, hum.JumpPower, hum.JumpHeight }
		hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = 0, 0, 0
	elseif not on and frozen then
		hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = frozen[1], frozen[2], frozen[3]
		frozen = nil
	end
end

local function cameraTo(cf)
	local cam = workspace.CurrentCamera
	if not cf then
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(cam, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { CFrame = cf }):Play()
end
local function cameraRestore()
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
end

local function closeStation(sendCancel)
	if cooking then
		cooking.Cancelled = true
		if sendCancel then
			remote("CookCancel"):FireServer(cooking.Token)
		end
	end
	cooking = nil
	station.Visible = false
	clearContent()
	freeze(false)
	cameraRestore()
end
stClose.Activated:Connect(function()
	closeStation(true)
end)
remote("CloseStation").OnClientEvent:Connect(function()
	closeStation(false)
end)

local function scoreFromDistance(d, half)
	if d <= half then
		return 100 - 40 * (d / half)
	end
	return math.max(10, 55 - 200 * (d - half))
end

local function verdict(score, early, kind)
	if kind == "overflow" then
		return "¡Se derramó! 💦", T.red
	elseif score >= 92 then
		return "¡PERFECTO! 🔥", T.green
	elseif score >= 75 then
		return "¡Muy bien!", T.green
	elseif score >= 60 then
		return "Bien", T.yellow
	elseif kind == "pour" then
		return early and "Le faltó... (too little)" or "¡Se pasó! (too much)", T.red
	end
	return early and "Crudo... (undercooked)" or "¡Se quemó! (burnt)", T.red
end

local function runTiming(c, step)
	clearContent()
	setStep(step.Label, step.Hint .. "  Press SPACE, click or tap ¡AHORA! when the marker is in the green.")
	local bar = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.new(1, -20, 0, 46), BackgroundColor3 = Color3.fromRGB(90, 50, 35), Parent = content }, {
		corner(10),
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 120, 90)) }),
	})
	local center = 0.25 + math.random() * 0.5
	local w = math.clamp(step.Width, 0.05, 0.6)
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(center, 0), Size = UDim2.fromScale(w, 1), BackgroundColor3 = T.green, BorderSizePixel = 0, Parent = bar })
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(center, 0), Size = UDim2.fromScale(w * 0.2, 1), BackgroundColor3 = Color3.fromRGB(150, 235, 150), BorderSizePixel = 0, Parent = bar })
	local needle = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(0, 8, 1, 16), BackgroundColor3 = T.white, Parent = bar }, { corner(4), stroke(T.ink, 2) })
	local result = label({ Position = UDim2.new(0, 0, 0, 88), Size = UDim2.new(1, 0, 0, 34), Font = TITLE, TextSize = 28, Text = "", Parent = content })
	local btn = button({ Text = "¡AHORA!", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(220, 54), TextSize = 28, Parent = content })
	local pressed = false
	btn.Activated:Connect(function()
		pressed = true
	end)
	c.SpaceAction = function()
		pressed = true
	end
	local t0, phase0, pos = os.clock(), math.random() * 2, 0
	while not pressed do
		if not alive(c) then
			return nil
		end
		local ph = (phase0 + (os.clock() - t0) * step.Speed) % 2
		pos = ph < 1 and ph or 2 - ph
		needle.Position = UDim2.fromScale(pos, 0.5)
		RunService.RenderStepped:Wait()
	end
	c.SpaceAction = nil
	local score = scoreFromDistance(math.abs(pos - center), w / 2)
	local txt, col = verdict(score, pos < center, "timing")
	result.Text = txt
	result.TextColor3 = col
	btn.AutoButtonColor = false
	btn.BackgroundColor3 = T.gray
	task.wait(0.7)
	return alive(c) and score or nil
end

local function runPour(c, step)
	clearContent()
	setStep(step.Label, step.Hint .. "  Hold SPACE or the button, let go at the line.")
	local glass = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.25, 0, 0, 0), Size = UDim2.fromOffset(100, 180), BackgroundColor3 = Color3.fromRGB(225, 240, 245), Parent = content }, { corner(10), stroke(T.ink, 3) })
	local fill = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.fromRGB(245, 234, 208), BorderSizePixel = 0, Parent = glass }, { corner(8) })
	local w = math.clamp(step.Width, 0.05, 0.4)
	local center = math.min(0.95 - w / 2, 0.76 + math.random() * 0.08)
	new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 1 - center), Size = UDim2.fromScale(1, w), BackgroundColor3 = T.green, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = glass })
	label({ Text = "◀ línea", Font = BOLD, TextSize = 14, TextColor3 = T.green, Position = UDim2.new(1, 8, 1 - center, -9), Size = UDim2.fromOffset(80, 18), TextXAlignment = LEFT, Parent = glass })
	local result = label({ Text = "", Font = TITLE, TextSize = 26, Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.new(0.5, 0, 0, 70), TextWrapped = true, Parent = content })
	local btn = button({ Text = "Mantén para servir 🥛", TextSize = 18, BackgroundColor3 = T.teal, Position = UDim2.new(0.5, 0, 1, -58), Size = UDim2.new(0.5, 0, 0, 54), Parent = content })
	local btnHeld = false
	local isPointer = function(i)
		return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
	end
	btn.InputBegan:Connect(function(i)
		if isPointer(i) then
			btnHeld = true
		end
	end)
	local endConn = UserInputService.InputEnded:Connect(function(i)
		if isPointer(i) then
			btnHeld = false
		end
	end)
	spaceHeld = false
	local level, started, overflow = 0, false, false
	while true do
		local dt = RunService.RenderStepped:Wait()
		if not alive(c) then
			endConn:Disconnect()
			return nil
		end
		local holding = spaceHeld or btnHeld
		if holding then
			started = true
			level += step.Rate * dt
		end
		if level >= 1 then
			level, overflow = 1, true
		end
		fill.Size = UDim2.fromScale(1, level)
		if overflow or (started and not holding) then
			break
		end
	end
	endConn:Disconnect()
	local score = overflow and 15 or scoreFromDistance(math.abs(level - center), w / 2)
	local txt, col = verdict(score, level < center, overflow and "overflow" or "pour")
	result.Text = txt
	result.TextColor3 = col
	task.wait(0.8)
	if not alive(c) then
		return nil
	end
	return score, overflow
end

local function runPick(c, step)
	clearContent()
	setStep(step.Label, step.Hint)
	local lines = {}
	for _, o in ipairs(c.Data.Orders or {}) do
		if o.Recipe == step.Recipe and #lines < 3 then
			table.insert(lines, "• " .. o.Text)
		end
	end
	local orderText
	if c.Data.Challenge and c.Data.Challenge.Recipe == step.Recipe then
		orderText = "⏱️ Abuela's test: " .. c.Data.Challenge.Rule
	elseif #lines > 0 then
		orderText = table.concat(lines, "\n")
	elseif step.Practice then
		local rule
		for _, l in ipairs(Config.Lessons) do
			if l.Recipe == step.Recipe then
				rule = l.RuleText
			end
		end
		orderText = "👵 Practice: " .. (rule or "make it the way Abuela showed you.")
	else
		orderText = "No open orders for this dish. Make it however you like!"
	end
	local box = new("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = T.white, Parent = content }, { corner(10), stroke(T.sub, 1), padding(8) })
	label({ Text = "📋 " .. orderText, Font = BOLD, TextSize = 13, Size = UDim2.fromScale(1, 1), TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = TOP, Parent = box })
	local grid = new("Frame", { Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 0, 0, 100), BackgroundTransparency = 1, Parent = content }, {
		new("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 0, 44), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local selected = {}
	for idx, key in ipairs(Config.ToppingOrder[step.Pool]) do
		local info = Config.Toppings[key]
		local b = new("TextButton", { Text = info.Name, Font = BOLD, TextSize = 14, TextColor3 = T.ink, BackgroundColor3 = T.white, LayoutOrder = idx, AutoButtonColor = true, TextWrapped = true, Parent = grid }, { corner(10), stroke(info.Color:Lerp(T.ink, 0.25), 3) })
		b.Activated:Connect(function()
			selected[key] = not selected[key] or nil
			local on = selected[key] == true
			b.BackgroundColor3 = on and info.Color or T.white
			b.Text = (on and "✓ " or "") .. info.Name
			local lum = info.Color.R * 0.299 + info.Color.G * 0.587 + info.Color.B * 0.114
			b.TextColor3 = (on and lum < 0.6) and T.white or T.ink
		end)
	end
	local done = false
	local confirm = button({ Text = "¡Listo! ✅", TextSize = 20, BackgroundColor3 = T.green, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(160, 46), Parent = content })
	confirm.Activated:Connect(function()
		done = true
	end)
	c.SpaceAction = nil
	while not done do
		if not alive(c) then
			return nil
		end
		RunService.RenderStepped:Wait()
	end
	local list = {}
	for k in pairs(selected) do
		table.insert(list, k)
	end
	return list
end

----------------------------------------------------------------------
-- Picker: "Continuar aquí" (dishes you can keep cooking here), "En esta estación"
-- (dishes sitting here: cooking, waiting, or needing another station) and "Empezar"
-- (recipes that start here). The server decides every list and every action.
----------------------------------------------------------------------
local showPicker, handleResult

local function tapSize(logical)
	-- at least ~46 real pixels tall, whatever the UI scale
	return math.max(logical, math.ceil(46 / scaleFactor()))
end

local function columnsFor(width)
	if width >= 420 then
		return 4
	elseif width >= 300 then
		return 3
	end
	return 2
end

local function sendAction(c, action, arg)
	if c.Busy then
		return
	end
	c.Busy = true
	local ok, res = pcall(function()
		return remote("CookAction"):InvokeServer(c.Token, action, arg, c.Data.CookMode)
	end)
	c.Busy = false
	if not alive(c) then
		return
	end
	handleResult(c, ok and res or { ok = false, msg = "Couldn't reach the kitchen." })
end

local function card(grid, cellH, o)
	local b = new("TextButton", {
		Text = "", BackgroundColor3 = o.Enabled and T.white or Color3.fromRGB(225, 215, 205), AutoButtonColor = o.Enabled == true,
		LayoutOrder = o.Order or 0, Parent = grid,
	}, { corner(12), stroke(o.Highlight and T.green or T.ink, o.Highlight and 3 or 2) })
	local iconH = math.floor(cellH * 0.38)
	label({ Text = o.Icon, TextSize = math.min(40, iconH), Size = UDim2.new(1, 0, 0, iconH), Position = UDim2.fromOffset(0, 4), Parent = b })
	label({ Text = o.Title, Font = TITLE, TextSize = 15, Position = UDim2.fromOffset(6, iconH + 4), Size = UDim2.new(1, -12, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = b })
	label({
		Text = o.Sub, Font = BOLD, TextSize = 11, TextColor3 = o.SubColor or (o.Enabled and T.green or T.sub),
		Position = UDim2.fromOffset(6, iconH + 23), Size = UDim2.new(1, -12, 1, -(iconH + 25)), TextWrapped = true, TextYAlignment = TOP, Parent = b,
	})
	if o.Enabled and o.OnClick then
		b.Activated:Connect(o.OnClick)
	end
	return b
end

-- A sheet over the picker with one big button per action.
local function actionSheet(c, v, actions)
	local sheet = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.cream, ZIndex = 5, Parent = content }, { corner(12), stroke(T.ink, 2) })
	label({ Text = v.Icon .. " " .. v.Name, Font = TITLE, TextSize = 22, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 28), ZIndex = 5, Parent = sheet })
	label({ Text = v.Status .. (v.Cook and ("  ·  👩‍🍳 " .. v.Cook) or ""), Font = BOLD, TextSize = 13, TextColor3 = T.sub, Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 0, 18), ZIndex = 5, Parent = sheet })
	local row = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, tapSize(50)), BackgroundTransparency = 1, ZIndex = 5, Parent = sheet }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10) }),
	})
	table.insert(actions, { Text = "Cancelar", Color = T.dark, Fn = function()
		sheet:Destroy()
	end })
	for _, a in ipairs(actions) do
		local b = button({ Text = a.Text, TextSize = 17, BackgroundColor3 = a.Color or T.green, Size = UDim2.new(1 / #actions, -10, 1, 0), ZIndex = 5, Parent = row })
		b.Activated:Connect(a.Fn)
	end
end

local function dishActions(c, v)
	local actions = {}
	if v.CanContinue then
		table.insert(actions, { Text = "Continuar ▶", Fn = function()
			sendAction(c, "continue", v.Id)
		end })
	end
	if v.CanTake then
		table.insert(actions, { Text = "Recoger ✋", Color = T.teal, Fn = function()
			sendAction(c, "take", v.Id)
		end })
	end
	if v.CanDiscard then
		table.insert(actions, { Text = "Tirar 🗑️", Color = T.red, Fn = function()
			sendAction(c, "discard", v.Id)
		end })
	end
	return actions
end

showPicker = function(c)
	local data = c.Data
	clearContent()
	setStep(("¿Qué vas a preparar? · %s"):format(data.StationName or ""), "Pick a recipe or a dish. Abuela teaches new dishes as you go.")
	local chipH = tapSize(34)
	-- cooking mode chips (mastery tiers + quick mode); unlocked per recipe
	local chips = new("Frame", { Size = UDim2.new(1, 0, 0, chipH), BackgroundTransparency = 1, Parent = content }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, m in ipairs(Mastery.Modes) do
		local any = false
		for _, r in ipairs(data.Recipes) do
			if not r.Locked and r.Mastery >= m.Needs then
				any = true
			end
		end
		local on = data.CookMode == m.Id
		local chip = new("TextButton", {
			Text = any and (m.Icon .. " " .. m.Name) or ("🔒 " .. m.Name .. " " .. m.Needs), Font = BOLD, TextSize = 12,
			TextColor3 = on and T.white or (any and T.ink or T.sub), BackgroundColor3 = on and T.green or (any and T.white or Color3.fromRGB(232, 222, 210)),
			AutoButtonColor = any, Size = UDim2.new(0.25, -5, 1, 0), LayoutOrder = i, Parent = chips,
		}, { corner(10), stroke(on and T.green or T.sub, 1) })
		if any then
			chip.Activated:Connect(function()
				data.CookMode = m.Id
				remote("SetCookMode"):FireServer(m.Id)
				showPicker(c)
			end)
		end
	end
	local scroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, chipH + 8), Size = UDim2.new(1, 0, 1, -(chipH + 8)), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = content,
	}, { new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local cols = columnsFor(content.AbsoluteSize.X)
	local cellH = tapSize(104)
	local order = 0
	local function section(title)
		order += 1
		label({ Text = title, Font = TITLE, TextSize = 16, Size = UDim2.new(1, -10, 0, 20), TextXAlignment = LEFT, LayoutOrder = order, Parent = scroll })
		order += 1
		return new("Frame", { Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order, Parent = scroll }, {
			new("UIGridLayout", { CellSize = UDim2.new(1 / cols, -8, 0, cellH), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
	end
	local function dishCard(grid, v)
		local actions = dishActions(c, v)
		local sub = ("%s\n%d/%d pasos"):format(v.Status, v.Progress, v.Total) .. (v.InHand and " · en tu mano" or "")
		card(grid, cellH, {
			Icon = v.Icon, Title = v.Name, Sub = sub, Enabled = #actions > 0, Highlight = v.CanContinue,
			SubColor = v.Ruined and T.red or nil,
			OnClick = function()
				if #actions == 1 and not v.CanDiscard then
					actions[1].Fn()
				else
					actionSheet(c, v, actions)
				end
			end,
		})
	end
	if #data.Continue > 0 then
		local g = section("▶ Continuar aquí")
		for _, v in ipairs(data.Continue) do
			dishCard(g, v)
		end
	end
	if #data.Here > 0 then
		local g = section("🍳 En esta estación")
		for _, v in ipairs(data.Here) do
			dishCard(g, v)
		end
	end
	if #data.Recipes > 0 then
		local g = section("📖 Empezar")
		for i, r in ipairs(data.Recipes) do
			local enabled = not r.Locked and not r.Blocked
			local sub
			if r.Locked then
				local who = r.Mentor or "Abuela"
				sub = r.UnlockLevel and ("🔒 Nivel " .. r.UnlockLevel .. ": " .. who .. " teaches it") or ("🔒 Learn it from " .. who)
			elseif r.Blocked then
				sub = "✋ Your hands are full"
			elseif r.Practice then
				sub = "👵 Practice ▶"
			else
				local fake = { mastery = { [r.Id] = r.Mastery } }
				local mode = Mastery.Resolve(fake, r.Id, data.CookMode, data.Challenge ~= nil)
				local _, nextNeeds = Mastery.Progress(fake, r.Id)
				sub = ("Cocinar ▶\n%s %s · ⭐ %d%s"):format(mode.Icon, mode.Name, r.Mastery, nextNeeds and ("/" .. nextNeeds) or "")
			end
			card(g, cellH, {
				Icon = r.Icon, Title = r.Name, Sub = sub, Enabled = enabled, Order = i,
				OnClick = function()
					sendAction(c, "start", r.Id)
				end,
			})
		end
	end
end

local function runStage(c, st)
	task.spawn(function()
		local input
		if st.Minigame == "Timing" then
			local s = runTiming(c, st)
			if s == nil then
				return
			end
			input = { Score = s }
		elseif st.Minigame == "Pour" then
			local s, overflow = runPour(c, st)
			if s == nil then
				return
			end
			input = { Score = s, Overflow = overflow }
		elseif st.Minigame == "Pick" then
			local picks = runPick(c, st)
			if picks == nil then
				return
			end
			input = { Picks = picks }
		else
			toast("This step needs a newer game version.", "warn")
			closeStation(true)
			return
		end
		local ok, res = pcall(function()
			return remote("CookStage"):InvokeServer(c.Token, st.Dish, st.Index, input)
		end)
		if alive(c) then
			handleResult(c, ok and res or { ok = false, msg = "Couldn't finish cooking." })
		end
	end)
end

local function finishScreen(res)
	clearContent()
	if res.Ruined then
		label({ Text = "💀 ¡Se arruinó!", Font = TITLE, TextSize = 34, TextColor3 = T.red, Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 30), Parent = content })
	else
		local q = math.floor(res.Quality + 0.5)
		local stars = q >= 90 and "⭐⭐⭐" or (q >= 70 and "⭐⭐" or "⭐")
		label({ Text = ("Cocción %d%%  %s"):format(q, stars), Font = TITLE, TextSize = 34, Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 30), Parent = content })
	end
	local m = res.Mistakes or {}
	local notes = {}
	for _, sev in ipairs({ "Severe", "Major", "Minor" }) do
		if m[sev] then
			table.insert(notes, ("%s ×%d"):format(Quality.Labels[sev], m[sev]))
		end
	end
	local sub
	if res.Challenge then
		sub = "Abuela is watching... 👀"
	elseif res.Ruined then
		sub = "Toss it and make a new one."
	elseif res.Parked then
		sub = "Your hands were full, so it's waiting on the station."
	else
		sub = "Now bring it to whoever ordered it!"
	end
	if #notes > 0 then
		sub = table.concat(notes, " · ") .. "\n" .. sub
	end
	label({ Text = sub, Font = BOLD, TextSize = 16, TextColor3 = T.sub, Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 100), TextWrapped = true, Parent = content })
end

local function messageScreen(title, text)
	clearContent()
	setStep(title, "")
	label({ Text = text, Font = TITLE, TextSize = 22, Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, 30), TextWrapped = true, Parent = content })
end

handleResult = function(c, res)
	if not res or not res.ok then
		toast((res and res.msg) or "Couldn't finish cooking.", "warn")
		closeStation(false)
		return
	end
	local nextStep = res.Next
	if nextStep == "continue" then
		c.Recipe = res.Stage.Recipe
		runStage(c, res.Stage)
		return
	elseif nextStep == "refresh" then
		c.Data = res.Picker
		showPicker(c)
		return
	elseif nextStep == "done" then
		setStep("¡Listo!", "")
		finishScreen(res)
		task.wait(1.1)
	elseif nextStep == "background" then
		messageScreen("🔥 " .. (res.Label or ""), ("Come back in %ds and pick it up on time!"):format(math.ceil(res.ReadyIn or 0)))
		task.wait(1.4)
	elseif nextStep == "move" then
		messageScreen("➡️ " .. (res.Station or ""), ("Carry it to the %s: %s"):format(res.Station or "?", res.Label or ""))
		task.wait(1.4)
	elseif nextStep == "noroom" then
		messageScreen("✋ " .. (res.Station or ""), ("No room on the %s for %s. Hold it and try again when a spot frees up."):format(res.Station or "station", res.Label or "the next step"))
		task.wait(1.6)
	elseif nextStep == "parked" then
		messageScreen("➡️ " .. (res.Station or ""), ("It's waiting here. Next: %s at the %s"):format(res.Label or "", res.Station or "?"))
		task.wait(1.4)
	end
	if alive(c) then
		closeStation(false)
	end
end

remote("OpenStation").OnClientEvent:Connect(function(data)
	if cooking then
		closeStation(true)
	end
	local c = { Token = data.Token, Data = data }
	cooking = c
	freeze(true)
	cameraTo(data.Cam)
	station.Visible = true
	local available = {}
	for _, r in ipairs(data.Recipes) do
		if not r.Locked and not r.Blocked then
			table.insert(available, r)
		end
	end
	if #data.Continue == 0 and #data.Here == 0 and #available == 1 then
		sendAction(c, "start", available[1].Id)
	else
		showPicker(c)
	end
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode ~= Enum.KeyCode.Space or UserInputService:GetFocusedTextBox() then
		return
	end
	spaceHeld = true
	if cooking and cooking.SpaceAction then
		cooking.SpaceAction()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Space then
		spaceHeld = false
	end
end)

----------------------------------------------------------------------
-- Shop: Mejoras (by category) · Mascotas · Metas · Ropa
----------------------------------------------------------------------
local shop = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(620, 440), BackgroundColor3 = T.cream, Visible = false, Parent = gui }, { corner(18), stroke(T.ink, 3) })
addScale(shop)
label({ Text = "🛒 La Tienda", Font = TITLE, TextSize = 28, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(0.5, 0, 0, 32), TextXAlignment = LEFT, Parent = shop })
local shopCoins = label({ Text = "💰 0", Font = TITLE, TextSize = 22, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -64, 0, 14), Size = UDim2.fromOffset(160, 30), TextXAlignment = Enum.TextXAlignment.Right, Parent = shop })
local shopClose = button({ Text = "X", TextSize = 20, BackgroundColor3 = T.dark, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(38, 38), Parent = shop })
local SHOP_TABS = {
	{ Id = "Upgrades", Text = "Mejoras" },
	{ Id = "Pets", Text = "Mascotas" },
	{ Id = "Metas", Text = "Metas" },
	{ Id = "Ropa", Text = "Ropa" },
}
local tabButtons = {}
for i, t in ipairs(SHOP_TABS) do
	tabButtons[t.Id] = button({ Text = t.Text, TextSize = 17, Position = UDim2.fromOffset(18 + (i - 1) * 146, 54), Size = UDim2.fromOffset(138, 36), Parent = shop })
end
-- Ropa sections: which shop list each shows, the buy kind, and a fallback description
local WEAR = {
	{ List = "Aprons", Title = "Mandiles", Kind = "Apron", Desc = "A fresh new apron." },
	{ List = "Hats", Title = "Sombreros", Kind = "Hat", Desc = "A new hat." },
	{ List = "Jerseys", Title = "Camisetas", Kind = "Jersey", Desc = "A new jersey." },
}
local list = new("ScrollingFrame", {
	Position = UDim2.fromOffset(16, 100), Size = UDim2.new(1, -32, 1, -116), BackgroundTransparency = 1, ScrollBarThickness = 8,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = shop,
}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
local shopData, shopTab = nil, "Upgrades"
local renderShop

local function buy(kind, id)
	local ok, msg, data = remote("ShopBuy"):InvokeServer(kind, id)
	toast(msg, ok and "success" or "warn")
	if data then
		shopData = data
		renderShop()
	end
end

-- How many things on each tab you could act on right now (the tab badges).
local function tabCounts()
	local n = { Upgrades = 0, Pets = 0, Metas = 0, Ropa = 0 }
	for _, u in ipairs(shopData.Upgrades) do
		if not u.Owned and not u.Lock and shopData.Coins >= u.Cost then
			n[u.Category == "Mascotas" and "Pets" or "Upgrades"] += 1
		end
	end
	for _, p in ipairs(shopData.Pets) do
		if not p.Owned and shopData.Level >= p.Level and shopData.Coins >= p.Cost then
			n.Pets += 1
		end
	end
	for _, m in ipairs(shopData.Metas) do
		if m.Claimable then
			n.Metas += 1
		end
	end
	return n
end

renderShop = function()
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("Frame") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	if not shopData then
		return
	end
	shopCoins.Text = "💰 " .. shopData.Coins
	local counts = tabCounts()
	for _, t in ipairs(SHOP_TABS) do
		local b = tabButtons[t.Id]
		b.BackgroundColor3 = shopTab == t.Id and T.red or T.gray
		b.Text = (counts[t.Id] or 0) > 0 and ("%s (%d)"):format(t.Text, counts[t.Id]) or t.Text
	end
	local order = 0
	local function header(text, sub)
		order += 1
		label({
			Text = sub and (text .. "  ·  <font size=\"13\" color=\"#7a6a5a\">" .. sub .. "</font>") or text, RichText = true,
			Font = TITLE, TextSize = 20, Size = UDim2.new(1, -10, 0, 28), TextXAlignment = LEFT, LayoutOrder = order, Parent = list,
		})
	end
	-- one row: swatch color (or nil), name, description, button text/color, click
	local function row(it, swatch, desc, text, color, onClick, extra)
		order += 1
		local r = new("Frame", { Size = UDim2.new(1, -10, 0, 72), BackgroundColor3 = T.white, LayoutOrder = order, Parent = list }, { corner(12), stroke(T.sub, 1) })
		local x = 12
		if swatch then
			new("Frame", { Position = UDim2.fromOffset(12, 16), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = swatch, Parent = r }, { corner(8), stroke(T.ink, 2) })
			x = 64
		end
		label({ Text = it.Name, Font = TITLE, TextSize = 19, Position = UDim2.fromOffset(x, 8), Size = UDim2.new(1, -x - 150, 0, 24), TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, Parent = r })
		label({
			Text = desc, Font = BODY, TextSize = 13, TextColor3 = T.sub,
			Position = UDim2.fromOffset(x, 33), Size = UDim2.new(1, -x - 150, 0, extra and 20 or 34), TextXAlignment = LEFT, TextYAlignment = TOP, TextWrapped = true, Parent = r,
		})
		if extra then
			extra(r, x)
		end
		local b = button({ Text = text, TextSize = 17, BackgroundColor3 = color, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(130, 42), Parent = r })
		if onClick then
			b.Activated:Connect(onClick)
		else
			b.AutoButtonColor = false
		end
	end
	local function upgradeRow(u)
		local text, color, click
		if u.Owned then
			text, color = "✓ Tuyo", T.gray
		elseif u.Lock then
			text, color = "🔒 " .. u.Lock, T.gray
		else
			text, color = "💰 " .. u.Cost, shopData.Coins >= u.Cost and T.green or T.red
			click = function()
				buy("Upgrade", u.Id)
			end
		end
		row(u, nil, u.Desc, text, color, click)
	end
	local function priceOrLock(it, kind)
		if shopData.Level < it.Level then
			return "🔒 Nivel " .. it.Level, T.gray, nil
		end
		return "💰 " .. it.Cost, shopData.Coins >= it.Cost and T.green or T.red, function()
			buy(kind, it.Id)
		end
	end

	if shopTab == "Upgrades" then
		for _, cat in ipairs(shopData.Categories) do
			if cat.Id ~= "Mascotas" then
				header(cat.Name, cat.Desc)
				for _, u in ipairs(shopData.Upgrades) do
					if u.Category == cat.Id then
						upgradeRow(u)
					end
				end
			end
		end
	elseif shopTab == "Pets" then
		header("🐾 Mascotas", ("Following you: %d / %d"):format(shopData.PetsOn, shopData.PetSlots))
		for _, p in ipairs(shopData.Pets) do
			local text, color, click
			if p.Equipped then
				text, color = "🏠 Guardar", T.teal
				click = function()
					buy("Pet", p.Id)
				end
			elseif p.Owned then
				text, color = "🐾 Llevar", T.teal
				click = function()
					buy("Pet", p.Id)
				end
			else
				text, color, click = priceOrLock(p, "Pet")
			end
			row(p, p.Color, p.Desc, text, color, click)
		end
		for _, u in ipairs(shopData.Upgrades) do
			if u.Category == "Mascotas" then
				upgradeRow(u)
			end
		end
	elseif shopTab == "Metas" then
		-- claimable first, then in progress, then finished
		local sorted = table.clone(shopData.Metas)
		local function rank(m)
			return m.Claimable and 0 or (m.Goal and 1 or 2)
		end
		table.sort(sorted, function(a, b)
			if rank(a) ~= rank(b) then
				return rank(a) < rank(b)
			end
			return a.Name < b.Name
		end)
		header("🏆 Metas", "Finish goals, earn coins")
		for _, m in ipairs(sorted) do
			local text, color, click, desc
			if not m.Goal then
				text, color, desc = "✓ Completa", T.gray, ("%s · all %d done!"):format(m.Desc, m.Tiers)
			else
				desc = ("%s: %d / %d  ·  ⭐ %d/%d"):format(m.Desc, math.min(m.Value, m.Goal), m.Goal, m.Tier, m.Tiers)
				if m.Claimable then
					text, color = "Cobrar 💰" .. m.Reward, T.green
					click = function()
						buy("Meta", m.Id)
					end
				else
					text, color = "💰 " .. m.Reward, T.gray
				end
			end
			row(m, nil, desc, text, color, click, m.Goal and function(r, x)
				local bar = new("Frame", { Position = UDim2.fromOffset(x, 56), Size = UDim2.new(1, -x - 150, 0, 8), BackgroundColor3 = Color3.fromRGB(232, 214, 192), Parent = r }, { corner(4) })
				new("Frame", { Size = UDim2.fromScale(math.clamp(m.Value / m.Goal, 0, 1), 1), BackgroundColor3 = T.green, Parent = bar }, { corner(4) })
			end)
		end
	else
		for _, w in ipairs(WEAR) do
			header(w.Title)
			for _, it in ipairs(shopData[w.List] or {}) do
				local text, color, click
				if it.Equipped then
					text, color = "✓ Puesto", T.gray
				elseif it.Owned then
					text, color = it.Id == "None" and "Quitármelo" or "Ponérmelo", T.teal
					click = function()
						buy(w.Kind, it.Id)
					end
				else
					text, color, click = priceOrLock(it, w.Kind)
				end
				row(it, it.Color, it.Desc or (it.Cost == 0 and "Abuela's classic." or w.Desc), text, color, click)
			end
		end
	end
end
for _, t in ipairs(SHOP_TABS) do
	tabButtons[t.Id].Activated:Connect(function()
		shopTab = t.Id
		renderShop()
		list.CanvasPosition = Vector2.zero
	end)
end
shopClose.Activated:Connect(function()
	shop.Visible = false
end)
remote("OpenShop").OnClientEvent:Connect(function(data)
	shopData = data
	-- open where there's something to do
	local counts = tabCounts()
	shopTab = counts.Metas > 0 and counts.Upgrades == 0 and counts.Pets == 0 and "Metas" or (counts.Upgrades == 0 and counts.Pets > 0 and "Pets" or "Upgrades")
	shop.Visible = true
	renderShop()
	list.CanvasPosition = Vector2.zero
end)

-- HUD Tienda button: opens your shop from anywhere, with a badge when you can buy
-- something or claim a meta.
local shopBtn = button({ Text = "🛒 Tienda", TextSize = 20, BackgroundColor3 = T.green, Position = UDim2.fromOffset(12, 150), Size = UDim2.fromOffset(150, 46), Parent = gui })
addScale(shopBtn)
local badge = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = T.red, Visible = false, Parent = shopBtn }, { corner(14), stroke(T.white, 2) })
local badgeLbl = label({ Text = "0", Font = TITLE, TextSize = 16, TextColor3 = T.white, Size = UDim2.fromScale(1, 1), Parent = badge })
shopBtn.Activated:Connect(function()
	if shop.Visible then
		shop.Visible = false
	else
		remote("RequestShop"):FireServer()
	end
end)
local function refreshBadge()
	local n = (player:GetAttribute("ShopReady") or 0) + (player:GetAttribute("MetasReady") or 0)
	badge.Visible = n > 0
	badgeLbl.Text = n > 9 and "9+" or tostring(n)
	shopBtn.Visible = player:GetAttribute("PlotIndex") ~= nil
end
player:GetAttributeChangedSignal("ShopReady"):Connect(refreshBadge)
player:GetAttributeChangedSignal("MetasReady"):Connect(refreshBadge)
player:GetAttributeChangedSignal("PlotIndex"):Connect(refreshBadge)
refreshBadge()
-- a little bounce whenever there's something new to buy
local lastBadge = 0
player:GetAttributeChangedSignal("ShopReady"):Connect(function()
	local n = player:GetAttribute("ShopReady") or 0
	if n > lastBadge then
		badge.Size = UDim2.fromOffset(38, 38)
		TweenService:Create(badge, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(28, 28) }):Play()
	end
	lastBadge = n
end)

----------------------------------------------------------------------
-- Co-op crew requests
----------------------------------------------------------------------
local req = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 132), Size = UDim2.fromOffset(400, 104), BackgroundColor3 = T.cream, Visible = false, Parent = gui }, { corner(14), stroke(T.teal, 3) })
addScale(req)
local reqLbl = label({ Text = "", Font = BOLD, TextSize = 15, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 40), TextWrapped = true, Parent = req })
local yes = button({ Text = "Sí, ¡ayúdame! ✅", TextSize = 16, BackgroundColor3 = T.green, Position = UDim2.fromOffset(14, 56), Size = UDim2.new(0.5, -20, 0, 36), Parent = req })
local no = button({ Text = "Ahora no", TextSize = 16, BackgroundColor3 = T.dark, Position = UDim2.new(0.5, 6, 0, 56), Size = UDim2.new(0.5, -20, 0, 36), Parent = req })
local reqId
local function answer(accept)
	if reqId then
		remote("CrewAnswer"):FireServer(reqId, accept)
	end
	reqId = nil
	req.Visible = false
end
yes.Activated:Connect(function()
	answer(true)
end)
no.Activated:Connect(function()
	answer(false)
end)
remote("CrewRequest").OnClientEvent:Connect(function(id, name)
	reqId = id
	reqLbl.Text = "👥 " .. name .. " wants to help in your kitchen!"
	req.Visible = true
	task.delay(22, function()
		if reqId == id then
			reqId = nil
			req.Visible = false
		end
	end)
end)

----------------------------------------------------------------------
-- Abuela's timed tests
----------------------------------------------------------------------
local chEnd, chMade, chNeeded, chIcon = nil, 0, 0, "🌮"
remote("ChallengeUpdate").OnClientEvent:Connect(function(d)
	if d.State == "Active" then
		chEnd = os.clock() + (d.EndsIn or 0)
		chMade, chNeeded = d.Made or 0, d.Needed or 0
		chIcon = d.Icon or chIcon
		timer.Visible = true
		if d.Title then
			floatText("⏱️ " .. d.Title .. " — GO!", T.yellow, 34, 0.35)
		end
		if d.Message then
			toast("👵 " .. d.Message, "abuela")
		end
	elseif d.State == "Passed" then
		chEnd = nil
		timer.Visible = false
		confetti()
		floatText("¡APROBADO! " .. (d.Title or ""), T.yellow, 40, 0.35)
	else
		chEnd = nil
		timer.Visible = false
	end
end)
RunService.Heartbeat:Connect(function()
	if chEnd then
		local left = math.max(0, chEnd - os.clock())
		timerLbl.Text = ("⏱️ %d:%02d    %s %d/%d"):format(math.floor(left / 60), math.floor(left % 60), chIcon, chMade, chNeeded)
	end
end)

----------------------------------------------------------------------
-- Effects + notifications
----------------------------------------------------------------------
remote("Notify").OnClientEvent:Connect(toast)
remote("Effect").OnClientEvent:Connect(function(kind, data)
	if kind == "LevelUp" then
		floatText("¡NIVEL " .. tostring(data) .. "! ⭐", T.yellow, 46, 0.3)
		confetti()
	elseif kind == "Reward" then
		local s = ("+%d 💰"):format(data.Coins + data.Tip)
		if data.Tip > 0 then
			s ..= ("  (propina +%d)"):format(data.Tip)
		end
		s ..= ("   +%d XP"):format(data.XP)
		floatText(s, T.yellow, 30, 0.45)
	elseif kind == "Bonus" then
		local t = ("+%d 💰"):format(data.Coins)
		if data.XP and data.XP > 0 then
			t ..= ("   +%d XP"):format(data.XP)
		end
		floatText(t .. "  · " .. tostring(data.Text or ""), T.yellow, 28, 0.45)
	elseif kind == "Graduated" then
		confetti()
		floatText("🌮 Chapter 2: Your First Food Stand", T.yellow, 38, 0.3)
	end
end)

----------------------------------------------------------------------
-- Attribute-driven HUD
----------------------------------------------------------------------
local function refreshStats()
	local coins = player:GetAttribute("Coins") or 0
	local lvl = player:GetAttribute("Level") or 1
	local xp, need = player:GetAttribute("XP") or 0, player:GetAttribute("XPNeeded") or 50
	coinsLbl.Text = "💰 " .. coins
	levelLbl.Text = "Nivel " .. lvl
	xpLbl.Text = xp .. " / " .. need .. " XP"
	TweenService:Create(xpFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(math.clamp(xp / need, 0, 1), 1) }):Play()
	if shop.Visible and shopData then
		shopData.Coins, shopData.Level = coins, lvl
		renderShop()
	end
end
for _, a in ipairs({ "Coins", "XP", "Level", "XPNeeded" }) do
	player:GetAttributeChangedSignal(a):Connect(refreshStats)
end
refreshStats()

local function refreshObjective()
	objLbl.Text = player:GetAttribute("Objective") or "Loading Abuela's kitchen..."
end
player:GetAttributeChangedSignal("Objective"):Connect(refreshObjective)
refreshObjective()

local function refreshHand()
	local t = player:GetAttribute("HandText")
	hand.Visible = t ~= nil and t ~= ""
	handLbl.Text = t or ""
end
player:GetAttributeChangedSignal("HandText"):Connect(refreshHand)
refreshHand()

local function refreshCrew()
	local o = player:GetAttribute("CrewOf")
	crew.Visible = o ~= nil
	crewLbl.Text = o and ("👥 Helping in " .. o .. "'s kitchen") or ""
end
player:GetAttributeChangedSignal("CrewOf"):Connect(refreshCrew)
refreshCrew()

-- Hide the "Ask to help" prompt on your own gate.
local function hideOwnGatePrompt()
	local idx = player:GetAttribute("PlotIndex")
	if not idx then
		return
	end
	local plot = workspace:WaitForChild("Plots"):WaitForChild("Plot" .. idx, 10)
	local gate = plot and plot:WaitForChild("Gate", 10)
	local pr = gate and gate:WaitForChild("CrewPrompt", 10)
	if pr then
		pr.Enabled = false
		pr:GetPropertyChangedSignal("Enabled"):Connect(function()
			if pr.Enabled then
				pr.Enabled = false
			end
		end)
	end
end
player:GetAttributeChangedSignal("PlotIndex"):Connect(hideOwnGatePrompt)
task.spawn(hideOwnGatePrompt)

-- Fade house roofs while you're inside so the third-person camera can see.
local fadeParts, zones = {}, {}
task.spawn(function()
	local plots = workspace:WaitForChild("Plots")
	for _, plot in ipairs(plots:GetChildren()) do
		local zone = plot:WaitForChild("HouseZone", 10)
		if zone then
			table.insert(zones, zone)
		end
	end
	for _, d in ipairs(plots:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("FadeInside") then
			table.insert(fadeParts, d)
		end
	end
end)
local wasInside = false
RunService.Heartbeat:Connect(function()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local inside = false
	if root then
		for _, z in ipairs(zones) do
			local p = z.CFrame:PointToObjectSpace(root.Position)
			local h = z.Size / 2
			if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y + 3 and math.abs(p.Z) <= h.Z then
				inside = true
				break
			end
		end
	end
	if inside ~= wasInside then
		wasInside = inside
		for _, part in ipairs(fadeParts) do
			part.LocalTransparencyModifier = inside and 0.85 or 0
		end
	end
end)

-- Pets: hop while you walk, bob gently when they fly. The server places each pet's
-- target attachment (PetSlot_*) on your root; this client simulates your pets, so
-- moving the target here moves them for everyone.
RunService.Heartbeat:Connect(function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local t = os.clock()
	local moving = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude > 2
	for _, a in ipairs(root:GetChildren()) do
		local base = a:IsA("Attachment") and a:GetAttribute("BaseY")
		if base then
			local phase = #a.Name -- pets out of step with each other
			local dy
			if a:GetAttribute("Flies") then
				dy = math.sin(t * 2.2 + phase) * 0.35
			elseif moving then
				dy = math.abs(math.sin(t * 9 + phase)) * 0.45
			else
				dy = 0
			end
			a.Position = Vector3.new(a.Position.X, base + dy, a.Position.Z)
		end
	end
end)
