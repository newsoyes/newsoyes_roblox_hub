-- Newsoyes Hub v3.0 | Universal Hub Module (ใช้ได้ทุกแมพบน Roblox)

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local UniversalGame = {}

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		aimEnabled = false,
		aimSticky = true,
		aimHoldRmb = true,
		aimToggleKey = "Q",
		aimMode = "Instant",
		aimSmooth = 1.0,
		aimPart = "Head",
		aimFov = 200,
		aimMaxDist = 500,
		aimTeamCheck = true,
		aimVisCheck = false,
		aimPrediction = false,
		aimPredFactor = 0.14,
		aimShowFov = true,
		aimTargetNpcs = false,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

function UniversalGame.Init(ctx: any)
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local I18n = ctx.I18n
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
		Title = "Newsoyes Hub  •  Universal",
		Author = "Team Newsoyes",
		Icon = "globe",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(620, 445),
		MinSize = Vector2.new(500, 350),
		MaxSize = Vector2.new(860, 620),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 165,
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
		Title = "v" .. entry.version,
		Icon = "sparkles",
		Color = Color3.fromHex("#7C4DFF"),
	})

	Window:Tag({
		Title = "UNIVERSAL",
		Icon = "globe",
		Color = Color3.fromHex("#00E5FF"),
	})

	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})
	overlay.SetSubtitle(string.format("Universal Hub  •  Place %d  •  %s", game.PlaceId, activeProfile))

	local engine = UF.AttachEngine(maid, state)
	if state.fullbright then
		engine.ApplyFullbright(true)
	end
	if state.fpsBoost then
		engine.ApplyFpsBoost(true)
	end

	local companion = ctx.Companion.Attach(maid, {
		version = entry.version,
		getEnabled = function()
			return g.companionEnabled ~= false
		end,
		getUrl = function()
			return g.companionUrl or "ws://127.0.0.1:8765"
		end,
		getTelemetry = function()
			local lp = Players.LocalPlayer
			return {
				gameId = entry.id,
				gameName = entry.name,
				zone = "UNIVERSAL",
				player = if lp then lp.DisplayName else "-",
				username = if lp then lp.Name else "-",
				profile = activeProfile,
				toggles = {
					walkSpeedEnabled = state.walkSpeedEnabled,
					flyEnabled = state.flyEnabled,
					noclip = state.noclip,
					fullbright = state.fullbright,
					playerEsp = state.playerEsp,
					antiAfk = state.antiAfk,
				},
			}
		end,
		onCommand = function(action: string, data: { [string]: any })
			if action == "set_toggle" and type(data.key) == "string" and type(state[data.key]) == "boolean" then
				state[data.key] = data.value == true
				if data.key == "fullbright" then
					engine.ApplyFullbright(state.fullbright)
				elseif data.key == "flyEnabled" and not state.flyEnabled then
					engine.StopFly()
				end
				autoSave()
			elseif action == "test_webhook" and ctx.Webhook.IsValidUrl(g.webhookUrl) then
				task.spawn(ctx.Webhook.SendTest, g.webhookUrl)
			end
		end,
	})

	-- ============================================================
	--  Universal Aimbot Engine (Works in Any Game)
	-- ============================================================
	local fovCircle = maid:AddDrawing("Circle", {
		Visible = false,
		Radius = state.aimFov,
		Thickness = 1.5,
		Color = Color3.fromRGB(0, 229, 255),
		Transparency = 0.75,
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

	local function isEnemyChar(model: Model): boolean
		if not model or not model:IsA("Model") then return false end
		local myChar = LocalPlayer.Character
		if model == myChar then return false end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return false end
		local plr = Players:GetPlayerFromCharacter(model)
		if plr then
			if state.aimTeamCheck and LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team then
				return false
			end
			return true
		end
		return state.aimTargetNpcs == true
	end

	local function getAimPart(model: Model): BasePart?
		local p = model:FindFirstChild(state.aimPart or "Head")
		if p and p:IsA("BasePart") then return p end
		return (model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")) :: BasePart?
	end

	local function isTargetVisible(origin: Vector3, part: BasePart, model: Model): boolean
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local excl = {}
		if LocalPlayer.Character then table.insert(excl, LocalPlayer.Character) end
		params.FilterDescendantsInstances = excl
		local res = Workspace:Raycast(origin, part.Position - origin, params)
		if not res then return true end
		return res.Instance:IsDescendantOf(model)
	end

	local function findBestUniversalTarget(cam: Camera): (Model?, BasePart?)
		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local bestModel: Model? = nil
		local bestPart: BasePart? = nil
		local bestScore = math.huge

		local candidates: { Model } = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and p.Character then
				table.insert(candidates, p.Character)
			end
		end
		if state.aimTargetNpcs then
			for _, c in ipairs(Workspace:GetChildren()) do
				if c:IsA("Model") and c:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(c) then
					table.insert(candidates, c)
				end
			end
		end

		for _, model in ipairs(candidates) do
			if isEnemyChar(model) then
				local part = getAimPart(model)
				if part then
					local dist = (part.Position - cam.CFrame.Position).Magnitude
					if dist <= state.aimMaxDist then
						local sp, onScreen = cam:WorldToViewportPoint(part.Position)
						if onScreen and sp.Z > 0 then
							local fovDist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
							if fovDist <= state.aimFov then
								if not state.aimVisCheck or isTargetVisible(cam.CFrame.Position, part, model) then
									local score = fovDist + dist * 0.1
									if score < bestScore then
										bestScore = score
										bestModel = model
										bestPart = part
									end
								end
							end
						end
					end
				end
			end
		end
		return bestModel, bestPart
	end

	maid:BindRenderStep("Universal_Aimbot", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		if fovCircle then
			fovCircle.Visible = state.aimEnabled and state.aimShowFov
			fovCircle.Position = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
			fovCircle.Radius = state.aimFov
		end

		if not state.aimEnabled then
			stickyTarget = nil
			return
		end

		local rmbDown = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		local engaged = aimToggleActive or (not state.aimHoldRmb) or rmbDown
		if not engaged then
			stickyTarget = nil
			return
		end

		local part: BasePart? = nil
		if state.aimSticky and stickyTarget and stickyTarget.Parent and isEnemyChar(stickyTarget) then
			local spPart = getAimPart(stickyTarget)
			if spPart and (spPart.Position - cam.CFrame.Position).Magnitude <= state.aimMaxDist then
				part = spPart
			else
				stickyTarget = nil
			end
		end

		if not part then
			local foundModel, foundPart = findBestUniversalTarget(cam)
			stickyTarget = foundModel
			part = foundPart
		end

		if part then
			local aimPos = part.Position
			if state.aimPrediction then
				aimPos = aimPos + (part.AssemblyLinearVelocity * (state.aimPredFactor or 0.14))
			end
			local targetCf = CFrame.lookAt(cam.CFrame.Position, aimPos)
			if state.aimMode == "Instant" or state.aimSmooth >= 0.99 then
				cam.CFrame = targetCf
			else
				cam.CFrame = cam.CFrame:Lerp(targetCf, math.clamp(state.aimSmooth, 0.05, 1))
			end
		end
	end)

	-- Aimbot Tab (First Tab in Universal Hub)
	local AimTab = Window:Tab({ Title = "Aimbot", Icon = "crosshair" })
	AimTab:Section({ Title = "Universal Hard / Smooth Aimbot" })
	AimTab:Toggle({ Title = "Enable Aimbot", Icon = "crosshair", Value = state.aimEnabled, Callback = function(v: boolean) state.aimEnabled = v autoSave() end })
	AimTab:Toggle({ Title = "Sticky Lock (Stay Locked Until Dead)", Icon = "lock", Value = state.aimSticky, Callback = function(v: boolean) state.aimSticky = v autoSave() end })
	AimTab:Toggle({ Title = "Hold Right-Click (or Press Q to Toggle)", Icon = "mouse-pointer", Value = state.aimHoldRmb, Callback = function(v: boolean) state.aimHoldRmb = v autoSave() end })
	AimTab:Dropdown({ Title = "Aim Mode", Values = { "Instant", "Smooth" }, Value = state.aimMode, Callback = function(v: string) state.aimMode = v autoSave() end })
	AimTab:Dropdown({ Title = "Target Part", Values = { "Head", "UpperTorso", "HumanoidRootPart" }, Value = state.aimPart, Callback = function(v: string) state.aimPart = v autoSave() end })
	AimTab:Slider({ Title = "Smoothness (1.0 = Hard Lock)", Step = 0.02, Value = { Min = 0.05, Max = 1.0, Default = state.aimSmooth }, Callback = function(v: number) state.aimSmooth = v autoSave() end })
	AimTab:Slider({ Title = "FOV Radius", Step = 5, Value = { Min = 40, Max = 500, Default = state.aimFov }, Callback = function(v: number) state.aimFov = v autoSave() end })
	AimTab:Slider({ Title = "Max Distance", Step = 25, Value = { Min = 50, Max = 1500, Default = state.aimMaxDist }, Callback = function(v: number) state.aimMaxDist = v autoSave() end })
	AimTab:Toggle({ Title = "Show FOV Circle", Icon = "circle", Value = state.aimShowFov, Callback = function(v: boolean) state.aimShowFov = v autoSave() end })
	AimTab:Toggle({ Title = "Team Check", Icon = "shield", Value = state.aimTeamCheck, Callback = function(v: boolean) state.aimTeamCheck = v autoSave() end })
	AimTab:Toggle({ Title = "Visibility Check (Wall Check)", Icon = "eye", Value = state.aimVisCheck, Callback = function(v: boolean) state.aimVisCheck = v autoSave() end })
	AimTab:Toggle({ Title = "Velocity Prediction", Icon = "target", Value = state.aimPrediction, Callback = function(v: boolean) state.aimPrediction = v autoSave() end })
	AimTab:Toggle({ Title = "Also Target NPCs / Bots", Icon = "bot", Value = state.aimTargetNpcs, Callback = function(v: boolean) state.aimTargetNpcs = v autoSave() end })

	UF.BuildPlayerAndUtilityTabs(ctx, Window, state, engine, autoSave, true)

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
			companion = companion,
		}
	)

	pcall(function()
		Window:SelectTab(1)
	end)

	Config.ArmTeleportQueue(entry.id)

	WindUI:Notify({
		Title = I18n.t("ready_title"),
		Content = string.format("Universal Hub v%s (%s) โหลดสำเร็จโดยทีม Newsoyes!", entry.version, activeProfile),
		Icon = "globe",
		Duration = 3.5,
	})
end

return UniversalGame
