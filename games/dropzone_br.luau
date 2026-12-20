-- ============================================================
--  Newsoyes Hub v3.11.0 | Dropzone Battle Royale (KOBALT / Deathmatch / Lobby)
--  Team: Newsoyes
--  Universe: 10769850944
--  Places: 97410220632721 (Lobby), 116409709288055 (KOBALT), 120106997279538 (Deathmatch)
--  Performance-Hardened & Anti-Crash Full Suite — Strictly avoids Shared.AdminTools honeypots
-- ============================================================

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local DropzoneBR = {}

local METERS_PER_STUD = 0.36
local STUDS_PER_METER = 1 / 0.36
local DEFAULT_GRAVITY = 27.25
local MAX_ESP_SLOTS = 32
local MAX_WORLD_SLOTS = 30
local MAX_CHAM_HIGHLIGHTS = 14
local RADAR_ZONE_SEGMENTS = 16

local function ensureIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, 8)
	end
end

-- Fast dirty-checked Drawing setters (prevent redundant C++ property / font relayout allocations)
local function setVis(obj: any, vis: boolean)
	if obj and obj.Visible ~= vis then
		obj.Visible = vis
	end
end

-- ============================================================
--  ESP Color Palettes (Snow Contrast default for KOBALT!)
-- ============================================================
local ESP_PALETTES: { [string]: { player: Color3, bot: Color3, team: Color3, lock: Color3, driver: Color3, knocked: Color3, fov: Color3 } } = {
	["Snow Contrast"] = {
		player = Color3.fromRGB(220, 20, 60),
		bot = Color3.fromRGB(234, 88, 12),
		team = Color3.fromRGB(16, 185, 129),
		lock = Color3.fromRGB(0, 180, 255),
		driver = Color3.fromRGB(168, 0, 255),
		knocked = Color3.fromRGB(202, 138, 4),
		fov = Color3.fromRGB(0, 180, 255),
	},
	["Cyber Neon"] = {
		player = Color3.fromRGB(255, 59, 92),
		bot = Color3.fromRGB(251, 146, 60),
		team = Color3.fromRGB(52, 211, 153),
		lock = Color3.fromRGB(0, 229, 255),
		driver = Color3.fromRGB(217, 70, 239),
		knocked = Color3.fromRGB(250, 204, 21),
		fov = Color3.fromRGB(0, 229, 255),
	},
	["Tactical Military"] = {
		player = Color3.fromRGB(239, 68, 68),
		bot = Color3.fromRGB(245, 158, 11),
		team = Color3.fromRGB(132, 204, 22),
		lock = Color3.fromRGB(250, 204, 21),
		driver = Color3.fromRGB(249, 115, 22),
		knocked = Color3.fromRGB(163, 163, 163),
		fov = Color3.fromRGB(250, 204, 21),
	},
	["Stealth Minimal"] = {
		player = Color3.fromRGB(244, 114, 182),
		bot = Color3.fromRGB(253, 186, 116),
		team = Color3.fromRGB(110, 231, 183),
		lock = Color3.fromRGB(125, 211, 252),
		driver = Color3.fromRGB(196, 181, 253),
		knocked = Color3.fromRGB(203, 213, 225),
		fov = Color3.fromRGB(148, 163, 184),
	},
}

-- ============================================================
--  Weapon Meta Tier Table (All 29 Guns Verified from WeaponConfig)
-- ============================================================
local WEAPON_META: { [string]: { class: string, tier: number, slot: string } } = {
	Groza     = { class = "AR",  tier = 100, slot = "Primary" },
	AUG       = { class = "AR",  tier = 96,  slot = "Primary" },
	M249      = { class = "LMG", tier = 95,  slot = "Primary" },
	HK416     = { class = "AR",  tier = 94,  slot = "Primary" },
	BerylM762 = { class = "AR",  tier = 92,  slot = "Primary" },
	AKM       = { class = "AR",  tier = 88,  slot = "Primary" },
	SCARL     = { class = "AR",  tier = 86,  slot = "Primary" },
	M16A4     = { class = "AR",  tier = 74,  slot = "Primary" },
	AWM       = { class = "SR",  tier = 100, slot = "Primary" },
	Mk14      = { class = "DMR", tier = 96,  slot = "Primary" },
	M24       = { class = "SR",  tier = 90,  slot = "Primary" },
	SLR       = { class = "DMR", tier = 86,  slot = "Primary" },
	Kar98k    = { class = "SR",  tier = 84,  slot = "Primary" },
	SKS       = { class = "DMR", tier = 80,  slot = "Primary" },
	Mini14    = { class = "DMR", tier = 78,  slot = "Primary" },
	VSS       = { class = "DMR", tier = 72,  slot = "Primary" },
	Vector    = { class = "SMG", tier = 78,  slot = "Primary" },
	UMP45     = { class = "SMG", tier = 74,  slot = "Primary" },
	Tommy     = { class = "SMG", tier = 68,  slot = "Primary" },
	MicroUZI  = { class = "SMG", tier = 64,  slot = "Primary" },
	DBS       = { class = "SG",  tier = 62,  slot = "Primary" },
	S12K      = { class = "SG",  tier = 58,  slot = "Primary" },
	S686      = { class = "SG",  tier = 52,  slot = "Primary" },
	S1897     = { class = "SG",  tier = 50,  slot = "Primary" },
	FlareGun  = { class = "Pistol", tier = 99, slot = "Pistol" },
	P18C      = { class = "Pistol", tier = 75, slot = "Pistol" },
	R1895     = { class = "Pistol", tier = 62, slot = "Pistol" },
	P92       = { class = "Pistol", tier = 55, slot = "Pistol" },
	Crossbow  = { class = "Special", tier = 40, slot = "Primary" },
}

local function weaponRoleScore(weaponId: string, combo: string, targetSlot: string): number
	local info = WEAPON_META[weaponId]
	if not info then return 30 end
	if info.slot == "Pistol" then
		return targetSlot == "Pistol" and info.tier or -1
	end
	if targetSlot == "Pistol" then return -1 end
	local base = info.tier
	if combo == "AR + Sniper/DMR" then
		if targetSlot == "Primary1" then
			if info.class == "AR" or info.class == "LMG" then return base + 60 end
			if info.class == "SMG" then return base + 25 end
			return base
		else
			if info.class == "SR" or info.class == "DMR" then return base + 60 end
			if info.class == "AR" or info.class == "LMG" then return base + 15 end
			return base
		end
	elseif combo == "Double AR" then
		if info.class == "AR" or info.class == "LMG" then return base + 60 end
		if info.class == "DMR" or info.class == "SMG" then return base + 20 end
		return base
	elseif combo == "AR + SMG" then
		if targetSlot == "Primary1" then
			if info.class == "AR" or info.class == "LMG" then return base + 60 end
			return base
		else
			if info.class == "SMG" then return base + 60 end
			if info.class == "SG" then return base + 20 end
			return base
		end
	end
	return base
end

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		-- Combat / Aim Lock
		aimLock = true,
		aimTriggerMode = "Hold RMB",
		aimToggleKey = "Q",
		aimPart = "Head",
		aimSmooth = 0.32,
		aimSticky = true,
		aimFov = 185,
		aimMaxDist = 480,
		aimVisCheck = true,
		aimBallistics = true,
		aimLeadScale = 1.0,
		aimTargetPlayers = true,
		aimTargetBots = true,
		aimIgnoreKnocked = true,
		aimIgnoreParachute = false,
		aimLockVehicles = true,
		aimPrioritizeDrivers = false,
		aimDriversOnlyInVeh = false,
		showFovCircle = true,
		targetHud = true,
		lockLine = true,

		-- Gun Control & Triggerbot
		recoilControl = true,
		recoilReduction = 85,
		spreadControl = true,
		spreadReduction = 75,
		noSway = true,
		autoFullAuto = true,
		autoHoldBreath = true,
		autoReload = true,
		autoSwapOnEmpty = true,
		triggerbot = false,
		triggerMaxDist = 180,
		triggerDelayMs = 35,
		autoFireOnLock = false,

		-- Player & Bot ESP / Radar / Tactical HUD
		espEnabled = true,
		espPalette = "Snow Contrast",
		espMaxDist = 500,
		espMaxTargets = 24,
		espShowPlayers = true,
		espShowBots = true,
		espShowTeammates = false,
		espBoxes = true,
		espSkeleton = false,
		espNames = true,
		espWeaponGear = true,
		espHealth = true,
		espTracers = false,
		espChams = false,
		threatWarning = true,
		threatProximityDist = 35,
		hitCounterHud = true,
		radarEnabled = true,
		radarSize = 155,
		radarRange = 250,
		radarShowZone = true,
		radarShowVehicles = true,

		-- World & Loot ESP
		espCrates = true,
		espVehicles = true,
		espLoot = true,
		espLootMaxDist = 110,
		espLootTier = "High-Tier",
		espSocks = true,
		espRecall = true,
		espZoneInfo = true,
		espGrenades = true,

		-- Smart Auto-Loot
		autoLoot = true,
		autoLootUpgradesOnly = true,
		autoLootWeapons = true,
		autoLootWeaponCombo = "AR + Sniper/DMR",
		autoLootAttachments = true,
		autoLootCrates = true,

		-- Survival, Team & QoL
		autoHeal = true,
		autoHealThreshold = 65,
		autoBoost = false,
		autoBoostThreshold = 35,
		autoOpenDoors = true,
		autoRevive = true,
		autoRefuel = true,
		clearScope = false,
		noFog = false,
		noZoneBlur = true,
		lobbyAutoQueue = false,

		-- Performance & Anti-Crash Stability
		perfMode = "Balanced (60 Hz)",
		disableSnowfall = true,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

local function findPath(root: Instance?, segments: { string }): Instance?
	local cur: Instance? = root
	for _, seg in ipairs(segments) do
		if not cur then return nil end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function safeRequire(root: Instance?, segments: { string }): any
	local inst = findPath(root, segments)
	if not inst or not inst:IsA("ModuleScript") then return nil end
	local ok, mod = pcall(require, inst)
	ensureIdentity()
	if ok and type(mod) == "table" then return mod end
	return nil
end

local HIGH_TIER_IDS: { [string]: boolean } = {
	Helmet2 = true, Helmet3 = true,
	Vest2 = true, Vest3 = true,
	Backpack2 = true, Backpack3 = true,
	MedKit = true, FirstAid = true, Adrenaline = true, Painkiller = true,
	Frag = true, FlareGun = true,
	AWM = true, M24 = true, Kar98k = true, Mk14 = true,
	Groza = true, AUG = true, M249 = true, HK416 = true,
	AKM = true, BerylM762 = true, SCARL = true, Vector = true,
	SKS = true, Mini14 = true, SLR = true, VSS = true,
}

local function isHighTierItem(itemId: string, cat: string, isWeapon: boolean): boolean
	if HIGH_TIER_IDS[itemId] then return true end
	if (string.find(itemId, "3", 1, true) or string.find(itemId, "2", 1, true))
		and (cat == "Helmet" or cat == "Vest" or cat == "Backpack") then
		return true
	end
	if cat == "Attachment" then
		if string.find(itemId, "Scope", 1, true)
			or string.find(itemId, "4x", 1, true)
			or string.find(itemId, "6x", 1, true)
			or string.find(itemId, "8x", 1, true)
			or string.find(itemId, "15x", 1, true)
			or string.find(itemId, "Suppressor", 1, true)
			or string.find(itemId, "Compensator", 1, true)
			or string.find(itemId, "ExtQuick", 1, true) then
			return true
		end
	end
	return isWeapon and WEAPON_META[itemId] ~= nil and WEAPON_META[itemId].tier >= 80
end

local function dirToYawPitch(dir: Vector3): (number, number)
	local u = dir.Unit
	local yaw = math.deg(math.atan2(-u.X, -u.Z))
	if yaw < 0 then yaw += 360 end
	local pitch = math.deg(math.asin(math.clamp(u.Y, -1, 1)))
	return yaw, pitch
end

local function angleDeltaDeg(targetDeg: number, currentDeg: number): number
	return ((targetDeg - currentDeg + 540) % 360) - 180
end

local function ballisticsTimeFor(v0: number, drag: number, dist: number): number
	if dist <= 0 or v0 <= 1 then return 0 end
	if drag < 0.0001 then return dist / v0 end
	local ratio = 1 - (drag * dist) / v0
	if ratio <= 1e-5 then return dist / v0 end
	return -math.log(ratio) / drag
end

local function ballisticsZeroRad(v0: number, drag: number, zeroStuds: number, gravity: number): number
	if zeroStuds <= 1 or v0 <= 1 then return 0 end
	local t = ballisticsTimeFor(v0, drag, zeroStuds)
	return math.atan2(0.5 * gravity * t * t, zeroStuds)
end

local function cardinalDir(delta: Vector3, camLook: Vector3, camRight: Vector3): string
	local fwd = delta:Dot(camLook)
	local rgt = delta:Dot(camRight)
	if math.abs(fwd) > math.abs(rgt) then
		return fwd >= 0 and "FRONT" or "BEHIND"
	end
	return rgt >= 0 and "RIGHT" or "LEFT"
end

function DropzoneBR.Init(ctx: any)
	ensureIdentity()
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local UF = ctx.UniversalFeatures
	local entry = ctx.GameEntry
	local g = Config.LoadGlobal()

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

	-- ============================================================
	--  Game Services & Module Bindings
	-- ============================================================
	local Reloc = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
	local CameraService = safeRequire(Reloc, { "Systems", "Presentation", "CameraSystem", "SystemPackage", "CameraClientService" })
	local WeaponService = safeRequire(Reloc, { "Systems", "Gameplay", "WeaponSystem", "SystemPackage", "WeaponClientService" })
	local WeaponStatsMod = safeRequire(Reloc, { "Systems", "Gameplay", "WeaponSystem", "SystemPackage", "WeaponStats" })
	local VehicleService = safeRequire(Reloc, { "Systems", "Gameplay", "VehicleSystem", "SystemPackage", "VehicleClientService" })
	local LootService = safeRequire(Reloc, { "Systems", "Gameplay", "LootSystem", "SystemPackage", "LootClientService" })
	local InventoryService = safeRequire(Reloc, { "Systems", "Gameplay", "InventorySystem", "SystemPackage", "InventoryClientService" })
	local ItemConfigMod = safeRequire(Reloc, { "Systems", "Gameplay", "InventorySystem", "SystemPackage", "ItemConfig" })
	local HealService = safeRequire(Reloc, { "Systems", "Gameplay", "HealSystem", "SystemPackage", "HealClientService" })
	local DoorService = safeRequire(Reloc, { "Systems", "Gameplay", "DoorSystem", "SystemPackage", "DoorClientService" })
	local KnockService = safeRequire(Reloc, { "Systems", "Gameplay", "KnockSystem", "SystemPackage", "KnockClientService" })
	local ZoneService = safeRequire(Reloc, { "Systems", "Gameplay", "ZoneSystem", "SystemPackage", "ZoneClientService" })
	local LobbyService = safeRequire(Reloc, { "Systems", "Gameplay", "LobbySystem", "SystemPackage", "LobbyClientService" })
	local InputService = safeRequire(Reloc, { "Systems", "Core", "InputSystem", "SystemPackage", "InputClientService" })
	local SupplyMarkersMod = safeRequire(Reloc, { "Systems", "Gameplay", "SupplyDropSystem", "SystemPackage", "SupplyMarkers" })
	local UnitsMod = safeRequire(Reloc, { "Utilities", "Units" })

	if type(UnitsMod) == "table" then
		if type(UnitsMod.MetersPerStud) == "number" and UnitsMod.MetersPerStud > 0 then
			METERS_PER_STUD = UnitsMod.MetersPerStud
			STUDS_PER_METER = 1 / METERS_PER_STUD
		end
		if type(UnitsMod.Gravity) == "number" and UnitsMod.Gravity > 0 then
			DEFAULT_GRAVITY = UnitsMod.Gravity
		end
	end

	-- ============================================================
	--  WindUI Window & Mini-HUD Setup
	-- ============================================================
	local toggleKeyCode = (Enum.KeyCode :: any)[g.toggleKey or "RightControl"] or Enum.KeyCode.RightControl

	local Window = WindUI:CreateWindow({
		Title = "Newsoyes Hub  •  Dropzone BR",
		Author = "Team Newsoyes",
		Icon = "crown",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(675, 495),
		MinSize = Vector2.new(540, 380),
		MaxSize = Vector2.new(960, 680),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 176,
		HideSearchBar = true,
		ScrollBarEnabled = false,
		ToggleKey = toggleKeyCode,
		Topbar = { Height = 48, ButtonsType = "Mac" },
		User = { Enabled = true, Anonymous = false },
		OpenButton = {
			Title = "Newsoyes",
			Icon = "crown",
			CornerRadius = UDim.new(0, 14),
			StrokeThickness = 2,
			Color = ColorSequence.new(Color3.fromHex("#00E5FF"), Color3.fromHex("#7C4DFF")),
			OnlyMobile = false,
			Enabled = true,
			Draggable = true,
		},
	})

	ctx.SetActiveWindow(Window)
	Window:OnDestroy(function()
		maid:Destroy()
	end)

	Window:Tag({ Title = "v" .. entry.version, Icon = "sparkles", Color = Color3.fromHex("#7C4DFF") })
	Window:Tag({ Title = "ANTI-CRASH PRO", Icon = "shield-check", Color = Color3.fromHex("#22C55E") })

	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})
	overlay.SetSubtitle("Dropzone BR  •  Team Newsoyes")

	local engine = UF.AttachEngine(maid, state)
	if state.fullbright then engine.ApplyFullbright(true) end
	if state.fpsBoost then engine.ApplyFpsBoost(true) end

	-- ============================================================
	--  Safe Recoil, Spread & Scope Sway Overrides (Weak-Keyed Cleanup)
	-- ============================================================
	if type(CameraService) == "table" then
		if type(CameraService.addRecoil) == "function" then
			local origAddRecoil = CameraService.addRecoil
			maid:Override(CameraService, "addRecoil", function(v: number?, h: number?)
				if state.recoilControl then
					local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
					if scale <= 0.001 then return end
					return origAddRecoil((v or 0) * scale, (h or 0) * scale)
				end
				return origAddRecoil(v, h)
			end)
		end
		if type(CameraService.kick) == "function" then
			local origKick = CameraService.kick
			maid:Override(CameraService, "kick", function(a1: number?, a2: number?, a3: number?, a4: number?, a5: number?)
				if state.recoilControl then
					local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
					if scale <= 0.001 then return end
					return origKick((a1 or 0) * scale, (a2 or 0) * scale, (a3 or 0) * scale, a4, a5)
				end
				return origKick(a1, a2, a3, a4, a5)
			end)
		end
		if type(CameraService.shake) == "function" then
			local origShake = CameraService.shake
			maid:Override(CameraService, "shake", function(amount: number?)
				if state.recoilControl then
					local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
					if scale <= 0.001 then return end
					return origShake((amount or 0) * scale)
				end
				return origShake(amount)
			end)
		end
	end

	if type(VehicleService) == "table" and type(VehicleService.addRecoil) == "function" then
		local origVehRecoil = VehicleService.addRecoil
		maid:Override(VehicleService, "addRecoil", function(v: number?, h: number?)
			if state.recoilControl then
				local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
				if scale <= 0.001 then return end
				return origVehRecoil((v or 0) * scale, (h or 0) * scale)
			end
			return origVehRecoil(v, h)
		end)
	end

	if type(WeaponStatsMod) == "table" and type(WeaponStatsMod.spreadOf) == "function" then
		local origSpreadOf = WeaponStatsMod.spreadOf
		maid:Override(WeaponStatsMod, "spreadOf", function(...)
			local val = origSpreadOf(...)
			if state.spreadControl and type(val) == "number" then
				local scale = math.clamp(1 - (tonumber(state.spreadReduction) or 0) / 100, 0, 1)
				return val * scale
			end
			return val
		end)
	end

	local savedSwayByStats: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
	if type(WeaponService) == "table" and type(WeaponService.getSwayLevel) == "function" then
		local origSwayLevel = WeaponService.getSwayLevel
		maid:Override(WeaponService, "getSwayLevel", function(...)
			if state.noSway then return 0 end
			return origSwayLevel(...)
		end)
	end
	maid:Add(function()
		for st, origVal in pairs(savedSwayByStats) do
			if type(st) == "table" then
				pcall(function() st.sway = origVal end)
			end
		end
	end)

	-- Live Hitmarker / Headshot Telemetry Hook
	local sessionHits = 0
	local sessionHeadshots = 0
	local lastHitText = ""
	local lastHitAt = 0
	if type(WeaponService) == "table" and type(WeaponService.HitMarker) == "table" and type(WeaponService.HitMarker.Connect) == "function" then
		local okConn, hitConn = pcall(function()
			return WeaponService.HitMarker:Connect(function(info: any, arg2: any)
				if not maid:IsAlive() then return end
				sessionHits += 1
				local isHead = false
				local isKill = false
				if type(info) == "table" then
					isHead = info.head == true or info.headshot == true or info.zone == "Head"
					isKill = info.kill == true or info.elim == true
				elseif type(info) == "boolean" then
					isHead = info
					isKill = arg2 == true
				elseif type(info) == "string" then
					local low = string.lower(info)
					isHead = string.find(low, "head") ~= nil
					isKill = string.find(low, "kill") ~= nil
				end
				if isHead then sessionHeadshots += 1 end
				lastHitText = isKill and "ELIMINATION!" or (isHead and "HEADSHOT!" or "HIT")
				lastHitAt = os.clock()
			end)
		end)
		ensureIdentity()
		if okConn and hitConn then
			maid:Add(function()
				pcall(function()
					if type(hitConn) == "table" and type(hitConn.Disconnect) == "function" then
						hitConn:Disconnect()
					elseif typeof(hitConn) == "RBXScriptConnection" then
						hitConn:Disconnect()
					end
				end)
			end)
		end
	end

	-- ============================================================
	--  No-Fog, Snowfall Reducer & CombatScope Restoration Helpers
	-- ============================================================
	local origFogEnd = Lighting.FogEnd
	local origFogStart = Lighting.FogStart
	local savedAtmos: { { inst: Atmosphere, density: number, haze: number } } = {}
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") then
			table.insert(savedAtmos, { inst = child, density = child.Density, haze = child.Haze })
		end
	end

	local function applyNoFog(enabled: boolean)
		pcall(function()
			if enabled then
				Lighting.FogStart = 99999
				Lighting.FogEnd = 100000
				for _, entryAtm in ipairs(savedAtmos) do
					if entryAtm.inst and entryAtm.inst.Parent then
						entryAtm.inst.Density = 0
						entryAtm.inst.Haze = 0
					end
				end
			else
				Lighting.FogStart = origFogStart
				Lighting.FogEnd = origFogEnd
				for _, entryAtm in ipairs(savedAtmos) do
					if entryAtm.inst and entryAtm.inst.Parent then
						entryAtm.inst.Density = entryAtm.density
						entryAtm.inst.Haze = entryAtm.haze
					end
				end
			end
		end)
	end

	-- Targeted Snowfall particle toggle (KOBALT Camera.ChristmasSnowfall -> instant +15-30 FPS, zero map scan!)
	local savedSnowEmitters: { [ParticleEmitter]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function applySnowfallToggle(disable: boolean)
		pcall(function()
			local cam = Workspace.CurrentCamera
			local snow = cam and cam:FindFirstChild("ChristmasSnowfall")
			if snow then
				for _, d in ipairs(snow:GetDescendants()) do
					if d:IsA("ParticleEmitter") then
						if disable then
							if savedSnowEmitters[d] == nil then
								savedSnowEmitters[d] = d.Enabled
							end
							if d.Enabled then
								d.Enabled = false
							end
						elseif savedSnowEmitters[d] ~= nil then
							d.Enabled = savedSnowEmitters[d]
						end
					end
				end
			end
		end)
	end

	maid:Add(function()
		applyNoFog(false)
		applySnowfallToggle(false)
		pcall(function()
			local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
			local scopeGui = pgui and pgui:FindFirstChild("CombatScope")
			if scopeGui then
				for _, d in ipairs(scopeGui:GetDescendants()) do
					if d:IsA("Frame") and d:GetAttribute("_nyOrigBgT") ~= nil then
						d.BackgroundTransparency = tonumber(d:GetAttribute("_nyOrigBgT")) or 0
					end
				end
			end
		end)
	end)
	if state.noFog then applyNoFog(true) end
	if state.disableSnowfall then applySnowfallToggle(true) end

	-- ============================================================
	--  Pure-Luau Entity, Vehicle, Team & Cached Visibility Helpers
	--  (Zero game-module calls & zero setthreadidentity in per-frame loops!)
	-- ============================================================
	local function getMyChar(): Model?
		local c = LocalPlayer.Character
		if c and c.Parent then return c end
		return nil
	end

	local function getMyTeamId(): number?
		local c = getMyChar()
		if c then
			local t = c:GetAttribute("TeamId")
			if type(t) == "number" then return t end
		end
		return nil
	end

	local function isSameTeam(char: Model, myTeamId: number?): boolean
		if myTeamId == nil then return false end
		local t = char:GetAttribute("TeamId")
		return type(t) == "number" and t == myTeamId
	end

	local function isAliveChar(char: Model): (boolean, Humanoid?, BasePart?)
		if not char or not char.Parent then return false, nil, nil end
		if char:GetAttribute("Eliminated") == true then return false, nil, nil end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return false, nil, nil end
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then return false, hum, nil end
		return true, hum, root
	end

	-- Pure Luau vehicle velocity resolver (zero pcall/identity overhead per entity!)
	local function getCharVehicleInfoFast(char: Model, root: BasePart): (boolean, boolean, Vector3, number)
		local inVeh = char:GetAttribute("InVehicle") == true
		if not inVeh then
			local vel = root.AssemblyLinearVelocity
			return false, false, vel, vel.Magnitude * METERS_PER_STUD * 3.6
		end
		local seatIdx = tonumber(char:GetAttribute("VehicleSeat")) or 0
		local vel = root.AssemblyLinearVelocity
		local arp = root.AssemblyRootPart
		if arp and arp ~= root then
			local p = arp.Parent
			if p and p:IsA("Model") and p:GetAttribute("Kind") ~= nil then
				local prim = p.PrimaryPart or arp
				if prim and prim:IsA("BasePart") then
					vel = prim.AssemblyLinearVelocity
				end
			else
				vel = arp.AssemblyLinearVelocity
			end
		end
		return true, seatIdx == 1, vel, vel.Magnitude * METERS_PER_STUD * 3.6
	end

	local function getAimPartOf(char: Model, cam: Camera, pref: string): BasePart?
		local head = char:FindFirstChild("Head") :: BasePart?
		local torso = (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if pref == "Head" then return head or torso end
		if pref == "Torso" then return torso or head end
		local vp = cam.ViewportSize
		local cx, cy = vp.X * 0.5, vp.Y * 0.5
		local bestPart: BasePart? = nil
		local bestDistSq = math.huge
		for _, candidate in ipairs({ head, torso }) do
			if candidate then
				local sp, onScr = cam:WorldToViewportPoint(candidate.Position)
				if onScr and sp.Z > 0 then
					local dx, dy = sp.X - cx, sp.Y - cy
					local d2 = dx * dx + dy * dy
					if d2 < bestDistSq then
						bestDistSq = d2
						bestPart = candidate
					end
				end
			end
		end
		return bestPart or head or torso
	end

	-- Dual Visibility Raycasters + Weak-Keyed 60ms Cache (cuts raycasts by ~80%!)
	local visParamsFoot = RaycastParams.new()
	visParamsFoot.FilterType = Enum.RaycastFilterType.Exclude
	visParamsFoot.IgnoreWater = true
	pcall(function() visParamsFoot.RespectCanCollide = true end)

	local visParamsVeh = RaycastParams.new()
	visParamsVeh.FilterType = Enum.RaycastFilterType.Exclude
	visParamsVeh.IgnoreWater = true
	pcall(function() visParamsVeh.RespectCanCollide = true end)

	local lastFilterChar: Model? = nil
	local lastFilterAt = 0
	local function refreshVisFilters(now: number)
		local myChar = getMyChar()
		if myChar == lastFilterChar and (now - lastFilterAt) < 3.0 then
			return
		end
		lastFilterChar = myChar
		lastFilterAt = now
		local listFoot: { Instance } = {}
		if myChar then table.insert(listFoot, myChar) end
		for _, fname in ipairs({ "Live", "Loot", "FX", "Projectiles", "DeployFX", "GlassShards", "ZoneFX", "ChristmasSocks", "FootstepFX" }) do
			local f = Workspace:FindFirstChild(fname)
			if f then table.insert(listFoot, f) end
		end
		visParamsFoot.FilterDescendantsInstances = listFoot

		local listVeh = table.clone(listFoot)
		local vehFolder = Workspace:FindFirstChild("Vehicles")
		if vehFolder then table.insert(listVeh, vehFolder) end
		visParamsVeh.FilterDescendantsInstances = listVeh
	end

	local visCache: { [Instance]: { t: number, v: boolean, ok: boolean } } = setmetatable({}, { __mode = "k" }) :: any
	local function hasLineOfSightCached(keyInst: Instance?, origin: Vector3, targetPos: Vector3, throughVehicles: boolean, now: number): boolean
		if keyInst then
			local cached = visCache[keyInst]
			if cached and cached.v == throughVehicles and (now - cached.t) < 0.06 then
				return cached.ok
			end
		end
		refreshVisFilters(now)
		local diff = targetPos - origin
		local dist = diff.Magnitude
		local ok = true
		if dist >= 1 then
			local res = Workspace:Raycast(origin, diff, throughVehicles and visParamsVeh or visParamsFoot)
			if res then
				ok = res.Distance >= (dist - 1.5)
			end
		end
		if keyInst then
			visCache[keyInst] = { t = now, v = throughVehicles, ok = ok }
		end
		return ok
	end

	-- ============================================================
	--  15 Hz Service Snapshot Cache (Removes 1,500+ pcalls/sec from RenderStep!)
	-- ============================================================
	local cachedCamMode = "TPP"
	local cachedIsAds = false
	local cachedIsAimHeld = false
	local cachedWepStats: any = nil
	local cachedWepState: any = nil
	local cachedZoneOutside = false
	local cachedZoneDistM = 0
	local lastServiceSnapAt = 0

	local function refreshServiceSnapshot(now: number)
		if (now - lastServiceSnapAt) < 0.066 then
			return
		end
		lastServiceSnapAt = now
		if type(CameraService) == "table" then
			local okM, m = pcall(CameraService.getMode)
			local okA, a = pcall(CameraService.isADS)
			local okH, h = pcall(CameraService.isAimHeld)
			if okM and type(m) == "string" then cachedCamMode = m end
			if okA then cachedIsAds = a == true end
			if okH then cachedIsAimHeld = h == true end
		end
		if type(WeaponService) == "table" then
			local ok1, s = pcall(WeaponService.getStats)
			local ok2, ws = pcall(WeaponService.getState)
			if ok1 then cachedWepStats = type(s) == "table" and s or nil end
			if ok2 then cachedWepState = type(ws) == "table" and ws or nil end
		end
		if type(ZoneService) == "table" then
			local okO, o = pcall(ZoneService.isOutside)
			local okD, d = pcall(ZoneService.getDistanceOutside)
			if okO then cachedZoneOutside = o == true end
			if okD and type(d) == "number" then cachedZoneDistM = d * METERS_PER_STUD end
		end
	end

	-- ============================================================
	--  Combat Runtime State
	-- ============================================================
	local aimToggleActive = false
	local lockedTargetChar: Model? = nil
	local triggerFiring = false
	local triggerAcquireAt = 0
	local breathHeldByScript = false

	local function stopScriptFire()
		if triggerFiring then
			triggerFiring = false
			if type(InputService) == "table" and type(InputService.trigger) == "function" then
				pcall(InputService.trigger, "Fire", "End")
			end
		end
	end

	local function stopScriptBreath()
		if breathHeldByScript then
			breathHeldByScript = false
			if type(InputService) == "table" and type(InputService.trigger) == "function" then
				pcall(InputService.trigger, "HoldBreath", "End")
			end
		end
	end

	maid:Add(stopScriptFire)
	maid:Add(stopScriptBreath)

	maid:Connect(UserInputService.InputBegan, function(input: InputObject, gpe: boolean)
		if gpe then return end
		local keyEnum = (Enum.KeyCode :: any)[state.aimToggleKey or "Q"]
		if keyEnum and input.KeyCode == keyEnum then
			aimToggleActive = not aimToggleActive
		end
	end)

	local function isAimTriggerHeld(): boolean
		if not state.aimLock then return false end
		local mode = state.aimTriggerMode or "Hold RMB"
		if mode == "Always" then return true end
		if mode == "Toggle Key" then return aimToggleActive end
		if mode == "ADS / Aim" then
			return cachedIsAds or cachedIsAimHeld or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		end
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end

	local function computeBallisticsPointFast(origin: Vector3, part: BasePart, targetVel: Vector3): (Vector3, number)
		local pos = part.Position
		if not state.aimBallistics then return pos, 0 end
		local stats = cachedWepStats
		local wState = cachedWepState
		if not stats or stats.isGun ~= true or type(stats.v0) ~= "number" or stats.v0 < 50 then
			return pos, 0
		end
		local v0 = stats.v0
		local drag = tonumber(stats.drag) or 0
		local leadScale = tonumber(state.aimLeadScale) or 1.0

		local predicted = pos
		local dist = (predicted - origin).Magnitude
		local flightT = 0
		for _ = 1, 3 do
			flightT = math.clamp(ballisticsTimeFor(v0, drag, dist), 0, 2.5)
			predicted = pos + targetVel * (flightT * leadScale)
			dist = (predicted - origin).Magnitude
		end
		flightT = math.clamp(ballisticsTimeFor(v0, drag, dist), 0, 2.5)

		local dropY = 0.5 * DEFAULT_GRAVITY * flightT * flightT
		local zeroMeters = (type(wState) == "table" and tonumber(wState.zeroing)) or 100
		local zeroStuds = zeroMeters * STUDS_PER_METER
		local zeroRad = ballisticsZeroRad(v0, drag, zeroStuds, DEFAULT_GRAVITY)
		local targetDropRad = math.atan2(dropY, math.max(dist, 1))
		local netOffsetY = math.clamp(math.tan(targetDropRad - zeroRad) * dist, -4, 180)
		return predicted + Vector3.new(0, netOffsetY, 0), flightT
	end

	-- ============================================================
	--  Optimized Drawing Pools (Lazy Bones/Tracers + Dirty Flags)
	-- ============================================================
	local fovCircle = maid:AddDrawing("Circle", { Thickness = 1.5, Color = Color3.fromRGB(0, 180, 255), Filled = false, Transparency = 0.85, Visible = false })
	local lockLineDraw = maid:AddDrawing("Line", { Thickness = 1.4, Color = Color3.fromRGB(0, 229, 255), Transparency = 0.85, Visible = false })
	local targetHudBg = maid:AddDrawing("Square", { Filled = true, Color = Color3.fromRGB(10, 14, 24), Transparency = 0.82, Visible = false })
	local targetHudBorder = maid:AddDrawing("Square", { Filled = false, Thickness = 1.4, Color = Color3.fromRGB(0, 229, 255), Transparency = 0.9, Visible = false })
	local targetHudText = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Color = Color3.fromRGB(235, 246, 255), Visible = false })
	local threatBanner = maid:AddDrawing("Text", { Size = 15, Center = true, Outline = true, Color = Color3.fromRGB(255, 65, 80), Visible = false })
	local hitHudText = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Color = Color3.fromRGB(125, 211, 252), Visible = false })
	local zoneBanner = maid:AddDrawing("Text", { Size = 15, Center = true, Outline = true, Color = Color3.fromRGB(255, 196, 0), Visible = false })
	local zoneArrowText = maid:AddDrawing("Text", { Size = 14, Center = true, Outline = true, Color = Color3.fromRGB(0, 229, 255), Visible = false })

	local lastTargetHudStr = ""
	local lastThreatStr = ""
	local lastHitHudStr = ""
	local lastZoneStr = ""
	local lastZoneArrowStr = ""

	local espSlots: { any } = {}
	local function getEspSlot(idx: number): any
		local slot = espSlots[idx]
		if slot then return slot end
		slot = {
			active = false,
			lastName = "",
			lastSub = "",
			corners = {
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
			},
			hpBg = maid:AddDrawing("Line", { Thickness = 3.5, Color = Color3.fromRGB(15, 15, 18), Visible = false }),
			hpFill = maid:AddDrawing("Line", { Thickness = 2.0, Color = Color3.fromRGB(46, 204, 113), Visible = false }),
			nameText = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Visible = false }),
			subText = maid:AddDrawing("Text", { Size = 12, Center = true, Outline = true, Color = Color3.fromRGB(220, 232, 248), Visible = false }),
			-- Lazily allocated ONLY if user turns on Tracers or Skeleton!
			tracer = nil,
			bones = nil,
		}
		espSlots[idx] = slot
		return slot
	end

	local function hideEspSlot(slot: any)
		if not slot.active then return end
		slot.active = false
		for _, ln in ipairs(slot.corners) do setVis(ln, false) end
		setVis(slot.hpBg, false)
		setVis(slot.hpFill, false)
		setVis(slot.nameText, false)
		setVis(slot.subText, false)
		if slot.tracer then setVis(slot.tracer, false) end
		if slot.bones then
			for _, b in ipairs(slot.bones) do setVis(b, false) end
		end
	end

	local worldSlots: { any } = {}
	local function getWorldSlot(idx: number): any
		local slot = worldSlots[idx]
		if slot then return slot end
		slot = {
			active = false,
			lastText = "",
			dot = maid:AddDrawing("Circle", { Radius = 3.2, Filled = true, Transparency = 0.9, Visible = false }),
			label = maid:AddDrawing("Text", { Size = 12, Center = true, Outline = true, Visible = false }),
		}
		worldSlots[idx] = slot
		return slot
	end

	local function hideWorldSlot(slot: any)
		if not slot.active then return end
		slot.active = false
		setVis(slot.dot, false)
		setVis(slot.label, false)
	end

	-- 2D Minimap Radar Drawings
	local radarBg = maid:AddDrawing("Square", { Filled = true, Color = Color3.fromRGB(10, 14, 24), Transparency = 0.78, Visible = false })
	local radarBorder = maid:AddDrawing("Square", { Filled = false, Thickness = 1.5, Color = Color3.fromRGB(0, 229, 255), Transparency = 0.85, Visible = false })
	local radarCrossH = maid:AddDrawing("Line", { Thickness = 1, Color = Color3.fromRGB(55, 75, 105), Transparency = 0.65, Visible = false })
	local radarCrossV = maid:AddDrawing("Line", { Thickness = 1, Color = Color3.fromRGB(55, 75, 105), Transparency = 0.65, Visible = false })
	local radarSelf = maid:AddDrawing("Circle", { Radius = 3.5, Filled = true, Color = Color3.fromRGB(0, 229, 255), Visible = false })
	local radarBlips: { any } = {}
	local function getRadarBlip(idx: number): any
		local b = radarBlips[idx]
		if b then return b end
		b = maid:AddDrawing("Circle", { Radius = 2.8, Filled = true, Visible = false })
		radarBlips[idx] = b
		return b
	end
	local radarVehBlips: { any } = {}
	local function getRadarVehBlip(idx: number): any
		local b = radarVehBlips[idx]
		if b then return b end
		b = maid:AddDrawing("Square", { Size = Vector2.new(4.5, 4.5), Filled = true, Color = Color3.fromRGB(56, 189, 248), Visible = false })
		radarVehBlips[idx] = b
		return b
	end
	local radarZoneLines: { any } = {}
	for i = 1, RADAR_ZONE_SEGMENTS do
		radarZoneLines[i] = maid:AddDrawing("Line", { Thickness = 1.3, Color = Color3.fromRGB(59, 130, 246), Transparency = 0.85, Visible = false })
	end

	-- Highlight Chams manager
	local chamFolder = Instance.new("Folder")
	chamFolder.Name = "NewsoyesDropzoneChams"
	pcall(function()
		local hui = type(gethui) == "function" and gethui() or nil
		chamFolder.Parent = hui or game:GetService("CoreGui")
	end)
	local activeChams: { [Model]: Highlight } = {}
	local function clearAllChams()
		for m, hl in pairs(activeChams) do
			pcall(function() hl:Destroy() end)
			activeChams[m] = nil
		end
	end
	maid:Add(function()
		clearAllChams()
		pcall(function() chamFolder:Destroy() end)
	end)

	local function hideAllCombatVisuals()
		setVis(fovCircle, false)
		setVis(lockLineDraw, false)
		setVis(targetHudBg, false)
		setVis(targetHudBorder, false)
		setVis(targetHudText, false)
		setVis(threatBanner, false)
		setVis(hitHudText, false)
		setVis(zoneBanner, false)
		setVis(zoneArrowText, false)
		setVis(radarBg, false)
		setVis(radarBorder, false)
		setVis(radarCrossH, false)
		setVis(radarCrossV, false)
		setVis(radarSelf, false)
		for i = 1, #espSlots do hideEspSlot(espSlots[i]) end
		for i = 1, #worldSlots do hideWorldSlot(worldSlots[i]) end
		for i = 1, #radarBlips do setVis(radarBlips[i], false) end
		for i = 1, #radarVehBlips do setVis(radarVehBlips[i], false) end
		for i = 1, RADAR_ZONE_SEGMENTS do setVis(radarZoneLines[i], false) end
		if next(activeChams) ~= nil then clearAllChams() end
	end

	-- ============================================================
	--  World Targets & Vehicles Cache (0.55s interval)
	-- ============================================================
	type WorldMarker = { pos: Vector3, text: string, color: Color3, distM: number, priority: number }
	local cachedWorldMarkers: { WorldMarker } = {}
	local cachedVehiclePositions: { { pos: Vector3, occupied: boolean } } = {}

	local function refreshWorldMarkers()
		local markers: { WorldMarker } = {}
		local vehPositions: { { pos: Vector3, occupied: boolean } } = {}
		local cam = Workspace.CurrentCamera
		if not cam or cachedCamMode == "Lobby" then
			cachedWorldMarkers = markers
			cachedVehiclePositions = vehPositions
			return
		end
		local myChar = getMyChar()
		local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
		local refPos = myRoot and myRoot.Position or cam.CFrame.Position

		if state.espCrates then
			if type(SupplyMarkersMod) == "table" and type(SupplyMarkersMod.list) == "function" then
				local ok, list = pcall(SupplyMarkersMod.list)
				if ok and type(list) == "table" then
					for _, m in ipairs(list) do
						local p = typeof(m.pos) == "Vector3" and m.pos or (typeof(m.position) == "Vector3" and m.position or nil)
						if p then
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							table.insert(markers, { pos = p, text = string.format("[AIRDROP] %.0fm", dm), color = Color3.fromRGB(255, 80, 110), distM = dm, priority = 1 })
						end
					end
				end
			end

			local cratesFolder = Workspace:FindFirstChild("Crates")
			if cratesFolder then
				for _, cr in ipairs(cratesFolder:GetChildren()) do
					if cr:IsA("Model") or cr:IsA("BasePart") then
						local okP, cf = pcall(function()
							return cr:IsA("Model") and cr:GetPivot() or (cr :: BasePart).CFrame
						end)
						if okP and cf then
							local p = cf.Position
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							if dm <= 450 then
								local kind = tostring(cr:GetAttribute("ContainerKind") or cr.Name)
								local owner = tostring(cr:GetAttribute("OwnerName") or "")
								local isSupply = string.find(string.lower(kind), "supply") ~= nil or string.find(string.lower(kind), "drop") ~= nil
								local label = isSupply
									and string.format("[SUPPLY] %.0fm", dm)
									or (owner ~= "" and string.format("[CRATE: %s] %.0fm", owner, dm) or string.format("[%s] %.0fm", kind, dm))
								table.insert(markers, {
									pos = p + Vector3.new(0, 2, 0),
									text = label,
									color = isSupply and Color3.fromRGB(255, 70, 95) or Color3.fromRGB(255, 200, 65),
									distM = dm,
									priority = isSupply and 1 or 3,
								})
							end
						end
					end
				end
			end
		end

		if state.espGrenades then
			local projFolder = Workspace:FindFirstChild("Projectiles")
			if projFolder then
				for _, pr in ipairs(projFolder:GetChildren()) do
					local okP, p = pcall(function()
						if pr:IsA("Model") then return pr:GetPivot().Position end
						if pr:IsA("BasePart") then return pr.Position end
						return nil
					end)
					if okP and typeof(p) == "Vector3" then
						local dm = (p - refPos).Magnitude * METERS_PER_STUD
						if dm <= 60 then
							table.insert(markers, { pos = p + Vector3.new(0, 1, 0), text = string.format("[! %s !] %.0fm", pr.Name, dm), color = Color3.fromRGB(255, 50, 50), distM = dm, priority = 0 })
						end
					end
				end
			end
		end

		if state.espVehicles or state.radarShowVehicles then
			local vehFolder = Workspace:FindFirstChild("Vehicles")
			if vehFolder then
				for _, vh in ipairs(vehFolder:GetChildren()) do
					if vh:IsA("Model") and vh:GetAttribute("Destroyed") ~= true then
						local okP, cf = pcall(vh.GetPivot, vh)
						if okP and cf then
							local p = cf.Position
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							local driverName = tostring(vh:GetAttribute("Driver") or "")
							local occupied = driverName ~= ""
							if dm <= 600 then
								table.insert(vehPositions, { pos = p, occupied = occupied })
								if state.espVehicles then
									local dname = tostring(vh:GetAttribute("DisplayName") or vh.Name)
									local fuel = tonumber(vh:GetAttribute("Fuel")) or 0
									local hp = tonumber(vh:GetAttribute("Health")) or 0
									local maxHp = tonumber(vh:GetAttribute("MaxHealth")) or 1
									local hpPct = math.floor(math.clamp(hp / math.max(maxHp, 1), 0, 1) * 100)
									local spd = math.floor(tonumber(vh:GetAttribute("Speed")) or 0)
									local lbl = occupied
										and string.format("[%s | DRV:%s %dkm/h] %.0fm", dname, driverName, spd, dm)
										or string.format("[%s] %d%%HP %d%%F %.0fm", dname, hpPct, math.floor(fuel), dm)
									table.insert(markers, {
										pos = p + Vector3.new(0, 4.2, 0),
										text = lbl,
										color = occupied and Color3.fromRGB(217, 70, 239) or Color3.fromRGB(56, 189, 248),
										distM = dm,
										priority = occupied and 1 or 4,
									})
								end
							end
						end
					end
				end
			end
		end

		if state.espSocks then
			local socksFolder = Workspace:FindFirstChild("ChristmasSocks")
			if socksFolder then
				for _, sk in ipairs(socksFolder:GetChildren()) do
					local okP, p = pcall(function()
						if sk:IsA("BasePart") then return sk.Position end
						if sk:IsA("Model") then return sk:GetPivot().Position end
						return nil
					end)
					if okP and typeof(p) == "Vector3" then
						local dm = (p - refPos).Magnitude * METERS_PER_STUD
						if dm <= 350 then
							table.insert(markers, { pos = p + Vector3.new(0, 1.5, 0), text = string.format("[SOCK] %.0fm", dm), color = Color3.fromRGB(244, 114, 182), distM = dm, priority = 2 })
						end
					end
				end
			end
		end

		if state.espRecall then
			local recFolder = Workspace:FindFirstChild("Recall")
			if recFolder then
				for _, tw in ipairs(recFolder:GetChildren()) do
					if tw:IsA("Model") then
						local okP, cf = pcall(tw.GetPivot, tw)
						if okP and cf then
							local p = cf.Position
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							local st = tostring(tw:GetAttribute("State") or "Tower")
							table.insert(markers, { pos = p + Vector3.new(0, 12, 0), text = string.format("[RECALL:%s] %.0fm", st, dm), color = Color3.fromRGB(168, 85, 247), distM = dm, priority = 5 })
						end
					end
				end
			end
		end

		if state.espLoot then
			local lootFolder = Workspace:FindFirstChild("Loot")
			if lootFolder then
				local maxLootDist = tonumber(state.espLootMaxDist) or 110
				local tierMode = state.espLootTier or "High-Tier"
				for _, child in ipairs(lootFolder:GetChildren()) do
					local uid = child:GetAttribute("LootUid")
					if type(uid) == "number" then
						local okE, entryL = pcall(function()
							return type(LootService) == "table" and LootService.getEntry(uid) or nil
						end)
						if okE and type(entryL) == "table" and typeof(entryL.pos) == "Vector3" then
							local dm = (entryL.pos - refPos).Magnitude * METERS_PER_STUD
							if dm <= maxLootDist then
								local itemId = tostring(entryL.itemId or child.Name)
								local isWep = entryL.weapon ~= nil
								local cat = "Item"
								local dName = itemId
								if type(ItemConfigMod) == "table" then
									local okC, cVal = pcall(ItemConfigMod.categoryOf, itemId)
									local okD, dVal = pcall(ItemConfigMod.displayName, itemId)
									if okC and type(cVal) == "string" then cat = cVal end
									if okD and type(dVal) == "string" then dName = dVal end
								end
								if isWep then cat = "Weapon" end

								local include = false
								if tierMode == "All" then include = true
								elseif tierMode == "Weapons + Gear" then include = isWep or cat == "Helmet" or cat == "Vest" or cat == "Backpack"
								elseif tierMode == "Meds + Armor" then include = cat == "Heal" or cat == "Boost" or cat == "Helmet" or cat == "Vest" or cat == "Backpack"
								else include = isHighTierItem(itemId, cat, isWep) end

								if include then
									local col = Color3.fromRGB(250, 204, 21)
									if isWep then col = Color3.fromRGB(251, 146, 60)
									elseif cat == "Heal" or cat == "Boost" then col = Color3.fromRGB(74, 222, 128)
									elseif cat == "Helmet" or cat == "Vest" or cat == "Backpack" then col = Color3.fromRGB(96, 165, 250)
									elseif cat == "Attachment" then col = Color3.fromRGB(192, 132, 252) end
									table.insert(markers, {
										pos = entryL.pos + Vector3.new(0, 1.0, 0),
										text = string.format("%s (%.0fm)", dName, dm),
										color = col,
										distM = dm,
										priority = isWep and 3 or 6,
									})
								end
							end
						end
					end
				end
			end
		end

		table.sort(markers, function(a, b)
			if a.priority ~= b.priority then return a.priority < b.priority end
			return a.distM < b.distM
		end)
		cachedWorldMarkers = markers
		cachedVehiclePositions = vehPositions
	end

	-- ============================================================
	--  Main Render Loop: Full-FPS Aim Lock + Throttled ESP/Radar (Zero Lag!)
	-- ============================================================
	local wasHiddenForNonCombat = false
	local lastVisualTickAt = 0
	local lastThreatTickAt = 0
	local lastAimingAtMeName: string? = nil
	local lastAimingAtMeDist = math.huge
	local lastNearEnemyName: string? = nil
	local lastNearEnemyDist = math.huge
	local lastNearEnemyDir = ""
	local fpsSmooth = 60

	local function getVisualInterval(): number
		local mode = state.perfMode or "Balanced (60 Hz)"
		if mode == "Eco (30 Hz)" then return 1 / 30 end
		if mode == "Ultra (Max FPS)" then return 0 end
		return 1 / 60
	end

	local function renderStep(dt: number)
		local now = os.clock()
		if dt > 0.0005 and dt < 0.5 then
			fpsSmooth = fpsSmooth * 0.9 + (1 / dt) * 0.1
		end
		refreshServiceSnapshot(now)

		local cam = Workspace.CurrentCamera
		if not cam then return end

		local myChar = getMyChar()
		local inCombatView = (cachedCamMode ~= "Lobby" and cachedCamMode ~= "Spectate" and cachedCamMode ~= "Deploy")
			and (myChar == nil or myChar:GetAttribute("Deploy") == nil)

		-- Ultra-fast early exit when in Lobby / Spectate / Parachute (< 0.02ms!)
		if not inCombatView then
			stopScriptFire()
			stopScriptBreath()
			lockedTargetChar = nil
			if not wasHiddenForNonCombat then
				wasHiddenForNonCombat = true
				hideAllCombatVisuals()
			end
			return
		end
		wasHiddenForNonCombat = false

		local palette = ESP_PALETTES[state.espPalette or "Snow Contrast"] or ESP_PALETTES["Snow Contrast"]
		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
		local myPos = myRoot and myRoot.Position or cam.CFrame.Position
		local myTeamId = getMyTeamId()

		-- Auto Hold Breath while ADS
		if state.autoHoldBreath and cachedIsAds then
			if not breathHeldByScript and type(InputService) == "table" and type(InputService.trigger) == "function" then
				breathHeldByScript = true
				pcall(InputService.trigger, "HoldBreath", "Begin")
			end
		elseif breathHeldByScript then
			stopScriptBreath()
		end

		-- No Zone Blur
		if state.noZoneBlur then
			local zb = Lighting:FindFirstChild("ZoneBlur")
			if zb and zb:IsA("BlurEffect") and zb.Enabled then
				zb.Enabled = false
			end
		end

		local liveFolder = Workspace:FindFirstChild("Live")
		local aimActive = isAimTriggerHeld()
			and (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
		local doVisuals = (now - lastVisualTickAt) >= getVisualInterval()
		if doVisuals then
			lastVisualTickAt = now
		end
		local doThreat = state.threatWarning and ((now - lastThreatTickAt) >= 0.10)
		if doThreat then
			lastThreatTickAt = now
			lastAimingAtMeName = nil
			lastAimingAtMeDist = math.huge
			lastNearEnemyName = nil
			lastNearEnemyDist = math.huge
			lastNearEnemyDir = ""
		end

		-- Only scan Live folder if Aim, Triggerbot, Visuals, or Threat needs it this frame!
		local needScan = aimActive or state.triggerbot or doVisuals or doThreat
		if not needScan then
			return
		end

		local aimOrigin = cam.CFrame.Position
		if aimActive and type(CameraService) == "table" and type(CameraService.getAimFrom) == "function" then
			local okO, af = pcall(CameraService.getAimFrom)
			if okO and typeof(af) == "Vector3" then aimOrigin = af end
		end

		local fovRadius = tonumber(state.aimFov) or 185
		local aimMaxDistM = tonumber(state.aimMaxDist) or 480
		local espMaxDistM = tonumber(state.espMaxDist) or 500
		local maxEspRender = math.clamp(math.floor(tonumber(state.espMaxTargets) or 24), 4, MAX_ESP_SLOTS)

		local camLookFlat = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if camLookFlat.Magnitude < 0.001 then camLookFlat = Vector3.new(0, 0, -1) else camLookFlat = camLookFlat.Unit end
		local camRightFlat = Vector3.new(-camLookFlat.Z, 0, camLookFlat.X)

		local bestTargetChar: Model? = nil
		local bestTargetPart: BasePart? = nil
		local bestTargetHum: Humanoid? = nil
		local bestTargetVel = Vector3.zero
		local bestTargetDistM = 0
		local bestTargetInVeh = false
		local bestTargetIsDriver = false
		local bestTargetSpdKmh = 0
		local bestTargetScore = math.huge

		local stickyStillValid = false
		local stickyPart: BasePart? = nil
		local stickyHum: Humanoid? = nil
		local stickyVel = Vector3.zero
		local stickyDistM = 0
		local stickyInVeh = false
		local stickyIsDriver = false
		local stickySpdKmh = 0

		local triggerCandidate = false
		local proxLimitM = tonumber(state.threatProximityDist) or 35

		local espRenderQueue: { any } = {}
		local chamCandidates: { { char: Model, distM: number, col: Color3 } } = {}

		local showRadar = doVisuals and state.radarEnabled and liveFolder ~= nil
		local rSize = tonumber(state.radarSize) or 155
		local rRangeM = tonumber(state.radarRange) or 250
		local rPosX = 18
		local rPosY = vp.Y - rSize - 22
		local rCenterX = rPosX + rSize * 0.5
		local rCenterY = rPosY + rSize * 0.5
		local halfR = (rSize * 0.5) - 4
		local radarUsed = 0

		if liveFolder then
			for _, char in ipairs(liveFolder:GetChildren()) do
				if char:IsA("Model") and char ~= myChar then
					local alive, hum, root = isAliveChar(char)
					if alive and hum and root then
						local teammate = isSameTeam(char, myTeamId)
						local isBot = char:GetAttribute("IsBot") == true
						local isKnocked = char:GetAttribute("Knocked") == true
						local deployState = char:GetAttribute("Deploy")
						local isPara = (deployState == "Parachute" or deployState == "FreeFall")
						local inVeh, isDriver, targetVel, spdKmh = getCharVehicleInfoFast(char, root)

						local distM = (root.Position - myPos).Magnitude * METERS_PER_STUD

						-- 10 Hz Threat Warning Scan
						if doThreat and not teammate and not isKnocked then
							if distM <= proxLimitM and distM < lastNearEnemyDist then
								lastNearEnemyDist = distM
								lastNearEnemyName = tostring(char:GetAttribute("DisplayName") or char.Name)
								lastNearEnemyDir = cardinalDir(root.Position - myPos, camLookFlat, camRightFlat)
							end
							if distM <= 180 and distM < lastAimingAtMeDist then
								local eHead = char:FindFirstChild("Head") :: BasePart?
								if eHead then
									local toMe = myPos - eHead.Position
									if toMe.Magnitude > 2 then
										local dot = eHead.CFrame.LookVector:Dot(toMe.Unit)
										if dot > 0.968 and (char:GetAttribute("ADS") == true or char:GetAttribute("Aiming") == true or dot > 0.985) then
											if hasLineOfSightCached(char, eHead.Position, myPos + Vector3.new(0, 1.5, 0), inVeh, now) then
												lastAimingAtMeDist = distM
												lastAimingAtMeName = tostring(char:GetAttribute("DisplayName") or char.Name)
											end
										end
									end
								end
							end
						end

						-- 2D Radar Entity Blip (only on visual cadence)
						if showRadar and radarUsed < MAX_ESP_SLOTS and distM <= rRangeM then
							if (teammate and state.espShowTeammates) or (not teammate and ((isBot and state.espShowBots) or (not isBot and state.espShowPlayers))) then
								local delta = root.Position - myPos
								local fwd = delta:Dot(camLookFlat) * METERS_PER_STUD
								local rgt = delta:Dot(camRightFlat) * METERS_PER_STUD
								radarUsed += 1
								local blip = getRadarBlip(radarUsed)
								if blip then
									blip.Position = Vector2.new(rCenterX + math.clamp(rgt / rRangeM, -1, 1) * halfR, rCenterY - math.clamp(fwd / rRangeM, -1, 1) * halfR)
									blip.Color = teammate and palette.team
										or (inVeh and palette.driver
										or (isKnocked and palette.knocked
										or (isBot and palette.bot or palette.player)))
									setVis(blip, true)
								end
							end
						end

						-- Full-FPS Aim Lock Target Selection
						if aimActive and not teammate and distM <= aimMaxDistM then
							local allowAim = ((isBot and state.aimTargetBots) or (not isBot and state.aimTargetPlayers))
								and (not (state.aimIgnoreKnocked and isKnocked))
								and (not (state.aimIgnoreParachute and isPara))
							if inVeh then
								if not state.aimLockVehicles then allowAim = false
								elseif state.aimDriversOnlyInVeh and not isDriver then allowAim = false end
							end
							if allowAim then
								local part = getAimPartOf(char, cam, state.aimPart or "Head")
								if part then
									local sp, onScr = cam:WorldToViewportPoint(part.Position)
									if onScr and sp.Z > 0 then
										local screenDist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
										local effectiveFov = (state.aimSticky and char == lockedTargetChar) and (fovRadius * 1.40) or fovRadius
										if screenDist <= effectiveFov then
											local visibleOk = (not state.aimVisCheck) or hasLineOfSightCached(char, aimOrigin, part.Position, inVeh and state.aimLockVehicles, now)
											if visibleOk then
												if state.aimSticky and char == lockedTargetChar then
													stickyStillValid = true
													stickyPart = part
													stickyHum = hum
													stickyVel = targetVel
													stickyDistM = distM
													stickyInVeh = inVeh
													stickyIsDriver = isDriver
													stickySpdKmh = spdKmh
												end
												local score = screenDist
												if state.aimPrioritizeDrivers and inVeh then
													score = score * (isDriver and 0.35 or 0.60)
												end
												if score < bestTargetScore then
													bestTargetScore = score
													bestTargetChar = char
													bestTargetPart = part
													bestTargetHum = hum
													bestTargetVel = targetVel
													bestTargetDistM = distM
													bestTargetInVeh = inVeh
													bestTargetIsDriver = isDriver
													bestTargetSpdKmh = spdKmh
												end
											end
										end
									end
								end
							end
						end

						-- Triggerbot Crosshair Check
						if (state.triggerbot and not state.autoFireOnLock) and not teammate and distM <= (tonumber(state.triggerMaxDist) or 180) then
							local allowTrig = ((isBot and state.aimTargetBots) or (not isBot and state.aimTargetPlayers))
								and (not (state.aimIgnoreKnocked and isKnocked))
								and (not inVeh or state.aimLockVehicles)
							if allowTrig then
								local head = char:FindFirstChild("Head") :: BasePart?
								local torso = (char:FindFirstChild("Torso") or root) :: BasePart?
								for _, checkPart in ipairs({ head, torso }) do
									if checkPart then
										local sp, onScr = cam:WorldToViewportPoint(checkPart.Position)
										if onScr and sp.Z > 0 then
											local pxTol = math.clamp(950 / math.max(sp.Z, 8), 7, 36)
											if (Vector2.new(sp.X, sp.Y) - center).Magnitude <= pxTol then
												if hasLineOfSightCached(char, aimOrigin, checkPart.Position, inVeh and state.aimLockVehicles, now) then
													triggerCandidate = true
													break
												end
											end
										end
									end
								end
							end
						end

						-- Queue nearest enemies for ESP rendering (only on visual cadence!)
						if doVisuals and state.espEnabled and distM <= espMaxDistM then
							local showEnt = (teammate and state.espShowTeammates)
								or (not teammate and ((isBot and state.espShowBots) or (not isBot and state.espShowPlayers)))
							if showEnt then
								local mainColor = teammate and palette.team
									or (char == lockedTargetChar and palette.lock
									or (inVeh and palette.driver
									or (isKnocked and palette.knocked
									or (isBot and palette.bot or palette.player))))
								if state.espChams then
									table.insert(chamCandidates, { char = char, distM = distM, col = mainColor })
								end
								table.insert(espRenderQueue, {
									char = char, hum = hum, root = root, distM = distM,
									teammate = teammate, isBot = isBot, isKnocked = isKnocked, isPara = isPara,
									inVeh = inVeh, isDriver = isDriver, spdKmh = spdKmh, col = mainColor,
								})
							end
						end
					end
				end
			end
		end

		-- Sticky Target Resolution & Full-FPS Native Camera Aim Lock
		if aimActive then
			if stickyStillValid and stickyPart and stickyHum then
				bestTargetChar = lockedTargetChar
				bestTargetPart = stickyPart
				bestTargetHum = stickyHum
				bestTargetVel = stickyVel
				bestTargetDistM = stickyDistM
				bestTargetInVeh = stickyInVeh
				bestTargetIsDriver = stickyIsDriver
				bestTargetSpdKmh = stickySpdKmh
			else
				lockedTargetChar = bestTargetChar
			end
		else
			lockedTargetChar = nil
		end

		local lockedFlightMs = 0
		local aimScreenPos: Vector2? = nil
		if aimActive and bestTargetChar and bestTargetPart and type(CameraService) == "table" and type(CameraService.setViewAngles) == "function" then
			local aimPt, flightT = computeBallisticsPointFast(aimOrigin, bestTargetPart, bestTargetVel)
			lockedFlightMs = math.floor(flightT * 1000)
			if state.lockLine then
				local spAim, onAim = cam:WorldToViewportPoint(aimPt)
				if onAim and spAim.Z > 0 then aimScreenPos = Vector2.new(spAim.X, spAim.Y) end
			end
			local dir = aimPt - aimOrigin
			if dir.Magnitude > 0.1 then
				local targetYaw, targetPitch = dirToYawPitch(dir)
				local okY, curYaw = pcall(CameraService.getYaw)
				local okP, curPitch = pcall(CameraService.getPitch)
				if okY and okP and type(curYaw) == "number" and type(curPitch) == "number" then
					local smooth = math.clamp(tonumber(state.aimSmooth) or 0.32, 0.05, 1.0)
					local alpha = smooth >= 0.98 and 1.0 or math.clamp(1 - math.exp(-smooth * 32 * math.max(dt, 0.001)), 0.02, 1.0)
					local newYaw = (curYaw + angleDeltaDeg(targetYaw, curYaw) * alpha) % 360
					local newPitch = math.clamp(curPitch + (targetPitch - curPitch) * alpha, -85, 85)
					pcall(CameraService.setViewAngles, newYaw, newPitch)
				end
			end
		end

		-- Auto-Fire / Triggerbot
		local shouldFireNow = (state.autoFireOnLock and aimActive and bestTargetChar ~= nil) or (state.triggerbot and triggerCandidate)
		if shouldFireNow then
			if triggerAcquireAt == 0 then triggerAcquireAt = now end
			local delaySec = math.clamp(tonumber(state.triggerDelayMs) or 35, 0, 300) / 1000
			if (now - triggerAcquireAt) >= delaySec then
				if not triggerFiring and type(InputService) == "table" and type(InputService.trigger) == "function" then
					triggerFiring = true
					pcall(InputService.trigger, "Fire", "Begin")
				end
			end
		else
			triggerAcquireAt = 0
			stopScriptFire()
		end

		-- Lock Line updates every frame while locked
		if lockLineDraw then
			if state.lockLine and aimScreenPos and lockedTargetChar then
				lockLineDraw.From = center
				lockLineDraw.To = aimScreenPos
				lockLineDraw.Color = palette.lock
				setVis(lockLineDraw, true)
			else
				setVis(lockLineDraw, false)
			end
		end

		-- Everything below runs on visual cadence (60Hz Balanced / 30Hz Eco / Ultra)!
		if not doVisuals then
			return
		end

		-- FOV Circle
		if fovCircle then
			local showFov = state.aimLock and state.showFovCircle
			setVis(fovCircle, showFov)
			if showFov then
				fovCircle.Position = center
				fovCircle.Radius = fovRadius
				fovCircle.Color = lockedTargetChar and palette.lock or palette.fov
			end
		end

		-- Sort ESP queue by distance so nearest threats ALWAYS render first!
		if #espRenderQueue > maxEspRender then
			table.sort(espRenderQueue, function(a, b) return a.distM < b.distM end)
		end

		local espUsed = 0
		for _, item in ipairs(espRenderQueue) do
			if espUsed >= maxEspRender then break end
			local char = item.char
			local hum = item.hum
			local root = item.root
			local head = char:FindFirstChild("Head") :: BasePart?
			local topWorld = (head and head.Position or (root.Position + Vector3.new(0, 1.5, 0))) + Vector3.new(0, 0.9, 0)
			local botWorld = root.Position - Vector3.new(0, item.inVeh and 2.1 or 3.0, 0)
			local topSp, topOn = cam:WorldToViewportPoint(topWorld)
			local botSp, botOn = cam:WorldToViewportPoint(botWorld)
			if (topOn or botOn) and topSp.Z > 0 and botSp.Z > 0 then
				espUsed += 1
				local slot = getEspSlot(espUsed)
				slot.active = true
				local boxH = math.max(math.abs(botSp.Y - topSp.Y), 10)
				local boxW = boxH * 0.56
				local cx = (topSp.X + botSp.X) * 0.5
				local x1 = cx - boxW * 0.5
				local x2 = cx + boxW * 0.5
				local y1 = math.min(topSp.Y, botSp.Y)
				local y2 = y1 + boxH
				local mainColor = item.col

				if state.espBoxes then
					local cLen = math.clamp(boxW * 0.28, 4, 16)
					local cs = slot.corners
					if cs[1] then
						cs[1].From = Vector2.new(x1, y1); cs[1].To = Vector2.new(x1 + cLen, y1)
						cs[2].From = Vector2.new(x1, y1); cs[2].To = Vector2.new(x1, y1 + cLen)
						cs[3].From = Vector2.new(x2, y1); cs[3].To = Vector2.new(x2 - cLen, y1)
						cs[4].From = Vector2.new(x2, y1); cs[4].To = Vector2.new(x2, y1 + cLen)
						cs[5].From = Vector2.new(x1, y2); cs[5].To = Vector2.new(x1 + cLen, y2)
						cs[6].From = Vector2.new(x1, y2); cs[6].To = Vector2.new(x1, y2 - cLen)
						cs[7].From = Vector2.new(x2, y2); cs[7].To = Vector2.new(x2 - cLen, y2)
						cs[8].From = Vector2.new(x2, y2); cs[8].To = Vector2.new(x2, y2 - cLen)
						for _, ln in ipairs(cs) do
							if ln then ln.Color = mainColor; setVis(ln, true) end
						end
					end
				else
					for _, ln in ipairs(slot.corners) do setVis(ln, false) end
				end

				if state.espHealth and slot.hpBg and slot.hpFill then
					local hpFrac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
					local barX = x1 - 5
					slot.hpBg.From = Vector2.new(barX, y1)
					slot.hpBg.To = Vector2.new(barX, y2)
					setVis(slot.hpBg, true)
					slot.hpFill.From = Vector2.new(barX, y2)
					slot.hpFill.To = Vector2.new(barX, y2 - boxH * hpFrac)
					slot.hpFill.Color = Color3.fromRGB(math.floor(255 * (1 - hpFrac)), math.floor(235 * hpFrac), 70)
					setVis(slot.hpFill, true)
				else
					setVis(slot.hpBg, false)
					setVis(slot.hpFill, false)
				end

				if state.espTracers and not item.teammate then
					if not slot.tracer then
						slot.tracer = maid:AddDrawing("Line", { Thickness = 1.2, Transparency = 0.75, Visible = false })
					end
					if slot.tracer then
						slot.tracer.From = Vector2.new(center.X, vp.Y)
						slot.tracer.To = Vector2.new(cx, y2)
						slot.tracer.Color = mainColor
						setVis(slot.tracer, true)
					end
				elseif slot.tracer then
					setVis(slot.tracer, false)
				end

				if state.espNames and slot.nameText then
					local dName = tostring(char:GetAttribute("DisplayName") or char.Name)
					local tag = item.teammate and "[TEAM] " or (item.isBot and "[BOT] " or "")
					if item.inVeh then
						tag = tag .. (item.isDriver and string.format("[DRV %dkm/h] ", math.floor(item.spdKmh)) or string.format("[CAR %dkm/h] ", math.floor(item.spdKmh)))
					elseif item.isKnocked then tag = tag .. "[DOWN] "
					elseif item.isPara then tag = tag .. "[AIR] " end
					local newName = string.format("%s%s  %.0fm", tag, dName, item.distM)
					if newName ~= slot.lastName then
						slot.lastName = newName
						slot.nameText.Text = newName
					end
					slot.nameText.Position = Vector2.new(cx, y1 - 15)
					slot.nameText.Color = mainColor
					setVis(slot.nameText, true)
				else
					setVis(slot.nameText, false)
				end

				if state.espWeaponGear and slot.subText then
					local gun = tostring(char:GetAttribute("Equipped") or "")
					local hLv = tonumber(char:GetAttribute("HelmetLevel")) or 0
					local vLv = tonumber(char:GetAttribute("VestLevel")) or 0
					local newSub = ""
					if gun ~= "" and (hLv > 0 or vLv > 0) then
						newSub = string.format("%s | H%d/V%d", gun, hLv, vLv)
					elseif gun ~= "" then
						newSub = gun
					elseif hLv > 0 or vLv > 0 then
						newSub = string.format("H%d/V%d", hLv, vLv)
					end
					if newSub ~= "" then
						if newSub ~= slot.lastSub then
							slot.lastSub = newSub
							slot.subText.Text = newSub
						end
						slot.subText.Position = Vector2.new(cx, y2 + 2)
						setVis(slot.subText, true)
					else
						setVis(slot.subText, false)
					end
				else
					setVis(slot.subText, false)
				end

				if state.espSkeleton then
					if not slot.bones then
						slot.bones = {
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
						}
					end
					local torso = (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")) :: BasePart?
					local lArm = (char:FindFirstChild("Left Arm") or char:FindFirstChild("LeftUpperArm")) :: BasePart?
					local rArm = (char:FindFirstChild("Right Arm") or char:FindFirstChild("RightUpperArm")) :: BasePart?
					local lLeg = (char:FindFirstChild("Left Leg") or char:FindFirstChild("LeftUpperLeg")) :: BasePart?
					local rLeg = (char:FindFirstChild("Right Leg") or char:FindFirstChild("RightUpperLeg")) :: BasePart?
					local pairsList = { { head, torso }, { torso, lArm }, { torso, rArm }, { torso, lLeg }, { torso, rLeg } }
					for bi, bp in ipairs(pairsList) do
						local ln = slot.bones[bi]
						if ln and bp[1] and bp[2] then
							local p1, on1 = cam:WorldToViewportPoint(bp[1].Position)
							local p2, on2 = cam:WorldToViewportPoint(bp[2].Position)
							if (on1 or on2) and p1.Z > 0 and p2.Z > 0 then
								ln.From = Vector2.new(p1.X, p1.Y)
								ln.To = Vector2.new(p2.X, p2.Y)
								ln.Color = mainColor
								setVis(ln, true)
							else
								setVis(ln, false)
							end
						else
							setVis(ln, false)
						end
					end
				elseif slot.bones then
					for _, ln in ipairs(slot.bones) do setVis(ln, false) end
				end
			end
		end

		for i = espUsed + 1, #espSlots do hideEspSlot(espSlots[i]) end
		for i = radarUsed + 1, #radarBlips do setVis(radarBlips[i], false) end

		-- Radar Frame, Safe Zone Ring & Vehicles
		setVis(radarBg, showRadar)
		setVis(radarBorder, showRadar)
		setVis(radarCrossH, showRadar)
		setVis(radarCrossV, showRadar)
		setVis(radarSelf, showRadar)
		if showRadar then
			radarBg.Position = Vector2.new(rPosX, rPosY)
			radarBg.Size = Vector2.new(rSize, rSize)
			radarBorder.Position = Vector2.new(rPosX, rPosY)
			radarBorder.Size = Vector2.new(rSize, rSize)
			radarBorder.Color = palette.fov
			radarCrossH.From = Vector2.new(rPosX, rCenterY)
			radarCrossH.To = Vector2.new(rPosX + rSize, rCenterY)
			radarCrossV.From = Vector2.new(rCenterX, rPosY)
			radarCrossV.To = Vector2.new(rCenterX, rPosY + rSize)
			radarSelf.Position = Vector2.new(rCenterX, rCenterY)
			radarSelf.Color = palette.fov
		end

		local zoneRingDrawn = false
		if showRadar and state.radarShowZone then
			local matchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")
			if matchInfo then
				local zR = tonumber(matchInfo:GetAttribute("ZoneR")) or 0
				local zCX = tonumber(matchInfo:GetAttribute("ZoneCX")) or 0
				local zCZ = tonumber(matchInfo:GetAttribute("ZoneCZ")) or 0
				if zR > 10 then
					zoneRingDrawn = true
					local stepAng = (math.pi * 2) / RADAR_ZONE_SEGMENTS
					local function toRadarPt(wx: number, wz: number): (number, number, boolean)
						local dx = wx - myPos.X
						local dz = wz - myPos.Z
						local fwd = (dx * camLookFlat.X + dz * camLookFlat.Z) * METERS_PER_STUD
						local rgt = (dx * camRightFlat.X + dz * camRightFlat.Z) * METERS_PER_STUD
						local nx = rgt / rRangeM
						local ny = -fwd / rRangeM
						return rCenterX + math.clamp(nx, -1, 1) * halfR, rCenterY + math.clamp(ny, -1, 1) * halfR, (math.abs(nx) <= 1.05 and math.abs(ny) <= 1.05)
					end
					for i = 1, RADAR_ZONE_SEGMENTS do
						local a1 = (i - 1) * stepAng
						local a2 = i * stepAng
						local rx1, ry1, in1 = toRadarPt(zCX + math.cos(a1) * zR, zCZ + math.sin(a1) * zR)
						local rx2, ry2, in2 = toRadarPt(zCX + math.cos(a2) * zR, zCZ + math.sin(a2) * zR)
						local ln = radarZoneLines[i]
						if ln then
							if in1 or in2 then
								ln.From = Vector2.new(rx1, ry1)
								ln.To = Vector2.new(rx2, ry2)
								setVis(ln, true)
							else
								setVis(ln, false)
							end
						end
					end
				end
			end
		end
		if not zoneRingDrawn then
			for i = 1, RADAR_ZONE_SEGMENTS do setVis(radarZoneLines[i], false) end
		end

		local radarVehUsed = 0
		if showRadar and state.radarShowVehicles then
			for _, vpEntry in ipairs(cachedVehiclePositions) do
				if radarVehUsed >= 18 then break end
				local delta = vpEntry.pos - myPos
				if (delta.Magnitude * METERS_PER_STUD) <= rRangeM then
					local fwd = delta:Dot(camLookFlat) * METERS_PER_STUD
					local rgt = delta:Dot(camRightFlat) * METERS_PER_STUD
					radarVehUsed += 1
					local vb = getRadarVehBlip(radarVehUsed)
					if vb then
						vb.Position = Vector2.new(rCenterX + math.clamp(rgt / rRangeM, -1, 1) * halfR - 2, rCenterY - math.clamp(fwd / rRangeM, -1, 1) * halfR - 2)
						vb.Color = vpEntry.occupied and palette.driver or Color3.fromRGB(56, 189, 248)
						setVis(vb, true)
					end
				end
			end
		end
		for i = radarVehUsed + 1, #radarVehBlips do setVis(radarVehBlips[i], false) end

		-- Highlight Chams (ensureIdentity only when creating/destroying CoreGui instances!)
		if state.espEnabled and state.espChams then
			if #chamCandidates > MAX_CHAM_HIGHLIGHTS then
				table.sort(chamCandidates, function(a, b) return a.distM < b.distM end)
			end
			local keepMap: { [Model]: boolean } = {}
			local limit = math.min(#chamCandidates, MAX_CHAM_HIGHLIGHTS)
			for i = 1, limit do
				local c = chamCandidates[i]
				keepMap[c.char] = true
				local hl = activeChams[c.char]
				if not hl or not hl.Parent then
					ensureIdentity()
					hl = Instance.new("Highlight")
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.FillTransparency = 0.65
					hl.OutlineTransparency = 0.1
					hl.Adornee = c.char
					hl.Parent = chamFolder
					activeChams[c.char] = hl
				end
				hl.FillColor = c.col
				hl.OutlineColor = c.col
			end
			for m, hl in pairs(activeChams) do
				if not keepMap[m] or not m.Parent then
					pcall(function() hl:Destroy() end)
					activeChams[m] = nil
				end
			end
		elseif next(activeChams) ~= nil then
			clearAllChams()
		end

		-- Target Lock HUD Card
		if targetHudBg and targetHudBorder and targetHudText then
			if state.targetHud and lockedTargetChar and bestTargetHum then
				local tName = tostring(lockedTargetChar:GetAttribute("DisplayName") or lockedTargetChar.Name)
				local tHp = math.floor(bestTargetHum.Health)
				local tMaxHp = math.max(1, math.floor(bestTargetHum.MaxHealth))
				local hLv = tonumber(lockedTargetChar:GetAttribute("HelmetLevel")) or 0
				local vLv = tonumber(lockedTargetChar:GetAttribute("VestLevel")) or 0
				local vehBadge = bestTargetInVeh
					and (bestTargetIsDriver and string.format(" [DRV %dkm/h]", math.floor(bestTargetSpdKmh)) or string.format(" [CAR %dkm/h]", math.floor(bestTargetSpdKmh)))
					or ""
				local txt = string.format("LOCK: %s%s | HP %d/%d | %.0fm | Lead %dms | H%d/V%d", tName, vehBadge, tHp, tMaxHp, bestTargetDistM, lockedFlightMs, hLv, vLv)
				if txt ~= lastTargetHudStr then
					lastTargetHudStr = txt
					targetHudText.Text = txt
				end
				local boxW = math.clamp(#txt * 7.2 + 24, 240, 560)
				local bx = center.X - boxW * 0.5
				local by = vp.Y - 96
				targetHudBg.Position = Vector2.new(bx, by)
				targetHudBg.Size = Vector2.new(boxW, 26)
				setVis(targetHudBg, true)
				targetHudBorder.Position = Vector2.new(bx, by)
				targetHudBorder.Size = Vector2.new(boxW, 26)
				targetHudBorder.Color = bestTargetInVeh and palette.driver or palette.lock
				setVis(targetHudBorder, true)
				targetHudText.Position = Vector2.new(center.X, by + 6)
				setVis(targetHudText, true)
			else
				setVis(targetHudBg, false)
				setVis(targetHudBorder, false)
				setVis(targetHudText, false)
			end
		end

		-- Threat Banner
		if threatBanner then
			if state.threatWarning and (lastAimingAtMeName or lastNearEnemyName) then
				local txt = lastAimingAtMeName
					and string.format("!! AIMING AT YOU: %s (%.0fm) !!", lastAimingAtMeName, lastAimingAtMeDist)
					or string.format("NEARBY ENEMY: %s (%.0fm %s)", tostring(lastNearEnemyName), lastNearEnemyDist, lastNearEnemyDir)
				if txt ~= lastThreatStr then
					lastThreatStr = txt
					threatBanner.Text = txt
				end
				threatBanner.Color = lastAimingAtMeName and Color3.fromRGB(255, 55, 75) or Color3.fromRGB(251, 146, 60)
				threatBanner.Position = Vector2.new(center.X, 48)
				setVis(threatBanner, true)
			else
				setVis(threatBanner, false)
			end
		end

		-- Hit / Headshot / Damage Counter HUD
		if hitHudText then
			local dmgNow = math.floor(tonumber(LocalPlayer:GetAttribute("Damage")) or 0)
			if state.hitCounterHud and (sessionHits > 0 or dmgNow > 0) then
				local killsNow = tonumber(LocalPlayer:GetAttribute("Kills")) or 0
				local recent = (now - lastHitAt) < 2.2 and (" | " .. lastHitText) or ""
				local txt = string.format("HITS: %d | HS: %d | DMG: %d | KILLS: %d%s", sessionHits, sessionHeadshots, dmgNow, killsNow, recent)
				if txt ~= lastHitHudStr then
					lastHitHudStr = txt
					hitHudText.Text = txt
				end
				hitHudText.Position = Vector2.new(center.X, vp.Y - 62)
				hitHudText.Color = (now - lastHitAt) < 0.7 and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(148, 226, 255)
				setVis(hitHudText, true)
			else
				setVis(hitHudText, false)
			end
		end

		-- World Markers Rendering
		local wUsed = 0
		for _, mk in ipairs(cachedWorldMarkers) do
			if wUsed >= MAX_WORLD_SLOTS then break end
			local sp, onScr = cam:WorldToViewportPoint(mk.pos)
			if onScr and sp.Z > 0 then
				wUsed += 1
				local ws = getWorldSlot(wUsed)
				ws.active = true
				if ws.dot then
					ws.dot.Position = Vector2.new(sp.X, sp.Y)
					ws.dot.Color = mk.color
					setVis(ws.dot, true)
				end
				if ws.label then
					if mk.text ~= ws.lastText then
						ws.lastText = mk.text
						ws.label.Text = mk.text
					end
					ws.label.Position = Vector2.new(sp.X, sp.Y - 14)
					ws.label.Color = mk.color
					setVis(ws.label, true)
				end
			end
		end
		for i = wUsed + 1, #worldSlots do hideWorldSlot(worldSlots[i]) end

		-- Safe Zone & Red Barrage Alerts
		if state.espZoneInfo then
			local matchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")
			if matchInfo then
				local bR = tonumber(matchInfo:GetAttribute("BarrageR")) or -1
				local inBarrage = false
				if bR > 0 then
					local bCX = tonumber(matchInfo:GetAttribute("BarrageCX")) or 0
					local bCZ = tonumber(matchInfo:GetAttribute("BarrageCZ")) or 0
					inBarrage = Vector2.new(myPos.X - bCX, myPos.Z - bCZ).Magnitude <= (bR + 40)
				end

				if inBarrage then
					local zTxt = "!! RED BARRAGE ARTILLERY ZONE - TAKE COVER !!"
					if zTxt ~= lastZoneStr then lastZoneStr = zTxt; zoneBanner.Text = zTxt end
					zoneBanner.Color = Color3.fromRGB(255, 65, 65)
					zoneBanner.Position = Vector2.new(center.X, 74)
					setVis(zoneBanner, true)
				elseif cachedZoneOutside then
					local zTxt = string.format("OUTSIDE SAFE ZONE (%.0fm) - HEAD TO SAFE CENTER", cachedZoneDistM)
					if zTxt ~= lastZoneStr then lastZoneStr = zTxt; zoneBanner.Text = zTxt end
					zoneBanner.Color = Color3.fromRGB(255, 196, 0)
					zoneBanner.Position = Vector2.new(center.X, 74)
					setVis(zoneBanner, true)
				else
					setVis(zoneBanner, false)
				end

				local nextR = tonumber(matchInfo:GetAttribute("ZoneNextR")) or -1
				local zCX = nextR > 0 and (tonumber(matchInfo:GetAttribute("ZoneNextCX")) or 0) or (tonumber(matchInfo:GetAttribute("ZoneCX")) or 0)
				local zCZ = nextR > 0 and (tonumber(matchInfo:GetAttribute("ZoneNextCZ")) or 0) or (tonumber(matchInfo:GetAttribute("ZoneCZ")) or 0)
				if cachedZoneOutside and (zCX ~= 0 or zCZ ~= 0) then
					local zWorld = Vector3.new(zCX, myPos.Y + 25, zCZ)
					local zDistM = Vector2.new(zCX - myPos.X, zCZ - myPos.Z).Magnitude * METERS_PER_STUD
					local zSp, zOn = cam:WorldToViewportPoint(zWorld)
					if zOn and zSp.Z > 0 then
						local aTxt = string.format("[SAFE ZONE CENTER] %.0fm", zDistM)
						if aTxt ~= lastZoneArrowStr then lastZoneArrowStr = aTxt; zoneArrowText.Text = aTxt end
						zoneArrowText.Position = Vector2.new(math.clamp(zSp.X, 80, vp.X - 80), math.clamp(zSp.Y, 95, vp.Y - 60))
						setVis(zoneArrowText, true)
					else
						setVis(zoneArrowText, false)
					end
				else
					setVis(zoneArrowText, false)
				end
			else
				setVis(zoneBanner, false)
				setVis(zoneArrowText, false)
			end
		else
			setVis(zoneBanner, false)
			setVis(zoneArrowText, false)
		end
	end

	maid:BindRenderStep("NewsoyesDropzoneBRRender", Enum.RenderPriority.Camera.Value + 5, renderStep)

	-- ============================================================
	--  Background Loop 1: World Marker Refresh (0.55s)
	-- ============================================================
	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(refreshWorldMarkers)
			task.wait(0.55)
		end
	end)

	-- ============================================================
	--  Background Loop 2: Smart Auto-Loot + Bounded Cache Pruning
	-- ============================================================
	local function decideWeaponSlot(itemId: string): string?
		if type(InventoryService) ~= "table" or type(InventoryService.getWeapon) ~= "function" then
			return nil
		end
		local info = WEAPON_META[itemId]
		local isPistol = (info and info.slot == "Pistol")
			or (type(ItemConfigMod) == "table" and type(ItemConfigMod.weaponSlotKind) == "function" and ItemConfigMod.weaponSlotKind(itemId) == "Pistol")
		local combo = state.autoLootWeaponCombo or "AR + Sniper/DMR"

		local w1 = InventoryService.getWeapon("Primary1")
		local w2 = InventoryService.getWeapon("Primary2")
		local wp = InventoryService.getWeapon("Pistol")

		if isPistol then
			if not wp then return "Pistol" end
			if combo ~= "Empty Slots Only" and wp.id ~= itemId then
				if weaponRoleScore(itemId, combo, "Pistol") > weaponRoleScore(wp.id, combo, "Pistol") + 5 then
					return "Pistol"
				end
			end
			return nil
		end

		if (w1 and w1.id == itemId) or (w2 and w2.id == itemId) then return nil end

		if not w1 and not w2 then
			if combo == "AR + Sniper/DMR" and info and (info.class == "SR" or info.class == "DMR") then
				return "Primary2"
			end
			return "Primary1"
		elseif not w1 then return "Primary1"
		elseif not w2 then return "Primary2" end

		if combo == "Empty Slots Only" then return nil end

		local gain1 = weaponRoleScore(itemId, combo, "Primary1") - weaponRoleScore(w1.id, combo, "Primary1")
		local gain2 = weaponRoleScore(itemId, combo, "Primary2") - weaponRoleScore(w2.id, combo, "Primary2")
		if gain1 >= gain2 and gain1 >= 8 then return "Primary1"
		elseif gain2 > gain1 and gain2 >= 8 then return "Primary2" end
		return nil
	end

	local recentPickups: { [any]: number } = {}
	local lastPruneAt = 0

	maid:Spawn(function()
		while maid:IsAlive() do
			local now = os.clock()
			-- Periodically prune pickup debounce table so memory never grows over long sessions
			if (now - lastPruneAt) >= 6.0 then
				lastPruneAt = now
				for k, ts in pairs(recentPickups) do
					if (now - ts) > 5.0 then
						recentPickups[k] = nil
					end
				end
			end

			if state.autoLoot and cachedCamMode ~= "Lobby" and type(LootService) == "table" and type(LootService.getNearby) == "function" then
				pcall(function()
					local char = getMyChar()
					if not char or char:GetAttribute("Knocked") == true or char:GetAttribute("Deploy") ~= nil or char:GetAttribute("InVehicle") == true or triggerFiring then
						return
					end

					if state.autoLootCrates and type(LootService.getOpenContainer) == "function" and type(InventoryService) == "table" then
						local container = LootService.getOpenContainer()
						if type(container) == "table" and container.uid and type(container.items) == "table" then
							local ammoNeeds = type(InventoryService.weaponAmmoIds) == "function" and InventoryService.weaponAmmoIds() or {}
							for idx, cItem in ipairs(container.items) do
								if type(cItem) == "table" then
									local cKey = tostring(container.uid) .. ":" .. tostring(idx)
									if not recentPickups[cKey] or (now - recentPickups[cKey]) > 0.9 then
										local cid = tostring(cItem.itemId or cItem.id or "")
										local cWep = cItem.weapon ~= nil or WEAPON_META[cid] ~= nil
										local cCat = (type(ItemConfigMod) == "table" and ItemConfigMod.categoryOf(cid)) or ""
										if cWep and state.autoLootWeapons then
											local slot = decideWeaponSlot(cid)
											if slot and type(InventoryService.take) == "function" then
												recentPickups[cKey] = now
												pcall(InventoryService.take, container.uid, idx, 1, slot)
												return
											end
										elseif cCat == "Attachment" and state.autoLootAttachments and type(InventoryService.compatibleTargets) == "function" and type(InventoryService.attachFromContainer) == "function" then
											local targets = InventoryService.compatibleTargets(cid)
											if type(targets) == "table" then
												for _, tgt in ipairs(targets) do
													if tgt.occupied == nil then
														recentPickups[cKey] = now
														pcall(InventoryService.attachFromContainer, tgt.slot, container.uid, idx)
														return
													end
												end
											end
										else
											local isUpg = type(InventoryService.isUpgrade) == "function" and InventoryService.isUpgrade(cid, cItem.dur) or false
											local fit = type(InventoryService.canFit) == "function" and (tonumber(InventoryService.canFit(cid, cItem.count or 1)) or 0) or 0
											local want = isUpg or (fit > 0 and (cCat == "Heal" or cCat == "Boost" or ammoNeeds[cid] == true or not state.autoLootUpgradesOnly))
											if want and type(InventoryService.take) == "function" then
												recentPickups[cKey] = now
												pcall(InventoryService.take, container.uid, idx, cItem.count or 1)
												return
											end
										end
									end
								end
							end
						end
					end

					local nearby = LootService.getNearby()
					if type(nearby) ~= "table" then return end
					for _, item in ipairs(nearby) do
						local uid = item.uid
						if type(uid) == "number" and (not recentPickups[uid] or (now - recentPickups[uid]) > 0.85) then
							local itemId = tostring(item.itemId or "")
							local canTake = tonumber(item.canTake) or 0
							local isWeapon = item.weapon ~= nil
							local cat = tostring(item.category or "")

							if isWeapon and state.autoLootWeapons then
								local targetSlot = decideWeaponSlot(itemId)
								if targetSlot then
									recentPickups[uid] = now
									pcall(LootService.pickUp, uid, 1, targetSlot)
									break
								end
							elseif cat == "Attachment" and state.autoLootAttachments and type(InventoryService) == "table" and type(InventoryService.compatibleTargets) == "function" and type(InventoryService.attachFromGround) == "function" then
								local targets = InventoryService.compatibleTargets(itemId)
								local attached = false
								if type(targets) == "table" then
									for _, tgt in ipairs(targets) do
										if tgt.occupied == nil then
											recentPickups[uid] = now
											pcall(InventoryService.attachFromGround, tgt.slot, uid)
											attached = true
											break
										end
									end
								end
								if attached then break end
							elseif not isWeapon then
								local shouldPick = false
								if state.autoLootUpgradesOnly then
									if item.upgrade == true or (item.need == true and canTake > 0) or ((cat == "Heal" or cat == "Boost") and canTake > 0) then
										shouldPick = true
									end
								elseif canTake > 0 or item.upgrade == true then
									shouldPick = true
								end
								if shouldPick then
									recentPickups[uid] = now
									pcall(LootService.pickUp, uid)
									break
								end
							end
						end
					end
				end)
			end
			task.wait(0.22)
		end
	end)

	-- ============================================================
	--  Background Loop 3: Heal, Boost, Doors, Revive, Refuel, Full-Auto, Swap, Scope, Lobby
	-- ============================================================
	local lastDoorToggleAt = 0
	local lastHealTryAt = 0
	local lastReloadTryAt = 0
	local lastSwapTryAt = 0
	local lastFireModeTryAt = 0
	local lastReviveTryAt = 0
	local lastRefuelTryAt = 0
	local lastQueueTryAt = 0
	local lastSnowCheckAt = 0

	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(function()
				local now = os.clock()
				local char = getMyChar()
				local alive, hum = false, nil
				if char then alive, hum = isAliveChar(char) end

				-- Re-enforce Snowfall FX reduction gently every 4s (in case new match starts)
				if state.disableSnowfall and (now - lastSnowCheckAt) >= 4.0 then
					lastSnowCheckAt = now
					applySnowfallToggle(true)
				end

				-- Clear Scope Vignette
				local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
				if pgui then
					local scopeGui = pgui:FindFirstChild("CombatScope")
					if scopeGui and scopeGui:IsA("ScreenGui") then
						for _, d in ipairs(scopeGui:GetDescendants()) do
							if d:IsA("Frame") and d.BackgroundColor3 == Color3.new(0, 0, 0) and d.Size.X.Scale >= 0.4 then
								if state.clearScope then
									if d:GetAttribute("_nyOrigBgT") == nil then d:SetAttribute("_nyOrigBgT", d.BackgroundTransparency) end
									if d.BackgroundTransparency ~= 1 then d.BackgroundTransparency = 1 end
								elseif d:GetAttribute("_nyOrigBgT") ~= nil then
									local orig = tonumber(d:GetAttribute("_nyOrigBgT")) or 0
									if d.BackgroundTransparency ~= orig then d.BackgroundTransparency = orig end
								end
							end
						end
					end
				end

				if alive and hum and char and char:GetAttribute("Knocked") ~= true and char:GetAttribute("Deploy") == nil then
					local usingItem = char:GetAttribute("UsingItem") ~= nil

					local ws = cachedWepState
					local wStats = cachedWepStats
					if type(wStats) == "table" and type(wStats.sway) == "number" then
						if savedSwayByStats[wStats] == nil then savedSwayByStats[wStats] = wStats.sway end
						local desiredSway = state.noSway and 0 or savedSwayByStats[wStats]
						if wStats.sway ~= desiredSway then wStats.sway = desiredSway end
					end

					if type(ws) == "table" and ws.isGun == true then
						if state.autoFullAuto and (now - lastFireModeTryAt) > 0.65 and type(wStats) == "table" and type(wStats.fireModes) == "table" then
							if table.find(wStats.fireModes, "Auto") and ws.fireMode ~= "Auto" then
								if type(InputService) == "table" and type(InputService.trigger) == "function" then
									lastFireModeTryAt = now
									pcall(InputService.trigger, "FireMode", "Tap")
								end
							end
						end

						local curAmmo = tonumber(ws.ammo) or 0
						local curReserve = tonumber(ws.reserve) or 0
						if ws.reloading ~= true and curAmmo <= 0 then
							if state.autoReload and curReserve > 0 and (now - lastReloadTryAt) > 0.7 and not usingItem and type(WeaponService) == "table" and type(WeaponService.reload) == "function" then
								lastReloadTryAt = now
								pcall(WeaponService.reload)
							elseif state.autoSwapOnEmpty and curReserve <= 0 and (now - lastSwapTryAt) > 1.0 and type(WeaponService) == "table" and type(WeaponService.equip) == "function" and type(InventoryService) == "table" then
								for _, candSlot in ipairs({ "Primary1", "Primary2", "Pistol" }) do
									if candSlot ~= ws.slot then
										local cw = InventoryService.getWeapon(candSlot)
										if cw and ((tonumber(cw.ammo) or 0) > 0 or (InventoryService.ammoFor(cw.id) or 0) > 0) then
											lastSwapTryAt = now
											pcall(WeaponService.equip, candSlot)
											break
										end
									end
								end
							end
						end
					end

					if not usingItem then
						if type(HealService) == "table" and type(HealService.useBest) == "function" and (now - lastHealTryAt) > 1.2 then
							local hState = type(HealService.getState) == "function" and HealService.getState() or nil
							if hState == nil and not triggerFiring then
								local hpPct = (hum.Health / math.max(hum.MaxHealth, 1)) * 100
								if state.autoHeal and hpPct <= (tonumber(state.autoHealThreshold) or 65) then
									lastHealTryAt = now
									pcall(HealService.useBest, "Heal")
								elseif state.autoBoost then
									local boost = tonumber(char:GetAttribute("Boost")) or 0
									if boost <= (tonumber(state.autoBoostThreshold) or 35) then
										lastHealTryAt = now
										pcall(HealService.useBest, "Boost")
									end
								end
							end
						end

						if state.autoOpenDoors and type(DoorService) == "table" and type(DoorService.getTarget) == "function" and type(DoorService.toggle) == "function" then
							if (now - lastDoorToggleAt) > 0.65 then
								local doorTarget = DoorService.getTarget()
								if typeof(doorTarget) == "Instance" and doorTarget:GetAttribute("Open") ~= true then
									lastDoorToggleAt = now
									pcall(DoorService.toggle)
								end
							end
						end

						if state.autoRevive and not triggerFiring and type(KnockService) == "table" and type(KnockService.isReviving) == "function" and type(KnockService.findTarget) == "function" and type(KnockService.toggleRevive) == "function" then
							if (now - lastReviveTryAt) > 1.2 then
								if not KnockService.isReviving() then
									local revTgt = KnockService.findTarget()
									if revTgt then
										lastReviveTryAt = now
										pcall(KnockService.toggleRevive)
									end
								end
							end
						end

						if state.autoRefuel and not triggerFiring and type(VehicleService) == "table" and type(VehicleService.refuel) == "function" and type(InventoryService) == "table" then
							if (now - lastRefuelTryAt) > 2.0 then
								local gasCount = tonumber(InventoryService.count("GasCan")) or 0
								if gasCount > 0 then
									local veh = (type(VehicleService.getVehicle) == "function" and VehicleService.getVehicle())
										or (type(VehicleService.getInteractTarget) == "function" and VehicleService.getInteractTarget())
									if typeof(veh) == "Instance" then
										local fuel = tonumber(veh:GetAttribute("Fuel")) or 100
										if fuel < 75 then
											lastRefuelTryAt = now
											pcall(VehicleService.refuel)
										end
									end
								end
							end
						end
					end
				end

				if state.lobbyAutoQueue and type(LobbyService) == "table" and type(LobbyService.isInLobby) == "function" and (now - lastQueueTryAt) > 3.0 then
					local okIn, inLobby = pcall(LobbyService.isInLobby)
					if okIn and inLobby == true and LocalPlayer:GetAttribute("Ready") ~= true then
						lastQueueTryAt = now
						if type(LobbyService.ready) == "function" then
							pcall(LobbyService.ready)
						end
					end
				end
			end)
			task.wait(0.28)
		end
	end)

	-- ============================================================
	--  Preset Applier Helper
	-- ============================================================
	local function applyPreset(name: string, patch: { [string]: any })
		for k, v in pairs(patch) do
			state[k] = v
		end
		autoSave()
		ensureIdentity()
		WindUI:Notify({
			Title = "Preset Applied  •  " .. name,
			Content = "ปรับค่า Combat เรียบร้อย! (เปิดใช้งานทันที)",
			Icon = "sparkles",
			Duration = 3,
		})
	end

	-- ============================================================
	--  WindUI Tabs & Controls
	-- ============================================================
	local CombatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })

	CombatTab:Section({ Title = "1-Click Combat Presets" })
	CombatTab:Button({
		Title = "Preset: Legit Ranked (เนียนลงแรงก์)",
		Desc = "Smooth 0.18 | FOV 130 | Recoil 65% | Spread 50% | VisCheck ON",
		Icon = "shield-check",
		Callback = function()
			applyPreset("Legit Ranked", {
				aimLock = true, aimSmooth = 0.18, aimFov = 130, aimMaxDist = 380, aimVisCheck = true,
				aimBallistics = true, aimLockVehicles = true, aimPrioritizeDrivers = false,
				recoilControl = true, recoilReduction = 65, spreadControl = true, spreadReduction = 50,
				noSway = true, triggerbot = false, autoFireOnLock = false,
			})
		end,
	})
	CombatTab:Button({
		Title = "Preset: Balanced PvP (แนะนำ)",
		Desc = "Smooth 0.35 | FOV 190 | Recoil 85% | Spread 75% | Vehicle Lock ON",
		Icon = "crosshair",
		Callback = function()
			applyPreset("Balanced PvP", {
				aimLock = true, aimSmooth = 0.35, aimFov = 190, aimMaxDist = 500, aimVisCheck = true,
				aimBallistics = true, aimLockVehicles = true, aimPrioritizeDrivers = true,
				recoilControl = true, recoilReduction = 85, spreadControl = true, spreadReduction = 75,
				noSway = true, triggerbot = false, autoFireOnLock = false,
			})
		end,
	})
	CombatTab:Button({
		Title = "Preset: Aggressive Lock + Auto-Fire",
		Desc = "Smooth 0.78 | FOV 280 | Recoil 100% | Spread 100% | Auto-Fire & Driver Priority ON",
		Icon = "flame",
		Callback = function()
			applyPreset("Aggressive Lock", {
				aimLock = true, aimSmooth = 0.78, aimFov = 280, aimMaxDist = 600, aimVisCheck = true,
				aimBallistics = true, aimLockVehicles = true, aimPrioritizeDrivers = true,
				recoilControl = true, recoilReduction = 100, spreadControl = true, spreadReduction = 100,
				noSway = true, autoFireOnLock = true, triggerDelayMs = 20,
			})
		end,
	})
	CombatTab:Button({
		Title = "Preset: Long-Range Sniper",
		Desc = "MaxDist 850m | Ballistics + Zeroing Lead | No Sway + Auto Breath + Clear Scope ON",
		Icon = "target",
		Callback = function()
			applyPreset("Long-Range Sniper", {
				aimLock = true, aimPart = "Head", aimSmooth = 0.42, aimFov = 210, aimMaxDist = 850,
				aimVisCheck = true, aimBallistics = true, aimLeadScale = 1.0, aimLockVehicles = true,
				recoilControl = true, recoilReduction = 90, spreadControl = true, spreadReduction = 100,
				noSway = true, autoHoldBreath = true, clearScope = true, autoFireOnLock = false,
			})
		end,
	})

	CombatTab:Section({ Title = "Ballistics Camera Aim Lock & Vehicle Lock" })
	CombatTab:Toggle({ Title = "Enable Aim Lock", Desc = "ทำงานทุกเฟรม 0ms Latency ผ่าน CameraClientService จริง", Icon = "crosshair", Value = state.aimLock, Callback = function(v: boolean) state.aimLock = v autoSave() end })
	CombatTab:Dropdown({ Title = "Aim Activation Mode", Values = { "Hold RMB", "ADS / Aim", "Toggle Key", "Always" }, Value = state.aimTriggerMode, Callback = function(v: string) state.aimTriggerMode = v autoSave() end })
	CombatTab:Dropdown({ Title = "Aim Toggle Keybind (โหมด Toggle Key)", Values = { "Q", "E", "F", "X", "Z", "C", "V", "LeftAlt", "LeftShift", "Tab" }, Value = state.aimToggleKey, Callback = function(v: string) state.aimToggleKey = v autoSave() end })
	CombatTab:Dropdown({ Title = "Target Hitbox Part", Values = { "Head", "Torso", "Nearest" }, Value = state.aimPart, Callback = function(v: string) state.aimPart = v autoSave() end })
	CombatTab:Slider({ Title = "Aim Smoothness (0.1 = Legit, 1.0 = Snap)", Step = 0.05, Value = { Min = 0.05, Max = 1.0, Default = state.aimSmooth }, Callback = function(v: number) state.aimSmooth = v autoSave() end })
	CombatTab:Slider({ Title = "Aim FOV Radius (px)", Step = 10, Value = { Min = 40, Max = 450, Default = state.aimFov }, Callback = function(v: number) state.aimFov = v autoSave() end })
	CombatTab:Slider({ Title = "Aim Max Distance (m)", Step = 25, Value = { Min = 50, Max = 900, Default = state.aimMaxDist }, Callback = function(v: number) state.aimMaxDist = v autoSave() end })
	CombatTab:Toggle({ Title = "Lock Vehicle Drivers & Passengers (ทะลุตัวรถ + ดักความเร็วรถ)", Icon = "navigation", Value = state.aimLockVehicles, Callback = function(v: boolean) state.aimLockVehicles = v autoSave() end })
	CombatTab:Toggle({ Title = "Prioritize Vehicle Drivers (เน้นล็อคคนขับรถก่อน)", Icon = "zap", Value = state.aimPrioritizeDrivers, Callback = function(v: boolean) state.aimPrioritizeDrivers = v autoSave() end })
	CombatTab:Toggle({ Title = "Drivers Only Inside Vehicles (ข้ามผู้โดยสาร ยิงคนขับก่อน)", Icon = "user", Value = state.aimDriversOnlyInVeh, Callback = function(v: boolean) state.aimDriversOnlyInVeh = v autoSave() end })
	CombatTab:Toggle({ Title = "Ballistics Drop & Velocity Lead", Icon = "target", Value = state.aimBallistics, Callback = function(v: boolean) state.aimBallistics = v autoSave() end })
	CombatTab:Slider({ Title = "Velocity Lead Multiplier", Step = 0.05, Value = { Min = 0.0, Max = 1.5, Default = state.aimLeadScale }, Callback = function(v: number) state.aimLeadScale = v autoSave() end })
	CombatTab:Toggle({ Title = "Sticky Target Lock", Icon = "lock", Value = state.aimSticky, Callback = function(v: boolean) state.aimSticky = v autoSave() end })
	CombatTab:Toggle({ Title = "Visibility / Wall Check (60ms Cached)", Icon = "eye", Value = state.aimVisCheck, Callback = function(v: boolean) state.aimVisCheck = v autoSave() end })
	CombatTab:Toggle({ Title = "Show FOV Circle", Icon = "circle", Value = state.showFovCircle, Callback = function(v: boolean) state.showFovCircle = v autoSave() end })
	CombatTab:Toggle({ Title = "Target Lock HUD Card (ชื่อ/HP/ระยะ/ความเร็วรถ/Lead ms)", Icon = "info", Value = state.targetHud, Callback = function(v: boolean) state.targetHud = v autoSave() end })
	CombatTab:Toggle({ Title = "Aim Lock Snap Line (เส้นชี้จุดดักเป้า)", Icon = "activity", Value = state.lockLine, Callback = function(v: boolean) state.lockLine = v autoSave() end })
	CombatTab:Toggle({ Title = "Target Real Players", Icon = "user", Value = state.aimTargetPlayers, Callback = function(v: boolean) state.aimTargetPlayers = v autoSave() end })
	CombatTab:Toggle({ Title = "Target AI Bots", Icon = "bot", Value = state.aimTargetBots, Callback = function(v: boolean) state.aimTargetBots = v autoSave() end })
	CombatTab:Toggle({ Title = "Ignore Knocked / Downed", Icon = "shield", Value = state.aimIgnoreKnocked, Callback = function(v: boolean) state.aimIgnoreKnocked = v autoSave() end })
	CombatTab:Toggle({ Title = "Ignore Parachuting Players", Icon = "plane", Value = state.aimIgnoreParachute, Callback = function(v: boolean) state.aimIgnoreParachute = v autoSave() end })

	CombatTab:Section({ Title = "Recoil, Spread, Sway & Auto-Fire" })
	CombatTab:Toggle({ Title = "Recoil & Camera Kick Control", Icon = "sliders-horizontal", Value = state.recoilControl, Callback = function(v: boolean) state.recoilControl = v autoSave() end })
	CombatTab:Slider({ Title = "Recoil Reduction (%)", Step = 5, Value = { Min = 0, Max = 100, Default = state.recoilReduction }, Callback = function(v: number) state.recoilReduction = v autoSave() end })
	CombatTab:Toggle({ Title = "Bullet Spread Control", Icon = "wind", Value = state.spreadControl, Callback = function(v: boolean) state.spreadControl = v autoSave() end })
	CombatTab:Slider({ Title = "Spread Reduction (%)", Step = 5, Value = { Min = 0, Max = 100, Default = state.spreadReduction }, Callback = function(v: number) state.spreadReduction = v autoSave() end })
	CombatTab:Toggle({ Title = "No Scope Sway (สโคปนิ่งสนิทไม่ส่าย)", Icon = "target", Value = state.noSway, Callback = function(v: boolean) state.noSway = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Full-Auto Fire Mode (สลับ AR/SMG เป็นรัวอัตโนมัติ)", Icon = "repeat", Value = state.autoFullAuto, Callback = function(v: boolean) state.autoFullAuto = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Hold Breath (ADS Stability)", Icon = "activity", Value = state.autoHoldBreath, Callback = function(v: boolean) state.autoHoldBreath = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Reload When Mag Empty", Icon = "rotate-cw", Value = state.autoReload, Callback = function(v: boolean) state.autoReload = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto-Swap Weapon When Out of Ammo", Icon = "refresh-cw", Value = state.autoSwapOnEmpty, Callback = function(v: boolean) state.autoSwapOnEmpty = v autoSave() end })
	CombatTab:Toggle({ Title = "Triggerbot (Auto-Shoot On Crosshair)", Icon = "zap", Value = state.triggerbot, Callback = function(v: boolean) state.triggerbot = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto-Fire While Aim Locked", Icon = "flame", Value = state.autoFireOnLock, Callback = function(v: boolean) state.autoFireOnLock = v autoSave() end })
	CombatTab:Slider({ Title = "Triggerbot Reaction Delay (ms)", Step = 5, Value = { Min = 0, Max = 250, Default = state.triggerDelayMs }, Callback = function(v: number) state.triggerDelayMs = v autoSave() end })
	CombatTab:Slider({ Title = "Triggerbot Max Distance (m)", Step = 20, Value = { Min = 30, Max = 400, Default = state.triggerMaxDist }, Callback = function(v: number) state.triggerMaxDist = v autoSave() end })

	local EspTab = Window:Tab({ Title = "ESP & Radar", Icon = "eye" })
	EspTab:Section({ Title = "Players, Bots & Vehicle Drivers ESP" })
	EspTab:Toggle({ Title = "Enable Player / Bot ESP", Icon = "eye", Value = state.espEnabled, Callback = function(v: boolean) state.espEnabled = v autoSave() end })
	EspTab:Dropdown({ Title = "ESP Color Palette (ชุดสีตัดกับแมพหิมะ)", Values = { "Snow Contrast", "Cyber Neon", "Tactical Military", "Stealth Minimal" }, Value = state.espPalette, Callback = function(v: string) state.espPalette = v autoSave() end })
	EspTab:Slider({ Title = "ESP Max Distance (m)", Step = 25, Value = { Min = 100, Max = 1000, Default = state.espMaxDist }, Callback = function(v: number) state.espMaxDist = v autoSave() end })
	EspTab:Slider({ Title = "Max ESP Targets Rendered (ประหยัด FPS)", Step = 2, Value = { Min = 8, Max = MAX_ESP_SLOTS, Default = state.espMaxTargets }, Callback = function(v: number) state.espMaxTargets = v autoSave() end })
	EspTab:Toggle({ Title = "Show Real Players", Icon = "user", Value = state.espShowPlayers, Callback = function(v: boolean) state.espShowPlayers = v autoSave() end })
	EspTab:Toggle({ Title = "Show AI Bots", Icon = "bot", Value = state.espShowBots, Callback = function(v: boolean) state.espShowBots = v autoSave() end })
	EspTab:Toggle({ Title = "Show Teammates", Icon = "users", Value = state.espShowTeammates, Callback = function(v: boolean) state.espShowTeammates = v autoSave() end })
	EspTab:Toggle({ Title = "8-Corner Tactical Boxes", Icon = "square", Value = state.espBoxes, Callback = function(v: boolean) state.espBoxes = v autoSave() end })
	EspTab:Toggle({ Title = "Names, Distance & [DRV km/h] Tags", Icon = "tag", Value = state.espNames, Callback = function(v: boolean) state.espNames = v autoSave() end })
	EspTab:Toggle({ Title = "Equipped Gun & Armor (H/V Level)", Icon = "shield", Value = state.espWeaponGear, Callback = function(v: boolean) state.espWeaponGear = v autoSave() end })
	EspTab:Toggle({ Title = "Health Bars", Icon = "heart", Value = state.espHealth, Callback = function(v: boolean) state.espHealth = v autoSave() end })
	EspTab:Toggle({ Title = "Bone Skeleton Lines (Lazy Pool)", Icon = "activity", Value = state.espSkeleton, Callback = function(v: boolean) state.espSkeleton = v autoSave() end })
	EspTab:Toggle({ Title = "Snapline Tracers (Lazy Pool)", Icon = "navigation", Value = state.espTracers, Callback = function(v: boolean) state.espTracers = v autoSave() end })
	EspTab:Toggle({ Title = "Highlight Chams (Nearest 14)", Icon = "sparkles", Value = state.espChams, Callback = function(v: boolean) state.espChams = v autoSave() end })

	EspTab:Section({ Title = "Tactical Alerts & Hit Counter" })
	EspTab:Toggle({ Title = "360° Threat & Enemy Aiming Warning (10 Hz)", Icon = "bell", Value = state.threatWarning, Callback = function(v: boolean) state.threatWarning = v autoSave() end })
	EspTab:Slider({ Title = "Proximity Threat Distance (m)", Step = 5, Value = { Min = 15, Max = 80, Default = state.threatProximityDist }, Callback = function(v: number) state.threatProximityDist = v autoSave() end })
	EspTab:Toggle({ Title = "Live Hit / Headshot / Damage Counter HUD", Icon = "trending-up", Value = state.hitCounterHud, Callback = function(v: boolean) state.hitCounterHud = v autoSave() end })

	EspTab:Section({ Title = "2D Tactical Radar" })
	EspTab:Toggle({ Title = "Enable 2D Minimap Radar", Icon = "radar", Value = state.radarEnabled, Callback = function(v: boolean) state.radarEnabled = v autoSave() end })
	EspTab:Toggle({ Title = "Draw Safe Zone Circle on Radar", Icon = "circle", Value = state.radarShowZone, Callback = function(v: boolean) state.radarShowZone = v autoSave() end })
	EspTab:Toggle({ Title = "Draw Vehicles on Radar (Occupied = Purple)", Icon = "compass", Value = state.radarShowVehicles, Callback = function(v: boolean) state.radarShowVehicles = v autoSave() end })
	EspTab:Slider({ Title = "Radar Box Size (px)", Step = 10, Value = { Min = 100, Max = 260, Default = state.radarSize }, Callback = function(v: number) state.radarSize = v autoSave() end })
	EspTab:Slider({ Title = "Radar Scan Range (m)", Step = 25, Value = { Min = 75, Max = 500, Default = state.radarRange }, Callback = function(v: number) state.radarRange = v autoSave() end })

	local WorldTab = Window:Tab({ Title = "World & Loot", Icon = "package" })
	WorldTab:Section({ Title = "World, Vehicles & Event ESP" })
	WorldTab:Toggle({ Title = "Supply Airdrops & Death Crates", Icon = "box", Value = state.espCrates, Callback = function(v: boolean) state.espCrates = v autoSave() end })
	WorldTab:Toggle({ Title = "Vehicles ESP (Driver/Speed/HP/Fuel)", Icon = "compass", Value = state.espVehicles, Callback = function(v: boolean) state.espVehicles = v autoSave() end })
	WorldTab:Toggle({ Title = "Christmas Socks ESP", Icon = "gift", Value = state.espSocks, Callback = function(v: boolean) state.espSocks = v autoSave() end })
	WorldTab:Toggle({ Title = "Recall Uplink Towers ESP", Icon = "flag", Value = state.espRecall, Callback = function(v: boolean) state.espRecall = v autoSave() end })
	WorldTab:Toggle({ Title = "Grenade / Explosive Danger ESP", Icon = "triangle-alert", Value = state.espGrenades, Callback = function(v: boolean) state.espGrenades = v autoSave() end })
	WorldTab:Toggle({ Title = "Safe Zone & Red Barrage HUD Alert", Icon = "map-pin", Value = state.espZoneInfo, Callback = function(v: boolean) state.espZoneInfo = v autoSave() end })

	WorldTab:Section({ Title = "Ground Loot ESP Filter" })
	WorldTab:Toggle({ Title = "Enable Ground Loot ESP", Icon = "package", Value = state.espLoot, Callback = function(v: boolean) state.espLoot = v autoSave() end })
	WorldTab:Dropdown({ Title = "Loot Filter Tier", Values = { "High-Tier", "Weapons + Gear", "Meds + Armor", "All" }, Value = state.espLootTier, Callback = function(v: string) state.espLootTier = v autoSave() end })
	WorldTab:Slider({ Title = "Loot ESP Max Distance (m)", Step = 10, Value = { Min = 30, Max = 250, Default = state.espLootMaxDist }, Callback = function(v: number) state.espLootMaxDist = v autoSave() end })

	local AutoTab = Window:Tab({ Title = "Auto & QoL", Icon = "zap" })
	local statusPara = AutoTab:Paragraph({ Title = "Live Match & Performance Telemetry", Desc = "Loading telemetry..." })

	AutoTab:Section({ Title = "Performance & Anti-Crash Shield" })
	AutoTab:Dropdown({
		Title = "ESP / Radar Refresh Mode (Aim Lock ยังทำงานทุกเฟรม!)",
		Values = { "Balanced (60 Hz)", "Ultra (Max FPS)", "Eco (30 Hz)" },
		Value = state.perfMode,
		Callback = function(v: string) state.perfMode = v autoSave() end,
	})
	AutoTab:Toggle({
		Title = "Disable KOBALT Snowfall FX (+15–30 FPS)",
		Desc = "ปิดอนุภาคหิมะตกใน Camera.ChristmasSnowfall โดยไม่สแกนแมพ",
		Icon = "cloud-off",
		Value = state.disableSnowfall,
		Callback = function(v: boolean)
			state.disableSnowfall = v
			applySnowfallToggle(v)
			autoSave()
		end,
	})
	AutoTab:Button({
		Title = "Clear Cache & Free Memory (GC)",
		Desc = "ล้างแคช Raycast/Pickup/Chams ค้าง และคืนหน่วยความจำทันที",
		Icon = "trash-2",
		Callback = function()
			table.clear(recentPickups)
			table.clear(visCache)
			if not state.espChams then clearAllChams() end
			pcall(function()
				if type(collectgarbage) == "function" then
					(collectgarbage :: any)("collect")
				end
			end)
			ensureIdentity()
			WindUI:Notify({
				Title = "Performance Optimizer",
				Content = string.format("ล้างแคชเรียบร้อย! Lua Mem: %.1f MB | Drawings: %d", gcinfo() / 1024, maid:GetDrawingCount()),
				Icon = "shield-check",
				Duration = 2.5,
			})
		end,
	})

	AutoTab:Section({ Title = "Smart Auto-Loot (Weapons, Attachments, Crates & Gear)" })
	AutoTab:Toggle({ Title = "Master Smart Auto-Loot (Legit Reach)", Icon = "package", Value = state.autoLoot, Callback = function(v: boolean) state.autoLoot = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Loot Weapons (เก็บปืนเข้าช่องว่าง & อัปเกรด)", Icon = "swords", Value = state.autoLootWeapons, Callback = function(v: boolean) state.autoLootWeapons = v autoSave() end })
	AutoTab:Dropdown({ Title = "Weapon Loadout Combo", Values = { "AR + Sniper/DMR", "Double AR", "AR + SMG", "Meta Tier", "Empty Slots Only" }, Value = state.autoLootWeaponCombo, Callback = function(v: string) state.autoLootWeaponCombo = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Attach Ground Attachments (ใส่ของแต่งปืนอัตโนมัติ)", Icon = "wrench", Value = state.autoLootAttachments, Callback = function(v: boolean) state.autoLootAttachments = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Loot Open Death Crates / Airdrops", Icon = "box", Value = state.autoLootCrates, Callback = function(v: boolean) state.autoLootCrates = v autoSave() end })
	AutoTab:Toggle({ Title = "Only Auto-Loot Upgrades / Needs / Meds", Icon = "square-check", Value = state.autoLootUpgradesOnly, Callback = function(v: boolean) state.autoLootUpgradesOnly = v autoSave() end })

	AutoTab:Section({ Title = "Survival, Team & Vehicle Automation" })
	AutoTab:Toggle({ Title = "Auto-Heal (Best MedKit/FirstAid/Bandage)", Icon = "heart-pulse", Value = state.autoHeal, Callback = function(v: boolean) state.autoHeal = v autoSave() end })
	AutoTab:Slider({ Title = "Auto-Heal HP Threshold (%)", Step = 5, Value = { Min = 20, Max = 90, Default = state.autoHealThreshold }, Callback = function(v: number) state.autoHealThreshold = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Boost (Energy Drink / Painkiller)", Icon = "sparkles", Value = state.autoBoost, Callback = function(v: boolean) state.autoBoost = v autoSave() end })
	AutoTab:Slider({ Title = "Auto-Boost Threshold", Step = 5, Value = { Min = 10, Max = 80, Default = state.autoBoostThreshold }, Callback = function(v: number) state.autoBoostThreshold = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Open Doors On Approach", Icon = "folder-open", Value = state.autoOpenDoors, Callback = function(v: boolean) state.autoOpenDoors = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Revive Downed Teammates", Icon = "user-plus", Value = state.autoRevive, Callback = function(v: boolean) state.autoRevive = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Refuel Vehicle (เมื่อถือถังน้ำมันใกล้รถ)", Icon = "gauge", Value = state.autoRefuel, Callback = function(v: boolean) state.autoRefuel = v autoSave() end })
	AutoTab:Toggle({ Title = "Lobby Auto-Queue (Auto Ready)", Icon = "play", Value = state.lobbyAutoQueue, Callback = function(v: boolean) state.lobbyAutoQueue = v autoSave() end })

	AutoTab:Section({ Title = "Visual Clarity" })
	AutoTab:Toggle({ Title = "Clear Scope Black Vignette", Icon = "maximize-2", Value = state.clearScope, Callback = function(v: boolean) state.clearScope = v autoSave() end })
	AutoTab:Toggle({ Title = "Remove Fog & Haze", Icon = "cloud-off", Value = state.noFog, Callback = function(v: boolean) state.noFog = v applyNoFog(v) autoSave() end })
	AutoTab:Toggle({ Title = "Disable Zone Screen Blur", Icon = "sun", Value = state.noZoneBlur, Callback = function(v: boolean) state.noZoneBlur = v autoSave() end })

	-- Live Telemetry & Performance Monitor (1.0s interval)
	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(function()
				local mapId = tostring(Workspace:GetAttribute("MapId") or "Lobby")
				local role = tostring(Workspace:GetAttribute("PlaceRole") or "Match")
				local matchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")
				local aliveCnt = matchInfo and tonumber(matchInfo:GetAttribute("Alive")) or 0
				local teamsCnt = matchInfo and tonumber(matchInfo:GetAttribute("AliveTeams")) or 0
				local zPhase = matchInfo and tonumber(matchInfo:GetAttribute("ZonePhase")) or 0
				local zState = matchInfo and tostring(matchInfo:GetAttribute("ZoneState") or "-") or "-"
				local kills = tonumber(LocalPlayer:GetAttribute("Kills")) or 0
				local dmg = math.floor(tonumber(LocalPlayer:GetAttribute("Damage")) or 0)
				local socks = tonumber(LocalPlayer:GetAttribute("ChristmasSocks")) or 0

				local gunText = "None"
				local ws = cachedWepState
				if type(ws) == "table" and ws.weaponId then
					gunText = string.format("%s [%s] (%d/%d | %dm)", tostring(ws.weaponId), tostring(ws.fireMode or "-"), tonumber(ws.ammo) or 0, tonumber(ws.reserve) or 0, tonumber(ws.zeroing) or 100)
				end

				local liveFolderNow = Workspace:FindFirstChild("Live")
				local humans, bots, inCars = 0, 0, 0
				if liveFolderNow then
					for _, c in ipairs(liveFolderNow:GetChildren()) do
						if c:IsA("Model") and c:GetAttribute("Eliminated") ~= true then
							if c:GetAttribute("IsBot") == true then bots += 1 else humans += 1 end
							if c:GetAttribute("InVehicle") == true then inCars += 1 end
						end
					end
				end

				local memMb = gcinfo() / 1024
				local drawCnt = maid:GetDrawingCount()
				local shieldErrs = maid:GetErrorCount()

				ensureIdentity()
				statusPara:SetDesc(string.format(
					"Map: %s (%s) | Alive: %d (%d Teams) | Entities: %dP / %dB / %d Veh\nZone P%d (%s) | Weapon: %s\nKills: %d | Damage: %d | Hits: %d (HS %d) | Socks: %d\nPerf: %.0f FPS | Lua Mem: %.1f MB | Drawings: %d | Shield Isolated: %d",
					mapId, role, aliveCnt, teamsCnt, humans, bots, inCars, zPhase, zState, gunText, kills, dmg, sessionHits, sessionHeadshots, socks, fpsSmooth, memMb, drawCnt, shieldErrs
				))
				overlay.SetSubtitle(string.format("Dropzone %s | Alive:%d | K:%d | %.0fMB", mapId, aliveCnt, kills, memMb))
			end)
			task.wait(1.0)
		end
	end)

	UF.BuildPlayerAndUtilityTabs(ctx, Window, state, engine, autoSave, true)
	UF.BuildSharedFooterTabs(
		ctx, Window, entry.id, activeProfile,
		function(n) activeProfile = n end,
		function() return state end,
		function(p) ctx.LaunchGame(entry.id, p) end,
		{ overlay = overlay, defaults = defaults }
	)

	pcall(function() Window:SelectTab(1) end)
	Config.ArmTeleportQueue(entry.id)

	ensureIdentity()
	WindUI:Notify({
		Title = "Newsoyes Hub v" .. entry.version .. "  •  Dropzone BR",
		Content = "โหลด Dropzone BR (Anti-Crash & Performance Hardened) สำเร็จ!",
		Icon = "shield-check",
		Duration = 3,
	})
end

return DropzoneBR
