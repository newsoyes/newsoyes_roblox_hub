-- ============================================================
--  Newsoyes Hub | Hood Rivals
--  Team: Newsoyes
--  Universe: 10648640958 | Place: 77463332823746
-- ============================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local HoodRivals = {}

local AIM_PARTS = { "HeadHitbox", "Head", "UpperTorso", "HumanoidRootPart" }
local AIM_MODES = { "Hold Right Mouse", "Always On", "While Firing" }
local HITBOX_PARTS = { "HeadHitbox", "Head", "HumanoidRootPart" }
local QUEUE_MODES = { "1v1", "Ranked 1v1", "2v2", "3v3", "Royale" }

local function parseQueueArgs(mode: string): (string, string)
	if mode == "Ranked 1v1" then
		return "1v1", "Ranked"
	end
	return mode, "Casual"
end

local WEAPON_TIERS: { [string]: number } = {
	Raygun = 100,
	RPG = 95,
	M249SAW = 90,
	[".50Caliber"] = 88,
	R700 = 85,
	["AR-DRUM"] = 82,
	ASVALD = 80,
	ASVAL = 78,
	[".300BLKRifle"] = 75,
	AK74U = 72,
	AR15Binary = 70,
	ARP = 68,
	["223Rifle"] = 65,
	Deagle = 60,
	FNEXT = 55,
	Roni = 52,
	PumpShotgun = 50,
	Sawedoff = 48,
	Magnum = 45,
	Glock20Auto = 42,
	BabyARP = 40,
	P320 = 35,
	Glock = 30,
	Killtec = 25,
	Medkit = 20,
}

local function getWeaponTier(name: string): number
	return WEAPON_TIERS[name] or 10
end

local function getBestOwnedWeaponTier(): number
	local best = 0
	local lp = LocalPlayer
	if lp.Character then
		for _, c in ipairs(lp.Character:GetChildren()) do
			if c:IsA("Tool") then
				best = math.max(best, getWeaponTier(c.Name))
			end
		end
	end
	local bp = lp:FindFirstChild("Backpack")
	if bp then
		for _, c in ipairs(bp:GetChildren()) do
			if c:IsA("Tool") then
				best = math.max(best, getWeaponTier(c.Name))
			end
		end
	end
	return best
end

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		-- Combat
		aimbot = false,
		aimMode = "Hold Right Mouse",
		aimPart = "HeadHitbox",
		aimSmooth = 4,
		aimFov = 140,
		showFov = true,
		wallCheck = true,
		teamCheck = true,
		targetNpcs = true,
		-- Weapon
		noRecoil = false,
		noSpread = false,
		infAmmo = false,
		autoReload = false,
		triggerbot = false,
		rapidFire = false,
		-- Movement
		walkSpeedEnabled = false,
		walkSpeed = 24,
		jumpPowerEnabled = false,
		jumpPower = 55,
		infJump = false,
		spinbot = false,
		spinSpeed = 25,
		-- Hitbox
		hitboxExpand = false,
		hitboxPart = "HeadHitbox",
		hitboxSize = 6,
		hitboxTransparency = 0.65,
		-- Visuals
		espEnabled = false,
		espBoxes = true,
		espNames = true,
		espHealth = true,
		espTracers = false,
		espCrosshair = false,
		espNpcs = false,
		espMaxDist = 1000,
		chamsEnabled = false,
		-- Lobby / Utility
		queueMode = "1v1",
		autoQueue = false,
		autoRespawn = false,
		autoCollect = false,
		autoOpenCases = false,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

local function isEnemyPlayer(plr: Player, teamCheck: boolean): boolean
	if plr == LocalPlayer then
		return false
	end
	if teamCheck and LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team then
		return false
	end
	return true
end

local function isAliveCharacter(char: Model?): boolean
	if not char then
		return false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function getTargetPart(char: Model, partName: string): BasePart?
	local p = char:FindFirstChild(partName)
	if p and p:IsA("BasePart") then
		return p
	end
	local head = char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function hasLineOfSight(origin: Vector3, targetPart: BasePart, targetChar: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { targetChar }
	if LocalPlayer.Character then
		table.insert(exclude, LocalPlayer.Character)
	end
	params.FilterDescendantsInstances = exclude
	local dir = targetPart.Position - origin
	local result = Workspace:Raycast(origin, dir, params)
	return result == nil
end

local function getEquippedTool(): Tool?
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			return child
		end
	end
	return nil
end

function HoodRivals.Init(ctx: any)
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

	local toggleKeyCode = (Enum.KeyCode :: any)[g.toggleKey or "RightControl"] or Enum.KeyCode.RightControl

	local Window = WindUI:CreateWindow({
		Title = "Newsoyes Hub  •  Hood Rivals",
		Author = "Team Newsoyes",
		Icon = "crosshair",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(620, 445),
		MinSize = Vector2.new(500, 350),
		MaxSize = Vector2.new(880, 620),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 165,
		HideSearchBar = true,
		ScrollBarEnabled = false,
		ToggleKey = toggleKeyCode,
		Topbar = { Height = 48, ButtonsType = "Mac" },
		User = { Enabled = true, Anonymous = false },
	})

	if ctx.OnWindowCreated then
		ctx.OnWindowCreated(Window)
	end

	-- ============================================================
	--  Combat Tab
	-- ============================================================
	local CombatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })
	CombatTab:Section({ Title = "Aimbot" })

	CombatTab:Toggle({
		Title = "Enable Aimbot",
		Value = state.aimbot,
		Callback = function(v: boolean)
			state.aimbot = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "Activation Mode",
		Values = AIM_MODES,
		Value = state.aimMode,
		Callback = function(v: string)
			state.aimMode = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "Aim Part",
		Values = AIM_PARTS,
		Value = state.aimPart,
		Callback = function(v: string)
			state.aimPart = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "Smoothing",
		Step = 1,
		Value = { Min = 1, Max = 20, Default = state.aimSmooth },
		Callback = function(v: number)
			state.aimSmooth = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "FOV Radius",
		Step = 5,
		Value = { Min = 30, Max = 500, Default = state.aimFov },
		Callback = function(v: number)
			state.aimFov = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Show FOV Circle",
		Value = state.showFov,
		Callback = function(v: boolean)
			state.showFov = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Wall Check",
		Value = state.wallCheck,
		Callback = function(v: boolean)
			state.wallCheck = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Team Check",
		Value = state.teamCheck,
		Callback = function(v: boolean)
			state.teamCheck = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Target GunRange NPCs",
		Value = state.targetNpcs,
		Callback = function(v: boolean)
			state.targetNpcs = v
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "Weapon & Hitbox" })

	CombatTab:Toggle({
		Title = "No Recoil",
		Desc = "Zeroes Weapon_Module recoil & camera offset",
		Value = state.noRecoil,
		Callback = function(v: boolean)
			state.noRecoil = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Auto Reload",
		Desc = "Automatically reloads when clip reaches 0",
		Value = state.autoReload,
		Callback = function(v: boolean)
			state.autoReload = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Triggerbot",
		Desc = "Auto-clicks when crosshair aims at an enemy",
		Value = state.triggerbot,
		Callback = function(v: boolean)
			state.triggerbot = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Rapid Fire",
		Desc = "Reduces weapon fire-rate cooldown",
		Value = state.rapidFire,
		Callback = function(v: boolean)
			state.rapidFire = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "No Spread",
		Desc = "Zeroes weapon spread for laser accuracy",
		Value = state.noSpread,
		Callback = function(v: boolean)
			state.noSpread = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Infinite Ammo (Clip)",
		Desc = "Locks clip ammo to max capacity",
		Value = state.infAmmo,
		Callback = function(v: boolean)
			state.infAmmo = v
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "Movement & Anti-Aim" })

	CombatTab:Toggle({
		Title = "Custom WalkSpeed",
		Value = state.walkSpeedEnabled,
		Callback = function(v: boolean)
			state.walkSpeedEnabled = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "WalkSpeed",
		Step = 1,
		Value = { Min = 16, Max = 100, Default = state.walkSpeed },
		Callback = function(v: number)
			state.walkSpeed = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Custom JumpPower",
		Value = state.jumpPowerEnabled,
		Callback = function(v: boolean)
			state.jumpPowerEnabled = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "JumpPower",
		Step = 1,
		Value = { Min = 50, Max = 150, Default = state.jumpPower },
		Callback = function(v: number)
			state.jumpPower = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Infinite Jump",
		Value = state.infJump,
		Callback = function(v: boolean)
			state.infJump = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Spinbot",
		Value = state.spinbot,
		Callback = function(v: boolean)
			state.spinbot = v
			autoSave()
		end,
	})

	local originalHitboxSizes: { [BasePart]: { Size: Vector3, Transparency: number } } = {}
	local function restoreHitboxes()
		for part, orig in pairs(originalHitboxSizes) do
			if part and part.Parent then
				pcall(function()
					part.Size = orig.Size
					part.Transparency = orig.Transparency
					part.CanCollide = false
				end)
			end
		end
		table.clear(originalHitboxSizes)
	end

	CombatTab:Toggle({
		Title = "Hitbox Expander",
		Value = state.hitboxExpand,
		Callback = function(v: boolean)
			state.hitboxExpand = v
			if not v then
				restoreHitboxes()
			end
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "Hitbox Part",
		Values = HITBOX_PARTS,
		Value = state.hitboxPart,
		Callback = function(v: string)
			restoreHitboxes()
			state.hitboxPart = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "Hitbox Size",
		Step = 0.5,
		Value = { Min = 2, Max = 20, Default = state.hitboxSize },
		Callback = function(v: number)
			state.hitboxSize = v
			autoSave()
		end,
	})

	-- ============================================================
	--  Visuals (ESP) Tab
	-- ============================================================
	local VisualsTab = Window:Tab({ Title = "Visuals", Icon = "eye" })
	VisualsTab:Section({ Title = "Player ESP" })

	VisualsTab:Toggle({
		Title = "Enable ESP",
		Value = state.espEnabled,
		Callback = function(v: boolean)
			state.espEnabled = v
			autoSave()
		end,
	})

	VisualsTab:Toggle({
		Title = "Boxes",
		Value = state.espBoxes,
		Callback = function(v: boolean)
			state.espBoxes = v
			autoSave()
		end,
	})

	VisualsTab:Toggle({
		Title = "Names & Distance",
		Value = state.espNames,
		Callback = function(v: boolean)
			state.espNames = v
			autoSave()
		end,
	})

	VisualsTab:Toggle({
		Title = "Health Bar",
		Value = state.espHealth,
		Callback = function(v: boolean)
			state.espHealth = v
			autoSave()
		end,
	})

	VisualsTab:Toggle({
		Title = "Tracers",
		Value = state.espTracers,
		Callback = function(v: boolean)
			state.espTracers = v
			autoSave()
		end,
	})

	VisualsTab:Toggle({
		Title = "Center Crosshair",
		Value = state.espCrosshair,
		Callback = function(v: boolean)
			state.espCrosshair = v
			autoSave()
		end,
	})

	VisualsTab:Toggle({
		Title = "Show GunRange NPCs",
		Value = state.espNpcs,
		Callback = function(v: boolean)
			state.espNpcs = v
			autoSave()
		end,
	})

	VisualsTab:Slider({
		Title = "Max Distance",
		Step = 50,
		Value = { Min = 100, Max = 2500, Default = state.espMaxDist },
		Callback = function(v: number)
			state.espMaxDist = v
			autoSave()
		end,
	})

	local chamsHighlights: { [Model]: Highlight } = {}
	local function clearChams()
		for _, hl in pairs(chamsHighlights) do
			if hl and hl.Parent then
				hl:Destroy()
			end
		end
		table.clear(chamsHighlights)
	end

	VisualsTab:Toggle({
		Title = "Player Chams (Highlight)",
		Value = state.chamsEnabled,
		Callback = function(v: boolean)
			state.chamsEnabled = v
			if not v then
				clearChams()
			end
			autoSave()
		end,
	})

	-- ============================================================
	--  Lobby & Utility Tab
	-- ============================================================
	local UtilityTab = Window:Tab({ Title = "Lobby & Utility", Icon = "compass" })
	UtilityTab:Section({ Title = "Matchmaking & Pads" })

	UtilityTab:Dropdown({
		Title = "Queue / Pad Mode",
		Values = QUEUE_MODES,
		Value = state.queueMode,
		Callback = function(v: string)
			state.queueMode = v
			autoSave()
		end,
	})

	UtilityTab:Button({
		Title = "Join Queue (Remote)",
		Callback = function()
			local mm = ReplicatedStorage:FindFirstChild("MatchmakingRemotes")
			local join = mm and mm:FindFirstChild("JoinQueue")
			if join and join:IsA("RemoteFunction") then
				local gm, qt = parseQueueArgs(state.queueMode)
				task.spawn(function()
					pcall(function()
						join:InvokeServer(gm, qt)
					end)
				end)
			end
		end,
	})

	UtilityTab:Button({
		Title = "Leave Queue (Remote)",
		Callback = function()
			local mm = ReplicatedStorage:FindFirstChild("MatchmakingRemotes")
			local leave = mm and mm:FindFirstChild("LeaveQueue")
			if leave and leave:IsA("RemoteFunction") then
				task.spawn(function()
					pcall(function()
						leave:InvokeServer()
					end)
				end)
			end
		end,
	})

	UtilityTab:Toggle({
		Title = "Auto Queue Loop",
		Desc = "Automatically joins selected queue mode",
		Value = state.autoQueue,
		Callback = function(v: boolean)
			state.autoQueue = v
			autoSave()
		end,
	})

	UtilityTab:Button({
		Title = "Teleport to Selected Pad",
		Callback = function()
			local pads = Workspace:FindFirstChild("PadStations")
			local char = LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if pads and hrp then
				local pad = pads:FindFirstChild(state.queueMode)
				if pad then
					local targetPart = if pad:IsA("Model") then (pad.PrimaryPart or pad:FindFirstChildWhichIsA("BasePart", true)) else pad
					if targetPart and targetPart:IsA("BasePart") then
						hrp.CFrame = targetPart.CFrame + Vector3.new(0, 4, 0)
					end
				end
			end
		end,
	})

	UtilityTab:Section({ Title = "Gun Range & Rewards" })

	UtilityTab:Button({
		Title = "Enter Gun Range",
		Callback = function()
			local gr = Workspace:FindFirstChild("GunRange")
			local tp = gr and gr:FindFirstChild("Teleport")
			local char = LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tp and hrp then
				local part = tp:FindFirstChildWhichIsA("BasePart", true)
				if part then
					hrp.CFrame = part.CFrame + Vector3.new(0, 4, 0)
				end
			end
		end,
	})

	UtilityTab:Button({
		Title = "Leave Gun Range",
		Callback = function()
			local gr = Workspace:FindFirstChild("GunRange")
			local lv = gr and gr:FindFirstChild("Leave")
			local char = LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if lv and hrp then
				local part = lv:FindFirstChildWhichIsA("BasePart", true)
				if part then
					hrp.CFrame = part.CFrame + Vector3.new(0, 4, 0)
				end
			end
		end,
	})

	UtilityTab:Button({
		Title = "Claim Daily Reward",
		Callback = function()
			local dr = ReplicatedStorage:FindFirstChild("DailyRewardsRemote")
			if dr and dr:IsA("RemoteFunction") then
				task.spawn(function()
					pcall(function()
						dr:InvokeServer()
					end)
				end)
			end
		end,
	})

	UtilityTab:Button({
		Title = "Request Respawn",
		Callback = function()
			local rr = ReplicatedStorage:FindFirstChild("RequestRespawn")
			if rr and rr:IsA("RemoteEvent") then
				rr:FireServer()
			end
		end,
	})

	UtilityTab:Toggle({
		Title = "Auto Respawn",
		Desc = "Automatically respawns when health reaches 0",
		Value = state.autoRespawn,
		Callback = function(v: boolean)
			state.autoRespawn = v
			autoSave()
		end,
	})

	UtilityTab:Toggle({
		Title = "Auto Collect Drops / Items",
		Desc = "Auto-collects nearby dropped tools, ammo & prompts",
		Value = state.autoCollect,
		Callback = function(v: boolean)
			state.autoCollect = v
			autoSave()
		end,
	})

	UtilityTab:Toggle({
		Title = "Auto Open Crates / Cases",
		Desc = "Automatically opens owned cases in Lobby",
		Value = state.autoOpenCases,
		Callback = function(v: boolean)
			state.autoOpenCases = v
			autoSave()
		end,
	})

	UtilityTab:Section({ Title = "Script Control" })

	UtilityTab:Button({
		Title = "Unload / Close Script",
		Desc = "Stops all loops, removes ESP/FOV, and closes Hub",
		Callback = function()
			Window:Destroy()
		end,
	})

	-- ============================================================
	--  Universal & Settings
	-- ============================================================
	local ufEngine = UF.AttachEngine(maid, state)
	UF.BuildPlayerAndUtilityTabs(ctx, Window, state, ufEngine, autoSave)
	UF.BuildSharedFooterTabs(ctx, Window, entry.id, activeProfile, function(newProfile: string)
		activeProfile = newProfile
	end, function()
		return state
	end, function(profileName: string)
		if ctx.SwitchProfile then
			ctx.SwitchProfile(profileName)
		end
	end)

	-- ============================================================
	--  Runtime Loops (Drawing FOV, Aimbot, ESP, NoRecoil, Hitbox)
	-- ============================================================
	local hasDrawing = typeof(Drawing) == "table" or typeof(Drawing) == "userdata"
	local fovCircle: any = nil
	local crosshairH: any = nil
	local crosshairV: any = nil
	if hasDrawing then
		pcall(function()
			fovCircle = Drawing.new("Circle")
			fovCircle.Thickness = 1.5
			fovCircle.NumSides = 64
			fovCircle.Filled = false
			fovCircle.Color = Color3.fromRGB(0, 220, 255)
			fovCircle.Transparency = 0.85
			fovCircle.Visible = false

			crosshairH = Drawing.new("Line")
			crosshairH.Thickness = 1.5
			crosshairH.Color = Color3.fromRGB(0, 255, 160)
			crosshairH.Visible = false

			crosshairV = Drawing.new("Line")
			crosshairV.Thickness = 1.5
			crosshairV.Color = Color3.fromRGB(0, 255, 160)
			crosshairV.Visible = false
		end)
	end

	maid:Connect(UserInputService.JumpRequest, function()
		if state.infJump then
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end
	end)

	local espCache: { [Model]: { Box: any, Name: any, HealthBg: any, HealthBar: any } } = {}
	local function removeEspEntry(model: Model)
		local e = espCache[model]
		if e then
			pcall(function()
				e.Box:Remove()
				e.Name:Remove()
				e.HealthBg:Remove()
				e.HealthBar:Remove()
			end)
			espCache[model] = nil
		end
	end

	local function getOrCreateEsp(model: Model)
		if espCache[model] then
			return espCache[model]
		end
		if not hasDrawing then
			return nil
		end
		local ok, entryEsp = pcall(function()
			local box = Drawing.new("Square")
			box.Thickness = 1.5
			box.Filled = false
			box.Transparency = 1
			box.Visible = false

			local name = Drawing.new("Text")
			name.Size = 13
			name.Center = true
			name.Outline = true
			name.Visible = false

			local hBg = Drawing.new("Square")
			hBg.Thickness = 1
			hBg.Filled = true
			hBg.Color = Color3.fromRGB(20, 20, 20)
			hBg.Visible = false

			local hBar = Drawing.new("Square")
			hBar.Thickness = 1
			hBar.Filled = true
			hBar.Visible = false

			return { Box = box, Name = name, HealthBg = hBg, HealthBar = hBar }
		end)
		if ok and entryEsp then
			espCache[model] = entryEsp
			return entryEsp
		end
		return nil
	end

	maid:BindRenderStep("HoodRivalsAimbot", Enum.RenderPriority.Camera.Value + 10, function(dt: number)
		if not state.aimbot then
			return
		end
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end

		local active = false
		if state.aimMode == "Always On" then
			active = true
		elseif state.aimMode == "Hold Right Mouse" then
			active = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		elseif state.aimMode == "While Firing" then
			active = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		end

		if not active then
			return
		end

		local mousePos = UserInputService:GetMouseLocation()
		local bestPart: BasePart? = nil
		local bestDist = state.aimFov
		local candidates: { Model } = {}

		for _, plr in ipairs(Players:GetPlayers()) do
			if isEnemyPlayer(plr, state.teamCheck) and isAliveCharacter(plr.Character) then
				table.insert(candidates, plr.Character :: Model)
			end
		end

		if state.targetNpcs then
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj:IsA("Humanoid") and obj.Health > 0 then
					local model = obj.Parent
					if model and model:IsA("Model") and model ~= LocalPlayer.Character and not Players:GetPlayerFromCharacter(model) then
						table.insert(candidates, model)
					end
				end
			end
		end

		for _, char in ipairs(candidates) do
			local part = getTargetPart(char, state.aimPart)
			if part then
				local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
				if onScreen then
					local dist2D = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
					if dist2D < bestDist then
						if not state.wallCheck or hasLineOfSight(cam.CFrame.Position, part, char) then
							bestDist = dist2D
							bestPart = part
						end
					end
				end
			end
		end

		if bestPart then
			local screenPos = cam:WorldToViewportPoint(bestPart.Position)
			local alpha = math.clamp((dt * 60) / math.max(state.aimSmooth, 1), 0, 1)
			local char = LocalPlayer.Character
			local head = char and char:FindFirstChild("Head") :: BasePart?
			local isFirstPerson = head ~= nil and (cam.CFrame.Position - head.Position).Magnitude < 2.2
			if not isFirstPerson and typeof(mousemoverel) == "function" and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
				local dx = (screenPos.X - mousePos.X) * alpha
				local dy = (screenPos.Y - mousePos.Y) * alpha
				pcall(mousemoverel, dx, dy)
			else
				local targetCF = CFrame.lookAt(cam.CFrame.Position, bestPart.Position)
				cam.CFrame = cam.CFrame:Lerp(targetCF, alpha)
			end
		end
	end)

	local weaponModule = ReplicatedStorage:FindFirstChild("Weapon_Module")
	local gunRemotes = ReplicatedStorage:FindFirstChild("GunRemotes")
	local reloadRemote = gunRemotes and gunRemotes:FindFirstChild("Reload")
	local lastReloadTick = 0
	local lastQueueTick = 0
	local lastCollectTick = 0
	local collectedCooldowns: { [Instance]: number } = {}

	maid:Connect(RunService.RenderStepped, function(dt: number)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end

		local mousePos = UserInputService:GetMouseLocation()
		if fovCircle then
			fovCircle.Position = mousePos
			fovCircle.Radius = state.aimFov
			fovCircle.Visible = state.aimbot and state.showFov
		end

		if crosshairH and crosshairV then
			local vp = cam.ViewportSize
			local cx, cy = vp.X / 2, vp.Y / 2
			crosshairH.From = Vector2.new(cx - 8, cy)
			crosshairH.To = Vector2.new(cx + 8, cy)
			crosshairH.Visible = state.espCrosshair
			crosshairV.From = Vector2.new(cx, cy - 8)
			crosshairV.To = Vector2.new(cx, cy + 8)
			crosshairV.Visible = state.espCrosshair
		end

		-- Movement & Spinbot
		do
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum then
				if state.walkSpeedEnabled then
					hum.WalkSpeed = state.walkSpeed
				end
				if state.jumpPowerEnabled then
					hum.UseJumpPower = true
					hum.JumpPower = state.jumpPower
				end
			end
			if state.spinbot and hrp then
				hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(state.spinSpeed), 0)
			end
		end

		-- Rapid Fire / No Spread / Infinite Ammo
		if state.rapidFire or state.noSpread or state.infAmmo then
			local tool = getEquippedTool()
			local stats = tool and tool:FindFirstChild("Stats")
			if stats then
				if state.rapidFire then
					local fr = stats:FindFirstChild("FireRate")
					if fr and fr:IsA("NumberValue") and fr.Value > 0.03 then
						fr.Value = 0.03
					end
				end
				if state.noSpread then
					for _, key in ipairs({ "Spread", "MaxSpread", "MinSpread", "Recoil" }) do
						local v = stats:FindFirstChild(key)
						if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then
							v.Value = 0
						end
					end
				end
				if state.infAmmo then
					local clip = stats:FindFirstChild("ClipSize")
					if clip and clip:IsA("IntValue") then
						local orig = clip:FindFirstChild("Original")
						local maxVal = if orig and orig:IsA("IntValue") then orig.Value else 999
						if clip.Value < maxVal then
							clip.Value = maxVal
						end
					end
				end
			end
		end

		-- Auto Queue Loop
		if state.autoQueue and (os.clock() - lastQueueTick) > 4.0 then
			lastQueueTick = os.clock()
			local mm = ReplicatedStorage:FindFirstChild("MatchmakingRemotes")
			local join = mm and mm:FindFirstChild("JoinQueue")
			if join and join:IsA("RemoteFunction") then
				local gm, qt = parseQueueArgs(state.queueMode)
				task.spawn(function()
					pcall(function()
						join:InvokeServer(gm, qt)
					end)
				end)
			end
		end

		-- Auto Collect Drops / Items & Armor & Auto Open Cases (throttled 1.5s)
		if (state.autoCollect or state.autoOpenCases) and (os.clock() - lastCollectTick) > 1.5 then
			lastCollectTick = os.clock()
			if state.autoCollect then
				local char = LocalPlayer.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					local bestTier = getBestOwnedWeaponTier()
					local now = os.clock()
					for _, obj in ipairs(Workspace:GetDescendants()) do
						local lastTouched = collectedCooldowns[obj]
						if not lastTouched or (now - lastTouched) > 5.0 then
							local lowerName = obj.Name:lower()
							local isArmor = lowerName:find("armor") or lowerName:find("shield") or lowerName:find("vest") or lowerName:find("kevlar")
							if obj:IsA("Tool") and obj:FindFirstChild("Handle") and not obj:FindFirstAncestorOfClass("Model") then
								if isArmor or getWeaponTier(obj.Name) > bestTier then
									local handle = obj:FindFirstChild("Handle")
									if handle and handle:IsA("BasePart") and (handle.Position - hrp.Position).Magnitude <= 45 and typeof(firetouchinterest) == "function" then
										collectedCooldowns[obj] = now
										pcall(firetouchinterest, hrp, handle, 0)
										pcall(firetouchinterest, hrp, handle, 1)
									end
								end
							elseif isArmor and obj:IsA("BasePart") and obj:FindFirstChildOfClass("TouchTransmitter") and (obj.Position - hrp.Position).Magnitude <= 45 and typeof(firetouchinterest) == "function" then
								collectedCooldowns[obj] = now
								pcall(firetouchinterest, hrp, obj, 0)
								pcall(firetouchinterest, hrp, obj, 1)
							elseif obj:IsA("ProximityPrompt") and obj.Enabled and obj.Name ~= "SeatPrompt" then
								local parentPart = obj.Parent
								if parentPart and parentPart:IsA("BasePart") and (parentPart.Position - hrp.Position).Magnitude <= 25 then
									if typeof(fireproximityprompt) == "function" then
										collectedCooldowns[obj] = now
										pcall(fireproximityprompt, obj)
									end
								end
							end
						end
					end
				end
			end
			if state.autoOpenCases then
				local dr = ReplicatedStorage:FindFirstChild("DataRemotes")
				local invAction = dr and dr:FindFirstChild("InventoryAction")
				if invAction and invAction:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							invAction:InvokeServer("OpenCase")
						end)
					end)
				end
			end
		end

		-- No Recoil
		if state.noRecoil and weaponModule then
			local recoilVal = weaponModule:FindFirstChild("Recoil")
			local camOff = weaponModule:FindFirstChild("CameraOffset")
			local camOff2 = weaponModule:FindFirstChild("CameraOffset2")
			if recoilVal and recoilVal:IsA("Vector3Value") then
				recoilVal.Value = Vector3.zero
			end
			if camOff and camOff:IsA("Vector3Value") then
				camOff.Value = Vector3.zero
			end
			if camOff2 and camOff2:IsA("Vector3Value") then
				camOff2.Value = Vector3.zero
			end
		end

		-- Auto Reload
		if state.autoReload and reloadRemote and reloadRemote:IsA("RemoteEvent") then
			local tool = getEquippedTool()
			if tool then
				local stats = tool:FindFirstChild("Stats")
				local clip = stats and stats:FindFirstChild("ClipSize")
				if clip and clip:IsA("IntValue") and clip.Value <= 0 and (os.clock() - lastReloadTick) > 0.6 then
					lastReloadTick = os.clock()
					reloadRemote:FireServer()
				end
			end
		end

		-- Auto Respawn
		if state.autoRespawn then
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health <= 0 and (os.clock() - lastReloadTick) > 1.0 then
				lastReloadTick = os.clock()
				local rr = ReplicatedStorage:FindFirstChild("RequestRespawn")
				if rr and rr:IsA("RemoteEvent") then
					rr:FireServer()
				end
			end
		end

		-- Triggerbot
		if state.triggerbot and typeof(mouse1click) == "function" then
			local unitRay = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			if LocalPlayer.Character then
				rayParams.FilterDescendantsInstances = { LocalPlayer.Character }
			end
			local hit = Workspace:Raycast(unitRay.Origin, unitRay.Direction * 800, rayParams)
			if hit and hit.Instance then
				local model = hit.Instance:FindFirstAncestorOfClass("Model")
				if model and isAliveCharacter(model) then
					local plr = Players:GetPlayerFromCharacter(model)
					if (plr and isEnemyPlayer(plr, state.teamCheck)) or (not plr and state.targetNpcs) then
						pcall(mouse1click)
					end
				end
			end
		end

		-- Aimbot handled in BindRenderStep (Camera + 10)

		-- Hitbox Expander
		if state.hitboxExpand then
			for _, plr in ipairs(Players:GetPlayers()) do
				if isEnemyPlayer(plr, state.teamCheck) and isAliveCharacter(plr.Character) then
					local char = plr.Character :: Model
					local part = getTargetPart(char, state.hitboxPart)
					if part then
						if not originalHitboxSizes[part] then
							originalHitboxSizes[part] = { Size = part.Size, Transparency = part.Transparency }
						end
						local sz = state.hitboxSize
						part.Size = Vector3.new(sz, sz, sz)
						part.Transparency = state.hitboxTransparency
						part.CanCollide = false
					end
				end
			end
		end

		-- ESP & Chams
		local activeModels: { [Model]: boolean } = {}
		if state.espEnabled or state.chamsEnabled then
			local targets: { { Model: Model, Label: string, Color: Color3 } } = {}
			for _, plr in ipairs(Players:GetPlayers()) do
				if isEnemyPlayer(plr, state.teamCheck) and isAliveCharacter(plr.Character) then
					table.insert(targets, {
						Model = plr.Character :: Model,
						Label = plr.DisplayName,
						Color = Color3.fromRGB(255, 85, 85),
					})
				end
			end
			if state.espNpcs then
				local gr = Workspace:FindFirstChild("GunRange")
				local npcs = gr and gr:FindFirstChild("Npcs")
				if npcs then
					for _, npc in ipairs(npcs:GetChildren()) do
						if npc:IsA("Model") and isAliveCharacter(npc) then
							table.insert(targets, {
								Model = npc,
								Label = npc.Name .. " [NPC]",
								Color = Color3.fromRGB(255, 200, 60),
							})
						end
					end
				end
			end

			for _, item in ipairs(targets) do
				local char = item.Model
				activeModels[char] = true

				if state.chamsEnabled then
					if not chamsHighlights[char] or not chamsHighlights[char].Parent then
						local hl = Instance.new("Highlight")
						hl.FillColor = item.Color
						hl.OutlineColor = Color3.new(1, 1, 1)
						hl.FillTransparency = 0.55
						hl.OutlineTransparency = 0.1
						hl.Adornee = char
						hl.Parent = char
						chamsHighlights[char] = hl
					end
				end

				if state.espEnabled then
					local esp = getOrCreateEsp(char)
					local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
					local hum = char:FindFirstChildOfClass("Humanoid")
					if esp and hrp and hum then
						local dist = (cam.CFrame.Position - hrp.Position).Magnitude
						local pos, onScreen = cam:WorldToViewportPoint(hrp.Position)
						if onScreen and dist <= state.espMaxDist then
							local topPos = cam:WorldToViewportPoint(hrp.Position + Vector3.new(0, 3, 0))
							local botPos = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3, 0))
							local h = math.max(math.abs(botPos.Y - topPos.Y), 12)
							local w = h * 0.6
							local x = pos.X - w / 2
							local y = topPos.Y

							esp.Box.Size = Vector2.new(w, h)
							esp.Box.Position = Vector2.new(x, y)
							esp.Box.Color = item.Color
							esp.Box.Visible = state.espBoxes

							esp.Name.Text = string.format("%s [%.0fm]", item.Label, dist)
							esp.Name.Position = Vector2.new(pos.X, y - 16)
							esp.Name.Color = item.Color
							esp.Name.Visible = state.espNames

							local hpPct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
							esp.HealthBg.Size = Vector2.new(3, h)
							esp.HealthBg.Position = Vector2.new(x - 6, y)
							esp.HealthBg.Visible = state.espHealth

							esp.HealthBar.Size = Vector2.new(3, h * hpPct)
							esp.HealthBar.Position = Vector2.new(x - 6, y + h * (1 - hpPct))
							esp.HealthBar.Color = Color3.fromRGB(math.floor(255 * (1 - hpPct)), math.floor(255 * hpPct), 60)
							esp.HealthBar.Visible = state.espHealth
						else
							esp.Box.Visible = false
							esp.Name.Visible = false
							esp.HealthBg.Visible = false
							esp.HealthBar.Visible = false
						end
					end
				end
			end
		end

		for model, _ in pairs(espCache) do
			if not activeModels[model] or not state.espEnabled then
				removeEspEntry(model)
			end
		end
	end)

	maid:Add(function()
		if fovCircle then
			pcall(function()
				fovCircle:Remove()
			end)
		end
		if crosshairH then
			pcall(function()
				crosshairH:Remove()
			end)
		end
		if crosshairV then
			pcall(function()
				crosshairV:Remove()
			end)
		end
		for model, _ in pairs(espCache) do
			removeEspEntry(model)
		end
		restoreHitboxes()
		clearChams()
	end)

	Window:OnDestroy(function()
		autoSave(true)
		maid:Destroy()
	end)
end

return HoodRivals
