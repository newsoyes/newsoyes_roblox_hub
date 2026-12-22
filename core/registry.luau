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
		version = "3.11.0",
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
		version = "3.11.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "voxel", "wars", "shooter", "pvp", "esp", "players", "bots", "visuals", "aimbot", "aimlock", "triggerbot", "autofire", "autoreload", "autoads", "norecoil", "hitbox", "chams", "skeleton", "radar", "autowalk", "autobot", "autoteam", "lobby", "autofarm" },
		featuresCount = 66,
	},
	{
		id = "fbi_raid_defense",
		name = "FBI Raid Defense",
		subtitle = "Priority Player Lock + Aim Lock (NPC/Zombie/Juggernaut/Krampus/Drone) + Gun Overdrive + Auto-Heal/Claim/Bot + ESP/Radar",
		category = "Shooter / Defense",
		universeId = 10777898685,
		placeIds = { 99574895096922 },
		module = "games/fbi_raid_defense",
		version = "3.11.0",
		status = "Supported",
		icon = "shield",
		tags = { "fbi", "raid", "defense", "shooter", "npc", "zombie", "juggernaut", "krampus", "boss", "priority", "target", "aimbot", "esp", "norecoil", "nospread", "autofire", "autobot", "autoheal", "autoclaim", "hitbox", "pickup", "plates", "radar" },
		featuresCount = 72,
	},
	{
		id = "survival_games",
		name = "Survival Games",
		subtitle = "Aim Lock + Kill Aura + Auto-Eat + Auto-Loot Chests/Pickups + Auto-Forage + Loot/Hunt Bot + Enemy/Chest/Trap ESP + 2D Radar",
		category = "Battle Royale / Survival",
		universeId = 10777148863,
		placeIds = {
			113891000465384, -- Arena
			124321724131587, -- Lobby
		},
		module = "games/survival_games",
		version = "3.11.0",
		status = "Supported",
		icon = "swords",
		tags = { "survival", "games", "sg", "br", "battle", "royale", "hollowmere", "dustwater", "rootfall", "aimbot", "killaura", "autoloot", "chest", "esp", "radar", "autoeat", "bot", "trap" },
		featuresCount = 42,
	},
	{
		id = "spin_and_hide",
		name = "Spin and Hide",
		subtitle = "Role-Aware Hard Sticky Aim Lock + Auto-Assassinate/Melee + Auto-Dodge Shooter + Floor Gun ESP + 8-Corner Role ESP/Radar + Auto Rewards",
		category = "Hide & Seek / Shooter",
		universeId = 10775439496,
		placeIds = { 122378709558996 },
		module = "games/spin_and_hide",
		version = "3.11.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "spin", "hide", "shooter", "survivor", "seeker", "hider", "aimbot", "esp", "chams", "radar", "assassinate", "dodge", "floorguns", "obby", "rewards" },
		featuresCount = 38,
	},
	{
		id = "dropzone_br",
		name = "Dropzone Battle Royale",
		subtitle = "AC-Safe Vehicle Driver Lock + Ballistics Lead + Smart Weapon/Attach/Crate Auto-Loot + No-Sway/Full-Auto + 360° Threat/Hit HUD + Zone Radar + Presets/Palettes",
		category = "Battle Royale / Shooter",
		universeId = 10769850944,
		placeIds = {
			97410220632721,  -- Lobby
			116409709288055, -- KOBALT (Match)
			120106997279538, -- Deathmatch (WAREHOUSE)
		},
		module = "games/dropzone_br",
		version = "3.11.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "dropzone", "kobalt", "battle", "royale", "br", "pubg", "deathmatch", "warehouse", "shooter", "ballistics", "aimbot", "aimlock", "vehicle", "driver", "recoil", "spread", "nosway", "triggerbot", "esp", "radar", "loot", "autoweapon", "attach", "airdrop", "crates", "vehicles", "socks", "christmas", "zone", "autoheal", "autoloot", "autorevive", "autorefuel", "doors", "presets" },
		featuresCount = 78,
	},
	{
		id = "island_arena",
		name = "Island Arena",
		subtitle = "Island Arena Pro Script by Team Newsoyes",
		category = "Survival / PvP Arena",
		universeId = 7209131331,
		placeIds = { 72238253016204 },
		module = "games/island_arena",
		version = "1.0.0",
		status = "Supported",
		icon = "gamepad-2",
		tags = { "island_arena", "island", "arena" },
		featuresCount = 20,
	},
	{
		id = "hood_rivals",
		name = "Hood Rivals",
		subtitle = "Hood Rivals Pro Script by Team Newsoyes",
		category = "Shooter / PvP",
		universeId = 10648640958,
		placeIds = { 77463332823746 },
		module = "games/hood_rivals",
		version = "1.0.0",
		status = "Supported",
		icon = "gamepad-2",
		tags = { "hood_rivals", "hood", "rivals" },
		featuresCount = 20,
	},
	{
		id = "anime_pixel_legends",
		name = "Anime Pixel Legends",
		subtitle = "Anime Pixel Legends Pro Script by Team Newsoyes",
		category = "Anime / RPG",
		universeId = 10774764208,
		placeIds = { 127888232241302 },
		module = "games/anime_pixel_legends",
		version = "1.0.0",
		status = "Supported",
		icon = "gamepad-2",
		tags = { "anime_pixel_legends", "anime", "pixel", "legends" },
		featuresCount = 20,
	},
	{
		id = "universal",
		name = "Universal Hub",
		subtitle = "Movement, ESP, Visuals, Anti-AFK & Server Tools (Any Game)",
		category = "Universal",
		universeId = nil,
		placeIds = {},
		module = "games/universal",
		version = "3.11.0",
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
