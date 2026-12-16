-- ============================================================
--  Newsoyes Hub v3.8 | Operation Z-Day (Deep Pro Flagship Suite)
--  Team: Newsoyes
--  Supports BOTH HQ (137591092988284) & Missions (83114359505103)
--  Includes: Implants Full Manager + Smart Reforge AI,
--  Free +10x Strength Rush + Double Weekend Tracker + Heavy Weights,
--  Xmas Tree Daily Gift (+50 Bells + 5k Cr) + Mythic Crate Decoder,
--  Auto Self-Revive (Free/Stock Only), Guild & Event Track Auto,
--  Auto-Daily Routine, Smart Quest/Meta Loadout, Conquest/Raid,
--  Smart Kiting 360°, Rapid Fire Overdrive, Instant Blink-Collect,
--  Smart Aimed Abilities/Gadgets, Closest 360° Aimbot, ESP & Self-Check
-- ============================================================

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local OperationZDay = {}

local FARM_MISSION_CHOICES = {
	"IRONGATE (Wave Defense)",
	"DEADWELL (Wave Defense)",
	"WHITEOUT (Demolition)",
	"MELTDOWN (Demolition)",
	"ERUPTION (Escape)",
	"CRADLE (Daily Boss)",
	"THE GAUNTLET (Survival)",
}

local FARM_MISSION_KEY_BY_LABEL: { [string]: string } = {
	["IRONGATE (Wave Defense)"] = "Bunker",
	["DEADWELL (Wave Defense)"] = "Oilfield",
	["WHITEOUT (Demolition)"] = "Pass",
	["MELTDOWN (Demolition)"] = "Lab",
	["ERUPTION (Escape)"] = "Island",
	["CRADLE (Daily Boss)"] = "Cradle",
	["THE GAUNTLET (Survival)"] = "Stadium",
}

local FARM_DIFFICULTY_CHOICES = {
	"Normal (1)",
	"Hard (2)",
	"Nightmare (3)",
	"Extinction (4)",
}

local FARM_DIFFICULTY_NUM: { [string]: number } = {
	["Normal (1)"] = 1,
	["Hard (2)"] = 2,
	["Nightmare (3)"] = 3,
	["Extinction (4)"] = 4,
}

local FARM_MODE_DAILY_ROUTINE = "Auto-Daily Routine (กิจวัตรรายวันครบวงจร)"
local FARM_MODE_CLEAR_ALL = "Auto-Clear All (ไล่เคลียร์ทุกด่านที่ยังไม่ผ่าน)"
local FARM_MODE_CONQUEST = "Conquest War Auto-Push (ลงสงครามพื้นที่เปิด)"
local FARM_MODE_DAILY_RAID = "Daily Raid Auto-Farm (ลง Raid ประจำวัน)"
local FARM_MODE_REPEAT = "Repeat Mission (ฟาร์มด่านที่เลือกวนซ้ำ)"
local FARM_MODE_QUEST = "Auto-Quest & Farm (ทำเควสยิม + ด่านอัตโนมัติ)"

local FARM_MODE_CHOICES = {
	FARM_MODE_DAILY_ROUTINE,
	FARM_MODE_CLEAR_ALL,
	FARM_MODE_CONQUEST,
	FARM_MODE_DAILY_RAID,
	FARM_MODE_REPEAT,
	FARM_MODE_QUEST,
}

local DAILY_AFTER_CLEAR_ALL = "Auto-Clear All (ไล่เคลียร์ทุกด่านที่ยังไม่ผ่าน)"
local DAILY_AFTER_GYM_AFK = "Gym AFK (วาร์ปขึ้นเสื่อ Gym + Auto Click/Rebirth)"
local DAILY_AFTER_CONQUEST = "Conquest War Auto-Push (ช่วยดันพื้นที่สงคราม)"
local DAILY_AFTER_REPEAT = "Repeat Mission (ฟาร์มด่านที่เลือกวนซ้ำ)"
local DAILY_AFTER_STOP = "Stop & Notify (หยุดรอที่ HQ)"

local DAILY_AFTER_CHOICES = {
	DAILY_AFTER_CLEAR_ALL,
	DAILY_AFTER_GYM_AFK,
	DAILY_AFTER_CONQUEST,
	DAILY_AFTER_REPEAT,
	DAILY_AFTER_STOP,
}

local DAILY_CRADLE_DIFF_CHOICES = {
	"Normal (1)",
	"Hard (2)",
	"Nightmare (3)",
	"Extinction (4)",
	"Auto Highest Unlocked",
}

local DAILY_EXT_MAP_CHOICES = {
	"Auto Best Unlocked",
	"ERUPTION (Island)",
	"WHITEOUT (Pass)",
	"IRONGATE (Bunker)",
	"DEADWELL (Oilfield)",
	"MELTDOWN (Lab)",
	"CRADLE (Cradle)",
}

local DAILY_EXT_MAP_KEY: { [string]: string } = {
	["ERUPTION (Island)"] = "Island",
	["WHITEOUT (Pass)"] = "Pass",
	["IRONGATE (Bunker)"] = "Bunker",
	["DEADWELL (Oilfield)"] = "Oilfield",
	["MELTDOWN (Lab)"] = "Lab",
	["CRADLE (Cradle)"] = "Cradle",
}

local CONQUEST_SECTOR_AUTO = "Auto Best (Invaded → Open → Vault < 3)"
local CONQUEST_SECTOR_OPEN = "Open Only (พื้นที่เปิดอยู่เท่านั้น)"
local CONQUEST_SECTOR_ANY = "Any Playable (รวมพื้นที่ปลดปล่อยแล้ว)"

local CONQUEST_SECTOR_MODES = {
	CONQUEST_SECTOR_AUTO,
	CONQUEST_SECTOR_OPEN,
	CONQUEST_SECTOR_ANY,
}

local CONQUEST_DIFF_EXT = "Extinction (4 • +3 Push)"
local CONQUEST_DIFF_NM = "Nightmare (3 • +1 Push)"

local CONQUEST_DIFF_CHOICES = {
	CONQUEST_DIFF_EXT,
	CONQUEST_DIFF_NM,
}

local DAILY_RAID_BOTH = "Auto Both (Nightmare → Extinction)"
local DAILY_RAID_NM = "Nightmare Only (3)"
local DAILY_RAID_EXT = "Extinction Only (4)"

local DAILY_RAID_TARGET_CHOICES = {
	DAILY_RAID_BOTH,
	DAILY_RAID_NM,
	DAILY_RAID_EXT,
}

local KITE_ORBIT_SMART = "Smart 360° Orbital (วนหลบ + หนีมุมอับ)"
local KITE_ORBIT_RETREAT = "Pure Retreat (ถอยห่างอย่างเดียว)"
local KITE_ORBIT_TIGHT = "Tight Objective Kite (วนรอบจุดภารกิจ)"

local KITE_ORBIT_MODES = {
	KITE_ORBIT_SMART,
	KITE_ORBIT_RETREAT,
	KITE_ORBIT_TIGHT,
}

local QUEST_WEAPON_CLASS_BY_STAT: { [string]: string } = {
	KillsRifle = "Rifle",
	KillsSMG = "SMG",
	KillsShotgun = "Shotgun",
	KillsLMG = "LMG",
	KillsSniper = "Sniper",
}

local QUEST_GUN_MAX_STARS_BY_STAT: { [string]: number } = {
	KillsGunUpTo2 = 2,
	KillsGunUpTo3 = 3,
}

local QUEST_OP_MAX_STARS_BY_STAT: { [string]: number } = {
	ExtractsOpUpTo1 = 1,
	ExtractsOpUpTo2 = 2,
	ExtractsOpUpTo3 = 3,
}

local AUTO_CLEAR_MAX_DIFF_CHOICES = {
	"Normal เท่านั้น (1)",
	"ถึง Hard (1-2)",
	"ถึง Nightmare (1-3)",
	"ถึง Extinction (ครบทุกระดับ 1-4)",
}

local AUTO_CLEAR_MAX_DIFF_NUM: { [string]: number } = {
	["Normal เท่านั้น (1)"] = 1,
	["ถึง Hard (1-2)"] = 2,
	["ถึง Nightmare (1-3)"] = 3,
	["ถึง Extinction (ครบทุกระดับ 1-4)"] = 4,
}

local DIFF_SHORT_BADGE = { "N", "H", "NM", "EX" }

local ACTIVE_CODES = {
	"HAPPYHOLIDAYS",
	"ILIKEZOMBIES",
	"70KEVENT",
}

local CRATE_TIERS = { "Standard", "Military", "Prototype", "Mutagen", "Mythic" }

local IMPLANT_PRESET_BALANCED = "Balanced DPS (Boss & Wave)"
local IMPLANT_PRESET_BOSS = "Pure Boss / Headshot DPS"
local IMPLANT_PRESET_AOE = "Wave Clear / AoE Swarm"
local IMPLANT_PRESET_TANK = "Survival / Tank (Wave 40+)"

local IMPLANT_PRESET_CHOICES = {
	IMPLANT_PRESET_BALANCED,
	IMPLANT_PRESET_BOSS,
	IMPLANT_PRESET_AOE,
	IMPLANT_PRESET_TANK,
}

local IMPLANT_SCRAP_EPIC = "Epic Only (Tier 3)"
local IMPLANT_SCRAP_EPIC_LOW_LEG = "Epic + Low Legendary (T3 + Weak T4)"

local IMPLANT_SCRAP_CHOICES = {
	IMPLANT_SCRAP_EPIC,
	IMPLANT_SCRAP_EPIC_LOW_LEG,
}

local IMPLANT_LOCK_MYTHIC = "Mythic Only (Tier 5)"
local IMPLANT_LOCK_LEG_MYTHIC = "Legendary & Mythic (Tier 4-5)"

local IMPLANT_LOCK_CHOICES = {
	IMPLANT_LOCK_MYTHIC,
	IMPLANT_LOCK_LEG_MYTHIC,
}

local RUSH_MODE_ONLY_CURLING = "เฉพาะตอนยกเวทบนเสื่อ (ไม่เสียบัฟเปล่า)"
local RUSH_MODE_AUTO_MAT = "วาร์ปขึ้นเสื่อ + กดรับ Rush อัตโนมัติ (HQ)"
local RUSH_MODE_IMMEDIATE = "กดรับทันทีเมื่ออยู่ HQ"

local RUSH_MODE_CHOICES = {
	RUSH_MODE_ONLY_CURLING,
	RUSH_MODE_AUTO_MAT,
	RUSH_MODE_IMMEDIATE,
}

local SKILL_PRESETS: { [string]: { string } } = {
	["Gym & Farm"] = {
		"Conditioning", "Bounty", "PowerClicks", "GymRat", "MuscleMemory", "Scholar", "Payday",
		"Reroll", "TreasureHunter", "DoubleDraft", "Lucky",
	},
	["Full DPS"] = {
		"Conditioning", "Firepower", "HairTrigger", "QuickHands", "Deadeye", "DeepMags",
		"GiantSlayer", "FirstStrike", "FragRounds", "MetalJacket", "Executioner", "Rampage",
	},
	["Survival & Tank"] = {
		"Conditioning", "Toughness", "SecondWind", "IronSkin", "TitanFrame", "Recovery",
		"Painkillers", "Siphon", "Vampire", "BlastGuard", "HardShell", "FirstAid",
	},
	["Tactics & Abilities"] = {
		"Conditioning", "Amplifier", "Focus", "Overdrive", "Bloodrush", "FleetFoot",
		"Momentum", "Volatile", "Gadgeteer", "Reflex", "Stockpile", "StaticField",
	},
	["Auto Any Open"] = {},
}

local HIGH_VALUE_UPGRADE_CARDS: { [string]: number } = {
	Damage = 18,
	Headshot = 15,
	FireRate = 14,
	Magazine = 12,
	Leech = 11,
	Reload = 10,
	Pierce = 10,
}

-- Precomputed 16 evenly spaced horizontal directions for Auto-Walk / Safe-Zone steering
local DODGE_DIRS: { Vector3 } = {}
for i = 0, 15 do
	local ang = (i / 16) * math.pi * 2
	table.insert(DODGE_DIRS, Vector3.new(math.cos(ang), 0, math.sin(ang)))
end

-- Precomputed 32 evenly spaced 360° directions (every 11.25°) for High-Precision Smart Kiting 360°
local KITE_DIRS_32: { Vector3 } = {}
for i = 0, 31 do
	local ang = (i / 32) * math.pi * 2
	table.insert(KITE_DIRS_32, Vector3.new(math.cos(ang), 0, math.sin(ang)))
end

local DANGER_COLORS: { [string]: Color3 } = {
	Acid = Color3.fromRGB(140, 255, 70),
	Sludge = Color3.fromRGB(170, 235, 50),
	Pool = Color3.fromRGB(110, 255, 110),
	Shell = Color3.fromRGB(255, 120, 48),
	Blast = Color3.fromRGB(255, 70, 56),
	Rock = Color3.fromRGB(255, 190, 110),
	Pounce = Color3.fromRGB(255, 196, 120),
	Storm = Color3.fromRGB(130, 200, 255),
	Frost = Color3.fromRGB(150, 230, 255),
	Lance = Color3.fromRGB(255, 60, 80),
	Quake = Color3.fromRGB(255, 150, 70),
	Beam = Color3.fromRGB(255, 64, 64),
}

local DANGER_URGENCY: { [string]: number } = {
	Blast = 4.6,
	Shell = 4.5,
	Beam = 4.8,
	Quake = 4.4,
	Acid = 4.2,
	Sludge = 4.2,
	Pool = 4.0,
	Rock = 4.0,
	Pounce = 4.0,
	Lance = 4.3,
	Storm = 3.8,
	Frost = 3.6,
}

local IGNORED_PROMPT_NAMES: { [string]: boolean } = {
	Revive = true,
	TrainPrompt = true,
	TreePrompt = true,
	Operations = true,
}

type RouteNode = { p: Vector3, s: number }

local function lerpAngle(a: number, b: number, alpha: number): number
	local diff = (b - a + math.pi) % (math.pi * 2) - math.pi
	return a + diff * alpha
end

local function isUserHoldingWasd(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.W)
		or UserInputService:IsKeyDown(Enum.KeyCode.A)
		or UserInputService:IsKeyDown(Enum.KeyCode.S)
		or UserInputService:IsKeyDown(Enum.KeyCode.D)
end

local function hasItemLanded(item: Instance): boolean
	local land = tonumber(item:GetAttribute("Land"))
	if land == nil then
		return true
	end
	return land <= workspace:GetServerTimeNow() + 0.05
end

local function getItemWorldPos(item: Instance): Vector3?
	if item:IsA("Model") then
		local ok, cf = pcall(function()
			return item:GetPivot()
		end)
		if ok and typeof(cf) == "CFrame" then
			return cf.Position
		end
		local pp = item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)
		return if pp then pp.Position else nil
	elseif item:IsA("BasePart") then
		return item.Position
	end
	local bp = item:FindFirstChildWhichIsA("BasePart", true)
	return if bp then bp.Position else nil
end

local function getAllSupplyModels(): { Instance }
	local models: { Instance } = {}
	local seenModel: { [Instance]: boolean } = {}
	for _, m in ipairs(CollectionService:GetTagged("SupplyDrop")) do
		if m.Parent and not seenModel[m] then
			seenModel[m] = true
			table.insert(models, m)
		end
	end
	local supplyFolder = workspace:FindFirstChild("ZY_Supply")
	if supplyFolder then
		for _, m in ipairs(supplyFolder:GetChildren()) do
			if m.Parent and not seenModel[m] then
				seenModel[m] = true
				table.insert(models, m)
			end
		end
	end
	return models
end

local function getPromptWorldPos(prompt: ProximityPrompt): Vector3?
	local p = prompt.Parent
	if not p then
		return nil
	end
	if p:IsA("BasePart") then
		return p.Position
	elseif p:IsA("Attachment") then
		return p.WorldPosition
	elseif p:IsA("Model") then
		return p:GetPivot().Position
	end
	local ancPart = prompt:FindFirstAncestorWhichIsA("BasePart")
	if ancPart then
		return ancPart.Position
	end
	local ancModel = prompt:FindFirstAncestorWhichIsA("Model")
	if ancModel then
		return ancModel:GetPivot().Position
	end
	return nil
end

local function findActiveSafeZones(): { { pos: Vector3, radius: number } }
	local zones: { { pos: Vector3, radius: number } } = {}
	local folder = workspace:FindFirstChild("ZY_Telegraphs")
	if not folder then
		return zones
	end
	for _, parentInst in ipairs(folder:GetChildren()) do
		if parentInst:IsA("BasePart") then
			for _, sub in ipairs(parentInst:GetChildren()) do
				if sub:IsA("BasePart") then
					local bb = sub:FindFirstChildOfClass("BillboardGui")
					if bb then
						local isSafe = false
						for _, lbl in ipairs(bb:GetChildren()) do
							if lbl:IsA("TextLabel") and lbl.Text == "SAFE" then
								isSafe = true
								break
							end
						end
						if isSafe then
							local safeR = 8
							local sphere = sub:FindFirstChildOfClass("SphereHandleAdornment")
							if sphere then
								safeR = sphere.Radius
							else
								for _, cyl in ipairs(sub:GetChildren()) do
									if cyl:IsA("CylinderHandleAdornment") and cyl.InnerRadius > 0 then
										safeR = cyl.Radius
										break
									end
								end
							end
							table.insert(zones, { pos = sub.Position, radius = safeR })
						end
					end
				end
			end
		end
	end
	return zones
end

local function routeProject(nodes: { RouteNode }, pos: Vector3): (number, number)
	local bestDist = math.huge
	local bestS = 0
	for i = 1, #nodes - 1 do
		local a = nodes[i].p
		local b = nodes[i + 1].p
		local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local ap = Vector3.new(pos.X - a.X, 0, pos.Z - a.Z)
		local abLenSq = ab:Dot(ab)
		local tFrac = if abLenSq > 0.001 then math.clamp(ap:Dot(ab) / abLenSq, 0, 1) else 0
		local closest = ab * tFrac
		local dist = (ap - closest).Magnitude
		if dist < bestDist then
			bestDist = dist
			bestS = nodes[i].s + tFrac * (nodes[i + 1].s - nodes[i].s)
		end
	end
	return bestS, bestDist
end

local function routeSample(nodes: { RouteNode }, targetS: number): Vector3
	local total = #nodes
	if total == 0 then
		return Vector3.zero
	end
	if targetS <= nodes[1].s then
		return nodes[1].p
	end
	if targetS >= nodes[total].s then
		return nodes[total].p
	end
	for i = 1, total - 1 do
		local n1 = nodes[i]
		local n2 = nodes[i + 1]
		if targetS <= n2.s or i == total - 1 then
			local alpha = math.clamp((targetS - n1.s) / math.max(0.01, n2.s - n1.s), 0, 1)
			return n1.p:Lerp(n2.p, alpha)
		end
	end
	return nodes[total].p
end

local function safeRequire(inst: Instance?): any
	if not inst or not inst:IsA("ModuleScript") then
		return nil
	end
	local ok, mod = pcall(require, inst)
	if ok then
		return mod
	end
	return nil
end

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }
local function formatNum(n: number): string
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return "0"
	end
	local neg = n < 0
	local v = math.floor(math.abs(n))
	if v < 1000 then
		return (if neg then "-" else "") .. tostring(v)
	end
	local tier = math.clamp(math.floor(math.log10(v) / 3), 1, #SUFFIXES)
	return string.format("%s%.2f%s", if neg then "-" else "", v / (10 ^ (tier * 3)), SUFFIXES[tier])
end

local function formatDuration(seconds: number): string
	if seconds <= 0 or seconds ~= seconds or seconds == math.huge then
		return "--"
	end
	local s = math.floor(seconds)
	local m = math.floor(s / 60)
	local rem = s % 60
	if m >= 60 then
		local h = math.floor(m / 60)
		return string.format("%dh %dm", h, m % 60)
	elseif m > 0 then
		return string.format("%dm %ds", m, rem)
	end
	return string.format("%ds", rem)
end

local function parseCratesAttr(raw: any): { [string]: number }
	local out: { [string]: number } = {
		Standard = 0,
		Military = 0,
		Prototype = 0,
		Mutagen = 0,
		Mythic = 0,
	}
	if type(raw) ~= "string" then
		return out
	end
	for tier, countStr in string.gmatch(raw, "(%w+)=(%d+)") do
		out[tier] = tonumber(countStr) or 0
	end
	return out
end

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		-- HQ Gym (Safe defaults: Auto Click + Auto Rebirth + Free Rush ON; everything else OFF)
		autoClick = true,
		autoRebirth = true,
		clicksPerSec = 8,
		rebirthNotify = true,
		autoJoinMat = false,
		preferHeavyGymMat = true,
		autoClaimFreeRush = true,
		rushClaimMode = RUSH_MODE_ONLY_CURLING,
		rushPauseDeploy = false,
		autoSpendSkills = false,
		skillPreset = "Gym & Farm",

		-- Rewards, Events, Guild Quests & Per-Tier Crate Opener
		autoClaimRewards = false,
		autoClaimEvents = false,
		autoClaimGuildQuests = true,
		autoClaimTreeGift = true,
		autoCollectPresents = true,
		autoOpenCrates = false,
		crateOpenStandard = false,
		crateOpenMilitary = false,
		crateOpenPrototype = false,
		crateOpenMutagen = false,
		crateOpenMythic = false,

		-- Implants Manager & Reforge AI (v3.7–v3.8)
		autoOpenImplantCases = false,
		implantOpenStandard = true,
		implantOpenElite = false,
		implantOpenMythic = false,
		autoLockHighImplants = true,
		implantLockTierMode = IMPLANT_LOCK_MYTHIC,
		autoScrapWeakImplants = false,
		implantScrapMode = IMPLANT_SCRAP_EPIC,
		autoResolveImplantOffer = true,
		implantBuildPreset = IMPLANT_PRESET_BALANCED,
		implantApplyAllOps = true,

		-- Combat (Missions & Range)
		autoSelfRevive = true,
		noRecoil = false,
		noShake = false,
		noSpread = false,
		rapidFire = true,
		rapidFireMult = 1.5,
		forceFullAuto = true,
		instantEquip = true,
		noWeaponSlow = false,
		fastMelee = false,
		autoFire = false,
		autoReload = false,
		fastReload = true,
		fastReloadSpeed = 3.0,
		autoSwitchWeapon = true,
		autoMelee = false,
		autoMeleeRange = 6.5,
		aimbotEnabled = false,
		aimbotMode = "Soft Aim (Smooth)",
		aimbotActivation = "Hold Right Click (ADS)",
		aimbotPart = "Head (Headshot)",
		aimbotPriority = "Closest",
		aimbotClosest360 = true,
		aimbotMaxRange = 250,
		aimbotSmooth = 7,
		aimbotFov = 180,
		aimbotShowFov = false,
		aimbotWallCheck = true,
		autoAbilityQ = false,
		autoAbilityE = false,
		autoGadget = false,

		-- Auto-Dodge Zombie Skills & Smart Kiting 360° (Extinction / Wave 40+)
		autoDodge = true,
		autoDodgeMargin = 5,
		autoDodgeZombies = false,
		autoKiteDistance = 12,
		autoDodgeVisual = true,
		smartKiteEnabled = false,
		smartKiteAutoInMaster = true,
		smartKiteDistance = 16,
		smartKiteBossMargin = 8,
		smartKiteOrbitMode = KITE_ORBIT_SMART,
		smartKitePredictive = true,
		smartKiteAntiCorner = true,
		smartKiteAntiStuckBlink = true,
		smartKiteYieldWasd = true,

		-- Auto-Daily Routine (Rewards → CRADLE → Extinction → THE GAUNTLET W30 → Auto-Clear / Gym AFK)
		dailyDoCradle = true,
		dailyCradleDiff = "Normal (1)",
		dailyDoExtinction = true,
		dailyExtinctionMap = "Auto Best Unlocked",
		dailyDoGauntlet = true,
		dailyGauntletTargetWave = 30,
		dailyDoRaid = false,
		dailyDoConquest = false,
		dailyAfterMode = DAILY_AFTER_CLEAR_ALL,

		-- Smart Quest Loadout (Auto Weapon & Operator Swap at HQ + Auto-Restore Main Loadout)
		smartQuestLoadout = false,
		smartQuestIncludeWeekly = true,
		smartQuestAutoRestore = true,
		smartQuestSwitchPistolInMission = true,
		smartQuestMainClass = "",
		smartQuestMainPrimary = "",
		smartQuestMainSecondary = "",
		smartQuestSwapped = false,

		-- Auto Special Modes (Conquest War & Daily Raid)
		conquestSectorMode = CONQUEST_SECTOR_AUTO,
		conquestDiff = CONQUEST_DIFF_EXT,
		dailyRaidTarget = DAILY_RAID_BOTH,

		-- Missions Deep Pro Automation + Auto-Farm / Auto-Clear All / Remote Blink-Collect
		autoFarmMaster = false,
		farmMode = FARM_MODE_CLEAR_ALL,
		autoClearMaxDiff = "ถึง Extinction (ครบทุกระดับ 1-4)",
		autoClearIncludeDaily = true,
		autoClearRetryOnFail = true,
		remoteBlinkCollect = true,
		autoCollectCaches = true,
		autoCollectAmmoDrops = false,
		autoMissionWalk = true,
		autoWalkSupply = true,
		autoInteractF = true,
		autoWalkYieldWasd = true,
		autoWalkVisual = true,
		autoDeployFromHq = false,
		autoQuestHqGym = true,
		farmMissionLabel = "IRONGATE (Wave Defense)",
		farmDifficultyLabel = "Normal (1)",
		autoFastForward = false,
		autoPickUpgrade = false,
		upgradeMode = "Smart Best Rarity",
		autoRerollUpgrade = false,
		autoCollectLoot = true,
		autoRevive = false,
		autoContinueRest = false,
		autoReplayMission = false,

		-- ESP & Danger Zones
		zombieEsp = false,
		bossHighlight = true,
		zombieTracers = false,
		espMaxDistance = 260,
		lootEsp = false,
		dangerEsp = false,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

function OperationZDay.Init(ctx: any)
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local I18n = ctx.I18n
	local UF = ctx.UniversalFeatures
	local Webhook = ctx.Webhook
	local t = I18n.t
	local entry = ctx.GameEntry
	local g = Config.LoadGlobal()

	local lp = Players.LocalPlayer
	local Remotes = ReplicatedStorage:WaitForChild("Remotes")
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local SharedConfig = Shared:WaitForChild("Config")

	-- Game RemoteEvents
	local GymRemote = Remotes:FindFirstChild("Gym") :: RemoteEvent?
	local RewardsRemote = Remotes:FindFirstChild("Rewards") :: RemoteEvent?
	local EventRemote = Remotes:FindFirstChild("Event") :: RemoteEvent?
	local CodesRemote = Remotes:FindFirstChild("Codes") :: RemoteEvent?
	local ShopRemote = Remotes:FindFirstChild("Shop") :: RemoteEvent?
	local LootRemote = Remotes:FindFirstChild("Loot") :: RemoteEvent?
	local FastForwardRemote = Remotes:FindFirstChild("FastForward") :: RemoteEvent?
	local ReloadRemote = Remotes:FindFirstChild("Reload") :: RemoteEvent?
	local AbilityRemote = Remotes:FindFirstChild("Ability") :: RemoteEvent?
	local GadgetRemote = Remotes:FindFirstChild("Gadget") :: RemoteEvent?
	local UpgradeDraftRemote = Remotes:FindFirstChild("UpgradeDraft") :: RemoteEvent?
	local ReplayRemote = Remotes:FindFirstChild("Replay") :: RemoteEvent?
	local ContinueRemote = Remotes:FindFirstChild("Continue") :: RemoteEvent?
	local MissionResultRemote = Remotes:FindFirstChild("MissionResult") :: RemoteEvent?
	local BoardRemote = Remotes:FindFirstChild("Board") :: RemoteEvent?
	local PlayRemote = Remotes:FindFirstChild("Play") :: RemoteEvent?
	local LeaveRemote = Remotes:FindFirstChild("Leave") :: RemoteEvent?
	local ConquestRemote = Remotes:FindFirstChild("Conquest") :: RemoteEvent?
	local RaidRemote = Remotes:FindFirstChild("Raid") :: RemoteEvent?
	local SelectClassRemote = Remotes:FindFirstChild("SelectClass") :: RemoteEvent?

	-- Game Shared & Client Modules
	local NetMod = safeRequire(Shared:FindFirstChild("Net"))
	local CombatMod = safeRequire(Shared:FindFirstChild("Combat"))
	local WorldMod = safeRequire(Shared:FindFirstChild("World"))
	local RotationMod = safeRequire(Shared:FindFirstChild("Rotation"))
	local StrengthCfg = safeRequire(SharedConfig:FindFirstChild("Strength"))
	local PlacesCfg = safeRequire(SharedConfig:FindFirstChild("Places"))
	local AbilitiesCfg = safeRequire(SharedConfig:FindFirstChild("Abilities"))
	local EventsCfg = safeRequire(SharedConfig:FindFirstChild("Events"))
	local UpgradesCfg = safeRequire(SharedConfig:FindFirstChild("Upgrades"))
	local WeaponsCfg = safeRequire(SharedConfig:FindFirstChild("Weapons"))
	local OperatorCfg = safeRequire(SharedConfig:FindFirstChild("Operator"))
	local RewardsCfg = safeRequire(SharedConfig:FindFirstChild("Rewards"))
	local LootCfg = safeRequire(SharedConfig:FindFirstChild("Loot"))
	local ConquestCfg = safeRequire(SharedConfig:FindFirstChild("Conquest"))
	local MissionsCfg = safeRequire(SharedConfig:FindFirstChild("Missions"))
	local DifficultyCfg = safeRequire(SharedConfig:FindFirstChild("Difficulty"))

	local ps = lp:FindFirstChild("PlayerScripts")
	local clientFolder = ps and ps:FindFirstChild("Client")
	local CameraController = safeRequire(clientFolder and clientFolder:FindFirstChild("CameraController"))
	local WeaponController = safeRequire(clientFolder and clientFolder:FindFirstChild("WeaponController"))
	local ZombieRenderer = safeRequire(clientFolder and clientFolder:FindFirstChild("ZombieRenderer"))
	local UpgradesMod = safeRequire(clientFolder and clientFolder:FindFirstChild("Upgrades"))
	local DangerMod = safeRequire(clientFolder and clientFolder:FindFirstChild("Danger"))
	local MissionMod = safeRequire(clientFolder and clientFolder:FindFirstChild("Mission"))

	local isMissions = if PlacesCfg and type(PlacesCfg.isMissions) == "function"
		then PlacesCfg.isMissions()
		else (game.PlaceId == 83114359505103)

	-- Lifecycle & Config
	local maid = ctx.Maid.new(ctx.LiveState)
	ctx.SetActiveMaid(maid)

	local defaults = getDefaultState(UF.DEFAULTS)
	local activeProfile = ctx.RequestedProfile or Config.GetActiveProfileName(entry.id)
	local state = Config.LoadProfile(entry.id, activeProfile, defaults)

	local autoSave = Config.CreateAutoSaver(entry.id, function()
		return activeProfile
	end, function()
		return state
	end)

	local toggleKeyCode = (Enum.KeyCode :: any)[g.toggleKey or "RightControl"] or Enum.KeyCode.RightControl

	-- ============================================================
	--  Create WindUI Window
	-- ============================================================
	local Window = WindUI:CreateWindow({
		Title = "Newsoyes Hub  •  Z-Day",
		Author = "Team Newsoyes",
		Icon = "crown",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(650, 465),
		MinSize = Vector2.new(520, 360),
		MaxSize = Vector2.new(920, 660),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 162,
		HideSearchBar = true,
		ScrollBarEnabled = false,
		ToggleKey = toggleKeyCode,
		Topbar = {
			Height = 48,
			ButtonsType = "Mac",
		},
		User = {
			Enabled = true,
			Anonymous = false,
		},
		OpenButton = {
			Title = "Newsoyes",
			Icon = "crown",
			CornerRadius = UDim.new(0, 14),
			StrokeThickness = 2,
			Color = ColorSequence.new(
				Color3.fromHex("#00E5FF"),
				Color3.fromHex("#7C4DFF")
			),
			OnlyMobile = false,
			Enabled = true,
			Draggable = true,
		},
	})

	ctx.SetActiveWindow(Window)
	Window:OnDestroy(function()
		maid:Destroy()
	end)

	Window:Tag({
		Title = if isMissions then "MISSIONS" else "HQ",
		Icon = if isMissions then "swords" else "house",
		Color = if isMissions then Color3.fromHex("#F97316") else Color3.fromHex("#7C4DFF"),
	})

	local StatusTag = Window:Tag({
		Title = "ACTIVE",
		Icon = "activity",
		Color = Color3.fromHex("#22C55E"),
	})

	-- Attach Mini-HUD Watermark & Dynamic Crosshair Overlay
	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})

	-- ============================================================
	--  Game State & Helpers
	-- ============================================================
	local sessionStartClock = os.clock()
	local startRebirths = (lp:GetAttribute("Rebirths") :: number?) or 0
	local curlTimestamps: { number } = {}
	local lastRebirthAttempt = 0
	local lastSkillSpend = 0
	local lastStrengthSample = { t = os.clock(), v = (lp:GetAttribute("Strength") :: number?) or 0 }
	local strengthPerSec = 0
	local latestEtaStr = "--"
	local latestDraftChoices: { any }? = nil
	local latestDraftId: any = nil
	local companionRef: any = nil
	local V37: { [string]: any } = {
		ImplantsRemote = Remotes:FindFirstChild("Implants") :: RemoteEvent?,
		GuildRemote = Remotes:FindFirstChild("Guild") :: RemoteEvent?,
		RobuxRemote = Remotes:FindFirstChild("Robux") :: RemoteEvent?,
		ImplantsCfg = safeRequire(SharedConfig:FindFirstChild("Implants")),
		GuildCfg = safeRequire(SharedConfig:FindFirstChild("Guild")),
		RobuxCfg = safeRequire(SharedConfig:FindFirstChild("Robux")),
		GadgetsCfg = safeRequire(SharedConfig:FindFirstChild("Gadgets")),
		WeekendCfg = safeRequire(SharedConfig:FindFirstChild("Weekend")),
		sharedGenv = if type(getgenv) == "function" then getgenv() else {},
		gadgetShotSeq = 0,
		downedSince = nil :: number?,
		lastSelfReviveTry = 0,
		lastRushClaimTry = 0,
		rushBackoffUntil = 0,
		rushNeedsGroup = false,
		rushBurstStartRebirths = nil :: number?,
		rushWasActive = false,
		lastImplantTick = 0,
		lastAmmoCratePlace = 0,
		lastTreeGiftTry = 0,
		reforgeBusy = false,
		ImplantsCard = nil :: any,
		EventTrackCard = nil :: any,
		DiagnosticsCard = nil :: any,
		ensureUiIdentity = function()
			if type(setthreadidentity) == "function" then
				pcall(setthreadidentity, 8)
			end
		end,
		safeNotify = function(opts: { [string]: any })
			if type(setthreadidentity) == "function" then
				pcall(setthreadidentity, 8)
			end
			pcall(function()
				WindUI:Notify(opts)
			end)
		end,
	}

	local function isCurling(): boolean
		local ch = lp.Character
		return ch ~= nil and ch:GetAttribute("Curling") == true
	end

	local function getGymStats()
		local strength = (lp:GetAttribute("Strength") :: number?) or 0
		local strengthLevel = (lp:GetAttribute("StrengthLevel") :: number?)
			or (if StrengthCfg then StrengthCfg.level(strength) else 0)
		local rebirthAt = (lp:GetAttribute("RebirthAt") :: number?)
			or (if StrengthCfg then StrengthCfg.First else 10)
		local rebirths = (lp:GetAttribute("Rebirths") :: number?) or 0
		local skillPoints = (lp:GetAttribute("SkillPoints") :: number?) or 0
		local maxRebirths = (StrengthCfg and StrengthCfg.MaxRebirths) or 130
		local canRebirth = strengthLevel >= rebirthAt
			and (if StrengthCfg then StrengthCfg.canRebirth(rebirths) else (rebirths < maxRebirths))
		local targetStrength = if StrengthCfg and type(StrengthCfg.need) == "function"
			then StrengthCfg.need(rebirthAt)
			else 0
		return {
			strength = strength,
			strengthLevel = strengthLevel,
			rebirthAt = rebirthAt,
			rebirths = rebirths,
			skillPoints = skillPoints,
			maxRebirths = maxRebirths,
			canRebirth = canRebirth,
			targetStrength = targetStrength,
			curling = isCurling(),
			credits = (lp:GetAttribute("Credits") :: number?) or 0,
			bells = (lp:GetAttribute("Bells") :: number?) or 0,
			operatorLevel = (lp:GetAttribute("Level") :: number?) or 1,
			crates = parseCratesAttr(lp:GetAttribute("Crates")),
		}
	end

	local function getCurlsPerSec(): number
		local now = os.clock()
		while curlTimestamps[1] and (now - curlTimestamps[1] > 5) do
			table.remove(curlTimestamps, 1)
		end
		return #curlTimestamps / 5
	end

	local function tryRebirth(manual: boolean?): boolean
		if not maid:IsAlive() or not GymRemote then
			return false
		end
		if not manual and not (state.autoRebirth or state.autoFarmMaster) then
			return false
		end

		local s = getGymStats()
		if not s.canRebirth then
			if manual then
				local rem = math.max(0, s.rebirthAt - s.strengthLevel)
				WindUI:Notify({
					Title = "Rebirth",
					Content = if s.rebirths >= s.maxRebirths
						then "ครบจำนวน Rebirth สูงสุดแล้ว (" .. tostring(s.maxRebirths) .. ")"
						else string.format("ยังไม่ถึงเป้า — เหลืออีก %d เลเวล (Lv.%d / %d)", rem, s.strengthLevel, s.rebirthAt),
					Icon = "info",
					Duration = 3,
				})
			end
			return false
		end

		local now = os.clock()
		if not manual and (now - lastRebirthAttempt < 1.0) then
			return false
		end
		lastRebirthAttempt = now
		GymRemote:FireServer("Rebirth")

		local newRebirth = s.rebirths + 1
		local nextTarget = if StrengthCfg and type(StrengthCfg.rebirthAt) == "function"
			then StrengthCfg.rebirthAt(newRebirth)
			else (s.rebirthAt + 3)

		if state.rebirthNotify or manual then
			WindUI:Notify({
				Title = "Newsoyes  •  Rebirth!",
				Content = string.format("รีเบิร์ดรอบที่ %d แล้ว (+%d Skill Points)", newRebirth, (StrengthCfg and StrengthCfg.RebirthPoints) or 3),
				Icon = "sparkles",
				Duration = 3.5,
			})
		end

		if companionRef then
			companionRef.SendEvent("rebirth", string.format("Rebirth #%d สำเร็จ! (เป้าถัดไป Lv.%d)", newRebirth, nextTarget), {
				rebirths = newRebirth,
			})
		end

		-- Discord Webhook notification
		if g.webhookEnabled and Webhook.IsValidUrl(g.webhookUrl) then
			local every = tonumber(g.webhookRebirthEvery) or 1
			if every > 0 and (newRebirth % every == 0) then
				Webhook.SendRebirth(g.webhookUrl, {
					rebirths = newRebirth,
					maxRebirths = s.maxRebirths,
					skillPoints = s.skillPoints + ((StrengthCfg and StrengthCfg.RebirthPoints) or 3),
					nextTarget = nextTarget,
					sessionGained = math.max(1, newRebirth - startRebirths),
				})
			end
		end
		return true
	end

	local function teleportToCFrame(cf: CFrame): boolean
		local ch = lp.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return false
		end
		hrp.CFrame = cf
		return true
	end

	local function findOpenGymStation(): (BasePart?, ProximityPrompt?)
		local stations = CollectionService:GetTagged("GymStation")
		local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local ownsHeavy = lp:GetAttribute("PassHeavy") == true and state.preferHeavyGymMat ~= false
		local bestHeavyPart: BasePart? = nil
		local bestHeavyPrompt: ProximityPrompt? = nil
		local bestHeavyDist = math.huge
		local bestNormPart: BasePart? = nil
		local bestNormPrompt: ProximityPrompt? = nil
		local bestNormDist = math.huge

		for _, inst in ipairs(stations) do
			if inst:IsA("BasePart") then
				local isHeavy = inst:GetAttribute("Heavy") == true
				if not isHeavy or ownsHeavy then
					local promptAt = inst:FindFirstChild("PromptAt")
					local prompt = promptAt and promptAt:FindFirstChild("TrainPrompt") :: ProximityPrompt?
					if prompt and prompt.Enabled then
						local d = if myHrp then (inst.Position - myHrp.Position).Magnitude else 0
						if isHeavy then
							if d < bestHeavyDist then
								bestHeavyDist = d
								bestHeavyPart = inst
								bestHeavyPrompt = prompt
							end
						else
							if d < bestNormDist then
								bestNormDist = d
								bestNormPart = inst
								bestNormPrompt = prompt
							end
						end
					end
				end
			end
		end
		if bestHeavyPart then
			return bestHeavyPart, bestHeavyPrompt
		end
		return bestNormPart, bestNormPrompt
	end

	local function joinGymMatNow(): boolean
		if isMissions then
			return false
		end
		if isCurling() then
			return true
		end
		local part, prompt = findOpenGymStation()
		if not part then
			return false
		end
		teleportToCFrame(part.CFrame + Vector3.new(0, 3.2, 0))
		task.wait(0.2)
		if prompt and type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, prompt)
		end
		return true
	end

	local function spendOneSkillPoint(silent: boolean?): boolean
		if not StrengthCfg or not GymRemote then
			return false
		end
		local sp = (lp:GetAttribute("SkillPoints") :: number?) or 0
		if sp <= 0 then
			return false
		end
		local owned = StrengthCfg.decode(lp:GetAttribute("Skills"))
		local order = SKILL_PRESETS[state.skillPreset] or {}

		local function canBuy(skillKey: string): boolean
			if not StrengthCfg.Skills[skillKey] then
				return false
			end
			local curRank = owned[skillKey] or 0
			local maxRank = StrengthCfg.ranksOf(skillKey)
			if curRank >= maxRank then
				return false
			end
			if not StrengthCfg.isOpen(skillKey, owned) then
				return false
			end
			return sp >= StrengthCfg.cost(skillKey)
		end

		for _, skillKey in ipairs(order) do
			if canBuy(skillKey) then
				GymRemote:FireServer("Rank", skillKey)
				if not silent then
					WindUI:Notify({
						Title = "Auto Skill Tree",
						Content = string.format("อัปเกรด %s (+1) ใช้ %d แต้ม", StrengthCfg.Skills[skillKey].DisplayName or skillKey, StrengthCfg.cost(skillKey)),
						Icon = "sparkles",
						Duration = 2.5,
					})
				end
				return true
			end
		end

		if state.skillPreset == "Auto Any Open" then
			local bestKey: string? = nil
			local bestCost = math.huge
			for skillKey in pairs(StrengthCfg.Skills) do
				if canBuy(skillKey) then
					local c = StrengthCfg.cost(skillKey)
					if c < bestCost then
						bestCost = c
						bestKey = skillKey
					end
				end
			end
			if bestKey then
				GymRemote:FireServer("Rank", bestKey)
				if not silent then
					WindUI:Notify({
						Title = "Auto Skill Tree",
						Content = string.format("อัปเกรด %s (+1)", StrengthCfg.Skills[bestKey].DisplayName or bestKey),
						Icon = "sparkles",
						Duration = 2.5,
					})
				end
				return true
			end
		end

		return false
	end

	local function claimAllRewardsAndChallenges(): number
		if not RewardsRemote then
			return 0
		end
		local claimed = 0
		if lp:GetAttribute("DailyReady") == true then
			RewardsRemote:FireServer("Claim")
			claimed += 1
		end
		-- Free Favorite Reward (+1 Mutagen Vault + 2,500 Credits when prompt unlocked)
		if lp:GetAttribute("FavoriteAsk") == true and lp:GetAttribute("Favorited") ~= true then
			RewardsRemote:FireServer("Favorite")
			claimed += 1
		end
		local rawChallenges = lp:GetAttribute("Challenges")
		if type(rawChallenges) == "string" and rawChallenges ~= "" then
			local ok, data = pcall(function()
				return HttpService:JSONDecode(rawChallenges)
			end)
			if ok and type(data) == "table" then
				for _, bucket in ipairs({ "Daily", "Weekly", "Vault" }) do
					local list = data[bucket]
					if type(list) == "table" then
						for idx, entryRow in ipairs(list) do
							if type(entryRow) == "table" and entryRow[3] == true and entryRow[4] == false then
								RewardsRemote:FireServer("Quest", bucket, idx)
								claimed += 1
							end
						end
					end
				end
			end
		end
		-- Also claim completed Guild Quests if player is in a Guild
		if state.autoClaimGuildQuests ~= false and V37.GuildRemote then
			local rawGq = lp:GetAttribute("GuildQuests")
			if type(rawGq) == "string" and rawGq ~= "" then
				local okGq, gqData = pcall(function()
					return HttpService:JSONDecode(rawGq)
				end)
				if okGq and type(gqData) == "table" and type(gqData.List) == "table" then
					for idx, row in ipairs(gqData.List) do
						if type(row) == "table" and row.Claimed ~= true then
							local need = math.max(1, tonumber(row.Need) or 1)
							local have = tonumber(row.Have) or 0
							if have >= need then
								V37.GuildRemote:FireServer("Claim", idx)
								claimed += 1
							end
						end
					end
				end
			end
		end
		return claimed
	end

	local function claimAllEventRewards(): number
		if not EventRemote then
			return 0
		end
		local claimed = 0
		if lp:GetAttribute("InGroup") == true
			and lp:GetAttribute("EventGift") == true
			and lp:GetAttribute("EventGroup") == false then
			EventRemote:FireServer("Group")
			claimed += 1
		end

		local evCfg: any = nil
		if EventsCfg and type(EventsCfg.get) == "function" then
			local okEv, evVal = pcall(EventsCfg.get)
			if okEv and type(evVal) == "table" then
				evCfg = evVal
			end
		end

		local rawQuests = lp:GetAttribute("EventQuests")
		if type(rawQuests) == "string" and rawQuests ~= "" then
			local ok, data = pcall(function()
				return HttpService:JSONDecode(rawQuests)
			end)
			if ok and type(data) == "table" and type(data.List) == "table" then
				local qListCfg = evCfg and type(evCfg.Quests) == "table" and evCfg.Quests.List
				for _, q in ipairs(data.List) do
					if type(q) == "table" and q[3] == false and type(q[1]) == "number" then
						local qId = q[1]
						local prog = tonumber(q[2]) or 0
						local qDef = qListCfg and qListCfg[qId]
						local goal = if type(qDef) == "table" and type(qDef.Goal) == "number" then qDef.Goal else nil
						if goal ~= nil and prog >= goal then
							EventRemote:FireServer("Quest", qId)
							claimed += 1
						end
					end
				end
			end
		end

		if evCfg and type(evCfg.Track) == "table" then
			local bellsEarned = math.floor(tonumber(lp:GetAttribute("BellsEarned")) or 0)
			local claimedStr = "," .. tostring(lp:GetAttribute("EventTrack") or "") .. ","
			local implantsOpen = not V37.ImplantsCfg or V37.ImplantsCfg.Open == "All" or lp:GetAttribute("Admin") == true
			for tierIdx, tierData in ipairs(evCfg.Track) do
				if type(tierData) == "table" then
					local need = tonumber(tierData.Need or tierData.Bells or tierData.At) or math.huge
					local canClaimTier = (tierData.ImplantCase == nil) or implantsOpen
					if canClaimTier and bellsEarned >= need and not string.find(claimedStr, "," .. tostring(tierIdx) .. ",", 1, true) then
						EventRemote:FireServer("Claim", tierIdx)
						claimed += 1
					end
				end
			end
		end
		return claimed
	end

	-- Per-Tier Crate Opener (only opens tiers explicitly enabled by the user)
	local function openSelectedCratesOnce(): number
		if not ShopRemote then
			return 0
		end
		local crates = parseCratesAttr(lp:GetAttribute("Crates"))
		local tierAllowed: { [string]: boolean } = {
			Standard = state.crateOpenStandard == true,
			Military = state.crateOpenMilitary == true,
			Prototype = state.crateOpenPrototype == true,
			Mutagen = state.crateOpenMutagen == true,
			Mythic = state.crateOpenMythic == true,
		}
		for _, tier in ipairs(CRATE_TIERS) do
			if tierAllowed[tier] and (crates[tier] or 0) > 0 then
				ShopRemote:FireServer("OpenCrate", tier)
				if companionRef then
					companionRef.SendEvent("crate", "เปิดกล่อง " .. tier .. " Crate")
				end
				return 1
			end
		end
		return 0
	end

	-- Smart Auto-Upgrade Scoring (reads real UpgradeDraft choices & rarities!)
	local function scoreDraftChoice(choice: any): (number, number, boolean)
		if type(choice) ~= "table" then
			return 0, 0, false
		end
		local cardKey = tostring(choice[1] or "")
		local rarityName = tostring(choice[2] or "")
		local canReroll = choice[3] == true

		local rarities = UpgradesCfg and UpgradesCfg.Rarities
		local rarityOrder = 1
		if rarities then
			if rarities[rarityName] then
				rarityOrder = rarities[rarityName].Order or 1
			elseif rarities[cardKey] then
				-- Handle reversed order defensively
				rarityOrder = rarities[cardKey].Order or 1
				cardKey = rarityName
			end
		end

		local cardBonus = HIGH_VALUE_UPGRADE_CARDS[cardKey] or 0
		return rarityOrder * 100 + cardBonus, rarityOrder, canReroll
	end

	local function executeSmartUpgradePick()
		if not UpgradesMod or type(UpgradesMod.choose) ~= "function" then
			return
		end
		if state.upgradeMode == "Slot 1" then
			pcall(UpgradesMod.choose, 1)
			return
		elseif state.upgradeMode == "Slot 2" then
			pcall(UpgradesMod.choose, 2)
			return
		elseif state.upgradeMode == "Slot 3" then
			pcall(UpgradesMod.choose, 3)
			return
		elseif state.upgradeMode == "Random" then
			pcall(UpgradesMod.choose, math.random(1, 3))
			return
		end

		-- Smart Best Rarity mode
		local choices = latestDraftChoices
		if type(choices) ~= "table" or #choices == 0 then
			pcall(UpgradesMod.choose, 1)
			return
		end

		local bestIdx = 1
		local bestScore = -1
		local bestRarityOrder = 0
		local rerollCandidateIdx: number? = nil

		for idx, ch in ipairs(choices) do
			local score, rOrder, canReroll = scoreDraftChoice(ch)
			if score > bestScore then
				bestScore = score
				bestIdx = idx
				bestRarityOrder = rOrder
			end
			if canReroll and rOrder <= 2 and not rerollCandidateIdx then
				rerollCandidateIdx = idx
			end
		end

		-- If auto-reroll enabled and best card is below Epic (Order < 3), reroll a weak card first!
		if state.autoRerollUpgrade and bestRarityOrder < 3 and rerollCandidateIdx and type(UpgradesMod.reroll) == "function" then
			pcall(UpgradesMod.reroll, rerollCandidateIdx)
			return
		end

		pcall(UpgradesMod.choose, bestIdx)
	end

	local function getHqWaypoints(): { [string]: CFrame }
		local spots: { [string]: CFrame } = {}
		local matPart = select(1, findOpenGymStation())
		if matPart then
			spots["Gym Mats"] = matPart.CFrame + Vector3.new(0, 3.5, 0)
		end
		local trees = CollectionService:GetTagged("GymTree")
		if trees[1] and trees[1]:IsA("BasePart") then
			spots["Skill Tree"] = trees[1].CFrame + Vector3.new(0, 3.5, 4)
		end
		local lobby = workspace:FindFirstChild("Lobby")
		if lobby then
			local solid = lobby:FindFirstChild("Solid")
			local ops = solid and solid:FindFirstChild("OpsTable")
			if ops and ops:IsA("Model") then
				spots["Missions Table"] = ops:GetPivot() + Vector3.new(0, 4, 5)
			elseif ops and ops:IsA("BasePart") then
				spots["Missions Table"] = ops.CFrame + Vector3.new(0, 4, 5)
			end
			local gun = solid and solid:FindFirstChild("GunCounterTop")
			if gun and gun:IsA("BasePart") then
				spots["Gunsmith / Store"] = gun.CFrame + Vector3.new(0, 4, 5)
			end
			local range = lobby:FindFirstChild("Range")
			local lanes = range and range:FindFirstChild("Lanes")
			local lane1 = lanes and lanes:FindFirstChild("Lane1")
			if lane1 and lane1:IsA("Model") then
				spots["Shooting Range"] = lane1:GetPivot() + Vector3.new(0, 4, 4)
			end
			local spawns = lobby:FindFirstChild("PlayerSpawns")
			local sp1 = spawns and spawns:GetChildren()[1]
			if sp1 and sp1:IsA("BasePart") then
				spots["Lobby Spawn"] = sp1.CFrame + Vector3.new(0, 3.5, 0)
			end
			local evName = (EventsCfg and type(EventsCfg.Current) == "string" and EventsCfg.Current) or "SlayBells"
			local decor = lobby:FindFirstChild(evName .. "Decor") or lobby:FindFirstChild("SlayBellsDecor")
			local treeFolder = decor and decor:FindFirstChild("Tree")
			local xmasTree = treeFolder and treeFolder:FindFirstChild("XmasTree")
			if xmasTree then
				local tPos = getItemWorldPos(xmasTree)
				if tPos then
					spots["Christmas Tree (Daily Gift)"] = CFrame.new(tPos + Vector3.new(0, 3.5, 4))
				end
			end
		end
		return spots
	end

	-- ============================================================
	--  Combat Overrides (No Recoil / No Shake / Fast Reload / Custom FOV)
	-- ============================================================
	local origRecoil = CameraController and CameraController.recoil
	local origShake = CameraController and CameraController.shake

	if CameraController and type(origRecoil) == "function" then
		maid:Override(CameraController, "recoil", function(...)
			if state.noRecoil then
				return
			end
			return origRecoil(...)
		end)
	end

	if CameraController and type(origShake) == "function" then
		maid:Override(CameraController, "shake", function(...)
			if state.noShake then
				return
			end
			return origShake(...)
		end)
	end

	-- Fast Reload Engine: snapshot pristine weapon reload timings once per JobId so reloads never compound
	type WeaponReloadBackup = {
		tbl: { [string]: any },
		ReloadTime: number?,
		EmptyReloadTime: number?,
		ShellTime: number?,
		Recharge: number?,
		PumpTime: number?,
		BoltTime: number?,
		HeatOverTime: number?,
		HeatCool: number?,
		HeatRest: number?,
	}
	local weaponReloadBackups: { [string]: WeaponReloadBackup } = {}
	do
		local genv = V37.sharedGenv
		local cacheKey = "__NewsoyesZDayOrigWeapons_" .. tostring(game.JobId)
		local cached = genv[cacheKey]
		if type(cached) == "table" then
			weaponReloadBackups = cached
		elseif type(WeaponsCfg) == "table" then
			for wKey, wVal in pairs(WeaponsCfg) do
				if type(wKey) == "string" and type(wVal) == "table" and (
					type(wVal.ReloadTime) == "number"
					or type(wVal.EmptyReloadTime) == "number"
					or type(wVal.ShellTime) == "number"
					or type(wVal.Recharge) == "number"
					or type(wVal.Heat) == "table"
				) then
					weaponReloadBackups[wKey] = {
						tbl = wVal,
						ReloadTime = if type(wVal.ReloadTime) == "number" then wVal.ReloadTime else nil,
						EmptyReloadTime = if type(wVal.EmptyReloadTime) == "number" then wVal.EmptyReloadTime else nil,
						ShellTime = if type(wVal.ShellTime) == "number" then wVal.ShellTime else nil,
						Recharge = if type(wVal.Recharge) == "number" then wVal.Recharge else nil,
						PumpTime = if type(wVal.Pump) == "table" and type(wVal.Pump.Time) == "number" then wVal.Pump.Time else nil,
						BoltTime = if type(wVal.BoltAction) == "table" and type(wVal.BoltAction.Time) == "number" then wVal.BoltAction.Time else nil,
						HeatOverTime = if type(wVal.Heat) == "table" and type(wVal.Heat.Over) == "table" and type(wVal.Heat.Over.Time) == "number" then wVal.Heat.Over.Time else nil,
						HeatCool = if type(wVal.Heat) == "table" and type(wVal.Heat.Cool) == "number" then wVal.Heat.Cool else nil,
						HeatRest = if type(wVal.Heat) == "table" and type(wVal.Heat.Rest) == "number" then wVal.Heat.Rest else nil,
					}
				end
			end
			genv[cacheKey] = weaponReloadBackups
		end
	end

	local function applyFastReload(forceRestore: boolean?)
		local enabled = (not forceRestore) and (state.fastReload == true or state.autoFarmMaster == true)
		local speed = math.clamp(tonumber(state.fastReloadSpeed) or 3.0, 1.0, 10.0)
		local scale = if enabled then (1 / speed) else 1.0
		for _, bak in pairs(weaponReloadBackups) do
			local w = bak.tbl
			if type(w) == "table" then
				if bak.ReloadTime then
					w.ReloadTime = if enabled then math.max(0.05, bak.ReloadTime * scale) else bak.ReloadTime
				end
				if bak.EmptyReloadTime then
					w.EmptyReloadTime = if enabled then math.max(0.05, bak.EmptyReloadTime * scale) else bak.EmptyReloadTime
				end
				if bak.ShellTime then
					w.ShellTime = if enabled then math.max(0.04, bak.ShellTime * scale) else bak.ShellTime
				end
				if bak.Recharge then
					w.Recharge = if enabled then math.max(0.05, bak.Recharge * scale) else bak.Recharge
				end
				if bak.PumpTime and type(w.Pump) == "table" then
					w.Pump.Time = if enabled then math.max(0.05, bak.PumpTime * scale) else bak.PumpTime
				end
				if bak.BoltTime and type(w.BoltAction) == "table" then
					w.BoltAction.Time = if enabled then math.max(0.05, bak.BoltTime * scale) else bak.BoltTime
				end
				if type(w.Heat) == "table" then
					-- Preserve Heat.Over.Time (it is Overheart's 5s 2.5x Overheat damage buff window, not a penalty!)
					if bak.HeatOverTime and type(w.Heat.Over) == "table" then
						w.Heat.Over.Time = bak.HeatOverTime
					end
					if bak.HeatCool then
						w.Heat.Cool = if enabled then (bak.HeatCool * speed) else bak.HeatCool
					end
					if bak.HeatRest then
						w.Heat.Rest = if enabled then math.max(0.05, bak.HeatRest * scale) else bak.HeatRest
					end
				end
			end
		end
	end

	applyFastReload(false)
	maid:Add(function()
		pcall(applyFastReload, true)
	end)

	-- No Spread Engine: snapshot pristine weapon Spread & PelletSpread once per JobId (separate cache key)
	type WeaponSpreadBackup = {
		tbl: { [string]: any },
		Hip: number?,
		Move: number?,
		Air: number?,
		Aim: number?,
		Max: number?,
		PerShot: number?,
		PelletSpread: number?,
	}
	local weaponSpreadBackups: { [string]: WeaponSpreadBackup } = {}
	do
		local genv = V37.sharedGenv
		local spreadKey = "__NewsoyesZDayOrigSpread_" .. tostring(game.JobId)
		local cachedSpread = genv[spreadKey]
		if type(cachedSpread) == "table" then
			weaponSpreadBackups = cachedSpread
		elseif type(WeaponsCfg) == "table" then
			for wKey, wVal in pairs(WeaponsCfg) do
				if type(wKey) == "string" and type(wVal) == "table" and (type(wVal.Spread) == "table" or type(wVal.PelletSpread) == "number") then
					local sp = if type(wVal.Spread) == "table" then wVal.Spread else nil
					weaponSpreadBackups[wKey] = {
						tbl = wVal,
						Hip = if sp and type(sp.Hip) == "number" then sp.Hip else nil,
						Move = if sp and type(sp.Move) == "number" then sp.Move else nil,
						Air = if sp and type(sp.Air) == "number" then sp.Air else nil,
						Aim = if sp and type(sp.Aim) == "number" then sp.Aim else nil,
						Max = if sp and type(sp.Max) == "number" then sp.Max else nil,
						PerShot = if sp and type(sp.PerShot) == "number" then sp.PerShot else nil,
						PelletSpread = if type(wVal.PelletSpread) == "number" then wVal.PelletSpread else nil,
					}
				end
			end
			genv[spreadKey] = weaponSpreadBackups
		end
	end

	local function applyNoSpread(forceRestore: boolean?)
		local enabled = (not forceRestore) and (state.noSpread == true or state.autoFarmMaster == true)
		for _, bak in pairs(weaponSpreadBackups) do
			local w = bak.tbl
			if type(w) == "table" then
				if type(w.Spread) == "table" then
					if bak.Hip ~= nil then
						w.Spread.Hip = if enabled then 0 else bak.Hip
					end
					if bak.Move ~= nil then
						w.Spread.Move = if enabled then 0 else bak.Move
					end
					if bak.Air ~= nil then
						w.Spread.Air = if enabled then 0 else bak.Air
					end
					if bak.Aim ~= nil then
						w.Spread.Aim = if enabled then 0 else bak.Aim
					end
					if bak.Max ~= nil then
						w.Spread.Max = if enabled then 0 else bak.Max
					end
					if bak.PerShot ~= nil then
						w.Spread.PerShot = if enabled then 0 else bak.PerShot
					end
				end
				if bak.PelletSpread ~= nil then
					w.PelletSpread = if enabled then 0 else bak.PelletSpread
				end
			end
		end
	end

	applyNoSpread(false)
	maid:Add(function()
		pcall(applyNoSpread, true)
	end)

	-- Weapon Overdrive Engine (Rapid Fire / Force Full-Auto / Instant Equip / No Weapon Slow / Fast Melee)
	-- Snapshots pristine weapon & knife fields once per JobId so toggles and reloads never compound values.
	type WeaponOverdriveBackup = {
		tbl: { [string]: any },
		RPM: number,
		Mode: string?,
		BurstDelay: number?,
		EquipTime: number?,
		WalkSpeed: number?,
		AimWalkSpeed: number?,
		PumpDelay: number?,
		BoltDelay: number?,
		SpinFrom: number?,
		SpinUp: number?,
		ChargeTime: number?,
		NovaCharge: number?,
		NovaHold: number?,
	}
	local weaponOverdriveBackups: { [string]: WeaponOverdriveBackup } = {}
	local knifeOrigBackup: { tbl: { [string]: any }, Cooldown: number?, Time: number? }? = nil
	do
		local genv = V37.sharedGenv
		local odKey = "__NewsoyesZDayOrigOverdrive_" .. tostring(game.JobId)
		local cachedOd = genv[odKey]
		if type(cachedOd) == "table" then
			weaponOverdriveBackups = cachedOd
		elseif type(WeaponsCfg) == "table" then
			for wKey, wVal in pairs(WeaponsCfg) do
				if type(wKey) == "string" and type(wVal) == "table" and type(wVal.RPM) == "number" then
					local aimTbl = if type(wVal.Aim) == "table" then wVal.Aim else nil
					local pumpTbl = if type(wVal.Pump) == "table" then wVal.Pump else nil
					local boltTbl = if type(wVal.BoltAction) == "table" then wVal.BoltAction else nil
					local spinTbl = if type(wVal.Spin) == "table" then wVal.Spin else nil
					local chargeTbl = if type(wVal.Charge) == "table" then wVal.Charge else nil
					local powerTbl = if type(wVal.Power) == "table" then wVal.Power else nil
					local novaTbl = if powerTbl and type(powerTbl.Nova) == "table" then powerTbl.Nova else nil
					weaponOverdriveBackups[wKey] = {
						tbl = wVal,
						RPM = wVal.RPM,
						Mode = if type(wVal.Mode) == "string" then wVal.Mode else nil,
						BurstDelay = if type(wVal.BurstDelay) == "number" then wVal.BurstDelay else nil,
						EquipTime = if type(wVal.EquipTime) == "number" then wVal.EquipTime else nil,
						WalkSpeed = if type(wVal.WalkSpeed) == "number" then wVal.WalkSpeed else nil,
						AimWalkSpeed = if aimTbl and type(aimTbl.WalkSpeed) == "number" then aimTbl.WalkSpeed else nil,
						PumpDelay = if pumpTbl and type(pumpTbl.Delay) == "number" then pumpTbl.Delay else nil,
						BoltDelay = if boltTbl and type(boltTbl.Delay) == "number" then boltTbl.Delay else nil,
						SpinFrom = if spinTbl and type(spinTbl.From) == "number" then spinTbl.From else nil,
						SpinUp = if spinTbl and type(spinTbl.Up) == "number" then spinTbl.Up else nil,
						ChargeTime = if chargeTbl and type(chargeTbl.Time) == "number" then chargeTbl.Time else nil,
						NovaCharge = if novaTbl and type(novaTbl.Charge) == "number" then novaTbl.Charge else nil,
						NovaHold = if novaTbl and type(novaTbl.Hold) == "number" then novaTbl.Hold else nil,
					}
				end
			end
			genv[odKey] = weaponOverdriveBackups
		end

		local knifeKey = "__NewsoyesZDayOrigKnife_" .. tostring(game.JobId)
		local cachedKnife = genv[knifeKey]
		if type(cachedKnife) == "table" then
			knifeOrigBackup = cachedKnife
		elseif type(CombatMod) == "table" and type(CombatMod.Knife) == "table" then
			local kTbl = CombatMod.Knife
			knifeOrigBackup = {
				tbl = kTbl,
				Cooldown = if type(kTbl.Cooldown) == "number" then kTbl.Cooldown else nil,
				Time = if type(kTbl.Time) == "number" then kTbl.Time else nil,
			}
			genv[knifeKey] = knifeOrigBackup
		end
	end

	local function applyWeaponOverdrive(forceRestore: boolean?)
		local rapidOn = (not forceRestore) and (state.rapidFire == true)
		local mult = math.clamp(tonumber(state.rapidFireMult) or 1.5, 1.0, 5.0)
		local fullAutoOn = (not forceRestore) and (state.forceFullAuto == true)
		local instEquipOn = (not forceRestore) and (state.instantEquip == true)
		local noSlowOn = (not forceRestore) and (state.noWeaponSlow == true)
		local fastMeleeOn = (not forceRestore) and (state.fastMelee == true)

		for _, bak in pairs(weaponOverdriveBackups) do
			local w = bak.tbl
			if type(w) == "table" then
				local targetRpm = if rapidOn then math.clamp(bak.RPM * mult, bak.RPM, 6000) else bak.RPM
				w.RPM = targetRpm
				if bak.BurstDelay ~= nil then
					w.BurstDelay = if rapidOn then math.max(0.015, bak.BurstDelay / mult) else bak.BurstDelay
				end
				if bak.PumpDelay ~= nil and type(w.Pump) == "table" then
					w.Pump.Delay = if rapidOn then math.max(0.01, bak.PumpDelay / mult) else bak.PumpDelay
				end
				if bak.BoltDelay ~= nil and type(w.BoltAction) == "table" then
					w.BoltAction.Delay = if rapidOn then math.max(0.01, bak.BoltDelay / mult) else bak.BoltDelay
				end
				if type(w.Spin) == "table" then
					if bak.SpinFrom ~= nil then
						w.Spin.From = if rapidOn then targetRpm else bak.SpinFrom
					end
					if bak.SpinUp ~= nil then
						w.Spin.Up = if rapidOn then 0.01 else bak.SpinUp
					end
				end
				if bak.ChargeTime ~= nil and type(w.Charge) == "table" then
					w.Charge.Time = if rapidOn then math.max(0.05, bak.ChargeTime / mult) else bak.ChargeTime
				end
				if type(w.Power) == "table" and type(w.Power.Nova) == "table" then
					if bak.NovaCharge ~= nil then
						w.Power.Nova.Charge = if rapidOn then math.max(0.05, bak.NovaCharge / mult) else bak.NovaCharge
					end
					if bak.NovaHold ~= nil then
						w.Power.Nova.Hold = if rapidOn then math.max(0.03, bak.NovaHold / mult) else bak.NovaHold
					end
				end
				if bak.Mode ~= nil then
					if fullAutoOn and bak.Mode ~= "Charge" then
						w.Mode = "Auto"
					else
						w.Mode = bak.Mode
					end
				end
				if bak.EquipTime ~= nil then
					w.EquipTime = if instEquipOn then math.min(bak.EquipTime, 0.04) else bak.EquipTime
				end
				if bak.WalkSpeed ~= nil then
					w.WalkSpeed = if noSlowOn then math.max(bak.WalkSpeed, 17.5) else bak.WalkSpeed
				end
				if bak.AimWalkSpeed ~= nil and type(w.Aim) == "table" then
					w.Aim.WalkSpeed = if noSlowOn then math.max(bak.AimWalkSpeed, 16.5) else bak.AimWalkSpeed
				end
			end
		end

		if knifeOrigBackup and type(knifeOrigBackup.tbl) == "table" then
			local kt = knifeOrigBackup.tbl
			if knifeOrigBackup.Cooldown ~= nil then
				kt.Cooldown = if fastMeleeOn then math.max(0.22, knifeOrigBackup.Cooldown * 0.42) else knifeOrigBackup.Cooldown
			end
			if knifeOrigBackup.Time ~= nil then
				kt.Time = if fastMeleeOn then math.max(0.16, knifeOrigBackup.Time * 0.43) else knifeOrigBackup.Time
			end
		end
	end

	applyWeaponOverdrive(false)
	maid:Add(function()
		pcall(applyWeaponOverdrive, true)
	end)

	-- Live Combat DPS & Server Hit-Rate Telemetry (decodes HitConfirm 7-byte Dealt buffers)
	local hitWindow: { { t: number, dmg: number, hits: number } } = {}
	local sessionConfirmedKills = 0
	local sessionConfirmedHeadshots = 0
	local function getRollingCombatMetrics(): (number, number)
		local now = os.clock()
		local cutoff = now - 3.0
		local totalDmg = 0
		local totalHits = 0
		local writeIdx = 1
		for i = 1, #hitWindow do
			local rec = hitWindow[i]
			if rec.t >= cutoff then
				hitWindow[writeIdx] = rec
				writeIdx += 1
				totalDmg += rec.dmg
				totalHits += rec.hits
			end
		end
		for i = writeIdx, #hitWindow do
			hitWindow[i] = nil
		end
		return totalDmg / 3.0, totalHits / 3.0
	end
	do
		local hitConfirmEv: RemoteEvent? = Remotes:FindFirstChild("HitConfirm") :: RemoteEvent?
		if not hitConfirmEv and type(NetMod) == "table" and type(NetMod.get) == "function" then
			local okHc, ev = pcall(NetMod.get, "HitConfirm")
			if okHc and typeof(ev) == "Instance" and ev:IsA("RemoteEvent") then
				hitConfirmEv = ev
			end
		end
		if hitConfirmEv then
			maid:Connect(hitConfirmEv.OnClientEvent, function(kind: any, a2: any, _a3: any, _a4: any, a5: any)
				local now = os.clock()
				if kind == "Dealt" and typeof(a2) == "buffer" then
					local bLen = buffer.len(a2)
					local dmgSum = 0
					local hitsCount = 0
					for off = 0, bLen - 7, 7 do
						dmgSum += buffer.readf32(a2, off + 2)
						local flags = buffer.readu8(a2, off + 6)
						hitsCount += 1
						if flags % 2 == 1 then
							sessionConfirmedHeadshots += 1
						end
						if flags >= 2 then
							sessionConfirmedKills += 1
						end
					end
					if hitsCount > 0 then
						table.insert(hitWindow, { t = now, dmg = dmgSum, hits = hitsCount })
					end
				elseif kind == "Hit" then
					local d = tonumber(a5) or 0
					if a2 == true then
						sessionConfirmedHeadshots += 1
					end
					if d > 0 then
						table.insert(hitWindow, { t = now, dmg = d, hits = 1 })
					end
				elseif kind == "Kill" then
					sessionConfirmedKills += 1
				end
			end)
		end
	end

	-- Dynamic WeaponController bridge: startReload, equip, slash, live ammo & loadout upvalues
	local wb: { [string]: any } = {
		lastSwitch = 0,
		lastMelee = 0,
		lastReload = 0,
	}

	local function resolveWeaponReloadBridge(): boolean
		if wb.startReload and wb.ammoTbl and wb.eqIdx and wb.equip and wb.slash and wb.loadoutFn and wb.loadoutIdx then
			return true
		end
		if not WeaponController then
			return false
		end
		if type(debug) ~= "table" or type(debug.getupvalues) ~= "function" then
			return false
		end
		pcall(function()
			if not wb.startReload and type(WeaponController.update) == "function" then
				local updUps = debug.getupvalues(WeaponController.update)
				for _, val in pairs(updUps) do
					if type(val) == "function" then
						local info = debug.getinfo(val)
						if info and info.name == "startReload" then
							wb.startReload = val
							break
						end
					end
				end
			end
			if (not wb.equip or not wb.slash or not wb.loadoutFn) and type(WeaponController.start) == "function" then
				local onInputFn: any = nil
				local startUps = debug.getupvalues(WeaponController.start)
				for idx, val in pairs(startUps) do
					if type(val) == "function" then
						local info = debug.getinfo(val)
						local nm = info and info.name or ""
						if nm == "equip" and not wb.equip then
							wb.equip = val
						elseif nm == "onInputBegan" then
							onInputFn = val
						end
					elseif not wb.loadoutFn and type(val) == "table" and type(WeaponsCfg) == "table" and type(val[1]) == "string" and WeaponsCfg[val[1]] ~= nil then
						wb.loadoutFn = WeaponController.start
						wb.loadoutIdx = idx
					end
				end
				if type(onInputFn) == "function" then
					local inpUps = debug.getupvalues(onInputFn)
					for idx, val in pairs(inpUps) do
						if type(val) == "function" then
							local info = debug.getinfo(val)
							local nm = info and info.name or ""
							if nm == "slash" and not wb.slash then
								wb.slash = val
							elseif nm == "equip" and not wb.equip then
								wb.equip = val
							elseif nm == "startReload" and not wb.startReload then
								wb.startReload = val
							end
						elseif not wb.loadoutFn and type(val) == "table" and type(WeaponsCfg) == "table" and type(val[1]) == "string" and WeaponsCfg[val[1]] ~= nil then
							wb.loadoutFn = onInputFn
							wb.loadoutIdx = idx
						end
					end
				end
			end
			if wb.startReload and type(WeaponsCfg) == "table" then
				local srUps = debug.getupvalues(wb.startReload)
				for idx, val in pairs(srUps) do
					if not wb.ammoTbl and type(val) == "table" then
						for k, entryRow in pairs(val) do
							if type(k) == "string" and WeaponsCfg[k] ~= nil and type(entryRow) == "table" and type(rawget(entryRow, "mag")) == "number" then
								wb.ammoTbl = val
								break
							end
						end
					elseif not wb.eqIdx and type(val) == "string" and WeaponsCfg[val] ~= nil then
						wb.eqIdx = idx
					end
				end
			end
		end)
		return wb.startReload ~= nil and wb.ammoTbl ~= nil and wb.eqIdx ~= nil
	end

	resolveWeaponReloadBridge()

	local function checkAndAutoSwitchWeapon(now: number)
		if not (state.autoSwitchWeapon or state.autoFarmMaster) or (now - wb.lastSwitch < 0.85) then
			return
		end
		if not resolveWeaponReloadBridge() or not wb.startReload or not wb.ammoTbl or not wb.eqIdx or not wb.equip or not wb.loadoutFn or not wb.loadoutIdx or type(WeaponsCfg) ~= "table" then
			return
		end
		local okKey, eqKey = pcall(debug.getupvalue :: any, wb.startReload, wb.eqIdx)
		if not okKey or type(eqKey) ~= "string" then
			return
		end
		local curCfg = WeaponsCfg[eqKey]
		local curAmmo = wb.ammoTbl[eqKey]
		if type(curCfg) ~= "table" or type(curAmmo) ~= "table" then
			return
		end
		if curCfg.Heat or curCfg.Recharge then
			return
		end
		if type(WeaponsCfg.endless) == "function" then
			local okEnd, isEnd = pcall(WeaponsCfg.endless, curCfg)
			if okEnd and isEnd then
				return
			end
		end
		if (tonumber(curAmmo.mag) or 0) > 0 or (tonumber(curAmmo.reserve) or 0) > 0 then
			return
		end
		local okLoad, loadout = pcall(debug.getupvalue :: any, wb.loadoutFn, wb.loadoutIdx)
		if not okLoad or type(loadout) ~= "table" then
			return
		end
		for _, otherKey in ipairs(loadout) do
			if type(otherKey) == "string" and otherKey ~= eqKey then
				local oCfg = WeaponsCfg[otherKey]
				local oAmmo = wb.ammoTbl[otherKey]
				local hasAmmo = false
				if type(oCfg) == "table" then
					if oCfg.Heat or oCfg.Recharge then
						hasAmmo = true
					elseif type(WeaponsCfg.endless) == "function" then
						local okE, isE = pcall(WeaponsCfg.endless, oCfg)
						if okE and isE then
							hasAmmo = true
						end
					end
				end
				if not hasAmmo and type(oAmmo) == "table" then
					hasAmmo = ((tonumber(oAmmo.mag) or 0) > 0) or ((tonumber(oAmmo.reserve) or 0) > 0)
				end
				if hasAmmo then
					wb.lastSwitch = now
					pcall(wb.equip, otherKey)
					return
				end
			end
		end
	end

	local function checkAndTriggerAutoMelee(now: number, myPos: Vector3, targetsBuf: { any }, count: number)
		local meleeCd = if state.fastMelee then 0.26 else 0.65
		if not isMissions or not (state.autoMelee or state.autoFarmMaster) or (now - wb.lastMelee < meleeCd) then
			return
		end
		if count <= 0 then
			return
		end
		if not wb.slash then
			resolveWeaponReloadBridge()
		end
		if not wb.slash then
			return
		end
		local meleeRange = math.clamp(tonumber(state.autoMeleeRange) or 6.5, 4.0, 7.5)
		for i = 1, count do
			local z = targetsBuf[i]
			if z and not z.thrall and typeof(z.position) == "Vector3" then
				local dy = math.abs(z.position.Y - myPos.Y)
				if dy <= 5.5 then
					local d = Vector3.new(z.position.X - myPos.X, 0, z.position.Z - myPos.Z).Magnitude
					if d <= meleeRange then
						wb.lastMelee = now
						pcall(wb.slash)
						return
					end
				end
			end
		end
	end

	local function checkAndTriggerAutoReload(now: number)
		if not (state.autoReload or state.autoFarmMaster) or (now - wb.lastReload < 0.12) then
			return
		end
		if resolveWeaponReloadBridge() and wb.startReload and wb.ammoTbl and wb.eqIdx then
			local okKey, eqKey = pcall(debug.getupvalue :: any, wb.startReload, wb.eqIdx)
			if okKey and type(eqKey) == "string" then
				local ammo = wb.ammoTbl[eqKey]
				if type(ammo) == "table" and type(ammo.mag) == "number" and ammo.mag <= 0 then
					wb.lastReload = now
					pcall(wb.startReload)
				end
			end
		elseif ReloadRemote and isMissions and (now - wb.lastReload > 1.2) then
			local ch = lp.Character
			local mag = lp:GetAttribute("Mag") or (ch and ch:GetAttribute("Mag"))
			if type(mag) == "number" and mag <= 0 then
				wb.lastReload = now
				ReloadRemote:FireServer()
			end
		end
	end

	local universalEngine = UF.AttachEngine(maid, state, {
		customFovSetter = function(fovVal: number?)
			if workspace.CurrentCamera then
				if fovVal then
					workspace.CurrentCamera.FieldOfView = fovVal
				elseif CameraController and type(CameraController.fov) == "number" then
					workspace.CurrentCamera.FieldOfView = CameraController.fov
				end
			end
		end,
	})

	if state.fullbright then
		universalEngine.ApplyFullbright(true)
	end
	if state.fpsBoost then
		universalEngine.ApplyFpsBoost(true)
	end

	-- ============================================================
	--  v3.7 Pro Engines (Implants Suite, Free +10x Rush, Self-Revive,
	--  Event Track/Pity Tracker, Smart Targeted Abilities & Gadgets)
	-- ============================================================
	;(function()
		local SPECIAL_WEIGHTS: { [string]: { [string]: number } } = {
			[IMPLANT_PRESET_BALANCED] = {
				Reaper = 100, Afterimage = 98, Void = 92, Phoenix = 85,
				GiantKiller = 76, Arc = 74, Mark = 70, Volatile = 68,
				Permafrost = 64, Executioner = 58, Tungsten = 56,
				Leech = 50, Failsafe = 52, Tempo = 48, Scavenger = 42,
				RedMist = 40, DeadMan = 28,
			},
			[IMPLANT_PRESET_BOSS] = {
				Afterimage = 100, GiantKiller = 96, Mark = 92, Reaper = 88,
				Executioner = 84, Tungsten = 76, Void = 72, Phoenix = 70,
				Tempo = 64, RedMist = 60, Arc = 55, Volatile = 50,
				Permafrost = 48, Failsafe = 44, Leech = 40, Scavenger = 38, DeadMan = 22,
			},
			[IMPLANT_PRESET_AOE] = {
				Void = 100, Afterimage = 96, Reaper = 92, Arc = 88,
				Volatile = 86, Permafrost = 78, Tungsten = 72, Phoenix = 68,
				GiantKiller = 64, Mark = 60, Tempo = 58, Executioner = 54,
				Leech = 50, Scavenger = 46, Failsafe = 44, RedMist = 36, DeadMan = 25,
			},
			[IMPLANT_PRESET_TANK] = {
				Phoenix = 100, Failsafe = 92, Permafrost = 86, Leech = 84,
				Void = 82, Reaper = 78, Afterimage = 74, GiantKiller = 64,
				Arc = 60, Volatile = 58, Mark = 54, Tempo = 52,
				RedMist = 50, Executioner = 46, Tungsten = 44, Scavenger = 42, DeadMan = 35,
			},
		}

		local STAT_WEIGHTS: { [string]: { [string]: number } } = {
			[IMPLANT_PRESET_BALANCED] = {
				Damage = 3.2, Head = 2.4, FireRate = 2.8, Reload = 1.8, Mag = 1.6,
				Health = 1.5, Armor = 2.2, Speed = 1.4, Ability = 1.3, Ultimate = 1.4, Gadget = 1.0,
			},
			[IMPLANT_PRESET_BOSS] = {
				Damage = 3.8, Head = 3.2, FireRate = 3.0, Reload = 2.0, Mag = 1.8,
				Ultimate = 1.4, Ability = 1.2, Armor = 1.2, Health = 1.0, Speed = 1.1, Gadget = 0.8,
			},
			[IMPLANT_PRESET_AOE] = {
				Damage = 3.0, FireRate = 2.8, Mag = 2.2, Reload = 2.2, Head = 1.8,
				Ability = 2.0, Ultimate = 2.2, Gadget = 1.8, Speed = 1.6, Armor = 1.2, Health = 1.1,
			},
			[IMPLANT_PRESET_TANK] = {
				Armor = 4.0, Health = 3.4, Speed = 2.5, Damage = 2.0, Reload = 1.8,
				Ability = 1.8, Ultimate = 1.6, FireRate = 1.6, Head = 1.2, Mag = 1.2, Gadget = 1.2,
			},
		}

		local TIER_LABELS = { "COMMON", "RARE", "EPIC", "LEGENDARY", "MYTHIC" }

		local function parseImplantsData(): { Items: { any }, Cases: { [string]: number }, On: { [string]: { number } }, Pity: { [string]: number } }
			local raw = lp:GetAttribute("Implants")
			if type(raw) == "string" and raw ~= "" then
				local ok, data = pcall(function()
					return HttpService:JSONDecode(raw)
				end)
				if ok and type(data) == "table" then
					return {
						Items = if type(data.Items) == "table" then data.Items else {},
						Cases = if type(data.Cases) == "table" then data.Cases else {},
						On = if type(data.On) == "table" then data.On else {},
						Pity = if type(data.Pity) == "table" then data.Pity else {},
					}
				end
			end
			return { Items = {}, Cases = {}, On = {}, Pity = {} }
		end

		local function getImplantWearerCount(data: any, implantId: number): number
			local count = 0
			if type(data.On) ~= "table" then
				return 0
			end
			for _, slots in pairs(data.On) do
				if type(slots) == "table" then
					for _, wornId in ipairs(slots) do
						if wornId == implantId then
							count += 1
							break
						end
					end
				end
			end
			return count
		end

		local function scoreImplantItem(item: any, presetName: string?): number
			if type(item) ~= "table" then
				return 0
			end
			local preset = presetName or tostring(state.implantBuildPreset or IMPLANT_PRESET_BALANCED)
			local spWeights = SPECIAL_WEIGHTS[preset] or SPECIAL_WEIGHTS[IMPLANT_PRESET_BALANCED]
			local stWeights = STAT_WEIGHTS[preset] or STAT_WEIGHTS[IMPLANT_PRESET_BALANCED]

			local tier = tonumber(item.Tier) or 3
			local specKey = tostring(item.Special or "")
			local specBase = spWeights[specKey] or 40

			local rollBonus = 0
			local specDef = V37.ImplantsCfg and V37.ImplantsCfg.Specials and V37.ImplantsCfg.Specials[specKey]
			if type(specDef) == "table" and type(specDef.Range) == "table" then
				local lo = tonumber(specDef.Range[1]) or 0
				local hi = tonumber(specDef.Range[2]) or lo
				local val = tonumber(item.Value) or lo
				if hi > lo then
					local frac = math.clamp((val - lo) / (hi - lo), 0, 1)
					if specDef.Least == true then
						frac = 1 - frac
					end
					rollBonus = frac * 22
				end
			end

			local linesScore = 0
			if type(item.Lines) == "table" then
				for _, lineRow in ipairs(item.Lines) do
					if type(lineRow) == "table" then
						local statKey = tostring(lineRow[1] or "")
						local statVal = tonumber(lineRow[2]) or 0
						local statTier = tonumber(lineRow[3]) or 3
						local w = stWeights[statKey] or 1.2
						linesScore += statVal * w + statTier * 4
					end
				end
			end

			return tier * 110 + specBase + rollBonus + linesScore
		end

		local function formatImplantShort(item: any): string
			if type(item) ~= "table" then
				return "ว่าง"
			end
			local tierTag = TIER_LABELS[tonumber(item.Tier) or 3] or "EPIC"
			local specKey = tostring(item.Special or "?")
			local specDef = V37.ImplantsCfg and V37.ImplantsCfg.Specials and V37.ImplantsCfg.Specials[specKey]
			local dispName = if type(specDef) == "table" and type(specDef.Name) == "string" then specDef.Name else specKey
			local valStr = if type(item.Value) == "number" then (" " .. tostring(item.Value)) else ""
			local statParts: { string } = {}
			if type(item.Lines) == "table" then
				for _, row in ipairs(item.Lines) do
					if type(row) == "table" then
						table.insert(statParts, string.format("%s+%s", tostring(row[1] or ""), tostring(row[2] or "")))
					end
				end
			end
			local lockMark = if item.Lock == true then "🔒" else ""
			return string.format(
				"%s[%s] %s%s%s",
				lockMark,
				string.sub(tierTag, 1, 3),
				dispName,
				valStr,
				if #statParts > 0 then (" (" .. table.concat(statParts, ", ") .. ")") else ""
			)
		end

		local function autoEquipBestImplants(manual: boolean?): (boolean, string)
			if not V37.ImplantsRemote then
				return false, "ไม่พบ Remote Implants"
			end
			local data = parseImplantsData()
			if #data.Items == 0 then
				return false, "ยังไม่มี Implant ในกระเป๋า"
			end
			local ranked: { { item: any, score: number } } = {}
			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" then
					table.insert(ranked, { item = item, score = scoreImplantItem(item, state.implantBuildPreset) })
				end
			end
			table.sort(ranked, function(a, b)
				return a.score > b.score
			end)
			if #ranked == 0 then
				return false, "ไม่พบ Implant ที่ใช้งานได้"
			end

			local pick1 = ranked[1].item
			local pick2: any = nil
			local pick1Spec = tostring(pick1.Special or "")
			local pick1Def = V37.ImplantsCfg and V37.ImplantsCfg.Specials and V37.ImplantsCfg.Specials[pick1Spec]
			local pick1Alone = type(pick1Def) == "table" and pick1Def.Alone == true
			for i = 2, #ranked do
				local cand = ranked[i].item
				local candSpec = tostring(cand.Special or "")
				if not (pick1Alone and candSpec == pick1Spec) then
					pick2 = cand
					break
				end
			end

			local applyAll = state.implantApplyAllOps ~= false
			local curClass = tostring(lp:GetAttribute("Class") or "")
			local curSlots = if type(data.On[curClass]) == "table" then data.On[curClass] else { 0, 0 }
			local changed = false

			if curSlots[1] ~= pick1.Id or applyAll then
				V37.ImplantsRemote:FireServer("Wear", pick1.Id, 1, applyAll)
				changed = true
				task.wait(0.22)
			end
			if pick2 and (curSlots[2] ~= pick2.Id or applyAll) then
				V37.ImplantsRemote:FireServer("Wear", pick2.Id, 2, applyAll)
				changed = true
			end

			local summary = string.format(
				"สวมใส่ดีที่สุด (%s): #1 %s%s",
				if applyAll then "ทุกตัวละคร" else curClass,
				formatImplantShort(pick1),
				if pick2 then (" | #2 " .. formatImplantShort(pick2)) else ""
			)
			if manual then
				WindUI:Notify({
					Title = "Implants Auto-Equip",
					Content = summary,
					Icon = "sparkles",
					Duration = 4,
				})
			end
			return changed, summary
		end

		local function getScrapCandidateIds(data: any): ({ number }, number)
			local ids: { number } = {}
			local estCredits = 0
			local scrapTbl = (V37.ImplantsCfg and V37.ImplantsCfg.Scrap) or { 100, 250, 600, 1500, 4000 }
			local mode = tostring(state.implantScrapMode or IMPLANT_SCRAP_EPIC)
			local includeLowLeg = (mode == IMPLANT_SCRAP_EPIC_LOW_LEG)

			-- Protect top 6 ranked Legendary/Mythic implants whenever scraping Tier 4
			local protectedTopIds: { [number]: boolean } = {}
			if includeLowLeg then
				local scored: { { id: number, score: number } } = {}
				for _, item in ipairs(data.Items) do
					if type(item) == "table" and type(item.Id) == "number" then
						table.insert(scored, { id = item.Id, score = scoreImplantItem(item, state.implantBuildPreset) })
					end
				end
				table.sort(scored, function(a, b)
					return a.score > b.score
				end)
				for i = 1, math.min(6, #scored) do
					protectedTopIds[scored[i].id] = true
				end
			end

			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" then
					local tier = tonumber(item.Tier) or 3
					local hasOffer = type(item.Offer) == "table" and type(item.Offer.Rolls) == "table"
					local isWorn = getImplantWearerCount(data, item.Id) > 0
					if item.Lock ~= true and not hasOffer and not isWorn and tier < 5 then
						local match = (tier <= 3) or (includeLowLeg and tier == 4 and not protectedTopIds[item.Id])
						if match then
							table.insert(ids, item.Id)
							estCredits += tonumber(scrapTbl[tier]) or 600
						end
					end
				end
			end
			return ids, estCredits
		end

		local function scrapWeakImplantsNow(manual: boolean?): (number, number)
			if not V37.ImplantsRemote then
				return 0, 0
			end
			local data = parseImplantsData()
			local ids, estCredits = getScrapCandidateIds(data)
			if #ids == 0 then
				if manual then
					WindUI:Notify({
						Title = "Implant Auto-Scrap",
						Content = "ไม่มี Implant ที่เข้าเกณฑ์ย่อย (ชิ้นที่สวมใส่/ล็อกไว้จะไม่ถูกแตะต้อง)",
						Icon = "info",
						Duration = 3,
					})
				end
				return 0, 0
			end
			V37.ImplantsRemote:FireServer("Scrap", ids)
			if manual then
				WindUI:Notify({
					Title = "Implants Scrapped!",
					Content = string.format("ย่อย %d ชิ้น ได้รับ +%s Credits!", #ids, formatNum(estCredits)),
					Icon = "trash-2",
					Duration = 3.5,
				})
			end
			return #ids, estCredits
		end

		local function openSelectedImplantCaseOnce(manual: boolean?): boolean
			if not V37.ImplantsRemote then
				return false
			end
			local data = parseImplantsData()
			local cap = (V37.ImplantsCfg and tonumber(V37.ImplantsCfg.Most)) or 60
			if #data.Items >= cap then
				if manual then
					WindUI:Notify({
						Title = "Implants Bag Full",
						Content = string.format("กระเป๋าเต็ม (%d/%d) — ย่อยชิ้นเก่าก่อนเปิดกล่องครับ", #data.Items, cap),
						Icon = "triangle-alert",
						Duration = 3.5,
					})
				end
				return false
			end
			local allowed: { [string]: boolean } = {
				Standard = state.implantOpenStandard ~= false,
				Elite = state.implantOpenElite == true,
				Mythic = state.implantOpenMythic == true,
			}
			for _, caseKind in ipairs({ "Standard", "Elite", "Mythic" }) do
				local cnt = tonumber(data.Cases[caseKind]) or 0
				if cnt > 0 and allowed[caseKind] then
					V37.ImplantsRemote:FireServer("Open", caseKind)
					if companionRef then
						companionRef.SendEvent("implant", "เปิดกล่อง " .. caseKind .. " Implant Case")
					end
					return true
				end
			end
			if manual then
				WindUI:Notify({
					Title = "Implant Cases",
					Content = "ไม่มีกล่อง Implant Case ในเกรดที่ติ๊กเลือกไว้",
					Icon = "info",
					Duration = 2.5,
				})
			end
			return false
		end

		local function scoreImplantLine(lineRow: any, presetName: string?): number
			if type(lineRow) ~= "table" then
				return 0
			end
			local preset = presetName or tostring(state.implantBuildPreset or IMPLANT_PRESET_BALANCED)
			local stWeights = STAT_WEIGHTS[preset] or STAT_WEIGHTS[IMPLANT_PRESET_BALANCED]
			local statKey = tostring(lineRow[1] or "")
			local statVal = tonumber(lineRow[2]) or 0
			local statTier = tonumber(lineRow[3]) or 3
			local w = stWeights[statKey] or 1.2
			return statVal * w + statTier * 4
		end

		local function getImplantReforgeCost(item: any): number
			if type(item) ~= "table" then
				return 7500
			end
			local rf = (V37.ImplantsCfg and V37.ImplantsCfg.Reforge) or { Grow = 1.5, Round = 50, Cost = { 0, 0, 2500, 7500, 20000 } }
			local costTbl = rf.Cost or { 0, 0, 2500, 7500, 20000 }
			local tier = tonumber(item.Tier) or 3
			local baseCost = tonumber(costTbl[tier]) or tonumber(costTbl[#costTbl]) or 7500
			local forged = tonumber(item.Forged) or 0
			local grow = tonumber(rf.Grow) or 1.5
			local roundStep = math.max(1, tonumber(rf.Round) or 50)
			return math.floor((baseCost * (grow ^ forged)) / roundStep + 0.5) * roundStep
		end

		local function resolvePendingImplantOffers(manual: boolean?): (number, string)
			if not V37.ImplantsRemote then
				return 0, "ไม่พบ Remote Implants"
			end
			local data = parseImplantsData()
			local resolved = 0
			local lastSummary = "ไม่มีข้อเสนอ Reforge ที่ค้างอยู่"
			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" and type(item.Offer) == "table" then
					local offer = item.Offer
					local lineIdx = tonumber(offer.Line)
					local rolls = offer.Rolls
					if lineIdx and type(rolls) == "table" and type(item.Lines) == "table" and type(item.Lines[lineIdx]) == "table" then
						local origLine = item.Lines[lineIdx]
						local origScore = scoreImplantLine(origLine, state.implantBuildPreset)
						local bestChoice = 0
						local bestScore = origScore
						local bestLine = origLine
						for rIdx, rollRow in ipairs(rolls) do
							if type(rollRow) == "table" then
								local rScore = scoreImplantLine(rollRow, state.implantBuildPreset)
								if rScore > bestScore + 0.01 then
									bestScore = rScore
									bestChoice = rIdx
									bestLine = rollRow
								end
							end
						end
						V37.ImplantsRemote:FireServer("Keep", item.Id, bestChoice)
						resolved += 1
						local origTxt = string.format("%s+%s (T%s)", tostring(origLine[1] or "?"), tostring(origLine[2] or "?"), tostring(origLine[3] or "?"))
						local pickTxt = string.format("%s+%s (T%s)", tostring(bestLine[1] or "?"), tostring(bestLine[2] or "?"), tostring(bestLine[3] or "?"))
						lastSummary = if bestChoice == 0
							then string.format("เก็บค่าเดิม %s (ดีกว่าผลสุ่มใหม่)", origTxt)
							else string.format("อัปเกรดสำเร็จ! %s → %s (+%.1f pts)", origTxt, pickTxt, bestScore - origScore)
					end
				end
			end
			if manual then
				V37.safeNotify({
					Title = "Implant Reforge Picker",
					Content = lastSummary,
					Icon = if resolved > 0 then "sparkles" else "info",
					Duration = 4,
				})
			end
			return resolved, lastSummary
		end

		local function smartReforgeEquippedSlot(slotIndex: number)
			if not V37.ImplantsRemote then
				V37.safeNotify({ Title = "Smart Reforge", Content = "ไม่พบ Remote Implants", Icon = "triangle-alert", Duration = 3 })
				return
			end
			if V37.reforgeBusy then
				V37.safeNotify({ Title = "Smart Reforge", Content = "กำลัง Reforge อยู่ กรุณารอสักครู่...", Icon = "info", Duration = 2.5 })
				return
			end
			local data = parseImplantsData()
			local curClass = tostring(lp:GetAttribute("Class") or "")
			local curSlots = if type(data.On[curClass]) == "table" then data.On[curClass] else {}
			local targetId = tonumber(curSlots[slotIndex])
			local targetItem: any = nil
			if targetId then
				for _, it in ipairs(data.Items) do
					if type(it) == "table" and it.Id == targetId then
						targetItem = it
						break
					end
				end
			end
			if not targetItem then
				V37.safeNotify({
					Title = "Smart Reforge",
					Content = string.format("ไม่พบ Implant ใน Slot %d ของ %s", slotIndex, curClass),
					Icon = "info",
					Duration = 3,
				})
				return
			end
			-- If this item already has an open Offer, resolve it first without spending Credits!
			if type(targetItem.Offer) == "table" and type(targetItem.Offer.Rolls) == "table" then
				resolvePendingImplantOffers(true)
				return
			end
			if type(targetItem.Lines) ~= "table" or #targetItem.Lines == 0 then
				V37.safeNotify({ Title = "Smart Reforge", Content = "Implant นี้ไม่มีแถวสเตตัสให้ Reforge", Icon = "info", Duration = 3 })
				return
			end

			-- Respect game's canForge rule: if Forge lock exists, only that line can be reforged; else pick weakest line
			local lineIdx: number? = nil
			if type(targetItem.Forge) == "number" and targetItem.Lines[targetItem.Forge] ~= nil then
				lineIdx = targetItem.Forge
			else
				local worstScore = math.huge
				for i, lRow in ipairs(targetItem.Lines) do
					local sc = scoreImplantLine(lRow, state.implantBuildPreset)
					if sc < worstScore then
						worstScore = sc
						lineIdx = i
					end
				end
			end
			if not lineIdx then
				return
			end

			local cost = getImplantReforgeCost(targetItem)
			local curCredits = tonumber(lp:GetAttribute("Credits")) or 0
			if curCredits < cost then
				V37.safeNotify({
					Title = "Credits ไม่พอสำหรับ Reforge",
					Content = string.format("ต้องใช้ %s Credits (มี %s)", formatNum(cost), formatNum(curCredits)),
					Icon = "triangle-alert",
					Duration = 3.5,
				})
				return
			end

			V37.reforgeBusy = true
			local origRow = targetItem.Lines[lineIdx]
			V37.safeNotify({
				Title = string.format("Smart Reforge Slot %d...", slotIndex),
				Content = string.format("กำลังสุ่มแถว #%d (%s+%s) ใช้ %s Credits...", lineIdx, tostring(origRow[1] or "?"), tostring(origRow[2] or "?"), formatNum(cost)),
				Icon = "sparkles",
				Duration = 2.5,
			})
			V37.ImplantsRemote:FireServer("Reforge", targetItem.Id, lineIdx)

			-- Wait for server to populate item.Offer, then automatically keep highest-scored roll!
			local deadline = os.clock() + 4.2
			local foundOffer = false
			while maid:IsAlive() and os.clock() < deadline do
				task.wait(0.25)
				local fresh = parseImplantsData()
				for _, it in ipairs(fresh.Items) do
					if type(it) == "table" and it.Id == targetItem.Id and type(it.Offer) == "table" and type(it.Offer.Rolls) == "table" then
						foundOffer = true
						break
					end
				end
				if foundOffer then
					break
				end
			end
			V37.reforgeBusy = false
			if foundOffer then
				resolvePendingImplantOffers(true)
			else
				V37.safeNotify({
					Title = "Smart Reforge",
					Content = "รอผลจากเซิร์ฟเวอร์เกินกำหนด (ถ้ามี Offer เด้งขึ้นระบบจะเลือกค่าที่ดีที่สุดให้อัตโนมัติ)",
					Icon = "info",
					Duration = 3.5,
				})
			end
		end

		local function autoLockHighTierImplantsOnce(): boolean
			if not V37.ImplantsRemote or state.autoLockHighImplants == false then
				return false
			end
			local minTier = if state.implantLockTierMode == IMPLANT_LOCK_LEG_MYTHIC then 4 else 5
			local data = parseImplantsData()
			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" and (tonumber(item.Tier) or 0) >= minTier and item.Lock ~= true then
					V37.ImplantsRemote:FireServer("Lock", item.Id)
					return true
				end
			end
			return false
		end

		local function buyImplantCaseWithCredits(caseKind: string)
			if not V37.ImplantsRemote then
				return
			end
			local cDef = V37.ImplantsCfg and V37.ImplantsCfg.Cases and V37.ImplantsCfg.Cases[caseKind]
			local price = (type(cDef) == "table" and tonumber(cDef.Price)) or (if caseKind == "Elite" then 30000 else 15000)
			local curCredits = tonumber(lp:GetAttribute("Credits")) or 0
			if curCredits < price then
				WindUI:Notify({
					Title = "Credits ไม่พอ",
					Content = string.format("ต้องการ %s Credits (มี %s)", formatNum(price), formatNum(curCredits)),
					Icon = "triangle-alert",
					Duration = 3,
				})
				return
			end
			V37.ImplantsRemote:FireServer("Buy", caseKind)
			WindUI:Notify({
				Title = "Bought Implant Case!",
				Content = string.format("ซื้อ %s Implant Case แล้ว (-%s Credits)", caseKind, formatNum(price)),
				Icon = "box",
				Duration = 3,
			})
		end

		local function buyCrateWithCredits(tierName: string)
			if not ShopRemote then
				return
			end
			local cDef = LootCfg and LootCfg.Crates and LootCfg.Crates[tierName]
			local price = type(cDef) == "table" and tonumber(cDef.Price)
			if not price or price <= 0 then
				return
			end
			local curCredits = tonumber(lp:GetAttribute("Credits")) or 0
			if curCredits < price then
				WindUI:Notify({
					Title = "Credits ไม่พอ",
					Content = string.format("ซื้อ %s Crate ต้องใช้ %s Credits (มี %s)", tierName, formatNum(price), formatNum(curCredits)),
					Icon = "triangle-alert",
					Duration = 3,
				})
				return
			end
			ShopRemote:FireServer("BuyCrate", tierName)
			WindUI:Notify({
				Title = "Crate Purchased!",
				Content = string.format("ซื้อ %s Crate แล้ว (-%s Credits)", tierName, formatNum(price)),
				Icon = "box",
				Duration = 3,
			})
		end

		-- Pure-Executor Free Strength Rush Status (zero capability stripping!)
		local function getStrengthRushStatus(): {
			activeLeft: number,
			freeIn: number,
			canClaimFree: boolean,
			inGroup: boolean,
			addMult: number,
			baseBoostMult: number,
			totalMult: number,
			isPaid: boolean,
		}
			local nowSrv = workspace:GetServerTimeNow()
			local rushCfg = (V37.RobuxCfg and V37.RobuxCfg.Rush) or { Add = 10, Bought = 20, Seconds = 600, Every = 3600 }
			local rushUntil = tonumber(lp:GetAttribute("RushUntil")) or 0
			local rushPaid = tonumber(lp:GetAttribute("RushPaid")) or 0
			local adAt = tonumber(lp:GetAttribute("AdAt")) or 0
			local inGroup = lp:GetAttribute("InGroup") == true
			local paidLeft = math.max(0, rushPaid - nowSrv)
			local freeLeft = math.max(0, rushUntil - nowSrv)
			local activeLeft = math.max(paidLeft, freeLeft)
			local freeIn = math.max(0, adAt + (tonumber(rushCfg.Seconds) or 600) + (tonumber(rushCfg.Every) or 3600) - nowSrv)
			local addMult = if paidLeft > 0 then (tonumber(rushCfg.Bought) or 20) elseif activeLeft > 0 then (tonumber(rushCfg.Add) or 10) else 0
			local boostsCount = math.max(
				tonumber(lp:GetAttribute("StrengthBoosts")) or 0,
				if lp:GetAttribute("PassStrength") == true then 4 else 0
			)
			local baseBoostMult = 2 ^ boostsCount
			return {
				activeLeft = activeLeft,
				freeIn = freeIn,
				canClaimFree = inGroup and activeLeft <= 0 and freeIn <= 0,
				inGroup = inGroup,
				addMult = addMult,
				baseBoostMult = baseBoostMult,
				totalMult = baseBoostMult + addMult,
				isPaid = paidLeft > 0,
			}
		end

		local function tryClaimFreeStrengthRush(manual: boolean?): boolean
			if not V37.RobuxRemote then
				return false
			end
			local rSt = getStrengthRushStatus()
			if not rSt.canClaimFree then
				if manual then
					local msg = if not rSt.inGroup
						then "ต้องเข้ากลุ่มเกม (ID: 15813754) ก่อนถึงจะกดรับ Free +10x Rush ได้"
						elseif rSt.activeLeft > 0 then string.format("Strength Rush กำลังทำงานอยู่ (+%dx • เหลือ %s)", rSt.addMult, formatDuration(rSt.activeLeft))
						else ("ยังไม่ถึงรอบรับฟรี — เหลือเวลา " .. formatDuration(rSt.freeIn))
					WindUI:Notify({ Title = "Free Strength Rush", Content = msg, Icon = "info", Duration = 3 })
				end
				return false
			end
			local now = os.clock()
			if not manual then
				if V37.rushNeedsGroup or now < (V37.rushBackoffUntil or 0) or (now - V37.lastRushClaimTry < 10.0) then
					return false
				end
				local mode = tostring(state.rushClaimMode or RUSH_MODE_ONLY_CURLING)
				if mode == RUSH_MODE_ONLY_CURLING then
					if not isCurling() then
						return false
					end
				elseif mode == RUSH_MODE_AUTO_MAT then
					if not isCurling() then
						local joined = joinGymMatNow()
						if not joined then
							return false
						end
						task.wait(0.35)
						if not isCurling() then
							return false
						end
					end
				end
			end
			V37.lastRushClaimTry = now
			V37.RobuxRemote:FireServer("ClaimRush")
			if manual then
				WindUI:Notify({
					Title = "Free +10x Strength Rush",
					Content = "ส่งคำขอรับ Free +10x Strength Rush แล้ว (รอเซิร์ฟเวอร์ยืนยัน)...",
					Icon = "flame",
					Duration = 2.5,
				})
			end
			return true
		end

		-- Safe Auto Self-Revive (ONLY uses FreeRevive or owned Revives tokens — NEVER opens Robux prompt!)
		local function checkAutoSelfRevive(now: number)
			if not isMissions or state.autoSelfRevive == false or not V37.RobuxRemote then
				V37.downedSince = nil
				return
			end
			if lp:GetAttribute("Downed") ~= true then
				V37.downedSince = nil
				return
			end
			local hasFree = lp:GetAttribute("FreeRevive") == true
			local stock = tonumber(lp:GetAttribute("Revives")) or 0
			if not hasFree and stock <= 0 then
				return
			end
			if not V37.downedSince then
				V37.downedSince = now
				return
			end
			if (now - V37.downedSince) >= 0.75 and (now - V37.lastSelfReviveTry) >= 2.5 then
				V37.lastSelfReviveTry = now
				V37.RobuxRemote:FireServer("Revive")
				WindUI:Notify({
					Title = "Auto Self-Revive!",
					Content = if hasFree then "ใช้สิทธิ์ Free Revive ชุบตัวเองอัตโนมัติแล้ว!" else string.format("ใช้ Revive Token ชุบตัวเองแล้ว (เหลือ %d)", math.max(0, stock - 1)),
					Icon = "heart-pulse",
					Duration = 3.5,
				})
			end
		end

		-- Smart Targeted Auto-Abilities (Q/E with ground TargetPos) & Auto-Gadget (Seq + C4 Auto-Detonate)
		local abilityTargetsBuf: { any } = {}
		local function runSmartAbilitiesAndGadgets(now: number, lastCastAt: number): number
			if not (state.autoAbilityQ or state.autoAbilityE or state.autoGadget or state.autoFarmMaster) then
				return lastCastAt
			end
			if not isMissions or not CameraController or CameraController.lobby or (now - lastCastAt < 0.85) then
				return lastCastAt
			end
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if not hrp or not hum or hum.Health <= 0 or lp:GetAttribute("Downed") == true or lp:GetAttribute("Floored") == true then
				return lastCastAt
			end

			table.clear(abilityTargetsBuf)
			if ZombieRenderer and type(ZombieRenderer.targets) == "function" then
				pcall(ZombieRenderer.targets, abilityTargetsBuf)
			end
			local zCount = #abilityTargetsBuf
			if zCount <= 0 then
				return lastCastAt
			end

			local myPos = hrp.Position
			local nearestPos: Vector3? = nil
			local nearestDist = math.huge
			local bossPos: Vector3? = nil
			local bossDist = math.huge
			for i = 1, zCount do
				local z = abilityTargetsBuf[i]
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local d = (z.position - myPos).Magnitude
					if d < nearestDist then
						nearestDist = d
						nearestPos = z.position
					end
					if type(z.cfg) == "table" and z.cfg.Boss == true and d < bossDist then
						bossDist = d
						bossPos = z.position
					end
				end
			end

			local target3d = if bossPos and bossDist <= 110 then bossPos else nearestPos
			local aimCf = CameraController.aimCFrame or (workspace.CurrentCamera and workspace.CurrentCamera.CFrame)
			if not aimCf then
				return lastCastAt
			end

			local origin = myPos + Vector3.new(0, 1.5, 0)
			local look = aimCf.LookVector
			if target3d then
				local toTgt = (target3d + Vector3.new(0, 2.0, 0)) - origin
				if toTgt.Magnitude > 0.2 then
					look = toTgt.Unit
				end
			end

			local nowSrv = workspace:GetServerTimeNow()
			if (state.autoAbilityQ or state.autoFarmMaster) and AbilityRemote then
				local readyAt = tonumber(lp:GetAttribute("AbilityQReady")) or math.huge
				if readyAt <= nowSrv then
					local abName = tostring(lp:GetAttribute("AbilityQ") or "")
					local abCfg = AbilitiesCfg and AbilitiesCfg[abName]
					local maxR = (type(abCfg) == "table" and tonumber(abCfg.Range)) or 140
					if not target3d or nearestDist <= maxR then
						if type(abCfg) == "table" and abCfg.Aimed == true then
							local spotPos = if abName == "Lifebloom" then myPos elseif target3d then target3d else (myPos + look * 20)
							AbilityRemote:FireServer("Q", origin, look, spotPos)
						else
							local castDir = look
							if type(abCfg) == "table" and abCfg.Kind == "MuleKick" and hum.MoveDirection.Magnitude > 0.1 then
								castDir = hum.MoveDirection.Unit
							end
							AbilityRemote:FireServer("Q", origin, castDir)
						end
						return now
					end
				end
			end

			if (state.autoAbilityE or state.autoFarmMaster) and AbilityRemote and AbilitiesCfg then
				local abName = tostring(lp:GetAttribute("AbilityE") or "")
				local abCfg = AbilitiesCfg[abName]
				local charge = tonumber(lp:GetAttribute("AbilityCharge")) or 0
				if type(abCfg) == "table" and type(abCfg.Charge) == "number" and charge >= abCfg.Charge then
					if abCfg.Aimed == true then
						local spotPos = target3d or (myPos + look * 20)
						AbilityRemote:FireServer("E", origin, look, spotPos)
					else
						local castDir = look
						if abCfg.Kind == "MuleKick" and hum.MoveDirection.Magnitude > 0.1 then
							castDir = hum.MoveDirection.Unit
						end
						AbilityRemote:FireServer("E", origin, castDir)
					end
					return now
				end
			end

			if (state.autoGadget or state.autoFarmMaster) and GadgetRemote then
				local gadgetName = tostring(lp:GetAttribute("Gadget") or "")
				local gCfg = V37.GadgetsCfg and V37.GadgetsCfg[gadgetName]
				if lp:GetAttribute("GadgetArmed") == true then
					if nearestDist <= 38 then
						GadgetRemote:FireServer("Use", 0, origin, look)
						return now
					end
				else
					local charges = tonumber(lp:GetAttribute("GadgetCharges")) or 0
					if charges > 0 then
						local shouldSkip = false
						local gKind = if type(gCfg) == "table" then tostring(gCfg.Kind or "") else ""
						if gadgetName == "MedStation" or gadgetName == "Lifeline" or gKind == "Mend" then
							local allyDown = false
							if gKind == "Mend" then
								for _, plr in ipairs(Players:GetPlayers()) do
									if plr ~= lp and plr:GetAttribute("Downed") == true then
										allyDown = true
										break
									end
								end
							end
							shouldSkip = (not allyDown) and ((hum.Health / math.max(1, hum.MaxHealth)) >= 0.78)
						elseif gadgetName == "AmmoCrate" then
							shouldSkip = (now - V37.lastAmmoCratePlace) < 42.0
						elseif gadgetName == "Floodlight" or gadgetName == "SmokeCanister" or gadgetName == "Grapnel" or gadgetName == "Parachute" or gKind == "Grapnel" then
							shouldSkip = true
						elseif gKind == "Place" and nearestDist > 42 then
							shouldSkip = true
						elseif nearestDist > 75 then
							shouldSkip = true
						end
						if not shouldSkip then
							if gadgetName == "AmmoCrate" then
								V37.lastAmmoCratePlace = now
							end
							V37.gadgetShotSeq += 1
							GadgetRemote:FireServer("Use", V37.gadgetShotSeq, origin, look)
							return now
						end
					end
				end
			end

			return lastCastAt
		end

		local function findEventXmasTreePos(): Vector3?
			local lobby = workspace:FindFirstChild("Lobby")
			if not lobby then
				return nil
			end
			local evName = (EventsCfg and type(EventsCfg.Current) == "string" and EventsCfg.Current) or "SlayBells"
			local decor = lobby:FindFirstChild(evName .. "Decor") or lobby:FindFirstChild("SlayBellsDecor")
			local treeFolder = decor and decor:FindFirstChild("Tree")
			local xmasTree = treeFolder and treeFolder:FindFirstChild("XmasTree")
			return if xmasTree then getItemWorldPos(xmasTree) else nil
		end

		local function claimDailyEventTreeGift(manual: boolean?): boolean
			if isMissions then
				if manual then
					V37.safeNotify({ Title = "Christmas Tree Gift", Content = "รับของขวัญใต้ต้นคริสต์มาสได้เฉพาะใน HQ เท่านั้น", Icon = "info", Duration = 3 })
				end
				return false
			end
			if lp:GetAttribute("EventGift") == true then
				if lp:GetAttribute("InGroup") == true and lp:GetAttribute("EventGroup") == false and EventRemote then
					EventRemote:FireServer("Group")
				end
				if manual then
					V37.safeNotify({ Title = "Christmas Tree Gift", Content = "วันนี้คุณรับของขวัญใต้ต้นคริสต์มาสครบแล้ว ✓ (+50 Bells + 5,000 Cr)", Icon = "check", Duration = 3 })
				end
				return false
			end
			local now = os.clock()
			if not manual and (now - V37.lastTreeGiftTry < 15.0) then
				return false
			end
			local treePos = findEventXmasTreePos()
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not treePos or not hrp then
				if manual then
					V37.safeNotify({ Title = "Christmas Tree Gift", Content = "ไม่พบต้นคริสต์มาสใน HQ", Icon = "info", Duration = 3 })
				end
				return false
			end
			V37.lastTreeGiftTry = now
			local wasCurling = isCurling()
			local origCf = hrp.CFrame
			local grabCf = CFrame.new(treePos + Vector3.new(0, 2.8, 3.0))
			local deadline = os.clock() + 0.85
			while maid:IsAlive() and hrp.Parent and os.clock() < deadline do
				if lp:GetAttribute("EventGift") == true then
					break
				end
				pcall(function()
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = grabCf
				end)
				task.wait(0.08)
			end
			if lp:GetAttribute("InGroup") == true and lp:GetAttribute("EventGroup") == false and EventRemote then
				EventRemote:FireServer("Group")
			end
			if hrp.Parent then
				pcall(function()
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = origCf
				end)
			end
			if wasCurling and not isCurling() then
				task.wait(0.15)
				pcall(joinGymMatNow)
			end
			local gotIt = lp:GetAttribute("EventGift") == true
			if gotIt or manual then
				V37.safeNotify({
					Title = if gotIt then "🎄 Christmas Tree Daily Gift!" else "Christmas Tree Gift",
					Content = if gotIt then "รับของขวัญประจำวันใต้ต้นคริสต์มาสแล้ว (+50 Slay Bells + 5,000 Credits)!" else "ลองเข้าใกล้ต้นคริสต์มาสแล้ว (รอเซิร์ฟเวอร์ยืนยัน)",
					Icon = "gift",
					Duration = 4,
				})
				if gotIt and companionRef then
					companionRef.SendEvent("event", "รับของขวัญต้นคริสต์มาสประจำวัน (+50 Bells + 5,000 Cr)")
				end
			end
			return gotIt
		end

		local function getWeekendStatusText(): string
			local wCfg = V37.WeekendCfg
			if type(wCfg) ~= "table" then
				return "ปกติ (1x)"
			end
			local nowSrv = workspace:GetServerTimeNow()
			local starts = tonumber(wCfg.Starts) or 0
			local ends = tonumber(wCfg.Ends) or 0
			local strMul = tonumber(wCfg.Strength) or 2
			local xpMul = tonumber(wCfg.Xp) or 2
			if starts > 0 and ends > nowSrv and nowSrv >= starts then
				return string.format("🔥 ACTIVE %dx STR • %dx XP (เหลือ %s)", strMul, xpMul, formatDuration(ends - nowSrv))
			elseif starts > nowSrv then
				return string.format("เริ่มใน %s (%dx STR • %dx XP)", formatDuration(starts - nowSrv), strMul, xpMul)
			end
			return "ปกติ (1x — รอรอบถัดไป)"
		end

		local function getEventTrackAndPitySummary(): string
			local bells = math.floor(tonumber(lp:GetAttribute("Bells")) or 0)
			local bellsEarned = math.floor(tonumber(lp:GetAttribute("BellsEarned")) or 0)
			local claimedStr = "," .. tostring(lp:GetAttribute("EventTrack") or "") .. ","
			local claimedCount = 0
			local totalTiers = 0
			local nextTierText = "ครบทุกขั้นแล้ว ✓"
			local evCfg: any = nil
			if EventsCfg and type(EventsCfg.get) == "function" then
				local okEv, evVal = pcall(EventsCfg.get)
				if okEv and type(evVal) == "table" then
					evCfg = evVal
				end
			end
			if evCfg and type(evCfg.Track) == "table" then
				totalTiers = #evCfg.Track
				for idx, tier in ipairs(evCfg.Track) do
					local isDone = string.find(claimedStr, "," .. tostring(idx) .. ",", 1, true) ~= nil
					if isDone then
						claimedCount += 1
					elseif nextTierText == "ครบทุกขั้นแล้ว ✓" and type(tier) == "table" then
						local need = tonumber(tier.Need) or 0
						local rewardParts: { string } = {}
						if tier.ImplantCase then table.insert(rewardParts, tostring(tier.ImplantCase) .. " Implant") end
						if tier.Crate then table.insert(rewardParts, tostring(tier.Crate) .. " Crate") end
						if tier.SkinCrate then table.insert(rewardParts, "Skin Crate") end
						if tier.Wrap then table.insert(rewardParts, "Wrap:" .. tostring(tier.Wrap)) end
						if tier.Plate then table.insert(rewardParts, "Plate:" .. tostring(tier.Plate)) end
						if tier.Frame then table.insert(rewardParts, "Frame:" .. tostring(tier.Frame)) end
						if tier.Title then table.insert(rewardParts, "Title:" .. tostring(tier.Title)) end
						nextTierText = string.format("ขั้น %d (%d/%d): %s", idx, bellsEarned, need, table.concat(rewardParts, " + "))
					end
				end
			end

			local eqDone = 0
			local eqTotal = 0
			local eqDetailParts: { string } = {}
			local rawEq = lp:GetAttribute("EventQuests")
			if type(rawEq) == "string" and rawEq ~= "" then
				local okEq, eqData = pcall(function() return HttpService:JSONDecode(rawEq) end)
				if okEq and type(eqData) == "table" and type(eqData.List) == "table" then
					local qListCfg = evCfg and type(evCfg.Quests) == "table" and evCfg.Quests.List
					eqTotal = #eqData.List
					for _, row in ipairs(eqData.List) do
						if type(row) == "table" then
							local qId = tonumber(row[1]) or 0
							local prog = math.floor(tonumber(row[2]) or 0)
							local claimed = row[3] == true
							if claimed then
								eqDone += 1
							end
							local qDef = qListCfg and qListCfg[qId]
							local goal = (type(qDef) == "table" and tonumber(qDef.Goal)) or 1
							local statShort = (type(qDef) == "table" and tostring(qDef.Stat or ("#" .. tostring(qId)))) or ("#" .. tostring(qId))
							local badge = if claimed then "✓" elseif prog >= goal then "CLAIM!" else string.format("%d/%d", prog, goal)
							table.insert(eqDetailParts, string.format("%s [%s]", statShort, badge))
						end
					end
				end
			end

			local pityStr = tostring(lp:GetAttribute("Pity") or "")
			local mutPity = tonumber(string.match(pityStr, "Mutagen=(%d+)")) or 0
			local mutPityNeed = (LootCfg and LootCfg.Pity and LootCfg.Pity.Mutagen and tonumber(LootCfg.Pity.Mutagen.After)) or 50
			local gId = tostring(lp:GetAttribute("GuildId") or "")
			local guildLine = if gId ~= "" then "Guild: เชื่อมต่อแล้ว (Auto-Claim ON)" else "Guild: ยังไม่ได้เข้ากิลด์"
			local treeGiftStatus = if lp:GetAttribute("EventGift") == true then "✓ รับแล้ว" else "🎁 พร้อมรับ (+50 Bells + 5k Cr)!"

			return string.format(
				"Slay Bells: %s (สะสม %s)  |  Event Track: %d/%d ขั้น\nรางวัลถัดไป: %s\nของขวัญต้นคริสต์มาสวันนี้: %s  |  Mutagen Pity: %d/%d\nEvent Quests (%d/%d): %s\n%s",
				formatNum(bells),
				formatNum(bellsEarned),
				claimedCount,
				totalTiers,
				nextTierText,
				treeGiftStatus,
				mutPity,
				mutPityNeed,
				eqDone,
				eqTotal,
				if #eqDetailParts > 0 then table.concat(eqDetailParts, " • ") else "-",
				guildLine
			)
		end

		local function getImplantsDashboardText(): string
			local data = parseImplantsData()
			local cap = (V37.ImplantsCfg and tonumber(V37.ImplantsCfg.Most)) or 60
			local curClass = tostring(lp:GetAttribute("Class") or "-")
			local byId: { [number]: any } = {}
			local mythicCnt = 0
			local legCnt = 0
			local epicCnt = 0
			local pendingOffers = 0
			local rankedTop: { { item: any, score: number } } = {}
			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" then
					byId[item.Id] = item
					local tr = tonumber(item.Tier) or 3
					if tr >= 5 then mythicCnt += 1 elseif tr == 4 then legCnt += 1 else epicCnt += 1 end
					if type(item.Offer) == "table" and type(item.Offer.Rolls) == "table" then
						pendingOffers += 1
					end
					table.insert(rankedTop, { item = item, score = scoreImplantItem(item, state.implantBuildPreset) })
				end
			end
			table.sort(rankedTop, function(a, b)
				return a.score > b.score
			end)
			local curSlots = if type(data.On[curClass]) == "table" then data.On[curClass] else {}
			local s1 = if type(curSlots[1]) == "number" then byId[curSlots[1]] else nil
			local s2 = if type(curSlots[2]) == "number" then byId[curSlots[2]] else nil

			local stdCases = tonumber(data.Cases.Standard) or 0
			local eliteCases = tonumber(data.Cases.Elite) or 0
			local mythCases = tonumber(data.Cases.Mythic) or 0
			local elitePity = tonumber(data.Pity.Elite) or 0
			local elitePityMax = (V37.ImplantsCfg and V37.ImplantsCfg.Cases and V37.ImplantsCfg.Cases.Elite and tonumber(V37.ImplantsCfg.Cases.Elite.Pity)) or 50
			local scrapIds, estCr = getScrapCandidateIds(data)
			local s1Rf = if s1 then (" • Reforge " .. formatNum(getImplantReforgeCost(s1)) .. " Cr") else ""
			local s2Rf = if s2 then (" • Reforge " .. formatNum(getImplantReforgeCost(s2)) .. " Cr") else ""

			local topLines: { string } = {}
			for i = 1, math.min(3, #rankedTop) do
				table.insert(topLines, string.format("#%d %s (%.0f pts)", i, formatImplantShort(rankedTop[i].item), rankedTop[i].score))
			end
			local offerTag = if pendingOffers > 0 then string.format("  |  ⚠ Pending Offer: %d", pendingOffers) else ""

			return string.format(
				"ตัวละครปัจจุบัน (%s)\n• Slot 1: %s%s\n• Slot 2: %s%s\nกระเป๋า: %d/%d (Mythic %d • Leg %d • Epic %d)  |  ย่อยได้: %d ชิ้น (+%s Cr)%s\nกล่อง Cases: Std %d • Elite %d • Mythic %d  |  Elite Pity: %d/%d (เหลือ %d)\nTop 3 ในกระเป๋า: %s",
				curClass,
				formatImplantShort(s1),
				s1Rf,
				formatImplantShort(s2),
				s2Rf,
				#data.Items,
				cap,
				mythicCnt,
				legCnt,
				epicCnt,
				#scrapIds,
				formatNum(estCr),
				offerTag,
				stdCases,
				eliteCases,
				mythCases,
				elitePity,
				elitePityMax,
				math.max(1, elitePityMax - elitePity),
				if #topLines > 0 then table.concat(topLines, " | ") else "-"
			)
		end

		local function runSystemDiagnostics(notifyUser: boolean?): string
			local remoteMap: { [string]: any } = {
				Gym = GymRemote, Rewards = RewardsRemote, Event = EventRemote, Codes = CodesRemote,
				Shop = ShopRemote, Loot = LootRemote, FastForward = FastForwardRemote, Reload = ReloadRemote,
				Ability = AbilityRemote, Gadget = GadgetRemote, UpgradeDraft = UpgradeDraftRemote,
				Replay = ReplayRemote, Continue = ContinueRemote, MissionResult = MissionResultRemote,
				Board = BoardRemote, Play = PlayRemote, Leave = LeaveRemote, Conquest = ConquestRemote,
				Raid = RaidRemote, SelectClass = SelectClassRemote, Implants = V37.ImplantsRemote,
				Guild = V37.GuildRemote, Robux = V37.RobuxRemote,
			}
			local rOk, rTot = 0, 0
			local missingR: { string } = {}
			for k, v in pairs(remoteMap) do
				rTot += 1
				if v ~= nil then rOk += 1 else table.insert(missingR, k) end
			end
			local modMap: { [string]: any } = {
				Camera = CameraController, Weapon = WeaponController, Zombie = ZombieRenderer,
				Upgrades = UpgradesMod, Danger = DangerMod, Mission = MissionMod,
				Strength = StrengthCfg, Weapons = WeaponsCfg, Operator = OperatorCfg,
				Implants = V37.ImplantsCfg, Events = EventsCfg, Rewards = RewardsCfg,
				Loot = LootCfg, Conquest = ConquestCfg, Weekend = V37.WeekendCfg,
			}
			local mOk, mTot = 0, 0
			local missingM: { string } = {}
			for k, v in pairs(modMap) do
				mTot += 1
				if v ~= nil then mOk += 1 else table.insert(missingM, k) end
			end
			local bridgeReady = resolveWeaponReloadBridge()
			local execName = "Unknown"
			if type(identifyexecutor) == "function" then
				local okE, n, v = pcall(identifyexecutor)
				if okE then
					execName = tostring(n) .. (if v then (" " .. tostring(v)) else "")
				end
			end
			local tid = if type(getthreadidentity) == "function" then getthreadidentity() else -1
			local report = string.format(
				"Executor: %s (Identity %d)  |  Zone: %s\nRemotes: %d/%d OK%s  |  Modules: %d/%d OK%s\nWeapon Bridge: %s  |  Config FS: %s  |  WS Companion: %s\nAPIs: Drawing=%s • Prompt=%s • QueueTP=%s • Request=%s",
				execName,
				tid,
				if isMissions then "MISSIONS" else "HQ",
				rOk,
				rTot,
				if #missingR > 0 then (" (ขาด: " .. table.concat(missingR, ",") .. ")") else "",
				mOk,
				mTot,
				if #missingM > 0 then (" (ขาด: " .. table.concat(missingM, ",") .. ")") else "",
				if bridgeReady then "READY ✓" else "STANDBY",
				if Config.HasFilesystem() then "READY ✓" else "MEMORY",
				if companionRef and companionRef.IsConnected() then "CONNECTED ✓" else "STANDBY",
				if typeof(Drawing) == "table" then "✓" else "✗",
				if type(fireproximityprompt) == "function" then "✓" else "✗",
				if type(queue_on_teleport) == "function" then "✓" else "✗",
				if type(request) == "function" or type(http_request) == "function" then "✓" else "✗"
			)
			if V37.DiagnosticsCard then
				pcall(function()
					V37.ensureUiIdentity()
					V37.DiagnosticsCard:SetDesc(report)
				end)
			end
			if notifyUser then
				V37.safeNotify({
					Title = "System Self-Check: " .. (if rOk == rTot and mOk == mTot then "100% HEALTHY ✓" else "CHECK DETAILS"),
					Content = string.format("Remotes %d/%d • Modules %d/%d • Bridge %s • Identity %d", rOk, rTot, mOk, mTot, if bridgeReady then "OK" else "Standby", tid),
					Icon = if rOk == rTot and mOk == mTot then "shield-check" else "triangle-alert",
					Duration = 4,
				})
			end
			return report
		end

		V37.parseImplantsData = parseImplantsData
		V37.scoreImplantItem = scoreImplantItem
		V37.scoreImplantLine = scoreImplantLine
		V37.getImplantReforgeCost = getImplantReforgeCost
		V37.resolvePendingImplantOffers = resolvePendingImplantOffers
		V37.smartReforgeEquippedSlot = smartReforgeEquippedSlot
		V37.formatImplantShort = formatImplantShort
		V37.autoEquipBestImplants = autoEquipBestImplants
		V37.scrapWeakImplantsNow = scrapWeakImplantsNow
		V37.openSelectedImplantCaseOnce = openSelectedImplantCaseOnce
		V37.autoLockHighTierImplantsOnce = autoLockHighTierImplantsOnce
		V37.buyImplantCaseWithCredits = buyImplantCaseWithCredits
		V37.buyCrateWithCredits = buyCrateWithCredits
		V37.getStrengthRushStatus = getStrengthRushStatus
		V37.tryClaimFreeStrengthRush = tryClaimFreeStrengthRush
		V37.checkAutoSelfRevive = checkAutoSelfRevive
		V37.runSmartAbilitiesAndGadgets = runSmartAbilitiesAndGadgets
		V37.claimDailyEventTreeGift = claimDailyEventTreeGift
		V37.getWeekendStatusText = getWeekendStatusText
		V37.getEventTrackAndPitySummary = getEventTrackAndPitySummary
		V37.getImplantsDashboardText = getImplantsDashboardText
		V37.runSystemDiagnostics = runSystemDiagnostics
	end)()

	-- ============================================================
	--  WebSocket Companion Attachment (Live Telemetry + Remote Control)
	-- ============================================================
	companionRef = ctx.Companion.Attach(maid, {
		version = entry.version,
		getEnabled = function()
			return g.companionEnabled ~= false
		end,
		getUrl = function()
			return g.companionUrl or "ws://127.0.0.1:8765"
		end,
		getTelemetry = function()
			local s = getGymStats()
			local zCount = if ZombieRenderer and type(ZombieRenderer.count) == "function" then ZombieRenderer.count() else 0
			return {
				gameId = entry.id,
				gameName = entry.name,
				zone = if isMissions then "MISSIONS" else "HQ",
				player = lp.DisplayName,
				username = lp.Name,
				profile = activeProfile,
				stats = {
					rebirths = s.rebirths,
					maxRebirths = s.maxRebirths,
					sessionRebirths = math.max(0, s.rebirths - startRebirths),
					strength = s.strength,
					strengthFormatted = formatNum(s.strength),
					strengthLevel = s.strengthLevel,
					rebirthAt = s.rebirthAt,
					progressPct = math.floor(math.clamp((s.strengthLevel / math.max(1, s.rebirthAt)) * 1000, 0, 1000)) / 10,
					eta = latestEtaStr,
					curlsPerSec = math.floor(getCurlsPerSec() * 100) / 100,
					skillPoints = s.skillPoints,
					credits = s.credits,
					creditsFormatted = formatNum(s.credits),
					bells = s.bells,
					operatorLevel = s.operatorLevel,
					curling = s.curling,
					zombieCount = zCount,
					rapidFireMult = if state.rapidFire then (tonumber(state.rapidFireMult) or 1.5) else 1.0,
					liveDps = math.floor((getRollingCombatMetrics()) + 0.5),
					bellsEarned = math.floor(tonumber(lp:GetAttribute("BellsEarned")) or 0),
					rushLeft = math.floor(V37.getStrengthRushStatus().activeLeft),
					implantCount = #V37.parseImplantsData().Items,
					elitePity = tonumber(V37.parseImplantsData().Pity.Elite) or 0,
				},
				toggles = {
					autoClick = state.autoClick,
					autoRebirth = state.autoRebirth,
					autoJoinMat = state.autoJoinMat,
					autoClaimFreeRush = state.autoClaimFreeRush,
					autoSpendSkills = state.autoSpendSkills,
					autoClaimRewards = state.autoClaimRewards,
					autoClaimGuildQuests = state.autoClaimGuildQuests,
					autoClaimTreeGift = state.autoClaimTreeGift,
					autoSelfRevive = state.autoSelfRevive,
					autoOpenImplantCases = state.autoOpenImplantCases,
					autoLockHighImplants = state.autoLockHighImplants,
					autoResolveImplantOffer = state.autoResolveImplantOffer,
					autoFastForward = state.autoFastForward,
					autoPickUpgrade = state.autoPickUpgrade,
					aimbotEnabled = state.aimbotEnabled,
					noRecoil = state.noRecoil,
					noShake = state.noShake,
					noSpread = state.noSpread,
					rapidFire = state.rapidFire,
					forceFullAuto = state.forceFullAuto,
					instantEquip = state.instantEquip,
					noWeaponSlow = state.noWeaponSlow,
					fastMelee = state.fastMelee,
					fastReload = state.fastReload,
					autoReload = state.autoReload,
					autoSwitchWeapon = state.autoSwitchWeapon,
					autoMelee = state.autoMelee,
					autoDodge = state.autoDodge,
					smartKiteEnabled = state.smartKiteEnabled,
					smartKiteAutoInMaster = state.smartKiteAutoInMaster,
					smartQuestLoadout = state.smartQuestLoadout,
					autoFarmMaster = state.autoFarmMaster,
					autoMissionWalk = state.autoMissionWalk,
					autoWalkSupply = state.autoWalkSupply,
					autoInteractF = state.autoInteractF,
					zombieEsp = state.zombieEsp,
					dangerEsp = state.dangerEsp,
				},
			}
		end,
		onCommand = function(action: string, data: { [string]: any })
			if action == "set_toggle" and type(data.key) == "string" and type(state[data.key]) == "boolean" then
				state[data.key] = data.value == true
				if data.key == "fastReload" or data.key == "autoFarmMaster" then
					applyFastReload(false)
				end
				if data.key == "noSpread" or data.key == "autoFarmMaster" then
					applyNoSpread(false)
				end
				if data.key == "rapidFire"
					or data.key == "forceFullAuto"
					or data.key == "instantEquip"
					or data.key == "noWeaponSlow"
					or data.key == "fastMelee" then
					applyWeaponOverdrive(false)
				end
				autoSave()
				V37.safeNotify({
					Title = "Companion Remote",
					Content = string.format("%s -> %s", data.key, if state[data.key] then "ON" else "OFF"),
					Icon = "globe",
					Duration = 2,
				})
			elseif action == "rebirth_now" then
				tryRebirth(true)
			elseif action == "claim_rush" then
				task.spawn(V37.tryClaimFreeStrengthRush, true)
			elseif action == "claim_tree" then
				task.spawn(V37.claimDailyEventTreeGift, true)
			elseif action == "equip_best_implants" then
				task.spawn(V37.autoEquipBestImplants, true)
			elseif action == "claim_all" then
				local c = claimAllRewardsAndChallenges() + claimAllEventRewards()
				V37.safeNotify({ Title = "Companion Remote", Content = "Claimed " .. tostring(c) .. " rewards!", Icon = "gift", Duration = 2.5 })
			elseif action == "join_mat" then
				task.spawn(joinGymMatNow)
			elseif action == "test_webhook" and Webhook.IsValidUrl(g.webhookUrl) then
				task.spawn(Webhook.SendTest, g.webhookUrl)
			end
		end,
	})

	-- ============================================================
	--  TAB 1: Gym & Skill (HQ)
	-- ============================================================
	local GymTab = Window:Tab({
		Title = t("tab_zday_gym"),
		Icon = "dumbbell",
	})

	local LiveGymCard = GymTab:Paragraph({
		Title = "สถานะการฝึกแบบสด (Live Gym Dashboard)",
		Desc = "กำลังโหลดข้อมูล...",
	})

	GymTab:Section({ Title = "ระบบ Gym อัตโนมัติ (HQ)" })

	GymTab:Toggle({
		Title = "Auto Click (Gym)",
		Desc = "คลิกเร่งยกน้ำหนักอัตโนมัติ (ไม่แย่งเมาส์ พับจอได้)",
		Icon = "zap",
		Value = state.autoClick,
		Callback = function(v: boolean)
			state.autoClick = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "Auto Rebirth",
		Desc = "รีเบิร์ดอัตโนมัติทันทีที่ Strength Level ถึงเป้า",
		Icon = "refresh-cw",
		Value = state.autoRebirth,
		Callback = function(v: boolean)
			state.autoRebirth = v
			autoSave()
		end,
	})

	GymTab:Slider({
		Title = "ความเร็วคลิก (Clicks / Sec)",
		Desc = "เซิร์ฟเวอร์รับสูงสุด 6/วิ — แนะนำ 7-8 เพื่อให้เต็มสปีดเสมอ",
		Value = { Min = 1, Max = 10, Default = state.clicksPerSec },
		Step = 1,
		Callback = function(v: number)
			state.clicksPerSec = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "Auto-Join เสื่อ Gym อัตโนมัติ",
		Desc = "หากอยู่ใน HQ และยังไม่ได้ขึ้นเสื่อ จะวาร์ปขึ้นเสื่อว่างให้อัตโนมัติ",
		Icon = "footprints",
		Value = state.autoJoinMat,
		Callback = function(v: boolean)
			state.autoJoinMat = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "เลือกเสื่อ Heavy Weights (+1.5x) ก่อนเสมอ (ถ้ามี Pass)",
		Desc = "หากมี Gamepass Heavy จะวาร์ปขึ้นเสื่อทอง +1.5x ให้อัตโนมัติ (ถ้าไม่มีจะใช้เสื่อปกติ)",
		Icon = "crown",
		Value = state.preferHeavyGymMat ~= false,
		Callback = function(v: boolean)
			state.preferHeavyGymMat = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "Auto รับฟรี +10x Strength Rush ทุกชั่วโมง",
		Desc = "กดรับบัฟ +10x Strength ฟรี (10 นาที) อัตโนมัติเมื่อคูลดาวน์ครบ (คูลดาวน์เซิร์ฟเวอร์ 60 นาทีหลังจบ • รอบละ 70 นาที)",
		Icon = "flame",
		Value = state.autoClaimFreeRush ~= false,
		Callback = function(v: boolean)
			state.autoClaimFreeRush = v
			V37.rushNeedsGroup = false
			autoSave()
		end,
	})

	GymTab:Dropdown({
		Title = "เงื่อนไขการกดรับ Free +10x Strength Rush (Smart Rush)",
		Desc = "แนะนำ 'เฉพาะตอนยกเวทบนเสื่อ' เพื่อไม่เสียเวลาบัฟ 10 นาทีฟรี หรือ 'วาร์ปขึ้นเสื่อ + กดรับ' เพื่อให้ฟาร์มยิมให้อัตโนมัติทุกชั่วโมง",
		Values = RUSH_MODE_CHOICES,
		Value = state.rushClaimMode or RUSH_MODE_ONLY_CURLING,
		Callback = function(v: string)
			state.rushClaimMode = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "พักการลงด่าน Auto-Farm ชั่วคราวระหว่างที่ Strength Rush ทำงาน",
		Desc = "ถ้าเปิดไว้ ตอนมีบัฟ +10x/+20x Rush จะอยู่ยกเวทใน HQ จนครบ 10 นาทีก่อนแล้วค่อยลงด่านต่อ (คุ้มค่าบัฟ 100%)",
		Icon = "shield",
		Value = state.rushPauseDeploy == true,
		Callback = function(v: boolean)
			state.rushPauseDeploy = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "แจ้งเตือนเมื่อ Rebirth สำเร็จ",
		Icon = "bell",
		Value = state.rebirthNotify,
		Callback = function(v: boolean)
			state.rebirthNotify = v
			autoSave()
		end,
	})

	GymTab:Button({
		Title = "วาร์ปขึ้นเสื่อ Gym ทันที",
		Icon = "dumbbell",
		Callback = function()
			local ok = joinGymMatNow()
			WindUI:Notify({
				Title = "Gym Teleport",
				Content = if ok then "ขึ้นเสื่อ Gym แล้ว!" else "ไม่พบเสื่อ Gym ว่าง (ต้องอยู่ในโซน HQ)",
				Icon = "dumbbell",
				Duration = 2.5,
			})
		end,
	})

	GymTab:Button({
		Title = "กดรับ Free +10x Strength Rush ตอนนี้",
		Desc = "รับบัฟ +10x Strength ฟรี 10 นาที (ฟรีทุก 60 นาที ไม่เสีย Robux)",
		Icon = "flame",
		Callback = function()
			V37.tryClaimFreeStrengthRush(true)
		end,
	})

	GymTab:Button({
		Title = "Rebirth ตอนนี้เลย",
		Icon = "sparkles",
		Callback = function()
			tryRebirth(true)
		end,
	})

	GymTab:Section({ Title = "Auto Skill Tree (56 สกิล)" })

	local presetNames = { "Gym & Farm", "Full DPS", "Survival & Tank", "Tactics & Abilities", "Auto Any Open" }
	GymTab:Dropdown({
		Title = "สายอัปสกิล (Skill Build Preset)",
		Desc = "เลือกแนวทางการใช้ Skill Points อัตโนมัติ",
		Values = presetNames,
		Value = state.skillPreset,
		Callback = function(v: string)
			state.skillPreset = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "Auto อัป Skill Tree อัตโนมัติ",
		Desc = "ใช้ Skill Points อัปสกิลตาม Preset ทันทีเมื่อมีแต้มพอ",
		Icon = "git-branch",
		Value = state.autoSpendSkills,
		Callback = function(v: boolean)
			state.autoSpendSkills = v
			autoSave()
		end,
	})

	GymTab:Button({
		Title = "อัปสกิลตาม Preset 1 ขั้นตอนนี้",
		Icon = "circle-plus",
		Callback = function()
			if not spendOneSkillPoint(false) then
				WindUI:Notify({
					Title = "Skill Tree",
					Content = "แต้มไม่พอ หรือสกิลใน Preset อัปครบหมดแล้ว",
					Icon = "info",
					Duration = 2.5,
				})
			end
		end,
	})

	GymTab:Section({ Title = "วาร์ปด่วนใน HQ (HQ Teleports)" })

	local hqSpotNames = { "Gym Mats", "Skill Tree", "Christmas Tree (Daily Gift)", "Shooting Range", "Gunsmith / Store", "Missions Table", "Lobby Spawn" }
	local selectedHqSpot = hqSpotNames[1]
	GymTab:Dropdown({
		Title = "จุดหมายใน HQ",
		Values = hqSpotNames,
		Value = selectedHqSpot,
		Callback = function(v: string)
			selectedHqSpot = v
		end,
	})

	GymTab:Button({
		Title = "วาร์ปไปจุดหมายที่เลือก",
		Icon = "map-pin",
		Callback = function()
			local spots = getHqWaypoints()
			local target = spots[selectedHqSpot]
			if target and teleportToCFrame(target) then
				V37.safeNotify({ Title = "HQ Teleport", Content = "วาร์ปไปยัง " .. selectedHqSpot .. " แล้ว", Icon = "map-pin", Duration = 2 })
			else
				V37.safeNotify({ Title = "HQ Teleport", Content = "ไม่พบจุดหมาย (ต้องอยู่ใน HQ)", Icon = "info", Duration = 2.5 })
			end
		end,
	})

	GymTab:Section({ Title = "ตรวจสอบสุขภาพระบบอัตโนมัติ (System Self-Check v3.8)" })

	V37.DiagnosticsCard = GymTab:Paragraph({
		Title = "สถานะการเชื่อมต่อ Remotes, Modules & Executor",
		Desc = "กำลังตรวจสอบระบบ...",
	})

	GymTab:Button({
		Title = "รัน System Health Check ตอนนี้",
		Desc = "เช็ก Remotes 23 ตัว, Modules 15 ตัว, Weapon Bridge, Identity และ Executor API ทั้งหมด",
		Icon = "shield-check",
		Callback = function()
			V37.runSystemDiagnostics(true)
		end,
	})

	-- ============================================================
	--  TAB 2: Rewards, Crates & Codes
	-- ============================================================
	local RewardsTab = Window:Tab({
		Title = t("tab_zday_rewards"),
		Icon = "gift",
	})

	local RewardsCard = RewardsTab:Paragraph({
		Title = "สถานะรางวัล, อีเวนต์ & กล่อง Crate",
		Desc = "กำลังตรวจสอบ...",
	})

	V37.EventTrackCard = RewardsTab:Paragraph({
		Title = "Slay Bells Event Track, Mutagen Pity & Guild",
		Desc = "กำลังโหลดข้อมูลอีเวนต์และกิลด์...",
	})

	RewardsTab:Section({ Title = "รับรางวัลอัตโนมัติ (Auto Claim)" })

	RewardsTab:Toggle({
		Title = "Auto Claim รางวัล Daily & Challenges",
		Desc = "รับล็อกอินรายวัน + เควสต์ Daily/Weekly/Vault ที่เสร็จแล้วอัตโนมัติ",
		Icon = "square-check",
		Value = state.autoClaimRewards,
		Callback = function(v: boolean)
			state.autoClaimRewards = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "Auto Claim รางวัล Event Track & Quests",
		Desc = "รับของรางวัลสายอีเวนต์ + เควสต์อีเวนต์ที่ทำครบจริง + โบนัสกลุ่มอัตโนมัติ",
		Icon = "calendar",
		Value = state.autoClaimEvents,
		Callback = function(v: boolean)
			state.autoClaimEvents = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "Auto Claim เควสกิลด์ที่เสร็จแล้ว (Guild Quests)",
		Desc = "กดรับแต้ม Guild Points จากเควสกิลด์ที่ทำครบแล้วอัตโนมัติ",
		Icon = "crown",
		Value = state.autoClaimGuildQuests ~= false,
		Callback = function(v: boolean)
			state.autoClaimGuildQuests = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "Auto รับของขวัญใต้ต้นคริสต์มาสประจำวัน (HQ)",
		Desc = "รับ +50 Slay Bells & +5,000 Credits ฟรีทุกวันอัตโนมัติเมื่ออยู่ HQ (วาร์ปไปรับและดีดกลับจุดเดิมใน 0.3 วิ)",
		Icon = "gift",
		Value = state.autoClaimTreeGift ~= false,
		Callback = function(v: boolean)
			state.autoClaimTreeGift = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "Auto เก็บกล่องของขวัญอีเวนต์ (ZY_Presents)",
		Desc = "เก็บกล่องของขวัญที่ดรอปในแมพให้อัตโนมัติ",
		Icon = "package",
		Value = state.autoCollectPresents,
		Callback = function(v: boolean)
			state.autoCollectPresents = v
			autoSave()
		end,
	})

	RewardsTab:Button({
		Title = "รับของขวัญใต้ต้นคริสต์มาสตอนนี้ (+50 Bells + 5,000 Cr)",
		Icon = "gift",
		Callback = function()
			task.spawn(V37.claimDailyEventTreeGift, true)
		end,
	})

	RewardsTab:Button({
		Title = "กดรับรางวัลทั้งหมดที่พร้อมตอนนี้ (Claim All)",
		Icon = "gift",
		Callback = function()
			local c1 = claimAllRewardsAndChallenges()
			local c2 = claimAllEventRewards()
			WindUI:Notify({
				Title = "Rewards Sweep",
				Content = string.format("ส่งคำสั่งรับรางวัลแล้ว %d รายการ (Daily/Quest: %d, Event: %d)", c1 + c2, c1, c2),
				Icon = "gift",
				Duration = 3,
			})
		end,
	})

	RewardsTab:Section({ Title = "Auto-Open Crates (เลือกเปิดแยกเกรด)" })

	RewardsTab:Toggle({
		Title = "เปิดใช้งาน Auto-Open Crates",
		Desc = "เปิดเฉพาะเกรดที่ติ๊กเลือกด้านล่าง (ปลอดภัย ไม่เปิด Mythic โดยไม่ตั้งใจ)",
		Icon = "box",
		Value = state.autoOpenCrates,
		Callback = function(v: boolean)
			state.autoOpenCrates = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "เปิด Standard Crate",
		Value = state.crateOpenStandard,
		Callback = function(v: boolean) state.crateOpenStandard = v; autoSave() end,
	})
	RewardsTab:Toggle({
		Title = "เปิด Military Crate",
		Value = state.crateOpenMilitary,
		Callback = function(v: boolean) state.crateOpenMilitary = v; autoSave() end,
	})
	RewardsTab:Toggle({
		Title = "เปิด Prototype Crate",
		Value = state.crateOpenPrototype,
		Callback = function(v: boolean) state.crateOpenPrototype = v; autoSave() end,
	})
	RewardsTab:Toggle({
		Title = "เปิด Mutagen Crate",
		Value = state.crateOpenMutagen,
		Callback = function(v: boolean) state.crateOpenMutagen = v; autoSave() end,
	})
	RewardsTab:Toggle({
		Title = "เปิด Mythic Crate (ระวัง! ใช้เมื่ออยากเปิดอัตโนมัติเท่านั้น)",
		Icon = "crown",
		Value = state.crateOpenMythic,
		Callback = function(v: boolean) state.crateOpenMythic = v; autoSave() end,
	})

	RewardsTab:Button({
		Title = "เปิดกล่องที่เลือก 1 กล่องตอนนี้",
		Icon = "sparkles",
		Callback = function()
			local n = openSelectedCratesOnce()
			WindUI:Notify({
				Title = "Crate Opener",
				Content = if n > 0 then "ส่งคำสั่งเปิดกล่องแล้ว!" else "ไม่มีกล่องในเกรดที่เลือกไว้",
				Icon = "box",
				Duration = 2.5,
			})
		end,
	})

	RewardsTab:Section({ Title = "ซื้อกล่อง Crate ด้วย Credits (ไม่ใช้ Robux)" })

	RewardsTab:Button({
		Title = "ซื้อ Mutagen Vault (20,000 Credits • ลุ้น Mythic + เก็บ Pity)",
		Icon = "crown",
		Callback = function()
			V37.buyCrateWithCredits("Mutagen")
		end,
	})

	RewardsTab:Button({
		Title = "ซื้อ Prototype Case (6,000 Credits)",
		Icon = "box",
		Callback = function()
			V37.buyCrateWithCredits("Prototype")
		end,
	})

	RewardsTab:Button({
		Title = "ซื้อ Military Crate (2,500 Credits)",
		Icon = "box",
		Callback = function()
			V37.buyCrateWithCredits("Military")
		end,
	})

	RewardsTab:Button({
		Title = "ซื้อ Standard Crate (1,000 Credits)",
		Icon = "box",
		Callback = function()
			V37.buyCrateWithCredits("Standard")
		end,
	})

	RewardsTab:Section({ Title = "ระบบใส่โค้ด (Codes)" })

	RewardsTab:Button({
		Title = "ใส่โค้ดฟรีทั้งหมดอัตโนมัติ (" .. tostring(#ACTIVE_CODES) .. " โค้ด)",
		Desc = table.concat(ACTIVE_CODES, " • "),
		Icon = "ticket",
		Callback = function()
			if not CodesRemote then
				return
			end
			task.spawn(function()
				for _, code in ipairs(ACTIVE_CODES) do
					CodesRemote:FireServer("Redeem", code)
					task.wait(0.6)
				end
				WindUI:Notify({
					Title = "Codes Redeemed",
					Content = "ส่งโค้ดทั้งหมดเรียบร้อยแล้ว (" .. table.concat(ACTIVE_CODES, ", ") .. ")",
					Icon = "ticket",
					Duration = 3.5,
				})
			end)
		end,
	})

	local customCode = ""
	RewardsTab:Input({
		Title = "ใส่โค้ดเพิ่มเติม (Custom Code)",
		Placeholder = "พิมพ์โค้ดที่นี่...",
		Callback = function(v: string)
			customCode = v or ""
		end,
	})

	RewardsTab:Button({
		Title = "ส่งโค้ดที่พิมพ์ (Redeem)",
		Icon = "send",
		Callback = function()
			local trimmed = (string.gsub(customCode, "^%s*(.-)%s*$", "%1"))
			if trimmed == "" or not CodesRemote then
				return
			end
			CodesRemote:FireServer("Redeem", trimmed)
			WindUI:Notify({ Title = "Redeem Code", Content = "ส่งโค้ด: " .. trimmed, Icon = "ticket", Duration = 2.5 })
		end,
	})

	-- ============================================================
	--  TAB 3: Implants Manager & Automation Suite (v3.7.0)
	-- ============================================================
	;(function()
		local ImplantsTab = Window:Tab({
			Title = t("tab_zday_implants"),
			Icon = "layers",
		})

		V37.ImplantsCard = ImplantsTab:Paragraph({
			Title = "สถานะ Implants, กล่อง Case & Elite Mythic Pity (Live)",
			Desc = "กำลังอ่านข้อมูล Implants...",
		})

		ImplantsTab:Section({ Title = "1. จัดชุด Implant ที่ดีที่สุดอัตโนมัติ (Smart Best Equip)" })

		ImplantsTab:Dropdown({
			Title = "สายการประเมินคะแนน (Implant Build Preset)",
			Desc = "จัดอันดับ Special (Reaper/Afterimage/Void/Phoenix/GiantKiller/Arc) + ค่าสเตตัสตามสายที่เลือก",
			Values = IMPLANT_PRESET_CHOICES,
			Value = state.implantBuildPreset or IMPLANT_PRESET_BALANCED,
			Callback = function(v: string)
				state.implantBuildPreset = v
				autoSave()
			end,
		})

		ImplantsTab:Toggle({
			Title = "สวมใส่ชุดที่ดีที่สุดให้ทุกตัวละครพร้อมกัน (Apply to ALL Operators)",
			Desc = "เปิด = ใส่ Slot 1 & 2 ให้ทุกตัวละครในคลัง | ปิด = ใส่เฉพาะตัวละครที่ถืออยู่ตอนนี้",
			Icon = "users",
			Value = state.implantApplyAllOps ~= false,
			Callback = function(v: boolean)
				state.implantApplyAllOps = v
				autoSave()
			end,
		})

		ImplantsTab:Button({
			Title = "สวมใส่ 2 Implant ที่ดีที่สุดทันที (Auto-Equip Best 2)",
			Desc = "คำนวณคะแนนทุกชิ้นในกระเป๋า (ไม่ซ้อน Special แบบ Alone) และสวมใส่ให้อัตโนมัติในคลิกเดียว",
			Icon = "sparkles",
			Callback = function()
				task.spawn(function()
					V37.autoEquipBestImplants(true)
				end)
			end,
		})

		ImplantsTab:Section({ Title = "2. เปิดกล่อง Implant Cases & ระบบล็อกกันพลาด (Auto-Lock)" })

		ImplantsTab:Toggle({
			Title = "เปิดใช้งาน Auto-Open Implant Cases",
			Desc = "เปิดกล่องเฉพาะเกรดที่ติ๊กด้านล่างอัตโนมัติ (หยุดเองเมื่อกระเป๋าใกล้เต็ม 60/60)",
			Icon = "box",
			Value = state.autoOpenImplantCases == true,
			Callback = function(v: boolean)
				state.autoOpenImplantCases = v
				autoSave()
			end,
		})

		ImplantsTab:Toggle({
			Title = "เปิด Standard Implant Case (Epic / 8% Leg)",
			Value = state.implantOpenStandard ~= false,
			Callback = function(v: boolean)
				state.implantOpenStandard = v
				autoSave()
			end,
		})

		ImplantsTab:Toggle({
			Title = "เปิด Elite Implant Case (Legendary / 5% Mythic • Pity 50)",
			Icon = "sparkles",
			Value = state.implantOpenElite == true,
			Callback = function(v: boolean)
				state.implantOpenElite = v
				autoSave()
			end,
		})

		ImplantsTab:Toggle({
			Title = "เปิด Mythic Implant Case (100% Mythic)",
			Icon = "crown",
			Value = state.implantOpenMythic == true,
			Callback = function(v: boolean)
				state.implantOpenMythic = v
				autoSave()
			end,
		})

		ImplantsTab:Button({
			Title = "เปิดกล่อง Implant Case ที่เลือก 1 กล่องตอนนี้",
			Icon = "box",
			Callback = function()
				V37.openSelectedImplantCaseOnce(true)
			end,
		})

		ImplantsTab:Toggle({
			Title = "Auto-Lock ชิ้นระดับสูงอัตโนมัติ (กันเผลอย่อยทิ้ง)",
			Desc = "ล็อกชิ้นระดับ Mythic (หรือ Legendary+Mythic) ให้อัตโนมัติทันทีที่มีในกระเป๋า",
			Icon = "shield-check",
			Value = state.autoLockHighImplants ~= false,
			Callback = function(v: boolean)
				state.autoLockHighImplants = v
				autoSave()
			end,
		})

		ImplantsTab:Dropdown({
			Title = "ระดับขั้นต่ำสำหรับ Auto-Lock",
			Values = IMPLANT_LOCK_CHOICES,
			Value = state.implantLockTierMode or IMPLANT_LOCK_MYTHIC,
			Callback = function(v: string)
				state.implantLockTierMode = v
				autoSave()
			end,
		})

		ImplantsTab:Section({ Title = "3. ย่อยชิ้นส่วนเกินเป็น Credits (Safe Auto-Scrap)" })

		ImplantsTab:Toggle({
			Title = "เปิดใช้งาน Safe Auto-Scrap อัตโนมัติ",
			Desc = "ย่อยเฉพาะชิ้นที่ไม่ได้ล็อก + ไม่ได้สวมใส่บนตัวละครใดๆ + ไม่ใช่ Mythic (ปิดไว้เป็นค่าเริ่มต้นเพื่อความปลอดภัย)",
			Icon = "trash-2",
			Value = state.autoScrapWeakImplants == true,
			Callback = function(v: boolean)
				state.autoScrapWeakImplants = v
				autoSave()
			end,
		})

		ImplantsTab:Dropdown({
			Title = "เกณฑ์การย่อย Implant (Scrap Filter)",
			Desc = "Epic Only = ย่อยเฉพาะสีม่วง (600 Cr) | +Low Legendary = ย่อยสีทองที่ไม่ติด Top 6 ด้วย (1,500 Cr)",
			Values = IMPLANT_SCRAP_CHOICES,
			Value = state.implantScrapMode or IMPLANT_SCRAP_EPIC,
			Callback = function(v: string)
				state.implantScrapMode = v
				autoSave()
			end,
		})

		ImplantsTab:Button({
			Title = "ย่อย Implant ที่เข้าเกณฑ์ตอนนี้ (Scrap Matching Now)",
			Desc = "ปลอดภัย 100%: ข้ามทุกชิ้นที่ล็อกไว้, สวมใส่อยู่, รอ Reforge หรือเป็นระดับ Mythic",
			Icon = "trash-2",
			Callback = function()
				V37.scrapWeakImplantsNow(true)
			end,
		})

		ImplantsTab:Section({ Title = "4. ซื้อกล่อง Implant Case ด้วย Credits (ไม่ใช้ Robux)" })

		ImplantsTab:Button({
			Title = "ซื้อ Elite Implant Case (30,000 Credits • การันตี Leg / Pity 50 Mythic)",
			Icon = "crown",
			Callback = function()
				V37.buyImplantCaseWithCredits("Elite")
			end,
		})

		ImplantsTab:Button({
			Title = "ซื้อ Standard Implant Case (15,000 Credits • Epic / 8% Leg)",
			Icon = "box",
			Callback = function()
				V37.buyImplantCaseWithCredits("Standard")
			end,
		})

		ImplantsTab:Section({ Title = "5. Smart Implant Reforge AI (สุ่มอัปเกรดสเตตัสอัตโนมัติ)" })

		ImplantsTab:Toggle({
			Title = "Auto-Pick ผลลัพธ์ Reforge ที่คะแนนสูงสุดอัตโนมัติ",
			Desc = "หากมีข้อเสนอ Reforge ค้างอยู่ ระบบจะเทียบคะแนน Original vs Roll 1 vs Roll 2 ตามสายที่เลือกและเก็บตัวที่ดีที่สุดทันที",
			Icon = "sparkles",
			Value = state.autoResolveImplantOffer ~= false,
			Callback = function(v: boolean)
				state.autoResolveImplantOffer = v
				autoSave()
			end,
		})

		ImplantsTab:Button({
			Title = "Smart Reforge แถวที่อ่อนที่สุด — Slot 1 (ใช้ Credits)",
			Desc = "เลือกแถวสเตตัสที่คะแนนต่ำสุดของ Implant Slot 1 แล้วสุ่ม Reforge พร้อมเลือกผลที่ดีที่สุดให้อัตโนมัติ",
			Icon = "refresh-cw",
			Callback = function()
				task.spawn(V37.smartReforgeEquippedSlot, 1)
			end,
		})

		ImplantsTab:Button({
			Title = "Smart Reforge แถวที่อ่อนที่สุด — Slot 2 (ใช้ Credits)",
			Desc = "เลือกแถวสเตตัสที่คะแนนต่ำสุดของ Implant Slot 2 แล้วสุ่ม Reforge พร้อมเลือกผลที่ดีที่สุดให้อัตโนมัติ",
			Icon = "refresh-cw",
			Callback = function()
				task.spawn(V37.smartReforgeEquippedSlot, 2)
			end,
		})

		ImplantsTab:Button({
			Title = "เลือก Offer ที่ค้างอยู่ในกระเป๋าตอนนี้ (Resolve Offers)",
			Icon = "check",
			Callback = function()
				V37.resolvePendingImplantOffers(true)
			end,
		})
	end)()

	-- ============================================================
	--  TAB 3: Combat (Missions & Shooting Range)
	-- ============================================================
	local CombatTab = Window:Tab({
		Title = t("tab_zday_combat"),
		Icon = "crosshair",
	})

	local CombatStatsCard = CombatTab:Paragraph({
		Title = "สถานะปืน & อัตราการยิงแบบสด (Live Weapon & DPS)",
		Desc = "กำลังอ่านข้อมูลปืนที่ถืออยู่...",
	})

	CombatTab:Section({ Title = "เร่งอัตราการยิง & ปรับแต่งปืนขั้นสุด (Weapon Overdrive)" })

	CombatTab:Toggle({
		Title = "เร่งอัตราการยิง ยิงรัวขึ้น (Rapid Fire / Fire Rate Boost)",
		Desc = "เร่ง RPM + ตัดดีเลย์ Burst/Pump/Bolt + ปั่น Minigun ทันที + ชาร์จไวขึ้น (คืนค่าเดิมเมื่อปิด)",
		Icon = "flame",
		Value = state.rapidFire,
		Callback = function(v: boolean)
			state.rapidFire = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ตัวคูณอัตราการยิง (Fire Rate Multiplier x)",
		Desc = "1.2x–1.8x = จุดสมดุลเซิร์ฟเวอร์รับดาเมจเต็ม DPS พุ่งสุด | 2.0x–5.0x = รัวสุดขีด (เหมาะกับปืนช้า/ลูกซอง/สไนเปอร์)",
		Value = { Min = 1.1, Max = 5.0, Default = state.rapidFireMult },
		Step = 0.1,
		Callback = function(v: number)
			state.rapidFireMult = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "บังคับยิงออโต้ทุกปืน (Force Full-Auto)",
		Desc = "เปลี่ยนปืน Semi / Burst / Pump / Bolt ทุกกระบอกให้กดค้างยิงรัวต่อเนื่องได้ทันที (เช่น RedGiant, Deagle, Sunderlance)",
		Icon = "zap",
		Value = state.forceFullAuto,
		Callback = function(v: boolean)
			state.forceFullAuto = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "สลับปืนทันทีไม่ติดดีเลย์ (Instant Weapon Swap)",
		Desc = "ลดเวลาหยิบปืน EquipTime เหลือ 0.04 วิ (เดิม 0.35–0.90 วิ) ช่วยให้สลับปืนยิงต่อได้ทันที",
		Icon = "refresh-cw",
		Value = state.instantEquip,
		Callback = function(v: boolean)
			state.instantEquip = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "วิ่งเต็มสปีดขณะถือปืนหนัก/เล็ง (No Weapon Slowdown)",
		Desc = "ยกเลิกการลดความเร็วเดินเวลาถือปืนหนักหรือเล็ง ADS (Overheart, Sunderlance, M82, LMG เดินไวพริ้ว)",
		Icon = "gauge",
		Value = state.noWeaponSlow,
		Callback = function(v: boolean)
			state.noWeaponSlow = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ฟันมีดไวขึ้น (Fast Melee)",
		Desc = "ลดคูลดาวน์มีดจาก 0.60 วิ เหลือ 0.25 วิ และเร่งรอบ Auto-Melee ผลักซอมบี้รัวขึ้น",
		Icon = "swords",
		Value = state.fastMelee,
		Callback = function(v: boolean)
			state.fastMelee = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "ปรับแต่งปืนและกล้อง (Weapon Mods)" })

	CombatTab:Toggle({
		Title = "ปืนนิ่ง ไม่มีแรงดีด (No Recoil)",
		Desc = "ปิดแรงดีดปืนผ่าน CameraController (คืนค่าเดิมเมื่อปิด)",
		Icon = "target",
		Value = state.noRecoil,
		Callback = function(v: boolean)
			state.noRecoil = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ปิดหน้าจอสั่น (No Camera Shake)",
		Desc = "ปิดแรงสั่นจากระเบิด, ปืน และบอส",
		Icon = "shield-check",
		Value = state.noShake,
		Callback = function(v: boolean)
			state.noShake = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "กระสุนไม่บาน เลเซอร์ 100% (No Spread)",
		Desc = "ลดค่าความบานกระสุนทุกปืน (ยิงขณะวิ่ง/กระโดด + ลูกซองกลุ่มแน่นสุด คืนค่าเดิมเมื่อปิด)",
		Icon = "crosshair",
		Value = state.noSpread,
		Callback = function(v: boolean)
			state.noSpread = v
			applyNoSpread(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ยิงอัตโนมัติเมื่อล็อกซอมบี้ (Auto-Fire)",
		Desc = "ยิงอัตโนมัติทันทีเมื่อเป้าตรงซอมบี้ (รองรับทุกระบบปืน)",
		Icon = "flame",
		Value = state.autoFire,
		Callback = function(v: boolean)
			state.autoFire = v
			if not v and WeaponController then
				WeaponController.autoFire = false
			end
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "รีโหลดอัตโนมัติเมื่อกระสุนหมด (Auto-Reload)",
		Desc = "สั่งรีโหลดทันทีที่กระสุนหมดแม็ก (ผ่าน WeaponController จริง ไม่ต้องรอดีเลย์)",
		Icon = "rotate-cw",
		Value = state.autoReload,
		Callback = function(v: boolean)
			state.autoReload = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "รีโหลดกระสุนไวขึ้น (Fast Reload)",
		Desc = "ลดเวลารีโหลดปืนทุกชนิด (แม็กกาซีน, ลูกซองทีละนัด, ปืนชาร์จ และปืนความร้อน)",
		Icon = "zap",
		Value = state.fastReload,
		Callback = function(v: boolean)
			state.fastReload = v
			applyFastReload(false)
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ความเร็วรีโหลด (Reload Speed x)",
		Desc = "1.5x–4.0x = สมูทเป็นธรรมชาติ, 5.0x–10.0x = รีโหลดไวมาก (เกือบ Instant)",
		Value = { Min = 1.5, Max = 10.0, Default = state.fastReloadSpeed },
		Step = 0.5,
		Callback = function(v: number)
			state.fastReloadSpeed = v
			applyFastReload(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "สลับปืนอัตโนมัติเมื่อกระสุนหมดเกลี้ยง (Auto-Switch Weapon)",
		Desc = "เมื่อปืนหลักหมดทั้งแม็กและกระสุนสำรอง จะสลับไปปืนรองที่มีกระสุนให้อัตโนมัติ (เหมาะมากสำหรับ Stadium เวฟลึก)",
		Icon = "refresh-cw",
		Value = state.autoSwitchWeapon,
		Callback = function(v: boolean)
			state.autoSwitchWeapon = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ฟันมีดผลักซอมบี้อัตโนมัติเมื่อเข้าประชิดตัว (Auto-Melee / Knife)",
		Desc = "ฟันมีดอัตโนมัติเมื่อซอมบี้เข้าประชิดตัว (ดาเมจ + ผลักกระเด็น Shove 14)",
		Icon = "swords",
		Value = state.autoMelee,
		Callback = function(v: boolean)
			state.autoMelee = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะฟันมีดอัตโนมัติ (Auto-Melee Range studs)",
		Desc = "ระยะมีดสูงสุดของเกมคือ 7.5 studs (แนะนำ 6.0–7.0 studs)",
		Value = { Min = 4.0, Max = 7.5, Default = state.autoMeleeRange },
		Step = 0.5,
		Callback = function(v: number)
			state.autoMeleeRange = v
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "PvE Aimbot — ยิงซอมบี้ใกล้ตัวที่สุด (Zombies & Bosses)" })

	CombatTab:Toggle({
		Title = "เปิดใช้งาน PvE Aimbot",
		Desc = "ช่วยเล็งหัว/ตัวซอมบี้ผ่านระบบกล้องของเกม (แก้ Parallax ระยะประชิดแล้ว)",
		Icon = "crosshair",
		Value = state.aimbotEnabled,
		Callback = function(v: boolean)
			state.aimbotEnabled = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "โหมดการล็อก (Aim Mode)",
		Values = { "Soft Aim (Smooth)", "Instant Lock" },
		Value = state.aimbotMode,
		Callback = function(v: string)
			state.aimbotMode = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "เงื่อนไขการทำงาน (Activation)",
		Values = { "Hold Right Click (ADS)", "Hold Left Click (Shoot)", "Always On" },
		Value = state.aimbotActivation,
		Callback = function(v: string)
			state.aimbotActivation = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "จุดที่เล็ง (Target Part)",
		Values = { "Head (Headshot)", "Body (Center)" },
		Value = state.aimbotPart,
		Callback = function(v: string)
			state.aimbotPart = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "ลำดับเป้าหมาย (Priority)",
		Desc = "Closest = ยิงซอมบี้ที่ใกล้ตัวที่สุดก่อนเสมอ (แนะนำ)",
		Values = { "Closest", "Crosshair", "Boss First" },
		Value = state.aimbotPriority,
		Callback = function(v: string)
			state.aimbotPriority = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ล็อกซอมบี้ใกล้ตัวที่สุดรอบทิศ 360° (ไม่จำกัดวง FOV)",
		Desc = "เมื่อ Priority เป็น Closest จะหันไปยิงซอมบี้ที่ใกล้ตัวที่สุดทันทีแม้จะอยู่ข้างหลัง",
		Icon = "navigation",
		Value = state.aimbotClosest360,
		Callback = function(v: boolean)
			state.aimbotClosest360 = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะล็อก/ยิงสูงสุด (Max Range studs)",
		Value = { Min = 40, Max = 400, Default = state.aimbotMaxRange },
		Step = 10,
		Callback = function(v: number)
			state.aimbotMaxRange = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ความเร็วในการดึงเป้า (Smoothness)",
		Desc = "ค่าน้อย = นุ่มเนียนมาก, ค่ามาก = ดึงเข้าเป้าไวขึ้น",
		Value = { Min = 1, Max = 20, Default = state.aimbotSmooth },
		Step = 1,
		Callback = function(v: number)
			state.aimbotSmooth = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ขนาดวง FOV (px)",
		Value = { Min = 40, Max = 450, Default = state.aimbotFov },
		Step = 10,
		Callback = function(v: number)
			state.aimbotFov = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "แสดงวงกลม FOV บนหน้าจอ",
		Icon = "circle",
		Value = state.aimbotShowFov,
		Callback = function(v: boolean)
			state.aimbotShowFov = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "เช็กสิ่งกีดขวาง (Wall Check)",
		Desc = "เล็งเฉพาะซอมบี้ที่มองเห็นจริง ไม่ทะลุกำแพง",
		Icon = "eye",
		Value = state.aimbotWallCheck,
		Callback = function(v: boolean)
			state.aimbotWallCheck = v
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "ระบบหลบสกิล & เคลื่อนที่หลบหลีกอัตโนมัติ 360° (Auto-Dodge & Smart Kiting)" })

	CombatTab:Toggle({
		Title = "เดินหลบสกิลซอมบี้อัตโนมัติ (Auto-Dodge)",
		Desc = "เดินหลบพิษ Acid/Sludge, บ่อกรด, ระเบิด Shell/Blast, หิน, สกิลบอส และวิ่งเข้าโซน SAFE อัตโนมัติ",
		Icon = "shield",
		Value = state.autoDodge,
		Callback = function(v: boolean)
			state.autoDodge = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะเผื่อหลบปลอดภัย (Safety Margin studs)",
		Desc = "ระยะเดินเผื่อออกจากขอบวงสกิล/บ่อพิษ (แนะนำ 4-6 studs)",
		Value = { Min = 2, Max = 12, Default = state.autoDodgeMargin },
		Step = 1,
		Callback = function(v: number)
			state.autoDodgeMargin = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "เคลื่อนที่หลบหลีกอัตโนมัติ 360° (Smart Kiting 360°)",
		Desc = "คำนวณ 32 ทิศทางแบบเรียลไทม์: วนหลบฝูงซอมบี้/บอส + คาดการณ์ทิศทางศัตรู + หนีมุมอับ + หลบกำแพง/ขอบเหว/บ่อพิษ (เหมาะมากสำหรับ Extinction / Wave 40+)",
		Icon = "navigation",
		Value = state.smartKiteEnabled or state.autoDodgeZombies,
		Callback = function(v: boolean)
			state.smartKiteEnabled = v
			state.autoDodgeZombies = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "เปิด Smart Kiting 360° อัตโนมัติเมื่อใช้โหมด Auto-Farm",
		Desc = "ทำงานอัตโนมัติใน Auto-Daily Routine / Extinction / THE GAUNTLET Wave 30-40+ / Conquest / Raid เพื่อเพิ่มโอกาสรอดสูงสุด",
		Icon = "crown",
		Value = state.smartKiteAutoInMaster ~= false,
		Callback = function(v: boolean)
			state.smartKiteAutoInMaster = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "รูปแบบการวนหลบ (Smart Kiting Style)",
		Desc = "Smart 360° Orbital = วนวงกลมรอบฝูง+กลับทิศหนีมุมอับ | Pure Retreat = ถอยห่างตรงๆ | Tight Objective = วนอยู่ในวงภารกิจ",
		Values = KITE_ORBIT_MODES,
		Value = state.smartKiteOrbitMode or KITE_ORBIT_SMART,
		Callback = function(v: string)
			state.smartKiteOrbitMode = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะรักษาระยะห่างจากฝูงซอมบี้ (Smart Kite Distance studs)",
		Desc = "ระยะปลอดภัยมาตรฐานจากซอมบี้ปกติ (Extinction / Wave 40+ แนะนำ 15–20 studs)",
		Value = { Min = 8, Max = 32, Default = state.smartKiteDistance or 16 },
		Step = 1,
		Callback = function(v: number)
			state.smartKiteDistance = v
			state.autoKiteDistance = math.clamp(v, 6, 24)
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะเผื่อเพิ่มสำหรับบอส (Boss Extra Margin studs)",
		Desc = "บวกระยะห่างเพิ่มอัตโนมัติเมื่อเจอบอส (เช่น 16 + 8 = 24 studs จากบอส)",
		Value = { Min = 2, Max = 16, Default = state.smartKiteBossMargin or 8 },
		Step = 1,
		Callback = function(v: number)
			state.smartKiteBossMargin = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "คาดการณ์ทิศทางวิ่งของซอมบี้ (Predictive Enemy Lead)",
		Desc = "คำนวณความเร็วของซอมบี้ล่วงหน้า 0.35 วิ ไม่ให้วิ่งสวนเข้าปากซอมบี้วิ่งไวหรือ Charger",
		Icon = "zap",
		Value = state.smartKitePredictive ~= false,
		Callback = function(v: boolean)
			state.smartKitePredictive = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ระบบหลบมุมอับ, กำแพงล่องหน & ขอบเหว (Anti-Corner + Bounds Guard)",
		Desc = "สแกน 30 studs ทั้งกำแพงจริง + กำแพงล่องหนขอบแมพ (Bounds) + ดึงตัวกลับเข้ากลางลาน + ฝ่าวงล้อมออกมุมอับอัตโนมัติ",
		Icon = "shield",
		Value = state.smartKiteAntiCorner ~= false,
		Callback = function(v: boolean)
			state.smartKiteAntiCorner = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "แก้ติดมุมฉุกเฉินอัตโนมัติ (Anti-Stuck Corner Escape)",
		Desc = "ถ้าตัวละครติดขอบกำแพง/มุมแมพนานเกิน 1.3 วิ ขณะโดนซอมบี้รุม จะกระโดด+ฟันมีด และดีดตัวออกมาจุดโล่งกลางลานทันทีไม่ให้โดนรุมตาย",
		Icon = "zap",
		Value = state.smartKiteAntiStuckBlink ~= false,
		Callback = function(v: boolean)
			state.smartKiteAntiStuckBlink = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ยอมให้กด WASD แทรกการ Kite ได้ (Yield Kite to WASD)",
		Desc = "หากกดเดินเอง ระบบ Kite จะปล่อยให้คุมเองชั่วคราว (แต่ระบบหลบสกิลบอส/พิษยังคงทำงานปกป้องอยู่)",
		Icon = "footprints",
		Value = state.smartKiteYieldWasd ~= false,
		Callback = function(v: boolean)
			state.smartKiteYieldWasd = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "แสดงแจ้งเตือน & เส้นทิศทางตอนหลบ/Kite (Dodge & Kite HUD)",
		Icon = "wind",
		Value = state.autoDodgeVisual,
		Callback = function(v: boolean)
			state.autoDodgeVisual = v
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "Auto สกิล, อุปกรณ์ & ชุบตัวเองอัตโนมัติ (Missions)" })

	CombatTab:Toggle({
		Title = "Auto ใช้สกิล Q อัจฉริยะ (เล็งหากลุ่มซอมบี้/บอส + รองรับสกิลวางพื้น)",
		Icon = "sparkles",
		Value = state.autoAbilityQ,
		Callback = function(v: boolean)
			state.autoAbilityQ = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Auto ใช้ท่าไม้ตาย E อัจฉริยะเมื่อชาร์จเต็ม",
		Icon = "zap",
		Value = state.autoAbilityE,
		Callback = function(v: boolean)
			state.autoAbilityE = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Auto ใช้ Gadget อัจฉริยะ (เล็งซอมบี้ + จุดชนวน C4 + ไม่เปลือง Med/Ammo)",
		Icon = "flame",
		Value = state.autoGadget,
		Callback = function(v: boolean)
			state.autoGadget = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Auto ชุบตัวเองเมื่อล้ม (ใช้เฉพาะ Free Revive / โทเค็นฟรี ไม่เด้ง Robux!)",
		Desc = "เมื่อล้มใน Extinction / THE GAUNTLET จะใช้สิทธิ์ FreeRevive หรือ Revive Token ในตัวชุบทันที (รับประกันไม่เสีย Robux)",
		Icon = "heart-pulse",
		Value = state.autoSelfRevive ~= false,
		Callback = function(v: boolean)
			state.autoSelfRevive = v
			autoSave()
		end,
	})

	-- ============================================================
	--  Auto-Clear All Uncompleted Missions & Difficulties Planner
	-- ============================================================
	type AutoClearTarget = {
		key: string,
		name: string,
		diff: number,
		diffName: string,
	}

	type AutoClearPlan = {
		total: number,
		cleared: number,
		remaining: number,
		allDone: boolean,
		nextTarget: AutoClearTarget?,
		mapLines: { string },
	}

	local function getCompletedMapFallback(): ({ [string]: number }, { [string]: boolean })
		-- Parse Completed / Opened directly in executor closure (avoid calling DifficultyCfg.kept(lp)
		-- which invokes Instance:GetAttribute inside a game closure and strips Plugin capability on Real!)
		local kept: { [string]: number } = {}
		local opened: { [string]: boolean } = {}
		for part in string.gmatch(tostring(lp:GetAttribute("Completed") or ""), "[^,]+") do
			local k, v = string.match(part, "^(.-)=(%d+)$")
			if k then
				kept[k] = tonumber(v) or 0
			end
		end
		for part in string.gmatch(tostring(lp:GetAttribute("Opened") or ""), "[^,]+") do
			if part ~= "" then
				opened[part] = true
			end
		end
		return kept, opened
	end

	local function getClearRotationList(): { string }
		if RotationMod and type(RotationMod.current) == "function" then
			local ok, list = pcall(RotationMod.current)
			if ok and type(list) == "table" and #list > 0 then
				return list
			end
		end
		return { "Bunker", "Oilfield", "Pass", "Lab", "Island", "Cradle" }
	end

	local function computeAutoClearPlan(): AutoClearPlan
		local rotAll = getClearRotationList()
		local kept, opened = getCompletedMapFallback()
		local maxDiff = AUTO_CLEAR_MAX_DIFF_NUM[state.autoClearMaxDiff] or 4
		local includeDaily = state.autoClearIncludeDaily ~= false
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		local hasAnyCompletion = tostring(lp:GetAttribute("Completed") or "") ~= ""

		local targetMaps: { string } = {}
		for _, mKey in ipairs(rotAll) do
			local mDef = MissionsCfg and MissionsCfg[mKey]
			local isDaily = type(mDef) == "table" and mDef.Daily == true
			if includeDaily or not isDaily then
				table.insert(targetMaps, mKey)
			end
		end

		local total = 0
		local cleared = 0
		local nextTarget: AutoClearTarget? = nil

		-- Iterate by difficulty 1 -> maxDiff so lower difficulties naturally unlock higher ones!
		for d = 1, maxDiff do
			local dDef = DifficultyCfg and DifficultyCfg.Levels and DifficultyCfg.Levels[d]
			local dName = (dDef and tostring(dDef.Name)) or ("Tier " .. tostring(d))
			local levelLocked = false
			if DifficultyCfg and type(DifficultyCfg.short) == "function" then
				local okS, needLvl = pcall(DifficultyCfg.short, d, playerLvl)
				if okS and needLvl ~= nil then
					levelLocked = true
				end
			elseif d >= 4 and playerLvl < 10 then
				levelLocked = true
			end

			for _, mKey in ipairs(targetMaps) do
				total += 1
				local mask = kept[mKey] or 0
				local isCleared = bit32.btest(mask, bit32.lshift(1, d - 1))
				if isCleared then
					cleared += 1
				elseif not nextTarget and not levelLocked then
					local mDef = MissionsCfg and MissionsCfg[mKey]
					local isDaily = type(mDef) == "table" and mDef.Daily == true
					local dailyLocked = isDaily and not hasAnyCompletion
					if not dailyLocked then
						local isUnlocked = true
						if DifficultyCfg and type(DifficultyCfg.open) == "function" then
							local okO, openRes = pcall(DifficultyCfg.open, d, kept, opened, rotAll, mKey)
							if okO then
								isUnlocked = openRes == true
							end
						elseif d > 1 then
							isUnlocked = bit32.btest(mask, bit32.lshift(1, d - 2))
						end
						if isUnlocked then
							nextTarget = {
								key = mKey,
								name = (type(mDef) == "table" and tostring(mDef.Name)) or mKey,
								diff = d,
								diffName = dName,
							}
						end
					end
				end
			end
		end

		local mapLines: { string } = {}
		for _, mKey in ipairs(targetMaps) do
			local mDef = MissionsCfg and MissionsCfg[mKey]
			local mName = (type(mDef) == "table" and tostring(mDef.Name)) or mKey
			local mask = kept[mKey] or 0
			local badges: { string } = {}
			for d = 1, maxDiff do
				local okBit = bit32.btest(mask, bit32.lshift(1, d - 1))
				local short = DIFF_SHORT_BADGE[d] or tostring(d)
				table.insert(badges, short .. (if okBit then "✓" else "·"))
			end
			table.insert(mapLines, string.format("%s: [%s]", mName, table.concat(badges, " ")))
		end

		return {
			total = total,
			cleared = cleared,
			remaining = math.max(0, total - cleared),
			allDone = (total > 0 and cleared >= total),
			nextTarget = nextTarget,
			mapLines = mapLines,
		}
	end

	local function isCurrentMissionClearedNow(): boolean
		local curM = tostring(workspace:GetAttribute("ZY_Mission") or "")
		local curD = tonumber(workspace:GetAttribute("ZY_Difficulty")) or 0
		if curM == "" or curD < 1 then
			return false
		end
		local kept = getCompletedMapFallback()
		local mask = kept[curM] or 0
		return bit32.btest(mask, bit32.lshift(1, curD - 1))
	end

	-- ============================================================
	--  v3.6 Pro Engines Namespace (Block-scoped to keep Luau locals well under 200)
	-- ============================================================
	local V36: { [string]: any } = {
		dailyRoutineDoneNotified = false,
		gauntletExitRequested = false,
		isKitingNow = false,
		DailyRoutineCard = nil :: any,
		QuestLoadoutCard = nil :: any,
		SpecialModesCard = nil :: any,
	}

	;(function()
	-- ============================================================
	--  Pure-Executor Server Day Helper (Zero Capability Stripping)
	-- ============================================================
	local function getServerDayNumber(): number
		local nowTs = workspace:GetServerTimeNow()
		if RewardsCfg and type(RewardsCfg.day) == "function" then
			local okD, dayVal = pcall(RewardsCfg.day, nowTs)
			if okD and type(dayVal) == "number" then
				return dayVal
			end
		end
		return math.floor((nowTs - 18000 + 21600) / 86400)
	end

	-- ============================================================
	--  Smart Quest Loadout Engine (HQ Auto-Swap + Auto-Restore + In-Mission Pistol)
	-- ============================================================
	type OwnedOperatorInfo = {
		key: string,
		stars: number,
		order: number,
		defaultPrimary: string,
		defaultSecondary: string,
	}

	type OwnedWeaponInfo = {
		key: string,
		displayName: string,
		weaponClass: string,
		stars: number,
		slot: number,
		dps: number,
		isAuto: boolean,
	}

	type QuestLoadoutPlan = {
		hasRequirement: boolean,
		wantPrimaryClass: string?,
		wantPistol: boolean,
		maxGunStars: number?,
		maxOpStars: number?,
		reasons: { string },
		targetClass: string?,
		targetPrimary: string?,
		targetSecondary: string?,
		missingNote: string?,
	}

	local function getOwnedOperatorsList(): { OwnedOperatorInfo }
		local list: { OwnedOperatorInfo } = {}
		if type(OperatorCfg) ~= "table" or type(OperatorCfg.Classes) ~= "table" then
			return list
		end
		local ownedSet: { [string]: boolean } = {}
		for token in string.gmatch(tostring(lp:GetAttribute("Owned") or ""), "[^,]+") do
			if token ~= "" then
				ownedSet[token] = true
			end
		end
		local orderMap: { [string]: number } = {}
		if type(OperatorCfg.ClassOrder) == "table" then
			for idx, clsKey in ipairs(OperatorCfg.ClassOrder) do
				if type(clsKey) == "string" then
					orderMap[clsKey] = idx
				end
			end
		end
		for clsKey, clsDef in pairs(OperatorCfg.Classes) do
			if type(clsKey) == "string" and type(clsDef) == "table" then
				local price = tonumber(clsDef.Price) or 0
				if price <= 0 or ownedSet[clsKey] then
					local defs = if type(clsDef.Default) == "table" then clsDef.Default else {}
					table.insert(list, {
						key = clsKey,
						stars = tonumber(clsDef.Stars) or 1,
						order = orderMap[clsKey] or 999,
						defaultPrimary = tostring(defs[1] or ""),
						defaultSecondary = tostring(defs[2] or ""),
					})
				end
			end
		end
		table.sort(list, function(a, b)
			if a.stars ~= b.stars then
				return a.stars > b.stars
			end
			return a.order < b.order
		end)
		return list
	end

	local function getOwnedWeaponsList(): { OwnedWeaponInfo }
		local list: { OwnedWeaponInfo } = {}
		if type(WeaponsCfg) ~= "table" then
			return list
		end
		local arsenalSet: { [string]: boolean } = {}
		for token in string.gmatch(tostring(lp:GetAttribute("Arsenal") or ""), "[^,]+") do
			if token ~= "" then
				arsenalSet[token] = true
			end
		end
		for wKey, wVal in pairs(WeaponsCfg) do
			if type(wKey) == "string" and type(wVal) == "table" and type(wVal.Class) == "string" and wVal.Issued ~= true then
				local price = tonumber(wVal.Price) or 0
				if price <= 0 or arsenalSet[wKey] then
					local bak = weaponOverdriveBackups[wKey]
					local baseRpm = (bak and bak.RPM) or (tonumber(wVal.RPM) or 300)
					local dmg = tonumber(wVal.Damage) or 20
					local pellets = tonumber(wVal.Pellets) or 1
					local origMode = (bak and bak.Mode) or tostring(wVal.Mode or "")
					local isAuto = origMode == "Auto"
					local dps = dmg * pellets * (baseRpm / 60) * (if isAuto then 1.15 else 1.0)
					table.insert(list, {
						key = wKey,
						displayName = tostring(wVal.DisplayName or wKey),
						weaponClass = wVal.Class,
						stars = tonumber(wVal.Stars) or 1,
						slot = if wVal.Class == "Pistol" then 2 else 1,
						dps = dps,
						isAuto = isAuto,
					})
				end
			end
		end
		table.sort(list, function(a, b)
			if a.stars ~= b.stars then
				return a.stars > b.stars
			end
			return a.dps > b.dps
		end)
		return list
	end

	local function parseLoadoutsMap(): { [string]: { string } }
		local out: { [string]: { string } } = {}
		local raw = tostring(lp:GetAttribute("Loadouts") or "")
		for entryStr in string.gmatch(raw, "[^;]+") do
			local clsKey, prim, sec = string.match(entryStr, "^(%w+)=(%w*)/(%w*)$")
			if clsKey then
				out[clsKey] = { prim or "", sec or "" }
			end
		end
		return out
	end

	local function getEquippedLoadoutForClass(className: string): (string, string)
		local picks = parseLoadoutsMap()
		local pair = picks[className]
		local clsDef = OperatorCfg and OperatorCfg.Classes and OperatorCfg.Classes[className]
		local defPair = (type(clsDef) == "table" and type(clsDef.Default) == "table") and clsDef.Default or {}
		local prim = (pair and pair[1] ~= "" and pair[1]) or tostring(defPair[1] or "")
		local sec = (pair and pair[2] ~= "" and pair[2]) or tostring(defPair[2] or "")
		return prim, sec
	end

	local function pickBestOwnedWeapon(ownedWeapons: { OwnedWeaponInfo }, slotNum: number, wantClass: string?, maxStars: number?): OwnedWeaponInfo?
		local best: OwnedWeaponInfo? = nil
		local bestScore = -1
		for _, w in ipairs(ownedWeapons) do
			if w.slot == slotNum then
				local classOk = (wantClass == nil) or (w.weaponClass == wantClass)
				local starsOk = (maxStars == nil) or (w.stars <= maxStars)
				if classOk and starsOk then
					local score = w.stars * 10000 + w.dps
					if score > bestScore then
						bestScore = score
						best = w
					end
				end
			end
		end
		return best
	end

	local function analyzeQuestLoadoutNeeds(): QuestLoadoutPlan
		local wantPrimaryClass: string? = nil
		local wantPistol = false
		local maxGunStars: number? = nil
		local maxOpStars: number? = nil
		local reasons: { string } = {}

		local raw = lp:GetAttribute("Challenges")
		if type(raw) == "string" and raw ~= "" then
			local ok, data = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if ok and type(data) == "table" then
				local chCfg = RewardsCfg and RewardsCfg.Challenges
				local buckets = if state.smartQuestIncludeWeekly ~= false
					then { "Daily", "Weekly", "Vault" }
					else { "Daily" }
				for _, bucket in ipairs(buckets) do
					local rows = data[bucket]
					local bucketCfg = chCfg and chCfg[bucket]
					local listCfg = bucketCfg and bucketCfg.List
					if type(rows) == "table" then
						for _, row in ipairs(rows) do
							if type(row) == "table" and row[3] ~= true then
								local qId = tonumber(row[1]) or 0
								local def = listCfg and listCfg[qId]
								local statName = (def and tostring(def.Stat or "")) or ""
								if statName ~= "" then
									local wCls = QUEST_WEAPON_CLASS_BY_STAT[statName]
									if wCls and not wantPrimaryClass then
										wantPrimaryClass = wCls
										table.insert(reasons, string.format("[%s] ปืน %s", string.sub(bucket, 1, 1), wCls))
									elseif statName == "KillsPistol" then
										if not wantPistol then
											wantPistol = true
											table.insert(reasons, string.format("[%s] ปืน Pistol", string.sub(bucket, 1, 1)))
										end
									elseif QUEST_GUN_MAX_STARS_BY_STAT[statName] then
										local cap = QUEST_GUN_MAX_STARS_BY_STAT[statName]
										if not maxGunStars or cap < maxGunStars then
											maxGunStars = cap
										end
										table.insert(reasons, string.format("[%s] ปืน 1-%d★", string.sub(bucket, 1, 1), cap))
									elseif QUEST_OP_MAX_STARS_BY_STAT[statName] then
										local cap = QUEST_OP_MAX_STARS_BY_STAT[statName]
										if not maxOpStars or cap < maxOpStars then
											maxOpStars = cap
										end
										table.insert(reasons, string.format("[%s] ตัวละคร 1-%d★", string.sub(bucket, 1, 1), cap))
									end
								end
							end
						end
					end
				end
			end
		end

		local hasReq = (wantPrimaryClass ~= nil) or wantPistol or (maxGunStars ~= nil) or (maxOpStars ~= nil)
		if not hasReq then
			return {
				hasRequirement = false,
				wantPrimaryClass = nil,
				wantPistol = false,
				maxGunStars = nil,
				maxOpStars = nil,
				reasons = reasons,
				targetClass = nil,
				targetPrimary = nil,
				targetSecondary = nil,
				missingNote = nil,
			}
		end

		local curClass = tostring(lp:GetAttribute("Class") or "")
		local ownedOps = getOwnedOperatorsList()
		local ownedWeapons = getOwnedWeaponsList()
		local missingParts: { string } = {}

		-- 1) Pick target Operator (Class)
		local targetClass: string? = curClass
		if maxOpStars then
			local curDef = OperatorCfg and OperatorCfg.Classes and OperatorCfg.Classes[curClass]
			local curStars = if type(curDef) == "table" then (tonumber(curDef.Stars) or 99) else 99
			if curStars > maxOpStars then
				local chosenOp: OwnedOperatorInfo? = nil
				for _, op in ipairs(ownedOps) do
					if op.stars <= maxOpStars then
						chosenOp = op
						break
					end
				end
				if chosenOp then
					targetClass = chosenOp.key
				else
					table.insert(missingParts, string.format("ไม่มีตัวละคร 1-%d★", maxOpStars))
				end
			end
		end

		local effClass = if type(targetClass) == "string" and targetClass ~= "" then targetClass else curClass
		local eqPrim, eqSec = getEquippedLoadoutForClass(effClass)

		-- 2) Pick target Primary Weapon (combines weapon class + star cap if possible!)
		local targetPrimary: string? = nil
		if wantPrimaryClass or maxGunStars then
			local curW = WeaponsCfg and WeaponsCfg[eqPrim]
			local curPrimOk = type(curW) == "table"
				and ((wantPrimaryClass == nil) or curW.Class == wantPrimaryClass)
				and ((maxGunStars == nil) or ((tonumber(curW.Stars) or 99) <= maxGunStars))
			if curPrimOk then
				targetPrimary = eqPrim
			else
				-- Try combined match first (e.g. 1-3★ Sniper), then fallback to class-only or star-only
				local bestW = pickBestOwnedWeapon(ownedWeapons, 1, wantPrimaryClass, maxGunStars)
				if not bestW and wantPrimaryClass and maxGunStars then
					bestW = pickBestOwnedWeapon(ownedWeapons, 1, wantPrimaryClass, nil)
						or pickBestOwnedWeapon(ownedWeapons, 1, nil, maxGunStars)
				end
				if bestW then
					targetPrimary = bestW.key
				else
					table.insert(missingParts, "ไม่มีปืนหลักที่ตรงเงื่อนไขในคลัง")
				end
			end
		end

		-- 3) Pick target Secondary Pistol (if KillsPistol quest active)
		local targetSecondary: string? = nil
		if wantPistol then
			local curSecW = WeaponsCfg and WeaponsCfg[eqSec]
			local curSecOk = type(curSecW) == "table"
				and curSecW.Class == "Pistol"
				and ((maxGunStars == nil) or ((tonumber(curSecW.Stars) or 99) <= maxGunStars))
			if curSecOk then
				targetSecondary = eqSec
			else
				local bestP = pickBestOwnedWeapon(ownedWeapons, 2, "Pistol", maxGunStars)
					or pickBestOwnedWeapon(ownedWeapons, 2, "Pistol", nil)
				if bestP then
					targetSecondary = bestP.key
				else
					table.insert(missingParts, "ไม่มีปืน Pistol ในคลัง")
				end
			end
		end

		return {
			hasRequirement = true,
			wantPrimaryClass = wantPrimaryClass,
			wantPistol = wantPistol,
			maxGunStars = maxGunStars,
			maxOpStars = maxOpStars,
			reasons = reasons,
			targetClass = targetClass,
			targetPrimary = targetPrimary,
			targetSecondary = targetSecondary,
			missingNote = if #missingParts > 0 then table.concat(missingParts, ", ") else nil,
		}
	end

	local function saveCurrentAsMainLoadout(notify: boolean?): boolean
		local curClass = tostring(lp:GetAttribute("Class") or "")
		if curClass == "" then
			return false
		end
		local prim, sec = getEquippedLoadoutForClass(curClass)
		state.smartQuestMainClass = curClass
		state.smartQuestMainPrimary = prim
		state.smartQuestMainSecondary = sec
		state.smartQuestSwapped = false
		autoSave()
		if notify then
			WindUI:Notify({
				Title = "Smart Quest Loadout",
				Content = string.format("บันทึกชุดหลักแล้ว: %s (%s / %s)", curClass, prim, sec),
				Icon = "check",
				Duration = 3,
			})
		end
		return true
	end

	local function canModifyLoadoutNow(): boolean
		return (not isMissions) or (workspace:GetAttribute("ZY_Refit") == true)
	end

	local lastQuestLoadoutSyncAt = 0

	local function restoreMainLoadoutAtHq(manual: boolean?): (boolean, string)
		if not canModifyLoadoutNow() then
			return false, "ต้องอยู่ที่ HQ เพื่อสลับอุปกรณ์"
		end
		local mainClass = tostring(state.smartQuestMainClass or "")
		local mainPrim = tostring(state.smartQuestMainPrimary or "")
		local mainSec = tostring(state.smartQuestMainSecondary or "")
		if mainClass == "" then
			return false, "ยังไม่ได้บันทึกชุดหลักไว้"
		end

		local changed = false
		local curClass = tostring(lp:GetAttribute("Class") or "")
		if SelectClassRemote and curClass ~= mainClass then
			SelectClassRemote:FireServer(mainClass)
			changed = true
			task.wait(0.22)
		end

		local curPrim, curSec = getEquippedLoadoutForClass(mainClass)
		if ShopRemote and mainPrim ~= "" and curPrim ~= mainPrim then
			ShopRemote:FireServer("Carry", mainClass, mainPrim)
			changed = true
			task.wait(0.18)
		end
		if ShopRemote and mainSec ~= "" and curSec ~= mainSec then
			ShopRemote:FireServer("Carry", mainClass, mainSec)
			changed = true
			task.wait(0.18)
		end

		state.smartQuestSwapped = false
		autoSave()
		local msg = string.format("คืนชุดหลักแล้ว: %s (%s / %s)", mainClass, mainPrim, mainSec)
		if manual or changed then
			WindUI:Notify({
				Title = "Smart Quest Loadout • Restored",
				Content = msg,
				Icon = "check",
				Duration = 3.5,
			})
		end
		return changed, msg
	end

	local function syncSmartQuestLoadoutAtHq(manual: boolean?): (boolean, string)
		if not canModifyLoadoutNow() then
			return false, "สลับชุดได้เมื่ออยู่ HQ เท่านั้น"
		end
		local now = os.clock()
		if not manual and (now - lastQuestLoadoutSyncAt < 3.0) then
			return false, "cooldown"
		end
		lastQuestLoadoutSyncAt = now

		local plan = analyzeQuestLoadoutNeeds()
		if not plan.hasRequirement then
			if state.smartQuestAutoRestore ~= false and state.smartQuestSwapped and tostring(state.smartQuestMainClass or "") ~= "" then
				return restoreMainLoadoutAtHq(manual)
			end
			return false, "ไม่มีเควสที่ต้องสลับปืนหรือตัวละคร"
		end

		-- Snapshot current loadout as Main Loadout once before the very first quest swap
		if not state.smartQuestSwapped or tostring(state.smartQuestMainClass or "") == "" then
			saveCurrentAsMainLoadout(false)
		end

		local changed = false
		local curClass = tostring(lp:GetAttribute("Class") or "")
		local targetClass = if type(plan.targetClass) == "string" and plan.targetClass ~= "" then plan.targetClass else curClass

		if SelectClassRemote and targetClass ~= "" and targetClass ~= curClass then
			SelectClassRemote:FireServer(targetClass)
			changed = true
			task.wait(0.25)
		end

		local curPrim, curSec = getEquippedLoadoutForClass(targetClass)
		if ShopRemote and type(plan.targetPrimary) == "string" and plan.targetPrimary ~= "" and plan.targetPrimary ~= curPrim then
			ShopRemote:FireServer("Carry", targetClass, plan.targetPrimary)
			changed = true
			task.wait(0.2)
		end
		if ShopRemote and type(plan.targetSecondary) == "string" and plan.targetSecondary ~= "" and plan.targetSecondary ~= curSec then
			ShopRemote:FireServer("Carry", targetClass, plan.targetSecondary)
			changed = true
			task.wait(0.2)
		end

		local mainClass = tostring(state.smartQuestMainClass or "")
		local mainPrim = tostring(state.smartQuestMainPrimary or "")
		local mainSec = tostring(state.smartQuestMainSecondary or "")
		local finalPrim = plan.targetPrimary or curPrim
		local finalSec = plan.targetSecondary or curSec
		local differsFromMain = (targetClass ~= mainClass) or (finalPrim ~= mainPrim) or (finalSec ~= mainSec)
		if differsFromMain and not state.smartQuestSwapped then
			state.smartQuestSwapped = true
			autoSave()
		end

		local msg = string.format(
			"ชุดเควสพร้อม: %s (%s / %s) • เงื่อนไข: %s",
			targetClass,
			finalPrim,
			finalSec,
			table.concat(plan.reasons, " + ")
		)
		if changed or manual then
			WindUI:Notify({
				Title = "Smart Quest Loadout",
				Content = msg,
				Icon = "sparkles",
				Duration = 4,
			})
		end
		return changed, msg
	end

	-- In-Mission Auto Pistol Switch (when KillsPistol quest is active & Smart Quest Loadout is ON)
	local lastQuestPistolCheck = 0
	local questPistolSwitchedActive = false
	local function checkAndSwitchQuestPistolInMission(now: number)
		if not isMissions or not state.smartQuestLoadout or state.smartQuestSwitchPistolInMission == false then
			return
		end
		if now - lastQuestPistolCheck < 1.8 then
			return
		end
		lastQuestPistolCheck = now
		if not resolveWeaponReloadBridge() or not wb.startReload or not wb.ammoTbl or not wb.eqIdx or not wb.equip or not wb.loadoutFn or not wb.loadoutIdx or type(WeaponsCfg) ~= "table" then
			return
		end
		local plan = analyzeQuestLoadoutNeeds()
		local okKey, eqKey = pcall(debug.getupvalue :: any, wb.startReload, wb.eqIdx)
		local okLoad, loadout = pcall(debug.getupvalue :: any, wb.loadoutFn, wb.loadoutIdx)
		if not okKey or type(eqKey) ~= "string" or not okLoad or type(loadout) ~= "table" then
			return
		end
		local curCfg = WeaponsCfg[eqKey]
		local curIsPistol = type(curCfg) == "table" and curCfg.Class == "Pistol"

		if plan.wantPistol then
			if not curIsPistol then
				for _, wKey in ipairs(loadout) do
					local wDef = WeaponsCfg[wKey]
					local wAmmo = wb.ammoTbl[wKey]
					local hasAmmo = type(wDef) == "table" and (wDef.Heat or wDef.Recharge or (type(wAmmo) == "table" and ((tonumber(wAmmo.mag) or 0) > 0 or (tonumber(wAmmo.reserve) or 0) > 0)))
					if type(wDef) == "table" and wDef.Class == "Pistol" and hasAmmo then
						questPistolSwitchedActive = true
						wb.lastSwitch = now
						pcall(wb.equip, wKey)
						return
					end
				end
			end
		elseif questPistolSwitchedActive and curIsPistol then
			-- Pistol quest just completed mid-mission! Switch back to Primary Slot 1!
			for _, wKey in ipairs(loadout) do
				local wDef = WeaponsCfg[wKey]
				if type(wDef) == "table" and wDef.Class ~= "Pistol" then
					questPistolSwitchedActive = false
					wb.lastSwitch = now
					pcall(wb.equip, wKey)
					return
				end
			end
		end
	end

	-- ============================================================
	--  Special Modes Engine: Conquest War & Daily Raid Planners
	-- ============================================================
	type ConquestSectorInfo = {
		index: number,
		key: string,
		name: string,
		state: string,
		invaded: boolean,
		share: number,
		myPush: number,
		vaultDone: boolean,
		fighting: number,
	}

	type ConquestStatusInfo = {
		available: boolean,
		on: boolean,
		done: boolean,
		closed: boolean,
		arcName: string,
		fighting: number,
		sectors: { ConquestSectorInfo },
		bestSector: ConquestSectorInfo?,
		effectiveDiff: number,
		unlocked: boolean,
	}

	local function getConquestStatus(): ConquestStatusInfo
		local conqFolder = ReplicatedStorage:FindFirstChild("ZY_Conquest")
		local nowSec = os.time()
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		local unlocked = tostring(lp:GetAttribute("Completed") or "") ~= ""
		local wantDiff = if state.conquestDiff == CONQUEST_DIFF_NM then 3 else 4
		local minExtLvl = (ConquestCfg and ConquestCfg.MinLevel and ConquestCfg.MinLevel[4]) or 15
		local effDiff = if wantDiff >= 4 and playerLvl < minExtLvl then 3 else wantDiff

		if not conqFolder then
			return {
				available = false,
				on = false,
				done = false,
				closed = true,
				arcName = "CONQUEST",
				fighting = 0,
				sectors = {},
				bestSector = nil,
				effectiveDiff = effDiff,
				unlocked = unlocked,
			}
		end

		local arcName = tostring(conqFolder:GetAttribute("ArcName") or conqFolder:GetAttribute("Arc") or "CONQUEST")
		local isOn = conqFolder:GetAttribute("On") == true
		local isKnown = conqFolder:GetAttribute("Known") == true
		local isDone = conqFolder:GetAttribute("Done") == true
		local endsAt = tonumber(conqFolder:GetAttribute("Ends")) or 0
		local isClosed = (endsAt > 0 and nowSec >= endsAt)
		local fighting = tonumber(conqFolder:GetAttribute("Fighting")) or 0

		local myPushMap: { [string]: { push: number, vault: boolean } } = {}
		for token in string.gmatch(tostring(lp:GetAttribute("ConquestMaps") or ""), "[^,]+") do
			local mKey, pushStr, vaultStr = string.match(token, "^([^:]+):(%d+):(%d+)$")
			if mKey then
				myPushMap[mKey] = {
					push = tonumber(pushStr) or 0,
					vault = vaultStr == "1",
				}
			end
		end

		local mapKeys: { string } = { "Millbrook", "Grainworks", "Rivercross", "Halvern" }
		if ConquestCfg and type(ConquestCfg.arc) == "function" then
			local okArc, arcData = pcall(ConquestCfg.arc, nowSec)
			if okArc and type(arcData) == "table" and type(arcData.Maps) == "table" and #arcData.Maps > 0 then
				mapKeys = arcData.Maps
			end
		end

		local missionStats = ReplicatedStorage:FindFirstChild("MissionStats")
		local sectors: { ConquestSectorInfo } = {}
		for idx, mKey in ipairs(mapKeys) do
			local stAttr = conqFolder:GetAttribute("State" .. tostring(idx))
			local stStr = if stAttr ~= nil then tostring(stAttr) else "Locked"
			local invUntil = tonumber(conqFolder:GetAttribute("Invaded" .. tostring(idx))) or 0
			local isInvaded = isKnown and invUntil > nowSec
			local share = tonumber(conqFolder:GetAttribute("Share" .. tostring(idx))) or 0
			local mDef = MissionsCfg and MissionsCfg[mKey]
			local displayName = (type(mDef) == "table" and tostring(mDef.Name)) or string.upper(mKey)
			local mp = myPushMap[mKey]
			local secFighting = (missionStats and tonumber(missionStats:GetAttribute("ConquestPlayers_" .. mKey))) or 0
			table.insert(sectors, {
				index = idx,
				key = mKey,
				name = displayName,
				state = stStr,
				invaded = isInvaded,
				share = share,
				myPush = if mp then mp.push else 0,
				vaultDone = if mp then mp.vault else false,
				fighting = secFighting,
			})
		end

		-- Pick best sector according to user preference
		local bestSector: ConquestSectorInfo? = nil
		local mode = state.conquestSectorMode or CONQUEST_SECTOR_AUTO
		if isOn and not isClosed then
			-- 1) Invaded sector always top priority
			for _, sec in ipairs(sectors) do
				if sec.invaded and sec.state ~= "Locked" then
					bestSector = sec
					break
				end
			end
			-- 2) Open sector needing Vault (push < 3)
			if not bestSector then
				for _, sec in ipairs(sectors) do
					if sec.state == "Open" and not sec.vaultDone then
						bestSector = sec
						break
					end
				end
			end
			-- 3) Any Open sector
			if not bestSector then
				for _, sec in ipairs(sectors) do
					if sec.state == "Open" then
						bestSector = sec
						break
					end
				end
			end
			-- 4) Liberated sector (only if Any Playable mode or Auto Best when all are liberated and Vault < 3)
			if not bestSector and mode ~= CONQUEST_SECTOR_OPEN then
				for _, sec in ipairs(sectors) do
					if sec.state == "Liberated" and not sec.vaultDone then
						bestSector = sec
						break
					end
				end
				if not bestSector and mode == CONQUEST_SECTOR_ANY then
					for _, sec in ipairs(sectors) do
						if sec.state == "Liberated" then
							bestSector = sec
							break
						end
					end
				end
			end
		end

		return {
			available = isOn and not isClosed and bestSector ~= nil,
			on = isOn,
			done = isDone,
			closed = isClosed,
			arcName = arcName,
			fighting = fighting,
			sectors = sectors,
			bestSector = bestSector,
			effectiveDiff = effDiff,
			unlocked = unlocked,
		}
	end

	local function joinConquestNow(manual: boolean?): boolean
		if isMissions then
			if manual then
				WindUI:Notify({ Title = "Conquest War", Content = "ตอนนี้อยู่ในด่าน Mission แล้ว (ต้องกลับ HQ ก่อนเข้าร่วม)", Icon = "info", Duration = 3 })
			end
			return false
		end
		if not ConquestRemote then
			if manual then
				WindUI:Notify({ Title = "Conquest War", Content = "ไม่พบ Remote Conquest", Icon = "triangle-alert", Duration = 3 })
			end
			return false
		end
		local st = getConquestStatus()
		if not st.unlocked then
			if manual then
				WindUI:Notify({ Title = "Conquest War", Content = "ต้องผ่านด่าน Normal อย่างน้อย 1 ด่านก่อนเพื่อปลดล็อก Conquest", Icon = "triangle-alert", Duration = 3.5 })
			end
			return false
		end
		if not st.available or not st.bestSector then
			if manual then
				WindUI:Notify({ Title = "Conquest War", Content = "ไม่มีพื้นที่ Conquest War ที่เปิดอยู่ในขณะนี้", Icon = "info", Duration = 3 })
			end
			return false
		end
		if state.smartQuestLoadout then
			pcall(syncSmartQuestLoadoutAtHq, false)
			task.wait(0.35)
		end
		Config.ArmTeleportQueue(entry.id)
		ConquestRemote:FireServer("Join", st.effectiveDiff, st.bestSector.key)
		WindUI:Notify({
			Title = "Conquest War • Deploying",
			Content = string.format(
				"กำลังเข้าร่วม %s (%s • +%d Push)",
				st.bestSector.name,
				if st.effectiveDiff == 4 then "Extinction" else "Nightmare",
				if st.effectiveDiff == 4 then 3 else 1
			),
			Icon = "swords",
			Duration = 4,
		})
		return true
	end

	type DailyRaidStatusInfo = {
		raidKey: string?,
		raidName: string,
		modes: { number },
		unlocked: boolean,
		nightmareWon: boolean,
		extinctionWon: boolean,
		extLevelLocked: boolean,
		extMinLevel: number,
		nextDiff: number?,
		playersRaiding: number,
	}

	local function getDailyRaidStatus(): DailyRaidStatusInfo
		local todayDay = getServerDayNumber()
		local raidKey: string? = nil
		if RotationMod and type(RotationMod.raid) == "function" then
			local okR, rKey = pcall(RotationMod.raid)
			if okR and type(rKey) == "string" and rKey ~= "" then
				raidKey = rKey
			end
		end
		local mDef = if raidKey and MissionsCfg then MissionsCfg[raidKey] else nil
		local raidName = if type(mDef) == "table" and mDef.Name then tostring(mDef.Name) elseif raidKey then string.upper(raidKey) else "NONE"
		local modes: { number } = if type(mDef) == "table" and type(mDef.Modes) == "table"
			then mDef.Modes
			else { 3, 4 }

		local unlocked = tostring(lp:GetAttribute("Completed") or "") ~= ""
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		local extMinLvl = 10
		if type(mDef) == "table" and type(mDef.ByLevel) == "table" and type(mDef.ByLevel[4]) == "table" and type(mDef.ByLevel[4].MinLevel) == "number" then
			extMinLvl = mDef.ByLevel[4].MinLevel
		elseif DifficultyCfg and DifficultyCfg.Levels and DifficultyCfg.Levels[4] and type(DifficultyCfg.Levels[4].MinLevel) == "number" then
			extMinLvl = DifficultyCfg.Levels[4].MinLevel
		end
		local extLevelLocked = playerLvl < extMinLvl

		local nightmareWon = lp:GetAttribute("RaidDay") == todayDay
		local extinctionWon = lp:GetAttribute("ExtRaidDay") == todayDay

		local nextDiff: number? = nil
		if raidKey and unlocked then
			local pref = state.dailyRaidTarget or DAILY_RAID_BOTH
			local hasNm = table.find(modes, 3) ~= nil
			local hasExt = table.find(modes, 4) ~= nil and not extLevelLocked
			if pref == DAILY_RAID_NM then
				if hasNm and not nightmareWon then
					nextDiff = 3
				end
			elseif pref == DAILY_RAID_EXT then
				if hasExt and not extinctionWon then
					nextDiff = 4
				end
			else
				if hasNm and not nightmareWon then
					nextDiff = 3
				elseif hasExt and not extinctionWon then
					nextDiff = 4
				end
			end
		end

		local missionStats = ReplicatedStorage:FindFirstChild("MissionStats")
		local raidingNow = (missionStats and tonumber(missionStats:GetAttribute("RaidPlayers"))) or 0

		return {
			raidKey = raidKey,
			raidName = raidName,
			modes = modes,
			unlocked = unlocked,
			nightmareWon = nightmareWon,
			extinctionWon = extinctionWon,
			extLevelLocked = extLevelLocked,
			extMinLevel = extMinLvl,
			nextDiff = nextDiff,
			playersRaiding = raidingNow,
		}
	end

	local function joinDailyRaidNow(manual: boolean?, forceDiff: number?): boolean
		if isMissions then
			if manual then
				WindUI:Notify({ Title = "Daily Raid", Content = "ตอนนี้อยู่ในด่าน Mission แล้ว (ต้องกลับ HQ ก่อนเข้าร่วม)", Icon = "info", Duration = 3 })
			end
			return false
		end
		if not RaidRemote then
			if manual then
				WindUI:Notify({ Title = "Daily Raid", Content = "ไม่พบ Remote Raid", Icon = "triangle-alert", Duration = 3 })
			end
			return false
		end
		local st = getDailyRaidStatus()
		if not st.raidKey then
			if manual then
				WindUI:Notify({ Title = "Daily Raid", Content = "ไม่พบ Daily Raid ในวันนี้", Icon = "info", Duration = 3 })
			end
			return false
		end
		if not st.unlocked then
			if manual then
				WindUI:Notify({ Title = "Daily Raid", Content = "ต้องผ่านด่าน Normal อย่างน้อย 1 ด่านก่อนเพื่อปลดล็อก Daily Raid", Icon = "triangle-alert", Duration = 3.5 })
			end
			return false
		end
		local diff = forceDiff or st.nextDiff
		if not diff then
			-- When clicked manually after daily quotas are already won, still allow farming preferred difficulty!
			if manual then
				local pref = state.dailyRaidTarget or DAILY_RAID_BOTH
				if pref == DAILY_RAID_EXT and not st.extLevelLocked then
					diff = 4
				elseif pref == DAILY_RAID_NM then
					diff = 3
				else
					diff = if not st.extLevelLocked then 4 else 3
				end
			else
				return false
			end
		end
		if diff == 4 and st.extLevelLocked then
			diff = 3
		end
		if state.smartQuestLoadout then
			pcall(syncSmartQuestLoadoutAtHq, false)
			task.wait(0.35)
		end
		Config.ArmTeleportQueue(entry.id)
		RaidRemote:FireServer("Join", diff)
		WindUI:Notify({
			Title = "Daily Raid • Deploying",
			Content = string.format("กำลังเข้าร่วม Daily Raid: %s (%s)", st.raidName, if diff == 4 then "Extinction" else "Nightmare"),
			Icon = "flame",
			Duration = 4,
		})
		return true
	end

	-- ============================================================
	--  Auto-Daily Routine Planner (Rewards → CRADLE → Extinction → GAUNTLET W30 → After)
	-- ============================================================
	type DailyRoutinePlan = {
		todayDay: number,
		nextAction: string,
		nextLabel: string,
		targetMissionKey: string?,
		targetDiff: number?,
		targetWave: number,
		allDailyDone: boolean,
		lines: { string },
	}

	local function isGauntletTargetSatisfiedNow(): boolean
		local todayDay = getServerDayNumber()
		local targetWave = math.clamp(tonumber(state.dailyGauntletTargetWave) or 30, 20, 50)
		local vaultDone = lp:GetAttribute("TrialsVault") == todayDay
		local mythicDone = lp:GetAttribute("TrialsMythic") == todayDay
		local dayBest = if lp:GetAttribute("TrialsDay") == todayDay then (tonumber(lp:GetAttribute("TrialsDayBest")) or 0) else 0
		if targetWave <= 30 then
			if (vaultDone and mythicDone) or dayBest >= targetWave then
				return true
			end
		else
			if dayBest >= targetWave then
				return true
			end
		end
		if isMissions and tostring(workspace:GetAttribute("ZY_Mission") or "") == "Stadium" then
			local curWave = tonumber(workspace:GetAttribute("ZY_Wave")) or 0
			local phase = tostring(workspace:GetAttribute("ZY_Phase") or "")
			if curWave > targetWave then
				return true
			end
			if curWave >= targetWave and (phase == "Break" or (targetWave <= 30 and vaultDone and mythicDone)) then
				return true
			end
		end
		return false
	end

	local function isDifficultyUnlockedForMap(mKey: string, diffNum: number): boolean
		local rotAll = getClearRotationList()
		local kept, opened = getCompletedMapFallback()
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		if DifficultyCfg and type(DifficultyCfg.short) == "function" then
			local okS, needLvl = pcall(DifficultyCfg.short, diffNum, playerLvl)
			if okS and needLvl ~= nil then
				return false
			end
		elseif diffNum >= 4 and playerLvl < 10 then
			return false
		end
		if DifficultyCfg and type(DifficultyCfg.open) == "function" then
			local okO, openRes = pcall(DifficultyCfg.open, diffNum, kept, opened, rotAll, mKey)
			if okO then
				return openRes == true
			end
		end
		if diffNum <= 1 then
			return true
		end
		local mask = kept[mKey] or 0
		return bit32.btest(mask, bit32.lshift(1, diffNum - 2))
	end

	local function pickDailyExtinctionMap(): string?
		local prefLabel = tostring(state.dailyExtinctionMap or "Auto Best Unlocked")
		local prefKey = DAILY_EXT_MAP_KEY[prefLabel]
		if prefKey and isDifficultyUnlockedForMap(prefKey, 4) then
			return prefKey
		end
		local rotAll = getClearRotationList()
		local kept = getCompletedMapFallback()
		-- Prefer already-cleared Extinction maps first (proven fast & smooth), then any unlocked Extinction map
		for _, mKey in ipairs(rotAll) do
			if bit32.btest(kept[mKey] or 0, 8) and isDifficultyUnlockedForMap(mKey, 4) then
				return mKey
			end
		end
		for _, mKey in ipairs(rotAll) do
			if isDifficultyUnlockedForMap(mKey, 4) then
				return mKey
			end
		end
		return nil
	end

	local function pickDailyCradleDiff(): number
		local pref = tostring(state.dailyCradleDiff or "Normal (1)")
		if pref == "Auto Highest Unlocked" then
			for d = 4, 1, -1 do
				if isDifficultyUnlockedForMap("Cradle", d) then
					return d
				end
			end
			return 1
		end
		local wantD = FARM_DIFFICULTY_NUM[pref] or 1
		for d = wantD, 1, -1 do
			if isDifficultyUnlockedForMap("Cradle", d) then
				return d
			end
		end
		return 1
	end

	local function computeDailyRoutinePlan(): DailyRoutinePlan
		local todayDay = getServerDayNumber()
		local hasAnyClear = tostring(lp:GetAttribute("Completed") or "") ~= ""
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		local lines: { string } = {}
		local nextAction = ""
		local nextLabel = ""
		local targetKey: string? = nil
		local targetDiff: number? = nil
		local targetWave = math.clamp(tonumber(state.dailyGauntletTargetWave) or 30, 20, 50)

		-- Step 1: Daily Login, Challenges & Event Rewards
		local dailyLoginReady = lp:GetAttribute("DailyReady") == true
		local claimableQuests = 0
		local rawCh = lp:GetAttribute("Challenges")
		if type(rawCh) == "string" and rawCh ~= "" then
			local ok, chData = pcall(function() return HttpService:JSONDecode(rawCh) end)
			if ok and type(chData) == "table" then
				for _, b in ipairs({ "Daily", "Weekly", "Vault" }) do
					local rows = chData[b]
					if type(rows) == "table" then
						for _, row in ipairs(rows) do
							if type(row) == "table" and row[3] == true and row[4] == false then
								claimableQuests += 1
							end
						end
					end
				end
			end
		end
		local hasClaimable = dailyLoginReady or claimableQuests > 0
		table.insert(lines, string.format("1. รางวัลประจำวัน & เควส: %s", if hasClaimable then "⏳ มีรางวัลพร้อมรับ!" else "✓ รับครบแล้ว"))
		if hasClaimable and nextAction == "" then
			nextAction = "CLAIM"
			nextLabel = "รับของรางวัลประจำวัน & เควสที่เสร็จแล้ว"
		end

		-- Step 2: CRADLE Daily Boss
		local cradleDone = lp:GetAttribute("BossDay") == todayDay
		if state.dailyDoCradle ~= false then
			if cradleDone then
				table.insert(lines, "2. ด่าน CRADLE (Daily Boss): ✓ ผ่านแล้ววันนี้")
			elseif not hasAnyClear then
				table.insert(lines, "2. ด่าน CRADLE (Daily Boss): 🔒 รอผ่านด่านแรกก่อน")
			else
				local cDiff = pickDailyCradleDiff()
				table.insert(lines, string.format("2. ด่าน CRADLE (Daily Boss): ⏳ รอลง (%s)", DIFF_SHORT_BADGE[cDiff] or tostring(cDiff)))
				if nextAction == "" then
					nextAction = "CRADLE"
					targetKey = "Cradle"
					targetDiff = cDiff
					nextLabel = string.format("ลงด่าน CRADLE (%s)", DIFF_SHORT_BADGE[cDiff] or "N")
				end
			end
		else
			table.insert(lines, "2. ด่าน CRADLE (Daily Boss): [ปิดไว้]")
		end

		-- Step 3: Daily Extinction Mission
		local extDone = lp:GetAttribute("ExtDay") == todayDay
		if state.dailyDoExtinction ~= false then
			if extDone then
				table.insert(lines, "3. ด่าน Extinction ประจำวัน: ✓ รับโควตาแล้ววันนี้")
			else
				local extKey = pickDailyExtinctionMap()
				if extKey then
					local mDef = MissionsCfg and MissionsCfg[extKey]
					local extName = (type(mDef) == "table" and tostring(mDef.Name)) or extKey
					table.insert(lines, string.format("3. ด่าน Extinction ประจำวัน: ⏳ รอลง %s (EX)", extName))
					if nextAction == "" then
						nextAction = "EXTINCTION"
						targetKey = extKey
						targetDiff = 4
						nextLabel = string.format("ลงด่าน Extinction ประจำวัน (%s)", extName)
					end
				else
					table.insert(lines, "3. ด่าน Extinction ประจำวัน: 🔒 ยังไม่ปลดล็อกระดับ Extinction")
				end
			end
		else
			table.insert(lines, "3. ด่าน Extinction ประจำวัน: [ปิดไว้]")
		end

		-- Step 4: THE GAUNTLET (Trials) up to Target Wave (Default 30)
		local gauntletDone = isGauntletTargetSatisfiedNow()
		local minTrialsLvl = (MissionsCfg and MissionsCfg.Stadium and tonumber(MissionsCfg.Stadium.MinLevel)) or 5
		if state.dailyDoGauntlet ~= false then
			local dayBest = if lp:GetAttribute("TrialsDay") == todayDay then (tonumber(lp:GetAttribute("TrialsDayBest")) or 0) else 0
			local vOk = lp:GetAttribute("TrialsVault") == todayDay
			local mOk = lp:GetAttribute("TrialsMythic") == todayDay
			if gauntletDone then
				table.insert(lines, string.format("4. THE GAUNTLET (Wave %d): ✓ ครบแล้ว (Best W%d • Vault %s | Mythic %s)", targetWave, dayBest, if vOk then "✓" else "·", if mOk then "✓" else "·"))
			elseif playerLvl < minTrialsLvl then
				table.insert(lines, string.format("4. THE GAUNTLET (Wave %d): 🔒 ต้อง Lv.%d+", targetWave, minTrialsLvl))
			else
				table.insert(lines, string.format("4. THE GAUNTLET (Wave %d): ⏳ วันนี้ถึง W%d/%d (Vault %s | Mythic %s)", targetWave, dayBest, targetWave, if vOk then "✓" else "·", if mOk then "✓" else "·"))
				if nextAction == "" then
					nextAction = "GAUNTLET"
					targetKey = "Stadium"
					targetDiff = 1
					nextLabel = string.format("ลง THE GAUNTLET จนถึง Wave %d", targetWave)
				end
			end
		else
			table.insert(lines, "4. THE GAUNTLET: [ปิดไว้]")
		end

		-- Step 5 (Optional): Daily Raid
		if state.dailyDoRaid == true then
			local rSt = getDailyRaidStatus()
			if rSt.nextDiff then
				table.insert(lines, string.format("5. Daily Raid (%s): ⏳ รอลง %s", rSt.raidName, if rSt.nextDiff == 4 then "Extinction" else "Nightmare"))
				if nextAction == "" then
					nextAction = "RAID"
					targetKey = rSt.raidKey
					targetDiff = rSt.nextDiff
					nextLabel = string.format("ลง Daily Raid %s (%s)", rSt.raidName, if rSt.nextDiff == 4 then "EX" else "NM")
				end
			else
				table.insert(lines, string.format("5. Daily Raid (%s): ✓ ครบโควตาวันนี้แล้ว", rSt.raidName))
			end
		end

		-- Step 6 (Optional): Conquest War Vault
		if state.dailyDoConquest == true then
			local cSt = getConquestStatus()
			if cSt.available and cSt.bestSector and not cSt.bestSector.vaultDone then
				table.insert(lines, string.format("6. Conquest War (%s): ⏳ Push %d/3", cSt.bestSector.name, cSt.bestSector.myPush))
				if nextAction == "" then
					nextAction = "CONQUEST"
					targetKey = cSt.bestSector.key
					targetDiff = cSt.effectiveDiff
					nextLabel = string.format("ช่วยดัน Conquest: %s", cSt.bestSector.name)
				end
			else
				table.insert(lines, "6. Conquest War: ✓ ครบ Vault / ไม่มีพื้นที่เปิด")
			end
		end

		local allDailyDone = (nextAction == "")
		if allDailyDone then
			local afterChoice = state.dailyAfterMode or DAILY_AFTER_CLEAR_ALL
			if afterChoice == DAILY_AFTER_GYM_AFK then
				nextAction = "AFTER_GYM"
				nextLabel = "กิจวัตรรายวันครบ! → ขึ้นเสื่อ Gym AFK (Auto Click + Rebirth)"
			elseif afterChoice == DAILY_AFTER_CONQUEST then
				nextAction = "AFTER_CONQUEST"
				nextLabel = "กิจวัตรรายวันครบ! → ช่วยดัน Conquest War"
			elseif afterChoice == DAILY_AFTER_REPEAT then
				nextAction = "AFTER_REPEAT"
				nextLabel = "กิจวัตรรายวันครบ! → ฟาร์มด่านวนซ้ำ (" .. tostring(state.farmMissionLabel) .. ")"
			elseif afterChoice == DAILY_AFTER_STOP then
				nextAction = "DONE"
				nextLabel = "🎉 กิจวัตรรายวันครบทั้งหมดแล้ว! (พักรอที่ HQ)"
			else
				nextAction = "AFTER_CLEAR"
				nextLabel = "กิจวัตรรายวันครบ! → ต่อโหมด Auto-Clear All"
			end
		end

		return {
			todayDay = todayDay,
			nextAction = nextAction,
			nextLabel = nextLabel,
			targetMissionKey = targetKey,
			targetDiff = targetDiff,
			targetWave = targetWave,
			allDailyDone = allDailyDone,
			lines = lines,
		}
	end

	local function equipBestMetaWeapons(manual: boolean?): (boolean, string)
		if not canModifyLoadoutNow() then
			local msg = "สลับชุดปืนได้เฉพาะใน HQ หรือจุด Refit เท่านั้น"
			if manual then
				V37.safeNotify({ Title = "Best Meta Loadout", Content = msg, Icon = "info", Duration = 3 })
			end
			return false, msg
		end
		if not ShopRemote then
			return false, "ไม่พบ Remote Shop"
		end
		local curClass = tostring(lp:GetAttribute("Class") or "")
		if curClass == "" then
			return false, "ไม่พบตัวละครปัจจุบัน"
		end
		local ownedWeapons = getOwnedWeaponsList()
		local bestPrim = pickBestOwnedWeapon(ownedWeapons, 1, nil, nil)
		local bestSec = pickBestOwnedWeapon(ownedWeapons, 2, "Pistol", nil)
		local curPrim, curSec = getEquippedLoadoutForClass(curClass)
		local changed = false
		if bestPrim and bestPrim.key ~= curPrim then
			ShopRemote:FireServer("Carry", curClass, bestPrim.key)
			changed = true
			task.wait(0.2)
		end
		if bestSec and bestSec.key ~= curSec then
			ShopRemote:FireServer("Carry", curClass, bestSec.key)
			changed = true
		end
		local primLabel = if bestPrim then (bestPrim.displayName .. " (" .. tostring(bestPrim.stars) .. "★)") else curPrim
		local secLabel = if bestSec then (bestSec.displayName .. " (" .. tostring(bestSec.stars) .. "★)") else curSec
		local msg = if changed
			then string.format("สวมชุดแรงสุดให้ %s แล้ว: %s / %s", curClass, primLabel, secLabel)
			else string.format("%s ถือชุดแรงสุดในคลังอยู่แล้ว: %s / %s", curClass, primLabel, secLabel)
		if manual then
			V37.safeNotify({
				Title = "Best Meta Loadout",
				Content = msg,
				Icon = if changed then "sparkles" else "check",
				Duration = 4,
			})
		end
		return changed, msg
	end

	V36.getServerDayNumber = getServerDayNumber
	V36.getEquippedLoadoutForClass = getEquippedLoadoutForClass
	V36.analyzeQuestLoadoutNeeds = analyzeQuestLoadoutNeeds
	V36.saveCurrentAsMainLoadout = saveCurrentAsMainLoadout
	V36.syncSmartQuestLoadoutAtHq = syncSmartQuestLoadoutAtHq
	V36.restoreMainLoadoutAtHq = restoreMainLoadoutAtHq
	V36.equipBestMetaWeapons = equipBestMetaWeapons
	V36.checkAndSwitchQuestPistolInMission = checkAndSwitchQuestPistolInMission
	V36.getConquestStatus = getConquestStatus
	V36.joinConquestNow = joinConquestNow
	V36.getDailyRaidStatus = getDailyRaidStatus
	V36.joinDailyRaidNow = joinDailyRaidNow
	V36.isGauntletTargetSatisfiedNow = isGauntletTargetSatisfiedNow
	V36.computeDailyRoutinePlan = computeDailyRoutinePlan
	end)()

	local lastMissionWon: boolean? = nil
	local autoClearAllDoneNotified = false

	-- ============================================================
	--  TAB 4: Auto-Farm Hub, Auto-Daily, Smart Loadout & Special Modes
	-- ============================================================
	local MissionsTab = Window:Tab({
		Title = t("tab_zday_missions"),
		Icon = "swords",
	})

	MissionsTab:Section({ Title = "1. แผงควบคุม Auto-Farm (เริ่มง่ายใน 2 ขั้นตอน)" })

	local MissionCard = MissionsTab:Paragraph({
		Title = "สถานะการทำงานแบบสด (Live Auto-Farm)",
		Desc = "กำลังตรวจสอบ...",
	})

	V36.DailyRoutineCard = MissionsTab:Paragraph({
		Title = "เช็กลิสต์ Auto-Daily Routine (กิจวัตรรายวันอัตโนมัติ)",
		Desc = "กำลังตรวจสอบโควตาประจำวัน...",
	})

	local AutoClearCard = MissionsTab:Paragraph({
		Title = "ความคืบหน้า Auto-Clear All (เคลียร์ทุกด่าน & ระดับความยาก)",
		Desc = "กำลังอ่านประวัติการผ่านด่าน...",
	})

	MissionsTab:Dropdown({
		Title = "ขั้นตอนที่ 1: เลือกโหมด Auto-Farm",
		Desc = "Auto-Daily Routine = กิจวัตรรายวันครบชุด | Auto-Clear All = ไล่เคลียร์ทุกด่าน | Conquest/Raid = โหมดพิเศษ",
		Values = FARM_MODE_CHOICES,
		Value = state.farmMode,
		Callback = function(v: string)
			state.farmMode = v
			autoClearAllDoneNotified = false
			V36.dailyRoutineDoneNotified = false
			V36.gauntletExitRequested = false
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ขั้นตอนที่ 2: เปิดใช้งาน Auto-Farm (START / STOP)",
		Desc = "เปิดปุ่มเดียวครบวงจร: เดินเข้าจุด+ขยับกระตุ้น, กด F, เก็บกล่องระยะไกล, ยิง 360°, Smart Kiting 360°, หลบสกิล, เลือกการ์ด, ขึ้นฮ. และสลับด่านเอง!",
		Icon = "crown",
		Value = state.autoFarmMaster,
		Callback = function(v: boolean)
			state.autoFarmMaster = v
			autoClearAllDoneNotified = false
			V36.dailyRoutineDoneNotified = false
			V36.gauntletExitRequested = false
			applyFastReload(false)
			applyNoSpread(false)
			autoSave()
			WindUI:Notify({
				Title = "Auto-Farm Hub",
				Content = if v
					then ("เริ่มทำงานโหมด: " .. tostring(state.farmMode))
					else "หยุดการทำงาน Auto-Farm แล้ว (กลับไปใช้สวิตช์แยก)",
				Icon = if v then "crown" else "info",
				Duration = 3,
			})
		end,
	})

	MissionsTab:Button({
		Title = "เริ่ม Auto-Daily Routine ทันที (ทำกิจวัตรรายวันครบชุด)",
		Desc = "รับของรางวัล → ลง CRADLE → ลง Extinction → ลง THE GAUNTLET ถึง Wave 30 → ต่อด้วย Auto-Clear All หรือ Gym AFK อัตโนมัติ",
		Icon = "calendar",
		Callback = function()
			task.spawn(function()
				state.farmMode = FARM_MODE_DAILY_ROUTINE
				state.autoFarmMaster = true
				V36.dailyRoutineDoneNotified = false
				V36.gauntletExitRequested = false
				applyFastReload(false)
				applyNoSpread(false)
				autoSave()
				local dPlan = V36.computeDailyRoutinePlan()
				if not isMissions then
					pcall(claimAllRewardsAndChallenges)
					pcall(claimAllEventRewards)
					if state.smartQuestLoadout then
						pcall(V36.syncSmartQuestLoadoutAtHq, false)
						task.wait(0.35)
					end
					dPlan = V36.computeDailyRoutinePlan()
					if (dPlan.nextAction == "CRADLE" or dPlan.nextAction == "EXTINCTION" or dPlan.nextAction == "GAUNTLET") and dPlan.targetMissionKey and PlayRemote then
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", dPlan.targetMissionKey, dPlan.targetDiff or 1)
					elseif dPlan.nextAction == "RAID" then
						V36.joinDailyRaidNow(false, dPlan.targetDiff)
					elseif dPlan.nextAction == "CONQUEST" or dPlan.nextAction == "AFTER_CONQUEST" then
						V36.joinConquestNow(false)
					elseif dPlan.nextAction == "AFTER_GYM" then
						task.spawn(joinGymMatNow)
					elseif dPlan.nextAction == "AFTER_CLEAR" then
						local cPlan = computeAutoClearPlan()
						if cPlan.nextTarget and PlayRemote then
							Config.ArmTeleportQueue(entry.id)
							PlayRemote:FireServer("Solo", cPlan.nextTarget.key, cPlan.nextTarget.diff)
						end
					end
				end
				V37.safeNotify({
					Title = "Auto-Daily Routine Active!",
					Content = "กำลังดำเนินการ: " .. dPlan.nextLabel,
					Icon = "calendar",
					Duration = 4,
				})
			end)
		end,
	})

	MissionsTab:Button({
		Title = "เริ่มลุย Auto-Clear All ทันที (ไปด่านที่ยังไม่ผ่านถัดไป)",
		Desc = "ตั้งโหมดเป็น Auto-Clear All + เปิด Auto-Farm และส่งเข้าด่านที่ยังไม่ผ่านทันที (ถ้าอยู่ HQ) หรือกลับ HQ เพื่อเปลี่ยนด่าน (ถ้าด่านนี้ผ่านแล้ว)",
		Icon = "play",
		Callback = function()
			task.spawn(function()
				state.farmMode = FARM_MODE_CLEAR_ALL
				state.autoFarmMaster = true
				autoClearAllDoneNotified = false
				applyFastReload(false)
				applyNoSpread(false)
				autoSave()
				local plan = computeAutoClearPlan()
				if plan.allDone then
					V37.safeNotify({ Title = "Auto-Clear All", Content = "ยินดีด้วย! คุณเคลียร์ครบทุกด่านตามระดับที่ตั้งไว้แล้ว (" .. tostring(plan.cleared) .. "/" .. tostring(plan.total) .. ")", Icon = "check", Duration = 4 })
					return
				end
				if not isMissions then
					if state.smartQuestLoadout then
						pcall(V36.syncSmartQuestLoadoutAtHq, false)
						task.wait(0.35)
					end
					if plan.nextTarget and PlayRemote then
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", plan.nextTarget.key, plan.nextTarget.diff)
						V37.safeNotify({
							Title = "Auto-Clear All • Deploying",
							Content = string.format("กำลังเข้าด่าน %s (%s) • เคลียร์แล้ว %d/%d", plan.nextTarget.name, plan.nextTarget.diffName, plan.cleared, plan.total),
							Icon = "play",
							Duration = 4,
						})
					else
						V37.safeNotify({ Title = "Auto-Clear All", Content = "ยังไม่มีด่านที่ปลดล็อกให้เข้า (เช็กเลเวลหรือการตั้งค่าระดับสูงสุด)", Icon = "triangle-alert", Duration = 3.5 })
					end
				else
					if isCurrentMissionClearedNow() and LeaveRemote then
						Config.ArmTeleportQueue(entry.id)
						LeaveRemote:FireServer()
						V37.safeNotify({
							Title = "Auto-Clear All",
							Content = "ด่านนี้ผ่านแล้ว กำลังกลับ HQ เพื่อลุยด่านที่ยังไม่ผ่านถัดไป...",
							Icon = "play",
							Duration = 3.5,
						})
					else
						V37.safeNotify({
							Title = "Auto-Clear All Active!",
							Content = "เปิด Auto-Clear All แล้ว! พอเคลียร์ด่านนี้จบจะกลับ HQ แล้วไปด่านถัดไปให้อัตโนมัติ",
							Icon = "crown",
							Duration = 3.5,
						})
					end
				end
			end)
		end,
	})

	MissionsTab:Section({ Title = "1.5 ตั้งค่า Auto-Daily Routine (กิจวัตรรายวัน)" })

	MissionsTab:Toggle({
		Title = "ลงด่าน CRADLE (Daily Boss) ประจำวัน",
		Icon = "swords",
		Value = state.dailyDoCradle ~= false,
		Callback = function(v: boolean)
			state.dailyDoCradle = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "ระดับความยากของ CRADLE ประจำวัน",
		Values = DAILY_CRADLE_DIFF_CHOICES,
		Value = state.dailyCradleDiff or "Normal (1)",
		Callback = function(v: string)
			state.dailyCradleDiff = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ลงด่าน Extinction ประจำวัน (รับกล่อง Mutagen ฟรี)",
		Icon = "flame",
		Value = state.dailyDoExtinction ~= false,
		Callback = function(v: boolean)
			state.dailyDoExtinction = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "แมพสำหรับ Extinction ประจำวัน",
		Values = DAILY_EXT_MAP_CHOICES,
		Value = state.dailyExtinctionMap or "Auto Best Unlocked",
		Callback = function(v: string)
			state.dailyExtinctionMap = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ลงโหมด THE GAUNTLET (รับ Vault + ลุ้น Mythic ประจำวัน)",
		Desc = "ลง THE GAUNTLET จนถึง Wave เป้าหมาย แล้วออกกลับ HQ เพื่อไปขั้นถัดไปอัตโนมัติ",
		Icon = "shield",
		Value = state.dailyDoGauntlet ~= false,
		Callback = function(v: boolean)
			state.dailyDoGauntlet = v
			V36.dailyRoutineDoneNotified = false
			V36.gauntletExitRequested = false
			autoSave()
		end,
	})

	MissionsTab:Slider({
		Title = "Wave เป้าหมายใน THE GAUNTLET (Daily Routine)",
		Desc = "Wave 30 = ได้กล่อง Vault Mutagen 100% + โรล Mythic 15% ประจำวันทันที",
		Value = { Min = 20, Max = 50, Default = state.dailyGauntletTargetWave or 30 },
		Step = 5,
		Callback = function(v: number)
			state.dailyGauntletTargetWave = v
			V36.gauntletExitRequested = false
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "รวมลง Daily Raid ในกิจวัตรรายวันด้วย (เสริม)",
		Desc = "ลง Daily Raid ตามเป้าหมายที่ตั้งไว้หลังจบ Gauntlet",
		Icon = "flame",
		Value = state.dailyDoRaid == true,
		Callback = function(v: boolean)
			state.dailyDoRaid = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "รวมลง Conquest War Vault ในกิจวัตรรายวันด้วย (เสริม)",
		Desc = "ช่วยดันพื้นที่เปิดของ Conquest จนครบ Vault (Push 3/3) ในกิจวัตรรายวัน",
		Icon = "swords",
		Value = state.dailyDoConquest == true,
		Callback = function(v: boolean)
			state.dailyDoConquest = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "โหมดต่อเนื่องหลังทำกิจวัตรรายวันครบทั้งหมด",
		Desc = "เมื่อทำ Daily ครบทุกขั้นตอนแล้ว จะเปลี่ยนไปทำกิจกรรมนี้ต่ออัตโนมัติ",
		Values = DAILY_AFTER_CHOICES,
		Value = state.dailyAfterMode or DAILY_AFTER_CLEAR_ALL,
		Callback = function(v: string)
			state.dailyAfterMode = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Section({ Title = "1.6 ระบบสลับอุปกรณ์และตัวละครตามเควส (Smart Quest Loadout)" })

	V36.QuestLoadoutCard = MissionsTab:Paragraph({
		Title = "สถานะ Smart Quest Loadout (HQ Auto-Swap & Main Restore)",
		Desc = "กำลังอ่านคลังอาวุธและตัวละคร...",
	})

	MissionsTab:Toggle({
		Title = "เปิดใช้งาน Smart Quest Loadout (สลับปืน/ตัวละครตามเควสที่ HQ)",
		Desc = "เช็กคลังอาวุธ (Rifle/SMG/Shotgun/LMG/Sniper/Pistol/1-3★) และตัวละคร (1-3★) เพื่อสลับชุดที่แรงสุดให้ตรงเควส และสลับกลับชุดหลักอัตโนมัติเมื่อทำเควสสำเร็จ",
		Icon = "sparkles",
		Value = state.smartQuestLoadout == true,
		Callback = function(v: boolean)
			state.smartQuestLoadout = v
			autoSave()
			if v and not isMissions then
				task.spawn(function()
					V36.syncSmartQuestLoadoutAtHq(true)
				end)
			end
		end,
	})

	MissionsTab:Toggle({
		Title = "รวมเควส Weekly และ Vault ด้วย (ปิด = เฉพาะ Daily)",
		Icon = "calendar",
		Value = state.smartQuestIncludeWeekly ~= false,
		Callback = function(v: boolean)
			state.smartQuestIncludeWeekly = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "สลับกลับชุดหลักอัตโนมัติเมื่อเควสเสร็จครบ (Auto-Restore Main)",
		Desc = "จำชุดหลักข้ามเซิร์ฟเวอร์ HQ ↔ Missions และคืนชุดเดิมทันทีที่กลับมา HQ หลังทำเควสครบ",
		Icon = "rotate-ccw",
		Value = state.smartQuestAutoRestore ~= false,
		Callback = function(v: boolean)
			state.smartQuestAutoRestore = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "สลับถือปืนพก (Slot 2) อัตโนมัติในด่านเมื่อมีเควส Pistol",
		Desc = "ถือปืนพกยิงอัตโนมัติจนจบเควส KillsPistol แล้วสลับกลับมาถือปืนหลักทันที",
		Icon = "crosshair",
		Value = state.smartQuestSwitchPistolInMission ~= false,
		Callback = function(v: boolean)
			state.smartQuestSwitchPistolInMission = v
			autoSave()
		end,
	})

	MissionsTab:Button({
		Title = "บันทึกชุดปัจจุบันเป็นชุดหลัก (Save Current as Main Loadout)",
		Desc = "จดจำตัวละคร + ปืนหลัก + ปืนรองปัจจุบันไว้เป็นชุดหลักสำหรับสลับกลับอัตโนมัติ",
		Icon = "square-check",
		Callback = function()
			V36.saveCurrentAsMainLoadout(true)
		end,
	})

	MissionsTab:Button({
		Title = "สลับชุดตามเควสตอนนี้ทันที (Apply Quest Loadout Now)",
		Desc = "ตรวจสอบเควสและสลับตัวละคร/ปืนที่ HQ ทันที",
		Icon = "refresh-cw",
		Callback = function()
			task.spawn(function()
				local okSwap, msg = V36.syncSmartQuestLoadoutAtHq(true)
				if not okSwap then
					WindUI:Notify({ Title = "Smart Quest Loadout", Content = msg, Icon = "info", Duration = 3 })
				end
			end)
		end,
	})

	MissionsTab:Button({
		Title = "คืนชุดหลักทันที (Restore Main Loadout Now)",
		Desc = "สลับตัวละครและปืนกลับไปเป็นชุดหลักที่บันทึกไว้",
		Icon = "rotate-ccw",
		Callback = function()
			task.spawn(function()
				local okRes, msg = V36.restoreMainLoadoutAtHq(true)
				if not okRes then
					V37.safeNotify({ Title = "Smart Quest Loadout", Content = msg, Icon = "info", Duration = 3 })
				end
			end)
		end,
	})

	MissionsTab:Button({
		Title = "จัดชุดปืนแรงสุดในคลังอัตโนมัติ (Equip Best Meta Primary & Pistol)",
		Desc = "คำนวณ DPS จากคลัง Arsenal จริงและสวมใส่ปืนหลัก + ปืนพกที่แรงสุดให้ตัวละครปัจจุบันในคลิกเดียว (HQ)",
		Icon = "crown",
		Callback = function()
			task.spawn(V36.equipBestMetaWeapons, true)
		end,
	})

	MissionsTab:Section({ Title = "1.7 โหมดพิเศษอัตโนมัติ (Conquest War & Daily Raid)" })

	V36.SpecialModesCard = MissionsTab:Paragraph({
		Title = "สถานะ Conquest War & Daily Raid (Live)",
		Desc = "กำลังโหลดข้อมูลสงครามและ Raid ประจำวัน...",
	})

	MissionsTab:Dropdown({
		Title = "เกณฑ์เลือกพื้นที่ Conquest War",
		Values = CONQUEST_SECTOR_MODES,
		Value = state.conquestSectorMode or CONQUEST_SECTOR_AUTO,
		Callback = function(v: string)
			state.conquestSectorMode = v
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "ระดับความยาก Conquest War",
		Desc = "Extinction (+3 Push, ต้อง Lv.15+) | Nightmare (+1 Push) — หากเลเวลไม่ถึงจะสลับเป็น Nightmare ให้อัตโนมัติ",
		Values = CONQUEST_DIFF_CHOICES,
		Value = state.conquestDiff or CONQUEST_DIFF_EXT,
		Callback = function(v: string)
			state.conquestDiff = v
			autoSave()
		end,
	})

	MissionsTab:Button({
		Title = "เข้าร่วม Conquest War พื้นที่เปิดทันที (Join Conquest)",
		Desc = "สแกนพื้นที่ที่เปิด/ถูกบุก (Invaded → Open) และเข้าร่วมทันที (ใช้ได้เมื่ออยู่ HQ)",
		Icon = "swords",
		Callback = function()
			task.spawn(function()
				V36.joinConquestNow(true)
			end)
		end,
	})

	MissionsTab:Dropdown({
		Title = "เป้าหมาย Daily Raid ประจำวัน",
		Values = DAILY_RAID_TARGET_CHOICES,
		Value = state.dailyRaidTarget or DAILY_RAID_BOTH,
		Callback = function(v: string)
			state.dailyRaidTarget = v
			autoSave()
		end,
	})

	MissionsTab:Button({
		Title = "เข้าร่วม Daily Raid วันนี้ทันที (Join Daily Raid)",
		Desc = "เข้าร่วม Daily Raid ประจำวันเพื่อสะสมกล่อง Mutagen & ลุ้น Mythic (ใช้ได้เมื่ออยู่ HQ)",
		Icon = "flame",
		Callback = function()
			task.spawn(function()
				V36.joinDailyRaidNow(true, nil)
			end)
		end,
	})

	MissionsTab:Section({ Title = "2. เก็บกล่องอัตโนมัติจากระยะไกล (ไม่ต้องวิ่งไปเก็บเอง)" })

	MissionsTab:Toggle({
		Title = "เก็บกล่องระยะไกลทันที (Instant Blink-Collect)",
		Desc = "วาร์ปไปแตะ/เปิดกล่องใน 0.1–0.3 วิ แล้วดีดกลับมาจุดเดิมทันที (ใช้ได้กับกล่องทอง Upgrade Cache, คริสต์มาส และ Loot แม้เกมจะตั้ง CanTouch=false)",
		Icon = "zap",
		Value = state.remoteBlinkCollect,
		Callback = function(v: boolean)
			state.remoteBlinkCollect = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เก็บกล่องทอง Upgrade Cache (ได้การ์ด 3 ใบเด้งเข้าตัวทันที)",
		Desc = "ทันทีที่กล่องทองคำหล่นลงพื้น ระบบจะเก็บและเปิดการ์ด 3 ใบให้โดยอัตโนมัติ (ทำงานคู่กับ Smart Auto-Upgrade)",
		Icon = "sparkles",
		Value = state.autoCollectCaches,
		Callback = function(v: boolean)
			state.autoCollectCaches = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เก็บกล่องกิจกรรมคริสต์มาสทั้งหมด (ZY_Presents)",
		Desc = "เก็บกล่องของขวัญคริสต์มาส Slay Bells ทุกกล่องในทุกแมพอัตโนมัติทันทีที่ตกถึงพื้น",
		Icon = "gift",
		Value = state.autoCollectPresents,
		Callback = function(v: boolean)
			state.autoCollectPresents = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เก็บกล่อง Loot Crates ทั้งหมด (ZY_Loot)",
		Desc = "เก็บกล่อง Loot ทุกเกรดที่ดรอปจากมอนสเตอร์และบอสอัตโนมัติ",
		Icon = "box",
		Value = state.autoCollectLoot,
		Callback = function(v: boolean)
			state.autoCollectLoot = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เก็บกล่องกระสุนสีเขียว (Ammo Drop) ด้วย",
		Desc = "เปิดเพิ่มหากต้องการให้เก็บกล่องเติมกระสุนสีเขียวจากระยะไกลด้วย",
		Icon = "box",
		Value = state.autoCollectAmmoDrops,
		Callback = function(v: boolean)
			state.autoCollectAmmoDrops = v
			autoSave()
		end,
	})

	MissionsTab:Section({ Title = "3. ตั้งค่าเป้าหมาย Auto-Clear All & เลือกด่านเอง" })

	MissionsTab:Dropdown({
		Title = "ระดับความยากสูงสุดสำหรับ Auto-Clear All",
		Desc = "ระบบจะไล่เคลียร์จาก Normal → Hard → Nightmare → Extinction ตามลำดับอัตโนมัติ",
		Values = AUTO_CLEAR_MAX_DIFF_CHOICES,
		Value = state.autoClearMaxDiff,
		Callback = function(v: string)
			state.autoClearMaxDiff = v
			autoClearAllDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "รวมด่านบอสประจำวัน CRADLE ใน Auto-Clear All",
		Icon = "swords",
		Value = state.autoClearIncludeDaily,
		Callback = function(v: boolean)
			state.autoClearIncludeDaily = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ถ้าแพ้ให้กด Replay ลองใหม่ทันที (Retry on Fail)",
		Desc = "ในโหมด Auto-Clear All ถ้าไม่ผ่านด่านจะกดเล่นด่านเดิมซ้ำทันที พอผ่านแล้วค่อยกลับ HQ ไปด่านถัดไป",
		Icon = "rotate-ccw",
		Value = state.autoClearRetryOnFail,
		Callback = function(v: boolean)
			state.autoClearRetryOnFail = v
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "ด่านเป้าหมาย (สำหรับโหมด Repeat / Deploy เอง)",
		Values = FARM_MISSION_CHOICES,
		Value = state.farmMissionLabel,
		Callback = function(v: string)
			state.farmMissionLabel = v
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "ระดับความยาก (สำหรับโหมด Repeat / Deploy เอง)",
		Desc = "ในโหมด Auto-Quest ถ้ามีเควส Hard/Nightmare ค้างอยู่ ระบบจะปรับเป็น Hard ให้อัตโนมัติ",
		Values = FARM_DIFFICULTY_CHOICES,
		Value = state.farmDifficultyLabel,
		Callback = function(v: string)
			state.farmDifficultyLabel = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ทำเควส Gym ใน HQ ก่อนลงด่าน (เฉพาะโหมด Auto-Quest)",
		Desc = "ถ้ามีเควส Curl/Rebirth ค้าง จะขึ้นเสื่อยิมทำให้เสร็จก่อนเข้าด่าน",
		Icon = "sparkles",
		Value = state.autoQuestHqGym,
		Callback = function(v: boolean)
			state.autoQuestHqGym = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto-Deploy เข้าด่านจาก HQ อัตโนมัติ (สำหรับโหมด Repeat / Quest)",
		Desc = "โหมด Auto-Clear All จะ Auto-Deploy ให้อัตโนมัติอยู่แล้ว ส่วนโหมด Repeat/Quest ให้เปิดปุ่มนี้หากอยากเข้าด่านเองจาก HQ",
		Icon = "play",
		Value = state.autoDeployFromHq,
		Callback = function(v: boolean)
			state.autoDeployFromHq = v
			autoSave()
		end,
	})

	MissionsTab:Button({
		Title = "ลงด่านที่เลือกทันทีแบบ Solo (Deploy Solo Now)",
		Desc = "ใช้ได้เมื่ออยู่ HQ — ส่งคำสั่งเริ่มด่านที่เลือกด้านบนทันที",
		Icon = "play",
		Callback = function()
			if isMissions then
				WindUI:Notify({ Title = "Deploy Solo", Content = "ตอนนี้อยู่ในด่าน Mission แล้วครับ", Icon = "info", Duration = 2.5 })
				return
			end
			if not PlayRemote then
				WindUI:Notify({ Title = "Deploy Solo", Content = "ไม่พบ Remote Play", Icon = "triangle-alert", Duration = 2.5 })
				return
			end
			local mKey = FARM_MISSION_KEY_BY_LABEL[state.farmMissionLabel] or "Bunker"
			local diffNum = if mKey == "Stadium" then 1 else (FARM_DIFFICULTY_NUM[state.farmDifficultyLabel] or 1)
			Config.ArmTeleportQueue(entry.id)
			PlayRemote:FireServer("Solo", mKey, diffNum)
			WindUI:Notify({
				Title = "Deploying Solo...",
				Content = string.format("กำลังเข้าด่าน %s (%s)", tostring(state.farmMissionLabel), tostring(state.farmDifficultyLabel)),
				Icon = "play",
				Duration = 3.5,
			})
		end,
	})

	MissionsTab:Section({ Title = "4. ตั้งค่าขั้นสูง (การเดิน, กด F, การ์ดอัปเกรด & ช่วยเพื่อน)" })

	MissionsTab:Toggle({
		Title = "เดินไปจุดหมายภารกิจอัตโนมัติ (Auto-Walk Objective + Nudge)",
		Desc = "เดินเข้าถึงจุดศูนย์กลางภารกิจ + ขยับกระตุ้นโซนอัตโนมัติไม่ค้าง + หลบกำแพง/เหว/บ่อกรด",
		Icon = "navigation",
		Value = state.autoMissionWalk,
		Callback = function(v: boolean)
			state.autoMissionWalk = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "เดินแวะเก็บ Supply / Cache เมื่อปิดโหมด Blink-Collect",
		Desc = "ใช้เป็นโหมดเดินไปเก็บแบบปกติหากปิด Instant Blink-Collect ด้านบน",
		Icon = "box",
		Value = state.autoWalkSupply,
		Callback = function(v: boolean)
			state.autoWalkSupply = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "กด/ค้างปุ่ม F ทำภารกิจ & ขึ้นฮ. Evac อัตโนมัติ (Auto-Interact F)",
		Desc = "วาง C4, กดคอนโซล, เปิดเบรกเกอร์ และขึ้นเฮลิคอปเตอร์ Evac อัตโนมัติ",
		Icon = "zap",
		Value = state.autoInteractF,
		Callback = function(v: boolean)
			state.autoInteractF = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ยอมให้กด WASD แทรกได้ทันทีเมื่อต้องการคุมเอง",
		Desc = "เมื่อกดปุ่มเดินเอง ระบบเดินอัตโนมัติจะหยุดชั่วคราว และเดินต่อทันทีเมื่อปล่อยปุ่ม",
		Icon = "footprints",
		Value = state.autoWalkYieldWasd,
		Callback = function(v: boolean)
			state.autoWalkYieldWasd = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "แสดงเส้นนำทาง & สถานะภารกิจบนหน้าจอ (Nav HUD)",
		Icon = "map-pin",
		Value = state.autoWalkVisual,
		Callback = function(v: boolean)
			state.autoWalkVisual = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เปิด Fast-Forward เวฟอัตโนมัติ",
		Desc = "เปิดเร่งความเร็วเวฟให้อัตโนมัติเมื่อปุ่ม FastForward พร้อมใช้งาน",
		Icon = "fast-forward",
		Value = state.autoFastForward,
		Callback = function(v: boolean)
			state.autoFastForward = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Smart Auto-Upgrade (เลือกการ์ดอัปเกรดอัตโนมัติ)",
		Desc = "อ่านระดับความหายากจริง (Legendary > Epic > Rare) + การ์ด DPS สูง (ใช้ได้กับการ์ด 3 ใบจากกล่องทองด้วย)",
		Icon = "layers",
		Value = state.autoPickUpgrade,
		Callback = function(v: boolean)
			state.autoPickUpgrade = v
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "รูปแบบการเลือกการ์ด (Draft Mode)",
		Values = { "Smart Best Rarity", "Slot 1", "Slot 2", "Slot 3", "Random" },
		Value = state.upgradeMode,
		Callback = function(v: string)
			state.upgradeMode = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto กด Reroll ฟรีเมื่อการ์ดระดับต่ำ (< Epic)",
		Desc = "ถ้ามีการ์ดที่ติด Reroll ฟรีและยังไม่ได้ Epic/Legendary จะสุ่มใหม่ก่อนเลือก",
		Icon = "refresh-cw",
		Value = state.autoRerollUpgrade,
		Callback = function(v: boolean)
			state.autoRerollUpgrade = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto กด Continue ช่วงพักเวฟ (Trials/Break)",
		Desc = "ส่งคำสั่ง Continue อัตโนมัติเมื่ออยู่ในช่วงพักระหว่างเวฟ",
		Icon = "play",
		Value = state.autoContinueRest,
		Callback = function(v: boolean)
			state.autoContinueRest = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto กด Replay หลังจบด่านอัตโนมัติ (สำหรับโหมด Manual/Repeat)",
		Desc = "โหวตเล่นด่านเดิมซ้ำอัตโนมัติเมื่อจบด่าน (โหมด Auto-Clear All จะสลับไปด่านถัดไปให้อัตโนมัติเมื่อผ่าน)",
		Icon = "rotate-ccw",
		Value = state.autoReplayMission,
		Callback = function(v: boolean)
			state.autoReplayMission = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto ชุบชีวิตเพื่อนที่ล้มใกล้ตัว",
		Desc = "กด ProximityPrompt ชุบเพื่อนอัตโนมัติเมื่ออยู่ระยะชุบ",
		Icon = "heart-pulse",
		Value = state.autoRevive,
		Callback = function(v: boolean)
			state.autoRevive = v
			autoSave()
		end,
	})

	MissionsTab:Section({ Title = "5. ติดตามเควส, Trials Mythic & Conquest War" })

	local QuestTrackerCard = MissionsTab:Paragraph({
		Title = "รายการเควสที่กำลังทำอยู่ (Daily / Weekly / Vault)",
		Desc = "กำลังโหลดข้อมูลเควส...",
	})

	local TrialsConquestCard = MissionsTab:Paragraph({
		Title = "Daily Trials Mythic & Conquest War (Live)",
		Desc = "กำลังโหลดสถานะ Trials & Conquest...",
	})

	-- ============================================================
	--  TAB 5: ESP & Visuals (Zombies, Bosses, Danger/Acid, Loot)
	-- ============================================================
	local EspTab = Window:Tab({
		Title = t("tab_zday_esp"),
		Icon = "eye",
	})

	EspTab:Section({ Title = "Zombie, Boss, Danger & Loot ESP" })

	EspTab:Toggle({
		Title = "Zombie ESP (กรอบ + ชื่อ + ระยะ)",
		Icon = "skull",
		Value = state.zombieEsp,
		Callback = function(v: boolean)
			state.zombieEsp = v
			autoSave()
		end,
	})

	EspTab:Toggle({
		Title = "เน้นสีทองสำหรับ Boss Zombies",
		Icon = "crown",
		Value = state.bossHighlight,
		Callback = function(v: boolean)
			state.bossHighlight = v
			autoSave()
		end,
	})

	EspTab:Toggle({
		Title = "เส้นลากหาซอมบี้ (Zombie Tracers)",
		Icon = "trending-up",
		Value = state.zombieTracers,
		Callback = function(v: boolean)
			state.zombieTracers = v
			autoSave()
		end,
	})

	EspTab:Slider({
		Title = "ระยะแสดง ESP สูงสุด (studs)",
		Value = { Min = 50, Max = 600, Default = state.espMaxDistance },
		Step = 10,
		Callback = function(v: number)
			state.espMaxDistance = v
			autoSave()
		end,
	})

	EspTab:Toggle({
		Title = "Danger & Acid Zone ESP (เตือนวงแดงบอส/บ่อกรด)",
		Desc = "แสดงป้ายเตือนตำแหน่งอันตรายจาก ZY_Telegraphs และ ZY_Acid",
		Icon = "triangle-alert",
		Value = state.dangerEsp,
		Callback = function(v: boolean)
			state.dangerEsp = v
			autoSave()
		end,
	})

	EspTab:Toggle({
		Title = "Loot & Presents ESP",
		Desc = "แสดงตำแหน่งกล่องลูทและกล่องของขวัญอีเวนต์ทะลุกำแพง",
		Icon = "package",
		Value = state.lootEsp,
		Callback = function(v: boolean)
			state.lootEsp = v
			autoSave()
		end,
	})

	UF.AppendVisualControls(ctx, EspTab, state, universalEngine, autoSave)

	-- ============================================================
	--  TAB 6 & 7: Player & Utility (Shared)
	-- ============================================================
	UF.BuildPlayerAndUtilityTabs(ctx, Window, state, universalEngine, autoSave, false)

	-- ============================================================
	--  TAB 8 & 9: Settings (Multi-Profile, Share, Webhook, WS) & Team Newsoyes
	-- ============================================================
	UF.BuildSharedFooterTabs(
		ctx,
		Window,
		entry.id,
		activeProfile,
		function(newName)
			activeProfile = newName
		end,
		function()
			return state
		end,
		function(profName)
			ctx.LaunchGame(entry.id, profName)
		end,
		{
			overlay = overlay,
			defaults = defaults,
			companion = companionRef,
		}
	)

	pcall(function()
		Window:SelectTab(if isMissions then 4 else 1)
	end)

	-- ============================================================
	--  RUNTIME ENGINES (Auto-Dodge + Zero-Lag Combat + ESP)
	-- ============================================================
	local fovCircle = maid:AddDrawing("Circle", {
		Color = Color3.fromRGB(0, 229, 255),
		Thickness = 1.5,
		Filled = false,
		Transparency = 0.85,
		Radius = state.aimbotFov,
		Visible = false,
	})

	local dodgeLine = maid:AddDrawing("Line", {
		Color = Color3.fromRGB(0, 229, 255),
		Thickness = 2.2,
		Transparency = 0.9,
		Visible = false,
	})

	local dodgeAlertText = maid:AddDrawing("Text", {
		Color = Color3.fromRGB(255, 206, 68),
		Size = 15,
		Center = true,
		Outline = true,
		Visible = false,
	})

	local navLine = maid:AddDrawing("Line", {
		Color = Color3.fromRGB(52, 211, 153),
		Thickness = 2.0,
		Transparency = 0.85,
		Visible = false,
	})

	local navAlertText = maid:AddDrawing("Text", {
		Color = Color3.fromRGB(52, 211, 153),
		Size = 14,
		Center = true,
		Outline = true,
		Visible = false,
	})

	local MAX_ESP_SLOTS = 45
	local zombiePool: { { box: any, text: any, tracer: any } } = {}
	local lootPool: { { text: any } } = {}
	local dangerPool: { { text: any } } = {}
	local zombieTargetsBuf: { any } = {}
	local combatTargetsBuf: { any } = {}
	local combatCandidatesBuf: { { z: any, aimPos: Vector3, score: number, inFov: boolean } } = {}
	local dodgeZombiesBuf: { any } = {}

	local wallRayParams = RaycastParams.new()
	wallRayParams.FilterType = Enum.RaycastFilterType.Exclude
	wallRayParams.CollisionGroup = "Bullets"

	local dodgeRayParams = RaycastParams.new()
	dodgeRayParams.FilterType = Enum.RaycastFilterType.Exclude
	dodgeRayParams.RespectCanCollide = true
	pcall(function()
		dodgeRayParams.CollisionGroup = "Players"
	end)

	-- Live Danger list bridge (reads Client.Danger internal list directly, with fallback hook)
	local liveDangerList: { any }? = nil
	local fallbackDangerList: { any } = {}
	if DangerMod and type(DangerMod.add) == "function" then
		if type(debug) == "table" and type(debug.getupvalue) == "function" then
			local okUp, upVal = pcall(debug.getupvalue :: any, DangerMod.add, 1)
			if okUp and type(upVal) == "table" then
				liveDangerList = upVal
			end
		end
		if not liveDangerList then
			local origDangerAdd = DangerMod.add
			local origDangerRemove = DangerMod.remove
			maid:Override(DangerMod, "add", function(...)
				local entryObj = origDangerAdd(...)
				if type(entryObj) == "table" then
					table.insert(fallbackDangerList, entryObj)
				end
				return entryObj
			end)
			if type(origDangerRemove) == "function" then
				maid:Override(DangerMod, "remove", function(entryObj: any)
					local idx = table.find(fallbackDangerList, entryObj)
					if idx then
						table.remove(fallbackDangerList, idx)
					end
					return origDangerRemove(entryObj)
				end)
			end
			liveDangerList = fallbackDangerList
		end
	end

	local function buildNonWorldFilter(cam: Camera?): { Instance }
		local filter: { Instance } = {}
		if lp.Character then
			table.insert(filter, lp.Character)
		end
		if cam then
			table.insert(filter, cam)
		end
		for _, folderName in ipairs({ "ZY_Zombies", "ZY_Effects", "ZY_Acid", "ZY_Telegraphs", "ZY_Loot", "ZY_Presents" }) do
			local f = workspace:FindFirstChild(folderName)
			if f then
				table.insert(filter, f)
			end
		end
		return filter
	end

	-- Cached non-world raycast filter (avoids per-frame table allocation & C++ RaycastParams rebuilds)
	local rayCache = {
		list = {} :: { Instance },
		char = nil :: Model?,
		cam = nil :: Camera?,
		at = 0,
		ver = 0,
	}
	local dodgeFilterVer = -1
	local wallFilterVer = -1

	local function syncRayFilter(params: RaycastParams, cam: Camera?, now: number, lastVer: number): number
		local ch = lp.Character
		if (now - rayCache.at >= 0.65) or ch ~= rayCache.char or cam ~= rayCache.cam then
			rayCache.list = buildNonWorldFilter(cam)
			rayCache.char = ch
			rayCache.cam = cam
			rayCache.at = now
			rayCache.ver += 1
		end
		if lastVer ~= rayCache.ver then
			params.FilterDescendantsInstances = rayCache.list
			return rayCache.ver
		end
		return lastVer
	end

	local function getAimWorldPos(z: any): Vector3
		if state.aimbotPart == "Head (Headshot)" then
			local head = z.body and z.body.parts and z.body.parts.Head
			if head and typeof(head.Position) == "Vector3" then
				return head.Position
			end
			local scale = (z.cfg and z.cfg.Scale) or 1
			return z.position + Vector3.new(0, 3.2 * scale, 0)
		end
		local torso = z.body and z.body.parts and (z.body.parts.UpperTorso or z.body.parts.Torso)
		if torso and typeof(torso.Position) == "Vector3" then
			return torso.Position
		end
		local scale = (z.cfg and z.cfg.Scale) or 1
		return z.position + Vector3.new(0, 2.0 * scale, 0)
	end

	local function isVisibleFromCamera(origin: Vector3, targetPos: Vector3): boolean
		if not state.aimbotWallCheck then
			return true
		end
		local delta = targetPos - origin
		local hit = workspace:Raycast(origin, delta, wallRayParams)
		if not hit then
			return true
		end
		return (hit.Position - targetPos).Magnitude < 3.5
	end

	local function isAimbotKeyActive(): boolean
		if state.aimbotActivation == "Always On" then
			return true
		elseif state.aimbotActivation == "Hold Left Click (Shoot)" then
			return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		end
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end

	-- Shared Auto-Dodge + Auto-Mission / Auto-Quest live state
	local isDodgingNow = false
	local activeDodgeDir: Vector3? = nil
	local activeDodgeReason = ""

	type MissionPromptInfo = {
		prompt: ProximityPrompt,
		pos: Vector3,
		isObjective: boolean,
		isSupply: boolean,
		isCache: boolean,
		label: string,
	}

	type MissionGoalInfo = {
		pos: Vector3,
		label: string,
		kind: string,
		stopDist: number,
		backoffDist: number?,
		targetPrompt: ProximityPrompt?,
	}

	local cachedRouteMap: Instance? = nil
	local cachedRouteNodes: { RouteNode }? = nil
	local cachedMissionPrompts: { MissionPromptInfo } = {}
	local currentMissionGoal: MissionGoalInfo? = nil
	local activeRouteWaypoint: Vector3? = nil
	local activePathWaypoints: { PathWaypoint } = {}
	local activePathIdx = 1
	local isHoldingPromptNow = false
	local holdingPromptLabel = ""
	local isBlinkCollectingNow = false
	local activeBlinkLabel = ""
	local sessionCachesOpened = 0
	local sessionPresentsCollected = 0
	local sessionLootCollected = 0
	local atObjectiveSig = ""
	local atObjectiveSince = 0
	local isWalkingToGoalNow = false
	local activeWalkDir: Vector3? = nil
	local activeNavStatus = "STANDBY"
	local lastStuckCheckPos: Vector3? = nil
	local lastStuckCheckTime = os.clock()
	local lastAutoJumpTime = 0

	local function getQuestStatusSummary(): {
		lines: { string },
		hasGymQuest: boolean,
		needsHardExtract: boolean,
		incompleteCount: number,
		claimableCount: number,
	}
		local lines: { string } = {}
		local hasGymQuest = false
		local needsHardExtract = false
		local incompleteCount = 0
		local claimableCount = 0

		local raw = lp:GetAttribute("Challenges")
		if type(raw) == "string" and raw ~= "" then
			local ok, data = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if ok and type(data) == "table" then
				local chCfg = RewardsCfg and RewardsCfg.Challenges
				for _, bucket in ipairs({ "Daily", "Weekly", "Vault" }) do
					local rows = data[bucket]
					local bucketCfg = chCfg and chCfg[bucket]
					local listCfg = bucketCfg and bucketCfg.List
					if type(rows) == "table" then
						for _, row in ipairs(rows) do
							if type(row) == "table" then
								local qId = tonumber(row[1]) or 0
								local prog = tonumber(row[2]) or 0
								local done = row[3] == true
								local claimed = row[4] == true
								local def = listCfg and listCfg[qId]
								local statName = (def and tostring(def.Stat or "")) or ""
								local goalNum = (def and tonumber(def.Goal)) or 0
								local descText = if def and type(def.Text) == "string"
									then string.format(def.Text, tostring(goalNum))
									else (bucket .. " #" .. tostring(qId))
								if done and not claimed then
									claimableCount += 1
								elseif not done then
									incompleteCount += 1
									if statName == "Curls" or statName == "Rebirths" then
										hasGymQuest = true
									elseif statName == "HardExtracts" then
										needsHardExtract = true
									end
								end
								local badge = if claimed then "[✓]" elseif done then "[CLAIM!]" else string.format("[%d/%d]", math.floor(prog), math.floor(goalNum))
								table.insert(lines, string.format("%s %s %s", if bucket == "Daily" then "[D]" elseif bucket == "Weekly" then "[W]" else "[V]", descText, badge))
							end
						end
					end
				end
			end
		end
		-- Also check Christmas Event Quests for Gym Curls quest!
		local rawEq = lp:GetAttribute("EventQuests")
		if type(rawEq) == "string" and rawEq ~= "" then
			local okEq, eqData = pcall(function()
				return HttpService:JSONDecode(rawEq)
			end)
			if okEq and type(eqData) == "table" and type(eqData.List) == "table" then
				local evCfg: any = if EventsCfg and type(EventsCfg.get) == "function" then select(2, pcall(EventsCfg.get)) else nil
				local qListCfg = type(evCfg) == "table" and type(evCfg.Quests) == "table" and evCfg.Quests.List
				for _, row in ipairs(eqData.List) do
					if type(row) == "table" and row[3] ~= true then
						local qId = tonumber(row[1]) or 0
						local prog = tonumber(row[2]) or 0
						local def = qListCfg and qListCfg[qId]
						local statName = (type(def) == "table" and tostring(def.Stat or "")) or ""
						local goalNum = (type(def) == "table" and tonumber(def.Goal)) or 0
						if goalNum > 0 and prog < goalNum and statName == "Curls" then
							hasGymQuest = true
						end
					end
				end
			end
		end
		return {
			lines = lines,
			hasGymQuest = hasGymQuest,
			needsHardExtract = needsHardExtract,
			incompleteCount = incompleteCount,
			claimableCount = claimableCount,
		}
	end

	local function getCurrentMapModel(): Instance?
		if WorldMod and type(WorldMod.map) == "function" then
			local ok, m = pcall(WorldMod.map)
			if ok and m then
				return m
			end
		end
		local mapName = workspace:GetAttribute("ZY_Map")
		if type(mapName) == "string" and mapName ~= "" then
			return workspace:FindFirstChild(mapName)
		end
		return nil
	end

	local function getMapRoute(): { RouteNode }?
		local mapModel = getCurrentMapModel()
		if mapModel == cachedRouteMap then
			return cachedRouteNodes
		end
		cachedRouteMap = mapModel
		cachedRouteNodes = nil
		if not mapModel then
			return nil
		end
		local routeFolder = mapModel:FindFirstChild("Route")
		if not routeFolder then
			return nil
		end
		local parts: { BasePart } = {}
		for _, child in ipairs(routeFolder:GetChildren()) do
			if child:IsA("BasePart") and tonumber(child.Name) then
				table.insert(parts, child)
			end
		end
		table.sort(parts, function(a, b)
			return (tonumber(a.Name) or 0) < (tonumber(b.Name) or 0)
		end)
		if #parts >= 2 then
			local nodes: { RouteNode } = {}
			local accum = 0
			for i, p in ipairs(parts) do
				if i > 1 then
					accum += (p.Position - parts[i - 1].Position).Magnitude
				end
				nodes[i] = { p = p.Position, s = accum }
			end
			cachedRouteNodes = nodes
		end
		return cachedRouteNodes
	end

	local function computeRouteLookahead(myPos: Vector3, goalPos: Vector3): Vector3
		local nodes = getMapRoute()
		if not nodes then
			return goalPos
		end
		local myS, myOff = routeProject(nodes, myPos)
		local goalS, goalOff = routeProject(nodes, goalPos)
		local deltaS = goalS - myS
		if myOff <= 48 and goalOff <= 75 and math.abs(deltaS) > 14 then
			local step = math.min(20, math.abs(deltaS))
			local nextS = myS + (if deltaS > 0 then step else -step)
			return routeSample(nodes, nextS)
		end
		return goalPos
	end

	local function isItemTakenByMe(item: Instance): boolean
		if item:GetAttribute("Opened") == true then
			return true
		end
		local taken = "," .. tostring(item:GetAttribute("Taken") or "") .. ","
		return string.find(taken, "," .. tostring(lp.UserId) .. ",", 1, true) ~= nil
	end

	local function scanMissionPrompts(): { MissionPromptInfo }
		local found: { MissionPromptInfo } = {}
		local seen: { [ProximityPrompt]: boolean } = {}
		if not isMissions then
			return found
		end

		local function collectFrom(rootInst: Instance?, isObj: boolean, isSup: boolean, isCache: boolean)
			if not rootInst then
				return
			end
			for _, desc in ipairs(rootInst:GetDescendants()) do
				if desc:IsA("ProximityPrompt") and desc.Enabled and not seen[desc] and not IGNORED_PROMPT_NAMES[desc.Name] then
					local pos = getPromptWorldPos(desc)
					if pos then
						seen[desc] = true
						local lbl = if desc.ActionText ~= "" then desc.ActionText elseif desc.ObjectText ~= "" then desc.ObjectText else desc.Name
						table.insert(found, {
							prompt = desc,
							pos = pos,
							isObjective = isObj,
							isSupply = isSup,
							isCache = isCache,
							label = lbl,
						})
					end
				end
			end
		end

		local mapModel = getCurrentMapModel()
		if mapModel then
			collectFrom(mapModel:FindFirstChild("Objectives"), true, false, false)
			collectFrom(mapModel, true, false, false)
		end
		for _, supplyModel in ipairs(getAllSupplyModels()) do
			if hasItemLanded(supplyModel) and not isItemTakenByMe(supplyModel) then
				local isCacheBox = supplyModel:GetAttribute("Cache") == true
				collectFrom(supplyModel, false, true, isCacheBox)
			end
		end
		return found
	end

	local function findActiveRaidPoint(): { pos: Vector3, radius: number, title: string }?
		local mapModel = getCurrentMapModel()
		local pts = mapModel and mapModel:FindFirstChild("Points")
		if not pts then
			return nil
		end
		local frontOrder = tonumber(workspace:GetAttribute("ZY_RaidFront"))
		if not frontOrder then
			return nil
		end
		for _, child in ipairs(pts:GetChildren()) do
			if child:IsA("BasePart") and tonumber(child:GetAttribute("Order")) == frontOrder then
				return {
					pos = child.Position,
					radius = tonumber(child:GetAttribute("Radius")) or 40,
					title = tostring(child:GetAttribute("Title") or child.Name),
				}
			end
		end
		return nil
	end

	local function resolveCurrentMissionGoal(myPos: Vector3): MissionGoalInfo?
		if not isMissions then
			return nil
		end
		if lp:GetAttribute("Extracted") == true then
			return nil
		end

		local phase = tostring(workspace:GetAttribute("ZY_Phase") or "")
		if phase == "Over" or phase == "" then
			return nil
		end

		local objText = tostring(workspace:GetAttribute("ZY_Objective") or phase)
		local objPosAttr = workspace:GetAttribute("ZY_ObjectivePos")
		local objPos: Vector3? = if typeof(objPosAttr) == "Vector3" then objPosAttr else nil
		local mapModel = getCurrentMapModel()
		local landingPart = mapModel and mapModel:FindFirstChild("LandingZone")

		-- 1) Evac / Escape / Boarding helicopter
		if phase == "Inbound" or phase == "Board" or phase == "Escape" then
			local targetPos: Vector3? = nil
			if landingPart and landingPart:IsA("BasePart") then
				targetPos = landingPart.Position
			elseif objPos then
				targetPos = objPos
			end
			if targetPos then
				return {
					pos = targetPos,
					label = if phase == "Board" then "BOARD EVAC HELI" else "RUN TO EVAC",
					kind = "EVAC",
					stopDist = 2.5,
				}
			end
		end

		-- 1.5) Fuse Phase (charge planted — keep safe defending distance from the bomb)
		if phase == "Fuse" and objPos then
			return {
				pos = objPos,
				label = "DEFEND CHARGE (SAFE DIST)",
				kind = "FUSE_BACKOFF",
				stopDist = 28,
				backoffDist = 20,
			}
		end

		-- 1.75) Golden Upgrade Cache walk priority (when remoteBlinkCollect is OFF, walk directly to golden cache even during Advance/Wave!)
		if not state.remoteBlinkCollect and (state.autoWalkSupply or state.autoCollectCaches or state.autoFarmMaster) then
			local bestCache: MissionPromptInfo? = nil
			local bestCacheDist = math.huge
			for _, pInfo in ipairs(cachedMissionPrompts) do
				if pInfo.isCache and pInfo.prompt.Parent and pInfo.prompt.Enabled then
					local d = (pInfo.pos - myPos).Magnitude
					if d <= 320 and d < bestCacheDist then
						bestCacheDist = d
						bestCache = pInfo
					end
				end
			end
			if bestCache then
				local stopR = math.clamp(bestCache.prompt.MaxActivationDistance - 2.5, 2.5, 5.5)
				return {
					pos = bestCache.pos,
					label = "CACHE: " .. bestCache.label,
					kind = "SUPPLY_DROP",
					stopDist = stopR,
					targetPrompt = bestCache.prompt,
				}
			end
		end

		-- 2) Interact F Objectives (Plant C4, Override Console, Breakers, Switches) & Tight Advance Checkpoints
		if phase == "Plant" or phase == "Override" or phase == "Advance" or phase == "Sneak" or phase == "Hive" then
			local bestPromptInfo: MissionPromptInfo? = nil
			local bestPromptDist = math.huge
			for _, pInfo in ipairs(cachedMissionPrompts) do
				if pInfo.isObjective and pInfo.prompt.Parent and pInfo.prompt.Enabled then
					local dRef = if objPos then (pInfo.pos - objPos).Magnitude else (pInfo.pos - myPos).Magnitude
					if (phase == "Plant" or phase == "Override") or dRef <= 45 then
						if dRef < bestPromptDist then
							bestPromptDist = dRef
							bestPromptInfo = pInfo
						end
					end
				end
			end
			if bestPromptInfo then
				local stopR = math.clamp(bestPromptInfo.prompt.MaxActivationDistance - 2.5, 2.5, 5.5)
				return {
					pos = bestPromptInfo.pos,
					label = "F: " .. bestPromptInfo.label,
					kind = "INTERACT_F",
					stopDist = stopR,
					targetPrompt = bestPromptInfo.prompt,
				}
			end
			if objPos then
				return {
					pos = objPos,
					label = if objText ~= "" then objText else phase,
					kind = "OBJECTIVE",
					stopDist = 2.5,
				}
			end
		end

		-- 3.5) Auto-Walk Supply Drops & Upgrade Caches (when remoteBlinkCollect is OFF or walking to Ammo Drops)
		if (state.autoWalkSupply or state.autoFarmMaster) and not state.remoteBlinkCollect then
			local maxSupplyDist = if phase == "Break" then math.huge
				elseif (phase == "Assault" or phase == "Defend" or phase == "Hold") then 75
				else 240
			local bestSupply: MissionPromptInfo? = nil
			local bestSupplyDist = math.huge
			for _, pInfo in ipairs(cachedMissionPrompts) do
				if pInfo.isSupply and pInfo.prompt.Parent and pInfo.prompt.Enabled then
					local d = (pInfo.pos - myPos).Magnitude
					if d <= maxSupplyDist and d < bestSupplyDist then
						bestSupplyDist = d
						bestSupply = pInfo
					end
				end
			end
			if bestSupply then
				local stopR = math.clamp(bestSupply.prompt.MaxActivationDistance - 2.5, 2.5, 5.5)
				return {
					pos = bestSupply.pos,
					label = "SUPPLY: " .. bestSupply.label,
					kind = "SUPPLY_DROP",
					stopDist = stopR,
					targetPrompt = bestSupply.prompt,
				}
			end
		end

		-- 4) Capture / Defend / Hold Zone (Raids, Demolition Hold, Meltdown Pens)
		if phase == "Assault" or phase == "Defend" or phase == "Hold" then
			local raidPt = findActiveRaidPoint()
			local centerPos = (raidPt and raidPt.pos) or objPos
			if centerPos then
				local zRad = (raidPt and raidPt.radius) or 20
				local holdStop = math.clamp(zRad * 0.25, 3.5, 9.0)
				return {
					pos = centerPos,
					label = if objText ~= "" then objText elseif raidPt then ("HOLD " .. raidPt.title) else "HOLD ZONE",
					kind = "HOLD_ZONE",
					stopDist = holdStop,
				}
			end
		end

		-- 5) Boss / Fight / Wave with explicit objective marker
		if objPos then
			return {
				pos = objPos,
				label = if objText ~= "" then objText else phase,
				kind = if phase == "Boss" then "BOSS" else "OBJECTIVE",
				stopDist = if phase == "Boss" then 24 else 3.0,
			}
		end

		-- 6) Wave Defense / Survival (hunt straggler zombies if far away, else stay near arena center)
		if (phase == "Wave" or phase == "Fight" or phase == "Boss") and ZombieRenderer and type(ZombieRenderer.targets) == "function" then
			local tmp: { any } = {}
			pcall(ZombieRenderer.targets, tmp)
			local nearestZPos: Vector3? = nil
			local nearestZDist = math.huge
			for _, z in ipairs(tmp) do
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local d = (z.position - myPos).Magnitude
					if d < nearestZDist then
						nearestZDist = d
						nearestZPos = z.position
					end
				end
			end
			if nearestZPos and nearestZDist > 52 then
				return {
					pos = nearestZPos,
					label = "HUNT STRAGGLER ZOMBIE",
					kind = "HUNT",
					stopDist = 28,
				}
			end
		end

		return nil
	end

	-- Background Worker A: Auto-Interact F (ProximityPrompts) + Auto-Board Evac Helicopter
	maid:Spawn(function(m)
		local lastBoardFire = 0
		local lastPromptTry = 0
		while m:IsAlive() do
			local enabledF = isMissions and (state.autoInteractF or state.autoFarmMaster)
			if not enabledF then
				isHoldingPromptNow = false
				holdingPromptLabel = ""
				task.wait(0.3)
				continue
			end

			local now = os.clock()
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local aliveNow = hrp ~= nil and hum ~= nil and hum.Health > 0
				and lp:GetAttribute("Downed") ~= true
				and lp:GetAttribute("Floored") ~= true

			if not aliveNow or not hrp then
				isHoldingPromptNow = false
				holdingPromptLabel = ""
				task.wait(0.25)
				continue
			end

			-- 1) Auto-Board Evac Helicopter when in Board phase
			if workspace:GetAttribute("ZY_Phase") == "Board" and lp:GetAttribute("Extracted") ~= true and BoardRemote and (now - lastBoardFire > 0.4) then
				local canBoardNow = MissionMod and MissionMod.boardable == true
				if not canBoardNow then
					local mapModel = getCurrentMapModel()
					local lz = mapModel and mapModel:FindFirstChild("LandingZone")
					if lz and lz:IsA("BasePart") then
						local d = (hrp.Position - lz.Position).Magnitude
						if d <= math.max(lz.Size.X, lz.Size.Z) * 0.5 + 12 then
							canBoardNow = true
						end
					end
				end
				if canBoardNow then
					lastBoardFire = now
					BoardRemote:FireServer()
				end
			end

			-- 2) Auto-Press / Auto-Hold F for mission objective & nearby supply ProximityPrompts
			if not isDodgingNow and (now - lastPromptTry > 0.2) then
				local bestTarget: MissionPromptInfo? = nil
				local bestDist = math.huge
				for _, pInfo in ipairs(cachedMissionPrompts) do
					local pr = pInfo.prompt
					if pr and pr.Parent and pr.Enabled then
						local pPos = getPromptWorldPos(pr) or pInfo.pos
						local d = (hrp.Position - pPos).Magnitude
						local reach = math.max(pr.MaxActivationDistance, 8) + 1.5
						if d <= reach then
							local priorityBias = if pInfo.isObjective then 0 else 100
							if (d + priorityBias) < bestDist then
								bestDist = d + priorityBias
								bestTarget = pInfo
							end
						end
					end
				end

				if bestTarget then
					lastPromptTry = now
					local pr = bestTarget.prompt
					if type(fireproximityprompt) == "function" then
						pcall(fireproximityprompt, pr)
					end
					if pr.HoldDuration > 0 and pr.Parent and pr.Enabled then
						task.wait(0.18)
						if m:IsAlive() and pr.Parent and pr.Enabled and not isDodgingNow then
							isHoldingPromptNow = true
							holdingPromptLabel = bestTarget.label
							pcall(function()
								pr:InputHoldBegin()
							end)
							local holdEnd = os.clock() + pr.HoldDuration + 0.35
							while m:IsAlive() and os.clock() < holdEnd do
								if not pr.Parent or not pr.Enabled or isDodgingNow or lp:GetAttribute("Downed") == true then
									break
								end
								local curHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
								local curPos = getPromptWorldPos(pr) or bestTarget.pos
								if not curHrp or (curHrp.Position - curPos).Magnitude > (pr.MaxActivationDistance + 3.5) then
									break
								end
								task.wait(0.1)
							end
							pcall(function()
								pr:InputHoldEnd()
							end)
							if pr.Parent and pr.Enabled and type(fireproximityprompt) == "function" then
								pcall(fireproximityprompt, pr)
							end
							isHoldingPromptNow = false
							holdingPromptLabel = ""
						end
					end
				end
			end

			task.wait(0.15)
		end
	end)

	-- Background Worker B: Mission Prompt Scanner + Route & Async PathfindingService Solver
	maid:Spawn(function(m)
		local lastPathCompute = 0
		local navBlockRayParams = RaycastParams.new()
		navBlockRayParams.FilterType = Enum.RaycastFilterType.Exclude
		navBlockRayParams.RespectCanCollide = true

		while m:IsAlive() do
			local needNav = isMissions and (state.autoMissionWalk or state.autoInteractF or state.autoFarmMaster)
			if not needNav then
				table.clear(cachedMissionPrompts)
				currentMissionGoal = nil
				activeRouteWaypoint = nil
				table.clear(activePathWaypoints)
				activeNavStatus = "OFF"
				task.wait(0.45)
				continue
			end

			cachedMissionPrompts = scanMissionPrompts()
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local goal = resolveCurrentMissionGoal(hrp.Position)
				currentMissionGoal = goal
				if goal and (state.autoMissionWalk or state.autoFarmMaster) then
					local routeWp = computeRouteLookahead(hrp.Position, goal.pos)
					activeRouteWaypoint = routeWp

					local now = os.clock()
					local flatGoalDist = Vector3.new(goal.pos.X - hrp.Position.X, 0, goal.pos.Z - hrp.Position.Z).Magnitude
					local vertGoalDist = math.abs(goal.pos.Y - hrp.Position.Y)
					local needToMove = flatGoalDist > goal.stopDist or vertGoalDist > 7.5
					if goal.kind == "FUSE_BACKOFF" and goal.backoffDist then
						needToMove = flatGoalDist < goal.backoffDist
					end

					if needToMove and not isHoldingPromptNow and not isBlinkCollectingNow then
						navBlockRayParams.FilterDescendantsInstances = buildNonWorldFilter(workspace.CurrentCamera)
						local chest = hrp.Position + Vector3.new(0, 0.5, 0)
						local toWp = Vector3.new(routeWp.X - hrp.Position.X, 0, routeWp.Z - hrp.Position.Z)
						local wpDist = toWp.Magnitude
						local blocked = vertGoalDist > 7.5 and flatGoalDist <= 18
						if not blocked and wpDist > 4 then
							local probeLen = math.min(wpDist - 1.5, 22)
							local hit = workspace:Raycast(chest, toWp.Unit * probeLen, navBlockRayParams)
							if hit then
								blocked = true
							end
						end

						local isStuck = false
						if lastStuckCheckPos and (now - lastStuckCheckTime) >= 0.85 then
							local moved = Vector3.new(hrp.Position.X - lastStuckCheckPos.X, 0, hrp.Position.Z - lastStuckCheckPos.Z).Magnitude
							if isWalkingToGoalNow and moved < 1.2 then
								isStuck = true
							end
							lastStuckCheckPos = hrp.Position
							lastStuckCheckTime = now
						elseif not lastStuckCheckPos then
							lastStuckCheckPos = hrp.Position
							lastStuckCheckTime = now
						end

						if (blocked or isStuck) and (now - lastPathCompute > 0.95) then
							lastPathCompute = now
							local okPath, pathObj = pcall(function()
								local p = PathfindingService:CreatePath({
									AgentRadius = 2.2,
									AgentHeight = 5.5,
									AgentCanJump = true,
									WaypointSpacing = 6,
								})
								p:ComputeAsync(hrp.Position, routeWp)
								return p
							end)
							if okPath and pathObj and pathObj.Status == Enum.PathStatus.Success then
								local wps = pathObj:GetWaypoints()
								if #wps >= 2 then
									activePathWaypoints = wps
									activePathIdx = 2
								else
									table.clear(activePathWaypoints)
								end
							else
								table.clear(activePathWaypoints)
							end
						elseif not blocked and not isStuck then
							table.clear(activePathWaypoints)
						end
					else
						table.clear(activePathWaypoints)
					end
				else
					activeRouteWaypoint = nil
					table.clear(activePathWaypoints)
				end
			else
				currentMissionGoal = nil
				activeRouteWaypoint = nil
				table.clear(activePathWaypoints)
			end

			task.wait(0.3)
		end
	end)

	-- Background Worker C: Instant Remote Blink-Collector (Golden Upgrade Cache + Christmas Presents + Loot Crates + Ammo Drops)
	maid:Spawn(function(m)
		local blinkCooldowns: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

		while m:IsAlive() do
			local masterOn = state.autoFarmMaster == true
			local wantCaches = isMissions and (state.autoCollectCaches or masterOn)
			local wantAmmo = isMissions and (state.autoCollectAmmoDrops == true)
			local wantPresents = state.autoCollectPresents or masterOn
			local wantLoot = isMissions and (state.autoCollectLoot or masterOn)
			local blinkOn = state.remoteBlinkCollect ~= false

			if not (wantCaches or wantAmmo or wantPresents or wantLoot) then
				isBlinkCollectingNow = false
				activeBlinkLabel = ""
				task.wait(0.4)
				continue
			end

			local now = os.clock()
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local safeToBlink = hrp ~= nil
				and hum ~= nil
				and hum.Health > 0
				and lp:GetAttribute("Downed") ~= true
				and lp:GetAttribute("Floored") ~= true
				and lp:GetAttribute("Extracted") ~= true
				and not isHoldingPromptNow
				and not isDodgingNow
				and not (CameraController and (CameraController.lobby or CameraController.free))

			if not safeToBlink or not hrp then
				isBlinkCollectingNow = false
				activeBlinkLabel = ""
				task.wait(0.25)
				continue
			end

			local handledOne = false

			-- Priority 1: Golden Upgrade Caches (Cache == true) & optional Green Ammo Drops
			if (wantCaches or wantAmmo) and blinkOn then
				for _, supModel in ipairs(getAllSupplyModels()) do
					if not m:IsAlive() then
						break
					end
					local isCache = supModel:GetAttribute("Cache") == true
					if ((isCache and wantCaches) or (not isCache and wantAmmo))
						and hasItemLanded(supModel)
						and not isItemTakenByMe(supModel)
						and (now - (blinkCooldowns[supModel] or 0) >= 3.0) then
						local pr = supModel:FindFirstChildWhichIsA("ProximityPrompt", true)
						if pr and pr.Parent and pr.Enabled then
							blinkCooldowns[supModel] = now
							local pPos = getPromptWorldPos(pr) or getItemWorldPos(supModel)

							-- Step A: Try direct remote fireproximityprompt first (0ms if server permits)
							if type(fireproximityprompt) == "function" then
								pcall(fireproximityprompt, pr)
								task.wait(0.12)
							end

							-- Step B: If still unopened/untaken, Blink-Open and snap right back!
							if m:IsAlive() and supModel.Parent and pr.Parent and pr.Enabled and not isItemTakenByMe(supModel) and pPos and hrp.Parent then
								local origCf = hrp.CFrame
								isBlinkCollectingNow = true
								activeBlinkLabel = if isCache then "UPGRADE CACHE" else "AMMO DROP"
								local grabCf = CFrame.new(pPos + Vector3.new(0, 2.8, 0))
								pcall(function()
									hrp.AssemblyLinearVelocity = Vector3.zero
									hrp.CFrame = grabCf
								end)
								task.wait(0.05)
								if type(fireproximityprompt) == "function" then
									pcall(fireproximityprompt, pr)
								end
								local holdDur = pr.HoldDuration
								if holdDur > 0 and m:IsAlive() and pr.Parent and pr.Enabled and not isItemTakenByMe(supModel) then
									pcall(function()
										pr:InputHoldBegin()
									end)
									local deadline = os.clock() + holdDur + 0.55
									while m:IsAlive() and os.clock() < deadline do
										if not supModel.Parent or not pr.Parent or not pr.Enabled or isItemTakenByMe(supModel) or lp:GetAttribute("Downed") == true then
											break
										end
										pcall(function()
											hrp.AssemblyLinearVelocity = Vector3.zero
											hrp.CFrame = grabCf
										end)
										task.wait(0.05)
									end
									pcall(function()
										pr:InputHoldEnd()
									end)
									if type(fireproximityprompt) == "function" and pr.Parent and pr.Enabled then
										pcall(fireproximityprompt, pr)
									end
								else
									local deadline = os.clock() + 0.35
									while m:IsAlive() and os.clock() < deadline do
										if not supModel.Parent or not pr.Parent or not pr.Enabled or isItemTakenByMe(supModel) or lp:GetAttribute("Downed") == true then
											break
										end
										pcall(function()
											hrp.AssemblyLinearVelocity = Vector3.zero
											hrp.CFrame = grabCf
										end)
										if type(fireproximityprompt) == "function" then
											pcall(fireproximityprompt, pr)
										end
										task.wait(0.06)
									end
								end
								if hrp.Parent then
									pcall(function()
										hrp.AssemblyLinearVelocity = Vector3.zero
										hrp.CFrame = origCf
									end)
								end
								isBlinkCollectingNow = false
								activeBlinkLabel = ""
							end

							if isCache and (not supModel.Parent or isItemTakenByMe(supModel) or not pr.Enabled) then
								sessionCachesOpened += 1
							end
							handledOne = true
							break
						end
					end
				end
			end

			-- Priority 2: Christmas Event Presents (ZY_Presents) & Loot Crates (ZY_Loot)
			-- NOTE: Both folders have CanTouch=false and no ProximityPrompt; server validates player HRP position distance!
			if not handledOne and (wantPresents or wantLoot) then
				local targets: { { item: Instance, isPresent: boolean, pos: Vector3 } } = {}
				if wantPresents then
					local presFolder = workspace:FindFirstChild("ZY_Presents")
					if presFolder then
						for _, item in ipairs(presFolder:GetChildren()) do
							if hasItemLanded(item) and not isItemTakenByMe(item) and (now - (blinkCooldowns[item] or 0) >= 2.5) then
								local pos = getItemWorldPos(item)
								if pos then
									table.insert(targets, { item = item, isPresent = true, pos = pos })
								end
							end
						end
					end
				end
				if wantLoot then
					local lootFolder = workspace:FindFirstChild("ZY_Loot")
					if lootFolder then
						for _, item in ipairs(lootFolder:GetChildren()) do
							if hasItemLanded(item) and not isItemTakenByMe(item) and (now - (blinkCooldowns[item] or 0) >= 2.5) then
								local pos = getItemWorldPos(item)
								if pos then
									table.insert(targets, { item = item, isPresent = false, pos = pos })
								end
							end
						end
					end
				end

				if #targets > 0 and hrp.Parent then
					if blinkOn then
						local origCf = hrp.CFrame
						isBlinkCollectingNow = true
						for _, tInfo in ipairs(targets) do
							if not m:IsAlive() or not hrp.Parent or lp:GetAttribute("Downed") == true then
								break
							end
							local item = tInfo.item
							blinkCooldowns[item] = os.clock()
							activeBlinkLabel = if tInfo.isPresent then "XMAS PRESENT" else "LOOT CRATE"
							local grabCf = CFrame.new(tInfo.pos + Vector3.new(0, 2.2, 0))
							local bp: BasePart? = if item:IsA("BasePart") then item else item:FindFirstChildWhichIsA("BasePart", true)
							local deadline = os.clock() + 0.45
							while m:IsAlive() and hrp.Parent and os.clock() < deadline do
								if not item.Parent or isItemTakenByMe(item) or lp:GetAttribute("Downed") == true then
									break
								end
								pcall(function()
									hrp.AssemblyLinearVelocity = Vector3.zero
									hrp.CFrame = grabCf
								end)
								if bp and type(firetouchinterest) == "function" then
									pcall(function()
										firetouchinterest(hrp, bp, 0)
										firetouchinterest(hrp, bp, 1)
									end)
								end
								task.wait(0.05)
							end
							if not item.Parent or isItemTakenByMe(item) then
								if tInfo.isPresent then
									sessionPresentsCollected += 1
								else
									sessionLootCollected += 1
								end
							end
						end
						if hrp.Parent then
							pcall(function()
								hrp.AssemblyLinearVelocity = Vector3.zero
								hrp.CFrame = origCf
							end)
						end
						isBlinkCollectingNow = false
						activeBlinkLabel = ""
					elseif type(firetouchinterest) == "function" then
						-- Fallback when remoteBlinkCollect is OFF
						for _, tInfo in ipairs(targets) do
							local bp: BasePart? = if tInfo.item:IsA("BasePart") then tInfo.item else tInfo.item:FindFirstChildWhichIsA("BasePart", true)
							if bp then
								pcall(function()
									firetouchinterest(hrp, bp, 0)
									firetouchinterest(hrp, bp, 1)
								end)
							end
						end
					end
				end
			end

			task.wait(0.35)
		end
	end)

	-- ============================================================
	--  ENGINE A: Unified Movement Controller (Priority Input + 5 = 105)
	--  Priority 1: Auto-Dodge Critical Skills / Boss SAFE Zones
	--  Priority 1.5: Smart Kiting 360° v2 (Hidden Bounds OBB + 30-Stud Anti-Corner + Arena Anchor + Stuck Breakout)
	--  Priority 2: Hold still while completing F ProximityPrompt hold or Blink-Collect
	--  Priority 3: Auto-Walk to Mission Objective (Route + Pathfinding + 16-Dir Hazard-Safe + Bounds-Aware)
	-- ============================================================
	;(function()
	type HiddenBoundObb = {
		invCF: CFrame,
		halfX: number,
		halfY: number,
		halfZ: number,
		pos: Vector3,
		rad: number,
	}

	local kitePrevZombiePos: { [any]: { pos: Vector3, t: number } } = setmetatable({}, { __mode = "k" }) :: any
	local kiteOrbitSign = 1
	local kiteLastOrbitFlip = 0
	local kiteSmoothedDir: Vector3? = nil
	local kiteClearanceBuf: { number } = table.create(32, 30)
	local kiteAvgOpenBuf: { number } = table.create(32, 30)
	local kiteStepNearBuf: { Vector3 } = table.create(32, Vector3.zero)
	local kiteStepMidBuf: { Vector3 } = table.create(32, Vector3.zero)
	local kiteFloorPenaltyBuf: { number } = table.create(32, 0)

	-- Hidden Bounds (CanCollide=true, CanQuery=false) OBB cache + Arena Center Anchor cache (zero game mutation!)
	local cachedBoundsMap: Instance? = nil
	local cachedBoundsList: { HiddenBoundObb } = {}
	local cachedArenaCenter: Vector3? = nil
	local lastBoundsScanAt = 0

	-- Real-time Anti-Stuck & Corner Breakout state for Engine A
	local kiteStuckRefPos: Vector3? = nil
	local kiteStuckRefAt = 0
	local kiteStuckTicks = 0
	local kiteBreakoutUntil = 0
	local kiteBreakoutDir: Vector3? = nil
	local lastUnstickBlinkAt = 0
	local lastKiteJumpAt = 0

	local function refreshMapBoundsAndAnchor(now: number)
		local mapModel = getCurrentMapModel()
		if mapModel == cachedBoundsMap and (now - lastBoundsScanAt < 8.0) then
			return
		end
		cachedBoundsMap = mapModel
		lastBoundsScanAt = now
		table.clear(cachedBoundsList)
		cachedArenaCenter = nil
		if not mapModel then
			return
		end

		-- Cache all CanCollide=true, CanQuery=false parts (map perimeter Bounds, Fill, Lid, Cap!)
		for _, desc in ipairs(mapModel:GetDescendants()) do
			if desc:IsA("BasePart") and desc.CanCollide and not desc.CanQuery then
				local sz = desc.Size
				table.insert(cachedBoundsList, {
					invCF = desc.CFrame:Inverse(),
					halfX = sz.X * 0.5,
					halfY = sz.Y * 0.5,
					halfZ = sz.Z * 0.5,
					pos = desc.Position,
					rad = sz.Magnitude * 0.5 + 2.0,
				})
			end
		end

		-- Compute natural open Arena Center from PlayerSpawns centroid -> LandingZone -> Route midpoint
		local spawnsFolder = mapModel:FindFirstChild("PlayerSpawns")
		if spawnsFolder then
			local sum = Vector3.zero
			local cnt = 0
			for _, p in ipairs(spawnsFolder:GetChildren()) do
				if p:IsA("BasePart") then
					sum += p.Position
					cnt += 1
				end
			end
			if cnt > 0 then
				cachedArenaCenter = sum / cnt
			end
		end
		if not cachedArenaCenter then
			local lz = mapModel:FindFirstChild("LandingZone")
			if lz and lz:IsA("BasePart") then
				cachedArenaCenter = lz.Position
			else
				local nodes = getMapRoute()
				if nodes and #nodes > 0 then
					cachedArenaCenter = nodes[math.max(1, math.floor(#nodes * 0.5))].p
				end
			end
		end
	end

	-- Exact 3D Slab Ray-vs-OBB test against invisible CanQuery=false map Bounds & Fill boxes
	local function raycastHiddenBounds(origin: Vector3, dir: Vector3, maxDist: number): number
		local best = maxDist
		for _, obb in ipairs(cachedBoundsList) do
			local dx = obb.pos.X - origin.X
			local dy = obb.pos.Y - origin.Y
			local dz = obb.pos.Z - origin.Z
			local reach = best + obb.rad
			if (dx * dx + dy * dy + dz * dz) <= (reach * reach) then
				local lo = obb.invCF:PointToObjectSpace(origin)
				local ld = obb.invCF:VectorToObjectSpace(dir)
				local tMin = 0
				local tMax = best
				local hit = true

				if math.abs(ld.X) < 1e-6 then
					if lo.X < -obb.halfX or lo.X > obb.halfX then
						hit = false
					end
				else
					local inv = 1 / ld.X
					local t1 = (-obb.halfX - lo.X) * inv
					local t2 = (obb.halfX - lo.X) * inv
					if t1 > t2 then
						t1, t2 = t2, t1
					end
					if t1 > tMin then
						tMin = t1
					end
					if t2 < tMax then
						tMax = t2
					end
					if tMin > tMax then
						hit = false
					end
				end

				if hit then
					if math.abs(ld.Y) < 1e-6 then
						if lo.Y < -obb.halfY or lo.Y > obb.halfY then
							hit = false
						end
					else
						local inv = 1 / ld.Y
						local t1 = (-obb.halfY - lo.Y) * inv
						local t2 = (obb.halfY - lo.Y) * inv
						if t1 > t2 then
							t1, t2 = t2, t1
						end
						if t1 > tMin then
							tMin = t1
						end
						if t2 < tMax then
							tMax = t2
						end
						if tMin > tMax then
							hit = false
						end
					end
				end

				if hit then
					if math.abs(ld.Z) < 1e-6 then
						if lo.Z < -obb.halfZ or lo.Z > obb.halfZ then
							hit = false
						end
					else
						local inv = 1 / ld.Z
						local t1 = (-obb.halfZ - lo.Z) * inv
						local t2 = (obb.halfZ - lo.Z) * inv
						if t1 > t2 then
							t1, t2 = t2, t1
						end
						if t1 > tMin then
							tMin = t1
						end
						if t2 < tMax then
							tMax = t2
						end
						if tMin > tMax then
							hit = false
						end
					end
				end

				if hit and tMax > 0 then
					if tMin == 0 then
						-- Origin slightly overlaps OBB: only block if moving deeper inside, allow walking out!
						local nx = lo.X + ld.X * 0.25
						local nz = lo.Z + ld.Z * 0.25
						if (nx * nx + nz * nz) < (lo.X * lo.X + lo.Z * lo.Z) then
							best = 0
						end
					elseif tMin < best then
						best = tMin
					end
				end
			end
		end
		return best
	end

	local function measureDirClearance(chestOrigin: Vector3, shinOrigin: Vector3, dir: Vector3, maxRange: number): number
		local chestHit = workspace:Raycast(chestOrigin, dir * maxRange, dodgeRayParams)
		local shinRange = math.min(maxRange, 10)
		local shinHit = workspace:Raycast(shinOrigin, dir * shinRange, dodgeRayParams)
		local clearChest = if chestHit then math.max(0, chestHit.Distance - 1.6) else maxRange
		local clearShin = if shinHit then math.max(0, shinHit.Distance - 1.3) else maxRange
		local boundDist = raycastHiddenBounds(chestOrigin, dir, maxRange)
		local clearBound = if boundDist < maxRange then math.max(0, boundDist - 1.6) else maxRange
		return math.min(clearChest, clearShin, clearBound)
	end

	maid:BindRenderStep("NewsoyesAutoDodge", Enum.RenderPriority.Input.Value + 5, function(dt: number)
		local wantDodge = state.autoDodge or state.autoFarmMaster
		local wantSmartKite = isMissions and (
			state.smartKiteEnabled == true
			or state.autoDodgeZombies == true
			or (state.autoFarmMaster == true and state.smartKiteAutoInMaster ~= false)
		)
		local wantWalk = isMissions and (state.autoMissionWalk or state.autoFarmMaster)

		if (not wantDodge and not wantSmartKite and not wantWalk and not isHoldingPromptNow) or state.flyEnabled then
			isDodgingNow = false
			V36.isKitingNow = false
			activeDodgeDir = nil
			activeDodgeReason = ""
			kiteSmoothedDir = nil
			kiteStuckRefPos = nil
			kiteStuckTicks = 0
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end
		if CameraController and (CameraController.lobby or CameraController.free) then
			isDodgingNow = false
			V36.isKitingNow = false
			activeDodgeDir = nil
			activeDodgeReason = ""
			kiteSmoothedDir = nil
			kiteStuckRefPos = nil
			kiteStuckTicks = 0
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end
		if lp:GetAttribute("Downed") == true or lp:GetAttribute("Floored") == true then
			isDodgingNow = false
			V36.isKitingNow = false
			activeDodgeDir = nil
			activeDodgeReason = ""
			kiteSmoothedDir = nil
			kiteStuckRefPos = nil
			kiteStuckTicks = 0
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end

		local ch = lp.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			isDodgingNow = false
			V36.isKitingNow = false
			activeDodgeDir = nil
			activeDodgeReason = ""
			kiteSmoothedDir = nil
			kiteStuckRefPos = nil
			kiteStuckTicks = 0
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end

		local now = os.clock()
		refreshMapBoundsAndAnchor(now)
		local footPos = hrp.Position - Vector3.new(0, 2.5, 0)
		local chestPos = hrp.Position + Vector3.new(0, 0.5, 0)
		local shinPos = footPos + Vector3.new(0, 1.35, 0)
		local margin = math.clamp(tonumber(state.autoDodgeMargin) or 5, 2, 12)
		local hysteresis = if isDodgingNow then 1.8 else 0

		-- 1) Check for boss SAFE zones first (Telegraph.field arena-wide blasts — highest priority!)
		if wantDodge then
			local safeZones = findActiveSafeZones()
			if #safeZones > 0 then
				local nearestSafe: { pos: Vector3, radius: number }? = nil
				local nearestDist = math.huge
				for _, sz in ipairs(safeZones) do
					local d = Vector3.new(footPos.X - sz.pos.X, 0, footPos.Z - sz.pos.Z).Magnitude
					if d < nearestDist then
						nearestDist = d
						nearestSafe = sz
					end
				end
				if nearestSafe and nearestDist > math.max(1.5, nearestSafe.radius - 2.0) then
					dodgeFilterVer = syncRayFilter(dodgeRayParams, workspace.CurrentCamera, now, dodgeFilterVer)
					local toSafe = Vector3.new(nearestSafe.pos.X - footPos.X, 0, nearestSafe.pos.Z - footPos.Z)
					local wantDir = if toSafe.Magnitude > 0.05 then toSafe.Unit else Vector3.new(1, 0, 0)
					local bestDir = wantDir
					local bestCost = math.huge
					for _, dir in ipairs(DODGE_DIRS) do
						local clearance = measureDirClearance(chestPos, shinPos, dir, 14)
						local cost = (1 - dir:Dot(wantDir)) * 80
						if clearance < 2.2 then
							cost += 5000
						elseif clearance < 6 then
							cost += (6 - clearance) * 35
						end
						local stepPt = footPos + dir * math.min(5.0, clearance)
						local fHit = workspace:Raycast(stepPt + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), dodgeRayParams)
						if not fHit or (fHit.Position.Y < footPos.Y - 6.5) then
							cost += 3500
						end
						if activeDodgeDir then
							cost -= dir:Dot(activeDodgeDir) * 14
						end
						if cost < bestCost then
							bestCost = cost
							bestDir = dir
						end
					end
					isDodgingNow = true
					V36.isKitingNow = false
					activeDodgeDir = bestDir
					activeDodgeReason = "SAFE ZONE"
					kiteSmoothedDir = bestDir
					isWalkingToGoalNow = false
					activeWalkDir = nil
					hum:Move(bestDir, false)
					return
				end
			end
		end

		-- 2) Collect active AoE / Acid / Telegraph threats from Client.Danger + workspace.ZY_Acid
		type HazardItem = {
			pos: Vector3,
			radius: number,
			weight: number,
			curDist: number,
			kind: string,
		}
		local hazards: { HazardItem } = {}
		local inAoeThreat = false
		local primaryKind = ""
		local highestUrgency = -1

		if liveDangerList then
			for i = #liveDangerList, 1, -1 do
				local d = liveDangerList[i]
				if type(d) == "table" then
					local endsAt = d.ends
					if type(endsAt) == "number" and endsAt <= now then
						if liveDangerList == fallbackDangerList then
							table.remove(fallbackDangerList, i)
						end
					elseif typeof(d.position) == "Vector3" then
						local rad = if type(d.radius) == "number" and d.radius > 0 then d.radius else 6
						local dy = math.abs(d.position.Y - footPos.Y)
						if dy <= math.max(12, rad + 6) then
							local flatDist = Vector3.new(footPos.X - d.position.X, 0, footPos.Z - d.position.Z).Magnitude
							if flatDist <= rad + margin + 22 then
								local kindStr = tostring(d.kind or "Danger")
								local weight = DANGER_URGENCY[kindStr] or 3.8
								if type(d.due) == "number" then
									local rem = d.due - now
									if rem > 0 and rem < 2.5 then
										weight += 3.0 / math.max(0.25, rem)
									end
								end
								table.insert(hazards, {
									pos = d.position,
									radius = rad,
									weight = weight,
									curDist = flatDist,
									kind = kindStr,
								})
								if wantDodge and flatDist < (rad + margin + hysteresis) then
									inAoeThreat = true
									local urg = weight + math.max(0, rad - flatDist)
									if urg > highestUrgency then
										highestUrgency = urg
										primaryKind = string.upper(kindStr)
									end
								end
							end
						end
					end
				end
			end
		end

		-- Also include persistent workspace.ZY_Acid pools if not already covered by Danger list
		local acidFolder = workspace:FindFirstChild("ZY_Acid")
		if acidFolder then
			for _, pool in ipairs(acidFolder:GetChildren()) do
				local pPos = getItemWorldPos(pool)
				if pPos and math.abs(pPos.Y - footPos.Y) <= 10 then
					local flatDist = Vector3.new(footPos.X - pPos.X, 0, footPos.Z - pPos.Z).Magnitude
					local poolRad = 6.5
					if pool:IsA("BasePart") then
						poolRad = math.max(pool.Size.X, pool.Size.Z) * 0.5 + 1.0
					end
					if flatDist <= poolRad + margin + 16 then
						table.insert(hazards, {
							pos = pPos,
							radius = poolRad,
							weight = 4.2,
							curDist = flatDist,
							kind = "Acid",
						})
						if wantDodge and flatDist < (poolRad + margin * 0.85 + hysteresis) then
							inAoeThreat = true
							if highestUrgency < 4.2 then
								highestUrgency = 4.2
								primaryKind = "ACID POOL"
							end
						end
					end
				end
			end
		end

		-- 3) Gather nearby zombies & compute Threat-Weighted Predictive Kiting Targets
		type KiteThreat = {
			pos: Vector3,
			predPos: Vector3,
			reqDist: number,
			weight: number,
			curDist: number,
			isBoss: boolean,
		}
		local kiteThreats: { KiteThreat } = {}
		local zCount = 0
		local inKiteThreat = false
		local hasBossThreat = false
		local centroidSum = Vector3.zero
		local centroidWeight = 0

		local curGoalForKite = currentMissionGoal
		local kiteUserYielding = (not inAoeThreat) and (state.smartKiteYieldWasd ~= false) and isUserHoldingWasd()
		local baseKiteDist = math.clamp(tonumber(state.smartKiteDistance) or tonumber(state.autoKiteDistance) or 16, 8, 32)
		local bossExtra = math.clamp(tonumber(state.smartKiteBossMargin) or 8, 2, 16)

		-- Context-aware kiting radius: keep Evac / Hold-F responsive while full 360° kite dominates waves/bosses!
		local effKiteDist = baseKiteDist
		if curGoalForKite then
			if curGoalForKite.kind == "EVAC" then
				effKiteDist = math.min(baseKiteDist, 8.5)
			elseif isHoldingPromptNow then
				effKiteDist = 6.5
			elseif curGoalForKite.kind == "HOLD_ZONE" and (state.smartKiteOrbitMode or KITE_ORBIT_SMART) == KITE_ORBIT_TIGHT then
				effKiteDist = math.min(baseKiteDist, 14)
			end
		elseif isHoldingPromptNow then
			effKiteDist = 6.5
		end

		if (inAoeThreat or (wantSmartKite and not kiteUserYielding)) and ZombieRenderer and type(ZombieRenderer.targets) == "function" then
			pcall(ZombieRenderer.targets, dodgeZombiesBuf)
			zCount = #dodgeZombiesBuf
		end

		local usePredictive = state.smartKitePredictive ~= false
		local scanRadius = effKiteDist + bossExtra + 14
		if zCount > 0 then
			for i = 1, zCount do
				local z = dodgeZombiesBuf[i]
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local dy = math.abs(z.position.Y - footPos.Y)
					if dy <= 11 then
						local flatDist = Vector3.new(footPos.X - z.position.X, 0, footPos.Z - z.position.Z).Magnitude
						if flatDist <= scanRadius then
							local prevRec = kitePrevZombiePos[z]
							local vel = Vector3.zero
							if prevRec then
								local dtZ = now - prevRec.t
								if dtZ >= 0.01 and dtZ <= 0.35 then
									local rawV = Vector3.new(z.position.X - prevRec.pos.X, 0, z.position.Z - prevRec.pos.Z) / dtZ
									local spd = rawV.Magnitude
									if spd > 0.5 and spd < 50 then
										vel = rawV
									end
								end
								prevRec.pos = z.position
								prevRec.t = now
							else
								kitePrevZombiePos[z] = { pos = z.position, t = now }
							end

							local cfg = z.cfg
							local isBoss = type(cfg) == "table" and cfg.Boss == true
							local isSpecial = type(cfg) == "table" and (
								cfg.Special == true
								or cfg.Elite == true
								or (type(cfg.Scale) == "number" and cfg.Scale >= 1.25)
								or (type(cfg.Speed) == "number" and cfg.Speed >= 18)
							)
							local reqR = if isBoss
								then (effKiteDist + bossExtra)
								elseif isSpecial then (effKiteDist + 3.5)
								else effKiteDist
							local wVal = if isBoss then 4.6 elseif isSpecial then 2.8 else 1.9
							local predPos = if usePredictive then (z.position + vel * 0.35) else z.position
							local predDist = Vector3.new(footPos.X - predPos.X, 0, footPos.Z - predPos.Z).Magnitude
							local closestD = math.min(flatDist, predDist)

							table.insert(kiteThreats, {
								pos = z.position,
								predPos = predPos,
								reqDist = reqR,
								weight = wVal,
								curDist = closestD,
								isBoss = isBoss,
							})

							if wantSmartKite and not kiteUserYielding and closestD < (reqR + hysteresis) then
								inKiteThreat = true
								if isBoss then
									hasBossThreat = true
								end
								local cw = wVal / math.max(3.0, closestD)
								centroidSum += Vector3.new(predPos.X, 0, predPos.Z) * cw
								centroidWeight += cw
							end
						end
					end
				end
			end
		end

		-- PRIORITY 1 + 1.5 EXECUTION: 32-Direction 360° Smart Kiting v2 (Hidden Bounds + Anti-Corner + Arena Anchor + Unstick)
		if (wantDodge and inAoeThreat) or (wantSmartKite and inKiteThreat and not isBlinkCollectingNow) then
			dodgeFilterVer = syncRayFilter(dodgeRayParams, workspace.CurrentCamera, now, dodgeFilterVer)

			-- Step A: Full 360° 30-stud clearance scan (Real Walls + Low Obstacles + Hidden CanQuery=false Bounds + Cliffs!)
			local blockedSectors = 0
			local minClearance360 = 30
			for idx = 1, 32 do
				local dir = KITE_DIRS_32[idx]
				local clearance = measureDirClearance(chestPos, shinPos, dir, 30)
				kiteClearanceBuf[idx] = clearance
				if clearance < minClearance360 then
					minClearance360 = clearance
				end

				local stepNear = footPos + dir * math.min(5.0, clearance)
				local stepMid = footPos + dir * math.min(11.0, clearance)
				kiteStepNearBuf[idx] = stepNear
				kiteStepMidBuf[idx] = stepMid

				local fPen = 0
				local floor1 = workspace:Raycast(stepNear + Vector3.new(0, 3.2, 0), Vector3.new(0, -14, 0), dodgeRayParams)
				if not floor1 then
					fPen += 6200
				elseif floor1.Position.Y < (footPos.Y - 6.5) then
					fPen += 4600
				elseif floor1.Material == Enum.Material.Water then
					fPen += 1100
				else
					local floor2 = workspace:Raycast(stepMid + Vector3.new(0, 3.2, 0), Vector3.new(0, -16, 0), dodgeRayParams)
					if not floor2 then
						fPen += 2200
					elseif floor2.Position.Y < (footPos.Y - 7.5) then
						fPen += 1800
					end
				end
				kiteFloorPenaltyBuf[idx] = fPen
				if clearance < 9.0 or fPen >= 3500 then
					blockedSectors += 1
				end
			end

			-- Step A2: Wide ±45° Openness Ring (spots 90° map corners & dead-end alcoves from 25+ studs away!)
			local widestIdx = 1
			local widestOpen = -1
			for idx = 1, 32 do
				local openSum = 0
				for off = -4, 4 do
					local nIdx = ((idx - 1 + off) % 32) + 1
					local nClr = if kiteFloorPenaltyBuf[nIdx] >= 3500 then 0 else kiteClearanceBuf[nIdx]
					-- Weight center rays slightly higher than edges of the ±45° cone
					local w = if math.abs(off) <= 1 then 1.3 else 0.85
					openSum += nClr * w
				end
				local avgOpen = openSum / 9.0
				kiteAvgOpenBuf[idx] = avgOpen
				if avgOpen > widestOpen and kiteFloorPenaltyBuf[idx] < 3500 and kiteClearanceBuf[idx] >= 6.0 then
					widestOpen = avgOpen
					widestIdx = idx
				end
			end

			local cornerTrapRatio = blockedSectors / 32 -- >= 0.42 means against wall or inside corner!
			local nearWallOrCorner = (cornerTrapRatio >= 0.38) or (minClearance360 < 7.5)
			local isCornered = cornerTrapRatio >= 0.48

			-- Determine Arena Center Anchor (active objective or PlayerSpawns center)
			local anchorPos: Vector3? = if curGoalForKite then curGoalForKite.pos else cachedArenaCenter
			local toAnchorUnit: Vector3? = nil
			local anchorDist = 0
			if anchorPos then
				local flatA = Vector3.new(anchorPos.X - footPos.X, 0, anchorPos.Z - footPos.Z)
				anchorDist = flatA.Magnitude
				if anchorDist > 3.0 then
					toAnchorUnit = flatA / anchorDist
				end
			end

			-- Step A3: Real-Time Anti-Stuck Detector while Dodging/Kiting (catches corner/prop snags in 0.45s!)
			if not kiteStuckRefPos then
				kiteStuckRefPos = footPos
				kiteStuckRefAt = now
				kiteStuckTicks = 0
			elseif (now - kiteStuckRefAt) >= 0.45 then
				local movedFlat = Vector3.new(footPos.X - kiteStuckRefPos.X, 0, footPos.Z - kiteStuckRefPos.Z).Magnitude
				kiteStuckRefPos = footPos
				kiteStuckRefAt = now
				if movedFlat < 2.3 then
					kiteStuckTicks += 1
					-- Immediate Auto-Jump over curbs/crates/props when stuck!
					if (now - lastKiteJumpAt > 0.7) and hum.FloorMaterial ~= Enum.Material.Air then
						lastKiteJumpAt = now
						hum.Jump = true
					end
					-- Shove nearby zombies with Knife to blast open a corner exit!
					if wb.slash and (now - wb.lastMelee > 0.4) then
						for _, kt in ipairs(kiteThreats) do
							if kt.curDist <= 7.5 then
								wb.lastMelee = now
								pcall(wb.slash)
								break
							end
						end
					end
					-- Activate Corner Breakout mode (locks onto widest open lane toward center for 1.6s!)
					kiteBreakoutUntil = now + 1.6
					kiteBreakoutDir = KITE_DIRS_32[widestIdx]

					-- Hard Deadlock Failsafe: stuck >= 1.35s straight while pinned & threatened -> safe unstick step to open ground!
					if kiteStuckTicks >= 3 and state.smartKiteAntiStuckBlink ~= false and (now - lastUnstickBlinkAt >= 4.5) then
						local bestSpot: Vector3? = nil
						local bestSpotScore = -math.huge
						for idx = 1, 32 do
							local dir = KITE_DIRS_32[idx]
							local clr = kiteClearanceBuf[idx]
							if clr >= 14 and kiteFloorPenaltyBuf[idx] < 3000 then
								for _, tryDist in ipairs({ 24, 18, 13 }) do
									if clr >= tryDist + 1.5 then
										local cand = footPos + dir * tryDist
										local fl = workspace:Raycast(cand + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), dodgeRayParams)
										if fl and fl.Material ~= Enum.Material.Water and math.abs(fl.Position.Y - footPos.Y) <= 5.5 then
											local inHaz = false
											for _, h in ipairs(hazards) do
												if Vector3.new(cand.X - h.pos.X, 0, cand.Z - h.pos.Z).Magnitude < (h.radius + margin) then
													inHaz = true
													break
												end
											end
											if not inHaz then
												local minZ = 999
												for _, kt in ipairs(kiteThreats) do
													local zd = Vector3.new(cand.X - kt.pos.X, 0, cand.Z - kt.pos.Z).Magnitude
													if zd < minZ then
														minZ = zd
													end
												end
												local sc = math.min(minZ, 30) * 8 + kiteAvgOpenBuf[idx] * 4
												if toAnchorUnit then
													sc += dir:Dot(toAnchorUnit) * 45
												end
												if sc > bestSpotScore then
													bestSpotScore = sc
													bestSpot = Vector3.new(cand.X, fl.Position.Y + 3.1, cand.Z)
												end
											end
										end
									end
								end
							end
						end
						if bestSpot and hrp.Parent then
							lastUnstickBlinkAt = now
							kiteStuckTicks = 0
							kiteBreakoutUntil = now + 1.2
							local lookFlat = hrp.CFrame.LookVector
							pcall(function()
								hrp.AssemblyLinearVelocity = Vector3.zero
								hrp.CFrame = CFrame.lookAt(bestSpot, bestSpot + Vector3.new(lookFlat.X, 0, lookFlat.Z))
							end)
							isDodgingNow = true
							V36.isKitingNow = true
							activeDodgeReason = "UNSTICK ESCAPE!"
							return
						end
					end
				else
					kiteStuckTicks = 0
				end
			end

			local inBreakout = now < kiteBreakoutUntil

			-- Step B: Compute Inward-Biased Orbital Direction (NEVER curves into map perimeter or corners!)
			local orbitTargetDir: Vector3? = nil
			local kiteStyle = state.smartKiteOrbitMode or KITE_ORBIT_SMART
			local useAntiCorner = state.smartKiteAntiCorner ~= false
			if inBreakout and kiteBreakoutDir then
				-- Breakout: strongly commit to the widest open direction + arena center!
				local bVec = kiteBreakoutDir
				if toAnchorUnit then
					local comb = bVec * 0.65 + toAnchorUnit * 0.35
					if comb.Magnitude > 0.05 then
						bVec = comb.Unit
					end
				end
				orbitTargetDir = bVec
			elseif centroidWeight > 0 then
				local centroid = centroidSum / centroidWeight
				local away = Vector3.new(footPos.X - centroid.X, 0, footPos.Z - centroid.Z)
				local awayUnit = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
				if kiteStyle == KITE_ORBIT_RETREAT then
					orbitTargetDir = awayUnit
				else
					local tanCW = Vector3.new(-awayUnit.Z, 0, awayUnit.X)
					local tanCCW = -tanCW

					-- Pick orbit direction (CW vs CCW) that has MORE 30-stud open space AND curves toward Arena Center!
					if useAntiCorner and (now - kiteLastOrbitFlip >= 1.5) then
						local cwScore = 0
						local ccwScore = 0
						local cwCnt = 0
						local ccwCnt = 0
						for idx = 1, 32 do
							local dVec = KITE_DIRS_32[idx]
							local openVal = if kiteFloorPenaltyBuf[idx] >= 3500 then 0 else kiteAvgOpenBuf[idx]
							if dVec:Dot(tanCW) > 0.65 then
								cwScore += openVal
								cwCnt += 1
							elseif dVec:Dot(tanCCW) > 0.65 then
								ccwScore += openVal
								ccwCnt += 1
							end
						end
						local avgCW = if cwCnt > 0 then (cwScore / cwCnt) else 15
						local avgCCW = if ccwCnt > 0 then (ccwScore / ccwCnt) else 15
						if toAnchorUnit then
							avgCW += tanCW:Dot(toAnchorUnit) * 6.5
							avgCCW += tanCCW:Dot(toAnchorUnit) * 6.5
						end
						local curScore = if kiteOrbitSign >= 0 then avgCW else avgCCW
						local altScore = if kiteOrbitSign >= 0 then avgCCW else avgCW
						if curScore < 13.5 and altScore > (curScore + 4.5) then
							kiteOrbitSign = -kiteOrbitSign
							kiteLastOrbitFlip = now
						end
					end

					local chosenTan = if kiteOrbitSign >= 0 then tanCW else tanCCW
					-- Near walls/corners: shift away from pure outward retreat and steer tangentially + inward!
					local awayW = if nearWallOrCorner then 0.25 else 0.55
					local tanW = if nearWallOrCorner then 0.90 else 0.85
					local blend = awayUnit * awayW + chosenTan * tanW
					if toAnchorUnit and (nearWallOrCorner or anchorDist > 42) then
						local centerPull = if isCornered then 0.85 elseif nearWallOrCorner then 0.50 else 0.30
						blend += toAnchorUnit * centerPull
					end
					orbitTargetDir = if blend.Magnitude > 0.05 then blend.Unit else chosenTan
				end
			end

			-- Step C: Evaluate all 32 directions with Anti-Corner + Dynamic Corner-Breakout Cost Function
			local bestDir = KITE_DIRS_32[widestIdx]
			local bestCost = math.huge
			-- When trapped in a corner or breaking out, relax zombie-proximity penalty on WIDE OPEN exit lanes
			-- so the character slices cleanly around the thinnest zombie flank instead of freezing in a corner!
			local enemyScaleOnOpen = if inBreakout then 0.32 elseif isCornered then 0.45 elseif nearWallOrCorner then 0.72 else 1.0

			for idx = 1, 32 do
				local dir = KITE_DIRS_32[idx]
				local clearance = kiteClearanceBuf[idx]
				local avgOpen = kiteAvgOpenBuf[idx]
				local stepNear = kiteStepNearBuf[idx]
				local stepMid = kiteStepMidBuf[idx]
				local cost = kiteFloorPenaltyBuf[idx]

				-- 1) Hard Wall & Hidden-Bounds Clearance Penalty (30-stud early warning!)
				if clearance < 3.0 then
					cost += 9500
				elseif clearance < 10.0 then
					cost += (10.0 - clearance) * 95
				elseif clearance < 20.0 then
					cost += (20.0 - clearance) * 18
				end

				-- 2) Wide ±45° Anti-Corner Open-Space Score (heavily penalizes corners & dead-end pockets!)
				if useAntiCorner then
					if avgOpen < 10.0 then
						cost += (10.0 - avgOpen) * 120 + 450
					elseif avgOpen < 20.0 then
						cost += (20.0 - avgOpen) * 32
					else
						cost -= (avgOpen - 20.0) * 8
					end
				end

				-- 3) AoE Danger / Acid / Bomb Avoidance (always full weight — NEVER step into lethal AoE!)
				for _, h in ipairs(hazards) do
					local d1 = Vector3.new(stepNear.X - h.pos.X, 0, stepNear.Z - h.pos.Z).Magnitude
					local d2 = Vector3.new(stepMid.X - h.pos.X, 0, stepMid.Z - h.pos.Z).Magnitude
					local needR = h.radius + margin
					if d1 < needR then
						cost += h.weight * ((needR - d1) * 26 + 45)
					end
					if d2 < needR then
						cost += h.weight * ((needR - d2) * 18 + 22)
					end
					cost -= h.weight * ((d2 - h.curDist) * 12)
				end

				-- 4) Threat-Weighted Enemy & Predictive Position Repulsion (dynamically relaxed on wide-open corner exits!)
				local eScale = if avgOpen >= 14.0 then enemyScaleOnOpen else 1.0
				for _, kt in ipairs(kiteThreats) do
					local d1 = Vector3.new(stepNear.X - kt.predPos.X, 0, stepNear.Z - kt.predPos.Z).Magnitude
					local d2 = Vector3.new(stepMid.X - kt.predPos.X, 0, stepMid.Z - kt.predPos.Z).Magnitude
					local dNow1 = Vector3.new(stepNear.X - kt.pos.X, 0, stepNear.Z - kt.pos.Z).Magnitude
					local minD1 = math.min(d1, dNow1)
					local wEff = kt.weight * eScale
					if minD1 < kt.reqDist then
						cost += wEff * ((kt.reqDist - minD1) * 15 + 20)
					end
					if d2 < kt.reqDist then
						cost += wEff * ((kt.reqDist - d2) * 10 + 10)
					end
					cost -= wEff * ((d2 - kt.curDist) * 7.5)
				end

				-- 5) Orbital / Breakout Tangent Guidance
				if orbitTargetDir and not inAoeThreat then
					cost += (1 - dir:Dot(orbitTargetDir)) * (if inBreakout then 68 else 42)
				end

				-- 6) Arena-Center Anchor & Objective Tether (keeps you looping inside open arena instead of drifting to corners!)
				if not inAoeThreat then
					if curGoalForKite and curGoalForKite.kind == "EVAC" then
						local toObj = Vector3.new(curGoalForKite.pos.X - footPos.X, 0, curGoalForKite.pos.Z - footPos.Z)
						if toObj.Magnitude > 4 then
							cost += (1 - dir:Dot(toObj.Unit)) * 60
						end
					elseif curGoalForKite and curGoalForKite.kind == "HOLD_ZONE" then
						local toObj = Vector3.new(curGoalForKite.pos.X - footPos.X, 0, curGoalForKite.pos.Z - footPos.Z)
						local objD = toObj.Magnitude
						local tetherR = if kiteStyle == KITE_ORBIT_TIGHT then 18 else 28
						if objD > tetherR then
							cost += (1 - dir:Dot(toObj.Unit)) * math.min(110, (objD - tetherR) * 6.0)
						end
					elseif toAnchorUnit and (isCornered or nearWallOrCorner or anchorDist > 42) then
						local pullStrength = if inBreakout or isCornered then 85 elseif nearWallOrCorner then 48 else math.min(55, (anchorDist - 42) * 1.6)
						cost += (1 - dir:Dot(toAnchorUnit)) * pullStrength
					end
				end

				-- 7) Smooth Directional Continuity (weaker when breaking out of a corner so it pivots cleanly!)
				local refDir = kiteSmoothedDir or activeDodgeDir
				if refDir and not inBreakout then
					cost -= dir:Dot(refDir) * (if isCornered then 10 else 24)
				end

				if cost < bestCost then
					bestCost = cost
					bestDir = dir
				end
			end

			-- Smoothly blend direction vector (snappier when escaping a corner or AoE!)
			local moveDir = bestDir
			if kiteSmoothedDir and not inAoeThreat and not inBreakout then
				local blendAlpha = math.clamp((dt or 0.016) * (if nearWallOrCorner then 20 else 14), 0.25, 0.80)
				local lerped = kiteSmoothedDir:Lerp(bestDir, blendAlpha)
				if lerped.Magnitude > 0.05 then
					moveDir = lerped.Unit
				end
			end
			kiteSmoothedDir = moveDir

			-- Auto-jump over low shin-level obstacles while kiting too!
			if (now - lastKiteJumpAt > 0.85) and hum.FloorMaterial ~= Enum.Material.Air then
				local shinBlock = workspace:Raycast(footPos + Vector3.new(0, 1.0, 0), moveDir * 3.6, dodgeRayParams)
				if shinBlock then
					local headClear = workspace:Raycast(footPos + Vector3.new(0, 4.3, 0), moveDir * 4.5, dodgeRayParams)
					if not headClear then
						lastKiteJumpAt = now
						hum.Jump = true
					end
				end
			end

			isDodgingNow = true
			V36.isKitingNow = not inAoeThreat
			activeDodgeDir = moveDir
			if inAoeThreat then
				activeDodgeReason = if primaryKind ~= "" then primaryKind else "HAZARD"
			elseif inBreakout then
				activeDodgeReason = "CORNER BREAKOUT!"
			else
				activeDodgeReason = string.format(
					"KITE 360° (%s • %d)",
					if hasBossThreat then "BOSS" elseif isCornered then "ESCAPE" elseif kiteOrbitSign >= 0 then "CW" else "CCW",
					#kiteThreats
				)
			end
			isWalkingToGoalNow = false
			activeWalkDir = nil
			hum:Move(moveDir, false)
			return
		end

		isDodgingNow = false
		V36.isKitingNow = false
		activeDodgeDir = nil
		activeDodgeReason = ""
		kiteSmoothedDir = nil
		kiteStuckRefPos = nil
		kiteStuckTicks = 0

		-- PRIORITY 2 EXECUTION: Stand still while completing a Hold-F ProximityPrompt or Blink-Collecting
		if isBlinkCollectingNow then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			activeNavStatus = "BLINK COLLECT: " .. (if activeBlinkLabel ~= "" then activeBlinkLabel else "BOX")
			return
		end
		if isHoldingPromptNow then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			activeNavStatus = "HOLDING [F]: " .. (if holdingPromptLabel ~= "" then holdingPromptLabel else "OBJECTIVE")
			if not isUserHoldingWasd() then
				hum:Move(Vector3.zero, false)
			end
			return
		end

		-- PRIORITY 3 EXECUTION: Auto-Walk to Mission Objective (Hybrid Route + Pathfinding + 16-Dir Hazard-Safe)
		local goal = currentMissionGoal
		if not wantWalk or not goal then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			atObjectiveSig = ""
			activeNavStatus = if lp:GetAttribute("Extracted") == true then "EXTRACTED!" elseif wantWalk then "READY / AT ZONE" else "OFF"
			return
		end

		if state.autoWalkYieldWasd ~= false and isUserHoldingWasd() then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			activeNavStatus = "MANUAL WASD"
			return
		end

		local flatToGoal = Vector3.new(goal.pos.X - footPos.X, 0, goal.pos.Z - footPos.Z)
		local goalFlatDist = flatToGoal.Magnitude
		local goalVertDist = math.abs(goal.pos.Y - footPos.Y)

		local wantDir: Vector3? = nil
		local shouldJump = false

		if goal.kind == "FUSE_BACKOFF" and goal.backoffDist then
			atObjectiveSig = ""
			if goalFlatDist < goal.backoffDist then
				wantDir = if goalFlatDist > 0.1 then (-flatToGoal.Unit) else Vector3.new(1, 0, 0)
				activeNavStatus = string.format("BACKOFF C4 [%dm]", math.floor(goalFlatDist))
			else
				isWalkingToGoalNow = false
				activeWalkDir = nil
				activeNavStatus = "DEFENDING CHARGE"
				return
			end
		elseif goalFlatDist <= goal.stopDist and goalVertDist <= 7.0 then
			-- Smart Arrival Nudge: if game hasn't advanced an arrival/zone objective after 0.85s,
			-- gently step across the exact objective center so server trigger zones always fire!
			local needsTriggerNudge = (goal.kind == "OBJECTIVE" or goal.kind == "EVAC" or goal.kind == "HOLD_ZONE")
			if needsTriggerNudge then
				local sig = string.format("%s|%.0f,%.0f,%.0f", goal.kind, goal.pos.X, goal.pos.Y, goal.pos.Z)
				if atObjectiveSig ~= sig then
					atObjectiveSig = sig
					atObjectiveSince = now
				end
				if (now - atObjectiveSince) >= 0.85 then
					local stepAng = math.floor((now - atObjectiveSince) / 0.65) * 1.5707963
					local nudgePos = if goalFlatDist > 1.2
						then goal.pos
						else (goal.pos + Vector3.new(math.cos(stepAng) * 2.4, 0, math.sin(stepAng) * 2.4))
					local toNudge = Vector3.new(nudgePos.X - footPos.X, 0, nudgePos.Z - footPos.Z)
					if toNudge.Magnitude > 0.15 then
						wantDir = toNudge.Unit
						activeNavStatus = "NUDGE TRIGGER: " .. goal.label
					else
						isWalkingToGoalNow = false
						activeWalkDir = nil
						activeNavStatus = "AT OBJECTIVE: " .. goal.label
						return
					end
				else
					isWalkingToGoalNow = false
					activeWalkDir = nil
					activeNavStatus = "AT OBJECTIVE: " .. goal.label
					hum:Move(Vector3.zero, false)
					return
				end
			else
				atObjectiveSig = ""
				isWalkingToGoalNow = false
				activeWalkDir = nil
				activeNavStatus = "AT OBJECTIVE: " .. goal.label
				hum:Move(Vector3.zero, false)
				return
			end
		else
			atObjectiveSig = ""
			-- Choose active steer target: Pathfinding waypoint -> Route lookahead -> Direct goal
			local steerTarget = activeRouteWaypoint or goal.pos
			if #activePathWaypoints >= activePathIdx then
				while activePathIdx <= #activePathWaypoints do
					local wp = activePathWaypoints[activePathIdx]
					local wpFlat = Vector3.new(wp.Position.X - footPos.X, 0, wp.Position.Z - footPos.Z).Magnitude
					if wpFlat < 4.5 and activePathIdx < #activePathWaypoints then
						activePathIdx += 1
					else
						steerTarget = wp.Position
						if wp.Action == Enum.PathWaypointAction.Jump then
							shouldJump = true
						end
						break
					end
				end
			end

			local toSteer = Vector3.new(steerTarget.X - footPos.X, 0, steerTarget.Z - footPos.Z)
			if toSteer.Magnitude > 0.1 then
				wantDir = toSteer.Unit
			end
			activeNavStatus = string.format("%s [%dm]", goal.label, math.floor(goalFlatDist))
		end

		if not wantDir then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end

		dodgeFilterVer = syncRayFilter(dodgeRayParams, workspace.CurrentCamera, now, dodgeFilterVer)
		local bestWalkDir = wantDir
		local bestWalkCost = math.huge

		for _, dir in ipairs(DODGE_DIRS) do
			local clearance = measureDirClearance(chestPos, shinPos, dir, 12)
			local cost = (1 - dir:Dot(wantDir)) * 95

			if clearance < 2.2 then
				cost += 5500
			elseif clearance < 6.5 then
				cost += (6.5 - clearance) * 45
			end

			local stepPt = footPos + dir * math.min(5.0, clearance)
			local wfHit = workspace:Raycast(stepPt + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), dodgeRayParams)
			if not wfHit or (wfHit.Position.Y < footPos.Y - 6.5) then
				cost += 4000
			end

			-- Walk AROUND active acid pools / blasts instead of stepping into them
			for _, h in ipairs(hazards) do
				if h.kind ~= "Zombie" then
					local dh = Vector3.new(stepPt.X - h.pos.X, 0, stepPt.Z - h.pos.Z).Magnitude
					local avoidR = h.radius + margin * 0.75
					if dh < avoidR then
						cost += h.weight * ((avoidR - dh) * 16 + 35)
					end
				end
			end

			if activeWalkDir then
				cost -= dir:Dot(activeWalkDir) * 14
			end

			if cost < bestWalkCost then
				bestWalkCost = cost
				bestWalkDir = dir
			end
		end

		-- Auto-Jump over low obstacles / stairs / curbs when blocked at shin height or path asks for jump
		if not shouldJump and (now - lastAutoJumpTime > 0.9) then
			local shinHit = workspace:Raycast(footPos + Vector3.new(0, 1.0, 0), bestWalkDir * 3.8, dodgeRayParams)
			if shinHit then
				local headHit = workspace:Raycast(footPos + Vector3.new(0, 4.2, 0), bestWalkDir * 4.5, dodgeRayParams)
				if not headHit then
					shouldJump = true
				end
			end
		end

		if shouldJump and (now - lastAutoJumpTime > 0.65) and hum.FloorMaterial ~= Enum.Material.Air then
			lastAutoJumpTime = now
			hum.Jump = true
		end

		isWalkingToGoalNow = true
		activeWalkDir = bestWalkDir
		hum:Move(bestWalkDir, false)
	end)
	end)()

	-- ============================================================
	--  ENGINE B: Zero-Lag Combat (Closest 360° Aimbot + Auto-Fire + Instant Auto-Reload)
	--  Runs at Camera priority (200) — right BEFORE ZY_Frame (201)
	-- ============================================================
	local aimbotAutoFiring = false

	maid:BindRenderStep("NewsoyesZDayCombat", Enum.RenderPriority.Camera.Value, function(dt: number)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end

		local now = os.clock()
		local canCombat = CameraController ~= nil
			and not CameraController.lobby
			and not CameraController.free
			and not CameraController.picking
			and WeaponController ~= nil
			and not WeaponController.blocked
			and not (lp:GetAttribute("Downed") == true)
			and not (lp:GetAttribute("Floored") == true)

		local effAimbot = state.aimbotEnabled or state.autoFarmMaster
		local effAutoFire = state.autoFire or state.autoFarmMaster
		local effAutoReload = state.autoReload or state.autoFarmMaster

		if canCombat and effAutoReload then
			checkAndTriggerAutoReload(now)
		end
		if canCombat and (state.autoSwitchWeapon or state.autoFarmMaster) then
			checkAndAutoSwitchWeapon(now)
		end
		if canCombat and state.smartQuestLoadout then
			V36.checkAndSwitchQuestPistolInMission(now)
		end

		local zombiesCount = 0
		local needTargets = effAimbot or effAutoFire or state.autoMelee or state.autoFarmMaster
		if needTargets and canCombat and ZombieRenderer and type(ZombieRenderer.targets) == "function" then
			pcall(ZombieRenderer.targets, combatTargetsBuf)
			zombiesCount = #combatTargetsBuf
		else
			table.clear(combatTargetsBuf)
		end

		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local myPos = if myHrp then myHrp.Position else cam.CFrame.Position
		local aimOrigin = (CameraController and CameraController.aimCFrame and CameraController.aimCFrame.Position) or cam.CFrame.Position

		if canCombat and zombiesCount > 0 and (state.autoMelee or state.autoFarmMaster) then
			checkAndTriggerAutoMelee(now, myPos, combatTargetsBuf, zombiesCount)
		end

		local bestTarget: any = nil
		local bestTargetPos: Vector3? = nil
		local bestTargetInFov = false

		local maxRange = math.clamp(tonumber(state.aimbotMaxRange) or 250, 40, 600)
		local aimKeyActive = effAimbot and (state.autoFarmMaster or isAimbotKeyActive())
		local effPriority = if state.autoFarmMaster then "Closest" else state.aimbotPriority
		local use360Closest = (effPriority == "Closest") and (state.autoFarmMaster or state.aimbotClosest360 ~= false) and aimKeyActive

		if (effAimbot or effAutoFire) and canCombat and zombiesCount > 0 then
			table.clear(combatCandidatesBuf)
			for i = 1, zombiesCount do
				local z = combatTargetsBuf[i]
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local playerDist = (z.position - myPos).Magnitude
					if playerDist <= maxRange then
						local aimPos = getAimWorldPos(z)
						local scr, onScreen = cam:WorldToViewportPoint(aimPos)
						local screenDist = if onScreen and scr.Z > 0
							then (Vector2.new(scr.X, scr.Y) - center).Magnitude
							else math.huge
						local inFov = onScreen and scr.Z > 0 and screenDist <= state.aimbotFov

						if use360Closest or inFov then
							local score: number
							if effPriority == "Closest" then
								score = playerDist
							elseif effPriority == "Boss First" then
								local isBoss = z.cfg and z.cfg.Boss == true
								score = (if isBoss then 0 else 10000) + playerDist
							else
								score = screenDist
							end
							table.insert(combatCandidatesBuf, {
								z = z,
								aimPos = aimPos,
								score = score,
								inFov = inFov,
							})
						end
					end
				end
			end

			local candCount = #combatCandidatesBuf
			if candCount > 1 then
				table.sort(combatCandidatesBuf, function(a, b)
					return a.score < b.score
				end)
			end
			if candCount > 0 then
				if state.aimbotWallCheck then
					wallFilterVer = syncRayFilter(wallRayParams, cam, now, wallFilterVer)
				end
				local maxChecks = math.min(candCount, 24)
				for ci = 1, maxChecks do
					local cand = combatCandidatesBuf[ci]
					if isVisibleFromCamera(aimOrigin, cand.aimPos) then
						bestTarget = cand.z
						bestTargetPos = cand.aimPos
						bestTargetInFov = cand.inFov
						break
					end
				end
			end
		end

		local lockedThisFrame = false
		local aimedEnoughToFire = false

		if aimKeyActive and bestTarget and bestTargetPos and canCombat and CameraController then
			lockedThisFrame = true
			local targetName = (bestTarget.cfg and bestTarget.cfg.Name) or "Zombie"
			local lockDist = math.floor((bestTarget.position - myPos).Magnitude)
			overlay.SetAimbotLock(true, string.format("%s [%dm]", targetName, lockDist))

			local toFromEye = bestTargetPos - aimOrigin
			local toFromCam = bestTargetPos - cam.CFrame.Position
			local useCamParallax = (CameraController.third or 0) > 0.05
				and toFromCam.Magnitude > 4.0
				and toFromEye.Magnitude > 0.1
				and toFromEye.Unit:Dot(cam.CFrame.LookVector) > 0.35

			local rawVec = if useCamParallax then toFromCam else toFromEye
			local dir = if rawVec.Magnitude > 0.05 then rawVec.Unit else cam.CFrame.LookVector
			local targetYaw = math.atan2(-dir.X, -dir.Z)
			local targetPitch = math.asin(math.clamp(dir.Y, -0.985, 0.985))

			if state.aimbotMode == "Instant Lock" then
				pcall(CameraController.face, dir, targetPitch)
				aimedEnoughToFire = true
			else
				local ok, curYaw, curPitch = pcall(CameraController.angles)
				if ok and type(curYaw) == "number" and type(curPitch) == "number" then
					local alpha = math.clamp(dt * (state.aimbotSmooth * 2.4), 0.05, 1)
					local newYaw = lerpAngle(curYaw, targetYaw, alpha)
					local newPitch = curPitch + (targetPitch - curPitch) * alpha
					local newDir = Vector3.new(
						-math.sin(newYaw) * math.cos(newPitch),
						math.sin(newPitch),
						-math.cos(newYaw) * math.cos(newPitch)
					)
					pcall(CameraController.face, newDir, newPitch)
					aimedEnoughToFire = newDir:Dot(dir) >= 0.965
				else
					pcall(CameraController.face, dir, targetPitch)
					aimedEnoughToFire = true
				end
			end
		end

		if not lockedThisFrame then
			overlay.SetAimbotLock(false)
		end

		if effAutoFire and WeaponController then
			local shouldFire = canCombat and bestTarget ~= nil and (
				(lockedThisFrame and aimedEnoughToFire)
				or (not lockedThisFrame and bestTargetInFov)
			)
			if shouldFire then
				WeaponController.autoFire = true
				aimbotAutoFiring = true
			elseif aimbotAutoFiring then
				WeaponController.autoFire = false
				aimbotAutoFiring = false
			end
		elseif aimbotAutoFiring and WeaponController then
			WeaponController.autoFire = false
			aimbotAutoFiring = false
		end
	end)

	-- ============================================================
	--  ENGINE C: ESP & Visual Overlays (RenderStepped — after ZY_Frame)
	-- ============================================================
	maid:Connect(RunService.RenderStepped, function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end

		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local myPos = if myHrp then myHrp.Position else cam.CFrame.Position
		local now = os.clock()

		if fovCircle then
			local effAimVis = state.aimbotEnabled or state.autoFarmMaster
			local effPrioVis = if state.autoFarmMaster then "Closest" else state.aimbotPriority
			local hideFor360 = effAimVis and effPrioVis == "Closest" and (state.autoFarmMaster or state.aimbotClosest360 ~= false)
			fovCircle.Position = center
			fovCircle.Radius = state.aimbotFov
			fovCircle.Visible = state.aimbotShowFov and (effAimVis or state.autoFire) and not hideFor360
		end

		-- Dodge / Smart Kiting 360° HUD & Auto-Mission Navigation visual indicator
		local showDodgeHud = (state.autoDodge or state.smartKiteEnabled or state.autoDodgeZombies or state.autoFarmMaster) and state.autoDodgeVisual and isDodgingNow and activeDodgeDir and myHrp
		if showDodgeHud and myHrp and activeDodgeDir then
			local from3d = myHrp.Position - Vector3.new(0, 2.2, 0)
			local to3d = from3d + activeDodgeDir * 9
			local p1, on1 = cam:WorldToViewportPoint(from3d)
			local p2, on2 = cam:WorldToViewportPoint(to3d)
			if dodgeLine then
				if on1 and on2 and p1.Z > 0 and p2.Z > 0 then
					dodgeLine.From = Vector2.new(p1.X, p1.Y)
					dodgeLine.To = Vector2.new(p2.X, p2.Y)
					dodgeLine.Color = if activeDodgeReason == "SAFE ZONE"
						then Color3.fromRGB(52, 211, 153)
						elseif V36.isKitingNow then Color3.fromRGB(56, 189, 248)
						else Color3.fromRGB(255, 165, 50)
					dodgeLine.Visible = true
				else
					dodgeLine.Visible = false
				end
			end
			if dodgeAlertText then
				dodgeAlertText.Text = if V36.isKitingNow
					then ("🌀 SMART " .. (if activeDodgeReason ~= "" then activeDodgeReason else "KITE 360°"))
					else ("⚡ AUTO-DODGE: " .. (if activeDodgeReason ~= "" then activeDodgeReason else "EVADING"))
				dodgeAlertText.Color = if activeDodgeReason == "SAFE ZONE"
					then Color3.fromRGB(52, 211, 153)
					elseif V36.isKitingNow then Color3.fromRGB(56, 189, 248)
					else Color3.fromRGB(255, 206, 68)
				dodgeAlertText.Position = Vector2.new(center.X, vp.Y * 0.72)
				dodgeAlertText.Visible = true
			end
		else
			if dodgeLine then dodgeLine.Visible = false end
			if dodgeAlertText then dodgeAlertText.Visible = false end
		end

		local showNavHud = isMissions and state.autoWalkVisual and (state.autoMissionWalk or state.autoFarmMaster or isHoldingPromptNow) and not showDodgeHud and myHrp
		if showNavHud and myHrp and (isHoldingPromptNow or (isWalkingToGoalNow and activeWalkDir)) then
			if navLine then
				local targetWp3d = activeRouteWaypoint or (currentMissionGoal and currentMissionGoal.pos)
				if isWalkingToGoalNow and activeWalkDir and targetWp3d then
					local from3d = myHrp.Position - Vector3.new(0, 2.0, 0)
					local to3d = from3d + activeWalkDir * 9
					local p1, on1 = cam:WorldToViewportPoint(from3d)
					local p2, on2 = cam:WorldToViewportPoint(to3d)
					if on1 and on2 and p1.Z > 0 and p2.Z > 0 then
						navLine.From = Vector2.new(p1.X, p1.Y)
						navLine.To = Vector2.new(p2.X, p2.Y)
						navLine.Visible = true
					else
						navLine.Visible = false
					end
				else
					navLine.Visible = false
				end
			end
			if navAlertText then
				navAlertText.Text = if isHoldingPromptNow
					then ("⚡ " .. activeNavStatus)
					else ("🧭 AUTO-MISSION: " .. activeNavStatus)
				navAlertText.Color = if isHoldingPromptNow then Color3.fromRGB(255, 206, 68) else Color3.fromRGB(52, 211, 153)
				navAlertText.Position = Vector2.new(center.X, vp.Y * 0.76)
				navAlertText.Visible = true
			end
		else
			if navLine then navLine.Visible = false end
			if navAlertText then navAlertText.Visible = false end
		end

		-- 1) Zombie ESP
		local zombiesCount = 0
		if state.zombieEsp and ZombieRenderer and type(ZombieRenderer.targets) == "function" then
			pcall(ZombieRenderer.targets, zombieTargetsBuf)
			zombiesCount = #zombieTargetsBuf
		else
			table.clear(zombieTargetsBuf)
		end

		local usedZ = 0
		if state.zombieEsp and zombiesCount > 0 then
			for i = 1, zombiesCount do
				if usedZ >= MAX_ESP_SLOTS then
					break
				end
				local z = zombieTargetsBuf[i]
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local dist = (z.position - myPos).Magnitude
					if dist <= state.espMaxDistance then
						local scale = (z.cfg and z.cfg.Scale) or 1
						local mid3d = z.position + Vector3.new(0, 2.2 * scale, 0)
						local scr, onScreen = cam:WorldToViewportPoint(mid3d)
						if onScreen and scr.Z > 0 then
							usedZ += 1
							local slot = zombiePool[usedZ]
							if not slot then
								slot = {
									box = maid:AddDrawing("Square", { Thickness = 1.5, Filled = false, Transparency = 1, Visible = false }),
									text = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Visible = false }),
									tracer = maid:AddDrawing("Line", { Thickness = 1.2, Transparency = 0.75, Visible = false }),
								}
								zombiePool[usedZ] = slot
							end

							local topP = cam:WorldToViewportPoint(z.position + Vector3.new(0, 4.2 * scale, 0))
							local botP = cam:WorldToViewportPoint(z.position)
							local h = math.clamp(math.abs(botP.Y - topP.Y), 14, 240)
							local w = h * 0.58
							local isBoss = z.cfg and z.cfg.Boss == true
							local col = if isBoss and state.bossHighlight
								then Color3.fromRGB(255, 206, 68)
								else Color3.fromRGB(255, 76, 76)

							if slot.box then
								slot.box.Color = col
								slot.box.Thickness = if isBoss then 2.4 else 1.5
								slot.box.Size = Vector2.new(w, h)
								slot.box.Position = Vector2.new(scr.X - w / 2, scr.Y - h / 2)
								slot.box.Visible = true
							end
							if slot.text then
								slot.text.Color = col
								local nameStr = (z.cfg and z.cfg.Name) or "Zombie"
								local prefix = if isBoss then "[BOSS] " else ""
								slot.text.Text = string.format("%s%s [%dm]", prefix, nameStr, math.floor(dist))
								slot.text.Position = Vector2.new(scr.X, scr.Y - h / 2 - 15)
								slot.text.Visible = true
							end
							if slot.tracer then
								if state.zombieTracers then
									slot.tracer.Color = col
									slot.tracer.From = Vector2.new(vp.X * 0.5, vp.Y)
									slot.tracer.To = Vector2.new(scr.X, scr.Y + h / 2)
									slot.tracer.Visible = true
								else
									slot.tracer.Visible = false
								end
							end
						end
					end
				end
			end
		end
		for i = usedZ + 1, #zombiePool do
			local slot = zombiePool[i]
			if slot.box then slot.box.Visible = false end
			if slot.text then slot.text.Visible = false end
			if slot.tracer then slot.tracer.Visible = false end
		end

		-- 2) Danger & Acid Zone ESP (Live Client.Danger + Workspace Fallback)
		local usedD = 0
		if state.dangerEsp then
			if liveDangerList and #liveDangerList > 0 then
				for _, entryD in ipairs(liveDangerList) do
					if usedD >= 24 then
						break
					end
					if type(entryD) == "table" and typeof(entryD.position) == "Vector3" and (not entryD.ends or entryD.ends > now) then
						local dist = (entryD.position - myPos).Magnitude
						if dist <= 180 then
							local scr, onScreen = cam:WorldToViewportPoint(entryD.position + Vector3.new(0, 1.8, 0))
							if onScreen and scr.Z > 0 then
								usedD += 1
								local dSlot = dangerPool[usedD]
								if not dSlot then
									dSlot = {
										text = maid:AddDrawing("Text", { Size = 14, Center = true, Outline = true, Visible = false }),
									}
									dangerPool[usedD] = dSlot
								end
								if dSlot.text then
									local kindStr = tostring(entryD.kind or "DANGER")
									local col = DANGER_COLORS[kindStr] or Color3.fromRGB(255, 64, 48)
									local timerStr = if type(entryD.due) == "number" and entryD.due > now
										then string.format(" %.1fs", entryD.due - now)
										else ""
									dSlot.text.Color = col
									dSlot.text.Text = string.format("[%s%s] [%dm]", string.upper(kindStr), timerStr, math.floor(dist))
									dSlot.text.Position = Vector2.new(scr.X, scr.Y)
									dSlot.text.Visible = true
								end
							end
						end
					end
				end
			else
				local hazardFolders = {
					{ folder = workspace:FindFirstChild("ZY_Telegraphs"), tag = "[! DANGER !]", col = Color3.fromRGB(255, 64, 48) },
					{ folder = workspace:FindFirstChild("ZY_Acid"), tag = "[ACID POOL]", col = Color3.fromRGB(110, 255, 110) },
				}
				for _, hf in ipairs(hazardFolders) do
					if hf.folder then
						for _, child in ipairs(hf.folder:GetChildren()) do
							if usedD >= 24 then
								break
							end
							local pos3d: Vector3? = nil
							if child:IsA("BasePart") then
								pos3d = child.Position
							elseif child:IsA("Model") then
								pos3d = child:GetPivot().Position
							end
							if pos3d then
								local d = (pos3d - myPos).Magnitude
								if d <= 180 then
									local scr, onScreen = cam:WorldToViewportPoint(pos3d + Vector3.new(0, 1.8, 0))
									if onScreen and scr.Z > 0 then
										usedD += 1
										local dSlot = dangerPool[usedD]
										if not dSlot then
											dSlot = {
												text = maid:AddDrawing("Text", { Size = 14, Center = true, Outline = true, Visible = false }),
											}
											dangerPool[usedD] = dSlot
										end
										if dSlot.text then
											dSlot.text.Color = hf.col
											dSlot.text.Text = string.format("%s [%dm]", hf.tag, math.floor(d))
											dSlot.text.Position = Vector2.new(scr.X, scr.Y)
											dSlot.text.Visible = true
										end
									end
								end
							end
						end
					end
				end
			end
		end
		for i = usedD + 1, #dangerPool do
			if dangerPool[i].text then
				dangerPool[i].text.Visible = false
			end
		end

		-- 3) Loot & Presents ESP
		local usedL = 0
		if state.lootEsp then
			local uid = tostring(lp.UserId)
			local containers = {
				{ folder = workspace:FindFirstChild("ZY_Loot"), tag = "[LOOT]", col = Color3.fromRGB(168, 85, 247) },
				{ folder = workspace:FindFirstChild("ZY_Presents"), tag = "[PRESENT]", col = Color3.fromRGB(52, 211, 153) },
			}
			for _, info in ipairs(containers) do
				if info.folder then
					for _, child in ipairs(info.folder:GetChildren()) do
						if usedL >= 25 then
							break
						end
						local takenStr = "," .. tostring(child:GetAttribute("Taken") or "") .. ","
						if not string.find(takenStr, "," .. uid .. ",", 1, true) then
							local pos3d: Vector3? = nil
							if child:IsA("Model") then
								pos3d = child:GetPivot().Position
							elseif child:IsA("BasePart") then
								pos3d = child.Position
							end
							if pos3d then
								local scr, onScreen = cam:WorldToViewportPoint(pos3d + Vector3.new(0, 1.5, 0))
								if onScreen and scr.Z > 0 then
									usedL += 1
									local lSlot = lootPool[usedL]
									if not lSlot then
										lSlot = {
											text = maid:AddDrawing("Text", { Size = 14, Center = true, Outline = true, Visible = false }),
										}
										lootPool[usedL] = lSlot
									end
									if lSlot.text then
										lSlot.text.Color = info.col
										lSlot.text.Text = string.format("%s %s [%dm]", info.tag, child.Name, math.floor((pos3d - myPos).Magnitude))
										lSlot.text.Position = Vector2.new(scr.X, scr.Y)
										lSlot.text.Visible = true
									end
								end
							end
						end
					end
				end
			end
		end
		for i = usedL + 1, #lootPool do
			if lootPool[i].text then
				lootPool[i].text.Visible = false
			end
		end
	end)

	maid:Add(function()
		if WeaponController and aimbotAutoFiring then
			pcall(function()
				WeaponController.autoFire = false
			end)
		end
	end)

	-- ============================================================
	--  Game Remote Listeners (Curls, Draft, MissionResult, Loot)
	-- ============================================================
	if GymRemote then
		maid:Connect(GymRemote.OnClientEvent, function(action: any)
			if action == "Curl" then
				table.insert(curlTimestamps, os.clock())
			end
		end)
	end

	if UpgradeDraftRemote then
		maid:Connect(UpgradeDraftRemote.OnClientEvent, function(draftId: any, choices: any)
			if draftId == nil then
				latestDraftId = nil
				latestDraftChoices = nil
				return
			end
			if type(choices) == "table" then
				latestDraftId = draftId
				latestDraftChoices = choices
				if state.autoPickUpgrade or state.autoFarmMaster then
					task.delay(0.55, function()
						if maid:IsAlive() and (state.autoPickUpgrade or state.autoFarmMaster) and latestDraftId == draftId then
							executeSmartUpgradePick()
						end
					end)
				end
			end
		end)
	end

	if MissionResultRemote then
		maid:Connect(MissionResultRemote.OnClientEvent, function(a1: any)
			local won = type(a1) == "table" and a1.Won == true
			lastMissionWon = won
			local summary = "จบด่าน Mission แล้ว! (Player: " .. lp.DisplayName .. ")"
			if type(a1) == "table" and a1.Won ~= nil then
				summary = if won then "Victory! ผ่านด่านสำเร็จ" else "Mission Ended (Defeat/Evac)"
			end
			if companionRef then
				companionRef.SendEvent("mission", summary)
			end
			if g.webhookEnabled and g.webhookMission and Webhook.IsValidUrl(g.webhookUrl) then
				Webhook.SendMissionSummary(g.webhookUrl, summary)
			end
			local masterOnNow = state.autoFarmMaster == true
			local curMode = state.farmMode
			if masterOnNow and (curMode == FARM_MODE_DAILY_ROUTINE or curMode == FARM_MODE_CLEAR_ALL or curMode == FARM_MODE_CONQUEST or curMode == FARM_MODE_DAILY_RAID) then
				task.delay(2.8, function()
					if not maid:IsAlive() or not state.autoFarmMaster then
						return
					end
					if curMode == FARM_MODE_DAILY_ROUTINE then
						local curM = tostring(workspace:GetAttribute("ZY_Mission") or "")
						local stepDone = won
							or (curM == "Stadium" and V36.isGauntletTargetSatisfiedNow())
							or (curM ~= "Stadium" and isCurrentMissionClearedNow())
						if stepDone then
							if LeaveRemote then
								Config.ArmTeleportQueue(entry.id)
								LeaveRemote:FireServer()
							end
						elseif state.autoClearRetryOnFail ~= false and ReplayRemote then
							ReplayRemote:FireServer()
						elseif LeaveRemote then
							Config.ArmTeleportQueue(entry.id)
							LeaveRemote:FireServer()
						end
					elseif curMode == FARM_MODE_CONQUEST or curMode == FARM_MODE_DAILY_RAID then
						if won then
							if LeaveRemote then
								Config.ArmTeleportQueue(entry.id)
								LeaveRemote:FireServer()
							end
						elseif state.autoClearRetryOnFail ~= false and ReplayRemote then
							ReplayRemote:FireServer()
						elseif LeaveRemote then
							Config.ArmTeleportQueue(entry.id)
							LeaveRemote:FireServer()
						end
					elseif curMode == FARM_MODE_CLEAR_ALL then
						if won or isCurrentMissionClearedNow() then
							local plan = computeAutoClearPlan()
							if plan.allDone then
								WindUI:Notify({ Title = "Auto-Clear All เสร็จสมบูรณ์!", Content = string.format("เคลียร์ครบทุกด่านแล้ว (%d/%d)!", plan.cleared, plan.total), Icon = "check", Duration = 6 })
								if g.webhookEnabled and g.webhookMission and Webhook.IsValidUrl(g.webhookUrl) then
									Webhook.SendMissionSummary(g.webhookUrl, string.format("🎉 Auto-Clear All เคลียร์ครบทุกด่านแล้ว (%d/%d)!", plan.cleared, plan.total))
								end
								if LeaveRemote then
									Config.ArmTeleportQueue(entry.id)
									LeaveRemote:FireServer()
								end
							elseif LeaveRemote then
								Config.ArmTeleportQueue(entry.id)
								LeaveRemote:FireServer()
							end
						elseif state.autoClearRetryOnFail ~= false and ReplayRemote then
							ReplayRemote:FireServer()
						elseif LeaveRemote then
							Config.ArmTeleportQueue(entry.id)
							LeaveRemote:FireServer()
						end
					end
				end)
			elseif (state.autoReplayMission or masterOnNow) and ReplayRemote then
				task.delay(2.5, function()
					if maid:IsAlive() and (state.autoReplayMission or state.autoFarmMaster) then
						ReplayRemote:FireServer()
					end
				end)
			end
		end)
	end

	if LootRemote then
		maid:Connect(LootRemote.OnClientEvent, function(a1: any, a2: any)
			-- Verified against Client.Store (Opened -> result table) & Client.Loot (Found -> crate kind string)
			if a1 == "Opened" and type(a2) == "table" then
				local tier = tonumber(a2.Tier) or 1
				if tier >= 4 then
					local tierName = (LootCfg and LootCfg.Tiers and tostring(LootCfg.Tiers[tier])) or (if tier >= 5 then "MYTHIC" else "LEGENDARY")
					local kindStr = tostring(a2.Kind or "Item")
					local rawName = tostring(a2.Name or "")
					local dispName = rawName
					if kindStr == "Weapon" and WeaponsCfg and type(WeaponsCfg[rawName]) == "table" then
						dispName = tostring(WeaponsCfg[rawName].DisplayName or rawName)
					end
					if dispName == "" then
						dispName = tierName
					end
					local statusTag = if a2.New == true then "NEW!" elseif type(a2.Refund) == "number" then ("DUPLICATE +" .. formatNum(a2.Refund) .. " Cr") else "PULL"
					local crateName = tostring(a2.Crate or "Crate")
					local detail = string.format("[%s] %s (%s • %s) จาก %s Crate!", tierName, dispName, kindStr, statusTag, crateName)
					V37.safeNotify({
						Title = if tier >= 5 then "👑 MYTHIC CRATE PULL!" else "✨ LEGENDARY PULL!",
						Content = detail,
						Icon = if tier >= 5 then "crown" else "sparkles",
						Duration = if tier >= 5 then 6 else 4,
					})
					if companionRef then
						companionRef.SendEvent("loot", detail)
					end
					if g.webhookEnabled and g.webhookLoot and Webhook.IsValidUrl(g.webhookUrl) then
						Webhook.SendLootAlert(g.webhookUrl, tierName .. " Pull (" .. crateName .. ")", detail)
					end
				end
			elseif a1 == "Found" and type(a2) == "string" then
				local cDef = LootCfg and LootCfg.Crates and LootCfg.Crates[a2]
				local cTier = (type(cDef) == "table" and tonumber(cDef.Tier)) or 0
				if cTier >= 4 or string.find(string.lower(a2), "mythic", 1, true) or string.find(string.lower(a2), "mutagen", 1, true) then
					local detail = "เก็บกล่องระดับสูงในด่าน: " .. (if type(cDef) == "table" and cDef.Name then tostring(cDef.Name) else a2)
					if companionRef then
						companionRef.SendEvent("loot", detail)
					end
					if g.webhookEnabled and g.webhookLoot and Webhook.IsValidUrl(g.webhookUrl) then
						Webhook.SendLootAlert(g.webhookUrl, "High-Tier Crate Found!", detail)
					end
				end
			end
		end)
	end

	if V37.ImplantsRemote then
		maid:Connect(V37.ImplantsRemote.OnClientEvent, function(kind: any, caseKind: any, item: any)
			if kind == "Opened" and type(item) == "table" then
				local tier = tonumber(item.Tier) or 3
				if tier >= 5 then
					local desc = string.format(
						"เปิดกล่อง %s ได้ MYTHIC IMPLANT: %s!",
						tostring(caseKind or "Case"),
						V37.formatImplantShort(item)
					)
					V37.safeNotify({
						Title = "🧬 MYTHIC IMPLANT PULL!",
						Content = desc,
						Icon = "crown",
						Duration = 6,
					})
					if companionRef then
						companionRef.SendEvent("implant", desc)
					end
					if g.webhookEnabled and g.webhookLoot and Webhook.IsValidUrl(g.webhookUrl) then
						Webhook.SendImplantAlert(g.webhookUrl, "MYTHIC IMPLANT PULLED!", desc)
					end
				end
			end
		end)
	end

	if V37.RobuxRemote then
		maid:Connect(V37.RobuxRemote.OnClientEvent, function(kind: any, status: any)
			if kind ~= "Rush" then
				return
			end
			if status == "On" then
				V37.rushNeedsGroup = false
				V37.rushBackoffUntil = 0
				V37.rushBurstStartRebirths = tonumber(lp:GetAttribute("Rebirths")) or 0
				V37.rushWasActive = true
				local rSt = V37.getStrengthRushStatus()
				local msg = string.format(
					"ยืนยันจากเซิร์ฟเวอร์: +10x Strength Rush เปิดแล้ว 10 นาที! (ตัวคูณรวม %dx)",
					math.floor(rSt.baseBoostMult + 10)
				)
				V37.safeNotify({
					Title = "⚡ Strength Rush +10x ACTIVE!",
					Content = msg,
					Icon = "flame",
					Duration = 5,
				})
				if companionRef then
					companionRef.SendEvent("rush", msg)
				end
			elseif status == "Wait" then
				V37.rushBackoffUntil = os.clock() + 15.0
			elseif status == "Group" then
				V37.rushNeedsGroup = true
				V37.safeNotify({
					Title = "Strength Rush — ต้องเข้ากลุ่มเกม",
					Content = "กรุณาเข้ากลุ่ม Roblox (ID: 15813754) เพื่อรับ Free +10x Strength Rush ฟรีทุกชั่วโมง",
					Icon = "triangle-alert",
					Duration = 4.5,
				})
			end
		end)
	end

	maid:Connect(lp:GetAttributeChangedSignal("StrengthLevel"), function()
		tryRebirth(false)
	end)
	maid:Connect(lp:GetAttributeChangedSignal("RebirthAt"), function()
		tryRebirth(false)
	end)

	-- ============================================================
	--  Loop 1: Gym Auto-Click + Auto-Rebirth
	-- ============================================================
	maid:Spawn(function(m)
		while m:IsAlive() do
			local didRebirth = tryRebirth(false)
			local rushActiveNow = (not isMissions) and V37.getStrengthRushStatus().activeLeft > 0
			if not didRebirth and (state.autoClick or state.autoFarmMaster or rushActiveNow) and GymRemote and isCurling() then
				local s = getGymStats()
				if not s.canRebirth then
					GymRemote:FireServer("Click")
				end
			end
			local effCps = math.clamp(state.clicksPerSec or 8, 1, 10)
			if rushActiveNow and effCps < 7 then
				effCps = 7
			end
			task.wait(1 / effCps)
		end
	end)

	-- ============================================================
	--  Loop 2: Automation Worker (HQ + Missions + Crates + Hourly Webhook)
	-- ============================================================
	maid:Spawn(function(m)
		local lastRewardSweep = 0
		local lastCrateOpen = 0
		local lastUpgradePick = 0
		local lastAbilityCast = 0
		local lastContinueSent = 0
		local lastHqDeployAttempt = 0
		local lastReplayFallback = 0
		local overPhaseEnteredAt: number? = nil
		local lastHourlyReport = os.clock()

		while m:IsAlive() do
			local now = os.clock()
			local masterOn = state.autoFarmMaster == true

			-- Hourly Discord Summary Report
			if g.webhookEnabled and g.webhookHourly and Webhook.IsValidUrl(g.webhookUrl) and (now - lastHourlyReport >= 3600) then
				lastHourlyReport = now
				local s = getGymStats()
				Webhook.SendHourlySummary(g.webhookUrl, {
					gameName = entry.name,
					rebirths = s.rebirths,
					sessionRebirths = math.max(0, s.rebirths - startRebirths),
					strengthLevel = s.strengthLevel,
					rebirthAt = s.rebirthAt,
					credits = formatNum(s.credits),
					bells = formatNum(s.bells),
					uptimeStr = formatDuration(now - sessionStartClock),
				})
			end

			-- Standalone HQ Smart Quest Loadout Sync & Auto-Restore (works even without Auto-Farm Master!)
			if not isMissions and state.smartQuestLoadout then
				pcall(V36.syncSmartQuestLoadoutAtHq, false)
			end

			-- HQ Orchestrator: Auto-Daily Routine / Auto-Clear All / Conquest / Daily Raid / Auto-Quest / Repeat
			local rushHoldActive = (not isMissions) and (state.rushPauseDeploy == true) and (V37.getStrengthRushStatus().activeLeft > 0)
			if rushHoldActive and not isCurling() then
				pcall(joinGymMatNow)
			end
			if masterOn and not isMissions and not rushHoldActive then
				local qSummary = getQuestStatusSummary()
				if qSummary.claimableCount > 0 then
					pcall(claimAllRewardsAndChallenges)
				end

				local function prepareLoadoutBeforeDeploy()
					if state.smartQuestLoadout then
						local okSync, didChange = pcall(V36.syncSmartQuestLoadoutAtHq, false)
						if okSync and didChange == true then
							task.wait(0.45)
						end
					end
				end

				if state.farmMode == FARM_MODE_DAILY_ROUTINE then
					local dPlan = V36.computeDailyRoutinePlan()
					if dPlan.nextAction == "CLAIM" then
						pcall(claimAllRewardsAndChallenges)
						pcall(claimAllEventRewards)
					elseif (dPlan.nextAction == "CRADLE" or dPlan.nextAction == "EXTINCTION" or dPlan.nextAction == "GAUNTLET") and dPlan.targetMissionKey and PlayRemote and (now - lastHqDeployAttempt > 10.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", dPlan.targetMissionKey, dPlan.targetDiff or 1)
						WindUI:Notify({
							Title = "Auto-Daily Routine • Deploying",
							Content = dPlan.nextLabel,
							Icon = "calendar",
							Duration = 4,
						})
					elseif dPlan.nextAction == "RAID" and (now - lastHqDeployAttempt > 10.0) then
						lastHqDeployAttempt = now
						V36.joinDailyRaidNow(false, dPlan.targetDiff)
					elseif (dPlan.nextAction == "CONQUEST" or dPlan.nextAction == "AFTER_CONQUEST") and (now - lastHqDeployAttempt > 10.0) then
						lastHqDeployAttempt = now
						V36.joinConquestNow(false)
					elseif dPlan.nextAction == "AFTER_GYM" then
						if not V36.dailyRoutineDoneNotified then
							V36.dailyRoutineDoneNotified = true
							WindUI:Notify({ Title = "Auto-Daily Routine ครบแล้ว!", Content = "กำลังสลับเข้าโหมด Gym AFK (Auto Click + Auto Rebirth)", Icon = "check", Duration = 5 })
						end
						if not isCurling() then
							pcall(joinGymMatNow)
						end
					elseif dPlan.nextAction == "AFTER_CLEAR" then
						local plan = computeAutoClearPlan()
						if plan.allDone then
							if not V36.dailyRoutineDoneNotified then
								V36.dailyRoutineDoneNotified = true
								WindUI:Notify({ Title = "Auto-Daily + Auto-Clear ครบหมดแล้ว!", Content = "เคลียร์ครบทุกด่านแล้ว — พักรอหรือขึ้นเสื่อยิมอัตโนมัติ", Icon = "check", Duration = 6 })
							end
						elseif plan.nextTarget and PlayRemote and (now - lastHqDeployAttempt > 10.0) then
							lastHqDeployAttempt = now
							prepareLoadoutBeforeDeploy()
							Config.ArmTeleportQueue(entry.id)
							PlayRemote:FireServer("Solo", plan.nextTarget.key, plan.nextTarget.diff)
						end
					elseif dPlan.nextAction == "AFTER_REPEAT" and PlayRemote and (now - lastHqDeployAttempt > 12.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						local mKey = FARM_MISSION_KEY_BY_LABEL[state.farmMissionLabel] or "Bunker"
						local diffNum = if mKey == "Stadium" then 1 else (FARM_DIFFICULTY_NUM[state.farmDifficultyLabel] or 1)
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", mKey, diffNum)
					elseif dPlan.nextAction == "DONE" then
						if not V36.dailyRoutineDoneNotified then
							V36.dailyRoutineDoneNotified = true
							WindUI:Notify({ Title = "Auto-Daily Routine เสร็จสมบูรณ์!", Content = "ทำกิจกรรมรายวันครบทุกขั้นตอนเรียบร้อยแล้ว!", Icon = "check", Duration = 6 })
							if g.webhookEnabled and g.webhookMission and Webhook.IsValidUrl(g.webhookUrl) then
								Webhook.SendMissionSummary(g.webhookUrl, "🎉 Auto-Daily Routine ทำกิจกรรมรายวันครบทุกขั้นตอนแล้ว!")
							end
						end
					end
				elseif state.farmMode == FARM_MODE_CONQUEST then
					if now - lastHqDeployAttempt > 10.0 then
						lastHqDeployAttempt = now
						if not V36.joinConquestNow(false) and not autoClearAllDoneNotified then
							autoClearAllDoneNotified = true
							WindUI:Notify({ Title = "Conquest War", Content = "ขณะนี้ไม่มีพื้นที่ Conquest War ที่เปิดให้เข้าร่วม", Icon = "info", Duration = 4 })
						end
					end
				elseif state.farmMode == FARM_MODE_DAILY_RAID then
					if now - lastHqDeployAttempt > 10.0 then
						local rSt = V36.getDailyRaidStatus()
						if rSt.nextDiff then
							lastHqDeployAttempt = now
							V36.joinDailyRaidNow(false, rSt.nextDiff)
						elseif not autoClearAllDoneNotified then
							autoClearAllDoneNotified = true
							WindUI:Notify({ Title = "Daily Raid ครบโควตาแล้ว!", Content = "ชนะ Daily Raid ตามเป้าหมายของวันนี้ครบแล้ว", Icon = "check", Duration = 5 })
						end
					end
				elseif state.farmMode == FARM_MODE_CLEAR_ALL then
					local plan = computeAutoClearPlan()
					if plan.allDone then
						if not autoClearAllDoneNotified then
							autoClearAllDoneNotified = true
							WindUI:Notify({
								Title = "Auto-Clear All ครบแล้ว!",
								Content = string.format("เคลียร์ครบทุกด่านทุกระดับแล้ว (%d/%d)!", plan.cleared, plan.total),
								Icon = "check",
								Duration = 6,
							})
						end
					elseif plan.nextTarget and PlayRemote and (now - lastHqDeployAttempt > 10.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", plan.nextTarget.key, plan.nextTarget.diff)
						WindUI:Notify({
							Title = "Auto-Clear All • กำลังส่งลงด่าน",
							Content = string.format("%s (%s) • ผ่านแล้ว %d/%d", plan.nextTarget.name, plan.nextTarget.diffName, plan.cleared, plan.total),
							Icon = "play",
							Duration = 4,
						})
					end
				elseif state.farmMode == FARM_MODE_QUEST then
					if state.autoQuestHqGym ~= false and qSummary.hasGymQuest then
						if not isCurling() then
							pcall(joinGymMatNow)
						end
					elseif state.autoDeployFromHq and PlayRemote and (now - lastHqDeployAttempt > 12.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						local mKey = FARM_MISSION_KEY_BY_LABEL[state.farmMissionLabel] or "Bunker"
						local diffNum = if mKey == "Stadium" then 1 else (FARM_DIFFICULTY_NUM[state.farmDifficultyLabel] or 1)
						if qSummary.needsHardExtract and mKey ~= "Stadium" and diffNum < 2 then
							diffNum = 2
						end
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", mKey, diffNum)
					end
				else
					-- Repeat Mission mode
					if state.autoDeployFromHq and PlayRemote and (now - lastHqDeployAttempt > 12.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						local mKey = FARM_MISSION_KEY_BY_LABEL[state.farmMissionLabel] or "Bunker"
						local diffNum = if mKey == "Stadium" then 1 else (FARM_DIFFICULTY_NUM[state.farmDifficultyLabel] or 1)
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", mKey, diffNum)
					end
				end
			end

			-- In-Mission Auto-Exit THE GAUNTLET when Auto-Daily Routine hits Target Wave (e.g. Wave 30!)
			if isMissions
				and masterOn
				and state.farmMode == FARM_MODE_DAILY_ROUTINE
				and tostring(workspace:GetAttribute("ZY_Mission") or "") == "Stadium"
				and not V36.gauntletExitRequested
				and V36.isGauntletTargetSatisfiedNow() then
				V36.gauntletExitRequested = true
				local tgtW = math.clamp(tonumber(state.dailyGauntletTargetWave) or 30, 20, 50)
				WindUI:Notify({
					Title = "Auto-Daily Routine • THE GAUNTLET",
					Content = string.format("ถึงเป้า Wave %d ครบโควตารายวันแล้ว! กำลังกลับ HQ ไปขั้นถัดไป...", tgtW),
					Icon = "check",
					Duration = 4,
				})
				task.delay(1.8, function()
					if maid:IsAlive() and state.autoFarmMaster and state.farmMode == FARM_MODE_DAILY_ROUTINE and LeaveRemote then
						Config.ArmTeleportQueue(entry.id)
						LeaveRemote:FireServer()
					end
				end)
			end

			-- Auto-Join Gym Mat (HQ only), Auto-Claim Free +10x Strength Rush & Daily Christmas Tree Gift
			if not isMissions then
				if state.autoClaimTreeGift ~= false and lp:GetAttribute("EventGift") ~= true then
					pcall(V37.claimDailyEventTreeGift, false)
				end
				if state.autoJoinMat and not isCurling() then
					pcall(joinGymMatNow)
				end
				if state.autoClaimFreeRush ~= false then
					pcall(V37.tryClaimFreeStrengthRush, false)
				end
			end

			-- Implants Automation Worker (Auto-Resolve Offers -> Auto-Lock -> Auto-Scrap -> Auto-Open Cases every 2.2s)
			if now - V37.lastImplantTick >= 2.2 then
				V37.lastImplantTick = now
				if state.autoResolveImplantOffer ~= false and not V37.reforgeBusy then
					pcall(V37.resolvePendingImplantOffers, false)
				end
				if state.autoLockHighImplants ~= false then
					pcall(V37.autoLockHighTierImplantsOnce)
				end
				if state.autoScrapWeakImplants == true then
					pcall(V37.scrapWeakImplantsNow, false)
				end
				if state.autoOpenImplantCases == true then
					pcall(V37.openSelectedImplantCaseOnce, false)
				end
			end

			-- Safe Auto Self-Revive (FreeRevive / Owned Revive Token ONLY — never opens Robux!)
			if isMissions then
				pcall(V37.checkAutoSelfRevive, now)
			end

			-- Auto Spend Skill Points
			if state.autoSpendSkills and (now - lastSkillSpend > 0.65) then
				if spendOneSkillPoint(true) then
					lastSkillSpend = now
				end
			end

			-- Auto Claim Rewards & Events (every 6s)
			if (state.autoClaimRewards or state.autoClaimEvents or masterOn) and (now - lastRewardSweep > 6) then
				lastRewardSweep = now
				if state.autoClaimRewards or masterOn then
					pcall(claimAllRewardsAndChallenges)
				end
				if state.autoClaimEvents or masterOn then
					pcall(claimAllEventRewards)
				end
			end

			-- Auto-Open Crates (every 1.8s when enabled)
			if state.autoOpenCrates and (now - lastCrateOpen > 1.8) then
				lastCrateOpen = now
				pcall(openSelectedCratesOnce)
			end

			-- Auto Fast-Forward (Missions)
			if (state.autoFastForward or masterOn) and FastForwardRemote then
				if workspace:GetAttribute("ZY_FastForward") == false then
					FastForwardRemote:FireServer()
				end
			end

			-- Auto Continue during Break phase (Missions/Trials)
			if (state.autoContinueRest or masterOn) and ContinueRemote and isMissions and (now - lastContinueSent > 2.5) then
				if workspace:GetAttribute("ZY_Phase") == "Break" then
					lastContinueSent = now
					ContinueRemote:FireServer()
				end
			end

			-- Fallback End-of-Mission handler when ZY_Phase == "Over"
			if isMissions and workspace:GetAttribute("ZY_Phase") == "Over" then
				if not overPhaseEnteredAt then
					overPhaseEnteredAt = now
				end
				if (now - overPhaseEnteredAt >= 3.2) and (now - lastReplayFallback >= 5.0) then
					local curMode = state.farmMode
					if masterOn and (curMode == FARM_MODE_DAILY_ROUTINE or curMode == FARM_MODE_CLEAR_ALL or curMode == FARM_MODE_CONQUEST or curMode == FARM_MODE_DAILY_RAID) then
						lastReplayFallback = now
						local curM = tostring(workspace:GetAttribute("ZY_Mission") or "")
						local shouldLeave = lastMissionWon == true
							or (curMode == FARM_MODE_CLEAR_ALL and isCurrentMissionClearedNow())
							or (curMode == FARM_MODE_DAILY_ROUTINE and curM == "Stadium" and V36.isGauntletTargetSatisfiedNow())
						if shouldLeave then
							if LeaveRemote then
								Config.ArmTeleportQueue(entry.id)
								LeaveRemote:FireServer()
							end
						elseif state.autoClearRetryOnFail ~= false and ReplayRemote then
							ReplayRemote:FireServer()
						elseif LeaveRemote then
							Config.ArmTeleportQueue(entry.id)
							LeaveRemote:FireServer()
						end
					elseif (state.autoReplayMission or masterOn) and ReplayRemote then
						lastReplayFallback = now
						ReplayRemote:FireServer()
					end
				end
			else
				overPhaseEnteredAt = nil
				lastMissionWon = nil
			end

			-- Fallback Smart Auto-Upgrade Poll (in case draft was already open before toggle)
			if (state.autoPickUpgrade or masterOn) and UpgradesMod and type(UpgradesMod.isOpen) == "function" and (now - lastUpgradePick > 1.0) then
				local ok, open = pcall(UpgradesMod.isOpen)
				if ok and open then
					lastUpgradePick = now
					executeSmartUpgradePick()
				end
			end

			-- Auto Reload, Auto-Switch Weapon & In-Mission Quest Pistol Switch (background fallback)
			if state.autoReload or masterOn then
				checkAndTriggerAutoReload(now)
			end
			if state.autoSwitchWeapon or masterOn then
				checkAndAutoSwitchWeapon(now)
			end
			if state.smartQuestLoadout then
				V36.checkAndSwitchQuestPistolInMission(now)
			end

			-- Auto Abilities (Q / E) & Gadget (v3.7 Smart Targeted + Ground Aim + C4 Detonate)
			lastAbilityCast = V37.runSmartAbilitiesAndGadgets(now, lastAbilityCast)

			-- Auto Revive nearby downed teammate
			if (state.autoRevive or masterOn) and isMissions and type(fireproximityprompt) == "function" then
				local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= lp and plr:GetAttribute("Downed") == true and plr.Character then
							local prompt = plr.Character:FindFirstChildWhichIsA("ProximityPrompt", true)
							local tHrp = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
							if prompt and prompt.Enabled and tHrp and (tHrp.Position - hrp.Position).Magnitude <= (prompt.MaxActivationDistance + 2) then
								pcall(fireproximityprompt, prompt)
							end
						end
					end
				end
			end

			task.wait(0.35)
		end
	end)

	-- ============================================================
	--  Loop 3: Live UI Dashboard + Mini-HUD Watermark Updater (0.5s)
	-- ============================================================
	maid:Spawn(function(m)
		local ensureUiIdentity = V37.ensureUiIdentity
		local lastDiagRefresh = -99
		while m:IsAlive() do
			if not Window or Window.Destroyed then
				break
			end
			ensureUiIdentity()

			local s = getGymStats()
			local now = os.clock()
			local dtSample = now - lastStrengthSample.t
			if dtSample >= 2.0 then
				local delta = s.strength - lastStrengthSample.v
				if delta >= 0 then
					strengthPerSec = delta / dtSample
				else
					strengthPerSec = 0
				end
				lastStrengthSample = { t = now, v = s.strength }
			end

			local etaStr = "--"
			if s.targetStrength > s.strength and strengthPerSec > 1 then
				etaStr = formatDuration((s.targetStrength - s.strength) / strengthPerSec)
			elseif s.canRebirth then
				etaStr = "Ready!"
			end
			latestEtaStr = etaStr

			local pct = math.clamp((s.strengthLevel / math.max(1, s.rebirthAt)) * 100, 0, 100)
			local gained = math.max(0, s.rebirths - startRebirths)
			local cps = getCurlsPerSec()
			local zCount = if ZombieRenderer and type(ZombieRenderer.count) == "function" then ZombieRenderer.count() else 0

			-- Update Mini-HUD Watermark live subtitle (with Daily Trials Mythic indicator in Stadium)
			local targetMythicWave = if LootCfg and type(LootCfg.TrialsMythicWave) == "number" then LootCfg.TrialsMythicWave else 30
			local mythicChance = if LootCfg and type(LootCfg.TrialsMythicChance) == "number" then LootCfg.TrialsMythicChance else 15
			local todayDay: number? = nil
			if RewardsCfg and type(RewardsCfg.day) == "function" then
				local okDay, dVal = pcall(RewardsCfg.day, workspace:GetServerTimeNow())
				if okDay and type(dVal) == "number" then
					todayDay = dVal
				end
			end
			local trialsMythicDone = todayDay ~= nil and lp:GetAttribute("TrialsMythic") == todayDay
			local curMissionKey = tostring(workspace:GetAttribute("ZY_Mission") or "")
			local curWaveNum = tonumber(workspace:GetAttribute("ZY_Wave")) or 0

			local rushStLoop = V37.getStrengthRushStatus()
			if rushStLoop.activeLeft > 0 then
				if not V37.rushWasActive then
					V37.rushWasActive = true
					V37.rushBurstStartRebirths = s.rebirths
				end
			elseif V37.rushWasActive then
				V37.rushWasActive = false
				local burstReb = math.max(0, s.rebirths - (V37.rushBurstStartRebirths or s.rebirths))
				V37.rushBurstStartRebirths = nil
				if not isMissions then
					WindUI:Notify({
						Title = "Strength Rush จบแล้ว!",
						Content = string.format("รอบ Rush 10 นาทีนี้ได้ +%d Rebirths! (รับฟรีรอบถัดไปใน ~60 นาที)", burstReb),
						Icon = "sparkles",
						Duration = 5,
					})
				end
			end

			if isMissions then
				if curMissionKey == "Stadium" then
					local mythicShort = if trialsMythicDone then "Mythic ✓" else string.format("Mythic %d/%d", curWaveNum, targetMythicWave)
					overlay.SetSubtitle(string.format("TRIALS  •  Wave %d (%s)  •  Zombies: %d", curWaveNum, mythicShort, zCount))
				else
					overlay.SetSubtitle(string.format("MISSIONS  •  Zombies: %d  •  Wave %s", zCount, tostring(workspace:GetAttribute("ZY_Wave") or "-")))
				end
			elseif rushStLoop.activeLeft > 0 then
				overlay.SetSubtitle(string.format("⚡ RUSH +%dx (%s)  •  Reb %d/%d  •  ETA %s", rushStLoop.addMult, formatDuration(rushStLoop.activeLeft), s.rebirths, s.maxRebirths, etaStr))
			else
				overlay.SetSubtitle(string.format("Rebirth %d/%d  •  Lv %d/%d  •  ETA %s", s.rebirths, s.maxRebirths, s.strengthLevel, s.rebirthAt, etaStr))
			end

			-- Update topbar live status tag
			ensureUiIdentity()
			if isMissions then
				pcall(function()
					StatusTag:SetTitle("ZOMBIES: " .. tostring(zCount))
					StatusTag:SetColor(if zCount > 0 then Color3.fromHex("#F97316") else Color3.fromHex("#22C55E"))
				end)
			elseif rushStLoop.activeLeft > 0 then
				pcall(function()
					StatusTag:SetTitle(string.format("RUSH +%dx %s", rushStLoop.addMult, formatDuration(rushStLoop.activeLeft)))
					StatusTag:SetColor(Color3.fromHex("#F97316"))
				end)
			elseif not state.autoClick and not state.autoRebirth then
				pcall(function()
					StatusTag:SetTitle("PAUSED")
					StatusTag:SetColor(Color3.fromHex("#EF4444"))
				end)
			elseif s.curling then
				pcall(function()
					StatusTag:SetTitle("ACTIVE")
					StatusTag:SetColor(Color3.fromHex("#22C55E"))
				end)
			else
				pcall(function()
					StatusTag:SetTitle("STANDBY")
					StatusTag:SetColor(Color3.fromHex("#F59E0B"))
				end)
			end

			pcall(function()
				local rushSt = rushStLoop
				local rushLabel = if rushSt.activeLeft > 0
					then string.format("⚡ ACTIVE +%dx (เหลือ %s • รวม %dx!)", rushSt.addMult, formatDuration(rushSt.activeLeft), math.floor(rushSt.totalMult))
					elseif rushSt.canClaimFree then string.format("🟢 FREE +10x พร้อมกดรับ! (จะเพิ่ม %dx → %dx)", math.floor(rushSt.baseBoostMult), math.floor(rushSt.baseBoostMult + 10))
					elseif rushSt.inGroup then string.format("คูลดาวน์ %s (ตัวคูณปัจจุบัน %dx)", formatDuration(rushSt.freeIn), math.floor(rushSt.baseBoostMult))
					else "เข้ากลุ่มเกม 15813754 เพื่อรับฟรี +10x"
				local heavyTag = if lp:GetAttribute("PassHeavy") == true then " • Heavy 1.5x ✓" else ""
				local wkLabel = V37.getWeekendStatusText()
				ensureUiIdentity()
				LiveGymCard:SetDesc(string.format(
					"Rebirths: %d / %d  (+%d รอบในเซสชันนี้)\nStrength Level: %d / %d  (%.1f%%  •  ETA: %s)\nStrength: %s  |  Skill Points: %d  |  Credits: %s\nสถานะยิม: %s%s  |  ความเร็ว: %.2f รอบ/วิ\nStrength Rush: %s\nDouble Weekend: %s",
					s.rebirths,
					s.maxRebirths,
					gained,
					s.strengthLevel,
					s.rebirthAt,
					pct,
					etaStr,
					formatNum(s.strength),
					s.skillPoints,
					formatNum(s.credits),
					if s.curling then "กำลังยกน้ำหนัก" else "ไม่ได้อยู่บนเสื่อ",
					heavyTag,
					cps,
					rushLabel,
					wkLabel
				))
			end)

			if now - lastDiagRefresh >= 5.0 then
				lastDiagRefresh = now
				pcall(V37.runSystemDiagnostics, false)
			end

			local dailyReady = lp:GetAttribute("DailyReady") == true
			local presFolderNow = workspace:FindFirstChild("ZY_Presents")
			local presentsCount = if presFolderNow then #presFolderNow:GetChildren() else 0
			local c = s.crates
			pcall(function()
				ensureUiIdentity()
				RewardsCard:SetDesc(string.format(
					"Credits: %s  |  Bells: %s  |  Daily: %s\nCrates: Std %d • Mil %d • Proto %d • Mut %d • Mythic %d\nPresents ในแมพ: %d  |  Class: %s (Lv.%d)",
					formatNum(s.credits),
					formatNum(s.bells),
					if dailyReady then "พร้อมรับ!" else "รับแล้ว",
					c.Standard,
					c.Military,
					c.Prototype,
					c.Mutagen,
					c.Mythic,
					presentsCount,
					tostring(lp:GetAttribute("Class") or "-"),
					s.operatorLevel
				))
			end)

			pcall(function()
				if V37.EventTrackCard then
					local evText = V37.getEventTrackAndPitySummary()
					ensureUiIdentity()
					V37.EventTrackCard:SetDesc(evText)
				end
			end)

			pcall(function()
				if V37.ImplantsCard then
					local impText = V37.getImplantsDashboardText()
					ensureUiIdentity()
					V37.ImplantsCard:SetDesc(impText)
				end
			end)

			local dodgeStr = if not (state.autoDodge or state.smartKiteEnabled or state.autoDodgeZombies or state.autoFarmMaster)
				then "OFF"
				elseif isDodgingNow then (if V36.isKitingNow then activeDodgeReason else ("DODGING (" .. (if activeDodgeReason ~= "" then activeDodgeReason else "ACTIVE") .. ")"))
				elseif (state.smartKiteEnabled or state.autoDodgeZombies or (state.autoFarmMaster and state.smartKiteAutoInMaster ~= false)) then "SMART KITE 360° READY"
				else "READY"
			local reloadStr = if (state.fastReload or state.autoFarmMaster)
				then string.format("%.1fx", tonumber(state.fastReloadSpeed) or 3.0)
				else "1.0x"
			local rapidStr = if state.rapidFire
				then string.format("%.1fx", tonumber(state.rapidFireMult) or 1.5)
				else "1.0x"
			local liveDps, liveHitsPerSec = getRollingCombatMetrics()

			-- Live Weapon & DPS Telemetry Card (Tab 3: Combat)
			pcall(function()
				ensureUiIdentity()
				local curW = if WeaponController and type(WeaponController.weapon) == "function" then WeaponController.weapon() else nil
				local wName = if type(curW) == "table" then tostring(curW.DisplayName or curW.Model or "-") else "ยังไม่ถือปืน (HQ)"
				local wMode = if type(curW) == "table" then tostring(curW.Mode or "-") else "-"
				local curRpm = if type(curW) == "table" and type(curW.RPM) == "number" then curW.RPM else 0
				local baseRpm = curRpm
				if type(curW) == "table" then
					for _, bak in pairs(weaponOverdriveBackups) do
						if bak.tbl == curW then
							baseRpm = bak.RPM
							break
						end
					end
				end
				local frAttr = tonumber(lp:GetAttribute("FireRateMul")) or 1.0
				local effRpm = curRpm * frAttr
				local shotsPerSec = effRpm / 60
				local activeMods: { string } = {}
				if state.rapidFire then table.insert(activeMods, "Rapid " .. rapidStr) end
				if state.forceFullAuto then table.insert(activeMods, "Full-Auto") end
				if state.instantEquip then table.insert(activeMods, "InstSwap") end
				if state.noWeaponSlow then table.insert(activeMods, "NoSlow") end
				if state.fastMelee then table.insert(activeMods, "FastMelee") end
				if state.noSpread or state.autoFarmMaster then table.insert(activeMods, "NoSpread") end
				if state.fastReload or state.autoFarmMaster then table.insert(activeMods, "Reload " .. reloadStr) end
				CombatStatsCard:SetDesc(string.format(
					"ปืนปัจจุบัน: %s [%s]  |  RPM: %d → %d (%.1f นัด/วิ • Buff %.2fx)\nLive DPS (3วิ): %s/วิ  |  Server Hits: %.1f/วิ  |  Kills: %d (HS %d)\nOverdrive: %s",
					wName,
					wMode,
					math.floor(baseRpm + 0.5),
					math.floor(effRpm + 0.5),
					shotsPerSec,
					frAttr,
					formatNum(math.floor(liveDps + 0.5)),
					liveHitsPerSec,
					sessionConfirmedKills,
					sessionConfirmedHeadshots,
					if #activeMods > 0 then table.concat(activeMods, " • ") else "OFF (ค่าเดิมเกม)"
				))
			end)

			local objStr = tostring(workspace:GetAttribute("ZY_Objective") or "-")
			local modeShort = if not state.autoFarmMaster
				then "OFF (Manual)"
				elseif state.farmMode == FARM_MODE_DAILY_ROUTINE then "ON • Auto-Daily Routine"
				elseif state.farmMode == FARM_MODE_CLEAR_ALL then "ON • Auto-Clear All"
				elseif state.farmMode == FARM_MODE_CONQUEST then "ON • Conquest War"
				elseif state.farmMode == FARM_MODE_DAILY_RAID then "ON • Daily Raid"
				elseif state.farmMode == FARM_MODE_QUEST then "ON • Auto-Quest"
				else "ON • Repeat Mission"
			local okMc, errMc = pcall(function()
				ensureUiIdentity()
				MissionCard:SetDesc(string.format(
					"โหมด Auto-Farm: %s  |  โซน: %s\nPhase: %s  |  ภารกิจ: %s\nนำทาง/กด F: %s  |  Dodge/Kite: %s\nเก็บอัตโนมัติแล้ว: Cache %d • คริสต์มาส %d • Loot %d  |  ซอมบี้: %d  |  RPM: %s • Reload: %s",
					modeShort,
					if isMissions then "MISSIONS" else "HQ / LOBBY",
					tostring(workspace:GetAttribute("ZY_Phase") or "-"),
					objStr,
					activeNavStatus,
					dodgeStr,
					sessionCachesOpened,
					sessionPresentsCollected,
					sessionLootCollected,
					zCount,
					rapidStr,
					reloadStr
				))
			end)
			if not okMc then
				warn("[Newsoyes Loop3 MissionCard]", errMc)
			end

			-- Live Auto-Daily Routine Card
			local okDr, errDr = pcall(function()
				local dPlan = V36.computeDailyRoutinePlan()
				ensureUiIdentity()
				V36.DailyRoutineCard:SetDesc(table.concat(dPlan.lines, "\n") .. "\n▶ ถัดไป: " .. dPlan.nextLabel)
			end)
			if not okDr then
				warn("[Newsoyes Loop3 DailyRoutineCard]", errDr)
			end

			-- Live Smart Quest Loadout Card
			local okQl, errQl = pcall(function()
				local curClass = tostring(lp:GetAttribute("Class") or "-")
				local curPrim, curSec = V36.getEquippedLoadoutForClass(curClass)
				local qPlan = V36.analyzeQuestLoadoutNeeds()
				local mainText = if tostring(state.smartQuestMainClass or "") ~= ""
					then string.format("%s (%s / %s)", tostring(state.smartQuestMainClass), tostring(state.smartQuestMainPrimary), tostring(state.smartQuestMainSecondary))
					else "ยังไม่บันทึก (จะจำอัตโนมัติก่อนสลับครั้งแรก)"
				local statusLine = if not state.smartQuestLoadout
					then "สถานะ: OFF (ปิดอยู่)"
					elseif qPlan.hasRequirement then ("เงื่อนไขเควส: " .. table.concat(qPlan.reasons, " + "))
					elseif state.smartQuestSwapped then "เงื่อนไขเควส: เสร็จครบแล้ว! (รอคืนชุดหลักเมื่ออยู่ HQ)"
					else "เงื่อนไขเควส: ไม่มีเควสอาวุธ/ตัวละครที่ค้าง"
				local planLine = if qPlan.hasRequirement
					then string.format(
						"ชุดแนะนำตามเควส: %s (%s / %s)%s",
						tostring(qPlan.targetClass or curClass),
						tostring(qPlan.targetPrimary or curPrim),
						tostring(qPlan.targetSecondary or curSec),
						if qPlan.missingNote then ("  [!] " .. qPlan.missingNote) else ""
					)
					else "ชุดที่ใช้อยู่ตอนนี้: ปกติ (ชุดหลัก)"
				ensureUiIdentity()
				V36.QuestLoadoutCard:SetDesc(string.format(
					"ปัจจุบัน: %s (%s / %s)%s\nชุดหลักที่จำไว้: %s\n%s\n%s",
					curClass,
					curPrim,
					curSec,
					if state.smartQuestSwapped then "  [QUEST SWAP]" else "",
					mainText,
					statusLine,
					planLine
				))
			end)
			if not okQl then
				warn("[Newsoyes Loop3 QuestLoadoutCard]", errQl)
			end

			-- Live Special Modes Card (Conquest War & Daily Raid)
			local okSm, errSm = pcall(function()
				local cSt = V36.getConquestStatus()
				local rSt = V36.getDailyRaidStatus()
				local secParts: { string } = {}
				for _, sec in ipairs(cSt.sectors) do
					local tag = if sec.invaded then "INVADED!" elseif sec.state == "Open" then string.format("OPEN %d%%", math.floor(sec.share * 100 + 0.5)) elseif sec.state == "Liberated" then "✓" else "LOCK"
					table.insert(secParts, string.format("%s [%s • P%d/3]", sec.name, tag, sec.myPush))
				end
				local conqBest = if cSt.bestSector then string.format("%s (%s)", cSt.bestSector.name, if cSt.effectiveDiff == 4 then "EX +3" else "NM +1") else "ไม่มีพื้นที่เปิด"
				local raidNext = if rSt.nextDiff then (if rSt.nextDiff == 4 then "รอลง Extinction" else "รอลง Nightmare") else "ครบโควตาวันนี้แล้ว ✓"
				ensureUiIdentity()
				V36.SpecialModesCard:SetDesc(string.format(
					"Conquest War (%s • กำลังรบ %d): เป้าหมาย → %s\nพื้นที่: %s\nDaily Raid วันนี้: %s (%d กำลังรบ) | NM: %s • EX: %s → %s",
					cSt.arcName,
					cSt.fighting,
					conqBest,
					if #secParts > 0 then table.concat(secParts, " | ") else "-",
					rSt.raidName,
					rSt.playersRaiding,
					if rSt.nightmareWon then "✓" else "·",
					if rSt.extinctionWon then "✓" elseif rSt.extLevelLocked then ("🔒Lv" .. tostring(rSt.extMinLevel)) else "·",
					raidNext
				))
			end)
			if not okSm then
				warn("[Newsoyes Loop3 SpecialModesCard]", errSm)
			end

			local okAc, errAc = pcall(function()
				local plan = computeAutoClearPlan()
				ensureUiIdentity()
				local nextLine = if plan.allDone
					then "🎉 เคลียร์ครบทุกด่านตามเป้าหมายแล้ว!"
					elseif plan.nextTarget then string.format("เป้าหมายถัดไป: %s (%s)", plan.nextTarget.name, plan.nextTarget.diffName)
					else "เป้าหมายถัดไป: รอปลดล็อกเลเวล/ด่าน"
				local header = string.format("ความคืบหน้า: %d / %d ด่าน (เหลือ %d)  |  %s", plan.cleared, plan.total, plan.remaining, nextLine)
				if #plan.mapLines > 0 then
					AutoClearCard:SetDesc(header .. "\n" .. table.concat(plan.mapLines, "\n"))
				else
					AutoClearCard:SetDesc(header)
				end
			end)
			if not okAc then
				warn("[Newsoyes Loop3 AutoClearCard]", errAc)
			end

			local okQt, errQt = pcall(function()
				local qSummary = getQuestStatusSummary()
				ensureUiIdentity()
				if #qSummary.lines > 0 then
					QuestTrackerCard:SetDesc(table.concat(qSummary.lines, "\n"))
				else
					QuestTrackerCard:SetDesc("ไม่พบข้อมูลเควส หรือรับรางวัลครบหมดแล้ว")
				end
			end)
			if not okQt then
				warn("[Newsoyes Loop3 QuestTrackerCard]", errQt)
			end

			-- Daily Trials Mythic & Conquest War Live Tracker
			local okTc, errTc = pcall(function()
				local mythicLine = if trialsMythicDone
					then "Daily Trials Mythic: ✓ รับโควตาของวันนี้ครบแล้ว!"
					elseif curMissionKey == "Stadium" then string.format("Daily Trials Mythic: ยังไม่รับวันนี้ (Wave %d / %d • โอกาส %d%%)", curWaveNum, targetMythicWave, mythicChance)
					else string.format("Daily Trials Mythic: ยังไม่รับวันนี้ (ลง THE GAUNTLET ถึง Wave %d • โอกาส %d%%)", targetMythicWave, mythicChance)

				local conqLine = "Conquest War: ไม่พบข้อมูลสงครามขณะนี้"
				local conqFolder = ReplicatedStorage:FindFirstChild("ZY_Conquest")
				if conqFolder then
					local arcName = tostring(conqFolder:GetAttribute("ArcName") or conqFolder:GetAttribute("Arc") or "CONQUEST")
					local fighting = tonumber(conqFolder:GetAttribute("Fighting")) or 0
					local isOn = conqFolder:GetAttribute("On") == true
					local isDone = conqFolder:GetAttribute("Done") == true
					local mapNames: { string } = {}
					if ConquestCfg and type(ConquestCfg.arc) == "function" then
						local okArc, arcData = pcall(ConquestCfg.arc, os.time())
						if okArc and type(arcData) == "table" and type(arcData.Maps) == "table" then
							mapNames = arcData.Maps
						end
					end
					local sectorParts: { string } = {}
					local totalSectors = math.max(#mapNames, 4)
					for idx = 1, totalSectors do
						local st = conqFolder:GetAttribute("State" .. tostring(idx))
						if st ~= nil then
							local mName = mapNames[idx] or ("Sector " .. tostring(idx))
							local share = tonumber(conqFolder:GetAttribute("Share" .. tostring(idx))) or 0
							local stStr = tostring(st)
							if stStr == "Open" then
								table.insert(sectorParts, string.format("%s: OPEN (%d%%)", mName, math.floor(share * 100 + 0.5)))
							elseif stStr == "Liberated" then
								table.insert(sectorParts, mName .. ": ✓")
							else
								table.insert(sectorParts, mName .. ": " .. stStr)
							end
						end
					end
					local headerState = if isDone then "DONE" elseif isOn then string.format("LIVE • กำลังรบ %d", fighting) else "PAUSED"
					conqLine = string.format("Conquest: %s (%s)", arcName, headerState)
					if #sectorParts > 0 then
						conqLine = conqLine .. "\n" .. table.concat(sectorParts, "  |  ")
					end
				end
				ensureUiIdentity()
				TrialsConquestCard:SetDesc(mythicLine .. "\n" .. conqLine)
			end)
			if not okTc then
				warn("[Newsoyes Loop3 TrialsConquestCard]", errTc)
			end

			task.wait(0.5)
		end
	end)

	Config.ArmTeleportQueue(entry.id)

	V37.safeNotify({
		Title = "Newsoyes Hub v" .. tostring(if ctx.Themes and ctx.Themes.VERSION then ctx.Themes.VERSION else "3.8.0") .. "  •  Operation Z-Day",
		Content = string.format("โหลดโปรไฟล์ '%s' สำเร็จ! (%s)", activeProfile, if isMissions then "Missions Mode" else "HQ Mode"),
		Icon = "crown",
		Duration = 4,
	})
end

return OperationZDay
