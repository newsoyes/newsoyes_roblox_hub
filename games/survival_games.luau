-- ============================================================
--  Newsoyes Hub | Survival Games — Flagship v4.0 (Legit & Smart Bot)
--  Team: Newsoyes
--  Universe: 10777148863 | Arena: 113891000465384 | Lobby: 124321724131587
-- ============================================================

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local SurvivalGames = {}

local function restoreIdentity()
	pcall(function()
		if type(setthreadidentity) == "function" then
			setthreadidentity(8)
		end
	end)
end

local function safeRequire(inst: Instance?): any
	if not inst then return nil end
	local ok, mod = pcall(require, inst)
	restoreIdentity()
	return ok and mod or nil
end

local TIER_RANK: { [string]: number } = {
	COMMON = 1,
	UNCOMMON = 2,
	RARE = 3,
	EPIC = 4,
	LEGENDARY = 5,
	MYTHIC = 6,
}

local TIER_COLOR: { [string]: Color3 } = {
	COMMON = Color3.fromRGB(200, 210, 220),
	UNCOMMON = Color3.fromRGB(74, 222, 128),
	RARE = Color3.fromRGB(56, 189, 248),
	EPIC = Color3.fromRGB(192, 132, 252),
	LEGENDARY = Color3.fromRGB(250, 204, 21),
	MYTHIC = Color3.fromRGB(244, 63, 94),
}

local CHEST_KIND_COLOR: { [string]: Color3 } = {
	supply = Color3.fromRGB(244, 63, 94),
	vault = Color3.fromRGB(250, 204, 21),
	cache = Color3.fromRGB(192, 132, 252),
	cornucopia = Color3.fromRGB(251, 146, 60),
	landmark = Color3.fromRGB(56, 189, 248),
	standard = Color3.fromRGB(74, 222, 128),
}

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		-- Hard Sticky Aim Lock & Combat
		aimLock = true,
		aimStickyLock = true,
		aimHoldRmb = true,
		aimToggleKey = "Q",
		aimPart = "Head",
		aimMode = "Instant",
		aimSmooth = 1.0,
		aimFov = 220,
		aimMaxDist = 360,
		aimPrediction = true,
		aimProjSpeed = 165,
		aimVisCheck = false,
		aimTeamCheck = true,
		showFovCircle = true,
		killAura = false,
		killAuraRange = 14,
		autoEquipMelee = true,
		combatStrafe = false,
		autoBowRelease = false,
		autoExecute = true,
		autoBearTrap = false,
		autoSprint = true,
		autoSlide = true,
		autoEat = true,
		autoEatHp = 65,
		retreatWhenEating = true,

		-- Spear-Only Auto-Loot & Human-like Smart Bot
		spearOnlyMode = true,
		autoDropNonSpears = true,
		autoLootChests = true,
		autoLootRange = 18,
		autoPickup = true,
		autoPickupRange = 18,
		autoPickupMinTier = "COMMON",
		autoForageScavenge = true,
		autoBot = false,
		autoBotAvoidTraps = true,
		autoBotPathfinding = true,

		-- ESP & Visuals
		espPlayers = true,
		espBoxes = true,
		espNames = true,
		espHealth = true,
		espWeapon = true,
		espTracers = false,
		espChams = false,
		espTeamCheck = true,
		espMaxDist = 600,
		espChests = true,
		espChestsOnlyClosed = true,
		espChestsMaxDist = 350,
		espPickups = false,
		espPickupsMinTier = "RARE",
		espPickupsMaxDist = 250,
		espTraps = true,
		radarEnabled = true,
		radarSize = 145,
		radarRange = 220,

		-- Lobby & AFK Progression
		autoQueue = true,
		autoOpenCards = true,
		autoUpgradeRole = true,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

function SurvivalGames.Init(ctx: any)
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
		Title = "Newsoyes Hub  •  Survival Games v4.0",
		Author = "Team Newsoyes",
		Icon = "crown",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(650, 475),
		MinSize = Vector2.new(520, 360),
		MaxSize = Vector2.new(920, 650),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 172,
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

	Window:Tag({ Title = "v4.0 LEGIT", Icon = "sparkles", Color = Color3.fromHex("#7C4DFF") })
	Window:Tag({ Title = "ACTIVE", Icon = "activity", Color = Color3.fromHex("#22C55E") })

	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = "4.0.0",
	})
	overlay.SetSubtitle("Survival Games v4.0  •  Team Newsoyes")

	local engine = UF.AttachEngine(maid, state)
	if state.fullbright then engine.ApplyFullbright(true) end
	if state.fpsBoost then engine.ApplyFpsBoost(true) end

	-- ============================================================
	--  Game References & Helpers
	-- ============================================================
	local RemotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	local MatchFolder = ReplicatedStorage:FindFirstChild("Match")
	local PlaceConfig = ReplicatedStorage:FindFirstChild("Place")

	local function getRemote(name: string): Instance?
		if not RemotesFolder then
			RemotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
		end
		return RemotesFolder and RemotesFolder:FindFirstChild(name) or nil
	end

	local function fireRemote(name: string, ...: any)
		local r = getRemote(name)
		if r and (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent")) then
			pcall((r :: any).FireServer, r, ...)
		end
	end

	local function invokeRemote(name: string, ...: any): (boolean, any)
		local r = getRemote(name)
		if r and r:IsA("RemoteFunction") then
			return pcall((r :: any).InvokeServer, r, ...)
		end
		return false, nil
	end

	local ItemsConfig = safeRequire(
		ReplicatedStorage:FindFirstChild("Shared")
			and ReplicatedStorage.Shared:FindFirstChild("Config")
			and ReplicatedStorage.Shared.Config:FindFirstChild("Items")
	)
	local CardsController = safeRequire(
		ReplicatedStorage:FindFirstChild("Client")
			and ReplicatedStorage.Client:FindFirstChild("Controllers")
			and ReplicatedStorage.Client.Controllers:FindFirstChild("CardsController")
	)

	local psClient = LocalPlayer:FindFirstChild("PlayerScripts")
		and LocalPlayer.PlayerScripts:FindFirstChild("Client")
	local InvController = safeRequire(
		psClient and psClient:FindFirstChild("Controllers") and psClient.Controllers:FindFirstChild("InventoryController")
	)
	local StrikesMod = safeRequire(
		psClient and psClient:FindFirstChild("Combat") and psClient.Combat:FindFirstChild("Strikes")
	)
	local HoldsMod = safeRequire(
		psClient and psClient:FindFirstChild("Combat") and psClient.Combat:FindFirstChild("Holds")
	)
	local HandMod = safeRequire(
		psClient and psClient:FindFirstChild("Combat") and psClient.Combat:FindFirstChild("Hand")
	)
	local GadgetsMod = safeRequire(
		psClient and psClient:FindFirstChild("Combat") and psClient.Combat:FindFirstChild("Gadgets")
	)

	local botStatusText = "Idle"

	local function getMyChar(): Model?
		return LocalPlayer.Character
	end

	local function getMyRoot(): BasePart?
		local c = getMyChar()
		return c and (c:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
	end

	local function getMyHum(): Humanoid?
		local c = getMyChar()
		return c and c:FindFirstChildOfClass("Humanoid") or nil
	end

	local function getMyTeam(): any
		local c = getMyChar()
		if c then
			local t = c:GetAttribute("Team")
			if t ~= nil and t ~= 0 then return t end
		end
		return nil
	end

	local function getItemInfo(itemId: string?): (string, string, number)
		if not itemId or itemId == "" then return "", "", 0 end
		local lower = string.lower(itemId)
		local cls = ""
		local cat = ""
		local rank = 1
		if ItemsConfig and type(ItemsConfig.def) == "function" then
			local ok, def = pcall(ItemsConfig.def, itemId)
			restoreIdentity()
			if ok and type(def) == "table" then
				cls = tostring(def.class or "")
				cat = tostring(def.category or "")
				if type(ItemsConfig.tierIndex) == "function" and def.tier then
					local okR, r = pcall(ItemsConfig.tierIndex, def.tier)
					restoreIdentity()
					if okR and type(r) == "number" then rank = r end
				elseif def.tier and TIER_RANK[tostring(def.tier)] then
					rank = TIER_RANK[tostring(def.tier)]
				end
			end
		end
		if string.find(lower, "spear") or string.find(lower, "glaive") then
			cls = "spear"
			cat = "weapon"
		elseif cls == "" then
			if string.find(lower, "sword") or string.find(lower, "blade") then cls = "sword" cat = "weapon"
			elseif string.find(lower, "dagger") then cls = "dagger" cat = "weapon"
			elseif string.find(lower, "bow") then cls = "bow" cat = "weapon"
			elseif string.find(lower, "blowgun") then cls = "blowgun" cat = "weapon"
			elseif string.find(lower, "trap") then cls = "tool" cat = "tool"
			elseif string.find(lower, "bread") or string.find(lower, "fish") or string.find(lower, "berr") or string.find(lower, "meat") or string.find(lower, "apple") or string.find(lower, "stew") or string.find(lower, "cake") or string.find(lower, "pie") or string.find(lower, "ration") then
				cls = "food" cat = "food"
			elseif string.find(lower, "helm") or string.find(lower, "cap") or string.find(lower, "cuirass") or string.find(lower, "tunic") or string.find(lower, "plate") or string.find(lower, "armour") then
				cls = "armour" cat = "armour"
			end
		end
		return cls, cat, rank
	end

	local function getItemClass(itemId: string?): string
		local cls = getItemInfo(itemId)
		return cls
	end

	local function getBestSpearInInv(inv: any): (number?, number)
		if not inv or type(inv.hotbar) ~= "table" then return nil, 0 end
		local bestSlot: number? = nil
		local bestRank = 0
		for idx, s in ipairs(inv.hotbar) do
			if type(s) == "table" and s.item and (s.count or 1) > 0 then
				local cls, _, rank = getItemInfo(s.item)
				if cls == "spear" and rank > bestRank then
					bestRank = rank
					bestSlot = idx
				end
			end
		end
		return bestSlot, bestRank
	end

	local function shouldTakeChestItem(itemId: string?, inv: any): boolean
		if not itemId or itemId == "" then return false end
		local cls, cat, rank = getItemInfo(itemId)
		if not state.spearOnlyMode then
			return true
		end
		-- Always take food
		if cls == "food" or cat == "food" then
			return true
		end
		-- Always take higher-tier armour
		if cat == "armour" or cls == "armour" then
			local lower = string.lower(itemId)
			local isHead = string.find(lower, "helm") or string.find(lower, "cap") or string.find(lower, "crown") or string.find(lower, "hood")
			local wornId = inv and (isHead and inv.head or inv.body) or ""
			local _, _, wornRank = getItemInfo(wornId)
			return rank > wornRank
		end
		-- Take Spear ONLY if stronger than our current best spear
		if cls == "spear" then
			local _, curBestRank = getBestSpearInInv(inv)
			return rank > curBestRank
		end
		-- Skip all other weapons (swords, daggers, bows, blowguns, tools)
		return false
	end

	local function getInventory(): any
		if InvController and type(InvController.get) == "function" then
			local ok, inv = pcall(InvController.get)
			restoreIdentity()
			if ok then return inv end
		end
		return nil
	end

	local function isAliveEnemy(model: Model, checkTeam: boolean): boolean
		if not model or not model:IsA("Model") then return false end
		local myChar = getMyChar()
		if model == myChar then return false end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return false end
		if model:GetAttribute("Alive") == false then return false end
		local hrp = model:FindFirstChild("HumanoidRootPart")
		if not hrp or not hrp:IsA("BasePart") then return false end
		if checkTeam then
			local myTeam = getMyTeam()
			local theirTeam = model:GetAttribute("Team")
			if myTeam ~= nil and theirTeam ~= nil and myTeam == theirTeam then
				return false
			end
		end
		return true
	end

	local function getAllEnemies(checkTeam: boolean): { Model }
		local list: { Model } = {}
		for _, child in ipairs(Workspace:GetChildren()) do
			if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
				if isAliveEnemy(child, checkTeam) then
					table.insert(list, child)
				end
			end
		end
		return list
	end

	local function getTargetPart(model: Model, partName: string): BasePart?
		local p = model:FindFirstChild(partName)
		if p and p:IsA("BasePart") then return p end
		return (model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")) :: BasePart?
	end

	local function isVisible(origin: Vector3, targetPart: BasePart, targetModel: Model): boolean
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local excl = {}
		local myChar = getMyChar()
		if myChar then table.insert(excl, myChar) end
		params.FilterDescendantsInstances = excl
		local res = Workspace:Raycast(origin, targetPart.Position - origin, params)
		if not res then return true end
		return res.Instance:IsDescendantOf(targetModel)
	end

	local function getPredictedPosition(targetPart: BasePart, origin: Vector3): Vector3
		if not state.aimPrediction then return targetPart.Position end
		local heldClass = HandMod and HandMod.state and HandMod.state.class or ""
		if heldClass ~= "bow" and heldClass ~= "blowgun" and heldClass ~= "spear" then
			return targetPart.Position
		end
		local vel = targetPart.AssemblyLinearVelocity
		local dist = (targetPart.Position - origin).Magnitude
		local speed = math.max(state.aimProjSpeed, 60)
		local travelTime = math.clamp(dist / speed, 0, 1.2)
		-- Slight gravity drop compensation for bow/spear
		local drop = 0.5 * 28 * (travelTime * travelTime)
		return targetPart.Position + (vel * travelTime) + Vector3.new(0, drop, 0)
	end

	local function findBestAimTarget(): (Model?, BasePart?)
		local cam = Workspace.CurrentCamera
		if not cam then return nil, nil end
		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local bestModel: Model? = nil
		local bestPart: BasePart? = nil
		local bestScore = math.huge

		for _, enemy in ipairs(getAllEnemies(state.aimTeamCheck)) do
			local part = getTargetPart(enemy, state.aimPart)
			if part then
				local dist = (part.Position - cam.CFrame.Position).Magnitude
				if dist <= state.aimMaxDist then
					local sp, onScreen = cam:WorldToViewportPoint(part.Position)
					if onScreen and sp.Z > 0 then
						local fovDist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
						if fovDist <= state.aimFov then
							if not state.aimVisCheck or isVisible(cam.CFrame.Position, part, enemy) then
								local score = fovDist + dist * 0.12
								if score < bestScore then
									bestScore = score
									bestModel = enemy
									bestPart = part
								end
							end
						end
					end
				end
			end
		end
		return bestModel, bestPart
	end

	-- ============================================================
	--  Hard Sticky Aim Lock + Projectile Prediction Loop
	-- ============================================================
	local fovCircle = maid:AddDrawing("Circle", {
		Visible = false,
		Radius = state.aimFov,
		Thickness = 1.5,
		Color = Color3.fromRGB(0, 229, 255),
		Transparency = 0.72,
		Filled = false,
		NumSides = 64,
	})

	local stickyTarget: Model? = nil
	local aimToggleActive = false

	maid:Connect(UserInputService.InputBegan, function(input: InputObject, gp: boolean)
		if gp then return end
		local keyEnum = (Enum.KeyCode :: any)[state.aimToggleKey or "Q"]
		if keyEnum and input.KeyCode == keyEnum then
			aimToggleActive = not aimToggleActive
			if not aimToggleActive then
				stickyTarget = nil
			end
		end
	end)

	maid:BindRenderStep("SG_AimLock_v4", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		if fovCircle then
			fovCircle.Visible = state.showFovCircle and state.aimLock
			fovCircle.Position = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
			fovCircle.Radius = state.aimFov
		end

		if not state.aimLock then
			stickyTarget = nil
			return
		end

		local rmbDown = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		local isEngaged = aimToggleActive or (not state.aimHoldRmb) or rmbDown
		if not isEngaged then
			stickyTarget = nil
			return
		end

		local part: BasePart? = nil
		-- Sticky Lock: keep glued to the same enemy until dead or out of range
		if state.aimStickyLock and stickyTarget and stickyTarget.Parent and isAliveEnemy(stickyTarget, state.aimTeamCheck) then
			local spPart = getTargetPart(stickyTarget, state.aimPart)
			if spPart and (spPart.Position - cam.CFrame.Position).Magnitude <= state.aimMaxDist then
				part = spPart
			else
				stickyTarget = nil
			end
		end

		if not part then
			local foundModel, foundPart = findBestAimTarget()
			stickyTarget = foundModel
			part = foundPart
		end

		if part then
			local aimPos = getPredictedPosition(part, cam.CFrame.Position)
			local targetCf = CFrame.lookAt(cam.CFrame.Position, aimPos)
			if state.aimMode == "Instant" or state.aimSmooth >= 0.99 then
				cam.CFrame = targetCf
			else
				cam.CFrame = cam.CFrame:Lerp(targetCf, math.clamp(state.aimSmooth, 0.05, 1))
			end
		end
	end)

	-- ============================================================
	--  Combat Assist, Strafe, Auto-Eat, Auto-Trap, Auto-Execute
	-- ============================================================
	local lastEatAt = 0
	local lastStrikeAt = 0
	local lastSprintAt = 0
	local lastSlideAt = 0
	local lastTrapAt = 0
	local strafeSign = 1
	local lastStrafeFlip = 0
	local preEatSlot: number? = nil

	maid:Spawn(function()
		while maid:IsAlive() do
			local root = getMyRoot()
			local hum = getMyHum()
			local now = os.clock()

			if root and hum and hum.Health > 0 then
				-- Find closest enemy for combat decisions
				local nearestEnemy: Model? = nil
				local nearestRoot: BasePart? = nil
				local nearestDist = math.huge
				for _, enemy in ipairs(getAllEnemies(state.aimTeamCheck)) do
					local eRoot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
					if eRoot then
						local d = (eRoot.Position - root.Position).Magnitude
						if d < nearestDist then
							nearestDist = d
							nearestEnemy = enemy
							nearestRoot = eRoot
						end
					end
				end

				-- Auto Sprint
				if state.autoSprint and (now - lastSprintAt > 0.6) then
					local myChar = getMyChar()
					if myChar and myChar:GetAttribute("Sprinting") ~= true and hum.MoveDirection.Magnitude > 0.1 then
						lastSprintAt = now
						fireRemote("MoveSprint", true)
					end
				end

				-- Natural Auto Slide when closing distance or retreating
				if state.autoSlide and (now - lastSlideAt > 4.2) and hum.MoveDirection.Magnitude > 0.6 then
					if nearestDist > 16 and nearestDist < 42 then
						lastSlideAt = now
						fireRemote("MoveSlide", true)
					end
				end

				-- Auto Eat + Tactical Retreat
				local hpPct = (hum.Health / math.max(hum.MaxHealth, 1)) * 100
				if state.autoEat and hpPct <= state.autoEatHp and (now - lastEatAt > 2.2) then
					local inv = getInventory()
					if inv and type(inv.hotbar) == "table" then
						local foodSlot: number? = nil
						for idx, entrySlot in ipairs(inv.hotbar) do
							if type(entrySlot) == "table" and entrySlot.item and (entrySlot.count or 1) > 0 then
								if getItemClass(entrySlot.item) == "food" then
									foodSlot = idx
									break
								end
							end
						end
						if foodSlot then
							lastEatAt = now
							preEatSlot = inv.selected or 1
							fireRemote("InventorySelect", foodSlot)
							task.wait(0.12)
							if HoldsMod and type(HoldsMod.eatBegin) == "function" then
								pcall(HoldsMod.eatBegin)
								restoreIdentity()
							end
							if state.retreatWhenEating and nearestRoot and nearestDist < 28 then
								local away = (root.Position - nearestRoot.Position)
								if away.Magnitude > 0.1 then
									hum:MoveTo(root.Position + away.Unit * 22)
								end
							end
						end
					end
				elseif preEatSlot and hpPct > state.autoEatHp + 8 and (now - lastEatAt > 2.4) then
					local restoreSlot = preEatSlot
					preEatSlot = nil
					fireRemote("InventorySelect", restoreSlot)
				end

				-- Defensive Auto-BearTrap when being chased closely
				if state.autoBearTrap and nearestRoot and nearestDist < 12 and (now - lastTrapAt > 6) then
					local inv = getInventory()
					if inv and type(inv.hotbar) == "table" then
						for idx, s in ipairs(inv.hotbar) do
							if type(s) == "table" and s.item and string.find(string.lower(s.item), "trap") then
								lastTrapAt = now
								local prev = inv.selected or 1
								fireRemote("InventorySelect", idx)
								task.wait(0.1)
								if GadgetsMod and type(GadgetsMod.place) == "function" then
									pcall(GadgetsMod.place)
									restoreIdentity()
								end
								task.wait(0.1)
								fireRemote("InventorySelect", prev)
								break
							end
						end
					end
				end

				-- Auto-Execute downed/finisher prompts
				if state.autoExecute and nearestEnemy and nearestDist < 11 then
					local eHum = nearestEnemy:FindFirstChildOfClass("Humanoid")
					if eHum and eHum.Health > 0 and eHum.Health <= 18 then
						fireRemote("CombatExecute", nearestEnemy:GetAttribute("Ref") or nearestEnemy.Name)
					end
				end

				-- Natural Combat Strafe (legit left/right kiting)
				if state.combatStrafe and nearestRoot and nearestDist <= 18 and nearestDist >= 3.5 then
					if now - lastStrafeFlip > 1.1 then
						lastStrafeFlip = now
						strafeSign = -strafeSign
					end
					local toEnemy = (nearestRoot.Position - root.Position)
					local flatDir = Vector3.new(toEnemy.X, 0, toEnemy.Z)
					if flatDir.Magnitude > 0.1 then
						local right = flatDir.Unit:Cross(Vector3.new(0, 1, 0))
						local desired = root.Position + right * (strafeSign * 7) + flatDir.Unit * (nearestDist > 9 and 4 or -2)
						hum:MoveTo(desired)
					end
				end

				-- Kill Aura (Legit Range Melee Strike)
				if state.killAura and nearestEnemy and nearestDist <= state.killAuraRange and (now - lastStrikeAt > 0.22) then
					lastStrikeAt = now
					if state.autoEquipMelee then
						local inv = getInventory()
						if inv and type(inv.hotbar) == "table" then
							local curItem = inv.hotbar[inv.selected or 1]
							local curClass = curItem and getItemClass(curItem.item) or ""
							if curClass ~= "sword" and curClass ~= "dagger" and curClass ~= "spear" then
								for idx, s in ipairs(inv.hotbar) do
									if type(s) == "table" and s.item then
										local cls = getItemClass(s.item)
										if cls == "sword" or cls == "spear" or cls == "dagger" then
											fireRemote("InventorySelect", idx)
											break
										end
									end
								end
							end
						end
					end
					if StrikesMod and type(StrikesMod.try) == "function" then
						pcall(StrikesMod.try, "strike")
						restoreIdentity()
					end
				end

				-- Auto Bow Release (Full Charge)
				if state.autoBowRelease and HoldsMod and HandMod and HandMod.state then
					local hs = HandMod.state
					if hs.drawing and type(HoldsMod.draw) == "function" then
						local ok, pct = pcall(HoldsMod.draw)
						restoreIdentity()
						if ok and type(pct) == "number" and pct >= 0.98 then
							pcall(HoldsMod.drawEnd, true)
							restoreIdentity()
						end
					end
				end
			end

			task.wait(0.08)
		end
	end)

	-- ============================================================
	--  Loot, Human-like Pathfinding Smart Bot & Lobby Automation
	-- ============================================================
	local function triggerPrompt(prompt: ProximityPrompt)
		if type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, prompt)
		else
			pcall(function()
				prompt:InputHoldBegin()
				task.wait(math.min(prompt.HoldDuration or 0, 0.2))
				prompt:InputHoldEnd()
			end)
		end
	end

	local function getChestPriority(chest: Model): number
		local kind = tostring(chest:GetAttribute("ChestKind") or "standard")
		if kind == "supply" then return 6 end
		if kind == "vault" then return 5 end
		if kind == "cache" then return 4 end
		if kind == "cornucopia" then return 3 end
		if kind == "landmark" then return 2 end
		return 1
	end

	local function findNearestChest(onlyClosed: boolean, maxDist: number): (Model?, number)
		local root = getMyRoot()
		local chestsFolder = Workspace:FindFirstChild("Chests")
		if not root or not chestsFolder then return nil, math.huge end
		local best: Model? = nil
		local bestScore = math.huge
		local bestDist = math.huge

		for _, c in ipairs(chestsFolder:GetChildren()) do
			if c:IsA("Model") then
				local cState = tostring(c:GetAttribute("ChestState") or "closed")
				local locked = c:GetAttribute("Locked") == true
				if not locked and cState ~= "empty" and (not onlyClosed or cState == "closed") then
					local pos = c:GetPivot().Position
					local d = (pos - root.Position).Magnitude
					if d <= maxDist then
						local score = d - (getChestPriority(c) * 24)
						if score < bestScore then
							bestScore = score
							best = c
							bestDist = d
						end
					end
				end
			end
		end
		return best, bestDist
	end

	local function runLobbyAutomation()
		-- 1. Auto-Open pending card chests
		if state.autoOpenCards and CardsController and type(CardsController.pending) == "function" then
			local ok, pending = pcall(CardsController.pending)
			restoreIdentity()
			if ok and type(pending) == "table" then
				for k, v in pairs(pending) do
					local cid = type(v) == "string" and v or tostring(k)
					if cid ~= "" then
						invokeRemote("CardsOpen", cid)
						task.wait(0.35)
					end
				end
			end
		end

		-- 2. Auto-Upgrade active Role (Cards or Coins)
		if state.autoUpgradeRole then
			local myRole = tostring(LocalPlayer:GetAttribute("Role") or "")
			if myRole ~= "" then
				if CardsController and type(CardsController.need) == "function" then
					local ok, have, need = pcall(CardsController.need, myRole)
					restoreIdentity()
					if ok and type(have) == "number" and type(need) == "number" and need > 0 and have >= need then
						invokeRemote("CardsLevelUp", myRole)
						task.wait(0.3)
					end
				end
				invokeRemote("RoleLevelUp", myRole)
			end
		end

		-- 3. Auto-Join Solo Queue
		if state.autoQueue then
			botStatusText = "Lobby: Joining Solo Queue..."
			invokeRemote("QueueJoin", "solo")
			invokeRemote("QueueStartNow")
		end
	end

	local function walkNaturalTo(hum: Humanoid, root: BasePart, dest: Vector3)
		if not state.autoBotPathfinding or (dest - root.Position).Magnitude < 18 then
			hum:MoveTo(dest)
			return
		end
		local path = PathfindingService:CreatePath({
			AgentRadius = 2.2,
			AgentHeight = 5.5,
			AgentCanJump = true,
			WaypointSpacing = 6,
		})
		local ok = pcall(function()
			path:ComputeAsync(root.Position, dest)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			local wps = path:GetWaypoints()
			local wp = wps[2] or wps[1]
			if wp then
				if wp.Action == Enum.PathWaypointAction.Jump then
					hum.Jump = true
				end
				hum:MoveTo(wp.Position)
				return
			end
		end
		hum:MoveTo(dest)
	end

	local lootedChestIds: { [string]: number } = {}
	local lastLobbyTick = 0

	maid:Spawn(function()
		while maid:IsAlive() do
			local root = getMyRoot()
			local hum = getMyHum()
			local now = os.clock()

			-- Lobby AFK Progression & Re-Queue
			if PlaceConfig and PlaceConfig:GetAttribute("Place") == "lobby" then
				if now - lastLobbyTick > 3.5 then
					lastLobbyTick = now
					runLobbyAutomation()
				end
				task.wait(0.5)
				continue
			end

			if root and hum and hum.Health > 0 then
				-- Spear-Only Inventory Cleaner (Keep ONLY 1 strongest Spear + Armour + Food; drop everything else)
				if state.spearOnlyMode and state.autoDropNonSpears then
					local inv = getInventory()
					if inv and type(inv.hotbar) == "table" then
						local bestSpearSlot, _ = getBestSpearInInv(inv)
						for idx, s in ipairs(inv.hotbar) do
							if type(s) == "table" and s.item and (s.count or 1) > 0 then
								local cls, cat = getItemInfo(s.item)
								local isFood = (cls == "food" or cat == "food")
								local isBestSpear = (idx == bestSpearSlot)
								if not isFood and not isBestSpear then
									fireRemote("InventoryDrop", idx)
									task.wait(0.08)
									break
								end
							end
						end
						-- Auto-equip best spear when not eating
						if bestSpearSlot and not preEatSlot and inv.selected ~= bestSpearSlot then
							fireRemote("InventorySelect", bestSpearSlot)
						end
					end
				end

				-- Auto Loot Nearby Chests (Spear-Only Smart Filter + Auto-Take Best Tier)
				if state.autoLootChests then
					local chestsFolder = Workspace:FindFirstChild("Chests")
					if chestsFolder then
						for _, c in ipairs(chestsFolder:GetChildren()) do
							if c:IsA("Model") then
								local cid = tostring(c:GetAttribute("ChestId") or "")
								local cState = tostring(c:GetAttribute("ChestState") or "closed")
								local locked = c:GetAttribute("Locked") == true
								if cid ~= "" and not locked and cState ~= "empty" and (now - (lootedChestIds[cid] or 0) > 3.5) then
									local d = (c:GetPivot().Position - root.Position).Magnitude
									if d <= state.autoLootRange then
										lootedChestIds[cid] = now
										local inv = getInventory()
										local okOpen, res = invokeRemote("ChestOpen", cid)
										if okOpen and type(res) == "table" and type(res.cards) == "table" then
											for idx, card in ipairs(res.cards) do
												if type(card) == "table" and not card.taken then
													local itemId = tostring(card.item or card.id or "")
													if shouldTakeChestItem(itemId, inv) then
														invokeRemote("ChestTake", cid, idx)
														inv = getInventory()
													end
												end
											end
											fireRemote("ChestClose", cid)
										else
											local pp = c:FindFirstChildWhichIsA("ProximityPrompt", true)
											if pp and pp.Enabled then
												triggerPrompt(pp)
											end
										end
										break
									end
								end
							end
						end
					end
				end

				-- Auto Pickup Ground Loot
				if state.autoPickup then
					local pickupsFolder = Workspace:FindFirstChild("Pickups")
					local minRank = TIER_RANK[state.autoPickupMinTier] or 1
					if pickupsFolder then
						for _, p in ipairs(pickupsFolder:GetChildren()) do
							if p:IsA("Model") then
								local tier = tostring(p:GetAttribute("Tier") or "COMMON")
								if (TIER_RANK[tier] or 1) >= minRank then
									local d = (p:GetPivot().Position - root.Position).Magnitude
									if d <= state.autoPickupRange then
										local pp = p:FindFirstChildWhichIsA("ProximityPrompt", true)
										if pp and pp.Enabled then
											triggerPrompt(pp)
											break
										end
									end
								end
							end
						end
					end
				end

				-- Auto Forage & Scavenge Prompts
				if state.autoForageScavenge then
					for _, d in ipairs(Workspace:GetDescendants()) do
						if d:IsA("ProximityPrompt") and d.Enabled and (d.Name == "ForagePrompt" or d.Name == "ScavengePrompt") then
							local parent = d.Parent
							local pos = if parent and parent:IsA("Attachment") then parent.WorldPosition
								elseif parent and parent:IsA("BasePart") then parent.Position
								else nil
							if pos and (pos - root.Position).Magnitude <= (d.MaxActivationDistance + 2) then
								triggerPrompt(d)
								break
							end
						end
					end
				end

				-- Human-like Smart Bot (Pathfinding, No Blatant TP)
				if state.autoBot then
					local moveTarget: Vector3? = nil

					-- Priority 1: Avoid armed BearTraps
					if state.autoBotAvoidTraps then
						local gadgets = Workspace:FindFirstChild("Gadgets")
						if gadgets then
							for _, gModel in ipairs(gadgets:GetChildren()) do
								if gModel.Name == "BearTrap" and gModel:GetAttribute("State") == "armed" then
									local tPos = gModel:GetPivot().Position
									local diff = root.Position - tPos
									if diff.Magnitude < 11 then
										botStatusText = "Avoiding BearTrap"
										moveTarget = root.Position + diff.Unit * 16
										break
									end
								end
							end
						end
					end

					-- Priority 2: Retreat if Low HP
					local hpPct = (hum.Health / math.max(hum.MaxHealth, 1)) * 100
					if not moveTarget and hpPct <= state.autoEatHp then
						local nearestE: BasePart? = nil
						local bestD = math.huge
						for _, enemy in ipairs(getAllEnemies(state.aimTeamCheck)) do
							local eRoot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
							if eRoot then
								local d = (eRoot.Position - root.Position).Magnitude
								if d < bestD then bestD = d nearestE = eRoot end
							end
						end
						if nearestE and bestD < 45 then
							botStatusText = "Retreating to Heal"
							moveTarget = root.Position + (root.Position - nearestE.Position).Unit * 28
						end
					end

					-- Priority 3: Gear up from chests if missing melee weapon
					if not moveTarget then
						local inv = getInventory()
						local hasWeapon = false
						if inv and type(inv.hotbar) == "table" then
							for _, s in ipairs(inv.hotbar) do
								if type(s) == "table" and s.item then
									local cls = getItemClass(s.item)
									if cls == "sword" or cls == "spear" or cls == "dagger" then
										hasWeapon = true
										break
									end
								end
							end
						end

						if not hasWeapon then
							local chest = findNearestChest(true, 550)
							if chest then
								botStatusText = "Looting " .. tostring(chest:GetAttribute("ChestKind") or "Chest")
								moveTarget = chest:GetPivot().Position
							end
						end
					end

					-- Priority 4: Hunt nearest alive enemy
					if not moveTarget then
						local nearest: BasePart? = nil
						local bestD = math.huge
						for _, enemy in ipairs(getAllEnemies(state.aimTeamCheck)) do
							local eRoot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
							if eRoot then
								local d = (eRoot.Position - root.Position).Magnitude
								if d < bestD then bestD = d nearest = eRoot end
							end
						end
						if nearest then
							botStatusText = string.format("Hunting (%dm)", math.floor(bestD))
							moveTarget = nearest.Position
						else
							local chest = findNearestChest(false, 600)
							if chest then
								botStatusText = "Roaming to Chest"
								moveTarget = chest:GetPivot().Position
							end
						end
					end

					if moveTarget then
						walkNaturalTo(hum, root, moveTarget)
					end
				else
					botStatusText = "Standby"
				end
			end

			task.wait(0.28)
		end
	end)

	-- ============================================================
	--  ESP & 2D Radar Engine
	-- ============================================================
	type PlayerEspObj = {
		box: any,
		name: any,
		hpBg: any,
		hpBar: any,
		tracer: any,
		highlight: Highlight?,
	}
	local playerEsps: { [Model]: PlayerEspObj } = {}
	local worldLabels: { any } = {}
	local MAX_WORLD_LABELS = 45

	for i = 1, MAX_WORLD_LABELS do
		worldLabels[i] = maid:AddDrawing("Text", {
			Visible = false,
			Size = 13,
			Center = true,
			Outline = true,
			Color = Color3.new(1, 1, 1),
			Text = "",
		})
	end

	local radarBg = maid:AddDrawing("Square", {
		Visible = false,
		Filled = true,
		Color = Color3.fromRGB(14, 18, 28),
		Transparency = 0.78,
		Thickness = 1,
	})
	local radarBorder = maid:AddDrawing("Square", {
		Visible = false,
		Filled = false,
		Color = Color3.fromRGB(0, 229, 255),
		Transparency = 0.85,
		Thickness = 1.5,
	})
	local radarCenterDot = maid:AddDrawing("Circle", {
		Visible = false,
		Filled = true,
		Radius = 3,
		Color = Color3.fromRGB(0, 229, 255),
	})
	local radarDots: { any } = {}
	for i = 1, 32 do
		radarDots[i] = maid:AddDrawing("Circle", {
			Visible = false,
			Filled = true,
			Radius = 3,
			Color = Color3.fromRGB(244, 63, 94),
		})
	end

	local function removePlayerEsp(model: Model)
		local obj = playerEsps[model]
		if not obj then return end
		pcall(function() obj.box.Visible = false obj.box:Remove() end)
		pcall(function() obj.name.Visible = false obj.name:Remove() end)
		pcall(function() obj.hpBg.Visible = false obj.hpBg:Remove() end)
		pcall(function() obj.hpBar.Visible = false obj.hpBar:Remove() end)
		pcall(function() obj.tracer.Visible = false obj.tracer:Remove() end)
		if obj.highlight then
			pcall(function() obj.highlight:Destroy() end)
		end
		playerEsps[model] = nil
	end

	maid:Add(function()
		for m in pairs(playerEsps) do
			removePlayerEsp(m)
		end
	end)

	local function getOrCreatePlayerEsp(model: Model): PlayerEspObj
		local obj = playerEsps[model]
		if obj then return obj end
		obj = {
			box = maid:AddDrawing("Square", { Visible = false, Filled = false, Thickness = 1.5, Color = Color3.fromRGB(244, 63, 94) }),
			name = maid:AddDrawing("Text", { Visible = false, Size = 13, Center = true, Outline = true, Color = Color3.fromRGB(255, 255, 255) }),
			hpBg = maid:AddDrawing("Square", { Visible = false, Filled = true, Color = Color3.fromRGB(15, 15, 20), Transparency = 0.7 }),
			hpBar = maid:AddDrawing("Square", { Visible = false, Filled = true, Color = Color3.fromRGB(34, 197, 94) }),
			tracer = maid:AddDrawing("Line", { Visible = false, Thickness = 1.2, Color = Color3.fromRGB(244, 63, 94), Transparency = 0.7 }),
			highlight = nil,
		}
		playerEsps[model] = obj
		return obj
	end

	local function computeAccurateBox(cam: Camera, model: Model, hrp: BasePart): (boolean, number, number, number, number, number)
		local cf, size = model:GetBoundingBox()
		local hx = math.min(size.X * 0.5, 2.5)
		local hy = math.min(size.Y * 0.5, 3.5)
		local hz = math.min(size.Z * 0.5, 2.5)
		local minX, minY = math.huge, math.huge
		local maxX, maxY = -math.huge, -math.huge
		local anyOn = false
		for sx = -1, 1, 2 do
			for sy = -1, 1, 2 do
				for sz = -1, 1, 2 do
					local corner = cf * Vector3.new(sx * hx, sy * hy, sz * hz)
					local sp, on = cam:WorldToViewportPoint(corner)
					if sp.Z > 0 then
						if on then anyOn = true end
						if sp.X < minX then minX = sp.X end
						if sp.Y < minY then minY = sp.Y end
						if sp.X > maxX then maxX = sp.X end
						if sp.Y > maxY then maxY = sp.Y end
					end
				end
			end
		end
		if not anyOn or minX >= maxX or minY >= maxY then
			return false, 0, 0, 0, 0, 0
		end
		local w = math.max(maxX - minX, 8)
		local h = math.max(maxY - minY, 12)
		return true, minX, minY, w, h, (minX + maxX) * 0.5
	end

	maid:BindRenderStep("SG_ESP_Radar_v4", Enum.RenderPriority.Camera.Value + 2, function()
		local cam = Workspace.CurrentCamera
		local myRoot = getMyRoot()
		if not cam or not myRoot then return end
		local vp = cam.ViewportSize

		local activeModels: { [Model]: boolean } = {}
		local enemies = getAllEnemies(state.espTeamCheck)

		if state.espPlayers then
			for _, model in ipairs(enemies) do
				activeModels[model] = true
				local obj = getOrCreatePlayerEsp(model)
				local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = model:FindFirstChildOfClass("Humanoid")
				if hrp and hum then
					local dist = (hrp.Position - myRoot.Position).Magnitude
					local okBox, x, y, w, h, centerX = false, 0, 0, 0, 0, 0
					if dist <= state.espMaxDist then
						okBox, x, y, w, h, centerX = computeAccurateBox(cam, model, hrp)
					end
					if okBox then
						local hpRatio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
						local hpColor = Color3.fromRGB(math.floor(255 * (1 - hpRatio)), math.floor(220 * hpRatio), 60)
						local isLocked = (stickyTarget == model)

						obj.box.Visible = state.espBoxes
						obj.box.Color = isLocked and Color3.fromRGB(0, 229, 255) or Color3.fromRGB(244, 63, 94)
						obj.box.Thickness = isLocked and 2.5 or 1.5
						obj.box.Position = Vector2.new(x, y)
						obj.box.Size = Vector2.new(w, h)

						if state.espNames then
							local held = tostring(model:GetAttribute("Held") or "")
							local armorPct = math.floor((tonumber(model:GetAttribute("ArmourReduce")) or 0) * 100)
							local prefix = isLocked and "[LOCKED] " or ""
							local label = string.format("%s%s [%dm]", prefix, model.Name, math.floor(dist))
							if state.espWeapon and held ~= "" then
								label = label .. " | " .. held
							end
							if armorPct > 0 then
								label = label .. string.format(" (%d%%)", armorPct)
							end
							obj.name.Visible = true
							obj.name.Color = isLocked and Color3.fromRGB(0, 229, 255) or Color3.fromRGB(255, 255, 255)
							obj.name.Position = Vector2.new(centerX, y - 16)
							obj.name.Text = label
						else
							obj.name.Visible = false
						end

						if state.espHealth then
							obj.hpBg.Visible = true
							obj.hpBg.Position = Vector2.new(x - 6, y)
							obj.hpBg.Size = Vector2.new(4, h)
							obj.hpBar.Visible = true
							obj.hpBar.Color = hpColor
							obj.hpBar.Position = Vector2.new(x - 5, y + h * (1 - hpRatio))
							obj.hpBar.Size = Vector2.new(2, math.max(h * hpRatio, 1))
						else
							obj.hpBg.Visible = false
							obj.hpBar.Visible = false
						end

						if state.espTracers then
							obj.tracer.Visible = true
							obj.tracer.Color = isLocked and Color3.fromRGB(0, 229, 255) or Color3.fromRGB(244, 63, 94)
							obj.tracer.From = Vector2.new(vp.X * 0.5, vp.Y)
							obj.tracer.To = Vector2.new(centerX, y + h)
						else
							obj.tracer.Visible = false
						end
					else
						obj.box.Visible = false
						obj.name.Visible = false
						obj.hpBg.Visible = false
						obj.hpBar.Visible = false
						obj.tracer.Visible = false
					end

					if state.espChams then
						if not obj.highlight or not obj.highlight.Parent then
							local hl = Instance.new("Highlight")
							hl.Name = "NewsoyesSGCham"
							hl.FillColor = Color3.fromRGB(244, 63, 94)
							hl.OutlineColor = Color3.fromRGB(255, 255, 255)
							hl.FillTransparency = 0.55
							hl.OutlineTransparency = 0.1
							hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
							hl.Parent = model
							obj.highlight = hl
						end
					elseif obj.highlight then
						pcall(function() obj.highlight:Destroy() end)
						obj.highlight = nil
					end
				end
			end
		end

		for m in pairs(playerEsps) do
			if not activeModels[m] or not m.Parent then
				removePlayerEsp(m)
			end
		end

		-- World Labels (Chests, Pickups, BearTraps)
		local labelIdx = 0
		local function pushLabel(worldPos: Vector3, text: string, color: Color3)
			if labelIdx >= MAX_WORLD_LABELS then return end
			local sp, onScreen = cam:WorldToViewportPoint(worldPos)
			if onScreen and sp.Z > 0 then
				labelIdx += 1
				local lbl = worldLabels[labelIdx]
				lbl.Visible = true
				lbl.Position = Vector2.new(sp.X, sp.Y)
				lbl.Text = text
				lbl.Color = color
			end
		end

		if state.espChests then
			local chestsFolder = Workspace:FindFirstChild("Chests")
			if chestsFolder then
				for _, c in ipairs(chestsFolder:GetChildren()) do
					if labelIdx >= MAX_WORLD_LABELS then break end
					if c:IsA("Model") then
						local cState = tostring(c:GetAttribute("ChestState") or "closed")
						if cState ~= "empty" and (not state.espChestsOnlyClosed or cState == "closed") then
							local pos = c:GetPivot().Position
							local d = (pos - myRoot.Position).Magnitude
							if d <= state.espChestsMaxDist then
								local kind = tostring(c:GetAttribute("ChestKind") or "standard")
								local tier = tostring(c:GetAttribute("FindTier") or "")
								local tag = string.upper(kind) .. (tier ~= "" and (" [" .. tier .. "]") or "") .. string.format(" %dm", math.floor(d))
								pushLabel(pos + Vector3.new(0, 2, 0), tag, CHEST_KIND_COLOR[kind] or Color3.fromRGB(74, 222, 128))
							end
						end
					end
				end
			end
		end

		if state.espPickups then
			local pickupsFolder = Workspace:FindFirstChild("Pickups")
			local minRank = TIER_RANK[state.espPickupsMinTier] or 1
			if pickupsFolder then
				for _, p in ipairs(pickupsFolder:GetChildren()) do
					if labelIdx >= MAX_WORLD_LABELS then break end
					if p:IsA("Model") then
						local tier = tostring(p:GetAttribute("Tier") or "COMMON")
						if (TIER_RANK[tier] or 1) >= minRank then
							local pos = p:GetPivot().Position
							local d = (pos - myRoot.Position).Magnitude
							if d <= state.espPickupsMaxDist then
								local item = tostring(p:GetAttribute("Item") or "Item")
								pushLabel(pos + Vector3.new(0, 1.2, 0), string.format("%s [%s] %dm", item, tier, math.floor(d)), TIER_COLOR[tier] or Color3.new(1, 1, 1))
							end
						end
					end
				end
			end
		end

		if state.espTraps then
			local gadgetsFolder = Workspace:FindFirstChild("Gadgets")
			if gadgetsFolder then
				for _, gModel in ipairs(gadgetsFolder:GetChildren()) do
					if labelIdx >= MAX_WORLD_LABELS then break end
					if gModel.Name == "BearTrap" and gModel:GetAttribute("State") == "armed" then
						local pos = gModel:GetPivot().Position
						local d = (pos - myRoot.Position).Magnitude
						if d <= 200 then
							pushLabel(pos + Vector3.new(0, 1.5, 0), string.format("TRAP! %dm", math.floor(d)), Color3.fromRGB(255, 60, 60))
						end
					end
				end
			end
		end

		for i = labelIdx + 1, MAX_WORLD_LABELS do
			worldLabels[i].Visible = false
		end

		-- 2D Mini-Radar
		if state.radarEnabled then
			local sz = state.radarSize
			local ox = 20
			local oy = vp.Y - sz - 24
			local cx = ox + sz * 0.5
			local cy = oy + sz * 0.5

			radarBg.Visible = true
			radarBg.Position = Vector2.new(ox, oy)
			radarBg.Size = Vector2.new(sz, sz)
			radarBorder.Visible = true
			radarBorder.Position = Vector2.new(ox, oy)
			radarBorder.Size = Vector2.new(sz, sz)
			radarCenterDot.Visible = true
			radarCenterDot.Position = Vector2.new(cx, cy)

			local look = cam.CFrame.LookVector
			local yaw = math.atan2(-look.X, -look.Z)
			local cosY = math.cos(yaw)
			local sinY = math.sin(yaw)
			local scale = (sz * 0.46) / math.max(state.radarRange, 20)

			local dotIdx = 0
			for _, enemy in ipairs(enemies) do
				if dotIdx >= 32 then break end
				local eRoot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
				if eRoot then
					local rel = eRoot.Position - myRoot.Position
					local rx = math.clamp((rel.X * cosY - rel.Z * sinY) * scale, -sz * 0.47, sz * 0.47)
					local rz = math.clamp((rel.X * sinY + rel.Z * cosY) * scale, -sz * 0.47, sz * 0.47)
					dotIdx += 1
					local dot = radarDots[dotIdx]
					dot.Visible = true
					dot.Position = Vector2.new(cx + rx, cy + rz)
				end
			end
			for i = dotIdx + 1, 32 do
				radarDots[i].Visible = false
			end
		else
			radarBg.Visible = false
			radarBorder.Visible = false
			radarCenterDot.Visible = false
			for i = 1, 32 do
				radarDots[i].Visible = false
			end
		end
	end)

	-- ============================================================
	--  UI Tabs
	-- ============================================================
	local CombatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })
	CombatTab:Section({ Title = "Hard Sticky Aim Lock" })
	CombatTab:Toggle({ Title = "Enable Hard Aim Lock", Icon = "crosshair", Value = state.aimLock, Callback = function(v: boolean) state.aimLock = v autoSave() end })
	CombatTab:Toggle({ Title = "Sticky Lock (Stay Glued Until Dead)", Icon = "lock", Value = state.aimStickyLock, Callback = function(v: boolean) state.aimStickyLock = v autoSave() end })
	CombatTab:Toggle({ Title = "Hold Right-Click (or Press Q to Toggle)", Icon = "mouse-pointer", Value = state.aimHoldRmb, Callback = function(v: boolean) state.aimHoldRmb = v autoSave() end })
	CombatTab:Dropdown({ Title = "Aim Mode", Values = { "Instant", "Smooth" }, Value = state.aimMode, Callback = function(v: string) state.aimMode = v autoSave() end })
	CombatTab:Toggle({ Title = "Projectile Prediction (Spear / Bow)", Icon = "target", Value = state.aimPrediction, Callback = function(v: boolean) state.aimPrediction = v autoSave() end })
	CombatTab:Dropdown({ Title = "Aim Part", Values = { "Head", "UpperTorso", "HumanoidRootPart" }, Value = state.aimPart, Callback = function(v: string) state.aimPart = v autoSave() end })
	CombatTab:Slider({ Title = "Aim Smoothness (1.0 = Hard Lock)", Step = 0.02, Value = { Min = 0.06, Max = 1.0, Default = state.aimSmooth }, Callback = function(v: number) state.aimSmooth = v autoSave() end })
	CombatTab:Slider({ Title = "Aim FOV Radius", Step = 5, Value = { Min = 40, Max = 420, Default = state.aimFov }, Callback = function(v: number) state.aimFov = v autoSave() end })
	CombatTab:Toggle({ Title = "Show FOV Circle", Icon = "circle", Value = state.showFovCircle, Callback = function(v: boolean) state.showFovCircle = v autoSave() end })
	CombatTab:Toggle({ Title = "Visibility Check", Icon = "eye", Value = state.aimVisCheck, Callback = function(v: boolean) state.aimVisCheck = v autoSave() end })
	CombatTab:Toggle({ Title = "Team Check", Icon = "shield", Value = state.aimTeamCheck, Callback = function(v: boolean) state.aimTeamCheck = v autoSave() end })

	CombatTab:Section({ Title = "Legit Combat Assist & Survival" })
	CombatTab:Toggle({ Title = "Kill Aura (Legit Melee Strike)", Icon = "swords", Value = state.killAura, Callback = function(v: boolean) state.killAura = v autoSave() end })
	CombatTab:Slider({ Title = "Melee Strike Range", Step = 1, Value = { Min = 8, Max = 20, Default = state.killAuraRange }, Callback = function(v: number) state.killAuraRange = v autoSave() end })
	CombatTab:Toggle({ Title = "Natural Combat Strafe (Auto Kiting)", Icon = "activity", Value = state.combatStrafe, Callback = function(v: boolean) state.combatStrafe = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Equip Melee Weapon", Icon = "zap", Value = state.autoEquipMelee, Callback = function(v: boolean) state.autoEquipMelee = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Bow Release (Full Charge)", Icon = "target", Value = state.autoBowRelease, Callback = function(v: boolean) state.autoBowRelease = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Execute Low-HP Finisher", Icon = "swords", Value = state.autoExecute, Callback = function(v: boolean) state.autoExecute = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto BearTrap (Drop When Chased)", Icon = "triangle-alert", Value = state.autoBearTrap, Callback = function(v: boolean) state.autoBearTrap = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Sprint", Icon = "zap", Value = state.autoSprint, Callback = function(v: boolean) state.autoSprint = v autoSave() end })
	CombatTab:Toggle({ Title = "Smart Auto Slide", Icon = "zap", Value = state.autoSlide, Callback = function(v: boolean) state.autoSlide = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Eat Food (Low HP)", Icon = "heart", Value = state.autoEat, Callback = function(v: boolean) state.autoEat = v autoSave() end })
	CombatTab:Toggle({ Title = "Tactical Retreat While Eating", Icon = "shield", Value = state.retreatWhenEating, Callback = function(v: boolean) state.retreatWhenEating = v autoSave() end })
	CombatTab:Slider({ Title = "Auto Eat HP Threshold (%)", Step = 5, Value = { Min = 20, Max = 90, Default = state.autoEatHp }, Callback = function(v: number) state.autoEatHp = v autoSave() end })

	local LootTab = Window:Tab({ Title = "Smart Bot", Icon = "bot" })
	LootTab:Section({ Title = "Human-like Auto-Win Smart Bot" })
	LootTab:Toggle({ Title = "Enable Human-like Smart Bot (AFK)", Icon = "bot", Value = state.autoBot, Callback = function(v: boolean) state.autoBot = v autoSave() end })
	LootTab:Toggle({ Title = "Use PathfindingService (Natural Walk)", Icon = "compass", Value = state.autoBotPathfinding, Callback = function(v: boolean) state.autoBotPathfinding = v autoSave() end })
	LootTab:Toggle({ Title = "Avoid Armed Bear Traps", Icon = "triangle-alert", Value = state.autoBotAvoidTraps, Callback = function(v: boolean) state.autoBotAvoidTraps = v autoSave() end })

	LootTab:Section({ Title = "Spear-Only Auto-Loot & Drop" })
	LootTab:Toggle({ Title = "Spear-Only Mode (Best Spear + Armor + Food)", Icon = "swords", Value = state.spearOnlyMode, Callback = function(v: boolean) state.spearOnlyMode = v autoSave() end })
	LootTab:Toggle({ Title = "Auto Drop Non-Spears & Weaker Spears", Icon = "trash-2", Value = state.autoDropNonSpears, Callback = function(v: boolean) state.autoDropNonSpears = v autoSave() end })
	LootTab:Toggle({ Title = "Auto Loot Nearby Chests", Icon = "package", Value = state.autoLootChests, Callback = function(v: boolean) state.autoLootChests = v autoSave() end })
	LootTab:Slider({ Title = "Auto Loot Chest Range", Step = 1, Value = { Min = 8, Max = 26, Default = state.autoLootRange }, Callback = function(v: number) state.autoLootRange = v autoSave() end })
	LootTab:Toggle({ Title = "Auto Pickup Ground Loot", Icon = "sparkles", Value = state.autoPickup, Callback = function(v: boolean) state.autoPickup = v autoSave() end })
	LootTab:Dropdown({ Title = "Pickup Minimum Tier", Values = { "COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY" }, Value = state.autoPickupMinTier, Callback = function(v: string) state.autoPickupMinTier = v autoSave() end })
	LootTab:Toggle({ Title = "Auto Forage & Scavenge", Icon = "leaf", Value = state.autoForageScavenge, Callback = function(v: boolean) state.autoForageScavenge = v autoSave() end })

	local EspTab = Window:Tab({ Title = "ESP & Radar", Icon = "eye" })
	EspTab:Section({ Title = "Enemy ESP" })
	EspTab:Toggle({ Title = "Enable Enemy ESP", Icon = "eye", Value = state.espPlayers, Callback = function(v: boolean) state.espPlayers = v autoSave() end })
	EspTab:Toggle({ Title = "Boxes", Icon = "square", Value = state.espBoxes, Callback = function(v: boolean) state.espBoxes = v autoSave() end })
	EspTab:Toggle({ Title = "Names, Distance & Armor %", Icon = "tag", Value = state.espNames, Callback = function(v: boolean) state.espNames = v autoSave() end })
	EspTab:Toggle({ Title = "Show Held Weapon", Icon = "swords", Value = state.espWeapon, Callback = function(v: boolean) state.espWeapon = v autoSave() end })
	EspTab:Toggle({ Title = "Health Bars", Icon = "heart", Value = state.espHealth, Callback = function(v: boolean) state.espHealth = v autoSave() end })
	EspTab:Toggle({ Title = "Tracers", Icon = "activity", Value = state.espTracers, Callback = function(v: boolean) state.espTracers = v autoSave() end })
	EspTab:Toggle({ Title = "Highlight Chams", Icon = "sparkles", Value = state.espChams, Callback = function(v: boolean) state.espChams = v autoSave() end })
	EspTab:Toggle({ Title = "Skip Teammates", Icon = "shield", Value = state.espTeamCheck, Callback = function(v: boolean) state.espTeamCheck = v autoSave() end })

	EspTab:Section({ Title = "World & Radar" })
	EspTab:Toggle({ Title = "Chest ESP (Color by Kind/Tier)", Icon = "package", Value = state.espChests, Callback = function(v: boolean) state.espChests = v autoSave() end })
	EspTab:Toggle({ Title = "Chests: Closed Only", Icon = "lock", Value = state.espChestsOnlyClosed, Callback = function(v: boolean) state.espChestsOnlyClosed = v autoSave() end })
	EspTab:Toggle({ Title = "Ground Pickup ESP", Icon = "sparkles", Value = state.espPickups, Callback = function(v: boolean) state.espPickups = v autoSave() end })
	EspTab:Dropdown({ Title = "Pickup ESP Min Tier", Values = { "COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY" }, Value = state.espPickupsMinTier, Callback = function(v: string) state.espPickupsMinTier = v autoSave() end })
	EspTab:Toggle({ Title = "BearTrap Warning ESP", Icon = "triangle-alert", Value = state.espTraps, Callback = function(v: boolean) state.espTraps = v autoSave() end })
	EspTab:Toggle({ Title = "2D Mini-Radar", Icon = "radar", Value = state.radarEnabled, Callback = function(v: boolean) state.radarEnabled = v autoSave() end })

	local MatchTab = Window:Tab({ Title = "Lobby & AFK", Icon = "trophy" })
	local statusPara = MatchTab:Paragraph({
		Title = "Live Match & Bot Telemetry",
		Desc = "Loading telemetry...",
	})
	MatchTab:Section({ Title = "Lobby Progression & Auto-Requeue" })
	MatchTab:Toggle({ Title = "Auto Queue Solo in Lobby", Icon = "play", Value = state.autoQueue, Callback = function(v: boolean) state.autoQueue = v autoSave() end })
	MatchTab:Toggle({ Title = "Auto Open Pending Card Chests", Icon = "package", Value = state.autoOpenCards, Callback = function(v: boolean) state.autoOpenCards = v autoSave() end })
	MatchTab:Toggle({ Title = "Auto Upgrade Active Role", Icon = "sparkles", Value = state.autoUpgradeRole, Callback = function(v: boolean) state.autoUpgradeRole = v autoSave() end })
	MatchTab:Button({ Title = "Run Lobby Open Cards & Upgrade Now", Icon = "sparkles", Callback = function() runLobbyAutomation() end })
	MatchTab:Button({ Title = "Leave Current Match", Icon = "log-out", Callback = function() fireRemote("MatchLeave") end })

	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(function()
				local mapName = MatchFolder and tostring(MatchFolder:GetAttribute("MapName") or "Lobby") or "Lobby"
				local phase = MatchFolder and tostring(MatchFolder:GetAttribute("Phase") or "idle") or "idle"
				local alive = MatchFolder and tostring(MatchFolder:GetAttribute("Alive") or 0) or "0"
				local total = MatchFolder and tostring(MatchFolder:GetAttribute("Total") or 0) or "0"
				local mode = MatchFolder and tostring(MatchFolder:GetAttribute("Mode") or "solo") or "solo"
				local role = tostring(LocalPlayer:GetAttribute("Role") or "none")
				local rLvl = tostring(LocalPlayer:GetAttribute("RoleLevel") or 1)
				local myChar = getMyChar()
				local kills = myChar and tostring(myChar:GetAttribute("Kills") or 0) or "0"

				statusPara:SetDesc(string.format(
					"Map: %s (%s) | Phase: %s\nAlive: %s / %s | Kills: %s\nRole: %s (Lv.%s) | Bot: %s",
					mapName, mode, phase, alive, total, kills, role, rLvl, botStatusText
				))
				overlay.SetSubtitle(string.format("SG v4.0 • %s • %s/%s • %s", mapName, alive, total, botStatusText))
			end)
			task.wait(1.2)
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

	WindUI:Notify({
		Title = "Newsoyes Hub  •  Survival Games v4.0",
		Content = "อัปเกรดเป็น Flagship v4.0 (Legit + Human-like Smart Bot) สำเร็จ!",
		Icon = "crown",
		Duration = 3.5,
	})
end

return SurvivalGames
