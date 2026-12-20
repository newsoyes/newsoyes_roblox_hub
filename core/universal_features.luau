-- Newsoyes Hub | Shared Universal Features & Reusable Pro Settings/Config Tabs
-- ใช้ร่วมกันได้ทุกเกมใน Newsoyes Hub (ตั้งแต่เกมที่ 1 ถึงเกมที่ 100+)

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")

local UniversalFeatures = {}

UniversalFeatures.THEMES = {
	"Newsoyes Cyber",
	"Newsoyes Gold",
	"Newsoyes Crimson",
	"Midnight",
	"Dark",
	"Violet",
	"Indigo",
	"Sky",
	"Emerald",
	"Amber",
	"Crimson",
	"Rose",
	"MonokaiPro",
	"Light",
}

UniversalFeatures.DEFAULTS = {
	walkSpeedEnabled = false,
	walkSpeed = 28,
	jumpPowerEnabled = false,
	jumpPower = 75,
	infiniteJump = false,
	noclip = false,
	flyEnabled = false,
	flySpeed = 65,
	fullbright = false,
	disableWeather = false,
	fpsBoost = false,
	customFovEnabled = false,
	cameraFov = 85,
	playerEsp = false,
	antiAfk = true,
}

local function getCharacterParts()
	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	if not char then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return char, hum, hrp
end

function UniversalFeatures.AttachEngine(maid: any, state: { [string]: any }, opts: { customFovSetter: ((number?) -> ())? }?)
	local lp = Players.LocalPlayer
	local origLighting = {
		Brightness = Lighting.Brightness,
		ClockTime = Lighting.ClockTime,
		FogEnd = Lighting.FogEnd,
		GlobalShadows = Lighting.GlobalShadows,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
	}
	local defaultFov = workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView or 70

	local flyBV: BodyVelocity? = nil
	local flyBG: BodyGyro? = nil
	local origFxStates: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local origWeatherEmitters: { [ParticleEmitter]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local origAtmosphereStates: { [Atmosphere]: { Density: number, Haze: number } } = setmetatable({}, { __mode = "k" }) :: any
	local noclipOrigParts: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local noclipWasOn = false

	local function restoreNoclip()
		for part, origCollide in pairs(noclipOrigParts) do
			if part and part.Parent then
				pcall(function()
					part.CanCollide = origCollide
				end)
			end
		end
		table.clear(noclipOrigParts)
		noclipWasOn = false
	end

	local function stopFly()
		if flyBV then
			pcall(function()
				flyBV:Destroy()
			end)
			flyBV = nil
		end
		if flyBG then
			pcall(function()
				flyBG:Destroy()
			end)
			flyBG = nil
		end
		local _, hum = getCharacterParts()
		if hum then
			pcall(function()
				hum.PlatformStand = false
			end)
		end
	end

	local function applyFullbright(on: boolean)
		pcall(function()
			if on then
				Lighting.Brightness = 2.4
				Lighting.ClockTime = 14
				Lighting.FogEnd = 100000
				Lighting.GlobalShadows = false
				Lighting.Ambient = Color3.fromRGB(165, 165, 165)
				Lighting.OutdoorAmbient = Color3.fromRGB(165, 165, 165)
			else
				Lighting.Brightness = origLighting.Brightness
				Lighting.ClockTime = origLighting.ClockTime
				Lighting.FogEnd = origLighting.FogEnd
				Lighting.GlobalShadows = origLighting.GlobalShadows
				Lighting.Ambient = origLighting.Ambient
				Lighting.OutdoorAmbient = origLighting.OutdoorAmbient
			end
		end)
	end

	-- Fast targeted weather/FX scanner (NEVER scans workspace:GetDescendants() synchronously on huge maps!)
	local function getWeatherContainers(): { Instance }
		local containers: { Instance } = {}
		local cam = workspace.CurrentCamera
		if cam then
			table.insert(containers, cam)
		end
		for _, fname in ipairs({ "FX", "Weather", "ChristmasDecorMatch", "FootstepFX", "Effects", "Particles" }) do
			local f = workspace:FindFirstChild(fname)
			if f then
				table.insert(containers, f)
			end
		end
		return containers
	end

	local function applyFpsBoost(on: boolean)
		pcall(function()
			Lighting.GlobalShadows = if on then false else origLighting.GlobalShadows
			for _, desc in ipairs(Lighting:GetChildren()) do
				if desc:IsA("PostEffect") or desc:IsA("Atmosphere") then
					if on then
						if origFxStates[desc] == nil then
							local okE, enVal = pcall(function()
								return (desc :: any).Enabled
							end)
							if okE and type(enVal) == "boolean" then
								origFxStates[desc] = enVal
							end
						end
						pcall(function()
							(desc :: any).Enabled = false
						end)
					else
						local saved = origFxStates[desc]
						pcall(function()
							(desc :: any).Enabled = if saved ~= nil then saved else true
						end)
					end
				end
			end
			if on then
				for _, container in ipairs(getWeatherContainers()) do
					for _, inst in ipairs(container:GetDescendants()) do
						if inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") then
							local parentName = inst.Parent and inst.Parent.Name or ""
							local lowerName = string.lower(parentName .. " " .. inst.Name)
							if string.find(lowerName, "rain", 1, true)
								or string.find(lowerName, "snow", 1, true)
								or string.find(lowerName, "weather", 1, true)
								or string.find(lowerName, "dust", 1, true) then
								if origWeatherEmitters[inst :: any] == nil then
									origWeatherEmitters[inst :: any] = (inst :: any).Enabled
								end
								(inst :: any).Enabled = false
							end
						end
					end
				end
			end
		end)
	end

	local function disableWeatherNow()
		pcall(function()
			for _, container in ipairs(getWeatherContainers()) do
				for _, inst in ipairs(container:GetDescendants()) do
					if inst:IsA("ParticleEmitter") then
						local full = string.lower((inst.Parent and inst.Parent.Name or "") .. " " .. inst.Name)
						if string.find(full, "rain", 1, true)
							or string.find(full, "snow", 1, true)
							or string.find(full, "weather", 1, true)
							or string.find(full, "storm", 1, true)
							or string.find(full, "sand", 1, true)
							or string.find(full, "dust", 1, true) then
							if origWeatherEmitters[inst] == nil then
								origWeatherEmitters[inst] = inst.Enabled
							end
							inst.Enabled = false
						end
					end
				end
			end
			for _, child in ipairs(Lighting:GetChildren()) do
				if child:IsA("Atmosphere") then
					if origAtmosphereStates[child] == nil then
						origAtmosphereStates[child] = {
							Density = child.Density,
							Haze = child.Haze,
						}
					end
					child.Density = 0
					child.Haze = 0
				end
			end
		end)
	end

	local function restoreWeather()
		pcall(function()
			for emitter, wasEnabled in pairs(origWeatherEmitters) do
				if emitter and emitter.Parent then
					emitter.Enabled = wasEnabled
				end
			end
			table.clear(origWeatherEmitters)
			for atmo, saved in pairs(origAtmosphereStates) do
				if atmo and atmo.Parent then
					atmo.Density = saved.Density
					atmo.Haze = saved.Haze
				end
			end
			table.clear(origAtmosphereStates)
		end)
	end

	-- Anti-AFK
	maid:Connect(lp.Idled, function()
		if not state.antiAfk then
			return
		end
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end)

	-- Infinite Jump
	maid:Connect(UserInputService.JumpRequest, function()
		if not state.infiniteJump then
			return
		end
		local _, hum = getCharacterParts()
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end)

	-- Movement (WalkSpeed, JumpPower, Noclip, Fly)
	maid:Connect(RunService.Stepped, function()
		local char, hum, hrp = getCharacterParts()
		if not char or not hum then
			stopFly()
			return
		end

		if state.walkSpeedEnabled and hum.WalkSpeed ~= state.walkSpeed then
			hum.WalkSpeed = state.walkSpeed
		end

		if state.jumpPowerEnabled then
			if hum.UseJumpPower then
				if hum.JumpPower ~= state.jumpPower then
					hum.JumpPower = state.jumpPower
				end
			else
				local targetHeight = math.clamp(state.jumpPower * 0.14, 7.2, 45)
				if math.abs(hum.JumpHeight - targetHeight) > 0.2 then
					hum.JumpHeight = targetHeight
				end
			end
		end

		if state.noclip then
			noclipWasOn = true
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then
					if noclipOrigParts[part] == nil then
						noclipOrigParts[part] = true
					end
					part.CanCollide = false
				end
			end
		elseif noclipWasOn then
			restoreNoclip()
		end

		if state.flyEnabled and hrp then
			if not flyBV or flyBV.Parent ~= hrp then
				stopFly()
				local bv = Instance.new("BodyVelocity")
				bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
				bv.Velocity = Vector3.zero
				bv.Parent = hrp
				flyBV = bv

				local bg = Instance.new("BodyGyro")
				bg.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
				bg.P = 9e4
				bg.CFrame = hrp.CFrame
				bg.Parent = hrp
				flyBG = bg
			end

			hum.PlatformStand = true
			local cam = workspace.CurrentCamera
			if cam and flyBV and flyBG then
				local move = Vector3.zero
				if UserInputService:IsKeyDown(Enum.KeyCode.W) then
					move += cam.CFrame.LookVector
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.S) then
					move -= cam.CFrame.LookVector
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.D) then
					move += cam.CFrame.RightVector
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.A) then
					move -= cam.CFrame.RightVector
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
					move += Vector3.new(0, 1, 0)
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
					move -= Vector3.new(0, 1, 0)
				end
				flyBV.Velocity = if move.Magnitude > 0 then move.Unit * (state.flySpeed or 65) else Vector3.zero
				flyBG.CFrame = cam.CFrame
			end
		elseif flyBV or flyBG then
			stopFly()
		end
	end)

	-- Visuals & Player ESP Loop
	local espHandles: { [Player]: { box: any, label: any } } = {}

	local function removePlayerEsp(plr: Player)
		local h = espHandles[plr]
		if h then
			maid:RemoveDrawing(h.box)
			maid:RemoveDrawing(h.label)
			espHandles[plr] = nil
		end
	end

	maid:Connect(Players.PlayerRemoving, removePlayerEsp)

	local lastWeatherTick = 0
	local playerEspWasOn = false
	maid:Connect(RunService.RenderStepped, function()
		local cam = workspace.CurrentCamera
		if cam then
			if state.customFovEnabled then
				if opts and opts.customFovSetter then
					opts.customFovSetter(state.cameraFov)
				else
					cam.FieldOfView = state.cameraFov
				end
			end
		end

		if state.fullbright then
			if Lighting.ClockTime ~= 14 then Lighting.ClockTime = 14 end
			if Lighting.FogEnd ~= 100000 then Lighting.FogEnd = 100000 end
		end

		if state.disableWeather then
			local now = os.clock()
			if now - lastWeatherTick > 5.0 then
				lastWeatherTick = now
				disableWeatherNow()
			end
		end

		-- Universal Player / Ally ESP (zero-cost early exit when disabled)
		if not state.playerEsp or not cam then
			if playerEspWasOn then
				playerEspWasOn = false
				for _, h in pairs(espHandles) do
					if h.box then h.box.Visible = false end
					if h.label then h.label.Visible = false end
				end
			end
			return
		end
		playerEspWasOn = true

		local myHrp = select(3, getCharacterParts())
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= lp then
				local char = plr.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local h = espHandles[plr]

				if hrp and hum and hum.Health > 0 then
					local pos, onScreen = cam:WorldToViewportPoint(hrp.Position)
					local topPos = cam:WorldToViewportPoint(hrp.Position + Vector3.new(0, 3.2, 0))
					local botPos = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.2, 0))

					if onScreen and pos.Z > 0 then
						if not h then
							h = {
								box = maid:AddDrawing("Square", {
									Color = Color3.fromRGB(0, 229, 255),
									Thickness = 1.5,
									Filled = false,
									Transparency = 1,
									Visible = false,
								}),
								label = maid:AddDrawing("Text", {
									Color = Color3.fromRGB(240, 248, 255),
									Size = 14,
									Center = true,
									Outline = true,
									Visible = false,
								}),
							}
							espHandles[plr] = h
						end

						local height = math.clamp(math.abs(botPos.Y - topPos.Y), 16, 260)
						local width = height * 0.6
						local dist = if myHrp then math.floor((hrp.Position - myHrp.Position).Magnitude) else math.floor(pos.Z)
						local downed = plr:GetAttribute("Downed") == true
						local col = if downed then Color3.fromRGB(255, 72, 72) else Color3.fromRGB(0, 229, 255)

						if h.box then
							h.box.Color = col
							h.box.Size = Vector2.new(width, height)
							h.box.Position = Vector2.new(pos.X - width / 2, pos.Y - height / 2)
							h.box.Visible = true
						end
						if h.label then
							h.label.Color = col
							local tag = if downed then "[DOWNED] " else ""
							h.label.Text = string.format("%s%s [%dm | %d HP]", tag, plr.DisplayName, dist, math.floor(hum.Health))
							h.label.Position = Vector2.new(pos.X, pos.Y - height / 2 - 16)
							h.label.Visible = true
						end
					elseif h then
						if h.box then
							h.box.Visible = false
						end
						if h.label then
							h.label.Visible = false
						end
					end
				elseif h then
					if h.box then
						h.box.Visible = false
					end
					if h.label then
						h.label.Visible = false
					end
				end
			end
		end
	end)

	-- Cleanup & Restore
	maid:Add(function()
		stopFly()
		restoreNoclip()
		restoreWeather()
		applyFullbright(false)
		if state.fpsBoost then
			applyFpsBoost(false)
		end
		if workspace.CurrentCamera then
			pcall(function()
				if opts and opts.customFovSetter then
					opts.customFovSetter(nil)
				else
					workspace.CurrentCamera.FieldOfView = defaultFov
				end
			end)
		end
	end)

	return {
		ApplyFullbright = applyFullbright,
		ApplyFpsBoost = applyFpsBoost,
		DisableWeatherNow = disableWeatherNow,
		RestoreWeather = restoreWeather,
		StopFly = stopFly,
		TeleportToPlayer = function(targetName: string): boolean
			local _, _, myHrp = getCharacterParts()
			if not myHrp then
				return false
			end
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= lp and (plr.Name == targetName or plr.DisplayName == targetName) then
					local tChar = plr.Character
					local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
					if tHrp then
						myHrp.CFrame = tHrp.CFrame * CFrame.new(0, 2, -3)
						return true
					end
				end
			end
			return false
		end,
		Rejoin = function()
			pcall(function()
				TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, lp)
			end)
		end,
		ServerHop = function(notifyFn: ((string, string) -> ())?)
			task.spawn(function()
				local url = string.format(
					"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=50",
					game.PlaceId
				)
				local ok, raw = pcall(function()
					return game:HttpGet(url)
				end)
				if not ok or type(raw) ~= "string" then
					if notifyFn then
						notifyFn("Server Hop", "ไม่สามารถดึงรายชื่อเซิร์ฟเวอร์ได้ กำลัง Rejoin แทน...")
					end
					pcall(function()
						TeleportService:Teleport(game.PlaceId, lp)
					end)
					return
				end
				local decOk, body = pcall(function()
					return HttpService:JSONDecode(raw)
				end)
				if decOk and type(body) == "table" and type(body.data) == "table" then
					for _, srv in ipairs(body.data) do
						if srv.id ~= game.JobId and (srv.playing or 0) < (srv.maxPlayers or 100) then
							if notifyFn then
								notifyFn("Server Hop", "กำลังย้ายไปเซิร์ฟเวอร์ใหม่...")
							end
							TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, lp)
							return
						end
					end
				end
				TeleportService:Teleport(game.PlaceId, lp)
			end)
		end,
	}
end

-- สร้าง UI ของหมวด Player / Movement + Utility
function UniversalFeatures.BuildPlayerAndUtilityTabs(
	ctx: any,
	window: any,
	state: { [string]: any },
	engine: any,
	onChanged: () -> (),
	includeVisualsTab: boolean
)
	local t = ctx.I18n.t
	local WindUI = ctx.WindUI

	-- Movement / Player Tab
	local PlayerTab = window:Tab({
		Title = t("tab_movement"),
		Icon = "user",
	})

	PlayerTab:Section({ Title = t("sec_movement") })

	PlayerTab:Toggle({
		Title = t("tgl_walkspeed"),
		Icon = "footprints",
		Value = state.walkSpeedEnabled,
		Callback = function(v: boolean)
			state.walkSpeedEnabled = v
			onChanged()
		end,
	})

	PlayerTab:Slider({
		Title = t("sld_walkspeed"),
		Value = { Min = 16, Max = 120, Default = state.walkSpeed },
		Step = 1,
		Callback = function(v: number)
			state.walkSpeed = v
			onChanged()
		end,
	})

	PlayerTab:Toggle({
		Title = t("tgl_jumppower"),
		Icon = "arrow-up",
		Value = state.jumpPowerEnabled,
		Callback = function(v: boolean)
			state.jumpPowerEnabled = v
			onChanged()
		end,
	})

	PlayerTab:Slider({
		Title = t("sld_jumppower"),
		Value = { Min = 50, Max = 220, Default = state.jumpPower },
		Step = 5,
		Callback = function(v: number)
			state.jumpPower = v
			onChanged()
		end,
	})

	PlayerTab:Toggle({
		Title = t("tgl_infjump"),
		Icon = "wind",
		Value = state.infiniteJump,
		Callback = function(v: boolean)
			state.infiniteJump = v
			onChanged()
		end,
	})

	PlayerTab:Toggle({
		Title = t("tgl_noclip"),
		Icon = "ghost",
		Value = state.noclip,
		Callback = function(v: boolean)
			state.noclip = v
			onChanged()
		end,
	})

	PlayerTab:Toggle({
		Title = t("tgl_fly"),
		Desc = "WASD + Space / Shift",
		Icon = "plane",
		Value = state.flyEnabled,
		Callback = function(v: boolean)
			state.flyEnabled = v
			if not v then
				engine.StopFly()
			end
			onChanged()
		end,
	})

	PlayerTab:Slider({
		Title = t("sld_flyspeed"),
		Value = { Min = 20, Max = 220, Default = state.flySpeed },
		Step = 5,
		Callback = function(v: number)
			state.flySpeed = v
			onChanged()
		end,
	})

	-- Optional Visuals Tab (Universal Hub uses this directly; Operation Z-Day builds its own extended ESP & View tab)
	if includeVisualsTab then
		local VisualsTab = window:Tab({
			Title = t("tab_visuals"),
			Icon = "eye",
		})
		UniversalFeatures.AppendVisualControls(ctx, VisualsTab, state, engine, onChanged)
	end

	-- Utility Tab
	local UtilTab = window:Tab({
		Title = t("tab_utility"),
		Icon = "wrench",
	})

	UtilTab:Section({ Title = t("sec_utility") })

	UtilTab:Toggle({
		Title = t("tgl_antiafk"),
		Icon = "shield",
		Value = state.antiAfk,
		Callback = function(v: boolean)
			state.antiAfk = v
			onChanged()
		end,
	})

	local function getOtherPlayerNames(): { string }
		local names: { string } = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= Players.LocalPlayer then
				table.insert(names, plr.Name)
			end
		end
		if #names == 0 then
			table.insert(names, "(No other players)")
		end
		table.sort(names)
		return names
	end

	local selectedPlayer = getOtherPlayerNames()[1]
	local PlayerDropdown = UtilTab:Dropdown({
		Title = t("dd_tp_player"),
		Values = getOtherPlayerNames(),
		Value = selectedPlayer,
		Callback = function(v: string)
			selectedPlayer = v
		end,
	})

	UtilTab:Button({
		Title = t("btn_tp_player"),
		Icon = "navigation",
		Callback = function()
			local ok = engine.TeleportToPlayer(selectedPlayer)
			WindUI:Notify({
				Title = "Newsoyes Hub",
				Content = if ok then ("วาร์ปไปหา " .. selectedPlayer .. " แล้ว") else "ไม่พบผู้เล่นที่เลือก",
				Icon = "navigation",
				Duration = 2.5,
			})
		end,
	})

	UtilTab:Button({
		Title = t("btn_refresh_players"),
		Icon = "refresh-cw",
		Callback = function()
			local list = getOtherPlayerNames()
			selectedPlayer = list[1]
			pcall(function()
				PlayerDropdown:Refresh(list)
			end)
		end,
	})

	UtilTab:Divider()

	UtilTab:Button({
		Title = t("btn_rejoin"),
		Icon = "rotate-ccw",
		Callback = function()
			ctx.Config.ArmTeleportQueue(if ctx.GameEntry then ctx.GameEntry.id else nil)
			engine.Rejoin()
		end,
	})

	UtilTab:Button({
		Title = t("btn_serverhop"),
		Icon = "globe",
		Callback = function()
			ctx.Config.ArmTeleportQueue(if ctx.GameEntry then ctx.GameEntry.id else nil)
			engine.ServerHop(function(title, msg)
				WindUI:Notify({ Title = title, Content = msg, Icon = "globe", Duration = 3 })
			end)
		end,
	})

	UtilTab:Button({
		Title = t("btn_copy_job"),
		Icon = "copy",
		Callback = function()
			local info = string.format("PlaceId: %d | GameId: %d | JobId: %s", game.PlaceId, game.GameId, game.JobId)
			if type(setclipboard) == "function" then
				pcall(setclipboard, info)
			end
			WindUI:Notify({
				Title = "Copied!",
				Content = info,
				Icon = "copy",
				Duration = 3,
			})
		end,
	})
end

function UniversalFeatures.AppendVisualControls(ctx: any, tab: any, state: { [string]: any }, engine: any, onChanged: () -> ())
	local t = ctx.I18n.t
	tab:Section({ Title = t("sec_visuals") })

	tab:Toggle({
		Title = t("tgl_fullbright"),
		Icon = "sun",
		Value = state.fullbright,
		Callback = function(v: boolean)
			state.fullbright = v
			engine.ApplyFullbright(v)
			onChanged()
		end,
	})

	tab:Toggle({
		Title = t("tgl_noweather"),
		Icon = "cloud-off",
		Value = state.disableWeather,
		Callback = function(v: boolean)
			state.disableWeather = v
			if v then
				engine.DisableWeatherNow()
			elseif type(engine.RestoreWeather) == "function" then
				engine.RestoreWeather()
			end
			onChanged()
		end,
	})

	tab:Toggle({
		Title = t("tgl_fpsboost"),
		Icon = "gauge",
		Value = state.fpsBoost,
		Callback = function(v: boolean)
			state.fpsBoost = v
			engine.ApplyFpsBoost(v)
			onChanged()
		end,
	})

	tab:Toggle({
		Title = t("tgl_customfov"),
		Icon = "maximize-2",
		Value = state.customFovEnabled,
		Callback = function(v: boolean)
			state.customFovEnabled = v
			onChanged()
		end,
	})

	tab:Slider({
		Title = t("sld_fov"),
		Value = { Min = 60, Max = 120, Default = state.cameraFov },
		Step = 1,
		Callback = function(v: number)
			state.cameraFov = v
			onChanged()
		end,
	})

	tab:Toggle({
		Title = t("tgl_player_esp"),
		Icon = "users",
		Value = state.playerEsp,
		Callback = function(v: boolean)
			state.playerEsp = v
			onChanged()
		end,
	})
end

-- สร้างแท็บ Settings + Multi-Profile Config Manager + แท็บ Team Newsoyes ที่ใช้ร่วมกันทุกเกม
function UniversalFeatures.BuildSharedFooterTabs(
	ctx: any,
	window: any,
	gameId: string,
	activeProfile: string,
	setActiveProfile: (string) -> (),
	getState: () -> { [string]: any },
	reloadWithProfile: (string) -> (),
	extras: {
		overlay: any?,
		defaults: { [string]: any }?,
		companion: any?,
	}?
)
	local t = ctx.I18n.t
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local g = Config.LoadGlobal()

	local SettingsTab = window:Tab({
		Title = t("tab_settings"),
		Icon = "settings",
	})

	-- Multi-Profile Config Section
	SettingsTab:Section({ Title = t("sec_config") })

	local selectedProfile = activeProfile
	local newProfileInput = ""
	local shareCodeInput = ""
	local ProfileDropdown = SettingsTab:Dropdown({
		Title = t("dd_profile"),
		Desc = "โฟลเดอร์: NewsoyesHub/configs/" .. gameId,
		Values = Config.ListProfiles(gameId),
		Value = activeProfile,
		Callback = function(v: string)
			if type(v) == "string" and v ~= "" then
				selectedProfile = v
			end
		end,
	})

	SettingsTab:Input({
		Title = t("input_new_profile"),
		Placeholder = t("input_new_profile_ph"),
		Callback = function(v: string)
			newProfileInput = v or ""
		end,
	})

	SettingsTab:Button({
		Title = t("btn_save_profile"),
		Icon = "save",
		Callback = function()
			local targetName = if string.gsub(newProfileInput, "%s+", "") ~= "" then newProfileInput else selectedProfile
			local ok = Config.SaveProfile(gameId, targetName, getState())
			if ok then
				setActiveProfile(targetName)
				Config.SetActiveProfileName(gameId, targetName)
				selectedProfile = targetName
				pcall(function()
					ProfileDropdown:Refresh(Config.ListProfiles(gameId))
				end)
				WindUI:Notify({
					Title = "Config Saved",
					Content = "บันทึกโปรไฟล์ '" .. targetName .. "' เรียบร้อยแล้ว!",
					Icon = "save",
					Duration = 3,
				})
			else
				WindUI:Notify({
					Title = "Save Failed",
					Content = "ไม่สามารถเขียนไฟล์ Config ได้",
					Icon = "triangle-alert",
					Duration = 3,
				})
			end
		end,
	})

	SettingsTab:Button({
		Title = t("btn_load_profile"),
		Icon = "folder-open",
		Callback = function()
			Config.SetActiveProfileName(gameId, selectedProfile)
			WindUI:Notify({
				Title = "Loading Profile...",
				Content = "กำลังโหลดโปรไฟล์ '" .. selectedProfile .. "'",
				Icon = "folder-open",
				Duration = 2,
			})
			task.defer(function()
				reloadWithProfile(selectedProfile)
			end)
		end,
	})

	SettingsTab:Button({
		Title = t("btn_delete_profile"),
		Icon = "trash-2",
		Callback = function()
			if selectedProfile == "Default" then
				WindUI:Notify({
					Title = "Cannot Delete",
					Content = "ไม่สามารถลบโปรไฟล์ Default ได้",
					Icon = "info",
					Duration = 2.5,
				})
				return
			end
			if Config.DeleteProfile(gameId, selectedProfile) then
				local deleted = selectedProfile
				selectedProfile = "Default"
				setActiveProfile("Default")
				Config.SetActiveProfileName(gameId, "Default")
				pcall(function()
					ProfileDropdown:Refresh(Config.ListProfiles(gameId))
				end)
				WindUI:Notify({
					Title = "Deleted",
					Content = "ลบโปรไฟล์ '" .. deleted .. "' แล้ว",
					Icon = "trash-2",
					Duration = 2.5,
				})
			end
		end,
	})

	-- Config Share Code (Export / Import)
	SettingsTab:Button({
		Title = "แชร์โปรไฟล์นี้ (Export Share Code)",
		Desc = "คัดลอกโค้ด NEWSOYES:... ลงคลิปบอร์ดเพื่อส่งให้เพื่อนในทีม",
		Icon = "copy",
		Callback = function()
			local ok, codeOrErr = Config.ExportShareCode(gameId, getState())
			if ok then
				if type(setclipboard) == "function" then
					pcall(setclipboard, codeOrErr)
				end
				WindUI:Notify({
					Title = "Exported!",
					Content = "คัดลอกโค้ดแชร์ (" .. tostring(#codeOrErr) .. " ตัวอักษร) ลงคลิปบอร์ดแล้ว!",
					Icon = "copy",
					Duration = 3.5,
				})
			else
				WindUI:Notify({ Title = "Export Error", Content = codeOrErr, Icon = "triangle-alert", Duration = 3 })
			end
		end,
	})

	SettingsTab:Input({
		Title = "นำเข้าโปรไฟล์จากโค้ด (Import Share Code)",
		Placeholder = "วางโค้ด NEWSOYES:... ที่นี่",
		Callback = function(v: string)
			shareCodeInput = v or ""
		end,
	})

	SettingsTab:Button({
		Title = "นำเข้าและใช้งานโค้ดนี้ (Import & Apply)",
		Icon = "folder-open",
		Callback = function()
			local ok, dataOrErr = Config.ImportShareCode(shareCodeInput, gameId, (extras and extras.defaults) or getState())
			if ok and type(dataOrErr) == "table" then
				local importName = if string.gsub(newProfileInput, "%s+", "") ~= "" then newProfileInput else "Imported"
				Config.SaveProfile(gameId, importName, dataOrErr)
				Config.SetActiveProfileName(gameId, importName)
				WindUI:Notify({
					Title = "Imported!",
					Content = "นำเข้าโปรไฟล์ '" .. importName .. "' สำเร็จ กำลังโหลดใช้งาน...",
					Icon = "check",
					Duration = 3,
				})
				task.defer(function()
					reloadWithProfile(importName)
				end)
			else
				WindUI:Notify({ Title = "Import Failed", Content = tostring(dataOrErr), Icon = "triangle-alert", Duration = 3.5 })
			end
		end,
	})

	-- HUD & Overlay Settings
	SettingsTab:Section({ Title = "แถบ Mini-HUD & เป้า Crosshair (Team Newsoyes)" })

	SettingsTab:Toggle({
		Title = "แสดงแถบ Mini-HUD Watermark ลอยบนจอ",
		Desc = "แสดง FPS / Ping / Rebirth / ETA แม้พับหน้าต่างเมนูลง",
		Icon = "activity",
		Value = g.watermarkEnabled ~= false,
		Callback = function(v: boolean)
			g.watermarkEnabled = v
			Config.SaveGlobal()
			if extras and extras.overlay then
				extras.overlay.SetWatermarkEnabled(v)
			end
		end,
	})

	SettingsTab:Dropdown({
		Title = "ตำแหน่ง Mini-HUD",
		Values = { "TopRight", "TopLeft" },
		Value = g.watermarkPosition or "TopRight",
		Callback = function(v: string)
			g.watermarkPosition = v
			Config.SaveGlobal()
			if extras and extras.overlay then
				extras.overlay.SetWatermarkPosition(v)
			end
		end,
	})

	SettingsTab:Toggle({
		Title = "เป้า Crosshair ไดนามิก (เปลี่ยนสีเมื่อ Aimbot ล็อก)",
		Icon = "crosshair",
		Value = g.crosshairEnabled == true,
		Callback = function(v: boolean)
			g.crosshairEnabled = v
			Config.SaveGlobal()
			if extras and extras.overlay then
				extras.overlay.SetCrosshairEnabled(v)
			end
		end,
	})

	-- Discord Webhook Section
	SettingsTab:Section({ Title = "เชื่อมต่อ Discord Webhook" })

	SettingsTab:Input({
		Title = "Discord Webhook URL",
		Placeholder = "https://discord.com/api/webhooks/...",
		Value = g.webhookUrl or "",
		Callback = function(v: string)
			g.webhookUrl = v or ""
			Config.SaveGlobal()
		end,
	})

	SettingsTab:Toggle({
		Title = "เปิดใช้งานการส่งรายงานเข้า Discord",
		Icon = "send",
		Value = g.webhookEnabled == true,
		Callback = function(v: boolean)
			g.webhookEnabled = v
			Config.SaveGlobal()
		end,
	})

	SettingsTab:Dropdown({
		Title = "ความถี่แจ้งเตือน Rebirth",
		Values = { "Every 1 Rebirth", "Every 5 Rebirths", "Off" },
		Value = if g.webhookRebirthEvery == 0 then "Off" elseif g.webhookRebirthEvery == 5 then "Every 5 Rebirths" else "Every 1 Rebirth",
		Callback = function(v: string)
			g.webhookRebirthEvery = if v == "Off" then 0 elseif v == "Every 5 Rebirths" then 5 else 1
			Config.SaveGlobal()
		end,
	})

	SettingsTab:Toggle({
		Title = "ส่งสรุปฟาร์มรายชั่วโมง (Hourly Report)",
		Icon = "calendar",
		Value = g.webhookHourly ~= false,
		Callback = function(v: boolean)
			g.webhookHourly = v
			Config.SaveGlobal()
		end,
	})

	SettingsTab:Toggle({
		Title = "แจ้งเตือน Mythic/Crate Loot & จบด่าน",
		Icon = "gift",
		Value = g.webhookLoot ~= false,
		Callback = function(v: boolean)
			g.webhookLoot = v
			g.webhookMission = v
			Config.SaveGlobal()
		end,
	})

	SettingsTab:Button({
		Title = "ทดสอบส่งข้อความเข้า Discord (Test Webhook)",
		Icon = "send",
		Callback = function()
			if not ctx.Webhook.IsValidUrl(g.webhookUrl) then
				WindUI:Notify({
					Title = "Webhook URL ไม่ถูกต้อง",
					Content = "กรุณาวางลิงก์ https://discord.com/api/webhooks/... ก่อนครับ",
					Icon = "triangle-alert",
					Duration = 3.5,
				})
				return
			end
			task.spawn(function()
				local ok, info = ctx.Webhook.SendTest(g.webhookUrl)
				WindUI:Notify({
					Title = if ok then "Webhook สำเร็จ!" else "Webhook ล้มเหลว",
					Content = if ok then ("ส่งข้อความทดสอบเข้า Discord แล้ว (" .. info .. ")") else info,
					Icon = if ok then "check" else "triangle-alert",
					Duration = 3.5,
				})
			end)
		end,
	})

	-- Web Companion Dashboard (WebSocket)
	SettingsTab:Section({ Title = "Web Companion Dashboard (WebSocket)" })

	SettingsTab:Toggle({
		Title = "เชื่อม Local Companion Web Dashboard",
		Desc = "ดูกราฟสดและคุมเกมจากเบราว์เซอร์/มือถือ (รัน python dashboard/server.py)",
		Icon = "globe",
		Value = g.companionEnabled ~= false,
		Callback = function(v: boolean)
			g.companionEnabled = v
			Config.SaveGlobal()
		end,
	})

	SettingsTab:Input({
		Title = "WebSocket Server URL",
		Placeholder = "ws://127.0.0.1:8765",
		Value = g.companionUrl or "ws://127.0.0.1:8765",
		Callback = function(v: string)
			if type(v) == "string" and v ~= "" then
				g.companionUrl = v
				Config.SaveGlobal()
			end
		end,
	})

	-- Interface & Core Settings
	SettingsTab:Section({ Title = t("sec_interface") })

	SettingsTab:Dropdown({
		Title = t("dd_language"),
		Values = { "TH", "EN" },
		Value = g.language or "TH",
		Callback = function(lang: string)
			if lang ~= g.language then
				g.language = lang
				ctx.I18n.SetLanguage(lang)
				Config.SaveGlobal()
				task.defer(function()
					ctx.LaunchGame(gameId)
				end)
			end
		end,
	})

	SettingsTab:Dropdown({
		Title = t("dd_theme"),
		Values = ctx.Themes.LIST,
		Value = g.theme or "Newsoyes Cyber",
		Callback = function(theme: string)
			g.theme = theme
			Config.SaveGlobal()
			pcall(function()
				WindUI:SetTheme(theme)
			end)
			if extras and extras.overlay then
				extras.overlay.SetAccentColor(ctx.Themes.GetAccent(theme))
			end
		end,
	})

	SettingsTab:Keybind({
		Title = t("key_toggle_ui"),
		Value = g.toggleKey or "RightControl",
		Callback = function(keyName: string)
			local kc = (Enum.KeyCode :: any)[keyName]
			if kc then
				g.toggleKey = keyName
				Config.SaveGlobal()
				window:SetToggleKey(kc)
			end
		end,
	})

	SettingsTab:Toggle({
		Title = t("toggle_autoload"),
		Desc = t("toggle_autoload_desc"),
		Icon = "fast-forward",
		Value = g.autoLoadGames[gameId] == true,
		Callback = function(v: boolean)
			g.autoLoadGames[gameId] = v
			Config.SaveGlobal()
		end,
	})

	SettingsTab:Toggle({
		Title = t("toggle_teleport"),
		Desc = t("toggle_teleport_desc"),
		Icon = "repeat",
		Value = g.autoTeleport ~= false,
		Callback = function(v: boolean)
			g.autoTeleport = v
			Config.SaveGlobal()
			if v then
				Config.ArmTeleportQueue(gameId)
			elseif type(Config.ClearTeleportQueue) == "function" then
				Config.ClearTeleportQueue()
			end
		end,
	})

	SettingsTab:Divider()

	SettingsTab:Button({
		Title = t("switch_game"),
		Desc = t("switch_game_desc"),
		Icon = "layout-grid",
		Callback = function()
			task.defer(function()
				ctx.OpenLauncher()
			end)
		end,
	})

	SettingsTab:Button({
		Title = t("unload_hub"),
		Desc = t("unload_hub_desc"),
		Icon = "power",
		Callback = function()
			ctx.ShutdownAll()
		end,
	})

	-- Brand Tab: Team Newsoyes + Changelog
	local BrandTab = window:Tab({
		Title = t("tab_about"),
		Icon = "crown",
	})

	local entry = ctx.GameEntry
	BrandTab:Paragraph({
		Title = "Team Newsoyes  •  Newsoyes Hub v" .. tostring(entry.version),
		Desc = string.format(
			"พัฒนาโดยทีม Newsoyes (Flagship Multi-Game Architecture)\n• โมดูลปัจจุบัน: %s (%s)\n• โปรไฟล์ที่ใช้งาน: %s  |  ธีม: %s\n• รองรับ 100+ เกม + Cloud Manifest + Discord Webhook + WebSocket Dashboard\n• กด %s หรือปุ่มลอย Newsoyes เพื่อซ่อน/แสดงเมนู",
			entry.name,
			entry.category,
			activeProfile,
			tostring(g.theme or "Newsoyes Cyber"),
			tostring(g.toggleKey or "RightControl")
		),
	})

	BrandTab:Paragraph({
		Title = "Changelog (อัปเดตเวอร์ชัน)",
		Desc = ctx.Themes.CHANGELOG,
	})

	local lp = Players.LocalPlayer
	BrandTab:Paragraph({
		Title = if ctx.I18n.Language == "EN" then "Session Info" else "ข้อมูลเซสชันปัจจุบัน",
		Desc = string.format(
			"Player: %s (@%s)\nPlaceId: %d  |  GameId: %d\nExecutor FS: %s  |  Companion WS: %s",
			if lp then lp.DisplayName else "Unknown",
			if lp then lp.Name else "unknown",
			game.PlaceId,
			game.GameId,
			if Config.HasFilesystem() then "Ready (JSON Saved)" else "Memory Only",
			if extras and extras.companion and extras.companion.IsConnected() then "Connected" else "Standby"
		),
	})
end

return UniversalFeatures
