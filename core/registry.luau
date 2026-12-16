-- Newsoyes Hub | Scalable Multi-Game Registry (รองรับ 100+ เกม)
-- วิธีเพิ่มเกมใหม่ในอนาคต:
--   1. สร้างไฟล์ games/<game_id>.luau ที่ return { Init = function(ctx) ... end }
--   2. เพิ่ม 1 รายการในตาราง GAMES ด้านล่างนี้
--   3. รัน python build.py เพื่อรวมไฟล์ dist/NewsoyesHub.luau

type GameEntry = {
	id: string,
	name: string,
	subtitle: string,
	category: string,
	universeId: number?,
	placeIds: { number },
	module: string,
	version: string,
	status: string,
	icon: string,
	tags: { string },
	featuresCount: number,
}

local Registry = {}

local GAMES: { GameEntry } = {
	{
		id = "operation_zday",
		name = "Operation Z-Day",
		subtitle = "HQ Gym + Free Rush + Implants Reforge Suite + Xmas Tree Daily + Meta Loadout + Auto-Daily + 360° Kiting & Combat",
		category = "Shooter / Simulator",
		universeId = 10774046818,
		placeIds = {
			137591092988284, -- HQ / Lobby / Gym
			83114359505103,  -- Missions / Raids / Gauntlet / Conquest
		},
		module = "games/operation_zday",
		version = "3.8.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "zday", "zombie", "shooter", "gym", "rebirth", "aimbot", "esp", "operation", "dodge", "reload", "autofarm", "autoquest", "nospread", "melee", "conquest", "trials", "autoclear", "blink", "xmas", "rapidfire", "fullauto", "overdrive", "daily", "routine", "loadout", "raid", "kiting", "gauntlet", "implants", "reforge", "guild", "rush", "revive", "crates", "slaybells", "weekend", "diagnostics" },
		featuresCount = 102,
	},
	{
		id = "voxel_wars",
		name = "Voxel Wars",
		subtitle = "Aim Lock + Bullet Drop + No-Recoil + Auto-Fire/ADS/Reload + Auto-Walk Bot + Auto Lobby Team + Players/Bots ESP + Radar",
		category = "Shooter / PvP",
		universeId = 10773416193,
		placeIds = { 78884249003161 },
		module = "games/voxel_wars",
		version = "3.8.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "voxel", "wars", "shooter", "pvp", "esp", "players", "bots", "visuals", "aimbot", "aimlock", "triggerbot", "autofire", "autoreload", "autoads", "norecoil", "hitbox", "chams", "skeleton", "radar", "autowalk", "autobot", "autoteam", "lobby", "autofarm" },
		featuresCount = 66,
	},
	{
		id = "universal",
		name = "Universal Hub",
		subtitle = "Movement, ESP, Visuals, Anti-AFK & Server Tools (Any Game)",
		category = "Universal",
		universeId = nil,
		placeIds = {},
		module = "games/universal",
		version = "3.8.0",
		status = "Universal",
		icon = "globe",
		tags = { "universal", "all", "any", "fly", "speed", "esp", "afk", "fps" },
		featuresCount = 20,
	},
}

function Registry.GetAll(): { GameEntry }
	return GAMES
end

function Registry.GetById(id: string): GameEntry?
	for _, entry in ipairs(GAMES) do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

function Registry.DetectCurrentGame(): GameEntry?
	local currentUniverse = game.GameId
	local currentPlace = game.PlaceId

	for _, entry in ipairs(GAMES) do
		if entry.id ~= "universal" then
			if entry.universeId and entry.universeId == currentUniverse then
				return entry
			end
			for _, pid in ipairs(entry.placeIds) do
				if pid == currentPlace then
					return entry
				end
			end
		end
	end
	return nil
end

function Registry.Search(query: string?): { GameEntry }
	local trimmed = (string.gsub(query or "", "^%s*(.-)%s*$", "%1"))
	local q = string.lower(trimmed)
	if q == "" then
		return GAMES
	end

	local results: { GameEntry } = {}
	for _, entry in ipairs(GAMES) do
		local haystack = string.lower(entry.name .. " " .. entry.id .. " " .. entry.category .. " " .. entry.subtitle)
		local matched = string.find(haystack, q, 1, true) ~= nil
		if not matched then
			for _, tag in ipairs(entry.tags) do
				if string.find(string.lower(tag), q, 1, true) ~= nil then
					matched = true
					break
				end
			end
		end
		if matched then
			table.insert(results, entry)
		end
	end
	return results
end

return Registry
