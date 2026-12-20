-- ============================================================
--  Newsoyes Hub | Spin and Hide — Flagship OP Edition
--  Team: Newsoyes
--  Universe: 10775439496 | Place: 122378709558996
-- ============================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local SpinAndHide = {}

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		-- Combat / Aimbot
		aimLock = true,
		aimSticky = true,
		aimHoldRmb = true,
		aimToggleKey = "Q",
		aimMode = "Instant",
		aimSmooth = 1.0,
		aimPart = "Head",
		aimFov = 220,
		aimMaxDist = 500,
		aimVisCheck = false,
		aimPrediction = true,
		aimPredFactor = 0.12,
		showFovCircle = true,
		autoAssassinate = true,
		autoMeleeRange = 14,
		autoPickupGuns = true,

		-- Survivor & Escape
		autoDodgeShooter = false,
		dodgeDistance = 42,
		rageTpEscape = false,
		autoInteract = true,
		antiTired = true,

		-- ESP & Radar
		espEnabled = true,
		espBoxes = true,
		espNames = true,
		espHealth = true,
		espTracers = true,
		espChams = true,
		espFloorGuns = true,
		radarEnabled = true,
		radarSize = 145,
		radarRange = 220,

		-- Rewards & Auto
		autoClaimRewards = true,
		autoUnAfk = true,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

function SpinAndHide.Init(ctx: any)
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
		Title = "Newsoyes Hub  •  Spin and Hide",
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

	Window:Tag({ Title = "v" .. entry.version, Icon = "sparkles", Color = Color3.fromHex("#7C4DFF") })
	Window:Tag({ Title = "OP EDITION", Icon = "activity", Color = Color3.fromHex("#22C55E") })

	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})
	overlay.SetSubtitle("Spin and Hide  •  Team Newsoyes")

	local engine = UF.AttachEngine(maid, state)
	if state.fullbright then engine.ApplyFullbright(true) end
	if state.fpsBoost then engine.ApplyFpsBoost(true) end

	-- ============================================================
	--  Game References & Role Detection
	-- ============================================================
	local SpinShared = ReplicatedStorage:FindFirstChild("SpinShared")
	local RemotesFolder = SpinShared and SpinShared:FindFirstChild("Remotes")
	local RoundState = SpinShared and SpinShared:FindFirstChild("RoundState")

	local function getRemote(name: string): Instance?
		if not RemotesFolder then
			SpinShared = ReplicatedStorage:FindFirstChild("SpinShared")
			RemotesFolder = SpinShared and SpinShared:FindFirstChild("Remotes")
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

	local function isPlayerShooter(plr: Player): boolean
		if not RoundState then
			SpinShared = ReplicatedStorage:FindFirstChild("SpinShared")
			RoundState = SpinShared and SpinShared:FindFirstChild("RoundState")
		end
		if not RoundState then return false end
		local s1 = RoundState:GetAttribute("ShooterId")
		local s2 = RoundState:GetAttribute("ShooterId2")
		local sn1 = tostring(RoundState:GetAttribute("ShooterName") or "")
		local sn2 = tostring(RoundState:GetAttribute("ShooterName2") or "")
		if (type(s1) == "number" and s1 ~= 0 and plr.UserId == s1)
			or (type(s2) == "number" and s2 ~= 0 and plr.UserId == s2)
			or (sn1 ~= "" and plr.Name == sn1)
			or (sn2 ~= "" and plr.Name == sn2) then
			return true
		end
		return false
	end

	local function amIShooter(): boolean
		return isPlayerShooter(LocalPlayer)
	end

	local function getMyRoot(): BasePart?
		local c = LocalPlayer.Character
		return c and (c:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
	end

	local function getMyHum(): Humanoid?
		local c = LocalPlayer.Character
		return c and c:FindFirstChildOfClass("Humanoid") or nil
	end

	local function isValidCombatTarget(plr: Player): boolean
		if plr == LocalPlayer then return false end
		local ch = plr.Character
		if not ch then return false end
		local hum = ch:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return false end
		local hrp = ch:FindFirstChild("HumanoidRootPart")
		if not hrp or not hrp:IsA("BasePart") then return false end
		-- If I am Shooter -> target Survivors; if I am Survivor -> target Shooter(s)
		local iAmShooter = amIShooter()
		local theyAreShooter = isPlayerShooter(plr)
		if iAmShooter then
			return not theyAreShooter
		else
			return theyAreShooter
		end
	end

	local function getTargetPart(ch: Model): BasePart?
		local p = ch:FindFirstChild(state.aimPart or "Head")
		if p and p:IsA("BasePart") then return p end
		return (ch:FindFirstChild("Head") or ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("HumanoidRootPart")) :: BasePart?
	end

	local function isVisible(origin: Vector3, part: BasePart, ch: Model): boolean
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local excl = {}
		if LocalPlayer.Character then table.insert(excl, LocalPlayer.Character) end
		params.FilterDescendantsInstances = excl
		local res = Workspace:Raycast(origin, part.Position - origin, params)
		if not res then return true end
		return res.Instance:IsDescendantOf(ch)
	end

	local function findBestAimTarget(cam: Camera): (Player?, BasePart?)
		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local bestPlr: Player? = nil
		local bestPart: BasePart? = nil
		local bestScore = math.huge

		for _, plr in ipairs(Players:GetPlayers()) do
			if isValidCombatTarget(plr) and plr.Character then
				local part = getTargetPart(plr.Character)
				if part then
					local dist = (part.Position - cam.CFrame.Position).Magnitude
					if dist <= state.aimMaxDist then
						local sp, onScreen = cam:WorldToViewportPoint(part.Position)
						if onScreen and sp.Z > 0 then
							local fovDist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
							if fovDist <= state.aimFov then
								if not state.aimVisCheck or isVisible(cam.CFrame.Position, part, plr.Character) then
									local score = fovDist + dist * 0.1
									if score < bestScore then
										bestScore = score
										bestPlr = plr
										bestPart = part
									end
								end
							end
						end
					end
				end
			end
		end
		return bestPlr, bestPart
	end

	-- ============================================================
	--  Hard Sticky Aim Lock Loop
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

	local stickyPlayer: Player? = nil
	local aimToggleActive = false

	maid:Connect(UserInputService.InputBegan, function(input: InputObject, gp: boolean)
		if gp then return end
		local keyEnum = (Enum.KeyCode :: any)[state.aimToggleKey or "Q"]
		if keyEnum and input.KeyCode == keyEnum then
			aimToggleActive = not aimToggleActive
			if not aimToggleActive then
				stickyPlayer = nil
			end
		end
	end)

	maid:BindRenderStep("SpinHide_AimLock", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		if fovCircle then
			fovCircle.Visible = state.aimLock and state.showFovCircle
			fovCircle.Position = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
			fovCircle.Radius = state.aimFov
		end

		if not state.aimLock then
			stickyPlayer = nil
			return
		end

		local rmbDown = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		local engaged = aimToggleActive or (not state.aimHoldRmb) or rmbDown
		if not engaged then
			stickyPlayer = nil
			return
		end

		local part: BasePart? = nil
		if state.aimSticky and stickyPlayer and stickyPlayer.Parent and isValidCombatTarget(stickyPlayer) and stickyPlayer.Character then
			local spPart = getTargetPart(stickyPlayer.Character)
			if spPart and (spPart.Position - cam.CFrame.Position).Magnitude <= state.aimMaxDist then
				part = spPart
			else
				stickyPlayer = nil
			end
		end

		if not part then
			local foundPlr, foundPart = findBestAimTarget(cam)
			stickyPlayer = foundPlr
			part = foundPart
		end

		if part then
			local aimPos = part.Position
			if state.aimPrediction then
				aimPos = aimPos + (part.AssemblyLinearVelocity * (state.aimPredFactor or 0.12))
			end
			local targetCf = CFrame.lookAt(cam.CFrame.Position, aimPos)
			if state.aimMode == "Instant" or state.aimSmooth >= 0.99 then
				cam.CFrame = targetCf
			else
				cam.CFrame = cam.CFrame:Lerp(targetCf, math.clamp(state.aimSmooth, 0.05, 1))
			end
		end
	end)

	-- ============================================================
	--  Combat, Escape, Auto-Pickup & Rewards Loop
	-- ============================================================
	local function triggerPrompt(pp: ProximityPrompt)
		if type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, pp)
		else
			pcall(function()
				pp:InputHoldBegin()
				task.wait(math.min(pp.HoldDuration or 0, 0.15))
				pp:InputHoldEnd()
			end)
		end
	end

	local lastRewardTick = 0
	local lastAssassinateAt = 0

	maid:Spawn(function()
		while maid:IsAlive() do
			local root = getMyRoot()
			local hum = getMyHum()
			local now = os.clock()

			if root and hum and hum.Health > 0 then
				-- Anti-Tired / Push Cooldown clear
				if state.antiTired then
					local ch = LocalPlayer.Character
					if ch and ch:GetAttribute("PushTiredUntil") then
						pcall(function() ch:SetAttribute("PushTiredUntil", 0) end)
					end
				end

				-- Auto-Assassinate / Melee when close to target
				if state.autoAssassinate and (now - lastAssassinateAt > 0.35) then
					for _, plr in ipairs(Players:GetPlayers()) do
						if isValidCombatTarget(plr) and plr.Character then
							local eRoot = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
							if eRoot and (eRoot.Position - root.Position).Magnitude <= state.autoMeleeRange then
								lastAssassinateAt = now
								fireRemote("Assassinate", plr)
								fireRemote("Melee", plr.Character)
								break
							end
						end
					end
				end

				-- Auto-Dodge Shooter (when Survivor)
				if state.autoDodgeShooter and not amIShooter() then
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= LocalPlayer and isPlayerShooter(plr) and plr.Character then
							local sRoot = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
							if sRoot then
								local diff = root.Position - sRoot.Position
								if diff.Magnitude < state.dodgeDistance and diff.Magnitude > 0.1 then
									if state.rageTpEscape then
										root.CFrame = CFrame.new(root.Position + diff.Unit * 55 + Vector3.new(0, 6, 0))
									else
										hum:MoveTo(root.Position + diff.Unit * 32)
									end
									break
								end
							end
						end
					end
				end

				-- Auto-Pickup Floor Guns
				if state.autoPickupGuns then
					local floorGuns = Workspace:FindFirstChild("FloorGuns")
					if floorGuns then
						for _, gModel in ipairs(floorGuns:GetChildren()) do
							local pos = gModel:IsA("Model") and gModel:GetPivot().Position or (gModel:IsA("BasePart") and gModel.Position or nil)
							if pos and (pos - root.Position).Magnitude <= 16 then
								local pp = gModel:FindFirstChildWhichIsA("ProximityPrompt", true)
								if pp and pp.Enabled then
									triggerPrompt(pp)
									break
								end
							end
						end
					end
				end

				-- Auto-Interact nearby Doors / LightsOut
				if state.autoInteract then
					local mapFolder = Workspace:FindFirstChild("Map")
					if mapFolder then
						for _, d in ipairs(mapFolder:GetDescendants()) do
							if d:IsA("ProximityPrompt") and d.Enabled then
								local p = d.Parent
								local pos = p and (p:IsA("BasePart") and p.Position or (p:IsA("Attachment") and p.WorldPosition or nil))
								if pos and (pos - root.Position).Magnitude <= (d.MaxActivationDistance + 1) then
									triggerPrompt(d)
									break
								end
							end
						end
					end
				end
			end

			-- Periodic Rewards & Anti-AFK
			if now - lastRewardTick > 10 then
				lastRewardTick = now
				if state.autoUnAfk then
					fireRemote("SetAfk", false)
				end
				if state.autoClaimRewards then
					invokeRemote("LevelRewardAction", "claimAll")
					invokeRemote("RetentionAction", "claim")
				end
			end

			task.wait(0.2)
		end
	end)

	-- ============================================================
	--  Hyper-Accurate 8-Corner Role ESP & 2D Radar
	-- ============================================================
	type EspObj = {
		box: any,
		name: any,
		hpBg: any,
		hpBar: any,
		tracer: any,
		highlight: Highlight?,
	}
	local esps: { [Player]: EspObj } = {}
	local gunLabels: { any } = {}
	for i = 1, 20 do
		gunLabels[i] = maid:AddDrawing("Text", {
			Visible = false,
			Size = 14,
			Center = true,
			Outline = true,
			Color = Color3.fromRGB(250, 204, 21),
			Text = "",
		})
	end

	local radarBg = maid:AddDrawing("Square", { Visible = false, Filled = true, Color = Color3.fromRGB(14, 18, 28), Transparency = 0.78, Thickness = 1 })
	local radarBorder = maid:AddDrawing("Square", { Visible = false, Filled = false, Color = Color3.fromRGB(0, 229, 255), Transparency = 0.85, Thickness = 1.5 })
	local radarCenterDot = maid:AddDrawing("Circle", { Visible = false, Filled = true, Radius = 3, Color = Color3.fromRGB(0, 229, 255) })
	local radarDots: { any } = {}
	for i = 1, 32 do
		radarDots[i] = maid:AddDrawing("Circle", { Visible = false, Filled = true, Radius = 3.5, Color = Color3.fromRGB(34, 197, 94) })
	end

	local function removeEsp(plr: Player)
		local obj = esps[plr]
		if not obj then return end
		pcall(function() obj.box.Visible = false obj.box:Remove() end)
		pcall(function() obj.name.Visible = false obj.name:Remove() end)
		pcall(function() obj.hpBg.Visible = false obj.hpBg:Remove() end)
		pcall(function() obj.hpBar.Visible = false obj.hpBar:Remove() end)
		pcall(function() obj.tracer.Visible = false obj.tracer:Remove() end)
		if obj.highlight then pcall(function() obj.highlight:Destroy() end) end
		esps[plr] = nil
	end

	maid:Add(function()
		for p in pairs(esps) do removeEsp(p) end
	end)

	local function getOrCreateEsp(plr: Player): EspObj
		local obj = esps[plr]
		if obj then return obj end
		obj = {
			box = maid:AddDrawing("Square", { Visible = false, Filled = false, Thickness = 1.6, Color = Color3.fromRGB(74, 222, 128) }),
			name = maid:AddDrawing("Text", { Visible = false, Size = 13, Center = true, Outline = true, Color = Color3.new(1, 1, 1) }),
			hpBg = maid:AddDrawing("Square", { Visible = false, Filled = true, Color = Color3.fromRGB(15, 15, 20), Transparency = 0.7 }),
			hpBar = maid:AddDrawing("Square", { Visible = false, Filled = true, Color = Color3.fromRGB(34, 197, 94) }),
			tracer = maid:AddDrawing("Line", { Visible = false, Thickness = 1.3, Color = Color3.fromRGB(244, 63, 94), Transparency = 0.75 }),
			highlight = nil,
		}
		esps[plr] = obj
		return obj
	end

	local function computeAccurateBox(cam: Camera, model: Model): (boolean, number, number, number, number, number)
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
					local sp, on = cam:WorldToViewportPoint(cf * Vector3.new(sx * hx, sy * hy, sz * hz))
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
		if not anyOn or minX >= maxX or minY >= maxY then return false, 0, 0, 0, 0, 0 end
		return true, minX, minY, math.max(maxX - minX, 8), math.max(maxY - minY, 12), (minX + maxX) * 0.5
	end

	maid:BindRenderStep("SpinHide_ESP", Enum.RenderPriority.Camera.Value + 2, function()
		local cam = Workspace.CurrentCamera
		local myRoot = getMyRoot()
		if not cam or not myRoot then return end
		local vp = cam.ViewportSize

		local activePlrs: { [Player]: boolean } = {}
		if state.espEnabled then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer and plr.Character then
					local ch = plr.Character
					local hrp = ch:FindFirstChild("HumanoidRootPart") :: BasePart?
					local hum = ch:FindFirstChildOfClass("Humanoid")
					if hrp and hum and hum.Health > 0 then
						activePlrs[plr] = true
						local obj = getOrCreateEsp(plr)
						local isShooter = isPlayerShooter(plr)
						local isLocked = (stickyPlayer == plr)
						local color = if isLocked then Color3.fromRGB(0, 229, 255)
							elseif isShooter then Color3.fromRGB(244, 63, 94)
							else Color3.fromRGB(74, 222, 128)

						local dist = (hrp.Position - myRoot.Position).Magnitude
						local okBox, x, y, w, h, centerX = computeAccurateBox(cam, ch)
						if okBox then
							local hpRatio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
							obj.box.Visible = state.espBoxes
							obj.box.Color = color
							obj.box.Thickness = (isShooter or isLocked) and 2.4 or 1.4
							obj.box.Position = Vector2.new(x, y)
							obj.box.Size = Vector2.new(w, h)

							if state.espNames then
								local roleTag = isShooter and "[SHOOTER] " or ""
								local lockTag = isLocked and "[LOCKED] " or ""
								obj.name.Visible = true
								obj.name.Color = color
								obj.name.Position = Vector2.new(centerX, y - 16)
								obj.name.Text = string.format("%s%s%s [%dm]", lockTag, roleTag, plr.Name, math.floor(dist))
							else
								obj.name.Visible = false
							end

							if state.espHealth then
								obj.hpBg.Visible = true
								obj.hpBg.Position = Vector2.new(x - 6, y)
								obj.hpBg.Size = Vector2.new(4, h)
								obj.hpBar.Visible = true
								obj.hpBar.Color = Color3.fromRGB(math.floor(255 * (1 - hpRatio)), math.floor(220 * hpRatio), 60)
								obj.hpBar.Position = Vector2.new(x - 5, y + h * (1 - hpRatio))
								obj.hpBar.Size = Vector2.new(2, math.max(h * hpRatio, 1))
							else
								obj.hpBg.Visible = false
								obj.hpBar.Visible = false
							end

							if state.espTracers and (isShooter or amIShooter() or isLocked) then
								obj.tracer.Visible = true
								obj.tracer.Color = color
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
							if not obj.highlight or obj.highlight.Parent ~= ch then
								if obj.highlight then pcall(function() obj.highlight:Destroy() end) end
								local hl = Instance.new("Highlight")
								hl.Name = "NewsoyesSpinCham"
								hl.FillTransparency = 0.55
								hl.OutlineTransparency = 0.05
								hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
								hl.Parent = ch
								obj.highlight = hl
							end
							obj.highlight.FillColor = color
							obj.highlight.OutlineColor = Color3.new(1, 1, 1)
						elseif obj.highlight then
							pcall(function() obj.highlight:Destroy() end)
							obj.highlight = nil
						end
					end
				end
			end
		end

		for p in pairs(esps) do
			if not activePlrs[p] then removeEsp(p) end
		end

		-- Floor Guns ESP
		local gIdx = 0
		if state.espFloorGuns then
			local floorGuns = Workspace:FindFirstChild("FloorGuns")
			if floorGuns then
				for _, gModel in ipairs(floorGuns:GetChildren()) do
					if gIdx >= 20 then break end
					local pos = gModel:IsA("Model") and gModel:GetPivot().Position or (gModel:IsA("BasePart") and gModel.Position or nil)
					if pos then
						local sp, on = cam:WorldToViewportPoint(pos + Vector3.new(0, 1.5, 0))
						if on and sp.Z > 0 then
							gIdx += 1
							local lbl = gunLabels[gIdx]
							lbl.Visible = true
							lbl.Position = Vector2.new(sp.X, sp.Y)
							lbl.Text = string.format("[GUN] %s (%dm)", gModel.Name, math.floor((pos - myRoot.Position).Magnitude))
						end
					end
				end
			end
		end
		for i = gIdx + 1, 20 do gunLabels[i].Visible = false end

		-- 2D Mini-Radar
		if state.radarEnabled then
			local sz = state.radarSize
			local ox, oy = 20, vp.Y - sz - 24
			local cx, cy = ox + sz * 0.5, oy + sz * 0.5
			radarBg.Visible = true radarBg.Position = Vector2.new(ox, oy) radarBg.Size = Vector2.new(sz, sz)
			radarBorder.Visible = true radarBorder.Position = Vector2.new(ox, oy) radarBorder.Size = Vector2.new(sz, sz)
			radarCenterDot.Visible = true radarCenterDot.Position = Vector2.new(cx, cy)

			local look = cam.CFrame.LookVector
			local yaw = math.atan2(-look.X, -look.Z)
			local cosY, sinY = math.cos(yaw), math.sin(yaw)
			local scale = (sz * 0.46) / math.max(state.radarRange, 20)
			local dIdx = 0
			for _, plr in ipairs(Players:GetPlayers()) do
				if dIdx >= 32 then break end
				if plr ~= LocalPlayer and plr.Character then
					local hrp = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local hum = plr.Character:FindFirstChildOfClass("Humanoid")
					if hrp and hum and hum.Health > 0 then
						local rel = hrp.Position - myRoot.Position
						local rx = math.clamp((rel.X * cosY - rel.Z * sinY) * scale, -sz * 0.47, sz * 0.47)
						local rz = math.clamp((rel.X * sinY + rel.Z * cosY) * scale, -sz * 0.47, sz * 0.47)
						dIdx += 1
						local dot = radarDots[dIdx]
						local isSh = isPlayerShooter(plr)
						dot.Visible = true
						dot.Color = isSh and Color3.fromRGB(244, 63, 94) or Color3.fromRGB(74, 222, 128)
						dot.Radius = isSh and 4.5 or 3
						dot.Position = Vector2.new(cx + rx, cy + rz)
					end
				end
			end
			for i = dIdx + 1, 32 do radarDots[i].Visible = false end
		else
			radarBg.Visible = false radarBorder.Visible = false radarCenterDot.Visible = false
			for i = 1, 32 do radarDots[i].Visible = false end
		end
	end)

	-- ============================================================
	--  UI Tabs
	-- ============================================================
	local CombatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })
	CombatTab:Section({ Title = "Hard Sticky Aim Lock (Role-Aware)" })
	CombatTab:Toggle({ Title = "Enable Hard Aim Lock", Icon = "crosshair", Value = state.aimLock, Callback = function(v: boolean) state.aimLock = v autoSave() end })
	CombatTab:Toggle({ Title = "Sticky Lock (Stay Glued Until Dead)", Icon = "lock", Value = state.aimSticky, Callback = function(v: boolean) state.aimSticky = v autoSave() end })
	CombatTab:Toggle({ Title = "Hold Right-Click (or Press Q to Toggle)", Icon = "mouse-pointer", Value = state.aimHoldRmb, Callback = function(v: boolean) state.aimHoldRmb = v autoSave() end })
	CombatTab:Dropdown({ Title = "Aim Mode", Values = { "Instant", "Smooth" }, Value = state.aimMode, Callback = function(v: string) state.aimMode = v autoSave() end })
	CombatTab:Dropdown({ Title = "Aim Part", Values = { "Head", "UpperTorso", "HumanoidRootPart" }, Value = state.aimPart, Callback = function(v: string) state.aimPart = v autoSave() end })
	CombatTab:Slider({ Title = "Smoothness (1.0 = Hard Lock)", Step = 0.02, Value = { Min = 0.05, Max = 1.0, Default = state.aimSmooth }, Callback = function(v: number) state.aimSmooth = v autoSave() end })
	CombatTab:Slider({ Title = "Aim FOV Radius", Step = 5, Value = { Min = 40, Max = 500, Default = state.aimFov }, Callback = function(v: number) state.aimFov = v autoSave() end })
	CombatTab:Toggle({ Title = "Show FOV Circle", Icon = "circle", Value = state.showFovCircle, Callback = function(v: boolean) state.showFovCircle = v autoSave() end })
	CombatTab:Toggle({ Title = "Velocity Prediction", Icon = "target", Value = state.aimPrediction, Callback = function(v: boolean) state.aimPrediction = v autoSave() end })
	CombatTab:Toggle({ Title = "Visibility Check", Icon = "eye", Value = state.aimVisCheck, Callback = function(v: boolean) state.aimVisCheck = v autoSave() end })

	CombatTab:Section({ Title = "Melee, Assassinate & Floor Guns" })
	CombatTab:Toggle({ Title = "Auto Assassinate / Melee Aura", Icon = "swords", Value = state.autoAssassinate, Callback = function(v: boolean) state.autoAssassinate = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Pickup Floor Guns", Icon = "package", Value = state.autoPickupGuns, Callback = function(v: boolean) state.autoPickupGuns = v autoSave() end })
	CombatTab:Button({
		Title = "TP Behind Shooter (Backstab!)",
		Icon = "crosshair",
		Callback = function()
			local root = getMyRoot()
			if not root then return end
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer and isPlayerShooter(plr) and plr.Character then
					local sRoot = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if sRoot then
						root.CFrame = sRoot.CFrame * CFrame.new(0, 0, 3.5)
						return
					end
				end
			end
		end,
	})

	local SurvTab = Window:Tab({ Title = "Survivor", Icon = "shield" })
	SurvTab:Section({ Title = "Auto Escape & Survival" })
	SurvTab:Toggle({ Title = "Auto Dodge Shooter", Icon = "shield", Value = state.autoDodgeShooter, Callback = function(v: boolean) state.autoDodgeShooter = v autoSave() end })
	SurvTab:Slider({ Title = "Dodge Danger Distance", Step = 2, Value = { Min = 15, Max = 100, Default = state.dodgeDistance }, Callback = function(v: number) state.dodgeDistance = v autoSave() end })
	SurvTab:Toggle({ Title = "Rage TP Escape (Instant Blink Away)", Icon = "zap", Value = state.rageTpEscape, Callback = function(v: boolean) state.rageTpEscape = v autoSave() end })
	SurvTab:Toggle({ Title = "Auto Interact (Doors / LightsOut)", Icon = "zap", Value = state.autoInteract, Callback = function(v: boolean) state.autoInteract = v autoSave() end })
	SurvTab:Toggle({ Title = "Anti-Tired / No Push Cooldown", Icon = "activity", Value = state.antiTired, Callback = function(v: boolean) state.antiTired = v autoSave() end })
	SurvTab:Button({
		Title = "TP to Nearest Floor Gun",
		Icon = "compass",
		Callback = function()
			local root = getMyRoot()
			local fg = Workspace:FindFirstChild("FloorGuns")
			if not root or not fg then return end
			for _, gModel in ipairs(fg:GetChildren()) do
				local pos = gModel:IsA("Model") and gModel:GetPivot().Position or (gModel:IsA("BasePart") and gModel.Position or nil)
				if pos then
					root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
					return
				end
			end
		end,
	})
	SurvTab:Button({
		Title = "TP to Safe High Spot (+60Y)",
		Icon = "arrow-up",
		Callback = function()
			local root = getMyRoot()
			if root then root.CFrame = root.CFrame + Vector3.new(0, 60, 0) end
		end,
	})

	local EspTab = Window:Tab({ Title = "ESP & Radar", Icon = "eye" })
	EspTab:Toggle({ Title = "Enable Role ESP (Shooter=Red, Survivor=Green)", Icon = "eye", Value = state.espEnabled, Callback = function(v: boolean) state.espEnabled = v autoSave() end })
	EspTab:Toggle({ Title = "8-Corner Accurate Boxes", Icon = "square", Value = state.espBoxes, Callback = function(v: boolean) state.espBoxes = v autoSave() end })
	EspTab:Toggle({ Title = "Names & Role Tags", Icon = "tag", Value = state.espNames, Callback = function(v: boolean) state.espNames = v autoSave() end })
	EspTab:Toggle({ Title = "Health Bars", Icon = "heart", Value = state.espHealth, Callback = function(v: boolean) state.espHealth = v autoSave() end })
	EspTab:Toggle({ Title = "Tracers to Shooter / Targets", Icon = "activity", Value = state.espTracers, Callback = function(v: boolean) state.espTracers = v autoSave() end })
	EspTab:Toggle({ Title = "Role Highlight Chams", Icon = "sparkles", Value = state.espChams, Callback = function(v: boolean) state.espChams = v autoSave() end })
	EspTab:Toggle({ Title = "Floor Guns ESP (Gold)", Icon = "package", Value = state.espFloorGuns, Callback = function(v: boolean) state.espFloorGuns = v autoSave() end })
	EspTab:Toggle({ Title = "2D Mini-Radar", Icon = "radar", Value = state.radarEnabled, Callback = function(v: boolean) state.radarEnabled = v autoSave() end })

	local RoundTab = Window:Tab({ Title = "Round & Rewards", Icon = "trophy" })
	local statusPara = RoundTab:Paragraph({ Title = "Live Round Status", Desc = "Loading..." })
	RoundTab:Toggle({ Title = "Auto Claim Level & Playtime Rewards", Icon = "sparkles", Value = state.autoClaimRewards, Callback = function(v: boolean) state.autoClaimRewards = v autoSave() end })
	RoundTab:Toggle({ Title = "Auto Un-AFK (Always Join Rounds)", Icon = "play", Value = state.autoUnAfk, Callback = function(v: boolean) state.autoUnAfk = v autoSave() end })
	RoundTab:Button({ Title = "Claim Lobby Obby Reward", Icon = "trophy", Callback = function() fireRemote("ObbyBeat") end })
	RoundTab:Button({ Title = "Return to Lobby", Icon = "log-out", Callback = function() fireRemote("GoLobby") end })

	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(function()
				local mapName = RoundState and tostring(RoundState:GetAttribute("MapName") or "Lobby") or "Lobby"
				local phase = RoundState and tostring(RoundState:GetAttribute("Phase") or "Idle") or "Idle"
				local mode = RoundState and tostring(RoundState:GetAttribute("Mode") or "-") or "-"
				local shooter = RoundState and tostring(RoundState:GetAttribute("ShooterName") or "-") or "-"
				local alive = RoundState and tostring(RoundState:GetAttribute("Alive") or 0) or "0"
				local cash = tostring(LocalPlayer:GetAttribute("Cash") or 0)
				local lvl = tostring(LocalPlayer:GetAttribute("Level") or 1)
				local myRole = amIShooter() and "SHOOTER" or "SURVIVOR"

				statusPara:SetDesc(string.format(
					"Map: %s (%s) | Phase: %s\nShooter: %s | Alive: %s\nYour Role: %s | Cash: $%s | Lv.%s",
					mapName, mode, phase, shooter, alive, myRole, cash, lvl
				))
				overlay.SetSubtitle(string.format("Spin & Hide • %s • %s • Shooter: %s", mapName, myRole, shooter))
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
		Title = "Newsoyes Hub  •  Spin and Hide",
		Content = "โหลดโมดูล Spin and Hide OP Edition สำเร็จโดย Team Newsoyes!",
		Icon = "crown",
		Duration = 3,
	})
end

return SpinAndHide
