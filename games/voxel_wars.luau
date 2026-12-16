-- Newsoyes Hub | Voxel Wars  (Flagship Combat + Auto-Bot + Auto-Lobby Suite)
--
-- ข้อเท็จจริงที่ยืนยันจากเกมจริงผ่าน Real MCP (place 78884249003161, universe 10773416193):
--   * ทีม: Players.Team ("Blues" / "Reds"); คนอยู่ Lobby มี Team == nil หรือ Neutral == true
--   * วงเลือกทีมใน SkyLobby: Workspace.SkyLobby.RingBlues (383, 140.2, -9) และ RingReds (383, 140.2, 9)
--     Remote เลือกทีมจริง: ReplicatedStorage.Game.Remotes.PickTeam:FireServer("Reds" | "Blues")
--     (MatchEvent ส่ง "teamRefused" เมื่อทีมเต็ม)
--   * บอทจริง: Workspace.BotRigs (R15) ใช้ Attribute Alive / Protected / Team / BotId (ศพบอทยังมี HP=100 ต้องเช็ค Alive ~= false)
--   * ตัวละครผู้เล่น: R15, MaxHealth = 200, Attribute Protected == true คือ Spawn Shield
--   * โหมด FFA: ReplicatedStorage.Game:GetAttribute("GunGame") == true
--   * ปืน: มี Attribute MagSize / Ammo; แรงดีดถูก apply ที่ RenderStep priority = Camera + 3
--   * สูตรกระสุนตก (จาก ReplicatedStorage.Voxel.Ballistics):
--       AR: math.max(0, 49 / (2 * 1800^2) * (d^2 - d * 100))
--       Sniper: GRAVITY = 24.525, SPEED = 1700 | DMR_SPEED = 2600
--   * HitConfirm: ReplicatedStorage.Game.Remotes.HitConfirm.OnClientEvent(pos, dmg, isHead, kind)
--   * CheatMarks: ฝั่งเซิร์ฟเวอร์มี CheatFlag ("move" / "aim") จึงไม่วาร์ป/ไม่ยิงรีโมทล่อเป้า (honeypot) และใช้ Pathfinding/Walk ปกติ

local Lighting = game:GetService("Lighting")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local VoxelWars = {}

-- ============================================================
--  Pure constants & helpers
-- ============================================================
local R15_BONES: { { string } } = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}

local AIM_PARTS = { "Head", "UpperTorso", "HumanoidRootPart", "Auto (nearest)" }
local AUTO_PART_CANDIDATES = { "Head", "UpperTorso", "LowerTorso" }
local ACTIVATION_MODES = { "Hold Right Mouse", "Hold Key", "Always On", "While Firing" }
local TARGET_SOURCES = { "Players + Bots", "Players Only", "Bots Only" }
local TARGET_PRIORITIES = { "Nearest Crosshair", "Nearest Distance", "Lowest HP" }
local INPUT_MODES = { "Background Safe (ไม่แย่งโฟกัส)", "OS Input (Mouse1/2)" }
local VEHICLE_MODES = { "Auto RocketLauncher (ยิงจรวดใส่รถถัง)", "Skip Vehicle (ข้ามคนขับรถ)", "Target All (ยิงทั้งหมด)" }
local LOBBY_TEAM_CHOICES = { "Auto (ทีมคนน้อยกว่า)", "Blues", "Reds" }
local LOBBY_METHODS = { "Walk to Ring + Fallback", "Walk to Ring Only", "Instant Remote (PickTeam)" }
local BOT_MODES = { "Hunt Enemies", "Objective + Hunt", "Patrol / Rush Center" }
local HITBOX_PARTS = { "Head", "HumanoidRootPart" }
local CLEAN_GUI_NAMES = { "AimVignette", "BlastGrit", "NearMissCue", "SmokeVeil" }
local FX_FOLDER_NAMES = {
	"VoxelImpactFX", "VoxelChips", "SniperRounds", "VoxelFireFX",
	"VoxelSmoke", "VoxelFlames", "VoxelMolotovs", "VoxelLoose",
	"VoxelFalling", "LobbyGuide", "SpawnShields", "VoxelSoundVoices",
}
local NON_GUN_TOOLS: { [string]: boolean } = {
	Shovel = true, Knife = true, Hammer = true, BuildHammer = true,
	Grenade = true, PipeBomb = true, Molotov = true, Smoke = true,
	Claymore = true, C4 = true, Landmine = true, RepairTorch = true,
}
local PREFERRED_GUN_ORDER = {
	"AssaultRifle", "CQ10", "K433", "GX36", "SK556", "FS16", "RN545", "KA4",
	"SMG", "KP50", "PD46", "LMG", "MG60", "BX110", "DMR", "DR27", "Sniper",
	"SV20", "VX50", "Shotgun", "Pistol", "HandCannon",
}
local SNIPER_NAMES: { [string]: boolean } = { Sniper = true, SV20 = true, VX50 = true, TX14 = true }
local DMR_NAMES: { [string]: boolean } = { DMR = true, DR27 = true, BT762 = true }

local VK_SHIFT = 0xA0
local VK_R = 0x52

local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function flatDist(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function smoothingAlpha(smoothing: number, dt: number): number
	return math.clamp((dt * 60) / math.max(smoothing, 1), 0, 1)
end

local function keyCodeFromName(name: any, fallback: Enum.KeyCode): Enum.KeyCode
	local kc = if type(name) == "string" then (Enum.KeyCode :: any)[name] else nil
	if typeof(kc) == "EnumItem" then
		return kc
	end
	return fallback
end

local function rifleBulletDrop(dist: number): number
	-- Exact formula from ReplicatedStorage.Voxel.Ballistics.rifleDrop
	return math.max(0, (49 / (2 * 1800 * 1800)) * (dist * dist - dist * 100))
end

local function computeBulletDrop(dist: number, toolName: string): number
	if SNIPER_NAMES[toolName] then
		local t = dist / 1700
		return math.max(0, 0.5 * 24.525 * t * t)
	elseif DMR_NAMES[toolName] then
		local t = dist / 2600
		return math.max(0, 0.5 * 24.525 * t * t)
	end
	return rifleBulletDrop(dist)
end

local function isGunTool(tool: Instance?): boolean
	if not tool or not tool:IsA("Tool") then
		return false
	end
	if NON_GUN_TOOLS[tool.Name] then
		return false
	end
	return tool:GetAttribute("MagSize") ~= nil or tool:GetAttribute("Ammo") ~= nil
end

local function pickBestGun(backpack: Instance): Tool?
	local found: { [string]: Tool } = {}
	local fallback: Tool? = nil
	for _, item in ipairs(backpack:GetChildren()) do
		if isGunTool(item) then
			local tool = item :: Tool
			found[tool.Name] = tool
			if not fallback and tool.Name ~= "RocketLauncher" and tool.Name ~= "AALauncher" and tool.Name ~= "Javelin" then
				fallback = tool
			end
		end
	end
	for _, name in ipairs(PREFERRED_GUN_ORDER) do
		if found[name] then
			return found[name]
		end
	end
	return fallback
end

local function safeIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, 8)
	end
end

-- ============================================================
--  Target record type
-- ============================================================
type TargetInfo = {
	key: any,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	head: BasePart?,
	name: string,
	team: string?,
	isBot: boolean,
	shielded: boolean,
	inVehicle: boolean,
	hp: number,
	maxHp: number,
	weaponName: string,
}

function VoxelWars.Init(ctx: any)
	safeIdentity()
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local entry = ctx.GameEntry

	local g = Config.LoadGlobal()
	local maid = ctx.Maid.new(ctx.LiveState)
	ctx.SetActiveMaid(maid)

	local activeProfile = ctx.RequestedProfile or Config.GetActiveProfileName(entry.id)
	local defaults: { [string]: any } = {
		-- Aim Lock
		aimEnabled = false,
		aimMode = "Hold Right Mouse",
		aimKey = "E",
		aimPart = "Head",
		targetSource = "Players + Bots",
		targetPriority = "Nearest Crosshair",
		aimFov = 190,
		aimSmoothing = 5,
		aimMaxDistance = 1200,
		aimSticky = true,
		aimWallCheck = false,
		aimBulletDrop = true,
		aimLead = 0.05,
		noRecoil = true,
		showFov = true,
		showLockLine = true,

		-- Input & Vehicle handling
		inputMode = "Background Safe (ไม่แย่งโฟกัส)",
		vehicleMode = "Auto RocketLauncher (ยิงจรวดใส่รถถัง)",

		-- Weapon Mods (OP Client-side Attribute Mods)
		fastReload = false,
		fastReloadScale = 0.1,
		noSpread = false,
		instantAds = false,
		noWeaponKick = false,
		-- Pro Movement & Bot Combat
		alwaysSprint = true,
		customSprintSpeed = false,
		sprintSpeedValue = 30,
		botProBhop = true,
		botProSlide = true,
		botStickyCombat = true,
		botAutoGrenade = false,

		-- Auto-Fire / ADS / Reload
		autoFire = false,
		autoAds = false,
		autoFireRadius = 18,
		autoFireDelay = 0.03,
		autoFireMaxDist = 600,
		autoFireWallCheck = true,
		autoReload = true,
		reloadThreshold = 0,

		-- Hitbox Expander (Client-side, OFF by default)
		hitboxEnabled = false,
		hitboxPart = "Head",
		hitboxSize = 4.5,
		hitboxTransparency = 0.7,

		-- Filters
		teamCheck = true,
		ffa = false,
		ignoreShielded = true,

		-- Auto Lobby Team
		autoLobbyTeam = false,
		lobbyTeamChoice = "Auto (ทีมคนน้อยกว่า)",
		lobbyMethod = "Walk to Ring + Fallback",
		lobbyFallbackSec = 8,

		-- Auto Walk & Combat Bot
		autoBot = false,
		botMode = "Objective + Hunt",
		botEngageRange = 260,
		botCombatRange = 65,
		botStrafe = true,
		botAutoSprint = true,
		botAutoEquip = true,
		botAutoRespawn = false,
		botDebugPath = true,
		botWallCheck = true,
		botPreferGround = true,
		botGodMods = true,
		botFireAnglePx = 42,
		botAimSmooth = 1,

		-- ESP / Radar
		espEnabled = true,
		espPlayers = true,
		espBots = true,
		espBox = true,
		espName = true,
		espDistance = true,
		espHealth = true,
		espWeapon = true,
		espSkeleton = false,
		espTracer = false,
		espChams = false,
		espTeamCheck = false,
		espShowShield = true,
		espMaxDistance = 1500,
		radarEnabled = false,
		radarRange = 300,
		radarSize = 90,
		worldEsp = false,

		-- QOL / World Visuals
		autoSprintOnly = false,
		hideSmoke = false,
		cleanHud = false,

		-- Hotkeys
		aimToggleKey = "Z",
		fireToggleKey = "X",
		botToggleKey = "B",
		lobbyToggleKey = "L",
		panicKey = "End",
	}

	local state = Config.LoadProfile(entry.id, activeProfile, defaults)
	for key, value in pairs(defaults) do
		if state[key] == nil then
			state[key] = value
		end
	end
	local autoSave = Config.CreateAutoSaver(entry.id, function()
		return activeProfile
	end, function()
		return state
	end)

	local toggleKeyCode = keyCodeFromName(g.toggleKey, Enum.KeyCode.RightControl)
	local Window = WindUI:CreateWindow({
		Title = "Newsoyes Hub  •  Voxel Wars",
		Author = "Team Newsoyes",
		Icon = "crosshair",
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
	Window:Tag({ Title = "VOXEL WARS", Icon = "crosshair", Color = Color3.fromHex("#00E5FF") })
	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})
	overlay.SetSubtitle("Voxel Wars  •  Pro Combat & Auto-Bot")

	local function set(key: string, value: any)
		state[key] = value
		autoSave()
	end

	-- ============================================================
	--  Game references (cached safely)
	-- ============================================================
	local gameFolder = ReplicatedStorage:FindFirstChild("Game")
	local gameRemotes = gameFolder and gameFolder:FindFirstChild("Remotes")
	local pickTeamRemote = gameRemotes and gameRemotes:FindFirstChild("PickTeam")
	local redeployRemote = gameRemotes and gameRemotes:FindFirstChild("Redeploy")
	local matchEventRemote = gameRemotes and gameRemotes:FindFirstChild("MatchEvent")
	local hitConfirmRemote = gameRemotes and gameRemotes:FindFirstChild("HitConfirm")
	local domConfig = gameFolder and gameFolder:FindFirstChild("Domination")
	local ctfConfig = gameFolder and gameFolder:FindFirstChild("CaptureFlagState")
	local voxelFolder = ReplicatedStorage:FindFirstChild("Voxel")
	local botsFolder = ReplicatedStorage:FindFirstChild("Bots")
	local botsRoster = botsFolder and botsFolder:FindFirstChild("Roster")

	local cachedTouchControls: any = nil
	local cachedMovement: any = nil
	local cachedViewmodel: any = nil
	local function getTouchControls(): any
		if cachedTouchControls ~= nil then
			return cachedTouchControls
		end
		local mod = voxelFolder and voxelFolder:FindFirstChild("TouchControls")
		if mod and mod:IsA("ModuleScript") then
			local ok, res = pcall(require, mod)
			safeIdentity()
			if ok and type(res) == "table" then
				cachedTouchControls = res
				return res
			end
		end
		return nil
	end

	local function getMovementMod(): any
		if cachedMovement ~= nil then
			return cachedMovement
		end
		local mod = voxelFolder and voxelFolder:FindFirstChild("Movement")
		if mod and mod:IsA("ModuleScript") then
			local ok, res = pcall(require, mod)
			safeIdentity()
			if ok and type(res) == "table" then
				cachedMovement = res
				return res
			end
		end
		return nil
	end

	local function getViewmodelMod(): any
		if cachedViewmodel ~= nil then
			return cachedViewmodel
		end
		local mod = voxelFolder and voxelFolder:FindFirstChild("Viewmodel")
		if mod and mod:IsA("ModuleScript") then
			local ok, res = pcall(require, mod)
			safeIdentity()
			if ok and type(res) == "table" then
				cachedViewmodel = res
				return res
			end
		end
		return nil
	end

	-- ============================================================
	--  Runtime state
	-- ============================================================
	local camera: Camera? = workspace.CurrentCamera
	local lockedTarget: TargetInfo? = nil
	local lockedPart: BasePart? = nil
	local botTarget: TargetInfo? = nil
	local botTargetPart: BasePart? = nil
	local botWantsFire = false
	local botWantsAds = false
	local botWantsSprint = false
	local botStatusText = "ปิดอยู่"
	local botOverlayText = "Idle"
	local lobbyStatusText = "ปิดอยู่"
	local lobbyOverlayText = "Idle"
	local lobbyLastTeamRefused: string? = nil
	local lobbyRefusedAt = 0
	local lobbyBusyUntil = 0
	local lobbyTargetTeam: string? = nil
	local currentWaypoints: { Vector3 } = {}
	local hitCount = 0
	local hitDamageTotal = 0
	local lastHitText = "-"

	local holdingRMB = false
	local holdingKey = false
	local holdingLMB = false
	local firePressed = false
	local adsPressed = false
	local shiftPressed = false
	local activeLuaFireTool: Tool? = nil
	local activeLuaAdsTool: Tool? = nil
	local originalSprintSpeed: number? = nil
	local firing = false
	local firingSince = 0
	local lastReloadAt = 0
	local lastStatusAt = 0
	local lastCamLook: Vector3? = nil
	local lastNoRecoilActive = false
	local toggleRefs: { [string]: any } = {}
	local statusParagraph: any = nil
	local botStatusParagraph: any = nil
	local espStatusParagraph: any = nil
	local matchStatusParagraph: any = nil

	-- Executor input helpers
	local hasMouse1 = type(mouse1press) == "function" and type(mouse1release) == "function"
	local hasMouse2 = type(mouse2press) == "function" and type(mouse2release) == "function"
	local hasKeyPress = type(keypress) == "function" and type(keyrelease) == "function"

	local function setTrigger(down: boolean)
		local char = LocalPlayer.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		if state.inputMode == "Background Safe (ไม่แย่งโฟกัส)" then
			-- Release any lingering OS press first
			if firePressed and hasMouse1 then
				firePressed = false
				pcall(mouse1release)
			end
			if down and tool then
				local vm = getViewmodelMod()
				local vmFiring = vm and vm.current and vm.current.firing == true
				if activeLuaFireTool ~= tool or not vmFiring then
					if activeLuaFireTool and activeLuaFireTool ~= tool then
						local tc = getTouchControls()
						local prevAct = tc and type(tc.actionsOf) == "function" and tc.actionsOf(activeLuaFireTool)
						safeIdentity()
						if prevAct and type(prevAct.stopFire) == "function" then
							pcall(prevAct.stopFire)
						end
						pcall(function() activeLuaFireTool:Deactivate() end)
					end
					local tc = getTouchControls()
					local act = tc and type(tc.actionsOf) == "function" and tc.actionsOf(tool)
					safeIdentity()
					if act and type(act.startFire) == "function" then
						pcall(act.startFire)
						safeIdentity()
					else
						pcall(function() tool:Activate() end)
					end
					activeLuaFireTool = tool
				end
			elseif not down and activeLuaFireTool then
				local prev = activeLuaFireTool
				activeLuaFireTool = nil
				local tc = getTouchControls()
				local act = tc and type(tc.actionsOf) == "function" and tc.actionsOf(prev)
				safeIdentity()
				if act and type(act.stopFire) == "function" then
					pcall(act.stopFire)
					safeIdentity()
				end
				pcall(function() prev:Deactivate() end)
			end
			return
		end

		-- Fallback OS Input mode
		if activeLuaFireTool then
			local prev = activeLuaFireTool
			activeLuaFireTool = nil
			pcall(function() prev:Deactivate() end)
		end
		if down == firePressed or not hasMouse1 then
			return
		end
		firePressed = down
		pcall(if down then mouse1press else mouse1release)
	end

	local function setAds(down: boolean)
		local char = LocalPlayer.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		if state.inputMode == "Background Safe (ไม่แย่งโฟกัส)" then
			if adsPressed and hasMouse2 then
				adsPressed = false
				pcall(mouse2release)
			end
			if down and tool then
				if activeLuaAdsTool ~= tool then
					if activeLuaAdsTool then
						local tc = getTouchControls()
						local prevAct = tc and type(tc.actionsOf) == "function" and tc.actionsOf(activeLuaAdsTool)
						if prevAct and type(prevAct.setAim) == "function" then
							pcall(prevAct.setAim, false)
						end
					end
					local tc = getTouchControls()
					local act = tc and type(tc.actionsOf) == "function" and tc.actionsOf(tool)
					safeIdentity()
					if act and type(act.setAim) == "function" then
						pcall(act.setAim, true)
						safeIdentity()
					end
					activeLuaAdsTool = tool
				end
			elseif not down and activeLuaAdsTool then
				local prev = activeLuaAdsTool
				activeLuaAdsTool = nil
				local tc = getTouchControls()
				local act = tc and type(tc.actionsOf) == "function" and tc.actionsOf(prev)
				safeIdentity()
				if act and type(act.setAim) == "function" then
					pcall(act.setAim, false)
					safeIdentity()
				end
			end
			return
		end

		if activeLuaAdsTool then
			activeLuaAdsTool = nil
		end
		if down == adsPressed or not hasMouse2 then
			return
		end
		adsPressed = down
		pcall(if down then mouse2press else mouse2release)
	end

	local function setSprintKey(down: boolean)
		if state.inputMode == "Background Safe (ไม่แย่งโฟกัส)" then
			if shiftPressed and hasKeyPress then
				shiftPressed = false
				pcall(keyrelease, VK_SHIFT)
			end
			local mov = getMovementMod()
			if mov then
				if mov.autoSprint ~= down then
					mov.autoSprint = down
				end
			end
			return
		end

		if down == shiftPressed or not hasKeyPress then
			return
		end
		shiftPressed = down
		pcall(if down then keypress else keyrelease, VK_SHIFT)
	end

	local function tapReloadKey()
		local now = os.clock()
		if now - lastReloadAt < 1.5 then
			return
		end
		lastReloadAt = now
		if state.inputMode == "Background Safe (ไม่แย่งโฟกัส)" then
			local char = LocalPlayer.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			if tool then
				local tc = getTouchControls()
				local act = tc and type(tc.actionsOf) == "function" and tc.actionsOf(tool)
				safeIdentity()
				if act and type(act.reload) == "function" then
					pcall(act.reload)
					safeIdentity()
					return
				end
			end
		end
		if not hasKeyPress then
			return
		end
		task.spawn(function()
			pcall(keypress, VK_R)
			task.wait(0.06)
			pcall(keyrelease, VK_R)
		end)
	end

	local function stopCharacterMove()
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hrp:IsA("BasePart") then
			pcall(function()
				hum:MoveTo(hrp.Position)
			end)
		end
		table.clear(currentWaypoints)
	end

	local function windowFocused(): boolean
		local ok, focused = pcall(function()
			return UserInputService:GetFocusedTextBox() == nil
		end)
		return ok and focused
	end

	-- Hitbox Expander restore registry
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

	-- Weapon Attribute Mods backup/restore
	local weaponAttrBackups: { [Tool]: { [string]: any } } = {}
	local WEAPON_MOD_ATTRS = { "ReloadScale", "GsMoveSpread", "GsHip", "GsBloom", "GsAimTime", "GsClimb", "GsYaw" }
	local function restoreToolAttrs(tool: Tool)
		local orig = weaponAttrBackups[tool]
		if not orig then
			return
		end
		weaponAttrBackups[tool] = nil
		if tool.Parent ~= nil then
			for attr, val in pairs(orig) do
				pcall(function()
					tool:SetAttribute(attr, if val == "__NIL__" then nil else val)
				end)
			end
		end
	end

	local function restoreAllToolAttrs()
		for tool in pairs(weaponAttrBackups) do
			restoreToolAttrs(tool)
		end
	end

	local function applyWeaponModsToTool(tool: Tool?)
		if not tool or not tool:IsA("Tool") or NON_GUN_TOOLS[tool.Name] then
			return
		end
		local godOn = state.autoBot and state.botGodMods and not isInLobby()
		local useFastReload = state.fastReload or godOn
		local useNoSpread = state.noSpread or godOn
		local useInstantAds = state.instantAds or godOn
		local useNoKick = state.noWeaponKick or godOn
		local anyOn = useFastReload or useNoSpread or useInstantAds or useNoKick
		if not anyOn then
			if weaponAttrBackups[tool] then
				restoreToolAttrs(tool)
			end
			return
		end
		if not weaponAttrBackups[tool] then
			local snap: { [string]: any } = {}
			for _, attr in ipairs(WEAPON_MOD_ATTRS) do
				local v = tool:GetAttribute(attr)
				snap[attr] = if v == nil then "__NIL__" else v
			end
			weaponAttrBackups[tool] = snap
		end
		local orig = weaponAttrBackups[tool]
		local function setOrOrig(attr: string, enabled: boolean, val: any)
			local targetVal = if enabled then val else (if orig[attr] == "__NIL__" then nil else orig[attr])
			if tool:GetAttribute(attr) ~= targetVal then
				pcall(function()
					tool:SetAttribute(attr, targetVal)
				end)
			end
		end
		setOrOrig("ReloadScale", useFastReload, math.clamp(tonumber(state.fastReloadScale) or 0.08, 0.05, 1))
		setOrOrig("GsMoveSpread", useNoSpread, 0)
		setOrOrig("GsHip", useNoSpread, 0)
		setOrOrig("GsBloom", useNoSpread, 0)
		setOrOrig("GsAimTime", useInstantAds, 0.01)
		setOrOrig("GsClimb", useNoKick, 0)
		setOrOrig("GsYaw", useNoKick, 0)
	end

	-- Drawings: FOV, Lock marker, Lock snapline, AI Path segments, Radar
	local fovCircle = maid:AddDrawing("Circle", {
		Thickness = 1.3,
		Filled = false,
		Transparency = 1,
		Visible = false,
		Color = Color3.fromRGB(0, 229, 255),
		Radius = 100,
	})
	local lockMarker = maid:AddDrawing("Circle", {
		Thickness = 2,
		Filled = false,
		Transparency = 1,
		Visible = false,
		Color = Color3.fromRGB(255, 65, 95),
		Radius = 6,
	})
	local lockLine = maid:AddDrawing("Line", {
		Thickness = 1.2,
		Transparency = 0.85,
		Visible = false,
		Color = Color3.fromRGB(255, 65, 95),
	})

	local MAX_PATH_LINES = 24
	local pathLines: { any } = {}
	for i = 1, MAX_PATH_LINES do
		pathLines[i] = maid:AddDrawing("Line", {
			Thickness = 2,
			Transparency = 0.85,
			Visible = false,
			Color = Color3.fromRGB(0, 229, 255),
		})
	end

	local radarBg = maid:AddDrawing("Circle", {
		Thickness = 1.5,
		Filled = true,
		Transparency = 0.55,
		Visible = false,
		Color = Color3.fromRGB(14, 18, 28),
		Radius = 90,
	})
	local radarBorder = maid:AddDrawing("Circle", {
		Thickness = 1.5,
		Filled = false,
		Transparency = 0.9,
		Visible = false,
		Color = Color3.fromRGB(0, 229, 255),
		Radius = 90,
	})
	local radarCrossH = maid:AddDrawing("Line", { Thickness = 1, Transparency = 0.35, Visible = false, Color = Color3.fromRGB(140, 170, 200) })
	local radarCrossV = maid:AddDrawing("Line", { Thickness = 1, Transparency = 0.35, Visible = false, Color = Color3.fromRGB(140, 170, 200) })
	local radarSelf = maid:AddDrawing("Circle", { Thickness = 1, Filled = true, Transparency = 1, Visible = false, Color = Color3.fromRGB(255, 255, 255), Radius = 3.5 })
	local MAX_RADAR_DOTS = 40
	local radarDots: { any } = {}
	for i = 1, MAX_RADAR_DOTS do
		radarDots[i] = maid:AddDrawing("Circle", { Thickness = 1, Filled = true, Transparency = 1, Visible = false, Radius = 3 })
	end

	-- Cleanup guarantee
	local function restoreWorldVisuals()
		local smoke = workspace:FindFirstChild("VoxelSmoke")
		if smoke then
			for _, d in ipairs(smoke:GetDescendants()) do
				if d:IsA("BasePart") then
					pcall(function()
						d.LocalTransparencyModifier = 0
					end)
				elseif d:IsA("ParticleEmitter") then
					pcall(function()
						d.Enabled = true
					end)
				end
			end
		end
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		if pg then
			for _, name in ipairs(CLEAN_GUI_NAMES) do
				local gui = pg:FindFirstChild(name)
				if gui and gui:IsA("ScreenGui") then
					pcall(function()
						gui.Enabled = true
					end)
				end
			end
		end
	end

	maid:Add(function()
		setTrigger(false)
		setAds(false)
		setSprintKey(false)
		if cachedMovement and originalSprintSpeed ~= nil then
			pcall(function()
				cachedMovement.autoSprint = false
				cachedMovement.SPRINT_SPEED = originalSprintSpeed
			end)
		end
		restoreAllHitboxes()
		restoreAllToolAttrs()
		restoreWorldVisuals()
		stopCharacterMove()
	end)

	-- ============================================================
	--  Team / Match / Lobby helpers
	-- ============================================================
	local function getMyTeam(): string?
		local t = LocalPlayer.Team
		if t and not LocalPlayer.Neutral then
			return t.Name
		end
		return nil
	end

	local function isInLobby(): boolean
		return getMyTeam() == nil
	end

	local function isGunGameFfa(): boolean
		return state.ffa == true or (gameFolder ~= nil and gameFolder:GetAttribute("GunGame") == true)
	end

	local function isEnemyTeam(team: string?): boolean
		if isGunGameFfa() then
			return true
		end
		local myTeam = getMyTeam()
		if not myTeam or not team then
			return false
		end
		return team ~= myTeam
	end

	local function isTargetEnemy(info: TargetInfo): boolean
		if isGunGameFfa() then
			return true
		end
		if not state.teamCheck then
			return true
		end
		return isEnemyTeam(info.team)
	end

	local function getLobbyTeamCounts(): (number, number)
		local reds, blues = 0, 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Team and not p.Neutral then
				if p.Team.Name == "Reds" then
					reds += 1
				elseif p.Team.Name == "Blues" then
					blues += 1
				end
			end
		end
		return reds, blues
	end

	local function choosePreferredLobbyTeam(allowFlipIfRefused: boolean): string
		local choice = state.lobbyTeamChoice
		if choice == "Blues" then
			if allowFlipIfRefused and lobbyLastTeamRefused == "Blues" and os.clock() - lobbyRefusedAt < 5 then
				return "Reds"
			end
			return "Blues"
		elseif choice == "Reds" then
			if allowFlipIfRefused and lobbyLastTeamRefused == "Reds" and os.clock() - lobbyRefusedAt < 5 then
				return "Blues"
			end
			return "Reds"
		end
		local reds, blues = getLobbyTeamCounts()
		if allowFlipIfRefused and lobbyLastTeamRefused == "Blues" and os.clock() - lobbyRefusedAt < 5 then
			return "Reds"
		elseif allowFlipIfRefused and lobbyLastTeamRefused == "Reds" and os.clock() - lobbyRefusedAt < 5 then
			return "Blues"
		end
		return if blues <= reds then "Blues" else "Reds"
	end

	local function getLobbyRingPart(teamName: string): BasePart?
		local skyLobby = workspace:FindFirstChild("SkyLobby")
		if not skyLobby then
			return nil
		end
		local direct = skyLobby:FindFirstChild("Ring" .. teamName)
		if direct and direct:IsA("BasePart") then
			return direct
		end
		local tint = skyLobby:FindFirstChild("Tint" .. teamName)
		if tint and tint:IsA("BasePart") then
			return tint
		end
		return nil
	end

	local function firePickTeam(teamName: string)
		if pickTeamRemote and pickTeamRemote:IsA("RemoteEvent") then
			pcall(function()
				pickTeamRemote:FireServer(teamName)
			end)
		end
	end

	-- ============================================================
	--  Unified entity collector (Players + BotRigs)
	-- ============================================================
	local function getEquippedWeaponName(model: Model): string
		local tool = model:FindFirstChildOfClass("Tool")
		if tool then
			return tostring(tool:GetAttribute("DisplayName") or tool.Name)
		end
		return "-"
	end

	local function getVehiclePositions(): { Vector3 }
		local positions: { Vector3 } = {}
		local vh = workspace:FindFirstChild("VehicleHulls")
		if vh then
			for _, v in ipairs(vh:GetChildren()) do
				if v:GetAttribute("Culled") ~= true then
					local p = if v:IsA("BasePart") then v else v:FindFirstChildWhichIsA("BasePart")
					if p and isFiniteVector(p.Position) and p.Position.Y < 4500 then
						table.insert(positions, p.Position)
					end
				end
			end
		end
		return positions
	end

	local function isNearVehicle(pos: Vector3, vehList: { Vector3 }): boolean
		for _, vp in ipairs(vehList) do
			if (pos - vp).Magnitude <= 14 then
				return true
			end
		end
		return false
	end

	local function collectTargets(includePlayers: boolean, includeBots: boolean): { TargetInfo }
		local list: { TargetInfo } = {}
		local vehPositions = getVehiclePositions()

		if includePlayers then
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
				local head = char:FindFirstChild("Head")
				local team = if player.Team and not player.Neutral then player.Team.Name else nil
				local shielded = char:GetAttribute("Protected") == true or char:FindFirstChildOfClass("ForceField") ~= nil
				local inVeh = hum.Sit == true or hum.SeatPart ~= nil or isNearVehicle(root.Position, vehPositions)
				table.insert(list, {
					key = player,
					model = char,
					humanoid = hum,
					root = root,
					head = if head and head:IsA("BasePart") then head else nil,
					name = player.DisplayName,
					team = team,
					isBot = false,
					shielded = shielded,
					inVehicle = inVeh,
					hp = hum.Health,
					maxHp = math.max(hum.MaxHealth, 1),
					weaponName = getEquippedWeaponName(char),
				})
			end
		end

		if includeBots then
			local botRigs = workspace:FindFirstChild("BotRigs")
			if botRigs then
				for _, rig in ipairs(botRigs:GetChildren()) do
					if not rig:IsA("Model") then
						continue
					end
					-- Game ground truth: dead bots still have Humanoid.Health = 100! Must check Alive & Roster.Downed.
					if rig:GetAttribute("Alive") == false then
						continue
					end
					local botId = rig:GetAttribute("BotId")
					local rosterEntry = if botsRoster and botId ~= nil then botsRoster:FindFirstChild("B" .. tostring(botId)) else nil
					if rosterEntry and (rosterEntry:GetAttribute("Alive") == false or rosterEntry:GetAttribute("Downed") == true) then
						continue
					end
					local hum = rig:FindFirstChildOfClass("Humanoid")
					local root = rig:FindFirstChild("HumanoidRootPart")
					if not hum or not root or not root:IsA("BasePart") then
						continue
					end
					if not isFiniteVector(root.Position) then
						continue
					end
					local head = rig:FindFirstChild("Head")
					local rawTeam = rig:GetAttribute("Team")
					local team = if type(rawTeam) == "string" then rawTeam else nil
					local shielded = rig:GetAttribute("Protected") == true or rig:FindFirstChildOfClass("ForceField") ~= nil
					local inVeh = hum.Sit == true or hum.SeatPart ~= nil
					table.insert(list, {
						key = rig,
						model = rig,
						humanoid = hum,
						root = root,
						head = if head and head:IsA("BasePart") then head else nil,
						name = rig.Name,
						team = team,
						isBot = true,
						shielded = shielded,
						inVehicle = inVeh,
						hp = hum.Health,
						maxHp = math.max(hum.MaxHealth, 1),
						weaponName = "BOT",
					})
				end
			end
		end

		return list
	end

	-- ============================================================
	--  Visibility, Aim Point, Target Scoring
	-- ============================================================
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
		for _, fname in ipairs(FX_FOLDER_NAMES) do
			local f = workspace:FindFirstChild(fname)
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

	local function pickPartForTarget(info: TargetInfo, cursor: Vector2, cam: Camera, overridePartName: string?): BasePart?
		local mode = overridePartName or state.aimPart
		-- BotRigs have HumanoidRootPart.CanQuery = false; never aim at HumanoidRootPart on bots!
		if info.isBot and mode == "HumanoidRootPart" then
			mode = "UpperTorso"
		end
		if mode == "Auto (nearest)" then
			local best: BasePart? = nil
			local bestDist = math.huge
			for _, name in ipairs(AUTO_PART_CANDIDATES) do
				local p = info.model:FindFirstChild(name)
				if p and p:IsA("BasePart") then
					local sp, on = cam:WorldToViewportPoint(p.Position)
					if on and sp.Z > 0 then
						local d = (Vector2.new(sp.X, sp.Y) - cursor).Magnitude
						if d < bestDist then
							bestDist = d
							best = p
						end
					end
				end
			end
			return best or info.head or (info.model:FindFirstChild("UpperTorso") :: BasePart?) or info.root
		end
		local p = info.model:FindFirstChild(mode)
		if p and p:IsA("BasePart") then
			return p
		end
		return info.head or (info.model:FindFirstChild("UpperTorso") :: BasePart?) or info.root
	end

	local function computeAimPoint(part: BasePart, origin: Vector3): Vector3
		local pos = part.Position
		local dist = (pos - origin).Magnitude
		local lead = tonumber(state.aimLead) or 0
		if lead > 0 then
			local vel = part.AssemblyLinearVelocity
			if isFiniteVector(vel) then
				pos = pos + vel * lead
			end
		end
		if state.aimBulletDrop then
			local char = LocalPlayer.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			local toolName = if tool then tool.Name else ""
			local drop = computeBulletDrop(dist, toolName)
			if drop > 0 then
				pos = pos + Vector3.new(0, drop, 0)
			end
		end
		return pos
	end

	local function sourceAllows(info: TargetInfo): boolean
		local src = state.targetSource
		if src == "Players Only" then
			return not info.isBot
		elseif src == "Bots Only" then
			return info.isBot
		end
		return true
	end

	local function evaluateTarget(
		info: TargetInfo,
		cursor: Vector2,
		fov: number,
		origin: Vector3,
		cam: Camera,
		maxDist: number,
		checkWall: boolean
	): (BasePart?, number, number)
		if not isTargetEnemy(info) or not sourceAllows(info) then
			return nil, math.huge, math.huge
		end
		if state.ignoreShielded and info.shielded then
			return nil, math.huge, math.huge
		end
		if info.inVehicle and state.vehicleMode ~= "Target All (ยิงทั้งหมด)" then
			local char = LocalPlayer.Character
			local eq = char and char:FindFirstChildOfClass("Tool")
			if state.vehicleMode == "Skip Vehicle (ข้ามคนขับรถ)" or not (eq and eq.Name == "RocketLauncher") then
				return nil, math.huge, math.huge
			end
		end
		local dist = (info.root.Position - origin).Magnitude
		if dist > maxDist then
			return nil, math.huge, math.huge
		end
		local part = pickPartForTarget(info, cursor, cam, nil)
		if not part then
			return nil, math.huge, math.huge
		end
		local pt = computeAimPoint(part, origin)
		local sp, on = cam:WorldToViewportPoint(pt)
		if not on or sp.Z <= 0 then
			return nil, math.huge, math.huge
		end
		local px = (Vector2.new(sp.X, sp.Y) - cursor).Magnitude
		if px > fov then
			return nil, math.huge, math.huge
		end
		if checkWall and not isVisible(origin, part.Position, info.model) then
			return nil, math.huge, math.huge
		end
		local score = px
		if state.targetPriority == "Nearest Distance" then
			score = dist
		elseif state.targetPriority == "Lowest HP" then
			score = info.hp
		end
		return part, px, score
	end

	local function acquireTarget(targets: { TargetInfo }, cursor: Vector2, fov: number, origin: Vector3, cam: Camera)
		local maxDist = tonumber(state.aimMaxDistance) or 1200
		if state.aimSticky and lockedTarget then
			for _, info in ipairs(targets) do
				if info.key == lockedTarget.key then
					local part = evaluateTarget(info, cursor, fov * 1.45, origin, cam, maxDist, state.aimWallCheck)
					if part then
						lockedTarget = info
						lockedPart = part
						return
					end
					break
				end
			end
		end

		local bestInfo: TargetInfo? = nil
		local bestPart: BasePart? = nil
		local bestScore = math.huge
		for _, info in ipairs(targets) do
			local part, _, score = evaluateTarget(info, cursor, fov, origin, cam, maxDist, state.aimWallCheck)
			if part and score < bestScore then
				bestScore = score
				bestInfo = info
				bestPart = part
			end
		end
		lockedTarget = bestInfo
		lockedPart = bestPart
	end

	local function manualAimActive(): boolean
		if not state.aimEnabled then
			return false
		end
		local mode = state.aimMode
		if mode == "Always On" then
			return true
		elseif mode == "Hold Key" then
			return holdingKey
		elseif mode == "While Firing" then
			return holdingLMB or firePressed
		end
		return holdingRMB
	end

	-- ============================================================
	--  Panic
	-- ============================================================
	local function panic()
		state.aimEnabled = false
		state.autoFire = false
		state.autoAds = false
		state.autoBot = false
		state.autoLobbyTeam = false
		state.hitboxEnabled = false
		state.fastReload = false
		state.noSpread = false
		state.instantAds = false
		state.noWeaponKick = false
		state.customSprintSpeed = false
		state.alwaysSprint = false
		lockedTarget, lockedPart = nil, nil
		botTarget, botTargetPart = nil, nil
		botWantsFire, botWantsAds, botWantsSprint = false, false, false
		firing = false
		setTrigger(false)
		setAds(false)
		setSprintKey(false)
		restoreAllHitboxes()
		restoreAllToolAttrs()
		stopCharacterMove()
		for _, k in ipairs({ "aimEnabled", "autoFire", "autoAds", "autoBot", "autoLobbyTeam", "hitboxEnabled", "fastReload", "noSpread", "instantAds", "noWeaponKick", "customSprintSpeed", "alwaysSprint" }) do
			if toggleRefs[k] then
				pcall(function()
					toggleRefs[k]:Set(false)
				end)
			end
		end
		pcall(function()
			WindUI:Notify({
				Title = "Voxel Wars  •  PANIC",
				Content = "ปิด Aim Lock / Auto-Fire / Auto-Bot / Auto-Lobby / Hitbox ทั้งหมดแล้ว",
				Icon = "triangle-alert",
				Duration = 4,
			})
		end)
	end

	-- ============================================================
	--  UI TAB 1: Combat
	-- ============================================================
	local combatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })
	statusParagraph = combatTab:Paragraph({ Title = "สถานะ Combat", Desc = "กำลังเตรียม..." })

	combatTab:Section({ Title = "Aim Lock (หมุนกล้อง + Bullet Drop + No-Recoil)" })
	toggleRefs.aimEnabled = combatTab:Toggle({
		Title = "เปิด Aim Lock",
		Desc = "ล็อคกล้องหาศัตรู (ผู้เล่น + บอท) ภายในวง FOV",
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
		Values = ACTIVATION_MODES,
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
		Title = "เป้าหมาย",
		Values = TARGET_SOURCES,
		Value = state.targetSource,
		Callback = function(v: string)
			set("targetSource", v)
		end,
	})
	combatTab:Dropdown({
		Title = "ลำดับความสำคัญ",
		Values = TARGET_PRIORITIES,
		Value = state.targetPriority,
		Callback = function(v: string)
			set("targetPriority", v)
		end,
	})
	combatTab:Slider({
		Title = "รัศมี FOV (px)",
		Value = { Min = 30, Max = 800, Default = state.aimFov },
		Step = 10,
		Callback = function(v: number)
			set("aimFov", v)
		end,
	})
	combatTab:Slider({
		Title = "ความนุ่ม (Smoothing)",
		Desc = "1 = หันทันที, 4-8 = แม่น+เนียน, 15+ = ธรรมชาติมาก",
		Value = { Min = 1, Max = 40, Default = state.aimSmoothing },
		Step = 1,
		Callback = function(v: number)
			set("aimSmoothing", v)
		end,
	})
	combatTab:Slider({
		Title = "ระยะล็อคสูงสุด (studs)",
		Value = { Min = 50, Max = 3000, Default = state.aimMaxDistance },
		Step = 50,
		Callback = function(v: number)
			set("aimMaxDistance", v)
		end,
	})
	combatTab:Slider({
		Title = "Velocity Lead (วินาที)",
		Desc = "ดักหน้าเป้าหมายที่กำลังวิ่ง (แนะนำ 0.03 - 0.12)",
		Value = { Min = 0, Max = 0.4, Default = state.aimLead },
		Step = 0.01,
		Callback = function(v: number)
			set("aimLead", v)
		end,
	})
	combatTab:Toggle({
		Title = "ชดเชยกระสุนตกอัตโนมัติ (Ballistics)",
		Desc = "ใช้สูตรจริงจาก Voxel.Ballistics (AR / DMR / Sniper)",
		Icon = "target",
		Value = state.aimBulletDrop,
		Callback = function(v: boolean)
			set("aimBulletDrop", v)
		end,
	})
	combatTab:Toggle({
		Title = "No-Recoil Camera Assist",
		Desc = "ช่วยคุมแรงดีดกล้องขณะยิง (ไม่แก้ RecoilReport ของเซิร์ฟเวอร์)",
		Icon = "sliders-horizontal",
		Value = state.noRecoil,
		Callback = function(v: boolean)
			set("noRecoil", v)
		end,
	})
	combatTab:Toggle({
		Title = "Sticky Target",
		Desc = "คงเป้าเดิมไว้จนกว่าจะตายหรือหลุด 1.45x FOV",
		Icon = "lock",
		Value = state.aimSticky,
		Callback = function(v: boolean)
			set("aimSticky", v)
		end,
	})
	combatTab:Toggle({
		Title = "Wall Check (Raycast)",
		Desc = "กรองเป้าหลังกำแพง (ทะลุกระจกใส/เอฟเฟกต์)",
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
		Title = "แสดงเส้นชี้เป้าที่ล็อค (Snapline)",
		Icon = "navigation",
		Value = state.showLockLine,
		Callback = function(v: boolean)
			set("showLockLine", v)
		end,
	})

	combatTab:Section({ Title = "Auto-Fire / Auto-ADS / Auto-Reload" })
	if not hasMouse1 then
		combatTab:Paragraph({ Title = "⚠ Executor ไม่มี mouse1press/mouse1release", Desc = "Auto-Fire จะทำงานไม่ได้" })
	end
	toggleRefs.autoFire = combatTab:Toggle({
		Title = "เปิด Auto-Fire (Triggerbot)",
		Desc = "ยิงอัตโนมัติเมื่อ crosshair อยู่ใกล้ศัตรู (ขณะถือปืน)",
		Icon = "zap",
		Value = state.autoFire,
		Callback = function(v: boolean)
			set("autoFire", v)
			if not v then
				firing = false
				setTrigger(false)
			end
		end,
	})
	toggleRefs.autoAds = combatTab:Toggle({
		Title = "เปิด Auto-ADS (เล็งขวาอัตโนมัติ)",
		Desc = "กดคลิกขวาเล็งให้อัตโนมัติตอนล็อคเจอเป้า",
		Icon = "target",
		Value = state.autoAds,
		Callback = function(v: boolean)
			set("autoAds", v)
			if not v then
				setAds(false)
			end
		end,
	})
	combatTab:Slider({
		Title = "รัศมี Triggerbot (px)",
		Value = { Min = 4, Max = 120, Default = state.autoFireRadius },
		Step = 1,
		Callback = function(v: number)
			set("autoFireRadius", v)
		end,
	})
	combatTab:Slider({
		Title = "หน่วงก่อนยิง (วินาที)",
		Value = { Min = 0, Max = 0.4, Default = state.autoFireDelay },
		Step = 0.01,
		Callback = function(v: number)
			set("autoFireDelay", v)
		end,
	})
	combatTab:Slider({
		Title = "ระยะยิง Auto-Fire สูงสุด (studs)",
		Value = { Min = 30, Max = 2000, Default = state.autoFireMaxDist },
		Step = 20,
		Callback = function(v: number)
			set("autoFireMaxDist", v)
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
	combatTab:Toggle({
		Title = "Auto-Reload (รีโหลดอัตโนมัติ)",
		Desc = "กด R ให้อัตโนมัติเมื่อกระสุนถึงเกณฑ์",
		Icon = "refresh-cw",
		Value = state.autoReload,
		Callback = function(v: boolean)
			set("autoReload", v)
		end,
	})
	combatTab:Slider({
		Title = "รีโหลดเมื่อกระสุน ≤",
		Value = { Min = 0, Max = 10, Default = state.reloadThreshold },
		Step = 1,
		Callback = function(v: number)
			set("reloadThreshold", v)
		end,
	})

	combatTab:Section({ Title = "โหมดคุมปืน & ป้องกันรถถัง" })
	combatTab:Dropdown({
		Title = "ระบบส่งคำสั่งยิง/เล็ง (Input Mode)",
		Desc = "Background Safe ไม่แย่งโฟกัส/ไม่ทำให้จอ Roblox กระพริบเวลาสลับไปทำงานอื่น",
		Values = INPUT_MODES,
		Value = state.inputMode,
		Callback = function(v: string)
			setTrigger(false)
			setAds(false)
			setSprintKey(false)
			set("inputMode", v)
		end,
	})
	combatTab:Dropdown({
		Title = "วิธีจัดการคนขับรถถัง / ยานพาหนะ",
		Values = VEHICLE_MODES,
		Value = state.vehicleMode,
		Callback = function(v: string)
			set("vehicleMode", v)
		end,
	})

	combatTab:Section({ Title = "Weapon Mods โหดๆ (Client Attribute)" })
	toggleRefs.fastReload = combatTab:Toggle({
		Title = "รีโหลดเร็ว (Fast Reload)",
		Desc = "เร่งความเร็วรีโหลดจาก ReloadScale (คืนค่าเดิมเมื่อปิด)",
		Icon = "zap",
		Value = state.fastReload,
		Callback = function(v: boolean)
			set("fastReload", v)
		end,
	})
	combatTab:Slider({
		Title = "ตัวคูณเวลารีโหลด (ยิ่งต่ำยิ่งเร็ว)",
		Value = { Min = 0.05, Max = 1, Default = state.fastReloadScale },
		Step = 0.05,
		Callback = function(v: number)
			set("fastReloadScale", v)
		end,
	})
	toggleRefs.noSpread = combatTab:Toggle({
		Title = "No Spread / No Bloom (กระสุนตรงเป๊ะ)",
		Desc = "ล็อก GsMoveSpread / GsHip / GsBloom = 0",
		Icon = "target",
		Value = state.noSpread,
		Callback = function(v: boolean)
			set("noSpread", v)
		end,
	})
	toggleRefs.instantAds = combatTab:Toggle({
		Title = "เล็งไวทันที (Instant ADS)",
		Desc = "ลด GsAimTime เหลือ 0.01s",
		Icon = "crosshair",
		Value = state.instantAds,
		Callback = function(v: boolean)
			set("instantAds", v)
		end,
	})
	toggleRefs.noWeaponKick = combatTab:Toggle({
		Title = "ลดแรงดีดตัวปืน (No Weapon Kick)",
		Desc = "ล็อก GsClimb / GsYaw = 0",
		Icon = "sliders-horizontal",
		Value = state.noWeaponKick,
		Callback = function(v: boolean)
			set("noWeaponKick", v)
		end,
	})
	toggleRefs.customSprintSpeed = combatTab:Toggle({
		Title = "เพิ่มความเร็ววิ่ง (Movement.SPRINT_SPEED)",
		Desc = "ปรับอย่างพอดี (28-34) เพื่อเลี่ยงการติด CheatFlag move",
		Icon = "navigation",
		Value = state.customSprintSpeed,
		Callback = function(v: boolean)
			set("customSprintSpeed", v)
		end,
	})
	combatTab:Slider({
		Title = "ความเร็ววิ่ง (ปกติ 25)",
		Value = { Min = 25, Max = 45, Default = state.sprintSpeedValue },
		Step = 1,
		Callback = function(v: number)
			set("sprintSpeedValue", v)
		end,
	})

	combatTab:Section({ Title = "Hitbox Expander (Client-side)" })
	toggleRefs.hitboxEnabled = combatTab:Toggle({
		Title = "ขยาย Hitbox ศัตรู (อาจถูกเช็คฝั่งเซิร์ฟเวอร์)",
		Desc = "ปิดไว้เป็นค่าเริ่มต้น — คืนขนาดเดิมทันทีเมื่อปิดหรือออก",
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
		Title = "ส่วนที่ขยาย",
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

	combatTab:Section({ Title = "ตัวกรอง & Hotkeys" })
	combatTab:Toggle({
		Title = "ไม่ล็อคเพื่อนร่วมทีม (Team Check)",
		Icon = "users",
		Value = state.teamCheck,
		Callback = function(v: boolean)
			set("teamCheck", v)
		end,
	})
	combatTab:Toggle({
		Title = "บังคับโหมด FFA (ทุกคนเป็นศัตรู)",
		Desc = "ระบบเปิดอัตโนมัติใน GunGame อยู่แล้ว",
		Icon = "swords",
		Value = state.ffa,
		Callback = function(v: boolean)
			set("ffa", v)
		end,
	})
	combatTab:Toggle({
		Title = "ข้าม Spawn Shield (Protected / ForceField)",
		Icon = "shield",
		Value = state.ignoreShielded,
		Callback = function(v: boolean)
			set("ignoreShielded", v)
		end,
	})
	combatTab:Keybind({
		Title = "Toggle Aim Lock",
		Value = state.aimToggleKey,
		Callback = function(name: string)
			if (Enum.KeyCode :: any)[name] then
				set("aimToggleKey", name)
			end
		end,
	})
	combatTab:Keybind({
		Title = "Toggle Auto-Fire",
		Value = state.fireToggleKey,
		Callback = function(name: string)
			if (Enum.KeyCode :: any)[name] then
				set("fireToggleKey", name)
			end
		end,
	})
	combatTab:Keybind({
		Title = "Toggle Auto-Bot เดินยิง",
		Value = state.botToggleKey,
		Callback = function(name: string)
			if (Enum.KeyCode :: any)[name] then
				set("botToggleKey", name)
			end
		end,
	})
	combatTab:Keybind({
		Title = "Toggle Auto Pick Team",
		Value = state.lobbyToggleKey,
		Callback = function(name: string)
			if (Enum.KeyCode :: any)[name] then
				set("lobbyToggleKey", name)
			end
		end,
	})
	combatTab:Keybind({
		Title = "PANIC (ปิดทุกฟีเจอร์ต่อสู้+บอท)",
		Value = state.panicKey,
		Callback = function(name: string)
			if (Enum.KeyCode :: any)[name] then
				set("panicKey", name)
			end
		end,
	})
	combatTab:Button({ Title = "PANIC ตอนนี้", Icon = "triangle-alert", Callback = panic })

	-- ============================================================
	--  UI TAB 2: Auto Bot (เดินเลือกทีม Lobby + เดินออกจากฐานไปยิงเอง)
	-- ============================================================
	local botTab = Window:Tab({ Title = "Auto Bot", Icon = "bot" })
	botStatusParagraph = botTab:Paragraph({ Title = "สถานะ AI", Desc = "กำลังเตรียม..." })

	botTab:Section({ Title = "Auto Pick Team (หน้า SkyLobby)" })
	toggleRefs.autoLobbyTeam = botTab:Toggle({
		Title = "เปิด Auto เดินเลือกทีมตอนอยู่ Lobby",
		Desc = "เดินไปวงเลือกทีมใน SkyLobby อัตโนมัติเมื่อยังไม่มีทีม",
		Icon = "user-plus",
		Value = state.autoLobbyTeam,
		Callback = function(v: boolean)
			set("autoLobbyTeam", v)
			if not v then
				lobbyStatusText = "ปิดอยู่"
				if not state.autoBot then
					stopCharacterMove()
				end
			end
		end,
	})
	botTab:Dropdown({
		Title = "ทีมที่ต้องการเลือก",
		Values = LOBBY_TEAM_CHOICES,
		Value = state.lobbyTeamChoice,
		Callback = function(v: string)
			set("lobbyTeamChoice", v)
		end,
	})
	botTab:Dropdown({
		Title = "วิธีเข้าทีม",
		Values = LOBBY_METHODS,
		Value = state.lobbyMethod,
		Callback = function(v: string)
			set("lobbyMethod", v)
		end,
	})
	botTab:Slider({
		Title = "เวลาก่อนใช้ Fallback Remote (วินาที)",
		Value = { Min = 3, Max = 20, Default = state.lobbyFallbackSec },
		Step = 1,
		Callback = function(v: number)
			set("lobbyFallbackSec", v)
		end,
	})
	botTab:Button({
		Title = "เลือกทีม Blues ทันที (Remote)",
		Icon = "flag",
		Callback = function()
			firePickTeam("Blues")
		end,
	})
	botTab:Button({
		Title = "เลือกทีม Reds ทันที (Remote)",
		Icon = "flag",
		Callback = function()
			firePickTeam("Reds")
		end,
	})

	local manualWalkTeam: string? = nil
	botTab:Button({
		Title = "เดินเข้าวง Blues (Pathfinding)",
		Icon = "navigation",
		Callback = function()
			manualWalkTeam = "Blues"
		end,
	})
	botTab:Button({
		Title = "เดินเข้าวง Reds (Pathfinding)",
		Icon = "navigation",
		Callback = function()
			manualWalkTeam = "Reds"
		end,
	})

	botTab:Section({ Title = "Auto Walk & Combat Bot (เดินออกจากฐานไปยิงเอง)" })
	toggleRefs.autoBot = botTab:Toggle({
		Title = "เปิด Auto Walk & Combat Bot",
		Desc = "ถือปืน วิ่งออกจากฐาน หาเป้าหมาย ล็อคเป้า สเตรฟ และยิงอัตโนมัติ",
		Icon = "bot",
		Value = state.autoBot,
		Callback = function(v: boolean)
			set("autoBot", v)
			if not v then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds, botWantsSprint = false, false, false
				botStatusText = "ปิดอยู่"
				setTrigger(false)
				setAds(false)
				setSprintKey(false)
				stopCharacterMove()
			end
		end,
	})
	botTab:Dropdown({
		Title = "โหมดการเดิน",
		Values = BOT_MODES,
		Value = state.botMode,
		Callback = function(v: string)
			set("botMode", v)
		end,
	})
	botTab:Slider({
		Title = "ระยะเริ่มล็อคและยิง (studs)",
		Value = { Min = 50, Max = 600, Default = state.botEngageRange },
		Step = 10,
		Callback = function(v: number)
			set("botEngageRange", v)
		end,
	})
	botTab:Slider({
		Title = "ระยะปะทะที่เหมาะสม (studs)",
		Value = { Min = 15, Max = 160, Default = state.botCombatRange },
		Step = 5,
		Callback = function(v: number)
			set("botCombatRange", v)
		end,
	})
	botTab:Slider({
		Title = "ความนุ่ม Aim ของบอท",
		Value = { Min = 1, Max = 20, Default = state.botAimSmooth },
		Step = 1,
		Callback = function(v: number)
			set("botAimSmooth", v)
		end,
	})
	botTab:Slider({
		Title = "มุมยิงเมื่อใกล้เป้า (px)",
		Value = { Min = 10, Max = 100, Default = state.botFireAnglePx },
		Step = 2,
		Callback = function(v: number)
			set("botFireAnglePx", v)
		end,
	})
	toggleRefs.alwaysSprint = botTab:Toggle({
		Title = "Always Sprint (วิ่งเร็วตลอดเวลา)",
		Desc = "เปิด Movement.autoSprint ให้วิ่งเร็วได้ทุกทิศทางทั้งตอนเล่นเองและโหมดบอท",
		Icon = "zap",
		Value = state.alwaysSprint,
		Callback = function(v: boolean)
			set("alwaysSprint", v)
		end,
	})
	botTab:Toggle({
		Title = "Pro B-Hop / กระโดดสเต็ปหลบกระสุน",
		Desc = "กระโดดไปมาสลับซ้าย-ขวาอัตโนมัติระหว่างวิ่งและยิงสู้ระดับโปรเพลเยอร์",
		Icon = "move",
		Value = state.botProBhop,
		Callback = function(v: boolean)
			set("botProBhop", v)
		end,
	})
	botTab:Toggle({
		Title = "Pro Tactical Slide (สไลด์พุ่ง/สไลด์แคนเซิล)",
		Desc = "สไลด์อัตโนมัติระหว่างวิ่งเข้าปะทะเพื่อความเร็วและหลบเป้า",
		Icon = "navigation",
		Value = state.botProSlide,
		Callback = function(v: boolean)
			set("botProSlide", v)
		end,
	})
	botTab:Toggle({
		Title = "God-Tier Bot Mods (เปิด No-Spread/No-Kick/Fast-Reload อัตโนมัติ)",
		Desc = "เปิดคอมโบความแม่นสูงสุดให้บอทอัตโนมัติและคืนค่าเดิมเมื่อปิดบอท",
		Icon = "sparkles",
		Value = state.botGodMods,
		Callback = function(v: boolean)
			set("botGodMods", v)
		end,
	})
	botTab:Toggle({
		Title = "Smart Sticky Target (ล็อคฆ่าให้จบทีละตัว)",
		Desc = "ไม่เปลี่ยนเป้าไปมากลางคันจนกว่าศัตรูจะตายหรือหลุดสายตา",
		Icon = "lock",
		Value = state.botStickyCombat,
		Callback = function(v: boolean)
			set("botStickyCombat", v)
		end,
	})
	botTab:Toggle({
		Title = "Auto Quick-Throw Grenade (ปาระเบิดใส่วงศัตรู)",
		Desc = "ปาระเบิดอัตโนมัติเมื่อศัตรูอยู่ระยะ 35-95 studs (คูลดาวน์ 8 วิ)",
		Icon = "flame",
		Value = state.botAutoGrenade,
		Callback = function(v: boolean)
			set("botAutoGrenade", v)
		end,
	})
	botTab:Toggle({
		Title = "Strafe ซ้าย-ขวาขณะยิง",
		Icon = "move",
		Value = state.botStrafe,
		Callback = function(v: boolean)
			set("botStrafe", v)
		end,
	})
	botTab:Toggle({
		Title = "Auto Sprint (วิ่งเร็ว)",
		Icon = "zap",
		Value = state.botAutoSprint,
		Callback = function(v: boolean)
			set("botAutoSprint", v)
			if not v then
				botWantsSprint = false
				setSprintKey(false)
			end
		end,
	})
	botTab:Toggle({
		Title = "Auto Equip Gun (ถือปืนอัตโนมัติ)",
		Icon = "crosshair",
		Value = state.botAutoEquip,
		Callback = function(v: boolean)
			set("botAutoEquip", v)
		end,
	})
	botTab:Toggle({
		Title = "Wall Check ก่อนยิงของบอท",
		Icon = "shield",
		Value = state.botWallCheck,
		Callback = function(v: boolean)
			set("botWallCheck", v)
		end,
	})
	botTab:Toggle({
		Title = "เน้นไล่ล่าศัตรูบนพื้น (ไม่ไล่ฮ./คนที่บินสูง)",
		Desc = "ช่วยให้บอทเดินปะทะได้ต่อเนื่อง ไม่เดินจ้องฟ้าไล่เฮลิคอปเตอร์",
		Icon = "navigation",
		Value = state.botPreferGround,
		Callback = function(v: boolean)
			set("botPreferGround", v)
		end,
	})
	botTab:Toggle({
		Title = "Auto Redeploy (เกิดใหม่อัตโนมัติ)",
		Desc = "ยิง Game.Remotes.Redeploy เลือก beacon ที่ยังไม่พังเมื่อตาย",
		Icon = "repeat",
		Value = state.botAutoRespawn,
		Callback = function(v: boolean)
			set("botAutoRespawn", v)
		end,
	})
	botTab:Toggle({
		Title = "แสดงเส้นทางเดิน AI (Debug Path)",
		Icon = "compass",
		Value = state.botDebugPath,
		Callback = function(v: boolean)
			set("botDebugPath", v)
		end,
	})

	-- ============================================================
	--  UI TAB 3: Visuals (ESP + 2D Radar + World)
	-- ============================================================
	local visualsTab = Window:Tab({ Title = "Visuals", Icon = "eye" })
	espStatusParagraph = visualsTab:Paragraph({ Title = "สถานะ ESP", Desc = "กำลังเตรียม..." })
	local function espToggle(title: string, key: string, icon: string, desc: string?)
		visualsTab:Toggle({
			Title = title,
			Desc = desc,
			Icon = icon,
			Value = state[key],
			Callback = function(v: boolean)
				set(key, v)
			end,
		})
	end

	visualsTab:Section({ Title = "Player & Bot ESP" })
	espToggle("เปิด ESP หลัก", "espEnabled", "eye", nil)
	espToggle("แสดงผู้เล่น", "espPlayers", "users", nil)
	espToggle("แสดงบอท (BotRigs)", "espBots", "bot", "ติดป้าย [BOT] และเช็ค Alive จริง")
	espToggle("กรอบ (Box)", "espBox", "square", nil)
	espToggle("ชื่อ", "espName", "type", nil)
	espToggle("ชื่อปืน", "espWeapon", "crosshair", nil)
	espToggle("ระยะ", "espDistance", "ruler", nil)
	espToggle("แถบเลือด", "espHealth", "heart", nil)
	espToggle("โครงกระดูก (R15)", "espSkeleton", "sparkles", nil)
	espToggle("เส้นชี้ (Tracer)", "espTracer", "navigation", nil)
	espToggle("Chams (Highlight ใต้ gethui)", "espChams", "flame", nil)
	espToggle("แสดงสถานะ [SHIELD]", "espShowShield", "shield", nil)
	espToggle("ซ่อนเพื่อนร่วมทีม", "espTeamCheck", "users", nil)
	visualsTab:Slider({
		Title = "ระยะสูงสุด ESP",
		Value = { Min = 100, Max = 5000, Default = state.espMaxDistance },
		Step = 100,
		Callback = function(v: number)
			set("espMaxDistance", v)
		end,
	})

	visualsTab:Section({ Title = "2D Tactical Radar & World ESP" })
	espToggle("เปิดมินิเรดาร์ 2D (หมุนตามกล้อง)", "radarEnabled", "radar", nil)
	visualsTab:Slider({
		Title = "ระยะเรดาร์ (studs)",
		Value = { Min = 80, Max = 800, Default = state.radarRange },
		Step = 20,
		Callback = function(v: number)
			set("radarRange", v)
		end,
	})
	visualsTab:Slider({
		Title = "ขนาดเรดาร์ (px)",
		Value = { Min = 60, Max = 140, Default = state.radarSize },
		Step = 5,
		Callback = function(v: number)
			set("radarSize", v)
		end,
	})
	espToggle("Vehicle & Emplacement ESP", "worldEsp", "car", "แสดงรถถัง/ฮ. และป้อมปืนใหญ่")

	-- ============================================================
	--  UI TAB 4: QOL & Match Info
	-- ============================================================
	local qolTab = Window:Tab({ Title = "QOL & Info", Icon = "wrench" })
	matchStatusParagraph = qolTab:Paragraph({ Title = "ข้อมูลแมตช์", Desc = "กำลังโหลด..." })

	qolTab:Section({ Title = "ตัวช่วยการเล่น" })
	qolTab:Toggle({
		Title = "Auto Sprint ตลอดเวลา (นอกโหมดบอท)",
		Icon = "zap",
		Value = state.autoSprintOnly,
		Callback = function(v: boolean)
			set("autoSprintOnly", v)
			if not v and not state.autoBot then
				setSprintKey(false)
			end
		end,
	})
	qolTab:Toggle({
		Title = "ซ่อนควัน (VoxelSmoke) ฝั่ง Client",
		Icon = "eye",
		Value = state.hideSmoke,
		Callback = function(v: boolean)
			set("hideSmoke", v)
			if not v then
				local smoke = workspace:FindFirstChild("VoxelSmoke")
				if smoke then
					for _, d in ipairs(smoke:GetDescendants()) do
						if d:IsA("BasePart") then
							pcall(function()
								d.LocalTransparencyModifier = 0
							end)
						elseif d:IsA("ParticleEmitter") then
							pcall(function()
								d.Enabled = true
							end)
						end
					end
				end
			end
		end,
	})
	qolTab:Toggle({
		Title = "ล้างเอฟเฟกต์บังจอ (AimVignette / BlastGrit)",
		Icon = "sparkles",
		Value = state.cleanHud,
		Callback = function(v: boolean)
			set("cleanHud", v)
			local pg = LocalPlayer:FindFirstChild("PlayerGui")
			if pg then
				for _, name in ipairs(CLEAN_GUI_NAMES) do
					local gui = pg:FindFirstChild(name)
					if gui and gui:IsA("ScreenGui") then
						pcall(function()
							gui.Enabled = not v
						end)
					end
				end
			end
		end,
	})
	qolTab:Button({
		Title = "ถือปืนหลักที่ดีที่สุดตอนนี้",
		Icon = "crosshair",
		Callback = function()
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
			if hum and bp then
				local gun = pickBestGun(bp)
				if gun then
					pcall(function()
						hum:EquipTool(gun)
					end)
				end
			end
		end,
	})
	qolTab:Button({
		Title = "รีเซ็ตสถิติ HitConfirm",
		Icon = "rotate-ccw",
		Callback = function()
			hitCount = 0
			hitDamageTotal = 0
			lastHitText = "-"
		end,
	})

	-- ============================================================
	--  Game event listeners (MatchEvent + HitConfirm)
	-- ============================================================
	if matchEventRemote and matchEventRemote:IsA("RemoteEvent") then
		maid:Connect(matchEventRemote.OnClientEvent, function(kind: any, _arg2: any, arg3: any)
			if kind == "teamRefused" then
				lobbyLastTeamRefused = lobbyTargetTeam or choosePreferredLobbyTeam(false)
				lobbyRefusedAt = os.clock()
				lobbyBusyUntil = os.clock() + 1.5
				lobbyStatusText = "ทีมเต็ม: " .. tostring(arg3 or "ลองเปลี่ยนทีม")
				lobbyOverlayText = "Team Full"
			end
		end)
	end

	if hitConfirmRemote and hitConfirmRemote:IsA("RemoteEvent") then
		maid:Connect(hitConfirmRemote.OnClientEvent, function(_pos: any, dmg: any, isKillOrHead: any, kind: any)
			hitCount += 1
			if type(dmg) == "number" then
				hitDamageTotal += dmg
			end
			lastHitText = string.format("%s dmg=%s (%s)", tostring(kind or "hit"), tostring(dmg or "?"), tostring(isKillOrHead))
		end)
	end

	-- ============================================================
	--  ESP object pool (Players + Bots)
	-- ============================================================
	type EspSet = {
		box: any,
		name: any,
		dist: any,
		hpBack: any,
		hp: any,
		tracer: any,
		bones: { any },
		chams: Highlight?,
		lastSeen: number,
	}
	local espMap: { [any]: EspSet } = {}
	local worldEspLabels: { [Instance]: any } = {}

	local function chamsParent(): Instance
		local ok, hui = pcall(function()
			return if type(gethui) == "function" then gethui() else nil
		end)
		if ok and typeof(hui) == "Instance" then
			return hui
		end
		return game:GetService("CoreGui")
	end

	local function destroyEspKey(key: any)
		local s = espMap[key]
		if not s then
			return
		end
		espMap[key] = nil
		for _, obj in ipairs({ s.box, s.name, s.dist, s.hpBack, s.hp, s.tracer }) do
			pcall(function()
				maid:RemoveDrawing(obj)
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
		local existing = espMap[key]
		if existing then
			return existing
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
		local created: EspSet = {
			box = box,
			name = name,
			dist = dist,
			hpBack = hpBack,
			hp = hp,
			tracer = tracer,
			bones = bones,
			chams = nil,
			lastSeen = os.clock(),
		}
		espMap[key] = created
		return created
	end

	local function hideEsp(s: EspSet)
		s.box.Visible = false
		s.name.Visible = false
		s.dist.Visible = false
		s.hpBack.Visible = false
		s.hp.Visible = false
		s.tracer.Visible = false
		for _, b in ipairs(s.bones) do
			b.Visible = false
		end
		if s.chams then
			s.chams.Enabled = false
		end
	end

	maid:Add(function()
		for k in pairs(espMap) do
			destroyEspKey(k)
		end
		for inst, lbl in pairs(worldEspLabels) do
			pcall(function()
				maid:RemoveDrawing(lbl)
			end)
			worldEspLabels[inst] = nil
		end
	end)
	maid:Connect(Players.PlayerRemoving, function(player: Player)
		destroyEspKey(player)
		if player.Character then
			for part in pairs(hitboxBackups) do
				if part:IsDescendantOf(player.Character) then
					restoreHitboxPart(part)
				end
			end
		end
	end)

	-- ============================================================
	--  Input listeners
	-- ============================================================
	maid:Connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			holdingRMB = true
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			holdingLMB = true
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
		end
		if input.KeyCode == keyCodeFromName(state.aimToggleKey, Enum.KeyCode.Z) then
			state.aimEnabled = not state.aimEnabled
			pcall(function()
				toggleRefs.aimEnabled:Set(state.aimEnabled)
			end)
			if not state.aimEnabled then
				lockedTarget, lockedPart = nil, nil
			end
		elseif input.KeyCode == keyCodeFromName(state.fireToggleKey, Enum.KeyCode.X) then
			state.autoFire = not state.autoFire
			pcall(function()
				toggleRefs.autoFire:Set(state.autoFire)
			end)
			if not state.autoFire then
				firing = false
				setTrigger(false)
			end
		elseif input.KeyCode == keyCodeFromName(state.botToggleKey, Enum.KeyCode.B) then
			state.autoBot = not state.autoBot
			pcall(function()
				toggleRefs.autoBot:Set(state.autoBot)
			end)
			if not state.autoBot then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds, botWantsSprint = false, false, false
				stopCharacterMove()
				setTrigger(false)
				setAds(false)
				setSprintKey(false)
			end
		elseif input.KeyCode == keyCodeFromName(state.lobbyToggleKey, Enum.KeyCode.L) then
			state.autoLobbyTeam = not state.autoLobbyTeam
			pcall(function()
				toggleRefs.autoLobbyTeam:Set(state.autoLobbyTeam)
			end)
		end
	end)

	maid:Connect(UserInputService.InputEnded, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			holdingRMB = false
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			holdingLMB = false
		elseif input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == keyCodeFromName(state.aimKey, Enum.KeyCode.E) then
			holdingKey = false
		end
	end)

	maid:Connect(UserInputService.WindowFocusReleased, function()
		holdingRMB, holdingKey, holdingLMB, firing = false, false, false, false
		setTrigger(false)
		setAds(false)
		setSprintKey(false)
	end)

	-- ============================================================
	--  Pathfinding helper (used by Auto Lobby Walk & Auto Walk Bot)
	-- ============================================================
	local function computePathWaypoints(fromPos: Vector3, toPos: Vector3): ({ Vector3 }, boolean)
		local path = PathfindingService:CreatePath({
			AgentRadius = 2.2,
			AgentHeight = 5.5,
			AgentCanJump = true,
			WaypointSpacing = 4.5,
		})
		local ok = pcall(function()
			path:ComputeAsync(fromPos, toPos)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			local pts = {}
			local wps = path:GetWaypoints()
			for i = 2, #wps do
				table.insert(pts, wps[i].Position)
			end
			if #pts > 0 then
				return pts, true
			end
		end
		return { toPos }, false
	end

	local function getObjectivePosition(): (Vector3?, string?)
		if ctfConfig and ctfConfig:GetAttribute("On") == true then
			local pos = ctfConfig:GetAttribute("Pos")
			local myTeam = getMyTeam()
			local carrierTeam = ctfConfig:GetAttribute("CarrierTeam")
			if carrierTeam == myTeam and myTeam then
				local drop = ctfConfig:GetAttribute(myTeam .. "Drop")
				if typeof(drop) == "Vector3" then
					return drop, "CTF Drop (" .. myTeam .. ")"
				end
			end
			if typeof(pos) == "Vector3" and isFiniteVector(pos) then
				return pos, "CTF Flag"
			end
		end
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		if pg and domConfig then
			local myTeam = getMyTeam()
			local bestPos: Vector3? = nil
			local bestLabel: string? = nil
			local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			local bestDist = math.huge
			for _, ptName in ipairs({ "A", "B", "C" }) do
				local mode = domConfig:GetAttribute("Mode" .. ptName)
				local holder = domConfig:GetAttribute("Holder" .. ptName)
				if mode and mode ~= "idle" and holder ~= myTeam then
					local marker = pg:FindFirstChild("PointMarker" .. ptName)
					local ad = marker and marker:IsA("BillboardGui") and marker.Adornee
					local p: Vector3? = nil
					if ad and ad:IsA("BasePart") then
						p = ad.Position
					elseif ad and ad:IsA("Attachment") then
						p = ad.WorldPosition
					end
					if p and hrp and hrp:IsA("BasePart") then
						local d = (p - hrp.Position).Magnitude
						if d < bestDist then
							bestDist = d
							bestPos = p
							bestLabel = "Point " .. ptName
						end
					end
				end
			end
			if bestPos then
				return bestPos, bestLabel
			end
		end
		return nil, nil
	end

	-- ============================================================
	--  AI Loop (Auto Lobby Team + Auto Walk & Combat Bot + Respawn)
	-- ============================================================
	maid:Spawn(function(m)
		local wpList: { Vector3 } = {}
		local wpIndex = 1
		local lastGoal: Vector3? = nil
		local lastPathAt = 0
		local lastProgressPos: Vector3? = nil
		local lastProgressAt = os.clock()
		local stuckCount = 0
		local lobbyWalkStartedAt = 0
		local strafeDir = 1
		local nextStrafeFlip = 0
		local nextJumpAt = 0
		local nextSlideAt = 0
		local nextGrenadeAt = 0
		local lastRedeployTry = 0
		local stickyCombatKey: any = nil
		local unreachableUntil: { [any]: number } = {}

		local function clearPath()
			table.clear(wpList)
			table.clear(currentWaypoints)
			wpIndex = 1
			lastGoal = nil
		end

		local function followGoal(hrp: BasePart, hum: Humanoid, goal: Vector3, forceRecompute: boolean): boolean
			local now = os.clock()
			local pathOk = true
			if forceRecompute or #wpList == 0 or wpIndex > #wpList or not lastGoal or (goal - lastGoal).Magnitude > 16 or (now - lastPathAt) > 1.5 then
				wpList, pathOk = computePathWaypoints(hrp.Position, goal)
				currentWaypoints = wpList
				wpIndex = 1
				lastGoal = goal
				lastPathAt = now
			end
			while wpIndex < #wpList and flatDist(hrp.Position, wpList[wpIndex]) < 4.5 do
				wpIndex += 1
			end
			local nextWp = wpList[wpIndex] or goal
			-- Jump if next waypoint is meaningfully higher
			if nextWp.Y - hrp.Position.Y > 2.2 then
				hum.Jump = true
			end
			hum:MoveTo(nextWp)

			-- Unstuck detection
			if not lastProgressPos or flatDist(hrp.Position, lastProgressPos) > 1.8 then
				lastProgressPos = hrp.Position
				lastProgressAt = now
				stuckCount = 0
			elseif now - lastProgressAt > 1.1 then
				stuckCount += 1
				lastProgressAt = now
				hum.Jump = true
				if stuckCount >= 2 then
					local side = hrp.CFrame.RightVector * (if math.random() < 0.5 then -10 else 10) - hrp.CFrame.LookVector * 6
					hum:MoveTo(hrp.Position + side)
					clearPath()
					stuckCount = 0
				end
			end
			return pathOk
		end

		while m:IsAlive() do
			local now = os.clock()
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local alive = hum ~= nil and hrp ~= nil and hrp:IsA("BasePart") and hum.Health > 0

			-- 1) Lobby Team Selection (auto OR manual button walk)
			if isInLobby() then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds, botWantsSprint = false, false, false

				local desiredWalkTeam = manualWalkTeam
				if state.autoLobbyTeam or desiredWalkTeam then
					if not lobbyTargetTeam or (desiredWalkTeam and lobbyTargetTeam ~= desiredWalkTeam) then
						lobbyTargetTeam = desiredWalkTeam or choosePreferredLobbyTeam(true)
						lobbyWalkStartedAt = now
						clearPath()
					elseif not desiredWalkTeam and state.lobbyTeamChoice == "Auto (ทีมคนน้อยกว่า)" and lobbyLastTeamRefused == lobbyTargetTeam and now - lobbyRefusedAt < 5 then
						lobbyTargetTeam = if lobbyTargetTeam == "Blues" then "Reds" else "Blues"
						lobbyWalkStartedAt = now
						clearPath()
					end

					if state.lobbyMethod == "Instant Remote (PickTeam)" and not desiredWalkTeam then
						if now >= lobbyBusyUntil then
							lobbyBusyUntil = now + 2.0
							lobbyStatusText = "ส่ง PickTeam -> " .. tostring(lobbyTargetTeam)
							lobbyOverlayText = "PickTeam -> " .. tostring(lobbyTargetTeam)
							firePickTeam(lobbyTargetTeam :: string)
						end
					elseif alive and hrp and hum then
						local ring = getLobbyRingPart(lobbyTargetTeam :: string)
						if ring then
							local goal = ring.Position + Vector3.new(0, 2, 0)
							local d = flatDist(hrp.Position, goal)
							if d > 3.2 then
								followGoal(hrp :: BasePart, hum, goal, false)
								lobbyStatusText = string.format("เดินไปวง %s (%.0f studs)", tostring(lobbyTargetTeam), d)
								lobbyOverlayText = string.format("Walking -> %s (%.0fm)", tostring(lobbyTargetTeam), d)
								botWantsSprint = d > 18
							else
								hum:MoveTo(ring.Position)
								lobbyStatusText = "ยืนอยู่ในวง " .. tostring(lobbyTargetTeam) .. " รอเข้าทีม..."
								lobbyOverlayText = "In Ring " .. tostring(lobbyTargetTeam)
								botWantsSprint = false
							end
						else
							lobbyStatusText = "ไม่พบวง Ring" .. tostring(lobbyTargetTeam)
							lobbyOverlayText = "Ring Missing"
						end

						if not desiredWalkTeam and state.lobbyMethod == "Walk to Ring + Fallback" then
							local waitLimit = tonumber(state.lobbyFallbackSec) or 8
							if now - lobbyWalkStartedAt >= waitLimit and now >= lobbyBusyUntil then
								lobbyBusyUntil = now + 2.2
								lobbyStatusText = "Fallback Remote -> " .. tostring(lobbyTargetTeam)
								lobbyOverlayText = "Fallback -> " .. tostring(lobbyTargetTeam)
								firePickTeam(lobbyTargetTeam :: string)
							end
						end
					end
					if state.autoBot then
						botStatusText = "รอเข้าทีมใน Lobby..."
						botOverlayText = "Waiting Lobby"
					end
				else
					lobbyTargetTeam = nil
					lobbyWalkStartedAt = 0
					lobbyStatusText = "อยู่ใน Lobby (ปิด Auto)"
					lobbyOverlayText = "Lobby (Auto Off)"
					if state.autoBot then
						botStatusText = "อยู่ใน Lobby (เปิด Auto Pick Team เพื่อเข้าเกม)"
						botOverlayText = "In Lobby"
					end
					if #wpList > 0 then
						clearPath()
					end
				end

				task.wait(0.18)
				continue
			end

			-- Joined a team -> clear lobby state
			manualWalkTeam = nil
			lobbyTargetTeam = nil
			lobbyWalkStartedAt = 0
			lobbyStatusText = "อยู่ในแมตช์ (ทีม " .. tostring(getMyTeam()) .. ")"
			lobbyOverlayText = "In Match (" .. tostring(getMyTeam()) .. ")"

			-- 2) Dead / Redeploy handling
			if not alive then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds, botWantsSprint = false, false, false
				clearPath()
				if state.botAutoRespawn and redeployRemote and redeployRemote:IsA("RemoteEvent") and now - lastRedeployTry > 2.0 then
					lastRedeployTry = now
					pcall(function()
						local matchCfg = gameFolder and gameFolder:FindFirstChild("Match")
						local aliveStr = matchCfg and matchCfg:GetAttribute("BeaconsAlive")
						local chosen = 1
						if type(aliveStr) == "string" and #aliveStr > 0 then
							for i = 1, #aliveStr do
								if string.sub(aliveStr, i, i) == "1" then
									chosen = i
									break
								end
							end
						end
						redeployRemote:FireServer(chosen)
					end)
					botStatusText = "ตายอยู่ — ส่ง Redeploy อัตโนมัติ"
				else
					botStatusText = "รอเกิดใหม่..."
				end
				task.wait(0.35)
				continue
			end

			-- 3) In-match Auto Walk & Combat Bot
			if not state.autoBot then
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds, botWantsSprint = false, false, false
				if #wpList > 0 then
					clearPath()
				end
				botStatusText = "ปิดอยู่"
				task.wait(0.2)
				continue
			end

			local myPos = (hrp :: BasePart).Position
			local myHum = hum :: Humanoid
			local myChar = char :: Model

			-- Scan enemies (players + bots), handling vehicles (tanks) smartly!
			local targets = collectTargets(state.targetSource ~= "Bots Only", state.targetSource ~= "Players Only")
			local nearestEnemy: TargetInfo? = nil
			local nearestDist = math.huge
			local nearestGround: TargetInfo? = nil
			local nearestGroundDist = math.huge
			local visibleEnemy: TargetInfo? = nil
			local visiblePart: BasePart? = nil
			local visibleScore = math.huge
			local visibleDist = math.huge
			local nearbyTankPos: Vector3? = nil
			local nearbyTankDist = math.huge
			local rocketEnemy: TargetInfo? = nil
			local rocketDist = math.huge
			local camPos = if camera then camera.CFrame.Position else myPos + Vector3.new(0, 2, 0)

			local equipped = myChar:FindFirstChildOfClass("Tool")
			local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
			local rlTool = (myChar:FindFirstChild("RocketLauncher") or (bp and bp:FindFirstChild("RocketLauncher"))) :: Tool?
			local rlReady = rlTool ~= nil and (rlTool:GetAttribute("Loaded") == true)

			for _, info in ipairs(targets) do
				if not isTargetEnemy(info) or (state.ignoreShielded and info.shielded) then
					continue
				end
				local d = (info.root.Position - myPos).Magnitude
				local dy = math.abs(info.root.Position.Y - myPos.Y)
				local isAirborne = state.botPreferGround and dy > 55

				if info.inVehicle and state.vehicleMode ~= "Target All (ยิงทั้งหมด)" then
					if d < nearbyTankDist then
						nearbyTankDist = d
						nearbyTankPos = info.root.Position
					end
					if state.vehicleMode == "Auto RocketLauncher (ยิงจรวดใส่รถถัง)" and rlReady and d >= 28 and d <= 240 and not isAirborne then
						if d < rocketDist and (not state.botWallCheck or isVisible(camPos, info.root.Position, info.model)) then
							rocketDist = d
							rocketEnemy = info
						end
					end
					continue
				end

				local isBlocked = (unreachableUntil[info.key] or 0) > now
				if not isBlocked then
					if d < nearestDist then
						nearestDist = d
						nearestEnemy = info
					end
					if not isAirborne and d < nearestGroundDist then
						nearestGroundDist = d
						nearestGround = info
					end
				end
				if d <= (tonumber(state.botEngageRange) or 260) then
					-- Head-or-Torso fallback: if Head is behind low cover, lock UpperTorso/LowerTorso!
					local chosenPart: BasePart? = nil
					local preferred = if state.aimPart == "HumanoidRootPart" and not info.isBot then "HumanoidRootPart" elseif state.aimPart == "UpperTorso" then "UpperTorso" else "Head"
					local candNames = if preferred == "Head" then { "Head", "UpperTorso", "LowerTorso" } else { preferred, "Head", "UpperTorso" }
					if not state.botWallCheck then
						local p = info.model:FindFirstChild(preferred)
						chosenPart = if p and p:IsA("BasePart") then p else (info.head or info.root)
					else
						for _, cname in ipairs(candNames) do
							local p = info.model:FindFirstChild(cname)
							if p and p:IsA("BasePart") and p.CanQuery and isVisible(camPos, p.Position, info.model) then
								chosenPart = p
								break
							end
						end
					end
					if chosenPart then
						-- Smart priority: sticky current kill + prefer low HP + prefer ground targets
						local hpBonus = (1 - math.clamp(info.hp / info.maxHp, 0, 1)) * 45
						local stickyBonus = if state.botStickyCombat and stickyCombatKey == info.key then 65 else 0
						local score = d + (if isAirborne then 180 else 0) - hpBonus - stickyBonus
						if score < visibleScore then
							visibleScore = score
							visibleDist = d
							visibleEnemy = info
							visiblePart = chosenPart
						end
					end
				end
			end
			if nearestGround then
				nearestEnemy = nearestGround
				nearestDist = nearestGroundDist
			end

			local function tryProMovement(humObj: Humanoid, inCombat: boolean)
				local grounded = humObj.FloorMaterial ~= Enum.Material.Air
				local movingNow = humObj.MoveDirection.Magnitude > 0.1
				if not movingNow then
					return
				end
				if state.botProSlide and grounded and now >= nextSlideAt then
					nextSlideAt = now + (if inCombat then 2.2 else 1.8) + math.random() * 0.8
					local mov = getMovementMod()
					if mov and type(mov.slide) == "function" then
						pcall(mov.slide)
						safeIdentity()
					end
				end
				if state.botProBhop and grounded and now >= nextJumpAt then
					nextJumpAt = now + (if inCombat then 0.55 else 0.75) + math.random() * 0.45
					humObj.Jump = true
				end
			end

			-- Anti-Tank Priority: if rocket ready & tank visible, switch to RocketLauncher and fire!
			if rocketEnemy and rlTool then
				stickyCombatKey = rocketEnemy.key
				if equipped ~= rlTool then
					botWantsFire = false
					pcall(function()
						myHum:EquipTool(rlTool)
					end)
					equipped = rlTool
				end
				botTarget = rocketEnemy
				botTargetPart = rocketEnemy.root
				botWantsAds = false
				local fireOk = false
				if camera and equipped == rlTool and rlTool:GetAttribute("Loaded") == true then
					local sp, on = camera:WorldToViewportPoint(rocketEnemy.root.Position)
					local center = camera.ViewportSize * 0.5
					if on and sp.Z > 0 and (Vector2.new(sp.X, sp.Y) - center).Magnitude <= 55 then
						fireOk = true
					end
				end
				botWantsFire = fireOk
				botWantsSprint = state.alwaysSprint or state.botAutoSprint
				tryProMovement(myHum, true)
				botStatusText = string.format("ยิงจรวดใส่รถถัง %s (%.0f studs)", rocketEnemy.name, rocketDist)
				botOverlayText = string.format("Anti-Tank RPG -> %s (%.0fm)", rocketEnemy.name, rocketDist)
				task.wait(0.16)
				continue
			end

			-- Evade nearby tank if we have no loaded rocket!
			if nearbyTankPos and nearbyTankDist < 85 and not visibleEnemy then
				local away = myPos - nearbyTankPos
				local flatAway = Vector3.new(away.X, 0, away.Z)
				if flatAway.Magnitude > 0.5 then
					myHum:MoveTo(myPos + flatAway.Unit * 30)
					botTarget, botTargetPart = nil, nil
					botWantsFire, botWantsAds = false, false
					botWantsSprint = true
					tryProMovement(myHum, false)
					botStatusText = string.format("หลบรถถังศัตรู! (%.0f studs)", nearbyTankDist)
					botOverlayText = string.format("Evading Tank (%.0fm)", nearbyTankDist)
					task.wait(0.2)
					continue
				end
			end

			-- Equip primary gun if needed (switch off RocketLauncher / Shovel / empty hand)
			if state.botAutoEquip and not isGunTool(equipped) then
				if bp then
					local gun = pickBestGun(bp)
					if gun then
						botWantsFire = false
						pcall(function()
							myHum:EquipTool(gun)
						end)
					end
				end
			end

			-- Optional Auto Quick-Throw Grenade at clustered/mid-range enemies
			if state.botAutoGrenade and visibleEnemy and visibleDist >= 35 and visibleDist <= 95 and now >= nextGrenadeAt then
				local nade = (myChar:FindFirstChild("Grenade") or (bp and bp:FindFirstChild("Grenade"))) :: Tool?
				if nade and (tonumber(nade:GetAttribute("Grenades")) or 0) > 0 then
					nextGrenadeAt = now + 8.0
					botWantsFire = false
					botWantsAds = false
					botTarget = visibleEnemy
					botTargetPart = visibleEnemy.head or visibleEnemy.root
					pcall(function()
						myHum:EquipTool(nade)
					end)
					task.wait(0.18)
					pcall(function()
						nade:Activate()
					end)
					task.wait(0.15)
					pcall(function()
						nade:Deactivate()
					end)
					if bp then
						local gun = pickBestGun(bp)
						if gun then
							pcall(function()
								myHum:EquipTool(gun)
							end)
						end
					end
					continue
				end
			end

			local combatRange = tonumber(state.botCombatRange) or 65
			if visibleEnemy then
				local tgt = visibleEnemy
				stickyCombatKey = tgt.key
				local aimPart = visiblePart or tgt.head or (tgt.model:FindFirstChild("UpperTorso") :: BasePart?) or tgt.root
				botTarget = tgt
				botTargetPart = aimPart
				botWantsAds = visibleDist > 22 and isGunTool(equipped)

				local fireOk = false
				if camera and isGunTool(equipped) then
					local sp, on = camera:WorldToViewportPoint(computeAimPoint(aimPart, camera.CFrame.Position))
					local center = camera.ViewportSize * 0.5
					if on and sp.Z > 0 and (Vector2.new(sp.X, sp.Y) - center).Magnitude <= (tonumber(state.botFireAnglePx) or 38) then
						fireOk = true
					end
				end
				botWantsFire = fireOk

				-- Tactical Pro Combat Movement (rush / strafe + diagonal micro-dodge / backstep / B-Hop / Slide)
				local toEnemy = tgt.root.Position - myPos
				local flatDir = Vector3.new(toEnemy.X, 0, toEnemy.Z)
				if flatDir.Magnitude > 0.5 then
					flatDir = flatDir.Unit
					if visibleDist > combatRange * 1.15 then
						if not followGoal(hrp :: BasePart, myHum, tgt.root.Position, false) then
							unreachableUntil[tgt.key] = now + 4.0
						end
						botWantsSprint = state.alwaysSprint or (state.botAutoSprint and visibleDist > combatRange * 1.35)
						tryProMovement(myHum, true)
						botStatusText = string.format("เข้าปะทะ %s (%.0f studs)%s", tgt.name, visibleDist, if fireOk then " [FIRING]" else "")
						botOverlayText = string.format("Engage %s (%.0fm)%s", tgt.name, visibleDist, if fireOk then " [FIRE]" else "")
					elseif visibleDist < math.max(12, combatRange * 0.35) then
						local backPos = myPos - flatDir * 14 + Vector3.new(-flatDir.Z, 0, flatDir.X) * (strafeDir * 6)
						myHum:MoveTo(backPos)
						botWantsSprint = state.alwaysSprint
						tryProMovement(myHum, true)
						botStatusText = string.format("ถอยยิง %s (%.0f studs)", tgt.name, visibleDist)
						botOverlayText = string.format("Backstep %s (%.0fm)", tgt.name, visibleDist)
					elseif state.botStrafe then
						if now >= nextStrafeFlip then
							strafeDir = if math.random() < 0.5 then -1 else 1
							nextStrafeFlip = now + 0.45 + math.random() * 0.55
						end
						local right = Vector3.new(-flatDir.Z, 0, flatDir.X) * strafeDir
						-- Avoid strafing straight into wall
						local rParams = RaycastParams.new()
						rParams.FilterType = Enum.RaycastFilterType.Exclude
						rParams.FilterDescendantsInstances = buildRayExclude(tgt.model)
						if workspace:Raycast(myPos, right * 6, rParams) then
							strafeDir = -strafeDir
							right = -right
						end
						myHum:MoveTo(myPos + right * 14 + flatDir * (math.random(-3, 4)))
						botWantsSprint = state.alwaysSprint or state.botAutoSprint
						tryProMovement(myHum, true)
						botStatusText = string.format("Pro Strafe %s (%.0f studs)%s", tgt.name, visibleDist, if fireOk then " [FIRING]" else "")
						botOverlayText = string.format("Strafe %s (%.0fm)%s", tgt.name, visibleDist, if fireOk then " [FIRE]" else "")
					else
						myHum:MoveTo(myPos)
						botWantsSprint = false
						botStatusText = string.format("เล็งยิง %s (%.0f studs)", tgt.name, visibleDist)
						botOverlayText = string.format("Aim %s (%.0fm)", tgt.name, visibleDist)
					end
				end
			else
				stickyCombatKey = nil
				botTarget, botTargetPart = nil, nil
				botWantsFire, botWantsAds = false, false

				local goal: Vector3? = nil
				local label = "กำลังหาเป้าหมาย..."
				local ovLabel = "Searching..."
				local goalKey: any = nil
				if state.botMode == "Objective + Hunt" then
					local objPos, objLbl = getObjectivePosition()
					if objPos and (not nearestEnemy or nearestDist > 120) then
						goal = objPos
						label = "บุก " .. tostring(objLbl)
						ovLabel = "Push " .. tostring(objLbl)
					elseif nearestEnemy then
						goal = nearestEnemy.root.Position
						goalKey = nearestEnemy.key
						label = string.format("ไล่ล่า %s (%.0f studs)", nearestEnemy.name, nearestDist)
						ovLabel = string.format("Hunt %s (%.0fm)", nearestEnemy.name, nearestDist)
					end
				elseif state.botMode == "Patrol / Rush Center" then
					local centerPos = Vector3.new(0, myPos.Y, 0)
					if flatDist(myPos, centerPos) > 45 then
						goal = centerPos
						label = "วิ่งออกจากฐานเข้ากลางแมพ"
						ovLabel = "Rush Center"
					elseif nearestEnemy then
						goal = nearestEnemy.root.Position
						goalKey = nearestEnemy.key
						label = string.format("ลาดตระเวน -> %s (%.0f studs)", nearestEnemy.name, nearestDist)
						ovLabel = string.format("Patrol -> %s (%.0fm)", nearestEnemy.name, nearestDist)
					end
				else
					if nearestEnemy then
						goal = nearestEnemy.root.Position
						goalKey = nearestEnemy.key
						label = string.format("ไล่ล่า %s (%.0f studs)", nearestEnemy.name, nearestDist)
						ovLabel = string.format("Hunt %s (%.0fm)", nearestEnemy.name, nearestDist)
					end
				end

				if goal then
					local okPath = followGoal(hrp :: BasePart, myHum, goal, false)
					if not okPath and goalKey then
						unreachableUntil[goalKey] = now + 5.0
					end
					botWantsSprint = state.alwaysSprint or (state.botAutoSprint and flatDist(myPos, goal) > 14)
					tryProMovement(myHum, false)
					botStatusText = label
					botOverlayText = ovLabel
				else
					table.clear(unreachableUntil)
					botWantsSprint = false
					botStatusText = "ไม่พบศัตรูที่มีชีวิต"
					botOverlayText = "No Targets"
				end
			end

			task.wait(0.16)
		end
	end)

	-- ============================================================
	--  RenderStep 1: Aim Lock + No-Recoil + Auto-Fire/ADS/Reload + Sprint
	--  Runs after RifleClient recoil step (RenderPriority.Camera + 3)
	-- ============================================================
	maid:BindRenderStep("NewsoyesVoxelAim", Enum.RenderPriority.Camera.Value + 10, function(dt: number)
		camera = workspace.CurrentCamera
		local cam = camera
		local myChar = LocalPlayer.Character
		local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
		local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
		if not cam or not myChar or not myHum or not myRoot or myHum.Health <= 0 then
			lockedTarget, lockedPart = nil, nil
			if firePressed then
				setTrigger(false)
			end
			if adsPressed then
				setAds(false)
			end
			if shiftPressed then
				setSprintKey(false)
			end
			fovCircle.Visible = false
			lockMarker.Visible = false
			lockLine.Visible = false
			lastCamLook = nil
			lastNoRecoilActive = false
			return
		end

		local viewport = cam.ViewportSize
		local cursor = UserInputService:GetMouseLocation()
		local center = viewport * 0.5
		local fov = tonumber(state.aimFov) or 190
		local origin = cam.CFrame.Position
		local focused = if state.inputMode == "Background Safe (ไม่แย่งโฟกัส)" then true else windowFocused()
		local tool = myChar:FindFirstChildOfClass("Tool")
		local holdingGun = isGunTool(tool)
		applyWeaponModsToTool(tool)

		fovCircle.Visible = state.showFov and state.aimEnabled and not isInLobby()
		if fovCircle.Visible then
			fovCircle.Position = cursor
			fovCircle.Radius = fov
		end

		-- Targets snapshot for this frame (Players + Bots)
		local targets = collectTargets(state.targetSource ~= "Bots Only", state.targetSource ~= "Players Only")

		-- Choose active aim target (Auto-Bot overrides smoothly when engaging)
		local activeTarget: TargetInfo? = nil
		local activePart: BasePart? = nil
		local smoothVal = tonumber(state.aimSmoothing) or 5

		if state.autoBot and botTarget and botTargetPart and botTargetPart.Parent and not isInLobby() then
			activeTarget = botTarget
			activePart = botTargetPart
			lockedTarget = botTarget
			lockedPart = botTargetPart
			smoothVal = tonumber(state.botAimSmooth) or 4
		elseif manualAimActive() and focused then
			acquireTarget(targets, cursor, fov, origin, cam)
			activeTarget = lockedTarget
			activePart = lockedPart
		else
			lockedTarget, lockedPart = nil, nil
		end

		-- Apply camera Aim Lock
		if activePart and activePart.Parent then
			local pt = computeAimPoint(activePart, origin)
			local desired = pt - origin
			if desired.Magnitude > 0.05 and isFiniteVector(desired) then
				local curLook = cam.CFrame.LookVector
				local blended = curLook:Lerp(desired.Unit, smoothingAlpha(smoothVal, dt))
				if blended.Magnitude > 1e-4 then
					cam.CFrame = CFrame.lookAt(origin, origin + blended.Unit)
				end
			end
			local sp, on = cam:WorldToViewportPoint(pt)
			local showLock = on and sp.Z > 0
			lockMarker.Visible = showLock
			lockLine.Visible = showLock and state.showLockLine
			if showLock then
				local pos2 = Vector2.new(sp.X, sp.Y)
				lockMarker.Position = pos2
				lockLine.From = Vector2.new(viewport.X / 2, viewport.Y / 2)
				lockLine.To = pos2
			end
			lastCamLook = cam.CFrame.LookVector
			lastNoRecoilActive = false
		else
			lockMarker.Visible = false
			lockLine.Visible = false
			-- No-Recoil Camera Assist when manually firing without Aim Lock
			if state.noRecoil and holdingGun and (holdingLMB or firePressed) and focused then
				local curLook = cam.CFrame.LookVector
				if lastNoRecoilActive and lastCamLook then
					local curPitch = math.asin(math.clamp(curLook.Y, -1, 1))
					local prevPitch = math.asin(math.clamp(lastCamLook.Y, -1, 1))
					local dp = curPitch - prevPitch
					-- Counteract upward kick jumps without fighting intentional downward drag
					if dp > 0.002 and dp < 0.09 then
						local horiz = Vector3.new(curLook.X, 0, curLook.Z)
						if horiz.Magnitude > 1e-4 then
							horiz = horiz.Unit
							local clamped = math.clamp(prevPitch + dp * 0.15, -1.4, 1.4)
							local fixed = horiz * math.cos(clamped) + Vector3.new(0, math.sin(clamped), 0)
							cam.CFrame = CFrame.lookAt(origin, origin + fixed)
							curLook = fixed
						end
					end
				end
				lastCamLook = curLook
				lastNoRecoilActive = true
			else
				lastCamLook = nil
				lastNoRecoilActive = false
			end
		end

		-- Auto-Reload
		if state.autoReload and holdingGun and tool and focused then
			local ammo = tool:GetAttribute("Ammo")
			if type(ammo) == "number" and ammo <= (tonumber(state.reloadThreshold) or 0) then
				tapReloadKey()
			end
		end

		-- Auto-Fire & Auto-ADS
		local wantFire = false
		local wantAds = false

		if state.autoBot and not isInLobby() then
			wantFire = botWantsFire and (holdingGun or (tool ~= nil and tool.Name == "RocketLauncher"))
			wantAds = botWantsAds and holdingGun
		end

		if not wantFire and state.autoFire and (state.inputMode == "Background Safe (ไม่แย่งโฟกัส)" or hasMouse1) and focused and holdingGun then
			local radius = tonumber(state.autoFireRadius) or 18
			local fireMax = tonumber(state.autoFireMaxDist) or 600
			for _, info in ipairs(targets) do
				local part = evaluateTarget(info, center, radius, origin, cam, fireMax, state.autoFireWallCheck)
				if part then
					wantFire = true
					break
				end
			end
		end

		if not wantAds and state.autoAds and (state.inputMode == "Background Safe (ไม่แย่งโฟกัส)" or hasMouse2) and focused and holdingGun and activePart ~= nil then
			wantAds = true
		end

		if wantFire then
			if not firing then
				firing = true
				firingSince = os.clock()
			end
			local delaySec = if state.autoBot and botWantsFire then 0 else (tonumber(state.autoFireDelay) or 0)
			if os.clock() - firingSince >= delaySec then
				setTrigger(true)
			end
		else
			firing = false
			setTrigger(false)
		end
		setAds(wantAds)

		-- Sprint & Custom WalkSpeed control (applied after VoxelMovement Input+1)
		local moving = myHum.MoveDirection.Magnitude > 0.1
		local wantSprint = false
		if state.alwaysSprint or (state.autoBot and state.botAutoSprint) then
			wantSprint = true
		elseif state.autoLobbyTeam then
			wantSprint = botWantsSprint and moving
		elseif state.autoSprintOnly and focused and moving then
			wantSprint = true
		end
		setSprintKey(wantSprint)
		if state.customSprintSpeed and not myHum.Sit then
			local targetSpd = math.clamp(tonumber(state.sprintSpeedValue) or 30, 25, 45)
			if myHum.WalkSpeed < targetSpd then
				myHum.WalkSpeed = targetSpd
			end
		end
	end)

	-- ============================================================
	--  RenderStep 2: ESP + Hitbox Expander + Path Debug + 2D Radar + World Visuals
	-- ============================================================
	local lastWorldCleanAt = 0
	maid:BindRenderStep("NewsoyesVoxelEsp", Enum.RenderPriority.Camera.Value + 11, function()
		local cam = workspace.CurrentCamera
		local localChar = LocalPlayer.Character
		local localRoot = localChar and localChar:FindFirstChild("HumanoidRootPart")
		local viewport = if cam then cam.ViewportSize else Vector2.zero
		local now = os.clock()
		local maxDist = tonumber(state.espMaxDistance) or 1500
		local targets = collectTargets(true, true)
		local seenKeys: { [any]: boolean } = {}
		local visibleCount = 0
		local botVisibleCount = 0
		local activeHitboxes: { [BasePart]: boolean } = {}

		-- Radar setup
		local showRadar = state.radarEnabled and cam ~= nil and localRoot ~= nil
		local rSize = tonumber(state.radarSize) or 90
		local rRange = tonumber(state.radarRange) or 300
		local rCenter = Vector2.new(rSize + 22, rSize + 74)
		radarBg.Visible = showRadar
		radarBorder.Visible = showRadar
		radarCrossH.Visible = showRadar
		radarCrossV.Visible = showRadar
		radarSelf.Visible = showRadar
		if showRadar then
			radarBg.Position = rCenter; radarBg.Radius = rSize
			radarBorder.Position = rCenter; radarBorder.Radius = rSize
			radarCrossH.From = Vector2.new(rCenter.X - rSize, rCenter.Y); radarCrossH.To = Vector2.new(rCenter.X + rSize, rCenter.Y)
			radarCrossV.From = Vector2.new(rCenter.X, rCenter.Y - rSize); radarCrossV.To = Vector2.new(rCenter.X, rCenter.Y + rSize)
			radarSelf.Position = rCenter
		end
		local radarIdx = 0
		local camFwd = if cam then Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) else Vector3.new(0, 0, -1)
		if camFwd.Magnitude > 1e-4 then
			camFwd = camFwd.Unit
		else
			camFwd = Vector3.new(0, 0, -1)
		end
		local camRight = Vector3.new(-camFwd.Z, 0, camFwd.X)

		for _, info in ipairs(targets) do
			seenKeys[info.key] = true
			local enemy = isTargetEnemy(info)

			-- Optional Hitbox Expander (Client-side)
			if state.hitboxEnabled and enemy and not info.shielded then
				local targetPart = info.model:FindFirstChild(state.hitboxPart) or info.head or info.root
				if targetPart and targetPart:IsA("BasePart") then
					activeHitboxes[targetPart] = true
					if not hitboxBackups[targetPart] then
						hitboxBackups[targetPart] = {
							size = targetPart.Size,
							trans = targetPart.Transparency,
							collide = targetPart.CanCollide,
							massless = targetPart.Massless,
						}
					end
					local sz = math.clamp(tonumber(state.hitboxSize) or 4.5, 2, 10)
					pcall(function()
						targetPart.Size = Vector3.new(sz, sz, sz)
						targetPart.Transparency = math.clamp(tonumber(state.hitboxTransparency) or 0.7, 0, 1)
						targetPart.CanCollide = false
						targetPart.Massless = true
					end)
				end
			end

			-- Radar dot
			if showRadar and localRoot and radarIdx < MAX_RADAR_DOTS then
				local rel = info.root.Position - (localRoot :: BasePart).Position
				local rx = rel:Dot(camRight) / rRange
				local ry = -rel:Dot(camFwd) / rRange
				local mag = math.sqrt(rx * rx + ry * ry)
				if mag > 0.94 then
					rx /= mag / 0.94
					ry /= mag / 0.94
				end
				radarIdx += 1
				local dot = radarDots[radarIdx]
				dot.Position = Vector2.new(rCenter.X + rx * rSize, rCenter.Y + ry * rSize)
				dot.Color = if enemy
					then (if info.isBot then Color3.fromRGB(255, 165, 45) else Color3.fromRGB(255, 65, 80))
					elseif info.team ~= nil then Color3.fromRGB(70, 185, 255)
					else Color3.fromRGB(190, 190, 190)
				dot.Radius = if info.isBot then 2.6 else 3.4
				dot.Visible = true
			end

			-- ESP rendering
			local allowEsp = state.espEnabled and cam ~= nil and localRoot ~= nil
			if info.isBot and not state.espBots then
				allowEsp = false
			end
			if not info.isBot and not state.espPlayers then
				allowEsp = false
			end
			if allowEsp and state.espTeamCheck and not enemy and info.team ~= nil then
				allowEsp = false
			end
			local dist = if localRoot then (info.root.Position - (localRoot :: BasePart).Position).Magnitude else math.huge
			if dist > maxDist then
				allowEsp = false
			end

			local s = getEsp(info.key)
			if not s then
				continue
			end
			s.lastSeen = now
			if not allowEsp or not cam then
				hideEsp(s)
				continue
			end

			local color = if enemy
				then (if info.isBot then Color3.fromRGB(255, 175, 50) else Color3.fromRGB(255, 80, 95))
				elseif info.team ~= nil then Color3.fromRGB(80, 190, 255)
				else Color3.fromRGB(205, 205, 205)

			-- Chams Highlight under gethui
			if state.espChams then
				if not s.chams or s.chams.Parent == nil then
					local hl = Instance.new("Highlight")
					hl.FillTransparency = 0.62
					hl.OutlineTransparency = 0
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					pcall(function()
						hl.Parent = chamsParent()
					end)
					s.chams = hl
				end
				local hl = s.chams :: Highlight
				hl.Adornee = info.model
				hl.FillColor = color
				hl.OutlineColor = color
				hl.Enabled = true
			elseif s.chams then
				s.chams.Enabled = false
			end

			local point, onScreen = cam:WorldToViewportPoint(info.root.Position)
			if not onScreen or point.Z <= 0 then
				local ch = s.chams
				hideEsp(s)
				if ch and state.espChams then
					ch.Enabled = true
				end
				continue
			end

			local topPos = if info.head then info.head.Position + Vector3.new(0, 0.7, 0) else info.root.Position + Vector3.new(0, 2.5, 0)
			local top = cam:WorldToViewportPoint(topPos)
			local bottom = cam:WorldToViewportPoint(info.root.Position - Vector3.new(0, 3, 0))
			local height = math.max(12, math.abs(bottom.Y - top.Y))
			local width = height * 0.55
			local left = point.X - width / 2
			visibleCount += 1
			if info.isBot then
				botVisibleCount += 1
			end

			s.box.Visible = state.espBox
			if state.espBox then
				s.box.Position = Vector2.new(left, top.Y)
				s.box.Size = Vector2.new(width, height)
				s.box.Color = color
			end

			s.name.Visible = state.espName
			if state.espName then
				local label = info.name
				if info.isBot then
					label = "[BOT] " .. label
				end
				if info.inVehicle then
					label = label .. " [VEH]"
				end
				if state.espShowShield and info.shielded then
					label = label .. " [SHIELD]"
				end
				s.name.Text = label
				s.name.Position = Vector2.new(point.X, top.Y - 16)
				s.name.Color = color
			end

			s.dist.Visible = state.espDistance or state.espWeapon
			if s.dist.Visible then
				local parts = {}
				if state.espDistance then
					table.insert(parts, string.format("%dm", math.floor(dist)))
				end
				if state.espWeapon and info.weaponName ~= "-" and not info.isBot then
					table.insert(parts, info.weaponName)
				end
				s.dist.Text = table.concat(parts, " • ")
				s.dist.Position = Vector2.new(point.X, bottom.Y + 2)
				s.dist.Color = Color3.fromRGB(235, 235, 235)
			end

			local showHp = state.espHealth and not info.isBot
			s.hpBack.Visible = showHp
			s.hp.Visible = showHp
			if showHp then
				local frac = math.clamp(info.hp / info.maxHp, 0, 1)
				local x = left - 5
				s.hpBack.From = Vector2.new(x, top.Y + height)
				s.hpBack.To = Vector2.new(x, top.Y)
				s.hp.From = Vector2.new(x, top.Y + height)
				s.hp.To = Vector2.new(x, top.Y + height * (1 - frac))
				s.hp.Color = Color3.fromRGB(255, 60, 60):Lerp(Color3.fromRGB(60, 255, 90), frac)
			end

			s.tracer.Visible = state.espTracer
			if state.espTracer then
				s.tracer.From = Vector2.new(viewport.X / 2, viewport.Y)
				s.tracer.To = Vector2.new(point.X, bottom.Y)
				s.tracer.Color = color
			end

			for i, bone in ipairs(R15_BONES) do
				local line = s.bones[i]
				local a = info.model:FindFirstChild(bone[1])
				local b = info.model:FindFirstChild(bone[2])
				if state.espSkeleton and a and b and a:IsA("BasePart") and b:IsA("BasePart") then
					local pa, ona = cam:WorldToViewportPoint(a.Position)
					local pb, onb = cam:WorldToViewportPoint(b.Position)
					if ona and onb and pa.Z > 0 and pb.Z > 0 then
						line.From = Vector2.new(pa.X, pa.Y)
						line.To = Vector2.new(pb.X, pb.Y)
						line.Color = color
						line.Visible = true
					else
						line.Visible = false
					end
				else
					line.Visible = false
				end
			end
		end

		-- Hide unused radar dots
		for i = radarIdx + 1, MAX_RADAR_DOTS do
			radarDots[i].Visible = false
		end

		-- Clean stale ESP & restored hitboxes
		for key in pairs(espMap) do
			if not seenKeys[key] then
				destroyEspKey(key)
			end
		end
		for part in pairs(hitboxBackups) do
			if not activeHitboxes[part] then
				restoreHitboxPart(part)
			end
		end

		-- AI Debug Path overlay
		local pathDrawn = 0
		if state.botDebugPath and (state.autoBot or state.autoLobbyTeam) and cam and #currentWaypoints > 1 then
			for i = 1, math.min(#currentWaypoints - 1, MAX_PATH_LINES) do
				local pa, ona = cam:WorldToViewportPoint(currentWaypoints[i] + Vector3.new(0, 1.5, 0))
				local pb, onb = cam:WorldToViewportPoint(currentWaypoints[i + 1] + Vector3.new(0, 1.5, 0))
				if ona and onb and pa.Z > 0 and pb.Z > 0 then
					pathDrawn += 1
					local ln = pathLines[pathDrawn]
					ln.From = Vector2.new(pa.X, pa.Y)
					ln.To = Vector2.new(pb.X, pb.Y)
					ln.Visible = true
				end
			end
		end
		for i = pathDrawn + 1, MAX_PATH_LINES do
			pathLines[i].Visible = false
		end

		-- World ESP (Vehicles & EmplacementGuns)
		local activeWorld: { [Instance]: boolean } = {}
		if state.worldEsp and cam and localRoot then
			for _, pair in ipairs({
				{ folder = workspace:FindFirstChild("VehicleHulls"), tag = "VEH", color = Color3.fromRGB(255, 220, 75) },
				{ folder = workspace:FindFirstChild("EmplacementGuns"), tag = "TURRET", color = Color3.fromRGB(255, 130, 230) },
			}) do
				if pair.folder then
					for _, inst in ipairs(pair.folder:GetChildren()) do
						local part = if inst:IsA("BasePart") then inst else inst:FindFirstChildWhichIsA("BasePart")
						if part and isFiniteVector(part.Position) and part.Position.Y < 5000 then
							local d = (part.Position - (localRoot :: BasePart).Position).Magnitude
							if d <= 1800 then
								local sp, on = cam:WorldToViewportPoint(part.Position + Vector3.new(0, 4, 0))
								if on and sp.Z > 0 then
									activeWorld[inst] = true
									local lbl = worldEspLabels[inst]
									if not lbl then
										lbl = maid:AddDrawing("Text", { Size = 12, Center = true, Outline = true, Visible = false })
										worldEspLabels[inst] = lbl
									end
									if lbl then
										lbl.Text = string.format("[%s] %s %dm", pair.tag, inst.Name, math.floor(d))
										lbl.Position = Vector2.new(sp.X, sp.Y)
										lbl.Color = pair.color
										lbl.Visible = true
									end
								end
							end
						end
					end
				end
			end
		end
		for inst, lbl in pairs(worldEspLabels) do
			if not activeWorld[inst] then
				lbl.Visible = false
				if inst.Parent == nil then
					pcall(function()
						maid:RemoveDrawing(lbl)
					end)
					worldEspLabels[inst] = nil
				end
			end
		end

		-- Periodic World QOL + Status HUD updates (throttled to ~3 Hz)
		if now - lastWorldCleanAt > 0.32 then
			lastWorldCleanAt = now
			if state.hideSmoke then
				local smoke = workspace:FindFirstChild("VoxelSmoke")
				if smoke then
					for _, d in ipairs(smoke:GetDescendants()) do
						if d:IsA("BasePart") then
							pcall(function()
								d.LocalTransparencyModifier = 1
							end)
						elseif d:IsA("ParticleEmitter") then
							pcall(function()
								d.Enabled = false
							end)
						end
					end
				end
			end
			if state.cleanHud then
				local pg = LocalPlayer:FindFirstChild("PlayerGui")
				if pg then
					for _, name in ipairs(CLEAN_GUI_NAMES) do
						local gui = pg:FindFirstChild(name)
						if gui and gui:IsA("ScreenGui") and gui.Enabled then
							pcall(function()
								gui.Enabled = false
							end)
						end
					end
				end
			end
		end

		if now - lastStatusAt > 0.3 then
			lastStatusAt = now
			local myTeam = getMyTeam() or "LOBBY"
			local tool = localChar and localChar:FindFirstChildOfClass("Tool")
			local ammoText = if tool and tool:GetAttribute("Ammo") ~= nil then tostring(tool:GetAttribute("Ammo")) .. "/" .. tostring(tool:GetAttribute("MagSize") or "?") else "-"
			local targetText = if lockedTarget then (lockedTarget.name .. (if lockedTarget.isBot then " [BOT]" else "")) else "ไม่มี"
			local mapName = tostring(gameFolder and gameFolder:GetAttribute("Map") or "?")
			local modeName = tostring(gameFolder and gameFolder:GetAttribute("GameMode") or "?")
			local redsScore = tostring(domConfig and domConfig:GetAttribute("Reds") or 0)
			local bluesScore = tostring(domConfig and domConfig:GetAttribute("Blues") or 0)
			local redsN, bluesN = getLobbyTeamCounts()

			pcall(function()
				safeIdentity()
				statusParagraph:SetDesc(string.format(
					"ทีม: %s | ปืน: %s (%s) | เป้า: %s\nAim: %s | Fire: %s | ADS: %s | Recoil: %s",
					myTeam,
					if tool then tool.Name else "-",
					ammoText,
					targetText,
					if state.aimEnabled then "ON" else "OFF",
					if state.autoFire then "ON" else "OFF",
					if state.autoAds then "ON" else "OFF",
					if state.noRecoil then "ON" else "OFF"
				))
				botStatusParagraph:SetDesc(string.format(
					"Lobby Team: %s\nAuto-Bot: %s\nทีมปัจจุบัน: Reds %d vs Blues %d",
					lobbyStatusText,
					botStatusText,
					redsN,
					bluesN
				))
				espStatusParagraph:SetDesc(string.format(
					"แสดงผล %d เป้า (บอท %d) | ระยะสูงสุด %d studs | เรดาร์: %s",
					visibleCount,
					botVisibleCount,
					maxDist,
					if state.radarEnabled then "ON" else "OFF"
				))
				matchStatusParagraph:SetDesc(string.format(
					"แมพ: %s | โหมด: %s%s\nสกอร์: Reds %s - %s Blues\nHitConfirm เซสชันนี้: %d ครั้ง (รวม %.0f dmg) | ล่าสุด: %s",
					mapName,
					string.upper(modeName),
					if isGunGameFfa() then " [FFA]" else "",
					redsScore,
					bluesScore,
					hitCount,
					hitDamageTotal,
					lastHitText
				))
				overlay.SetSubtitle(if isInLobby()
					then ("Voxel Wars  •  LOBBY | " .. lobbyOverlayText)
					else ("Voxel Wars  •  " .. myTeam .. " | " .. (if state.autoBot then botOverlayText else ("Target: " .. (if lockedTarget then lockedTarget.name else "None")))))
			end)
		end
	end)

	-- Shared Universal Footer Tabs (Movement / Visuals / Server / Config / Settings / Switch Game)
	local _engine = ctx.UniversalFeatures.AttachEngine(maid, state)

	-- Debug / Live Verification Handle (cleaned up on Destroy)
	local genv = getgenv()
	genv.__VoxelWarsDebug = {
		state = state,
		getStatus = function()
			return {
				inLobby = isInLobby(),
				team = getMyTeam(),
				lock = lockedTarget and lockedTarget.name or nil,
				lockIsBot = lockedTarget and lockedTarget.isBot or false,
				lockPart = lockedPart and lockedPart.Name or nil,
				firing = activeLuaFireTool ~= nil or firePressed,
				ads = activeLuaAdsTool ~= nil or adsPressed,
				sprinting = (cachedMovement and cachedMovement.state and cachedMovement.state.sprinting == true) or (cachedMovement and cachedMovement.autoSprint == true) or shiftPressed,
				botStatus = botStatusText,
				lobbyStatus = lobbyStatusText,
				waypoints = #currentWaypoints,
				hitCount = hitCount,
				hitDamageTotal = hitDamageTotal,
				lastHit = lastHitText,
			}
		end,
		pickTeam = firePickTeam,
		walkToTeam = function(t: string)
			manualWalkTeam = t
		end,
		stopWalk = function()
			manualWalkTeam = nil
			state.autoBot = false
			stopCharacterMove()
		end,
		panic = panic,
		getTargets = function()
			local res = {}
			for _, info in ipairs(collectTargets(true, true)) do
				table.insert(res, { name = info.name, team = info.team, isBot = info.isBot, enemy = isTargetEnemy(info), shielded = info.shielded, hp = info.hp })
			end
			return res
		end,
	}
	maid:Add(function()
		genv.__VoxelWarsDebug = nil
	end)

	ctx.UniversalFeatures.BuildSharedFooterTabs(
		ctx,
		Window,
		entry.id,
		activeProfile,
		function(name)
			activeProfile = name
		end,
		function()
			return state
		end,
		function(profile)
			ctx.LaunchGame(entry.id, profile)
		end,
		{ overlay = overlay, defaults = defaults }
	)

	pcall(function()
		Window:SelectTab(1)
	end)
	Config.ArmTeleportQueue(entry.id)
	WindUI:Notify({
		Title = "Newsoyes Hub  •  Voxel Wars v" .. entry.version,
		Content = "พร้อมใช้งานแล้ว! PANIC: " .. tostring(state.panicKey) .. " | Bot: " .. tostring(state.botToggleKey) .. " | Lobby: " .. tostring(state.lobbyToggleKey),
		Icon = "crosshair",
		Duration = 4,
	})
end

return VoxelWars
