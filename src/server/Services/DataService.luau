-- DataService: loads, caches and saves player progress.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))

local DataService = {}
local S
local store
local cache = {}
local noSave = {}

local DEFAULT = {
	version = 1,
	coins = 0,
	xp = 0,
	level = 1,
	-- Chapter 1 progress, by stable lesson Id (Config.Lessons[i].Id)
	met = false, -- talked to Abuela the first time
	lesson = "", -- lesson Id in progress ("" = none)
	lessonPhase = "practice", -- "practice" | "prove"
	graduated = false, -- finished Chapter 1: running your own stand
	recipes = {}, -- [recipeId] = true once learned
	mastery = {}, -- [recipeId] = good dishes cooked (Cooking/Mastery.luau)
	cookMode = "Beginner", -- chosen difficulty / quick mode (Mastery.Modes)
	upgrades = {},
	aprons = { Rojo = true },
	apron = "Rojo",
	hats = { None = true },
	hat = "None",
	jerseys = { None = true },
	jersey = "None",
	pets = {}, -- [petId] = true once adopted (Config.Pets)
	petsOn = {}, -- pet Ids following you, at most Config.PetSlots (+1 with CasitaMascotas)
	metas = {}, -- [metaId] = tiers claimed (Config.Metas)
	tasted = "", -- lesson Id whose practice dish Abuela already paid for
	stats = { served = 0, cooked = 0, perfect = 0, critics = 0, families = 0, jar = 0 },
}

local function copy(t)
	if type(t) ~= "table" then
		return t
	end
	local n = {}
	for k, v in pairs(t) do
		n[k] = copy(v)
	end
	return n
end

local function reconcile(data, template)
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = copy(v)
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
	return data
end

local function key(player)
	return "player_" .. player.UserId
end

function DataService.Init(registry)
	S = registry
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore("AbuelasKitchen_v1")
	end)
	if ok then
		store = res
	else
		warn("[DataService] DataStore unavailable: " .. tostring(res))
	end
end

function DataService.Load(player)
	local data, failed = nil, true
	if store then
		for attempt = 1, 3 do
			local ok, res = pcall(function()
				return store:GetAsync(key(player))
			end)
			if ok then
				data, failed = res, false
				break
			end
			warn(("[DataService] Load failed for %s (attempt %d): %s"):format(player.Name, attempt, tostring(res)))
			local msg = tostring(res)
			if msg:find("Studio") or msg:find("403") or msg:find("forbidden") then
				break
			end
			task.wait(1)
		end
	end
	if failed then
		-- Never overwrite real saves with defaults after a failed load.
		noSave[player] = true
		task.delay(3, function()
			S.Net.Notify(player, "Progress can't be saved right now (DataStore unavailable). You can still play!", "warn")
		end)
	end
	data = type(data) == "table" and data or {}
	DataService.UpgradeLegacy(data)
	data = reconcile(data, DEFAULT)
	cache[player] = data
	return data
end

-- Saves from before lesson Ids kept Chapter 1 progress as an index, data.tutorial
-- (0 = meet Abuela, 1-3 = lesson, 4+ = graduated). Read it once into met / lesson /
-- graduated. data.tutorial itself is left untouched.
function DataService.UpgradeLegacy(data)
	if data.met ~= nil or type(data.tutorial) ~= "number" then
		return
	end
	local t = data.tutorial
	data.met = t >= 1
	data.graduated = t >= 4
	data.lesson = Config.LegacyLessonOrder[t] or ""
end

function DataService.Get(player)
	return cache[player]
end

function DataService.Save(player)
	local data = cache[player]
	if not data or not store or noSave[player] then
		return false
	end
	local ok, err = pcall(function()
		store:UpdateAsync(key(player), function()
			return data
		end)
	end)
	if not ok then
		warn("[DataService] Save failed for " .. player.Name .. ": " .. tostring(err))
	end
	return ok
end

function DataService.Release(player)
	DataService.Save(player)
	cache[player] = nil
	noSave[player] = nil
end

function DataService.Start()
	task.spawn(function()
		while true do
			task.wait(90)
			for _, p in ipairs(Players:GetPlayers()) do
				task.spawn(DataService.Save, p)
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for _, p in ipairs(Players:GetPlayers()) do
			pending += 1
			task.spawn(function()
				DataService.Save(p)
				pending -= 1
			end)
		end
		local t = os.clock()
		while pending > 0 and os.clock() - t < 20 do
			task.wait(0.1)
		end
	end)
end

return DataService
