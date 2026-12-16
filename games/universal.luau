-- Newsoyes Hub v3.0 | Universal Hub Module (ใช้ได้ทุกแมพบน Roblox)

local Players = game:GetService("Players")

local UniversalGame = {}

function UniversalGame.Init(ctx: any)
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local I18n = ctx.I18n
	local UF = ctx.UniversalFeatures
	local entry = ctx.GameEntry
	local g = Config.LoadGlobal()

	local maid = ctx.Maid.new(ctx.LiveState)
	ctx.SetActiveMaid(maid)

	local activeProfile = ctx.RequestedProfile or Config.GetActiveProfileName(entry.id)
	local state = Config.LoadProfile(entry.id, activeProfile, UF.DEFAULTS)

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
			defaults = UF.DEFAULTS,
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
