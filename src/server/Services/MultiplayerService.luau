-- MultiplayerService: friends (or anyone the owner accepts) can join a kitchen crew
-- to cook and serve. The owner keeps ownership; helpers earn their own rewards.
local HttpService = game:GetService("HttpService")

local M = {}
local S
local pending = {} -- requestId -> { From, Plot, Owner }
local crewOf = {} -- player -> plot

function M.Init(registry)
	S = registry
	for _, plot in pairs(S.RestaurantService.Plots) do
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "CrewPrompt"
		pr.ActionText = "Ask to help"
		pr.ObjectText = "Kitchen"
		pr.MaxActivationDistance = 10
		pr.RequiresLineOfSight = false
		pr.HoldDuration = 0.3
		pr.Enabled = false
		pr.Parent = plot.Model.Gate
		pr.Triggered:Connect(function(p)
			M.Request(p, plot)
		end)
	end
	S.Net.Get("CrewAnswer").OnServerEvent:Connect(function(owner, id, accept)
		local req = type(id) == "string" and pending[id]
		if not req or req.Owner ~= owner then
			return
		end
		pending[id] = nil
		if accept == true and req.From.Parent and req.Plot.Owner == owner then
			M.Join(req.From, req.Plot)
		elseif req.From.Parent then
			S.Net.Notify(req.From, owner.DisplayName .. " said not right now.", "warn")
		end
	end)
	S.Net.Get("LeaveCrew").OnServerEvent:Connect(function(p)
		M.Leave(p, true)
	end)
end

function M.OnPlotClaimed(plot)
	local pr = plot.Model.Gate:FindFirstChild("CrewPrompt")
	if pr then
		pr.ObjectText = plot.Owner.DisplayName .. "'s kitchen"
		pr.Enabled = true
	end
end

function M.Request(player, plot)
	if not plot.Owner then
		return
	end
	if plot.Owner == player then
		S.Net.Notify(player, "This is your kitchen! Friends can ask to help at your gate.")
		return
	end
	if plot.Crew[player] then
		S.Net.Notify(player, "You're already helping here.")
		return
	end
	local isFriend = false
	pcall(function()
		isFriend = player:IsFriendsWith(plot.Owner.UserId)
	end)
	if isFriend then
		M.Join(player, plot)
		return
	end
	for _, req in pairs(pending) do
		if req.From == player and req.Plot == plot then
			S.Net.Notify(player, "Request already sent — waiting for an answer.")
			return
		end
	end
	local id = HttpService:GenerateGUID(false)
	pending[id] = { From = player, Plot = plot, Owner = plot.Owner }
	S.Net.Fire("CrewRequest", plot.Owner, id, player.DisplayName)
	S.Net.Notify(player, "Asked " .. plot.Owner.DisplayName .. " if you can help. Waiting for an answer...")
	task.delay(25, function()
		if pending[id] then
			pending[id] = nil
			S.Net.Notify(player, "No answer this time. Try again later!", "warn")
		end
	end)
end

function M.Join(player, plot)
	M.Leave(player, false)
	plot.Crew[player] = true
	crewOf[player] = plot
	player:SetAttribute("CrewOf", plot.Owner.DisplayName)
	S.Net.Notify(player, "You're helping in " .. plot.Owner.DisplayName .. "'s kitchen! Co-op orders earn extra tips. 👥", "success")
	S.Net.Notify(plot.Owner, player.DisplayName .. " joined your kitchen crew! 👥", "success")
end

function M.Leave(player, announce)
	local plot = crewOf[player]
	if not plot then
		return
	end
	plot.Crew[player] = nil
	crewOf[player] = nil
	player:SetAttribute("CrewOf", nil)
	S.CookingService.ReturnToKitchen(player) -- food stays with the kitchen it was made in
	if announce then
		S.Net.Notify(player, "You left the crew.")
		if plot.Owner then
			S.Net.Notify(plot.Owner, player.DisplayName .. " left your crew.")
		end
	end
end

function M.Disband(plot)
	for p in pairs(plot.Crew) do
		crewOf[p] = nil
		p:SetAttribute("CrewOf", nil)
		S.CookingService.ReturnToKitchen(p)
		S.Net.Notify(p, "The kitchen's owner left, so the crew closed.", "warn")
	end
	plot.Crew = {}
	local pr = plot.Model.Gate:FindFirstChild("CrewPrompt")
	if pr then
		pr.Enabled = false
	end
end

function M.OnPlayerRemoving(player)
	M.Leave(player, false)
	for id, req in pairs(pending) do
		if req.From == player or req.Owner == player then
			pending[id] = nil
		end
	end
end

return M
