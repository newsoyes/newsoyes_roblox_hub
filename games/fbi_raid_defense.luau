-- Newsoyes Hub | FBI Raid Defense
-- Verified on PlaceId 99574895096922 / UniverseId 10777898685 via Real MCP.
-- Uses PlayerObject (FireGun / ReloadGun / SetAiming / States), Enum.Guns configs,
-- ItemPickupRemote, PlateRemote, IdleOff attribute, and RaidSide entity detection.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local FBIRaid = {}

local R15_BONES: { { string } } = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
local R6_BONES: { { string } } = {
	{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
	{ "Torso", "Left Leg" }, { "Torso", "Right Leg" },
}

local AIM_PARTS = { "Head", "UpperTorso", "Torso", "HumanoidRootPart", "Auto (nearest)" }
local AUTO_PARTS = { "Head", "UpperTorso", "Torso", "LowerTorso" }
local AIM_MODES = { "Hold Right Mouse", "Hold Key", "Always On" }
local TARGET_FILTERS = { "All Enemies (NPC + Zombie + Boss + Player)", "NPCs / Zombies / Boss Only", "Boss / Special Only", "Players Only" }
local PRIORITIES = { "Smart Threat (Boss/Grabber/Bloater)", "Nearest Crosshair", "Nearest Distance", "Lowest HP" }
local HITBOX_PARTS = { "Head", "UpperTorso", "HumanoidRootPart" }
local HEAL_SUPPLIES = { "TacticalIFAK", "Medkit", "Bandages", "Painkillers", "Adrenaline", "EnergyDrink" }

local function safeIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, 8)
	end
end

local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function flatDist(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function smoothAlpha(smoothing: number, dt: number): number
	return math.clamp((dt * 60) / math.max(smoothing, 1), 0, 1)
end

local function keyCodeFromName(name: any, fallback: Enum.KeyCode): Enum.KeyCode
	local kc = if type(name) == "string" then (Enum.KeyCode :: any)[name] else nil
	if typeof(kc) == "EnumItem" then
		return kc
	end
	return fallback
end

local function isGunTool(tool: Instance?): boolean
	return tool ~= nil and tool:IsA("Tool") and tool:GetAttribute("Gun") ~= nil
end

type TargetInfo = {
	key: any,
	model: Model,
	humanoid: Humanoid?,
	root: BasePart,
	head: BasePart?,
	name: string,
	side: string?,
	isNpc: boolean,
	isDrone: boolean,
	isZombie: boolean,
	isBoss: boolean,
	zombieKind: string?,
	threatBonus: number,
	hp: number,
	maxHp: number,
}

function FBIRaid.Init(ctx: any)
	safeIdentity()
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local entry = ctx.GameEntry

	local g = Config.LoadGlobal()
	local maid = ctx.Maid.new(ctx.LiveState)
	ctx.SetActiveMaid(maid)

	local activeProfile = ctx.RequestedProfile or Config.GetActiveProfileName(entry.id)
	local defaults: { [string]: any } = {
		-- Combat
		aimEnabled = false,
		aimMode = "Hold Right Mouse",
		aimKey = "E",
		aimPart = "Head",
		targetFilter = "All Enemies (NPC + Zombie + Boss + Player)",
		targetPriority = "Smart Threat (Boss/Grabber/Bloater)",
		aimFov = 220,
		aimSmoothing = 4,
		aimMaxDistance = 900,
		aimSticky = true,
		aimWallCheck = true,
		aimLead = 0.04,
		showFov = true,
		showSnapline = true,

		-- Background-Safe Auto-Fire / ADS / Reload
		autoFire = false,
		autoAds = false,
		autoReload = true,
		autoFireRadius = 26,
		autoFireMaxDist = 550,
		autoFireWallCheck = true,

		-- Weapon Config Mods (Enum.Guns)
		noRecoil = false,
		noSpread = false,
		fastReload = false,
		fastReloadMul = 0.2,
		fullAutoAll = false,
		rpmBoost = false,
		rpmMultiplier = 1.4,
		zeroSpinUp = false,
		maxRange = false,
		noWeightSlow = false,

		-- Hitbox Expander (OFF by default)
		hitboxEnabled = false,
		hitboxPart = "Head",
		hitboxSize = 4.5,
		hitboxTransparency = 0.7,

		-- Priority Player Target Lock
		priorityPlayerName = "(None)",
		priorityIgnoreFov = true,
		markTargetKey = "T",

		-- Survival & Economy Auto
		autoHeal = true,
		autoHealHpPct = 65,
		autoRevive = true,
		autoUnstuckRagdoll = true,
		autoClaimRewards = true,
		autoQueueFbi = false,

		-- Auto-Bot & Farm
		autoBot = false,
		botEngageRange = 280,
		botCombatRange = 55,
		botStrafe = true,
		botBhop = true,
		botAimSmooth = 2,
		botFireAnglePx = 42,
		botWallCheck = true,
		botAutoEquip = true,
		botGodMods = true,
		autoAdaptSpecial = true,
		zombieSafeDist = 26,
		bossKiteDist = 52,
		bossPriority = true,
		autoPickup = false,
		autoPlate = false,
		antiAfkIdle = true,

		-- Visuals
		espEnabled = true,
		espEnemies = true,
		espZombies = true,
		espBoss = true,
		espAllies = false,
		espPickups = true,
		espPlates = true,
		espDrones = true,
		espBox = true,
		espName = true,
		espDistance = true,
		espHealth = true,
		espSkeleton = false,
		espTracer = false,
		espChams = false,
		espMaxDistance = 1200,
		radarEnabled = false,
		radarRange = 250,
		radarSize = 85,

		-- QOL
		noSuppression = true,
		noFlash = true,
		alwaysSprint = false,
		customSpeed = false,
		speedValue = 26,

		-- Hotkeys
		aimToggleKey = "Z",
		fireToggleKey = "X",
		botToggleKey = "B",
		panicKey = "End",
	}

	local state = Config.LoadProfile(entry.id, activeProfile, defaults)
	for k, v in pairs(defaults) do
		if state[k] == nil then
			state[k] = v
		end
	end
	local autoSave = Config.CreateAutoSaver(entry.id, function()
		return activeProfile
	end, function()
		return state
	end)

	local toggleKeyCode = keyCodeFromName(g.toggleKey, Enum.KeyCode.RightControl)
	local Window = WindUI:CreateWindow({
		Title = "Newsoyes Hub  •  FBI Raid Defense",
		Author = "Team Newsoyes",
		Icon = "shield",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(665, 495),
		MinSize = Vector2.new(540, 390),
		MaxSize = Vector2.new(900, 660),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 170,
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
	Window:Tag({ Title = "FBI RAID", Icon = "shield", Color = Color3.fromHex("#FF5252") })

	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})
	overlay.SetSubtitle("FBI Raid Defense  •  Pro Suite")

	local function set(key: string, value: any)
		state[key] = value
		autoSave()
	end

	-- ============================================================
	--  Game Module & Remote Accessors
	-- ============================================================
	local cachedPO: any = nil
	local function getPO(): any
		if cachedPO ~= nil then
			return cachedPO
		end
		local rt = ReplicatedStorage:FindFirstChild("Runtime")
		local poMod = rt and rt:FindFirstChild("PlayerObject")
		if poMod and poMod:IsA("ModuleScript") then
			local ok, res = pcall(require, poMod)
			safeIdentity()
			if ok and type(res) == "table" then
				cachedPO = res
				return res
			end
		end
		return nil
	end

	local cachedRemotes: { [string]: any } = {}
	local function getNetRemote(name: string): any
		if cachedRemotes[name] ~= nil then
			return cachedRemotes[name]
		end
		local net = ReplicatedStorage:FindFirstChild("Network")
		local mod = net and net:FindFirstChild(name)
		if mod and mod:IsA("ModuleScript") then
			local ok, res = pcall(require, mod)
			safeIdentity()
			if ok and res then
				cachedRemotes[name] = res
				return res
			end
		end
		return nil
	end

	local function readState(st: any): any
		if type(st) == "function" then
			local ok, v = pcall(st)
			safeIdentity()
			return if ok then v else nil
		elseif type(st) == "table" and type(st.Get) == "function" then
			local ok, v = pcall(function()
				return st:Get()
			end)
			safeIdentity()
			return if ok then v else nil
		end
		return st
	end

	local function writeState(st: any, val: any)
		if type(st) == "function" then
			pcall(st, val)
			safeIdentity()
		elseif type(st) == "table" and type(st.Set) == "function" then
			pcall(function()
				st:Set(val)
			end)
			safeIdentity()
		end
	end

	local function isInLobby(): boolean
		if LocalPlayer:GetAttribute("InLobby") == true then
			return true
		end
		return LocalPlayer.Team ~= nil and LocalPlayer.Team.Name == "Lobby"
	end

	-- ============================================================
	--  Gun Config Modifier (Enum.Guns) with clean restore
	-- ============================================================
	type GunBackup = {
		Spread: any,
		AimSpread: any,
		ReloadTime: any,
		RPM: any,
		Range: any,
		SpinUp: any,
		JuggernautSpinUp: any,
		WalkSpeedMultiplier: any,
		FireModes: { string }?,
		Recoil: { [string]: any }?,
	}
	local gunBackups: { [table]: GunBackup } = {}

	local function restoreAllGuns()
		for cfg, b in pairs(gunBackups) do
			pcall(function()
				cfg.Spread = b.Spread
				cfg.AimSpread = b.AimSpread
				cfg.ReloadTime = b.ReloadTime
				cfg.RPM = b.RPM
				cfg.Range = b.Range
				cfg.SpinUp = b.SpinUp
				cfg.JuggernautSpinUp = b.JuggernautSpinUp
				cfg.WalkSpeedMultiplier = b.WalkSpeedMultiplier
				if b.FireModes then
					cfg.FireModes = table.clone(b.FireModes)
				end
				if b.Recoil and type(cfg.Recoil) == "table" then
					for rk, rv in pairs(b.Recoil) do
						cfg.Recoil[rk] = rv
					end
				end
			end)
		end
		table.clear(gunBackups)
	end

	local function applyGunMods()
		local enumF = ReplicatedStorage:FindFirstChild("Enum")
		local gunsF = enumF and enumF:FindFirstChild("Guns")
		if not gunsF then
			return
		end
		local godOn = state.autoBot and state.botGodMods and not isInLobby()
		local useNoRec = state.noRecoil or godOn
		local useNoSpr = state.noSpread or godOn
		local useFastRld = state.fastReload or godOn
		local useFullAuto = state.fullAutoAll or godOn
		local useRpm = state.rpmBoost or godOn
		local useZeroSpin = state.zeroSpinUp or godOn
		local useMaxRange = state.maxRange or godOn
		local useNoWeight = state.noWeightSlow or godOn
		local anyOn = useNoRec or useNoSpr or useFastRld or useFullAuto or useRpm or useZeroSpin or useMaxRange or useNoWeight
		if not anyOn then
			if next(gunBackups) ~= nil then
				restoreAllGuns()
			end
			return
		end
		for _, mod in ipairs(gunsF:GetChildren()) do
			if mod:IsA("ModuleScript") and not mod.Name:match("^%-") then
				local ok, cfg = pcall(require, mod)
				safeIdentity()
				if ok and type(cfg) == "table" then
					if not gunBackups[cfg] then
						local recCopy: { [string]: any }? = nil
						if type(cfg.Recoil) == "table" then
							recCopy = {}
							for rk, rv in pairs(cfg.Recoil) do
								recCopy[rk] = rv
							end
						end
						gunBackups[cfg] = {
							Spread = cfg.Spread,
							AimSpread = cfg.AimSpread,
							ReloadTime = cfg.ReloadTime,
							RPM = cfg.RPM,
							Range = cfg.Range,
							SpinUp = cfg.SpinUp,
							JuggernautSpinUp = cfg.JuggernautSpinUp,
							WalkSpeedMultiplier = cfg.WalkSpeedMultiplier,
							FireModes = if type(cfg.FireModes) == "table" then table.clone(cfg.FireModes) else nil,
							Recoil = recCopy,
						}
					end
					local orig = gunBackups[cfg]
					cfg.Spread = if useNoSpr then 0 else orig.Spread
					cfg.AimSpread = if useNoSpr then 0 else orig.AimSpread
					if type(orig.ReloadTime) == "number" then
						cfg.ReloadTime = if useFastRld then math.max(0.1, orig.ReloadTime * (tonumber(state.fastReloadMul) or 0.2)) else orig.ReloadTime
					end
					if type(orig.RPM) == "number" then
						cfg.RPM = if useRpm then orig.RPM * math.clamp(tonumber(state.rpmMultiplier) or 1.4, 1, 2.5) else orig.RPM
					end
					if type(orig.Range) == "number" then
						cfg.Range = if useMaxRange then math.max(orig.Range, 2500) else orig.Range
					end
					if type(orig.SpinUp) == "number" then
						cfg.SpinUp = if useZeroSpin then 0.01 else orig.SpinUp
					end
					if type(orig.JuggernautSpinUp) == "number" then
						cfg.JuggernautSpinUp = if useZeroSpin then 0.01 else orig.JuggernautSpinUp
					end
					if type(orig.WalkSpeedMultiplier) == "number" then
						cfg.WalkSpeedMultiplier = if useNoWeight then 1 else orig.WalkSpeedMultiplier
					end
					if orig.FireModes then
						if useFullAuto then
							cfg.FireModes = { "Auto", "Semi" }
						else
							cfg.FireModes = table.clone(orig.FireModes)
						end
					end
					if orig.Recoil and type(cfg.Recoil) == "table" then
						for rk, rv in pairs(orig.Recoil) do
							if useNoRec and type(rv) == "number" and rk ~= "Recovery" then
								cfg.Recoil[rk] = 0
							else
								cfg.Recoil[rk] = rv
							end
						end
					end
				end
			end
		end
	end

	-- Hitbox Expander backup/restore
	local hitboxBackups: { [BasePart]: { size: Vector3, trans: number, collide: boolean, massless: boolean } } = {}
	local function restoreHitboxPart(part: BasePart)
		local orig = hitboxBackups[part]
		if not orig then
			return
		end
		hitboxBackups[part] = nil
		if part.Parent ~= nil then
			pcall(function()
				part.Size = orig.size
				part.Transparency = orig.trans
				part.CanCollide = orig.collide
				part.Massless = orig.massless
			end)
		end
	end
	local function restoreAllHitboxes()
		for part in pairs(hitboxBackups) do
			restoreHitboxPart(part)
		end
	end

	local function unstuckRagdollNow()
		local po = getPO()
		if po and type(po.States) == "table" then
			writeState(po.States.Ragdolled, false)
			writeState(po.States.CharacterState, "Idle")
			if type(po.SetCState) == "function" then
				pcall(function() po:SetCState("Idle") end)
				safeIdentity()
			end
		end
		pcall(function() LocalPlayer:SetAttribute("VanguardRooted", nil) end)
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function()
				hum.PlatformStand = false
				if hum.WalkSpeed < 10 then hum.WalkSpeed = 16 end
				if hum.JumpPower < 20 then hum.JumpPower = 30 end
			end)
		end
	end

	-- ============================================================
	--  Runtime State
	-- ============================================================
	local camera: Camera? = workspace.CurrentCamera
	local lockedTarget: TargetInfo? = nil
	local lockedPart: BasePart? = nil
	local botTarget: TargetInfo? = nil
	local botTargetPart: BasePart? = nil
	local botWantsFire = false
	local botWantsAds = false
	local botStatusText = "Idle"
	local botStatusTh = "ปิดอยู่"
	local holdingRMB = false
	local holdingKey = false
	local isAdsSet = false
	local lastFireAt = 0
	local lastReloadAt = 0
	local lastStatusAt = 0
	local toggleRefs: { [string]: any } = {}
	local combatStatusP: any = nil
	local botStatusP: any = nil
	local espStatusP: any = nil
	local matchStatusP: any = nil

	local fovCircle = maid:AddDrawing("Circle", {
		Thickness = 1.3,
		Filled = false,
		Transparency = 1,
		Visible = false,
		Color = Color3.fromRGB(0, 229, 255),
		Radius = 100,
	})
	local lockDot = maid:AddDrawing("Circle", {
		Thickness = 2,
		Filled = false,
		Transparency = 1,
		Visible = false,
		Color = Color3.fromRGB(255, 70, 90),
		Radius = 6,
	})
	local lockLine = maid:AddDrawing("Line", {
		Thickness = 1.2,
		Transparency = 0.85,
		Visible = false,
		Color = Color3.fromRGB(255, 70, 90),
	})

	local radarBg = maid:AddDrawing("Circle", { Thickness = 1.5, Filled = true, Transparency = 0.55, Visible = false, Color = Color3.fromRGB(14, 18, 28), Radius = 85 })
	local radarBorder = maid:AddDrawing("Circle", { Thickness = 1.5, Filled = false, Transparency = 0.9, Visible = false, Color = Color3.fromRGB(0, 229, 255), Radius = 85 })
	local radarSelf = maid:AddDrawing("Circle", { Thickness = 1, Filled = true, Transparency = 1, Visible = false, Color = Color3.fromRGB(255, 255, 255), Radius = 3.5 })
	local MAX_RADAR = 40
	local radarDots: { any } = {}
	for i = 1, MAX_RADAR do
		radarDots[i] = maid:AddDrawing("Circle", { Thickness = 1, Filled = true, Transparency = 1, Visible = false, Radius = 3 })
	end

	local function stopMove()
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hrp:IsA("BasePart") then
			pcall(function()
				hum:MoveTo(hrp.Position)
			end)
		end
	end

	local function setAdsState(want: boolean)
		if want == isAdsSet then
			return
		end
		isAdsSet = want
		local po = getPO()
		if po and type(po.SetAiming) == "function" then
			pcall(function()
				po:SetAiming(want)
			end)
			safeIdentity()
		end
	end

	maid:Add(function()
		setAdsState(false)
		restoreAllGuns()
		restoreAllHitboxes()
		stopMove()
		pcall(function()
			LocalPlayer:SetAttribute("IdleOff", nil)
		end)
	end)

	-- ============================================================
	--  Side & Entity Helpers
	-- ============================================================
	local function getMySide(): string?
		local char = LocalPlayer.Character
		local s = char and char:GetAttribute("RaidSide")
		if type(s) == "string" and s ~= "" then
			return s
		end
		if LocalPlayer.Team and LocalPlayer.Team.Name ~= "Lobby" then
			return LocalPlayer.Team.Name
		end
		return nil
	end

	local function isEnemySide(side: string?): boolean
		local mySide = getMySide()
		if not mySide or not side then
			return false
		end
		return side ~= mySide
	end

	local function detectZombieKind(model: Model, maxHp: number): (string, number)
		local attr = model:GetAttribute("ZombieKind") or model:GetAttribute("Kind")
		local low = string.lower(tostring(attr or model.Name))
		if low:find("grab") then
			return "Grabber", 95
		elseif low:find("bloat") or maxHp >= 130 then
			return "Bloater", 90
		elseif low:find("spit") or (maxHp >= 72 and maxHp < 90) then
			return "Spitter", 65
		end
		return "Regular", 25
	end

	local function detectBoss(model: Model, maxHp: number): boolean
		local low = string.lower(model.Name)
		if low:find("juggernaut") or low:find("krampus") or low:find("boss") then
			return true
		end
		if model:GetAttribute("Juggernaut") == true or model:GetAttribute("Boss") == true then
			return true
		end
		return maxHp >= 450
	end

	local function collectTargets(): { TargetInfo }
		local list: { TargetInfo } = {}
		local seenModels: { [Model]: boolean } = {}

		-- 1) Players
		for _, player in ipairs(Players:GetPlayers()) do
			if player == LocalPlayer then
				continue
			end
			local char = player.Character
			if not char then
				continue
			end
			local hum = char:FindFirstChildOfClass("Humanoid")
			local root = char:FindFirstChild("HumanoidRootPart")
			if not hum or not root or not root:IsA("BasePart") or hum.Health <= 0 then
				continue
			end
			if not isFiniteVector(root.Position) then
				continue
			end
			seenModels[char] = true
			local head = char:FindFirstChild("Head")
			local side = char:GetAttribute("RaidSide")
			if type(side) ~= "string" and player.Team and player.Team.Name ~= "Lobby" then
				side = player.Team.Name
			end
			table.insert(list, {
				key = player,
				model = char,
				humanoid = hum,
				root = root,
				head = if head and head:IsA("BasePart") then head else nil,
				name = player.DisplayName,
				side = if type(side) == "string" then side else nil,
				isNpc = false,
				isDrone = false,
				isZombie = false,
				isBoss = false,
				zombieKind = nil,
				threatBonus = 30,
				hp = hum.Health,
				maxHp = math.max(hum.MaxHealth, 1),
			})
		end

		-- 2) Workspace.Zombies (ZombieInvasion mode — R6 rigs, Side = "Zombies")
		local zombiesFolder = workspace:FindFirstChild("Zombies")
		if zombiesFolder then
			for _, z in ipairs(zombiesFolder:GetChildren()) do
				if not z:IsA("Model") or seenModels[z] then
					continue
				end
				if z:GetAttribute("ZombieCutAt") ~= nil then
					continue
				end
				local hum = z:FindFirstChildOfClass("Humanoid")
				local root = z:FindFirstChild("HumanoidRootPart") or z:FindFirstChild("Torso") or z.PrimaryPart or z:FindFirstChildWhichIsA("BasePart")
				if not hum or not root or not root:IsA("BasePart") or hum.Health <= 0 then
					continue
				end
				if not isFiniteVector(root.Position) then
					continue
				end
				seenModels[z] = true
				local head = z:FindFirstChild("Head")
				local maxHp = math.max(hum.MaxHealth, 1)
				local zKind, zThreat = detectZombieKind(z, maxHp)
				local side = z:GetAttribute("RaidSide")
				table.insert(list, {
					key = z,
					model = z,
					humanoid = hum,
					root = root,
					head = if head and head:IsA("BasePart") then head else nil,
					name = "[" .. string.upper(zKind) .. "] " .. z.Name,
					side = if type(side) == "string" then side else "Zombies",
					isNpc = true,
					isDrone = false,
					isZombie = true,
					isBoss = false,
					zombieKind = zKind,
					threatBonus = zThreat,
					hp = hum.Health,
					maxHp = maxHp,
				})
			end
		end

		-- 3) Workspace NPCs & Bosses (FBI, National Guard, Juggernaut, Krampus)
		for _, child in ipairs(workspace:GetChildren()) do
			if not child:IsA("Model") or seenModels[child] then
				continue
			end
			local hum = child:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 then
				continue
			end
			local side = child:GetAttribute("RaidSide")
			local maxHp = math.max(hum.MaxHealth, 1)
			local isBoss = detectBoss(child, maxHp)
			if type(side) ~= "string" and not isBoss then
				continue
			end
			local root = child:FindFirstChild("HumanoidRootPart") or child:FindFirstChild("Torso") or child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
			if not root or not root:IsA("BasePart") or not isFiniteVector(root.Position) then
				continue
			end
			seenModels[child] = true
			local head = child:FindFirstChild("Head")
			local isZ = side == "Zombies" or string.lower(child.Name):find("zombie") ~= nil
			local zKind, zThreat = nil, 0
			if isZ then
				zKind, zThreat = detectZombieKind(child, maxHp)
			end
			table.insert(list, {
				key = child,
				model = child,
				humanoid = hum,
				root = root,
				head = if head and head:IsA("BasePart") then head else nil,
				name = if isBoss then ("[BOSS] " .. child.Name) else child.Name,
				side = if type(side) == "string" then side else "FBI",
				isNpc = true,
				isDrone = false,
				isZombie = isZ,
				isBoss = isBoss,
				zombieKind = zKind,
				threatBonus = if isBoss then 120 elseif isZ then zThreat else 20,
				hp = hum.Health,
				maxHp = maxHp,
			})
		end

		-- 4) Drones (Light / Heavy / Boss Drone)
		for _, drone in ipairs(CollectionService:GetTagged("Drone")) do
			if drone:IsA("Model") and drone.Parent and not seenModels[drone] then
				local root = drone.PrimaryPart or drone:FindFirstChildWhichIsA("BasePart")
				if root and isFiniteVector(root.Position) then
					local hpAttr = drone:GetAttribute("Health")
					local maxAttr = drone:GetAttribute("MaxHealth")
					local hp = if type(hpAttr) == "number" then hpAttr else 100
					local maxHp = if type(maxAttr) == "number" and maxAttr > 0 then maxAttr else 100
					if hp > 0 then
						local side = drone:GetAttribute("RaidSide")
						local isBossDrone = string.lower(drone.Name):find("boss") ~= nil or maxHp >= 1000
						table.insert(list, {
							key = drone,
							model = drone,
							humanoid = nil,
							root = root,
							head = root,
							name = (if isBossDrone then "[BOSS DRONE] " else "[DRONE] ") .. drone.Name,
							side = if type(side) == "string" then side else "FBI",
							isNpc = true,
							isDrone = true,
							isZombie = false,
							isBoss = isBossDrone,
							zombieKind = nil,
							threatBonus = if isBossDrone then 110 else 45,
							hp = hp,
							maxHp = maxHp,
						})
					end
				end
			end
		end

		return list
	end

	local function buildRayExclude(targetModel: Model?): { Instance }
		local ignore: { Instance } = {}
		if LocalPlayer.Character then
			table.insert(ignore, LocalPlayer.Character)
		end
		if camera then
			table.insert(ignore, camera)
		end
		if targetModel then
			table.insert(ignore, targetModel)
		end
		for _, fn in ipairs({ "Effects", "KrampusBeamFX", "PocketDecals", "CordonLocal" }) do
			local f = workspace:FindFirstChild(fn)
			if f then
				table.insert(ignore, f)
			end
		end
		return ignore
	end

	local function isVisible(origin: Vector3, targetPos: Vector3, targetModel: Model): boolean
		local delta = targetPos - origin
		local dist = delta.Magnitude
		if dist < 0.5 then
			return true
		end
		local dir = delta.Unit
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.IgnoreWater = true
		local ignore = buildRayExclude(targetModel)
		params.FilterDescendantsInstances = ignore

		local curOrigin = origin
		local remaining = dist
		for _ = 1, 3 do
			local hit = workspace:Raycast(curOrigin, dir * remaining, params)
			if not hit then
				return true
			end
			local inst = hit.Instance
			if inst:IsDescendantOf(targetModel) then
				return true
			end
			if inst:IsA("BasePart") and (inst.Transparency >= 0.85 or not inst.CanCollide) then
				table.insert(ignore, inst)
				params.FilterDescendantsInstances = ignore
				curOrigin = hit.Position + dir * 0.2
				remaining = (targetPos - curOrigin).Magnitude
				if remaining <= 0.5 then
					return true
				end
			else
				return false
			end
		end
		return false
	end

	local function isPriorityTarget(info: TargetInfo): boolean
		if info.isNpc then
			return false
		end
		local sel = state.priorityPlayerName
		if type(sel) ~= "string" or sel == "" or sel == "(None)" then
			return false
		end
		local pl = info.key
		return typeof(pl) == "Instance" and pl:IsA("Player") and (pl.Name == sel or pl.DisplayName == sel)
	end

	local function getPlayerChoices(): { string }
		local names = { "(None)" }
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer then
				table.insert(names, p.Name)
			end
		end
		return names
	end

	local function filterAllows(info: TargetInfo): boolean
		if not isEnemySide(info.side) then
			return false
		end
		local f = state.targetFilter
		if f == "NPCs / Zombies / Boss Only" then
			return info.isNpc
		elseif f == "Boss / Special Only" then
			return info.isBoss or info.zombieKind == "Grabber" or info.zombieKind == "Bloater" or info.zombieKind == "Spitter"
		elseif f == "Players Only" then
			return not info.isNpc
		end
		return true
	end

	local function pickPart(info: TargetInfo, cursor: Vector2, cam: Camera): BasePart?
		if info.isDrone then
			return info.root
		end
		local mode = state.aimPart
		if mode == "Auto (nearest)" then
			local best: BasePart? = nil
			local bestD = math.huge
			for _, name in ipairs(AUTO_PARTS) do
				local p = info.model:FindFirstChild(name)
				if p and p:IsA("BasePart") then
					local sp, on = cam:WorldToViewportPoint(p.Position)
					if on and sp.Z > 0 then
						local d = (Vector2.new(sp.X, sp.Y) - cursor).Magnitude
						if d < bestD then
							bestD = d
							best = p
						end
					end
				end
			end
			return best or info.head or info.root
		end
		local p = info.model:FindFirstChild(mode)
		if p and p:IsA("BasePart") then
			return p
		end
		return info.head or info.root
	end

	local function aimPointOf(part: BasePart): Vector3
		local lead = tonumber(state.aimLead) or 0
		if lead > 0 then
			local vel = part.AssemblyLinearVelocity
			if isFiniteVector(vel) then
				return part.Position + vel * lead
			end
		end
		return part.Position
	end

	local function evaluateTarget(
		info: TargetInfo,
		cursor: Vector2,
		fov: number,
		origin: Vector3,
		cam: Camera,
		maxDist: number,
		wallCheck: boolean
	): (BasePart?, number, number)
		if not filterAllows(info) then
			return nil, math.huge, math.huge
		end
		local dist = (info.root.Position - origin).Magnitude
		if dist > maxDist then
			return nil, math.huge, math.huge
		end
		local part = pickPart(info, cursor, cam)
		if not part then
			return nil, math.huge, math.huge
		end
		local pt = aimPointOf(part)
		local sp, on = cam:WorldToViewportPoint(pt)
		if not on or sp.Z <= 0 then
			return nil, math.huge, math.huge
		end
		local px = (Vector2.new(sp.X, sp.Y) - cursor).Magnitude
		local isPrio = isPriorityTarget(info)
		if px > fov and not (isPrio and state.priorityIgnoreFov) then
			return nil, math.huge, math.huge
		end
		if wallCheck and not isVisible(origin, part.Position, info.model) then
			return nil, math.huge, math.huge
		end
		local score = px
		if isPrio then
			score = -1e6 + px
		elseif state.targetPriority == "Smart Threat (Boss/Grabber/Bloater)" then
			score = px - info.threatBonus * 1.6
		elseif state.targetPriority == "Nearest Distance" then
			score = dist
		elseif state.targetPriority == "Lowest HP" then
			score = info.hp
		end
		return part, px, score
	end

	local function panic()
		state.aimEnabled = false
		state.autoFire = false
		state.autoAds = false
		state.autoBot = false
		state.noRecoil = false
		state.noSpread = false
		state.fastReload = false
		state.fullAutoAll = false
		state.rpmBoost = false
		state.zeroSpinUp = false
		state.maxRange = false
		state.noWeightSlow = false
		state.hitboxEnabled = false
		state.customSpeed = false
		lockedTarget, lockedPart = nil, nil
		botTarget, botTargetPart = nil, nil
		botWantsFire, botWantsAds = false, false
		setAdsState(false)
		restoreAllGuns()
		restoreAllHitboxes()
		stopMove()
		for _, k in ipairs({ "aimEnabled", "autoFire", "autoAds", "autoBot", "noRecoil", "noSpread", "fastReload", "fullAutoAll", "rpmBoost", "zeroSpinUp", "maxRange", "noWeightSlow", "hitboxEnabled", "customSpeed" }) do
			if toggleRefs[k] then
				pcall(function()
					toggleRefs[k]:Set(false)
				end)
			end
		end
		pcall(function()
			WindUI:Notify({
				Title = "FBI Raid Defense  •  PANIC",
				Content = "ปิด Aim / Auto-Fire / Bot / Gun Mods ทั้งหมดและคืนค่าปืนเดิมแล้ว",
				Icon = "triangle-alert",
				Duration = 4,
			})
		end)
	end

	-- ============================================================
	--  TAB 1: Combat
	-- ============================================================
	local combatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })
	combatStatusP = combatTab:Paragraph({ Title = "สถานะ Combat", Desc = "กำลังเตรียม..." })

	combatTab:Section({ Title = "ล็อคผู้เล่นรายบุคคล (Priority Target สูงสุด + Fallback)" })
	local priorityDropdown: any = nil
	priorityDropdown = combatTab:Dropdown({
		Title = "เลือกผู้เล่นเป้าหมายหลัก (Priority)",
		Values = getPlayerChoices(),
		Value = state.priorityPlayerName,
		Callback = function(v: string)
			set("priorityPlayerName", v)
		end,
	})
	combatTab:Toggle({
		Title = "ล็อคทะลุวง FOV สำหรับผู้เล่นเป้าหมายหลัก",
		Desc = "ถ้าคนนั้นโผล่ในหน้าจอและยิงได้ ให้ล็อคก่อนแม้จะอยู่นอกวง FOV",
		Icon = "crosshair",
		Value = state.priorityIgnoreFov,
		Callback = function(v: boolean)
			set("priorityIgnoreFov", v)
		end,
	})
	combatTab:Button({
		Title = "รีเฟรชรายชื่อผู้เล่น",
		Icon = "refresh-cw",
		Callback = function()
			if priorityDropdown and type(priorityDropdown.Refresh) == "function" then
				pcall(function() priorityDropdown:Refresh(getPlayerChoices()) end)
			end
		end,
	})
	combatTab:Button({
		Title = "ล้างเป้าหมายหลัก (Clear Target)",
		Icon = "rotate-ccw",
		Callback = function()
			set("priorityPlayerName", "(None)")
			if priorityDropdown and type(priorityDropdown.Select) == "function" then
				pcall(function() priorityDropdown:Select("(None)") end)
			end
		end,
	})
	combatTab:Keybind({
		Title = "ปุ่มมาร์กผู้เล่นใกล้เป้าเป็น Priority Target",
		Value = state.markTargetKey,
		Callback = function(n: string)
			if (Enum.KeyCode :: any)[n] then
				set("markTargetKey", n)
			end
		end,
	})

	combatTab:Section({ Title = "Aim Lock (NPC + FBI Players + Drones)" })
	toggleRefs.aimEnabled = combatTab:Toggle({
		Title = "เปิด Aim Lock",
		Desc = "หมุนกล้องล็อคเป้าศัตรูอัตโนมัติ (แยกฝั่งจาก RaidSide)",
		Icon = "crosshair",
		Value = state.aimEnabled,
		Callback = function(v: boolean)
			set("aimEnabled", v)
			if not v then
				lockedTarget, lockedPart = nil, nil
			end
		end,
	})
	combatTab:Dropdown({
		Title = "โหมดเปิดล็อค",
		Values = AIM_MODES,
		Value = state.aimMode,
		Callback = function(v: string)
			set("aimMode", v)
		end,
	})
	combatTab:Keybind({
		Title = "ปุ่มล็อค (โหมด Hold Key)",
		Value = state.aimKey,
		Callback = function(name: string)
			if (Enum.KeyCode :: any)[name] then
				set("aimKey", name)
			end
		end,
	})
	combatTab:Dropdown({
		Title = "ส่วนที่เล็ง",
		Values = AIM_PARTS,
		Value = state.aimPart,
		Callback = function(v: string)
			set("aimPart", v)
		end,
	})
	combatTab:Dropdown({
		Title = "ตัวกรองเป้าหมาย",
		Values = TARGET_FILTERS,
		Value = state.targetFilter,
		Callback = function(v: string)
			set("targetFilter", v)
		end,
	})
	combatTab:Dropdown({
		Title = "ลำดับความสำคัญ",
		Values = PRIORITIES,
		Value = state.targetPriority,
		Callback = function(v: string)
			set("targetPriority", v)
		end,
	})
	combatTab:Slider({
		Title = "รัศมี FOV (px)",
		Value = { Min = 40, Max = 800, Default = state.aimFov },
		Step = 10,
		Callback = function(v: number)
			set("aimFov", v)
		end,
	})
	combatTab:Slider({
		Title = "ความนุ่ม (Smoothing)",
		Value = { Min = 1, Max = 30, Default = state.aimSmoothing },
		Step = 1,
		Callback = function(v: number)
			set("aimSmoothing", v)
		end,
	})
	combatTab:Slider({
		Title = "ระยะล็อคสูงสุด (studs)",
		Value = { Min = 50, Max = 2000, Default = state.aimMaxDistance },
		Step = 50,
		Callback = function(v: number)
			set("aimMaxDistance", v)
		end,
	})
	combatTab:Slider({
		Title = "Velocity Lead (วินาที)",
		Value = { Min = 0, Max = 0.25, Default = state.aimLead },
		Step = 0.01,
		Callback = function(v: number)
			set("aimLead", v)
		end,
	})
	combatTab:Toggle({
		Title = "Sticky Target",
		Icon = "lock",
		Value = state.aimSticky,
		Callback = function(v: boolean)
			set("aimSticky", v)
		end,
	})
	combatTab:Toggle({
		Title = "Wall Check (Raycast)",
		Icon = "shield",
		Value = state.aimWallCheck,
		Callback = function(v: boolean)
			set("aimWallCheck", v)
		end,
	})
	combatTab:Toggle({
		Title = "แสดงวง FOV",
		Icon = "circle",
		Value = state.showFov,
		Callback = function(v: boolean)
			set("showFov", v)
		end,
	})
	combatTab:Toggle({
		Title = "แสดงเส้น Snapline",
		Icon = "navigation",
		Value = state.showSnapline,
		Callback = function(v: boolean)
			set("showSnapline", v)
		end,
	})

	combatTab:Section({ Title = "Auto-Fire / ADS / Reload (Background Safe)" })
	toggleRefs.autoFire = combatTab:Toggle({
		Title = "เปิด Auto-Fire (ผ่าน PlayerObject:FireGun)",
		Desc = "ยิงอัตโนมัติโดยไม่แย่งเมาส์/ไม่ทำให้จอกระพริบ",
		Icon = "zap",
		Value = state.autoFire,
		Callback = function(v: boolean)
			set("autoFire", v)
		end,
	})
	toggleRefs.autoAds = combatTab:Toggle({
		Title = "เปิด Auto-ADS",
		Icon = "target",
		Value = state.autoAds,
		Callback = function(v: boolean)
			set("autoAds", v)
			if not v then
				setAdsState(false)
			end
		end,
	})
	combatTab:Toggle({
		Title = "Auto-Reload (รีโหลดอัตโนมัติเมื่อกระสุนหมด)",
		Icon = "refresh-cw",
		Value = state.autoReload,
		Callback = function(v: boolean)
			set("autoReload", v)
		end,
	})
	combatTab:Slider({
		Title = "รัศมี Triggerbot (px)",
		Value = { Min = 6, Max = 120, Default = state.autoFireRadius },
		Step = 2,
		Callback = function(v: number)
			set("autoFireRadius", v)
		end,
	})
	combatTab:Toggle({
		Title = "Wall Check สำหรับ Auto-Fire",
		Icon = "shield",
		Value = state.autoFireWallCheck,
		Callback = function(v: boolean)
			set("autoFireWallCheck", v)
		end,
	})

	combatTab:Section({ Title = "Gun Config Mods (Enum.Guns — คืนค่าเมื่อปิด)" })
	toggleRefs.noRecoil = combatTab:Toggle({
		Title = "No Recoil (ไม่มีแรงดีดทุกปืน)",
		Icon = "sliders-horizontal",
		Value = state.noRecoil,
		Callback = function(v: boolean)
			set("noRecoil", v)
			applyGunMods()
		end,
	})
	toggleRefs.noSpread = combatTab:Toggle({
		Title = "No Spread (กระสุนตรงเป๊ะ 100%)",
		Icon = "target",
		Value = state.noSpread,
		Callback = function(v: boolean)
			set("noSpread", v)
			applyGunMods()
		end,
	})
	toggleRefs.fastReload = combatTab:Toggle({
		Title = "Fast Reload (รีโหลดไวมาก)",
		Icon = "zap",
		Value = state.fastReload,
		Callback = function(v: boolean)
			set("fastReload", v)
			applyGunMods()
		end,
	})
	combatTab:Slider({
		Title = "ตัวคูณเวลารีโหลด",
		Value = { Min = 0.05, Max = 1, Default = state.fastReloadMul },
		Step = 0.05,
		Callback = function(v: number)
			set("fastReloadMul", v)
			applyGunMods()
		end,
	})
	toggleRefs.fullAutoAll = combatTab:Toggle({
		Title = "Full-Auto ทุกปืน (ปลดปืนกึ่งอัตโนมัติเป็น Auto)",
		Icon = "flame",
		Value = state.fullAutoAll,
		Callback = function(v: boolean)
			set("fullAutoAll", v)
			applyGunMods()
		end,
	})
	toggleRefs.rpmBoost = combatTab:Toggle({
		Title = "RPM Boost (ยิงรัวขึ้น)",
		Icon = "zap",
		Value = state.rpmBoost,
		Callback = function(v: boolean)
			set("rpmBoost", v)
			applyGunMods()
		end,
	})
	combatTab:Slider({
		Title = "ตัวคูณความเร็วลั่นกระสุน (RPM x)",
		Value = { Min = 1, Max = 2.5, Default = state.rpmMultiplier },
		Step = 0.1,
		Callback = function(v: number)
			set("rpmMultiplier", v)
			applyGunMods()
		end,
	})
	toggleRefs.zeroSpinUp = combatTab:Toggle({
		Title = "Zero SpinUp (Minigun ยิงทันทีไม่รอรอบ)",
		Icon = "zap",
		Value = state.zeroSpinUp,
		Callback = function(v: boolean)
			set("zeroSpinUp", v)
			applyGunMods()
		end,
	})
	toggleRefs.maxRange = combatTab:Toggle({
		Title = "Max Range (ยิงไกลสุดแมพ 2500 studs)",
		Icon = "target",
		Value = state.maxRange,
		Callback = function(v: boolean)
			set("maxRange", v)
			applyGunMods()
		end,
	})
	toggleRefs.noWeightSlow = combatTab:Toggle({
		Title = "No Weight Slow (ถือปืนหนักวิ่งเร็วเต็มที่)",
		Icon = "navigation",
		Value = state.noWeightSlow,
		Callback = function(v: boolean)
			set("noWeightSlow", v)
			applyGunMods()
		end,
	})

	combatTab:Section({ Title = "Hitbox Expander (Client-side — ปิดเป็นค่าเริ่มต้น)" })
	toggleRefs.hitboxEnabled = combatTab:Toggle({
		Title = "ขยาย Hitbox ศัตรู (คืนขนาดเดิมเมื่อปิด/PANIC)",
		Icon = "square",
		Value = state.hitboxEnabled,
		Callback = function(v: boolean)
			set("hitboxEnabled", v)
			if not v then
				restoreAllHitboxes()
			end
		end,
	})
	combatTab:Dropdown({
		Title = "ส่วนที่ขยาย Hitbox",
		Values = HITBOX_PARTS,
		Value = state.hitboxPart,
		Callback = function(v: string)
			restoreAllHitboxes()
			set("hitboxPart", v)
		end,
	})
	combatTab:Slider({
		Title = "ขนาด Hitbox (studs)",
		Value = { Min = 2, Max = 10, Default = state.hitboxSize },
		Step = 0.5,
		Callback = function(v: number)
			set("hitboxSize", v)
		end,
	})
	combatTab:Slider({
		Title = "ความโปร่งใส Hitbox",
		Value = { Min = 0, Max = 1, Default = state.hitboxTransparency },
		Step = 0.05,
		Callback = function(v: number)
			set("hitboxTransparency", v)
		end,
	})

	combatTab:Section({ Title = "Hotkeys" })
	combatTab:Keybind({ Title = "Toggle Aim Lock", Value = state.aimToggleKey, Callback = function(n: string) if (Enum.KeyCode :: any)[n] then set("aimToggleKey", n) end end })
	combatTab:Keybind({ Title = "Toggle Auto-Fire", Value = state.fireToggleKey, Callback = function(n: string) if (Enum.KeyCode :: any)[n] then set("fireToggleKey", n) end end })
	combatTab:Keybind({ Title = "Toggle Auto-Bot", Value = state.botToggleKey, Callback = function(n: string) if (Enum.KeyCode :: any)[n] then set("botToggleKey", n) end end })
	combatTab:Keybind({ Title = "PANIC (ปิดทุกอย่าง)", Value = state.panicKey, Callback = function(n: string) if (Enum.KeyCode :: any)[n] then set("panicKey", n) end end })
	combatTab:Button({ Title = "PANIC ตอนนี้", Icon = "triangle-alert", Callback = panic })

	-- ============================================================
	--  TAB 2: Auto Bot & Farm
	-- ============================================================
	local botTab = Window:Tab({ Title = "Auto Bot", Icon = "bot" })
	botStatusP = botTab:Paragraph({ Title = "สถานะ Auto-Bot", Desc = "กำลังเตรียม..." })

	botTab:Section({ Title = "Auto Walk & Raid Defense Bot" })
	toggleRefs.autoBot = botTab:Toggle({
		Title = "เปิด Auto Walk & Combat Bot",
		Desc = "เดินหาศัตรู ล็อคหัว/ตัว สเตรฟ กระโดดหลบ ยิง และรีโหลดอัตโนมัติ",
		Icon = "bot",
		Value = state.autoBot,
		Callback = function(v: boolean)
			set("autoBot", v)
			applyGunMods()
			if not v then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds = false, false
				botStatusText, botStatusTh = "Idle", "ปิดอยู่"
				setAdsState(false)
				stopMove()
			end
		end,
	})
	botTab:Slider({ Title = "ระยะเริ่มยิง (studs)", Value = { Min = 50, Max = 500, Default = state.botEngageRange }, Step = 10, Callback = function(v: number) set("botEngageRange", v) end })
	botTab:Slider({ Title = "ระยะปะทะ (studs)", Value = { Min = 15, Max = 140, Default = state.botCombatRange }, Step = 5, Callback = function(v: number) set("botCombatRange", v) end })
	botTab:Slider({ Title = "ความนุ่ม Aim บอท", Value = { Min = 1, Max = 15, Default = state.botAimSmooth }, Step = 1, Callback = function(v: number) set("botAimSmooth", v) end })
	botTab:Toggle({
		Title = "God-Tier Bot Gun Mods (NoRecoil/NoSpread/FastReload/RPM)",
		Desc = "เปิดคอมโบปืนโหดสุดให้บอทอัตโนมัติ (คืนค่าเดิมเมื่อปิดบอท)",
		Icon = "sparkles",
		Value = state.botGodMods,
		Callback = function(v: boolean)
			set("botGodMods", v)
			applyGunMods()
		end,
	})
	botTab:Toggle({
		Title = "Auto-Adapt โหมด Juggernaut & Zombie",
		Desc = "ไคท์บอสระยะปลอดภัย หลบ Bloater/Grabber และยิงตัวอันตรายก่อนอัตโนมัติ",
		Icon = "flame",
		Value = state.autoAdaptSpecial,
		Callback = function(v: boolean)
			set("autoAdaptSpecial", v)
		end,
	})
	botTab:Slider({
		Title = "ระยะปลอดภัยโหมด Zombie (หลบ Bloater/Grabber)",
		Value = { Min = 14, Max = 50, Default = state.zombieSafeDist },
		Step = 2,
		Callback = function(v: number)
			set("zombieSafeDist", v)
		end,
	})
	botTab:Slider({
		Title = "ระยะไคท์บอส Juggernaut / Krampus (studs)",
		Value = { Min = 28, Max = 110, Default = state.bossKiteDist },
		Step = 4,
		Callback = function(v: number)
			set("bossKiteDist", v)
		end,
	})
	botTab:Toggle({
		Title = "เน้นยิง Boss ก่อน (Juggernaut / Krampus / Boss Drone)",
		Icon = "crown",
		Value = state.bossPriority,
		Callback = function(v: boolean)
			set("bossPriority", v)
		end,
	})
	botTab:Toggle({ Title = "Pro Strafe ซ้าย-ขวาขณะยิง", Icon = "move", Value = state.botStrafe, Callback = function(v: boolean) set("botStrafe", v) end })
	botTab:Toggle({ Title = "Pro B-Hop กระโดดหลบกระสุน", Icon = "navigation", Value = state.botBhop, Callback = function(v: boolean) set("botBhop", v) end })
	botTab:Toggle({ Title = "Auto Equip Gun (ถือปืนอัตโนมัติ)", Icon = "crosshair", Value = state.botAutoEquip, Callback = function(v: boolean) set("botAutoEquip", v) end })
	botTab:Toggle({ Title = "Wall Check ก่อนยิงของบอท", Icon = "shield", Value = state.botWallCheck, Callback = function(v: boolean) set("botWallCheck", v) end })

	botTab:Section({ Title = "Survival, Auto-Heal & Economy Auto" })
	botTab:Toggle({
		Title = "Auto-Heal (ใช้ Medkit / Bandages / Painkillers อัตโนมัติ)",
		Desc = "กดใช้ของฮีลอัตโนมัติเมื่อเลือดต่ำกว่าเกณฑ์",
		Icon = "heart",
		Value = state.autoHeal,
		Callback = function(v: boolean)
			set("autoHeal", v)
		end,
	})
	botTab:Slider({
		Title = "เกณฑ์เลือด Auto-Heal (%)",
		Value = { Min = 20, Max = 90, Default = state.autoHealHpPct },
		Step = 5,
		Callback = function(v: number)
			set("autoHealHpPct", v)
		end,
	})
	botTab:Toggle({
		Title = "Auto-Revive เพื่อนที่ล้มใกล้ตัว (Defibrillator)",
		Icon = "users",
		Value = state.autoRevive,
		Callback = function(v: boolean)
			set("autoRevive", v)
		end,
	})
	botTab:Toggle({
		Title = "Auto-Claim Daily Rewards & Quests",
		Desc = "รับรางวัลรายวัน + เควสเพชรอัตโนมัติเมื่อพร้อม",
		Icon = "sparkles",
		Value = state.autoClaimRewards,
		Callback = function(v: boolean)
			set("autoClaimRewards", v)
		end,
	})
	botTab:Toggle({
		Title = "Auto-Queue FBI (เข้าคิวฝั่ง FBI ในล็อบบี้ — ปิดเป็นค่าเริ่มต้น)",
		Icon = "shield",
		Value = state.autoQueueFbi,
		Callback = function(v: boolean)
			set("autoQueueFbi", v)
		end,
	})
	botTab:Toggle({
		Title = "Auto Pickup ของตกใกล้ตัว (ระยะ 7 studs)",
		Desc = "ยิง ItemPickupRemote เก็บปืน/ยา/ระเบิดอัตโนมัติ",
		Icon = "package",
		Value = state.autoPickup,
		Callback = function(v: boolean)
			set("autoPickup", v)
		end,
	})
	botTab:Toggle({
		Title = "Auto Take Armor Plates (ระยะ 7 studs)",
		Desc = "ยิง PlateRemote หยิบเกราะอัตโนมัติเมื่อยังไม่มีเกราะ",
		Icon = "shield",
		Value = state.autoPlate,
		Callback = function(v: boolean)
			set("autoPlate", v)
		end,
	})
	botTab:Toggle({
		Title = "Anti-AFK ในเกม (IdleOff)",
		Desc = "กันระบบเกมเตะเข้าสถานะ AFK อัตโนมัติ (IdleHandler)",
		Icon = "clock",
		Value = state.antiAfkIdle,
		Callback = function(v: boolean)
			set("antiAfkIdle", v)
			pcall(function()
				LocalPlayer:SetAttribute("IdleOff", if v then true else nil)
			end)
		end,
	})

	-- ============================================================
	--  TAB 3: Visuals
	-- ============================================================
	local visualsTab = Window:Tab({ Title = "Visuals", Icon = "eye" })
	espStatusP = visualsTab:Paragraph({ Title = "สถานะ ESP", Desc = "กำลังเตรียม..." })
	local function espTgl(title: string, key: string, icon: string)
		visualsTab:Toggle({ Title = title, Icon = icon, Value = state[key], Callback = function(v: boolean) set(key, v) end })
	end
	visualsTab:Section({ Title = "Entity & World ESP" })
	espTgl("เปิด ESP หลัก", "espEnabled", "eye")
	espTgl("แสดงศัตรู (FBI NPC + Enemy Players)", "espEnemies", "crosshair")
	espTgl("แสดงซอมบี้ (แยกสี Grabber/Bloater/Spitter)", "espZombies", "flame")
	espTgl("แสดง Boss (Juggernaut / Krampus / Boss Drone)", "espBoss", "crown")
	espTgl("แสดงเพื่อนร่วมทีม", "espAllies", "users")
	espTgl("แสดง Drones", "espDrones", "radar")
	espTgl("แสดงของตก (ItemPickup)", "espPickups", "package")
	espTgl("แสดงกล่องเกราะ (ArmorPlates)", "espPlates", "shield")
	espTgl("กรอบ (Box)", "espBox", "square")
	espTgl("ชื่อ", "espName", "type")
	espTgl("ระยะ", "espDistance", "ruler")
	espTgl("แถบเลือด", "espHealth", "heart")
	espTgl("โครงกระดูก (R15)", "espSkeleton", "sparkles")
	espTgl("เส้นชี้ (Tracer)", "espTracer", "navigation")
	espTgl("Chams (Highlight ใต้ gethui)", "espChams", "flame")
	visualsTab:Slider({ Title = "ระยะสูงสุด ESP", Value = { Min = 100, Max = 3000, Default = state.espMaxDistance }, Step = 100, Callback = function(v: number) set("espMaxDistance", v) end })

	visualsTab:Section({ Title = "2D Tactical Radar" })
	espTgl("เปิดมินิเรดาร์ 2D", "radarEnabled", "radar")
	visualsTab:Slider({ Title = "ระยะเรดาร์ (studs)", Value = { Min = 60, Max = 600, Default = state.radarRange }, Step = 20, Callback = function(v: number) set("radarRange", v) end })
	visualsTab:Slider({ Title = "ขนาดเรดาร์ (px)", Value = { Min = 60, Max = 130, Default = state.radarSize }, Step = 5, Callback = function(v: number) set("radarSize", v) end })

	-- ============================================================
	--  TAB 4: QOL & Info
	-- ============================================================
	local qolTab = Window:Tab({ Title = "QOL & Info", Icon = "wrench" })
	matchStatusP = qolTab:Paragraph({ Title = "ข้อมูล Raid", Desc = "กำลังโหลด..." })
	qolTab:Section({ Title = "ตัวช่วย & Movement" })
	qolTab:Toggle({ Title = "Auto-Unstuck Ragdoll / Anti-Freeze", Desc = "แก้บั๊กตัวละครค้างเดินไม่ได้ (Ragdolled=true) อัตโนมัติ", Icon = "shield", Value = state.autoUnstuckRagdoll, Callback = function(v: boolean) set("autoUnstuckRagdoll", v) end })
	qolTab:Button({
		Title = "ปลดล็อกตัวละครค้างทันที (Unstuck Now)",
		Icon = "rotate-ccw",
		Callback = function()
			unstuckRagdollNow()
			WindUI:Notify({ Title = "FBI Raid Defense", Content = "ปลดล็อก Ragdoll / WalkSpeed เรียบร้อย!", Icon = "check", Duration = 2.5 })
		end,
	})
	qolTab:Button({
		Title = "รับโค้ดไลค์ล่าสุด (LikeCode)",
		Desc = "ยิง CodesRemote ด้วย ReplicatedStorage.LikeCode",
		Icon = "sparkles",
		Callback = function()
			local code = ReplicatedStorage:GetAttribute("LikeCode")
			local cr = getNetRemote("CodesRemote")
			if type(code) == "string" and code ~= "" and cr and type(cr.FireServer) == "function" then
				pcall(function() cr:FireServer("Redeem", code) end)
				pcall(function() cr:FireServer(code) end)
				safeIdentity()
				WindUI:Notify({ Title = "CodesRemote", Content = "ส่งโค้ด: " .. code, Icon = "sparkles", Duration = 3 })
			end
		end,
	})
	qolTab:Toggle({ Title = "No Suppression (ตัดอาการจอเบลอ/สั่นตอนโดนยิงกด)", Icon = "eye", Value = state.noSuppression, Callback = function(v: boolean) set("noSuppression", v) end })
	qolTab:Toggle({ Title = "No Flash Blind (กันแสงแฟลชบังจอ)", Icon = "sun", Value = state.noFlash, Callback = function(v: boolean) set("noFlash", v) end })
	qolTab:Toggle({ Title = "Always Sprint", Icon = "zap", Value = state.alwaysSprint, Callback = function(v: boolean) set("alwaysSprint", v) end })
	toggleRefs.customSpeed = qolTab:Toggle({ Title = "Speed Boost (WalkSpeed)", Icon = "navigation", Value = state.customSpeed, Callback = function(v: boolean) set("customSpeed", v) end })
	qolTab:Slider({ Title = "ความเร็วเดิน (WalkSpeed)", Value = { Min = 16, Max = 42, Default = state.speedValue }, Step = 1, Callback = function(v: number) set("speedValue", v) end })

	-- Apply initial Anti-AFK & Gun Mods
	if state.antiAfkIdle then
		pcall(function()
			LocalPlayer:SetAttribute("IdleOff", true)
		end)
	end
	applyGunMods()

	-- ============================================================
	--  ESP Pool
	-- ============================================================
	type EspSet = { box: any, name: any, dist: any, hpBack: any, hp: any, tracer: any, bones: { any }, chams: Highlight? }
	local espMap: { [any]: EspSet } = {}
	local worldLabels: { [Instance]: any } = {}

	local function chamsParent(): Instance
		local ok, hui = pcall(function()
			return if type(gethui) == "function" then gethui() else nil
		end)
		if ok and typeof(hui) == "Instance" then
			return hui
		end
		return game:GetService("CoreGui")
	end

	local function destroyEsp(key: any)
		local s = espMap[key]
		if not s then
			return
		end
		espMap[key] = nil
		for _, o in ipairs({ s.box, s.name, s.dist, s.hpBack, s.hp, s.tracer }) do
			pcall(function()
				maid:RemoveDrawing(o)
			end)
		end
		for _, b in ipairs(s.bones) do
			pcall(function()
				maid:RemoveDrawing(b)
			end)
		end
		if s.chams then
			pcall(function()
				s.chams:Destroy()
			end)
		end
	end

	local function getEsp(key: any): EspSet?
		if espMap[key] then
			return espMap[key]
		end
		local box = maid:AddDrawing("Square", { Thickness = 1.4, Filled = false, Transparency = 1, Visible = false })
		local name = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Visible = false })
		local dist = maid:AddDrawing("Text", { Size = 11, Center = true, Outline = true, Visible = false })
		local hpBack = maid:AddDrawing("Line", { Thickness = 4, Color = Color3.new(0, 0, 0), Transparency = 1, Visible = false })
		local hp = maid:AddDrawing("Line", { Thickness = 2, Transparency = 1, Visible = false })
		local tracer = maid:AddDrawing("Line", { Thickness = 1, Transparency = 0.8, Visible = false })
		if not (box and name and dist and hpBack and hp and tracer) then
			return nil
		end
		local bones = {}
		for i = 1, #R15_BONES do
			bones[i] = maid:AddDrawing("Line", { Thickness = 1, Transparency = 0.9, Visible = false })
		end
		local created: EspSet = { box = box, name = name, dist = dist, hpBack = hpBack, hp = hp, tracer = tracer, bones = bones, chams = nil }
		espMap[key] = created
		return created
	end

	local function hideEsp(s: EspSet)
		s.box.Visible = false; s.name.Visible = false; s.dist.Visible = false
		s.hpBack.Visible = false; s.hp.Visible = false; s.tracer.Visible = false
		for _, b in ipairs(s.bones) do b.Visible = false end
		if s.chams then s.chams.Enabled = false end
	end

	maid:Add(function()
		for k in pairs(espMap) do destroyEsp(k) end
		for inst, lbl in pairs(worldLabels) do
			pcall(function() maid:RemoveDrawing(lbl) end)
			worldLabels[inst] = nil
		end
	end)
	maid:Connect(Players.PlayerRemoving, destroyEsp)

	-- ============================================================
	--  Input Listeners
	-- ============================================================
	maid:Connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			holdingRMB = true
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode == keyCodeFromName(state.panicKey, Enum.KeyCode.End) then
			panic()
			return
		end
		if processed then
			return
		end
		if input.KeyCode == keyCodeFromName(state.aimKey, Enum.KeyCode.E) then
			holdingKey = true
		elseif input.KeyCode == keyCodeFromName(state.aimToggleKey, Enum.KeyCode.Z) then
			state.aimEnabled = not state.aimEnabled
			pcall(function() toggleRefs.aimEnabled:Set(state.aimEnabled) end)
		elseif input.KeyCode == keyCodeFromName(state.fireToggleKey, Enum.KeyCode.X) then
			state.autoFire = not state.autoFire
			pcall(function() toggleRefs.autoFire:Set(state.autoFire) end)
		elseif input.KeyCode == keyCodeFromName(state.markTargetKey, Enum.KeyCode.T) then
			-- Mark nearest enemy player to cursor as Priority Target
			local cam = workspace.CurrentCamera
			if cam then
				local cursor = UserInputService:GetMouseLocation()
				local bestPl: Player? = nil
				local bestD = math.huge
				for _, pl in ipairs(Players:GetPlayers()) do
					if pl ~= LocalPlayer and pl.Character then
						local r = pl.Character:FindFirstChild("HumanoidRootPart")
						if r and r:IsA("BasePart") then
							local sp, on = cam:WorldToViewportPoint(r.Position)
							if on and sp.Z > 0 then
								local d = (Vector2.new(sp.X, sp.Y) - cursor).Magnitude
								if d < bestD then
									bestD = d
									bestPl = pl
								end
							end
						end
					end
				end
				if bestPl then
					set("priorityPlayerName", bestPl.Name)
					pcall(function()
						WindUI:Notify({ Title = "Priority Target", Content = "ล็อคเป้าหมายหลัก: " .. bestPl.DisplayName .. " (" .. bestPl.Name .. ")", Icon = "crosshair", Duration = 3 })
					end)
				end
			end
		elseif input.KeyCode == keyCodeFromName(state.botToggleKey, Enum.KeyCode.B) then
			state.autoBot = not state.autoBot
			applyGunMods()
			pcall(function() toggleRefs.autoBot:Set(state.autoBot) end)
			if not state.autoBot then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds = false, false
				setAdsState(false)
				stopMove()
			end
		end
	end)
	maid:Connect(UserInputService.InputEnded, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			holdingRMB = false
		elseif input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == keyCodeFromName(state.aimKey, Enum.KeyCode.E) then
			holdingKey = false
		end
	end)
	maid:Connect(UserInputService.WindowFocusReleased, function()
		holdingRMB, holdingKey = false, false
	end)

	-- ============================================================
	--  Background Loop: Auto-Bot + Auto Pickup + Auto Plate + Anti-AFK
	-- ============================================================
	maid:Spawn(function(m)
		local wpList: { Vector3 } = {}
		local wpIdx = 1
		local lastGoal: Vector3? = nil
		local lastPathAt = 0
		local lastPos: Vector3? = nil
		local lastMoveAt = os.clock()
		local strafeDir = 1
		local nextStrafeAt = 0
		local nextJumpAt = 0
		local lastPickAt = 0
		local lastPlateAt = 0
		local lastHealAt = 0
		local lastClaimAt = 0
		local lastFbiQueueAt = 0
		local stuckRagdollSince: number? = nil

		local function followGoal(hrp: BasePart, hum: Humanoid, goal: Vector3)
			local now = os.clock()
			if #wpList == 0 or wpIdx > #wpList or not lastGoal or (goal - lastGoal).Magnitude > 14 or now - lastPathAt > 1.6 then
				local path = PathfindingService:CreatePath({ AgentRadius = 2.2, AgentHeight = 5.5, AgentCanJump = true, WaypointSpacing = 4.5 })
				local ok = pcall(function() path:ComputeAsync(hrp.Position, goal) end)
				if ok and path.Status == Enum.PathStatus.Success then
					wpList = {}
					local wps = path:GetWaypoints()
					for i = 2, #wps do table.insert(wpList, wps[i].Position) end
				else
					wpList = { goal }
				end
				wpIdx = 1
				lastGoal = goal
				lastPathAt = now
			end
			while wpIdx < #wpList and flatDist(hrp.Position, wpList[wpIdx]) < 4.5 do
				wpIdx += 1
			end
			local nextWp = wpList[wpIdx] or goal
			if nextWp.Y - hrp.Position.Y > 2.2 then
				hum.Jump = true
			end
			hum:MoveTo(nextWp)

			if not lastPos or flatDist(hrp.Position, lastPos) > 1.8 then
				lastPos = hrp.Position
				lastMoveAt = now
			elseif now - lastMoveAt > 1.2 then
				lastMoveAt = now
				hum.Jump = true
				table.clear(wpList)
			end
		end

		while m:IsAlive() do
			local now = os.clock()
			if state.antiAfkIdle and LocalPlayer:GetAttribute("IdleOff") ~= true then
				pcall(function() LocalPlayer:SetAttribute("IdleOff", true) end)
			end

			-- Auto-Unstuck Ragdoll (fixes getting frozen at WalkSpeed=0 in Lobby or after Ragdoll)
			if state.autoUnstuckRagdoll then
				local po = getPO()
				local isRag = po and po.States and readState(po.States.Ragdolled) == true
				if isRag then
					if isInLobby() then
						unstuckRagdollNow()
					else
						stuckRagdollSince = stuckRagdollSince or now
						if now - (stuckRagdollSince :: number) > 3.5 then
							unstuckRagdollNow()
							stuckRagdollSince = nil
						end
					end
				else
					stuckRagdollSince = nil
				end
			end

			-- Auto-Claim Daily Rewards & Quests (throttled every 12s)
			if state.autoClaimRewards and now - lastClaimAt > 12 then
				lastClaimAt = now
				local rr = getNetRemote("RewardsRemote")
				if rr and type(rr.FireServer) == "function" then
					pcall(function() rr:FireServer("Claim") end)
					safeIdentity()
				end
				local qr = getNetRemote("QuestRemote")
				if qr and type(qr.FireServer) == "function" then
					pcall(function() qr:FireServer("Claim") end)
					safeIdentity()
				end
			end

			-- Auto-Queue FBI in Lobby (OFF by default)
			if state.autoQueueFbi and isInLobby() and now - lastFbiQueueAt > 4 then
				local opt = LocalPlayer:GetAttribute("FBIOption")
				local want = LocalPlayer:GetAttribute("WantFBI") == true or LocalPlayer:GetAttribute("PlayFBI") == true
				local jr = getNetRemote("JoinFBIRemote")
				if jr and type(jr.FireServer) == "function" then
					if opt == "Join" then
						lastFbiQueueAt = now
						pcall(function() jr:FireServer("Join") end)
						safeIdentity()
					elseif opt == "Queue" and not want then
						lastFbiQueueAt = now
						pcall(function() jr:FireServer("Toggle") end)
						safeIdentity()
					end
				end
			end

			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local alive = hum ~= nil and hrp ~= nil and hrp:IsA("BasePart") and hum.Health > 0

			if isInLobby() or not alive then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds = false, false
				botStatusText = if isInLobby() then "In Lobby" else "Respawning"
				botStatusTh = if isInLobby() then "อยู่ใน Lobby รอเริ่มรอบ..." else "รอเกิดใหม่..."
				task.wait(0.3)
				continue
			end

			local myPos = (hrp :: BasePart).Position
			local myHum = hum :: Humanoid
			local myChar = char :: Model

			-- Auto-Heal when HP <= threshold (uses PlayerObject:UseSupply or Backpack Medkit/Bandages)
			if state.autoHeal and now - lastHealAt > 2.2 then
				local hpPct = (myHum.Health / math.max(myHum.MaxHealth, 1)) * 100
				if hpPct <= (tonumber(state.autoHealHpPct) or 65) and myChar:GetAttribute("Bandaging") == nil then
					local po = getPO()
					if po and type(po.UseSupply) == "function" then
						for _, kind in ipairs(HEAL_SUPPLIES) do
							local bpItem = LocalPlayer.Backpack:FindFirstChild(kind) or myChar:FindFirstChild(kind)
							if bpItem then
								lastHealAt = now
								pcall(function() po:UseSupply(kind) end)
								safeIdentity()
								break
							end
						end
					end
				end
			end

			-- Auto-Revive nearby downed ally if carrying Defibrillator
			if state.autoRevive and now - lastHealAt > 2.0 then
				local hasDefib = LocalPlayer.Backpack:FindFirstChild("Defibrillator") or myChar:FindFirstChild("Defibrillator")
				if hasDefib then
					local mySide = getMySide()
					for _, pl in ipairs(Players:GetPlayers()) do
						if pl ~= LocalPlayer and pl.Character and pl.Character:GetAttribute("RaidSide") == mySide then
							local pRoot = pl.Character:FindFirstChild("HumanoidRootPart")
							local pHum = pl.Character:FindFirstChildOfClass("Humanoid")
							if pRoot and pRoot:IsA("BasePart") and (pl.Character:GetAttribute("Downed") == true or (pHum and pHum.Health > 0 and pHum.Health <= 15)) then
								if (pRoot.Position - myPos).Magnitude <= 8 then
									local po = getPO()
									if po and type(po.UseSupply) == "function" then
										lastHealAt = now
										pcall(function() po:UseSupply("Defibrillator") end)
										safeIdentity()
										break
									end
								end
							end
						end
					end
				end
			end

			-- Auto Pickup nearby ItemPickup (<= 7 studs)
			if state.autoPickup and now - lastPickAt > 0.45 then
				local pickRemote = getNetRemote("ItemPickupRemote")
				if pickRemote and type(pickRemote.FireServer) == "function" then
					for _, item in ipairs(CollectionService:GetTagged("ItemPickup")) do
						if item:IsA("Model") and item.Parent then
							local pPos = item:GetPivot().Position
							if (pPos - myPos).Magnitude <= 6.8 then
								lastPickAt = now
								pcall(function() pickRemote:FireServer("Pick", item) end)
								safeIdentity()
								break
							end
						end
					end
				end
			end

			-- Auto Take Armor Plates (<= 7 studs when not plated)
			if state.autoPlate and not myChar:GetAttribute("Plated") and now - lastPlateAt > 0.6 then
				local plateRemote = getNetRemote("PlateRemote")
				if plateRemote and type(plateRemote.FireServer) == "function" then
					for _, def in ipairs(CollectionService:GetTagged("RaidDefense")) do
						if def:IsA("Model") and def.Parent and def:GetAttribute("Defense") == "ArmorPlates" and (tonumber(def:GetAttribute("Plates")) or 0) > 0 then
							if (def:GetPivot().Position - myPos).Magnitude <= 6.8 then
								lastPlateAt = now
								pcall(function() plateRemote:FireServer("Take", def) end)
								safeIdentity()
								break
							end
						end
					end
				end
			end

			if not state.autoBot then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds = false, false
				botStatusText, botStatusTh = "Idle", "ปิดอยู่"
				task.wait(0.2)
				continue
			end

			-- Auto Equip primary gun (also recovers immediately after ZombieHolster ends!)
			local eq = myChar:FindFirstChildOfClass("Tool")
			if state.botAutoEquip and not isGunTool(eq) then
				local holster = myChar:GetAttribute("ZombieHolster")
				local holstered = type(holster) == "number" and (workspace:GetServerTimeNow() - holster) < 8
				if not holstered then
					local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
					if bp then
						for _, t in ipairs(bp:GetChildren()) do
							if isGunTool(t) then
								pcall(function() myHum:EquipTool(t :: Tool) end)
								break
							end
						end
					end
				end
			end

			-- Find nearest & highest-threat visible enemy (Juggernaut / Krampus / Grabber / Bloater / Spitter)
			local targets = collectTargets()
			local nearest: TargetInfo? = nil
			local nearestD = math.huge
			local visEnemy: TargetInfo? = nil
			local visPart: BasePart? = nil
			local visScore = math.huge
			local visD = math.huge
			local closestDangerPos: Vector3? = nil
			local closestDangerD = math.huge
			local closestDangerLabel = ""
			local camPos = if camera then camera.CFrame.Position else myPos + Vector3.new(0, 2, 0)
			local zSafe = tonumber(state.zombieSafeDist) or 26
			local bKite = tonumber(state.bossKiteDist) or 52

			-- If currently grabbed by a Zombie Grabber, lock directly onto its Head!
			local grabberObj = myChar:FindFirstChild("ZombieGrabber")
			local grabberModel = if grabberObj and grabberObj:IsA("ObjectValue") and typeof(grabberObj.Value) == "Instance" then grabberObj.Value else nil

			for _, info in ipairs(targets) do
				if not filterAllows(info) then
					continue
				end
				local d = (info.root.Position - myPos).Magnitude
				local isPrio = isPriorityTarget(info)
				if isPrio then
					nearestD = -1
					nearest = info
				elseif d < nearestD then
					nearestD = d
					nearest = info
				end
				if state.autoAdaptSpecial then
					if info.isBoss and d < bKite * 0.85 and d < closestDangerD then
						closestDangerD = d
						closestDangerPos = info.root.Position
						closestDangerLabel = "Boss"
					elseif info.isZombie then
						local dangerR = if info.zombieKind == "Bloater" then math.max(zSafe, 24) elseif info.zombieKind == "Grabber" then math.max(zSafe, 22) else math.max(14, zSafe * 0.65)
						if d < dangerR and d < closestDangerD then
							closestDangerD = d
							closestDangerPos = info.root.Position
							closestDangerLabel = info.zombieKind or "Zombie"
						end
					end
				end
				if d <= (tonumber(state.botEngageRange) or 280) then
					local chosen: BasePart? = nil
					if not state.botWallCheck or info.isDrone or info.model == grabberModel then
						chosen = info.head or info.root
					else
						for _, cname in ipairs(AUTO_PARTS) do
							local p = info.model:FindFirstChild(cname)
							if p and p:IsA("BasePart") and isVisible(camPos, p.Position, info.model) then
								chosen = p
								break
							end
						end
					end
					if chosen then
						local threat = info.threatBonus
						if isPrio then
							threat += 10000
						end
						if info.isBoss and state.bossPriority then
							threat += 120
						end
						if info.model == grabberModel then
							threat += 500
						end
						-- Close zombies get huge urgency bonus so you never get swarmed!
						if info.isZombie and d < 35 then
							threat += (35 - d) * 4
						end
						local sc = d - threat
						if sc < visScore then
							visScore = sc
							visD = d
							visEnemy = info
							visPart = chosen
						end
					end
				end
			end

			if visEnemy and visPart then
				botTarget = visEnemy
				botTargetPart = visPart
				botWantsAds = visD > 20 and not visEnemy.isZombie and isGunTool(eq)
				local fireOk = false
				if camera and isGunTool(eq) then
					local sp, on = camera:WorldToViewportPoint(aimPointOf(visPart))
					local center = camera.ViewportSize * 0.5
					if on and sp.Z > 0 and (Vector2.new(sp.X, sp.Y) - center).Magnitude <= (tonumber(state.botFireAnglePx) or 42) then
						fireOk = true
					end
				end
				botWantsFire = fireOk

				-- Special-Mode Adaptive Movement: Kite Boss / Backpedal Zombies / Standard Strafe
				if closestDangerPos and state.autoAdaptSpecial then
					local away = Vector3.new(myPos.X - closestDangerPos.X, 0, myPos.Z - closestDangerPos.Z)
					if away.Magnitude > 0.4 then
						away = away.Unit
						if now >= nextStrafeAt then
							strafeDir = if math.random() < 0.5 then -1 else 1
							nextStrafeAt = now + 0.7 + math.random() * 0.6
						end
						local perp = Vector3.new(-away.Z, 0, away.X) * strafeDir
						myHum:MoveTo(myPos + (away * 16 + perp * 8))
					end
					if state.botBhop and myHum.FloorMaterial ~= Enum.Material.Air and now >= nextJumpAt then
						nextJumpAt = now + 0.55 + math.random() * 0.35
						myHum.Jump = true
					end
					botStatusText = string.format("Kite %s -> %s (%.0fm)%s", closestDangerLabel, visEnemy.name, visD, if fireOk then " [FIRE]" else "")
					botStatusTh = string.format("ไคท์หนี %s + ยิง %s (%.0f studs)%s", closestDangerLabel, visEnemy.name, visD, if fireOk then " [กำลังยิง]" else "")
				else
					local combatR = if visEnemy.isBoss and state.autoAdaptSpecial then bKite elseif visEnemy.isZombie and state.autoAdaptSpecial then zSafe else (tonumber(state.botCombatRange) or 55)
					local flat = Vector3.new(visEnemy.root.Position.X - myPos.X, 0, visEnemy.root.Position.Z - myPos.Z)
					if flat.Magnitude > 0.5 then
						flat = flat.Unit
						if visD > combatR * 1.15 then
							followGoal(hrp :: BasePart, myHum, visEnemy.root.Position)
						elseif visD < math.max(12, combatR * 0.65) then
							myHum:MoveTo(myPos - flat * 15)
						elseif state.botStrafe then
							if now >= nextStrafeAt then
								strafeDir = if math.random() < 0.5 then -1 else 1
								nextStrafeAt = now + 0.5 + math.random() * 0.6
							end
							local right = Vector3.new(-flat.Z, 0, flat.X) * strafeDir
							myHum:MoveTo(myPos + right * 14)
						end
					end
					if state.botBhop and myHum.FloorMaterial ~= Enum.Material.Air and now >= nextJumpAt then
						nextJumpAt = now + 0.65 + math.random() * 0.45
						myHum.Jump = true
					end
					botStatusText = string.format("Engage %s (%.0fm)%s", visEnemy.name, visD, if fireOk then " [FIRE]" else "")
					botStatusTh = string.format("ปะทะ %s (%.0f studs)%s", visEnemy.name, visD, if fireOk then " [กำลังยิง]" else "")
				end
			elseif nearest then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds = false, false
				followGoal(hrp :: BasePart, myHum, nearest.root.Position)
				botStatusText = string.format("Hunt %s (%.0fm)", nearest.name, nearestD)
				botStatusTh = string.format("ไล่ล่า %s (%.0f studs)", nearest.name, nearestD)
			else
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds = false, false
				local breach = ReplicatedStorage:GetAttribute("RaidBreach")
				if typeof(breach) == "Vector3" and flatDist(myPos, breach) > 35 then
					followGoal(hrp :: BasePart, myHum, breach)
					botStatusText = "Patrol Breach"
					botStatusTh = "เดินเฝ้าจุดบุก (RaidBreach)"
				else
					botStatusText = "Waiting Enemies"
					botStatusTh = "รอศัตรูเวฟถัดไป..."
				end
			end

			task.wait(0.16)
		end
	end)

	-- ============================================================
	--  RenderStep 1: Aim Lock + Background Auto-Fire/ADS/Reload + QOL
	-- ============================================================
	maid:BindRenderStep("NewsoyesFBIAim", Enum.RenderPriority.Camera.Value + 10, function(dt: number)
		camera = workspace.CurrentCamera
		local cam = camera
		local myChar = LocalPlayer.Character
		local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
		local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
		local po = getPO()

		-- Clear suppression / flashbang blind
		if po and type(po.States) == "table" then
			if state.noSuppression then
				local sup = readState(po.States.Suppression)
				if type(sup) == "number" and sup > 0 then
					writeState(po.States.Suppression, 0)
				end
			end
			if state.noFlash then
				local fl = readState(po.States.FlashBlind)
				if type(fl) == "number" and fl > 0 then
					writeState(po.States.FlashBlind, 0)
				end
			end
		end

		if not cam or not myChar or not myHum or not myRoot or myHum.Health <= 0 or isInLobby() then
			lockedTarget, lockedPart = nil, nil
			setAdsState(false)
			fovCircle.Visible = false
			lockDot.Visible = false
			lockLine.Visible = false
			return
		end

		local viewport = cam.ViewportSize
		local cursor = UserInputService:GetMouseLocation()
		local center = viewport * 0.5
		local fov = tonumber(state.aimFov) or 220
		local origin = cam.CFrame.Position
		local tool = myChar:FindFirstChildOfClass("Tool")
		local holdingGun = isGunTool(tool)

		fovCircle.Visible = state.showFov and state.aimEnabled
		if fovCircle.Visible then
			fovCircle.Position = cursor
			fovCircle.Radius = fov
		end

		local targets = collectTargets()
		local activePart: BasePart? = nil
		local smoothVal = tonumber(state.aimSmoothing) or 4

		local aimActive = state.aimEnabled and (
			state.aimMode == "Always On"
			or (state.aimMode == "Hold Key" and holdingKey)
			or (state.aimMode == "Hold Right Mouse" and holdingRMB)
		)

		if state.autoBot and botTarget and botTargetPart and botTargetPart.Parent then
			lockedTarget = botTarget
			lockedPart = botTargetPart
			activePart = botTargetPart
			smoothVal = tonumber(state.botAimSmooth) or 2
		elseif aimActive then
			local maxDist = tonumber(state.aimMaxDistance) or 900
			local found: BasePart? = nil
			if state.aimSticky and lockedTarget then
				for _, info in ipairs(targets) do
					if info.key == lockedTarget.key then
						local p = evaluateTarget(info, cursor, fov * 1.45, origin, cam, maxDist, state.aimWallCheck)
						if p then
							lockedTarget = info
							lockedPart = p
							found = p
						end
						break
					end
				end
			end
			if not found then
				local bestI: TargetInfo?, bestP: BasePart?, bestS = nil, nil, math.huge
				for _, info in ipairs(targets) do
					local p, _, sc = evaluateTarget(info, cursor, fov, origin, cam, maxDist, state.aimWallCheck)
					if p and sc < bestS then
						bestS = sc
						bestI = info
						bestP = p
					end
				end
				lockedTarget = bestI
				lockedPart = bestP
				found = bestP
			end
			activePart = found
		else
			lockedTarget, lockedPart = nil, nil
		end

		if activePart and activePart.Parent then
			local pt = aimPointOf(activePart)
			local desired = pt - origin
			if desired.Magnitude > 0.05 and isFiniteVector(desired) then
				local blended = cam.CFrame.LookVector:Lerp(desired.Unit, smoothAlpha(smoothVal, dt))
				if blended.Magnitude > 1e-4 then
					cam.CFrame = CFrame.lookAt(origin, origin + blended.Unit)
				end
			end
			local sp, on = cam:WorldToViewportPoint(pt)
			local vis = on and sp.Z > 0
			lockDot.Visible = vis
			lockLine.Visible = vis and state.showSnapline
			if vis then
				local p2 = Vector2.new(sp.X, sp.Y)
				lockDot.Position = p2
				lockLine.From = center
				lockLine.To = p2
			end
		else
			lockDot.Visible = false
			lockLine.Visible = false
		end

		-- Background-Safe Auto-Reload & Auto-Fire via PlayerObject
		if po and holdingGun then
			local now = os.clock()
			if state.autoReload and type(po.GetGunAmmo) == "function" and type(po.ReloadGun) == "function" and now - lastReloadAt > 0.6 then
				local okA, ammo = pcall(function() return po:GetGunAmmo() end)
				safeIdentity()
				if okA and type(ammo) == "number" and ammo <= 0 then
					lastReloadAt = now
					pcall(function() po:ReloadGun() end)
					safeIdentity()
				end
			end

			local wantFire = state.autoBot and botWantsFire
			local wantAds = state.autoBot and botWantsAds

			if not wantFire and state.autoFire then
				local rad = tonumber(state.autoFireRadius) or 26
				local maxF = tonumber(state.autoFireMaxDist) or 550
				for _, info in ipairs(targets) do
					if evaluateTarget(info, center, rad, origin, cam, maxF, state.autoFireWallCheck) then
						wantFire = true
						break
					end
				end
			end
			if not wantAds and state.autoAds and activePart ~= nil then
				wantAds = true
			end

			setAdsState(wantAds)
			if wantFire and type(po.FireGun) == "function" and now - lastFireAt > 0.03 then
				lastFireAt = now
				pcall(function() po:FireGun() end)
				safeIdentity()
			end
		else
			setAdsState(false)
		end

		-- Always Sprint / Custom Speed
		if state.alwaysSprint and po and type(po.IsSprinting) == "function" and type(po.ToggleSprint) == "function" and myHum.MoveDirection.Magnitude > 0.1 then
			local okS, spr = pcall(function() return po:IsSprinting() end)
			safeIdentity()
			if okS and not spr then
				pcall(function() po:ToggleSprint() end)
				safeIdentity()
			end
		end
		if state.customSpeed and not myHum.Sit then
			local spd = math.clamp(tonumber(state.speedValue) or 26, 16, 42)
			if myHum.WalkSpeed < spd then
				myHum.WalkSpeed = spd
			end
		end
	end)

	-- ============================================================
	--  RenderStep 2: ESP + World Pickups/Plates + 2D Radar + Status
	-- ============================================================
	maid:BindRenderStep("NewsoyesFBIEsp", Enum.RenderPriority.Camera.Value + 11, function()
		local cam = workspace.CurrentCamera
		local localChar = LocalPlayer.Character
		local localRoot = localChar and localChar:FindFirstChild("HumanoidRootPart")
		local viewport = if cam then cam.ViewportSize else Vector2.zero
		local maxDist = tonumber(state.espMaxDistance) or 1200
		local targets = collectTargets()
		local seen: { [any]: boolean } = {}
		local activeHitboxes: { [BasePart]: boolean } = {}
		local visCount = 0

		-- Radar
		local showRadar = state.radarEnabled and cam ~= nil and localRoot ~= nil and not isInLobby()
		local rSize = tonumber(state.radarSize) or 85
		local rRange = tonumber(state.radarRange) or 250
		local rCenter = Vector2.new(rSize + 22, rSize + 74)
		radarBg.Visible = showRadar; radarBorder.Visible = showRadar; radarSelf.Visible = showRadar
		if showRadar then
			radarBg.Position = rCenter; radarBg.Radius = rSize
			radarBorder.Position = rCenter; radarBorder.Radius = rSize
			radarSelf.Position = rCenter
		end
		local rIdx = 0
		local camFwd = if cam then Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) else Vector3.new(0, 0, -1)
		camFwd = if camFwd.Magnitude > 1e-4 then camFwd.Unit else Vector3.new(0, 0, -1)
		local camRight = Vector3.new(-camFwd.Z, 0, camFwd.X)

		for _, info in ipairs(targets) do
			seen[info.key] = true
			local enemy = isEnemySide(info.side)
			local isPrio = isPriorityTarget(info)

			-- Optional Hitbox Expander (Client-side, OFF by default)
			if state.hitboxEnabled and (enemy or isPrio) and not info.isDrone then
				local wantName = if info.isZombie and state.hitboxPart == "UpperTorso" then "Torso" else state.hitboxPart
				local hpPart = info.model:FindFirstChild(wantName) or info.head or info.root
				if hpPart and hpPart:IsA("BasePart") then
					activeHitboxes[hpPart] = true
					if not hitboxBackups[hpPart] then
						hitboxBackups[hpPart] = {
							size = hpPart.Size,
							trans = hpPart.Transparency,
							collide = hpPart.CanCollide,
							massless = hpPart.Massless,
						}
					end
					local sz = math.clamp(tonumber(state.hitboxSize) or 4.5, 2, 10)
					pcall(function()
						hpPart.Size = Vector3.new(sz, sz, sz)
						hpPart.Transparency = math.clamp(tonumber(state.hitboxTransparency) or 0.7, 0, 1)
						hpPart.CanCollide = false
						hpPart.Massless = true
					end)
				end
			end
			if showRadar and localRoot and rIdx < MAX_RADAR then
				local rel = info.root.Position - (localRoot :: BasePart).Position
				local rx, ry = rel:Dot(camRight) / rRange, -rel:Dot(camFwd) / rRange
				local mag = math.sqrt(rx * rx + ry * ry)
				if mag > 0.94 then rx /= mag / 0.94; ry /= mag / 0.94 end
				rIdx += 1
				local dot = radarDots[rIdx]
				dot.Position = Vector2.new(rCenter.X + rx * rSize, rCenter.Y + ry * rSize)
				dot.Color = if enemy then (if info.isNpc then Color3.fromRGB(255, 145, 50) else Color3.fromRGB(255, 60, 80)) else Color3.fromRGB(70, 190, 255)
				dot.Visible = true
			end

			local allow = state.espEnabled and cam ~= nil and localRoot ~= nil
			if info.isDrone and not state.espDrones then allow = false end
			if info.isZombie and not state.espZombies then allow = false end
			if info.isBoss and not state.espBoss then allow = false end
			if enemy and not info.isZombie and not info.isBoss and not info.isDrone and not state.espEnemies then allow = false end
			if not enemy and not state.espAllies then allow = false end
			local dist = if localRoot then (info.root.Position - (localRoot :: BasePart).Position).Magnitude else math.huge
			if dist > maxDist then allow = false end

			local s = getEsp(info.key)
			if not s then continue end
			if not allow or not cam then hideEsp(s); continue end

			local color = if isPrio
				then Color3.fromRGB(255, 0, 255)
				elseif info.isBoss then Color3.fromRGB(255, 210, 40)
				elseif info.isZombie then (
					if info.zombieKind == "Grabber" then Color3.fromRGB(255, 50, 220)
					elseif info.zombieKind == "Bloater" then Color3.fromRGB(255, 110, 30)
					elseif info.zombieKind == "Spitter" then Color3.fromRGB(160, 255, 50)
					else Color3.fromRGB(70, 230, 110)
				)
				elseif enemy then (if info.isDrone then Color3.fromRGB(255, 220, 60) elseif info.isNpc then Color3.fromRGB(255, 150, 55) else Color3.fromRGB(255, 70, 90))
				else Color3.fromRGB(80, 195, 255)

			if state.espChams then
				if not s.chams or s.chams.Parent == nil then
					local hl = Instance.new("Highlight")
					hl.FillTransparency = 0.62; hl.OutlineTransparency = 0; hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					pcall(function() hl.Parent = chamsParent() end)
					s.chams = hl
				end
				local hl = s.chams :: Highlight
				hl.Adornee = info.model; hl.FillColor = color; hl.OutlineColor = color; hl.Enabled = true
			elseif s.chams then
				s.chams.Enabled = false
			end

			local pt, onScreen = cam:WorldToViewportPoint(info.root.Position)
			if not onScreen or pt.Z <= 0 then
				local ch = s.chams
				hideEsp(s)
				if ch and state.espChams then ch.Enabled = true end
				continue
			end

			local topPos = if info.head then info.head.Position + Vector3.new(0, 0.7, 0) else info.root.Position + Vector3.new(0, 2.5, 0)
			local top = cam:WorldToViewportPoint(topPos)
			local bottom = cam:WorldToViewportPoint(info.root.Position - Vector3.new(0, 3, 0))
			local h = math.max(12, math.abs(bottom.Y - top.Y))
			local w = h * 0.55
			local left = pt.X - w / 2
			visCount += 1

			s.box.Visible = state.espBox
			if state.espBox then s.box.Position = Vector2.new(left, top.Y); s.box.Size = Vector2.new(w, h); s.box.Color = color end
			s.name.Visible = state.espName
			if state.espName then s.name.Text = if isPrio then ("[TARGET] " .. info.name) else info.name; s.name.Position = Vector2.new(pt.X, top.Y - 16); s.name.Color = color end
			s.dist.Visible = state.espDistance
			if state.espDistance then s.dist.Text = string.format("%dm", math.floor(dist)); s.dist.Position = Vector2.new(pt.X, bottom.Y + 2); s.dist.Color = Color3.fromRGB(235, 235, 235) end

			s.hpBack.Visible = state.espHealth; s.hp.Visible = state.espHealth
			if state.espHealth then
				local frac = math.clamp(info.hp / info.maxHp, 0, 1)
				local x = left - 5
				s.hpBack.From = Vector2.new(x, top.Y + h); s.hpBack.To = Vector2.new(x, top.Y)
				s.hp.From = Vector2.new(x, top.Y + h); s.hp.To = Vector2.new(x, top.Y + h * (1 - frac))
				s.hp.Color = Color3.fromRGB(255, 60, 60):Lerp(Color3.fromRGB(60, 255, 90), frac)
			end
			s.tracer.Visible = state.espTracer
			if state.espTracer then s.tracer.From = Vector2.new(viewport.X / 2, viewport.Y); s.tracer.To = Vector2.new(pt.X, bottom.Y); s.tracer.Color = color end

			local boneList = if info.model:FindFirstChild("Torso") then R6_BONES else R15_BONES
			for i = 1, #s.bones do
				local ln = s.bones[i]
				local bone = boneList[i]
				if state.espSkeleton and bone then
					local a, b = info.model:FindFirstChild(bone[1]), info.model:FindFirstChild(bone[2])
					if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
						local pa, ona = cam:WorldToViewportPoint(a.Position)
						local pb, onb = cam:WorldToViewportPoint(b.Position)
						if ona and onb and pa.Z > 0 and pb.Z > 0 then
							ln.From = Vector2.new(pa.X, pa.Y); ln.To = Vector2.new(pb.X, pb.Y); ln.Color = color; ln.Visible = true
						else
							ln.Visible = false
						end
					else
						ln.Visible = false
					end
				else
					ln.Visible = false
				end
			end
		end

		for i = rIdx + 1, MAX_RADAR do radarDots[i].Visible = false end
		for k in pairs(espMap) do if not seen[k] then destroyEsp(k) end end
		for part in pairs(hitboxBackups) do if not activeHitboxes[part] then restoreHitboxPart(part) end end

		-- Pickups & ArmorPlates ESP
		local activeWorld: { [Instance]: boolean } = {}
		if state.espEnabled and cam and localRoot and not isInLobby() then
			if state.espPickups then
				for _, item in ipairs(CollectionService:GetTagged("ItemPickup")) do
					if item:IsA("Model") and item.Parent then
						local pPos = item:GetPivot().Position
						local d = (pPos - (localRoot :: BasePart).Position).Magnitude
						if d <= 220 then
							local sp, on = cam:WorldToViewportPoint(pPos + Vector3.new(0, 1.5, 0))
							if on and sp.Z > 0 then
								activeWorld[item] = true
								local lbl = worldLabels[item] or maid:AddDrawing("Text", { Size = 11, Center = true, Outline = true, Visible = false })
								worldLabels[item] = lbl
								if lbl then
									lbl.Text = string.format("[ITEM] %s %dm", tostring(item:GetAttribute("PickupLabel") or item.Name), math.floor(d))
									lbl.Position = Vector2.new(sp.X, sp.Y); lbl.Color = Color3.fromRGB(190, 130, 255); lbl.Visible = true
								end
							end
						end
					end
				end
			end
			if state.espPlates then
				for _, def in ipairs(CollectionService:GetTagged("RaidDefense")) do
					if def:IsA("Model") and def.Parent and def:GetAttribute("Defense") == "ArmorPlates" and (tonumber(def:GetAttribute("Plates")) or 0) > 0 then
						local pPos = def:GetPivot().Position
						local d = (pPos - (localRoot :: BasePart).Position).Magnitude
						if d <= 220 then
							local sp, on = cam:WorldToViewportPoint(pPos + Vector3.new(0, 2, 0))
							if on and sp.Z > 0 then
								activeWorld[def] = true
								local lbl = worldLabels[def] or maid:AddDrawing("Text", { Size = 11, Center = true, Outline = true, Visible = false })
								worldLabels[def] = lbl
								if lbl then
									lbl.Text = string.format("[PLATES x%d] %dm", tonumber(def:GetAttribute("Plates")) or 0, math.floor(d))
									lbl.Position = Vector2.new(sp.X, sp.Y); lbl.Color = Color3.fromRGB(80, 230, 180); lbl.Visible = true
								end
							end
						end
					end
				end
			end
		end
		for inst, lbl in pairs(worldLabels) do
			if not activeWorld[inst] then
				lbl.Visible = false
				if inst.Parent == nil then
					pcall(function() maid:RemoveDrawing(lbl) end)
					worldLabels[inst] = nil
				end
			end
		end

		-- Throttled HUD & Status updates
		local now = os.clock()
		if now - lastStatusAt > 0.35 then
			lastStatusAt = now
			local side = getMySide() or "LOBBY"
			local tool = localChar and localChar:FindFirstChildOfClass("Tool")
			local po = getPO()
			local cash = if po and po.States then readState(po.States.Cash) else "?"
			local ammoStr = "-"
			if po and type(po.GetGunAmmo) == "function" and isGunTool(tool) then
				local okA, a, r = pcall(function() return po:GetGunAmmo() end)
				safeIdentity()
				if okA then ammoStr = string.format("%s/%s", tostring(a), tostring(r)) end
			end
			local tgtText = if lockedTarget then lockedTarget.name else "None"
			pcall(function()
				safeIdentity()
				combatStatusP:SetDesc(string.format(
					"ฝั่ง: %s | ปืน: %s (%s) | เป้า: %s\nAim: %s | Fire: %s | NoRecoil: %s | NoSpread: %s",
					side, if tool then tool.Name else "-", ammoStr, tgtText,
					if state.aimEnabled then "ON" else "OFF", if state.autoFire then "ON" else "OFF",
					if state.noRecoil then "ON" else "OFF", if state.noSpread then "ON" else "OFF"
				))
				botStatusP:SetDesc(string.format("Auto-Bot: %s\nAuto Pickup: %s | Auto Plate: %s | Anti-AFK: %s",
					botStatusTh, if state.autoPickup then "ON" else "OFF", if state.autoPlate then "ON" else "OFF", if state.antiAfkIdle then "ON" else "OFF"))
				espStatusP:SetDesc(string.format("แสดงผล %d เป้า | ระยะสูงสุด %d studs | เรดาร์: %s", visCount, maxDist, if state.radarEnabled then "ON" else "OFF"))
				local specialStr = tostring(ReplicatedStorage:GetAttribute("RoundSpecial") or "")
				local jHp = ReplicatedStorage:GetAttribute("JuggernautHealth")
				local jMax = ReplicatedStorage:GetAttribute("JuggernautMax")
				local jPhase = ReplicatedStorage:GetAttribute("JuggernautPhase")
				local bossLine = if type(jHp) == "number" and type(jMax) == "number" and jMax > 0
					then string.format("\nBoss: %.0f / %.0f (Phase %s)", jHp, jMax, tostring(jPhase or 1))
					else ""
				matchStatusP:SetDesc(string.format(
					"แมพ: %s | เฟส: %s | รอบ #%s | ดาว: %s%s\nTier: %s | เหลือ: %s%s\nเงินสด: $%s | โค้ดไลค์: %s | เป้าหลัก: %s",
					tostring(ReplicatedStorage:GetAttribute("RaidMap") or "?"),
					tostring(ReplicatedStorage:GetAttribute("RaidPhase") or "?"),
					tostring(ReplicatedStorage:GetAttribute("RaidRound") or "?"),
					tostring(ReplicatedStorage:GetAttribute("RaidStars") or "?"),
					if specialStr ~= "" then (" [" .. specialStr .. "]") else "",
					tostring(ReplicatedStorage:GetAttribute("RaidTier") or "-"),
					tostring(ReplicatedStorage:GetAttribute("RaidRemaining") or "-"),
					bossLine,
					tostring(cash),
					tostring(ReplicatedStorage:GetAttribute("LikeCode") or "-"),
					tostring(state.priorityPlayerName or "(None)")
				))
				overlay.SetSubtitle(string.format("FBI Raid  •  %s | %s", side, if state.autoBot then botStatusText else ("Target: " .. tgtText)))
			end)
		end
	end)

	-- Debug handle for verification
	local genv = getgenv()
	genv.__FBIRaidDebug = {
		state = state,
		applyGunMods = applyGunMods,
		panic = panic,
		getStatus = function()
			return {
				inLobby = isInLobby(),
				side = getMySide(),
				lock = lockedTarget and lockedTarget.name or nil,
				botStatus = botStatusText,
				targets = #collectTargets(),
			}
		end,
	}
	maid:Add(function()
		genv.__FBIRaidDebug = nil
	end)

	local _engine = ctx.UniversalFeatures.AttachEngine(maid, state)
	ctx.UniversalFeatures.BuildSharedFooterTabs(
		ctx, Window, entry.id, activeProfile,
		function(name) activeProfile = name end,
		function() return state end,
		function(profile) ctx.LaunchGame(entry.id, profile) end,
		{ overlay = overlay, defaults = defaults }
	)

	pcall(function() Window:SelectTab(1) end)
	Config.ArmTeleportQueue(entry.id)
	WindUI:Notify({
		Title = "Newsoyes Hub  •  FBI Raid Defense",
		Content = "พร้อมใช้งาน! PANIC: " .. tostring(state.panicKey) .. " | Bot: " .. tostring(state.botToggleKey),
		Icon = "shield",
		Duration = 4,
	})
end

return FBIRaid
