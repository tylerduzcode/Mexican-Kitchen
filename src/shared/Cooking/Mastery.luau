-- Mastery: every good dish (quality >= SuccessQuality, not ruined) counts toward that
-- recipe. More mastery unlocks harder difficulty tiers (better pay) and, at the top, an
-- optional quick mode that skips skill minigames for a fixed, never-perfect score.
-- Minigames are never removed automatically: the player picks the mode, Beginner is
-- the default, and lessons and Abuela's tests always use Beginner.
local M = {}

M.SuccessQuality = 60

M.Modes = {
	{ Id = "Beginner", Name = "Principiante", Icon = "🌱", Needs = 0, Width = 1, Speed = 1, Rate = 1, Reward = 1 },
	{ Id = "Intermediate", Name = "Intermedio", Icon = "🔥", Needs = 10, Width = 0.8, Speed = 1.15, Rate = 1.1, Reward = 1.1 },
	{ Id = "Expert", Name = "Experto", Icon = "🌶️", Needs = 25, Width = 0.65, Speed = 1.3, Rate = 1.2, Reward = 1.25 },
	-- Quick: skill stages are done for you at QuickScore. Picks (orders) still matter.
	{ Id = "Quick", Name = "Rápido", Icon = "⚡", Needs = 25, Quick = true, QuickScore = 80, Reward = 1 },
}
M.ById = {}
for i, m in ipairs(M.Modes) do
	m.Order = i
	M.ById[m.Id] = m
end
M.Default = "Beginner"

function M.Count(data, recipeId)
	return (data and data.mastery and data.mastery[recipeId]) or 0
end

function M.IsUnlocked(data, recipeId, modeId)
	local mode = M.ById[modeId]
	return mode ~= nil and M.Count(data, recipeId) >= mode.Needs
end

-- The mode actually used: the wanted one if unlocked, else the best unlocked difficulty
-- tier below it (quick mode falls back to Beginner).
function M.Resolve(data, recipeId, wanted, forceBeginner)
	if forceBeginner then
		return M.ById.Beginner
	end
	local want = M.ById[wanted or ""] or M.ById[M.Default]
	if M.IsUnlocked(data, recipeId, want.Id) then
		return want
	end
	if want.Quick then
		return M.ById.Beginner
	end
	local best = M.ById.Beginner
	for _, m in ipairs(M.Modes) do
		if not m.Quick and m.Order <= want.Order and M.IsUnlocked(data, recipeId, m.Id) then
			best = m
		end
	end
	return best
end

-- For the picker: count, and how many more dishes until the next locked mode.
function M.Progress(data, recipeId)
	local n = M.Count(data, recipeId)
	local nextNeeds
	for _, m in ipairs(M.Modes) do
		if n < m.Needs and (not nextNeeds or m.Needs < nextNeeds) then
			nextNeeds = m.Needs
		end
	end
	return n, nextNeeds
end

return M
