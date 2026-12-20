-- ============================================================
--  Newsoyes Hub | Dropzone Battle Royale (KOBALT / Deathmatch / Lobby)
--  Team: Newsoyes
--  Universe: 10769850944
--  Places: 97410220632721 (Lobby), 116409709288055 (KOBALT), 120106997279538 (Deathmatch)
--  Anti-Cheat Safe Full Suite — Strictly avoids Shared.AdminTools honeypots
-- ============================================================

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local DropzoneBR = {}

local METERS_PER_STUD = 0.36
local STUDS_PER_METER = 1 / 0.36
local DEFAULT_GRAVITY = 27.25
local MAX_ESP_SLOTS = 48
local MAX_WORLD_SLOTS = 48
local MAX_CHAM_HIGHLIGHTS = 18

local function ensureIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, 8)
	end
end

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		-- Combat / Aim Lock
		aimLock = true,
		aimTriggerMode = "Hold RMB",
		aimToggleKey = "Q",
		aimPart = "Head",
		aimSmooth = 0.30,
		aimSticky = true,
		aimFov = 180,
		aimMaxDist = 450,
		aimVisCheck = true,
		aimBallistics = true,
		aimLeadScale = 1.0,
		aimTargetPlayers = true,
		aimTargetBots = true,
		aimIgnoreKnocked = true,
		aimIgnoreParachute = false,
		showFovCircle = true,

		-- Gun Control & Triggerbot
		recoilControl = true,
		recoilReduction = 85,
		spreadControl = true,
		spreadReduction = 75,
		autoHoldBreath = true,
		triggerbot = false,
		triggerMaxDist = 180,
		triggerDelayMs = 35,
		autoFireOnLock = false,
		autoReload = true,

		-- Player & Bot ESP / Radar
		espEnabled = true,
		espMaxDist = 500,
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
		radarEnabled = true,
		radarSize = 150,
		radarRange = 250,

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

		-- Automation & QoL (Anti-Cheat Safe)
		autoLoot = true,
		autoLootUpgradesOnly = true,
		autoHeal = true,
		autoHealThreshold = 65,
		autoBoost = false,
		autoBoostThreshold = 35,
		autoOpenDoors = true,
		clearScope = false,
		noFog = false,
		noZoneBlur = true,
		lobbyAutoQueue = false,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

-- Safe lazy module resolver under ReplicatedStorage.RELOCATED_MODULES
local function findPath(root: Instance?, segments: { string }): Instance?
	local cur: Instance? = root
	for _, seg in ipairs(segments) do
		if not cur then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function safeRequire(root: Instance?, segments: { string }): any
	local inst = findPath(root, segments)
	if not inst or not inst:IsA("ModuleScript") then
		return nil
	end
	local ok, mod = pcall(require, inst)
	ensureIdentity()
	if ok and type(mod) == "table" then
		return mod
	end
	return nil
end

local HIGH_TIER_IDS: { [string]: boolean } = {
	Helmet2 = true,
	Helmet3 = true,
	Vest2 = true,
	Vest3 = true,
	Backpack2 = true,
	Backpack3 = true,
	MedKit = true,
	FirstAid = true,
	Adrenaline = true,
	Painkiller = true,
	Frag = true,
	AWM = true,
	M24 = true,
	Kar98k = true,
	Mk14 = true,
	Groza = true,
	AUG = true,
	M249 = true,
	HK416 = true,
	M416 = true,
	AKM = true,
	BerylM762 = true,
	SCARL = true,
	Vector = true,
	SKS = true,
	Mini14 = true,
	SLR = true,
	VSS = true,
	FlareGun = true,
}

local function isHighTierItem(itemId: string, cat: string, isWeapon: boolean): boolean
	if HIGH_TIER_IDS[itemId] then
		return true
	end
	if string.find(itemId, "3", 1, true) and (cat == "Helmet" or cat == "Vest" or cat == "Backpack") then
		return true
	end
	if string.find(itemId, "2", 1, true) and (cat == "Helmet" or cat == "Vest" or cat == "Backpack") then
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
	return isWeapon and (string.find(itemId, "Sniper", 1, true) ~= nil)
end

local function dirToYawPitch(dir: Vector3): (number, number)
	local u = dir.Unit
	local yaw = math.deg(math.atan2(-u.X, -u.Z))
	if yaw < 0 then
		yaw += 360
	end
	local pitch = math.deg(math.asin(math.clamp(u.Y, -1, 1)))
	return yaw, pitch
end

local function angleDeltaDeg(targetDeg: number, currentDeg: number): number
	return ((targetDeg - currentDeg + 540) % 360) - 180
end

local function ballisticsTimeFor(v0: number, drag: number, dist: number): number
	if dist <= 0 or v0 <= 1 then
		return 0
	end
	if drag < 0.0001 then
		return dist / v0
	end
	local ratio = 1 - (drag * dist) / v0
	if ratio <= 1e-5 then
		return dist / v0
	end
	return -math.log(ratio) / drag
end

local function ballisticsZeroRad(v0: number, drag: number, zeroStuds: number, gravity: number): number
	if zeroStuds <= 1 or v0 <= 1 then
		return 0
	end
	local t = ballisticsTimeFor(v0, drag, zeroStuds)
	return math.atan2(0.5 * gravity * t * t, zeroStuds)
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
	--  Game Services & Module Bindings (Safe for Lobby/KOBALT/DM)
	-- ============================================================
	local Reloc = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
	local CameraService = safeRequire(Reloc, { "Systems", "Presentation", "CameraSystem", "SystemPackage", "CameraClientService" })
	local WeaponService = safeRequire(Reloc, { "Systems", "Gameplay", "WeaponSystem", "SystemPackage", "WeaponClientService" })
	local WeaponStatsMod = safeRequire(Reloc, { "Systems", "Gameplay", "WeaponSystem", "SystemPackage", "WeaponStats" })
	local VehicleService = safeRequire(Reloc, { "Systems", "Gameplay", "VehicleSystem", "SystemPackage", "VehicleClientService" })
	local LootService = safeRequire(Reloc, { "Systems", "Gameplay", "LootSystem", "SystemPackage", "LootClientService" })
	local ItemConfigMod = safeRequire(Reloc, { "Systems", "Gameplay", "InventorySystem", "SystemPackage", "ItemConfig" })
	local HealService = safeRequire(Reloc, { "Systems", "Gameplay", "HealSystem", "SystemPackage", "HealClientService" })
	local DoorService = safeRequire(Reloc, { "Systems", "Gameplay", "DoorSystem", "SystemPackage", "DoorClientService" })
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
		Size = UDim2.fromOffset(665, 485),
		MinSize = Vector2.new(540, 380),
		MaxSize = Vector2.new(940, 660),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 174,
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
	Window:Tag({ Title = "AC-SAFE SUITE", Icon = "shield-check", Color = Color3.fromHex("#22C55E") })

	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})
	overlay.SetSubtitle("Dropzone BR  •  Team Newsoyes")

	local engine = UF.AttachEngine(maid, state)
	if state.fullbright then
		engine.ApplyFullbright(true)
	end
	if state.fpsBoost then
		engine.ApplyFpsBoost(true)
	end

	-- ============================================================
	--  Safe Recoil & Spread Overrides (Auto-Restored by Maid!)
	-- ============================================================
	if type(CameraService) == "table" then
		if type(CameraService.addRecoil) == "function" then
			local origAddRecoil = CameraService.addRecoil
			maid:Override(CameraService, "addRecoil", function(v: number?, h: number?)
				if state.recoilControl then
					local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
					if scale <= 0.001 then
						return
					end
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
					if scale <= 0.001 then
						return
					end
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
					if scale <= 0.001 then
						return
					end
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
				if scale <= 0.001 then
					return
				end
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

	-- ============================================================
	--  No-Fog & Lighting Restoration Helpers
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

	maid:Add(function()
		applyNoFog(false)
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
	if state.noFog then
		applyNoFog(true)
	end

	-- ============================================================
	--  Entity, Team & Visibility Helpers (Direct Attributes -> No Capability Loss)
	-- ============================================================
	local function getMyChar(): Model?
		local c = LocalPlayer.Character
		if c and c.Parent then
			return c
		end
		return nil
	end

	local function getMyTeamId(): number?
		local c = getMyChar()
		if c then
			local t = c:GetAttribute("TeamId")
			if type(t) == "number" then
				return t
			end
		end
		return nil
	end

	local function isSameTeam(char: Model, myTeamId: number?): boolean
		if myTeamId == nil then
			return false
		end
		local t = char:GetAttribute("TeamId")
		return type(t) == "number" and t == myTeamId
	end

	local function isAliveChar(char: Model): (boolean, Humanoid?, BasePart?)
		if not char or not char.Parent then
			return false, nil, nil
		end
		if char:GetAttribute("Eliminated") == true then
			return false, nil, nil
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return false, nil, nil
		end
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return false, hum, nil
		end
		return true, hum, root
	end

	local function getAimPartOf(char: Model, cam: Camera, pref: string): BasePart?
		local head = char:FindFirstChild("Head") :: BasePart?
		local torso = (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if pref == "Head" then
			return head or torso
		elseif pref == "Torso" then
			return torso or head
		else
			-- Nearest to crosshair center
			local vp = cam.ViewportSize
			local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
			local bestPart: BasePart? = nil
			local bestDist = math.huge
			for _, candidate in ipairs({ head, torso }) do
				if candidate then
					local sp, onScr = cam:WorldToViewportPoint(candidate.Position)
					if onScr and sp.Z > 0 then
						local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
						if d < bestDist then
							bestDist = d
							bestPart = candidate
						end
					end
				end
			end
			return bestPart or head or torso
		end
	end

	-- Cached visibility raycast filter (refreshed periodically to save CPU)
	local visParams = RaycastParams.new()
	visParams.FilterType = Enum.RaycastFilterType.Exclude
	visParams.IgnoreWater = true
	pcall(function()
		visParams.RespectCanCollide = true
	end)
	local lastFilterRefresh = 0
	local function refreshVisFilter(force: boolean?)
		local now = os.clock()
		if not force and (now - lastFilterRefresh) < 1.0 then
			return
		end
		lastFilterRefresh = now
		local list: { Instance } = {}
		local myChar = getMyChar()
		if myChar then
			table.insert(list, myChar)
		end
		for _, fname in ipairs({ "Live", "Loot", "FX", "Projectiles", "DeployFX", "GlassShards", "ZoneFX", "ChristmasSocks", "FootstepFX" }) do
			local f = Workspace:FindFirstChild(fname)
			if f then
				table.insert(list, f)
			end
		end
		visParams.FilterDescendantsInstances = list
	end

	local function hasLineOfSight(origin: Vector3, targetPos: Vector3): boolean
		refreshVisFilter(false)
		local diff = targetPos - origin
		local dist = diff.Magnitude
		if dist < 1 then
			return true
		end
		local res = Workspace:Raycast(origin, diff, visParams)
		if not res then
			return true
		end
		return res.Distance >= (dist - 1.5)
	end

	-- ============================================================
	--  Combat Runtime State (Aim Lock, Triggerbot, Auto-Fire, Breath)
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
				ensureIdentity()
			end
		end
	end

	local function stopScriptBreath()
		if breathHeldByScript then
			breathHeldByScript = false
			if type(InputService) == "table" and type(InputService.trigger) == "function" then
				pcall(InputService.trigger, "HoldBreath", "End")
				ensureIdentity()
			end
		end
	end

	maid:Add(stopScriptFire)
	maid:Add(stopScriptBreath)

	maid:Connect(UserInputService.InputBegan, function(input: InputObject, gpe: boolean)
		if gpe then
			return
		end
		local keyEnum = (Enum.KeyCode :: any)[state.aimToggleKey or "Q"]
		if keyEnum and input.KeyCode == keyEnum then
			aimToggleActive = not aimToggleActive
		end
	end)

	local function isAimTriggerHeld(): boolean
		if not state.aimLock then
			return false
		end
		local mode = state.aimTriggerMode or "Hold RMB"
		if mode == "Always" then
			return true
		elseif mode == "Toggle Key" then
			return aimToggleActive
		elseif mode == "ADS / Aim" then
			if type(CameraService) == "table" then
				local okA, ads = pcall(CameraService.isADS)
				local okH, aimH = pcall(CameraService.isAimHeld)
				ensureIdentity()
				return (okA and ads == true) or (okH and aimH == true)
			end
			return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		else
			return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		end
	end

	local function computeBallisticsPoint(origin: Vector3, part: BasePart, root: BasePart): Vector3
		local pos = part.Position
		if not state.aimBallistics then
			return pos
		end
		local stats: any = nil
		local wState: any = nil
		if type(WeaponService) == "table" then
			local ok1, s = pcall(WeaponService.getStats)
			local ok2, ws = pcall(WeaponService.getState)
			ensureIdentity()
			if ok1 and type(s) == "table" then
				stats = s
			end
			if ok2 and type(ws) == "table" then
				wState = ws
			end
		end
		if not stats or stats.isGun ~= true or type(stats.v0) ~= "number" or stats.v0 < 50 then
			return pos
		end

		local v0 = stats.v0
		local drag = tonumber(stats.drag) or 0
		local vel = root.AssemblyLinearVelocity
		local leadScale = tonumber(state.aimLeadScale) or 1.0

		local predicted = pos
		local dist = (predicted - origin).Magnitude
		local flightT = 0
		for _ = 1, 2 do
			flightT = math.clamp(ballisticsTimeFor(v0, drag, dist), 0, 2.5)
			predicted = pos + vel * (flightT * leadScale)
			dist = (predicted - origin).Magnitude
		end
		flightT = math.clamp(ballisticsTimeFor(v0, drag, dist), 0, 2.5)

		-- Compensate for gravity drop minus the game's built-in zeroing elevation
		local dropY = 0.5 * DEFAULT_GRAVITY * flightT * flightT
		local zeroMeters = (type(wState) == "table" and tonumber(wState.zeroing)) or 100
		local zeroStuds = zeroMeters * STUDS_PER_METER
		local zeroRad = ballisticsZeroRad(v0, drag, zeroStuds, DEFAULT_GRAVITY)
		local targetDropRad = math.atan2(dropY, math.max(dist, 1))
		local netRad = targetDropRad - zeroRad
		local netOffsetY = math.tan(netRad) * dist
		-- Clamp extreme close-range or huge-distance anomalies
		netOffsetY = math.clamp(netOffsetY, -4, 180)
		return predicted + Vector3.new(0, netOffsetY, 0)
	end

	-- ============================================================
	--  Drawing Pools (FOV Circle, Enemy ESP, Skeleton, 2D Radar, World ESP)
	-- ============================================================
	local fovCircle = maid:AddDrawing("Circle", {
		Thickness = 1.5,
		Color = Color3.fromRGB(0, 229, 255),
		Filled = false,
		Transparency = 0.85,
		Visible = false,
	})

	local zoneBanner = maid:AddDrawing("Text", {
		Size = 15,
		Center = true,
		Outline = true,
		Color = Color3.fromRGB(255, 196, 0),
		Visible = false,
	})

	local zoneArrowText = maid:AddDrawing("Text", {
		Size = 14,
		Center = true,
		Outline = true,
		Color = Color3.fromRGB(0, 229, 255),
		Visible = false,
	})

	local espSlots: { any } = {}
	local function getEspSlot(idx: number): any
		local slot = espSlots[idx]
		if slot then
			return slot
		end
		slot = {
			corners = {
				maid:AddDrawing("Line", { Thickness = 1.6, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.6, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.6, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.6, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.6, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.6, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.6, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.6, Visible = false }),
			},
			hpBg = maid:AddDrawing("Line", { Thickness = 3.5, Color = Color3.fromRGB(15, 15, 18), Visible = false }),
			hpFill = maid:AddDrawing("Line", { Thickness = 2.0, Color = Color3.fromRGB(46, 204, 113), Visible = false }),
			tracer = maid:AddDrawing("Line", { Thickness = 1.2, Transparency = 0.75, Visible = false }),
			nameText = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Visible = false }),
			subText = maid:AddDrawing("Text", { Size = 12, Center = true, Outline = true, Color = Color3.fromRGB(220, 232, 248), Visible = false }),
			bones = {
				maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
			},
		}
		espSlots[idx] = slot
		return slot
	end

	local function hideEspSlot(slot: any)
		for _, ln in ipairs(slot.corners) do
			if ln then ln.Visible = false end
		end
		if slot.hpBg then slot.hpBg.Visible = false end
		if slot.hpFill then slot.hpFill.Visible = false end
		if slot.tracer then slot.tracer.Visible = false end
		if slot.nameText then slot.nameText.Visible = false end
		if slot.subText then slot.subText.Visible = false end
		for _, b in ipairs(slot.bones) do
			if b then b.Visible = false end
		end
	end

	local worldSlots: { any } = {}
	local function getWorldSlot(idx: number): any
		local slot = worldSlots[idx]
		if slot then
			return slot
		end
		slot = {
			dot = maid:AddDrawing("Circle", { Radius = 3.5, Filled = true, Transparency = 0.9, Visible = false }),
			label = maid:AddDrawing("Text", { Size = 12, Center = true, Outline = true, Visible = false }),
		}
		worldSlots[idx] = slot
		return slot
	end

	local function hideWorldSlot(slot: any)
		if slot.dot then slot.dot.Visible = false end
		if slot.label then slot.label.Visible = false end
	end

	-- 2D Minimap Radar drawings
	local radarBg = maid:AddDrawing("Square", {
		Filled = true,
		Color = Color3.fromRGB(10, 14, 24),
		Transparency = 0.78,
		Visible = false,
	})
	local radarBorder = maid:AddDrawing("Square", {
		Filled = false,
		Thickness = 1.5,
		Color = Color3.fromRGB(0, 229, 255),
		Transparency = 0.85,
		Visible = false,
	})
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

	-- Highlight Chams manager (strictly capped to MAX_CHAM_HIGHLIGHTS)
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

	-- ============================================================
	--  World Targets Cache (Refreshed every 0.45s for 100+ FPS!)
	-- ============================================================
	type WorldMarker = {
		pos: Vector3,
		text: string,
		color: Color3,
		distM: number,
		priority: number,
	}
	local cachedWorldMarkers: { WorldMarker } = {}

	local function refreshWorldMarkers()
		local markers: { WorldMarker } = {}
		local cam = Workspace.CurrentCamera
		if not cam then
			cachedWorldMarkers = markers
			return
		end
		local myChar = getMyChar()
		local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
		local refPos = myRoot and myRoot.Position or cam.CFrame.Position

		-- 1) Active Supply Drop Planes / Markers
		if state.espCrates then
			if type(SupplyMarkersMod) == "table" and type(SupplyMarkersMod.list) == "function" then
				local ok, list = pcall(SupplyMarkersMod.list)
				ensureIdentity()
				if ok and type(list) == "table" then
					for _, m in ipairs(list) do
						local p = typeof(m.pos) == "Vector3" and m.pos or (typeof(m.position) == "Vector3" and m.position or nil)
						if p then
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							table.insert(markers, {
								pos = p,
								text = string.format("[AIRDROP] %.0fm", dm),
								color = Color3.fromRGB(255, 80, 110),
								distM = dm,
								priority = 1,
							})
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

		-- 2) Grenades / Projectiles Warning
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
							table.insert(markers, {
								pos = p + Vector3.new(0, 1, 0),
								text = string.format("[! %s !] %.0fm", pr.Name, dm),
								color = Color3.fromRGB(255, 50, 50),
								distM = dm,
								priority = 0,
							})
						end
					end
				end
			end
		end

		-- 3) Vehicles
		if state.espVehicles then
			local vehFolder = Workspace:FindFirstChild("Vehicles")
			if vehFolder then
				for _, vh in ipairs(vehFolder:GetChildren()) do
					if vh:IsA("Model") and vh:GetAttribute("Destroyed") ~= true then
						local okP, cf = pcall(vh.GetPivot, vh)
						if okP and cf then
							local p = cf.Position
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							if dm <= 600 then
								local dname = tostring(vh:GetAttribute("DisplayName") or vh.Name)
								local fuel = tonumber(vh:GetAttribute("Fuel")) or 0
								local hp = tonumber(vh:GetAttribute("Health")) or 0
								local maxHp = tonumber(vh:GetAttribute("MaxHealth")) or 1
								local hpPct = math.floor(math.clamp(hp / math.max(maxHp, 1), 0, 1) * 100)
								table.insert(markers, {
									pos = p + Vector3.new(0, 4, 0),
									text = string.format("[%s] %d%%HP %d%%F %.0fm", dname, hpPct, math.floor(fuel), dm),
									color = Color3.fromRGB(56, 189, 248),
									distM = dm,
									priority = 4,
								})
							end
						end
					end
				end
			end
		end

		-- 4) Christmas Socks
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
							table.insert(markers, {
								pos = p + Vector3.new(0, 1.5, 0),
								text = string.format("[SOCK] %.0fm", dm),
								color = Color3.fromRGB(244, 114, 182),
								distM = dm,
								priority = 2,
							})
						end
					end
				end
			end
		end

		-- 5) Recall Towers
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
							table.insert(markers, {
								pos = p + Vector3.new(0, 12, 0),
								text = string.format("[RECALL:%s] %.0fm", st, dm),
								color = Color3.fromRGB(168, 85, 247),
								distM = dm,
								priority = 5,
							})
						end
					end
				end
			end
		end

		-- 6) Ground Loot (Filtered by tier & distance)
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
						ensureIdentity()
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
									ensureIdentity()
									if okC and type(cVal) == "string" then cat = cVal end
									if okD and type(dVal) == "string" then dName = dVal end
								end
								if isWep then
									cat = "Weapon"
								end

								local include = false
								if tierMode == "All" then
									include = true
								elseif tierMode == "Weapons + Gear" then
									include = isWep or cat == "Helmet" or cat == "Vest" or cat == "Backpack"
								elseif tierMode == "Meds + Armor" then
									include = cat == "Heal" or cat == "Boost" or cat == "Helmet" or cat == "Vest" or cat == "Backpack"
								else
									include = isHighTierItem(itemId, cat, isWep)
								end

								if include then
									local col = Color3.fromRGB(250, 204, 21)
									if isWep then
										col = Color3.fromRGB(251, 146, 60)
									elseif cat == "Heal" or cat == "Boost" then
										col = Color3.fromRGB(74, 222, 128)
									elseif cat == "Helmet" or cat == "Vest" or cat == "Backpack" then
										col = Color3.fromRGB(96, 165, 250)
									elseif cat == "Attachment" then
										col = Color3.fromRGB(192, 132, 252)
									end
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
			if a.priority ~= b.priority then
				return a.priority < b.priority
			end
			return a.distM < b.distM
		end)
		cachedWorldMarkers = markers
	end

	-- ============================================================
	--  Main Render Loop (Aim Lock + Triggerbot + ESP + Radar + Zone)
	-- ============================================================
	local function renderStep(dt: number)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end

		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local myChar = getMyChar()
		local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
		local myPos = myRoot and myRoot.Position or cam.CFrame.Position
		local myTeamId = getMyTeamId()

		-- Camera mode guard (skip aiming in Lobby/Spectate/Deploy or when cursor unlocked)
		local camMode = "TPP"
		local isAds = false
		if type(CameraService) == "table" then
			local okM, m = pcall(CameraService.getMode)
			local okA, a = pcall(CameraService.isADS)
			ensureIdentity()
			if okM and type(m) == "string" then camMode = m end
			if okA then isAds = a == true end
		end
		local inCombatView = (camMode ~= "Lobby" and camMode ~= "Spectate" and camMode ~= "Deploy")
			and (myChar == nil or myChar:GetAttribute("Deploy") == nil)

		-- Auto Hold Breath while ADS
		if state.autoHoldBreath and inCombatView and isAds then
			if not breathHeldByScript and type(InputService) == "table" and type(InputService.trigger) == "function" then
				breathHeldByScript = true
				pcall(InputService.trigger, "HoldBreath", "Begin")
				ensureIdentity()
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

		-- FOV Circle
		if fovCircle then
			fovCircle.Visible = state.aimLock and state.showFovCircle and inCombatView
			if fovCircle.Visible then
				fovCircle.Position = center
				fovCircle.Radius = tonumber(state.aimFov) or 180
				fovCircle.Color = lockedTargetChar and Color3.fromRGB(255, 75, 95) or Color3.fromRGB(0, 229, 255)
			end
		end

		-- Gather live entities from Workspace.Live
		local liveFolder = Workspace:FindFirstChild("Live")
		local espUsed = 0
		local radarUsed = 0
		local chamCandidates: { { char: Model, distM: number, isTeammate: boolean, isBot: boolean, isKnocked: boolean } } = {}

		local aimActive = isAimTriggerHeld() and inCombatView
			and (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
		local aimOrigin = cam.CFrame.Position
		if type(CameraService) == "table" and type(CameraService.getAimFrom) == "function" then
			local okO, af = pcall(CameraService.getAimFrom)
			ensureIdentity()
			if okO and typeof(af) == "Vector3" then
				aimOrigin = af
			end
		end

		local fovRadius = tonumber(state.aimFov) or 180
		local aimMaxDistM = tonumber(state.aimMaxDist) or 450
		local espMaxDistM = tonumber(state.espMaxDist) or 500

		local bestTargetChar: Model? = nil
		local bestTargetPart: BasePart? = nil
		local bestTargetRoot: BasePart? = nil
		local bestTargetScore = math.huge
		local stickyStillValid = false
		local stickyPart: BasePart? = nil
		local stickyRoot: BasePart? = nil

		-- Setup Radar Frame
		local showRadar = state.radarEnabled and inCombatView and liveFolder ~= nil
		local rSize = tonumber(state.radarSize) or 150
		local rRangeM = tonumber(state.radarRange) or 250
		local rPosX = 18
		local rPosY = vp.Y - rSize - 22
		local rCenterX = rPosX + rSize * 0.5
		local rCenterY = rPosY + rSize * 0.5
		local camLookFlat = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if camLookFlat.Magnitude < 0.001 then
			camLookFlat = Vector3.new(0, 0, -1)
		else
			camLookFlat = camLookFlat.Unit
		end
		local camRightFlat = Vector3.new(-camLookFlat.Z, 0, camLookFlat.X)

		if radarBg and radarBorder and radarCrossH and radarCrossV and radarSelf then
			radarBg.Visible = showRadar
			radarBorder.Visible = showRadar
			radarCrossH.Visible = showRadar
			radarCrossV.Visible = showRadar
			radarSelf.Visible = showRadar
			if showRadar then
				radarBg.Position = Vector2.new(rPosX, rPosY)
				radarBg.Size = Vector2.new(rSize, rSize)
				radarBorder.Position = Vector2.new(rPosX, rPosY)
				radarBorder.Size = Vector2.new(rSize, rSize)
				radarCrossH.From = Vector2.new(rPosX, rCenterY)
				radarCrossH.To = Vector2.new(rPosX + rSize, rCenterY)
				radarCrossV.From = Vector2.new(rCenterX, rPosY)
				radarCrossV.To = Vector2.new(rCenterX, rPosY + rSize)
				radarSelf.Position = Vector2.new(rCenterX, rCenterY)
			end
		end

		local triggerCandidate = false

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
						local distStuds = (root.Position - myPos).Magnitude
						local distM = distStuds * METERS_PER_STUD

						-- 2D Radar Blip
						if showRadar and radarUsed < MAX_ESP_SLOTS and distM <= rRangeM then
							if (teammate and state.espShowTeammates) or (not teammate and ((isBot and state.espShowBots) or (not isBot and state.espShowPlayers))) then
								local delta = root.Position - myPos
								local fwd = delta:Dot(camLookFlat) * METERS_PER_STUD
								local rgt = delta:Dot(camRightFlat) * METERS_PER_STUD
								local halfR = (rSize * 0.5) - 5
								local bx = rCenterX + math.clamp(rgt / rRangeM, -1, 1) * halfR
								local by = rCenterY - math.clamp(fwd / rRangeM, -1, 1) * halfR
								radarUsed += 1
								local blip = getRadarBlip(radarUsed)
								if blip then
									blip.Position = Vector2.new(bx, by)
									blip.Color = teammate and Color3.fromRGB(52, 211, 153)
										or (isKnocked and Color3.fromRGB(250, 204, 21)
										or (isBot and Color3.fromRGB(251, 146, 60) or Color3.fromRGB(255, 59, 92)))
									blip.Visible = true
								end
							end
						end

						-- Aim Lock Target Selection
						if aimActive and not teammate and distM <= aimMaxDistM then
							local allowAim = ((isBot and state.aimTargetBots) or (not isBot and state.aimTargetPlayers))
								and (not (state.aimIgnoreKnocked and isKnocked))
								and (not (state.aimIgnoreParachute and isPara))
							if allowAim then
								local part = getAimPartOf(char, cam, state.aimPart or "Head")
								if part then
									local sp, onScr = cam:WorldToViewportPoint(part.Position)
									if onScr and sp.Z > 0 then
										local screenDist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
										local effectiveFov = (state.aimSticky and char == lockedTargetChar) and (fovRadius * 1.35) or fovRadius
										if screenDist <= effectiveFov then
											local visibleOk = (not state.aimVisCheck) or hasLineOfSight(aimOrigin, part.Position)
											if visibleOk then
												if state.aimSticky and char == lockedTargetChar then
													stickyStillValid = true
													stickyPart = part
													stickyRoot = root
												end
												if screenDist < bestTargetScore then
													bestTargetScore = screenDist
													bestTargetChar = char
													bestTargetPart = part
													bestTargetRoot = root
												end
											end
										end
									end
								end
							end
						end

						-- Triggerbot Crosshair Check (tight cone on enemy)
						if (state.triggerbot and not state.autoFireOnLock) and inCombatView and not teammate and distM <= (tonumber(state.triggerMaxDist) or 180) then
							local allowTrig = ((isBot and state.aimTargetBots) or (not isBot and state.aimTargetPlayers))
								and (not (state.aimIgnoreKnocked and isKnocked))
							if allowTrig then
								local head = char:FindFirstChild("Head") :: BasePart?
								local torso = (char:FindFirstChild("Torso") or root) :: BasePart?
								for _, checkPart in ipairs({ head, torso }) do
									if checkPart then
										local sp, onScr = cam:WorldToViewportPoint(checkPart.Position)
										if onScr and sp.Z > 0 then
											local pxTol = math.clamp(950 / math.max(sp.Z, 8), 7, 36)
											if (Vector2.new(sp.X, sp.Y) - center).Magnitude <= pxTol then
												if hasLineOfSight(aimOrigin, checkPart.Position) then
													triggerCandidate = true
													break
												end
											end
										end
									end
								end
							end
						end

						-- Player / Bot ESP
						if state.espEnabled and distM <= espMaxDistM then
							local showEnt = (teammate and state.espShowTeammates)
								or (not teammate and ((isBot and state.espShowBots) or (not isBot and state.espShowPlayers)))
							if showEnt then
								if state.espChams then
									table.insert(chamCandidates, {
										char = char,
										distM = distM,
										isTeammate = teammate,
										isBot = isBot,
										isKnocked = isKnocked,
									})
								end

								if espUsed < MAX_ESP_SLOTS then
									local head = char:FindFirstChild("Head") :: BasePart?
									local topWorld = (head and head.Position or (root.Position + Vector3.new(0, 1.5, 0))) + Vector3.new(0, 0.9, 0)
									local botWorld = root.Position - Vector3.new(0, 3.0, 0)
									local topSp, topOn = cam:WorldToViewportPoint(topWorld)
									local botSp, botOn = cam:WorldToViewportPoint(botWorld)
									if (topOn or botOn) and topSp.Z > 0 and botSp.Z > 0 then
										espUsed += 1
										local slot = getEspSlot(espUsed)
										local boxH = math.max(math.abs(botSp.Y - topSp.Y), 10)
										local boxW = boxH * 0.56
										local cx = (topSp.X + botSp.X) * 0.5
										local x1 = cx - boxW * 0.5
										local x2 = cx + boxW * 0.5
										local y1 = math.min(topSp.Y, botSp.Y)
										local y2 = y1 + boxH

										local mainColor = teammate and Color3.fromRGB(52, 211, 153)
											or (char == lockedTargetChar and Color3.fromRGB(0, 229, 255)
											or (isKnocked and Color3.fromRGB(250, 204, 21)
											or (isBot and Color3.fromRGB(251, 146, 60) or Color3.fromRGB(255, 59, 92))))

										-- 8-Corner Brackets
										if state.espBoxes then
											local cLen = math.clamp(boxW * 0.28, 4, 16)
											local cs = slot.corners
											-- Top-Left
											cs[1].From = Vector2.new(x1, y1); cs[1].To = Vector2.new(x1 + cLen, y1)
											cs[2].From = Vector2.new(x1, y1); cs[2].To = Vector2.new(x1, y1 + cLen)
											-- Top-Right
											cs[3].From = Vector2.new(x2, y1); cs[3].To = Vector2.new(x2 - cLen, y1)
											cs[4].From = Vector2.new(x2, y1); cs[4].To = Vector2.new(x2, y1 + cLen)
											-- Bottom-Left
											cs[5].From = Vector2.new(x1, y2); cs[5].To = Vector2.new(x1 + cLen, y2)
											cs[6].From = Vector2.new(x1, y2); cs[6].To = Vector2.new(x1, y2 - cLen)
											-- Bottom-Right
											cs[7].From = Vector2.new(x2, y2); cs[7].To = Vector2.new(x2 - cLen, y2)
											cs[8].From = Vector2.new(x2, y2); cs[8].To = Vector2.new(x2, y2 - cLen)
											for _, ln in ipairs(cs) do
												ln.Color = mainColor
												ln.Visible = true
											end
										else
											for _, ln in ipairs(slot.corners) do
												ln.Visible = false
											end
										end

										-- Health Bar
										if state.espHealth then
											local hpFrac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
											local barX = x1 - 5
											slot.hpBg.From = Vector2.new(barX, y1)
											slot.hpBg.To = Vector2.new(barX, y2)
											slot.hpBg.Visible = true
											slot.hpFill.From = Vector2.new(barX, y2)
											slot.hpFill.To = Vector2.new(barX, y2 - boxH * hpFrac)
											slot.hpFill.Color = Color3.fromRGB(math.floor(255 * (1 - hpFrac)), math.floor(235 * hpFrac), 70)
											slot.hpFill.Visible = true
										else
											slot.hpBg.Visible = false
											slot.hpFill.Visible = false
										end

										-- Tracer
										if state.espTracers and not teammate then
											slot.tracer.From = Vector2.new(center.X, vp.Y)
											slot.tracer.To = Vector2.new(cx, y2)
											slot.tracer.Color = mainColor
											slot.tracer.Visible = true
										else
											slot.tracer.Visible = false
										end

										-- Name + Distance + Status Tags
										if state.espNames then
											local dName = tostring(char:GetAttribute("DisplayName") or char.Name)
											local tag = ""
											if teammate then
												tag = "[TEAM] "
											elseif isBot then
												tag = "[BOT] "
											end
											if isKnocked then
												tag = tag .. "[DOWN] "
											elseif isPara then
												tag = tag .. "[AIR] "
											end
											slot.nameText.Text = string.format("%s%s  %.0fm", tag, dName, distM)
											slot.nameText.Position = Vector2.new(cx, y1 - 15)
											slot.nameText.Color = mainColor
											slot.nameText.Visible = true
										else
											slot.nameText.Visible = false
										end

										-- Equipped Gun + Helmet / Vest Tier Badge
										if state.espWeaponGear then
											local gun = tostring(char:GetAttribute("Equipped") or "")
											local hLv = tonumber(char:GetAttribute("HelmetLevel")) or 0
											local vLv = tonumber(char:GetAttribute("VestLevel")) or 0
											local infoParts: { string } = {}
											if gun ~= "" then
												table.insert(infoParts, gun)
											end
											if hLv > 0 or vLv > 0 then
												table.insert(infoParts, string.format("H%d/V%d", hLv, vLv))
											end
											if #infoParts > 0 then
												slot.subText.Text = table.concat(infoParts, " | ")
												slot.subText.Position = Vector2.new(cx, y2 + 2)
												slot.subText.Visible = true
											else
												slot.subText.Visible = false
											end
										else
											slot.subText.Visible = false
										end

										-- Skeleton (R6 & R15 fallback)
										if state.espSkeleton then
											local torso = (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")) :: BasePart?
											local lArm = (char:FindFirstChild("Left Arm") or char:FindFirstChild("LeftUpperArm")) :: BasePart?
											local rArm = (char:FindFirstChild("Right Arm") or char:FindFirstChild("RightUpperArm")) :: BasePart?
											local lLeg = (char:FindFirstChild("Left Leg") or char:FindFirstChild("LeftUpperLeg")) :: BasePart?
											local rLeg = (char:FindFirstChild("Right Leg") or char:FindFirstChild("RightUpperLeg")) :: BasePart?
											local pairsList = {
												{ head, torso },
												{ torso, lArm },
												{ torso, rArm },
												{ torso, lLeg },
												{ torso, rLeg },
											}
											for bi, bp in ipairs(pairsList) do
												local ln = slot.bones[bi]
												if ln and bp[1] and bp[2] then
													local p1, on1 = cam:WorldToViewportPoint(bp[1].Position)
													local p2, on2 = cam:WorldToViewportPoint(bp[2].Position)
													if (on1 or on2) and p1.Z > 0 and p2.Z > 0 then
														ln.From = Vector2.new(p1.X, p1.Y)
														ln.To = Vector2.new(p2.X, p2.Y)
														ln.Color = mainColor
														ln.Visible = true
													else
														ln.Visible = false
													end
												elseif ln then
													ln.Visible = false
												end
											end
										else
											for _, ln in ipairs(slot.bones) do
												ln.Visible = false
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end

		-- Hide unused ESP & Radar slots
		for i = espUsed + 1, #espSlots do
			hideEspSlot(espSlots[i])
		end
		for i = radarUsed + 1, #radarBlips do
			if radarBlips[i] then
				radarBlips[i].Visible = false
			end
		end

		-- Update Highlight Chams (capped to MAX_CHAM_HIGHLIGHTS closest)
		if state.espEnabled and state.espChams then
			table.sort(chamCandidates, function(a, b) return a.distM < b.distM end)
			local keepMap: { [Model]: boolean } = {}
			local limit = math.min(#chamCandidates, MAX_CHAM_HIGHLIGHTS)
			for i = 1, limit do
				local c = chamCandidates[i]
				keepMap[c.char] = true
				local hl = activeChams[c.char]
				if not hl or not hl.Parent then
					hl = Instance.new("Highlight")
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.FillTransparency = 0.65
					hl.OutlineTransparency = 0.1
					hl.Adornee = c.char
					hl.Parent = chamFolder
					activeChams[c.char] = hl
				end
				local col = c.isTeammate and Color3.fromRGB(52, 211, 153)
					or (c.isKnocked and Color3.fromRGB(250, 204, 21)
					or (c.isBot and Color3.fromRGB(251, 146, 60) or Color3.fromRGB(255, 59, 92)))
				hl.FillColor = col
				hl.OutlineColor = col
			end
			for m, hl in pairs(activeChams) do
				if not keepMap[m] then
					pcall(function() hl:Destroy() end)
					activeChams[m] = nil
				end
			end
		elseif next(activeChams) ~= nil then
			clearAllChams()
		end

		-- Apply Camera Aim Lock via Native CameraClientService.setViewAngles
		if aimActive then
			if stickyStillValid and stickyPart and stickyRoot then
				bestTargetChar = lockedTargetChar
				bestTargetPart = stickyPart
				bestTargetRoot = stickyRoot
			else
				lockedTargetChar = bestTargetChar
			end
		else
			lockedTargetChar = nil
		end

		if aimActive and bestTargetChar and bestTargetPart and bestTargetRoot and type(CameraService) == "table" and type(CameraService.setViewAngles) == "function" then
			local aimPt = computeBallisticsPoint(aimOrigin, bestTargetPart, bestTargetRoot)
			local dir = aimPt - aimOrigin
			if dir.Magnitude > 0.1 then
				local targetYaw, targetPitch = dirToYawPitch(dir)
				local okY, curYaw = pcall(CameraService.getYaw)
				local okP, curPitch = pcall(CameraService.getPitch)
				ensureIdentity()
				if okY and okP and type(curYaw) == "number" and type(curPitch) == "number" then
					local smooth = math.clamp(tonumber(state.aimSmooth) or 0.30, 0.05, 1.0)
					local alpha = smooth >= 0.98 and 1.0 or math.clamp(1 - math.exp(-smooth * 32 * math.max(dt, 0.001)), 0.02, 1.0)
					local newYaw = (curYaw + angleDeltaDeg(targetYaw, curYaw) * alpha) % 360
					local newPitch = math.clamp(curPitch + (targetPitch - curPitch) * alpha, -85, 85)
					pcall(CameraService.setViewAngles, newYaw, newPitch)
					ensureIdentity()
				end
			end
		end

		-- Auto-Fire on Lock / Triggerbot
		local shouldFireNow = false
		if state.autoFireOnLock and aimActive and bestTargetChar ~= nil then
			shouldFireNow = true
		elseif state.triggerbot and triggerCandidate then
			shouldFireNow = true
		end

		if shouldFireNow and inCombatView then
			local now = os.clock()
			if triggerAcquireAt == 0 then
				triggerAcquireAt = now
			end
			local delaySec = math.clamp(tonumber(state.triggerDelayMs) or 35, 0, 300) / 1000
			if (now - triggerAcquireAt) >= delaySec then
				if not triggerFiring and type(InputService) == "table" and type(InputService.trigger) == "function" then
					triggerFiring = true
					pcall(InputService.trigger, "Fire", "Begin")
					ensureIdentity()
				end
			end
		else
			triggerAcquireAt = 0
			stopScriptFire()
		end

		-- World Markers Rendering
		local wUsed = 0
		if inCombatView then
			for _, mk in ipairs(cachedWorldMarkers) do
				if wUsed >= MAX_WORLD_SLOTS then
					break
				end
				local sp, onScr = cam:WorldToViewportPoint(mk.pos)
				if onScr and sp.Z > 0 then
					wUsed += 1
					local ws = getWorldSlot(wUsed)
					ws.dot.Position = Vector2.new(sp.X, sp.Y)
					ws.dot.Color = mk.color
					ws.dot.Visible = true
					ws.label.Text = mk.text
					ws.label.Position = Vector2.new(sp.X, sp.Y - 14)
					ws.label.Color = mk.color
					ws.label.Visible = true
				end
			end
		end
		for i = wUsed + 1, #worldSlots do
			hideWorldSlot(worldSlots[i])
		end

		-- Safe Zone & Red Barrage HUD Indicators
		if state.espZoneInfo and inCombatView then
			local matchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")
			if matchInfo then
				local outside = false
				local distOutM = 0
				if type(ZoneService) == "table" then
					local okO, o = pcall(ZoneService.isOutside)
					local okD, d = pcall(ZoneService.getDistanceOutside)
					ensureIdentity()
					if okO then outside = o == true end
					if okD and type(d) == "number" then distOutM = d * METERS_PER_STUD end
				end

				local bR = tonumber(matchInfo:GetAttribute("BarrageR")) or -1
				local inBarrage = false
				if bR > 0 then
					local bCX = tonumber(matchInfo:GetAttribute("BarrageCX")) or 0
					local bCZ = tonumber(matchInfo:GetAttribute("BarrageCZ")) or 0
					local dB = Vector2.new(myPos.X - bCX, myPos.Z - bCZ).Magnitude
					inBarrage = dB <= (bR + 40)
				end

				if inBarrage then
					zoneBanner.Text = "!! RED BARRAGE ARTILLERY ZONE - TAKE COVER !!"
					zoneBanner.Color = Color3.fromRGB(255, 65, 65)
					zoneBanner.Position = Vector2.new(center.X, 74)
					zoneBanner.Visible = true
				elseif outside then
					zoneBanner.Text = string.format("OUTSIDE SAFE ZONE (%.0fm) - HEAD TO SAFE CENTER", distOutM)
					zoneBanner.Color = Color3.fromRGB(255, 196, 0)
					zoneBanner.Position = Vector2.new(center.X, 74)
					zoneBanner.Visible = true
				else
					zoneBanner.Visible = false
				end

				-- Show on-screen beacon for Next Safe Zone center when outside
				local nextR = tonumber(matchInfo:GetAttribute("ZoneNextR")) or -1
				local zCX = nextR > 0 and (tonumber(matchInfo:GetAttribute("ZoneNextCX")) or 0) or (tonumber(matchInfo:GetAttribute("ZoneCX")) or 0)
				local zCZ = nextR > 0 and (tonumber(matchInfo:GetAttribute("ZoneNextCZ")) or 0) or (tonumber(matchInfo:GetAttribute("ZoneCZ")) or 0)
				if outside and (zCX ~= 0 or zCZ ~= 0) then
					local zWorld = Vector3.new(zCX, myPos.Y + 25, zCZ)
					local zDistM = Vector2.new(zCX - myPos.X, zCZ - myPos.Z).Magnitude * METERS_PER_STUD
					local zSp, zOn = cam:WorldToViewportPoint(zWorld)
					if zOn and zSp.Z > 0 then
						zoneArrowText.Text = string.format("[SAFE ZONE CENTER] %.0fm", zDistM)
						zoneArrowText.Position = Vector2.new(math.clamp(zSp.X, 80, vp.X - 80), math.clamp(zSp.Y, 95, vp.Y - 60))
						zoneArrowText.Visible = true
					else
						zoneArrowText.Visible = false
					end
				else
					zoneArrowText.Visible = false
				end
			else
				zoneBanner.Visible = false
				zoneArrowText.Visible = false
			end
		else
			if zoneBanner then zoneBanner.Visible = false end
			if zoneArrowText then zoneArrowText.Visible = false end
		end
	end

	maid:BindRenderStep("NewsoyesDropzoneBRRender", Enum.RenderPriority.Camera.Value + 5, renderStep)

	-- ============================================================
	--  Background Loops: World Cache, Smart Auto-Loot, Auto-Heal, Doors, Reload, Scope, Lobby
	-- ============================================================
	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(refreshWorldMarkers)
			task.wait(0.45)
		end
	end)

	-- Smart Auto-Loot (100% legitimate LootClientService.getNearby() reach!)
	local recentPickups: { [number]: number } = {}
	maid:Spawn(function()
		while maid:IsAlive() do
			if state.autoLoot and type(LootService) == "table" and type(LootService.getNearby) == "function" and type(LootService.pickUp) == "function" then
				pcall(function()
					local char = getMyChar()
					if not char or char:GetAttribute("Knocked") == true or char:GetAttribute("Deploy") ~= nil or char:GetAttribute("InVehicle") == true then
						return
					end
					if triggerFiring then
						return
					end
					local nearby = LootService.getNearby()
					ensureIdentity()
					if type(nearby) ~= "table" then
						return
					end
					local now = os.clock()
					for _, item in ipairs(nearby) do
						local uid = item.uid
						if type(uid) == "number" and (not recentPickups[uid] or (now - recentPickups[uid]) > 0.85) then
							local canTake = tonumber(item.canTake) or 0
							local isWeapon = item.weapon ~= nil
							local cat = tostring(item.category or "")
							local shouldPick = false
							if state.autoLootUpgradesOnly then
								if item.upgrade == true then
									shouldPick = true
								elseif not isWeapon and item.need == true and canTake > 0 then
									shouldPick = true
								elseif (cat == "Heal" or cat == "Boost") and canTake > 0 then
									shouldPick = true
								end
							else
								if not isWeapon and canTake > 0 then
									shouldPick = true
								elseif item.upgrade == true then
									shouldPick = true
								end
							end
							if shouldPick then
								recentPickups[uid] = now
								pcall(LootService.pickUp, uid)
								ensureIdentity()
								break
							end
						end
					end
				end)
			end
			task.wait(0.20)
		end
	end)

	-- Auto-Heal, Auto-Boost, Auto-Open Doors, Auto-Reload, Clear Scope, Lobby Auto-Queue
	local lastDoorToggleAt = 0
	local lastHealTryAt = 0
	local lastReloadTryAt = 0
	local lastQueueTryAt = 0

	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(function()
				local now = os.clock()
				local char = getMyChar()
				local alive, hum = false, nil
				if char then
					alive, hum = isAliveChar(char)
				end

				-- Clear Scope Overlay (keeps crosshair reticle, hides black mask frames)
				local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
				if pgui then
					local scopeGui = pgui:FindFirstChild("CombatScope")
					if scopeGui and scopeGui:IsA("ScreenGui") then
						for _, d in ipairs(scopeGui:GetDescendants()) do
							if d:IsA("Frame") and d.BackgroundColor3 == Color3.new(0, 0, 0) and d.Size.X.Scale >= 0.4 then
								if state.clearScope then
									if d:GetAttribute("_nyOrigBgT") == nil then
										d:SetAttribute("_nyOrigBgT", d.BackgroundTransparency)
									end
									d.BackgroundTransparency = 1
								elseif d:GetAttribute("_nyOrigBgT") ~= nil then
									d.BackgroundTransparency = tonumber(d:GetAttribute("_nyOrigBgT")) or 0
								end
							end
						end
					end
				end

				-- Auto-Heal & Auto-Boost
				if alive and hum and char and char:GetAttribute("Knocked") ~= true and char:GetAttribute("Deploy") == nil and char:GetAttribute("UsingItem") == nil then
					if type(HealService) == "table" and type(HealService.useBest) == "function" and (now - lastHealTryAt) > 1.2 then
						local hState = type(HealService.getState) == "function" and HealService.getState() or nil
						ensureIdentity()
						if hState == nil and not triggerFiring then
							local hpPct = (hum.Health / math.max(hum.MaxHealth, 1)) * 100
							if state.autoHeal and hpPct <= (tonumber(state.autoHealThreshold) or 65) then
								lastHealTryAt = now
								pcall(HealService.useBest, "Heal")
								ensureIdentity()
							elseif state.autoBoost then
								local boost = tonumber(char:GetAttribute("Boost")) or 0
								if boost <= (tonumber(state.autoBoostThreshold) or 35) then
									lastHealTryAt = now
									pcall(HealService.useBest, "Boost")
									ensureIdentity()
								end
							end
						end
					end

					-- Auto-Open Doors
					if state.autoOpenDoors and type(DoorService) == "table" and type(DoorService.getTarget) == "function" and type(DoorService.toggle) == "function" then
						if (now - lastDoorToggleAt) > 0.65 then
							local doorTarget = DoorService.getTarget()
							ensureIdentity()
							if typeof(doorTarget) == "Instance" and doorTarget:GetAttribute("Open") ~= true then
								lastDoorToggleAt = now
								pcall(DoorService.toggle)
								ensureIdentity()
							end
						end
					end

					-- Auto-Reload
					if state.autoReload and type(WeaponService) == "table" and type(WeaponService.getState) == "function" and type(WeaponService.reload) == "function" then
						if (now - lastReloadTryAt) > 0.7 then
							local ws = WeaponService.getState()
							ensureIdentity()
							if type(ws) == "table" and ws.isGun == true and ws.reloading ~= true and (tonumber(ws.ammo) or 0) <= 0 and (tonumber(ws.reserve) or 0) > 0 then
								lastReloadTryAt = now
								pcall(WeaponService.reload)
								ensureIdentity()
							end
						end
					end
				end

				-- Lobby Auto-Queue
				if state.lobbyAutoQueue and type(LobbyService) == "table" and type(LobbyService.isInLobby) == "function" and (now - lastQueueTryAt) > 3.0 then
					local okIn, inLobby = pcall(LobbyService.isInLobby)
					ensureIdentity()
					if okIn and inLobby == true and LocalPlayer:GetAttribute("Ready") ~= true then
						lastQueueTryAt = now
						if type(LobbyService.ready) == "function" then
							pcall(LobbyService.ready)
							ensureIdentity()
						end
					end
				end
			end)
			task.wait(0.25)
		end
	end)

	-- ============================================================
	--  WindUI Tabs & Controls
	-- ============================================================
	local CombatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })
	CombatTab:Section({ Title = "Ballistics Camera Aim Lock (Anti-Cheat Safe)" })
	CombatTab:Toggle({
		Title = "Enable Aim Lock",
		Desc = "ใช้ CameraClientService ของเกมโดยตรง (เนียนไม่กระตุก)",
		Icon = "crosshair",
		Value = state.aimLock,
		Callback = function(v: boolean) state.aimLock = v autoSave() end,
	})
	CombatTab:Dropdown({
		Title = "Aim Activation Mode",
		Values = { "Hold RMB", "ADS / Aim", "Toggle Key", "Always" },
		Value = state.aimTriggerMode,
		Callback = function(v: string) state.aimTriggerMode = v autoSave() end,
	})
	CombatTab:Dropdown({
		Title = "Target Hitbox Part",
		Values = { "Head", "Torso", "Nearest" },
		Value = state.aimPart,
		Callback = function(v: string) state.aimPart = v autoSave() end,
	})
	CombatTab:Slider({
		Title = "Aim Smoothness (0.1 = Legit, 1.0 = Snap)",
		Step = 0.05,
		Value = { Min = 0.05, Max = 1.0, Default = state.aimSmooth },
		Callback = function(v: number) state.aimSmooth = v autoSave() end,
	})
	CombatTab:Slider({
		Title = "Aim FOV Radius (px)",
		Step = 10,
		Value = { Min = 40, Max = 450, Default = state.aimFov },
		Callback = function(v: number) state.aimFov = v autoSave() end,
	})
	CombatTab:Slider({
		Title = "Aim Max Distance (m)",
		Step = 25,
		Value = { Min = 50, Max = 900, Default = state.aimMaxDist },
		Callback = function(v: number) state.aimMaxDist = v autoSave() end,
	})
	CombatTab:Toggle({
		Title = "Ballistics Drop & Velocity Lead",
		Desc = "คำนวณแรงโน้มถ่วง แรงต้านอากาศ ระยะ Zeroing และดักหน้าเป้าจริง",
		Icon = "target",
		Value = state.aimBallistics,
		Callback = function(v: boolean) state.aimBallistics = v autoSave() end,
	})
	CombatTab:Slider({
		Title = "Velocity Lead Multiplier",
		Step = 0.05,
		Value = { Min = 0.0, Max = 1.5, Default = state.aimLeadScale },
		Callback = function(v: number) state.aimLeadScale = v autoSave() end,
	})
	CombatTab:Toggle({ Title = "Sticky Target Lock", Icon = "lock", Value = state.aimSticky, Callback = function(v: boolean) state.aimSticky = v autoSave() end })
	CombatTab:Toggle({ Title = "Visibility / Wall Check", Icon = "eye", Value = state.aimVisCheck, Callback = function(v: boolean) state.aimVisCheck = v autoSave() end })
	CombatTab:Toggle({ Title = "Show FOV Circle", Icon = "circle", Value = state.showFovCircle, Callback = function(v: boolean) state.showFovCircle = v autoSave() end })
	CombatTab:Toggle({ Title = "Target Real Players", Icon = "user", Value = state.aimTargetPlayers, Callback = function(v: boolean) state.aimTargetPlayers = v autoSave() end })
	CombatTab:Toggle({ Title = "Target AI Bots", Icon = "bot", Value = state.aimTargetBots, Callback = function(v: boolean) state.aimTargetBots = v autoSave() end })
	CombatTab:Toggle({ Title = "Ignore Knocked / Downed", Icon = "shield", Value = state.aimIgnoreKnocked, Callback = function(v: boolean) state.aimIgnoreKnocked = v autoSave() end })
	CombatTab:Toggle({ Title = "Ignore Parachuting Players", Icon = "plane", Value = state.aimIgnoreParachute, Callback = function(v: boolean) state.aimIgnoreParachute = v autoSave() end })

	CombatTab:Section({ Title = "Recoil, Spread & Auto-Fire" })
	CombatTab:Toggle({
		Title = "Recoil & Camera Kick Control",
		Icon = "sliders-horizontal",
		Value = state.recoilControl,
		Callback = function(v: boolean) state.recoilControl = v autoSave() end,
	})
	CombatTab:Slider({
		Title = "Recoil Reduction (%)",
		Step = 5,
		Value = { Min = 0, Max = 100, Default = state.recoilReduction },
		Callback = function(v: number) state.recoilReduction = v autoSave() end,
	})
	CombatTab:Toggle({
		Title = "Bullet Spread Control",
		Icon = "wind",
		Value = state.spreadControl,
		Callback = function(v: boolean) state.spreadControl = v autoSave() end,
	})
	CombatTab:Slider({
		Title = "Spread Reduction (%)",
		Step = 5,
		Value = { Min = 0, Max = 100, Default = state.spreadReduction },
		Callback = function(v: number) state.spreadReduction = v autoSave() end,
	})
	CombatTab:Toggle({ Title = "Auto Hold Breath (ADS Stability)", Icon = "activity", Value = state.autoHoldBreath, Callback = function(v: boolean) state.autoHoldBreath = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Reload When Mag Empty", Icon = "rotate-cw", Value = state.autoReload, Callback = function(v: boolean) state.autoReload = v autoSave() end })
	CombatTab:Toggle({ Title = "Triggerbot (Auto-Shoot On Crosshair)", Icon = "zap", Value = state.triggerbot, Callback = function(v: boolean) state.triggerbot = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto-Fire While Aim Locked", Icon = "flame", Value = state.autoFireOnLock, Callback = function(v: boolean) state.autoFireOnLock = v autoSave() end })
	CombatTab:Slider({
		Title = "Triggerbot Reaction Delay (ms)",
		Step = 5,
		Value = { Min = 0, Max = 250, Default = state.triggerDelayMs },
		Callback = function(v: number) state.triggerDelayMs = v autoSave() end,
	})
	CombatTab:Slider({
		Title = "Triggerbot Max Distance (m)",
		Step = 20,
		Value = { Min = 30, Max = 400, Default = state.triggerMaxDist },
		Callback = function(v: number) state.triggerMaxDist = v autoSave() end,
	})

	local EspTab = Window:Tab({ Title = "ESP & Radar", Icon = "eye" })
	EspTab:Section({ Title = "Players & Bots ESP" })
	EspTab:Toggle({ Title = "Enable Player / Bot ESP", Icon = "eye", Value = state.espEnabled, Callback = function(v: boolean) state.espEnabled = v autoSave() end })
	EspTab:Slider({
		Title = "ESP Max Distance (m)",
		Step = 25,
		Value = { Min = 100, Max = 1000, Default = state.espMaxDist },
		Callback = function(v: number) state.espMaxDist = v autoSave() end,
	})
	EspTab:Toggle({ Title = "Show Real Players (Red)", Icon = "user", Value = state.espShowPlayers, Callback = function(v: boolean) state.espShowPlayers = v autoSave() end })
	EspTab:Toggle({ Title = "Show AI Bots (Orange)", Icon = "bot", Value = state.espShowBots, Callback = function(v: boolean) state.espShowBots = v autoSave() end })
	EspTab:Toggle({ Title = "Show Teammates (Green)", Icon = "users", Value = state.espShowTeammates, Callback = function(v: boolean) state.espShowTeammates = v autoSave() end })
	EspTab:Toggle({ Title = "8-Corner Tactical Boxes", Icon = "square", Value = state.espBoxes, Callback = function(v: boolean) state.espBoxes = v autoSave() end })
	EspTab:Toggle({ Title = "Names, Distance & Status Tags", Icon = "tag", Value = state.espNames, Callback = function(v: boolean) state.espNames = v autoSave() end })
	EspTab:Toggle({ Title = "Equipped Gun & Armor (H/V Level)", Icon = "shield", Value = state.espWeaponGear, Callback = function(v: boolean) state.espWeaponGear = v autoSave() end })
	EspTab:Toggle({ Title = "Health Bars", Icon = "heart", Value = state.espHealth, Callback = function(v: boolean) state.espHealth = v autoSave() end })
	EspTab:Toggle({ Title = "Bone Skeleton Lines", Icon = "activity", Value = state.espSkeleton, Callback = function(v: boolean) state.espSkeleton = v autoSave() end })
	EspTab:Toggle({ Title = "Snapline Tracers", Icon = "navigation", Value = state.espTracers, Callback = function(v: boolean) state.espTracers = v autoSave() end })
	EspTab:Toggle({
		Title = "Highlight Chams (Nearest 18)",
		Desc = "จำกัด 18 ตัวใกล้สุดเพื่อกันเกินโควตา Highlight ของ Roblox",
		Icon = "sparkles",
		Value = state.espChams,
		Callback = function(v: boolean) state.espChams = v autoSave() end,
	})

	EspTab:Section({ Title = "2D Tactical Radar" })
	EspTab:Toggle({ Title = "Enable 2D Minimap Radar", Icon = "radar", Value = state.radarEnabled, Callback = function(v: boolean) state.radarEnabled = v autoSave() end })
	EspTab:Slider({
		Title = "Radar Box Size (px)",
		Step = 10,
		Value = { Min = 100, Max = 260, Default = state.radarSize },
		Callback = function(v: number) state.radarSize = v autoSave() end,
	})
	EspTab:Slider({
		Title = "Radar Scan Range (m)",
		Step = 25,
		Value = { Min = 75, Max = 500, Default = state.radarRange },
		Callback = function(v: number) state.radarRange = v autoSave() end,
	})

	local WorldTab = Window:Tab({ Title = "World & Loot", Icon = "package" })
	WorldTab:Section({ Title = "World, Vehicles & Event ESP" })
	WorldTab:Toggle({ Title = "Supply Airdrops & Death Crates", Icon = "box", Value = state.espCrates, Callback = function(v: boolean) state.espCrates = v autoSave() end })
	WorldTab:Toggle({ Title = "Vehicles ESP (Dacia/UAZ/Buggy/Moto)", Icon = "compass", Value = state.espVehicles, Callback = function(v: boolean) state.espVehicles = v autoSave() end })
	WorldTab:Toggle({ Title = "Christmas Socks ESP", Icon = "gift", Value = state.espSocks, Callback = function(v: boolean) state.espSocks = v autoSave() end })
	WorldTab:Toggle({ Title = "Recall Uplink Towers ESP", Icon = "flag", Value = state.espRecall, Callback = function(v: boolean) state.espRecall = v autoSave() end })
	WorldTab:Toggle({ Title = "Grenade / Explosive Danger ESP", Icon = "triangle-alert", Value = state.espGrenades, Callback = function(v: boolean) state.espGrenades = v autoSave() end })
	WorldTab:Toggle({ Title = "Safe Zone & Red Barrage HUD Alert", Icon = "map-pin", Value = state.espZoneInfo, Callback = function(v: boolean) state.espZoneInfo = v autoSave() end })

	WorldTab:Section({ Title = "Ground Loot Filter" })
	WorldTab:Toggle({ Title = "Enable Ground Loot ESP", Icon = "package", Value = state.espLoot, Callback = function(v: boolean) state.espLoot = v autoSave() end })
	WorldTab:Dropdown({
		Title = "Loot Filter Tier",
		Values = { "High-Tier", "Weapons + Gear", "Meds + Armor", "All" },
		Value = state.espLootTier,
		Callback = function(v: string) state.espLootTier = v autoSave() end,
	})
	WorldTab:Slider({
		Title = "Loot ESP Max Distance (m)",
		Step = 10,
		Value = { Min = 30, Max = 250, Default = state.espLootMaxDist },
		Callback = function(v: number) state.espLootMaxDist = v autoSave() end,
	})

	local AutoTab = Window:Tab({ Title = "Auto & QoL", Icon = "zap" })
	local statusPara = AutoTab:Paragraph({ Title = "Live Match Telemetry", Desc = "Loading match data..." })
	AutoTab:Section({ Title = "Anti-Cheat Safe Automation" })
	AutoTab:Toggle({
		Title = "Smart Auto-Loot (Legit Reach)",
		Desc = "เก็บอัตโนมัติเฉพาะของที่อยู่ในระยะเอื้อมจริงผ่าน LootClientService",
		Icon = "package",
		Value = state.autoLoot,
		Callback = function(v: boolean) state.autoLoot = v autoSave() end,
	})
	AutoTab:Toggle({
		Title = "Only Auto-Loot Upgrades / Needs / Meds",
		Icon = "square-check",
		Value = state.autoLootUpgradesOnly,
		Callback = function(v: boolean) state.autoLootUpgradesOnly = v autoSave() end,
	})
	AutoTab:Toggle({
		Title = "Auto-Heal (Best MedKit/FirstAid/Bandage)",
		Icon = "heart-pulse",
		Value = state.autoHeal,
		Callback = function(v: boolean) state.autoHeal = v autoSave() end,
	})
	AutoTab:Slider({
		Title = "Auto-Heal HP Threshold (%)",
		Step = 5,
		Value = { Min = 20, Max = 90, Default = state.autoHealThreshold },
		Callback = function(v: number) state.autoHealThreshold = v autoSave() end,
	})
	AutoTab:Toggle({
		Title = "Auto-Boost (Energy Drink / Painkiller)",
		Icon = "sparkles",
		Value = state.autoBoost,
		Callback = function(v: boolean) state.autoBoost = v autoSave() end,
	})
	AutoTab:Slider({
		Title = "Auto-Boost Threshold",
		Step = 5,
		Value = { Min = 10, Max = 80, Default = state.autoBoostThreshold },
		Callback = function(v: number) state.autoBoostThreshold = v autoSave() end,
	})
	AutoTab:Toggle({ Title = "Auto-Open Doors On Approach", Icon = "folder-open", Value = state.autoOpenDoors, Callback = function(v: boolean) state.autoOpenDoors = v autoSave() end })
	AutoTab:Toggle({ Title = "Lobby Auto-Queue (Auto Ready)", Icon = "play", Value = state.lobbyAutoQueue, Callback = function(v: boolean) state.lobbyAutoQueue = v autoSave() end })

	AutoTab:Section({ Title = "Visual Clarity" })
	AutoTab:Toggle({ Title = "Clear Scope Black Vignette", Icon = "maximize-2", Value = state.clearScope, Callback = function(v: boolean) state.clearScope = v autoSave() end })
	AutoTab:Toggle({
		Title = "Remove Fog & Haze",
		Icon = "cloud-off",
		Value = state.noFog,
		Callback = function(v: boolean)
			state.noFog = v
			applyNoFog(v)
			autoSave()
		end,
	})
	AutoTab:Toggle({ Title = "Disable Zone Screen Blur", Icon = "sun", Value = state.noZoneBlur, Callback = function(v: boolean) state.noZoneBlur = v autoSave() end })

	-- Live Telemetry & Mini-HUD Subtitle (English-only for HUD font!)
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
				if type(WeaponService) == "table" and type(WeaponService.getState) == "function" then
					local okW, ws = pcall(WeaponService.getState)
					ensureIdentity()
					if okW and type(ws) == "table" and ws.weaponId then
						gunText = string.format("%s (%d/%d | %dm)", tostring(ws.weaponId), tonumber(ws.ammo) or 0, tonumber(ws.reserve) or 0, tonumber(ws.zeroing) or 100)
					end
				end

				local liveFolderNow = Workspace:FindFirstChild("Live")
				local humans, bots = 0, 0
				if liveFolderNow then
					for _, c in ipairs(liveFolderNow:GetChildren()) do
						if c:IsA("Model") and c:GetAttribute("Eliminated") ~= true then
							if c:GetAttribute("IsBot") == true then bots += 1 else humans += 1 end
						end
					end
				end

				ensureIdentity()
				statusPara:SetDesc(string.format(
					"Map: %s (%s) | Alive: %d (%d Teams)\nEntities: %d Players / %d Bots | Zone P%d (%s)\nWeapon: %s\nKills: %d | Damage: %d | Socks: %d",
					mapId, role, aliveCnt, teamsCnt, humans, bots, zPhase, zState, gunText, kills, dmg, socks
				))
				overlay.SetSubtitle(string.format("Dropzone %s | Alive:%d (%dP/%dB) | K:%d", mapId, aliveCnt, humans, bots, kills))
			end)
			task.wait(1.0)
		end
	end)

	-- Shared Universal Movement/Visuals + Profiles/Themes/Switch Game/Unload Tabs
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
		Title = "Newsoyes Hub  •  Dropzone BR",
		Content = "โหลด Dropzone Battle Royale (AC-Safe Suite) สำเร็จโดย Team Newsoyes!",
		Icon = "crown",
		Duration = 3,
	})
end

return DropzoneBR
