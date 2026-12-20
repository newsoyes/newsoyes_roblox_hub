-- Newsoyes Hub v3.0 | Floating Mini-HUD Watermark & Dynamic Crosshair Overlay
-- ใช้ Drawing API + Maid (ล้าง 100% ทุกครั้งที่รีโหลดหรือปิดเมนู ไม่มีกล่องค้างบนจอ)

local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")

local HudOverlay = {}

export type OverlayController = {
	SetWatermarkEnabled: (boolean) -> (),
	SetWatermarkPosition: (string) -> (),
	SetCrosshairEnabled: (boolean) -> (),
	SetAccentColor: (Color3) -> (),
	SetSubtitle: (string) -> (),
	SetAimbotLock: (boolean, string?) -> (),
}

function HudOverlay.Attach(maid: any, initialCfg: {
	watermarkEnabled: boolean,
	watermarkPosition: string,
	crosshairEnabled: boolean,
	accentColor: Color3,
	version: string,
}): OverlayController
	local wmEnabled = initialCfg.watermarkEnabled == true
	local wmPosition = initialCfg.watermarkPosition or "TopRight"
	local chEnabled = initialCfg.crosshairEnabled == true
	local accent = initialCfg.accentColor or Color3.fromHex("#00E5FF")
	local version = initialCfg.version or "3.0.0"

	local subtitleText = "Team Newsoyes  •  Ready"
	local lockActive = false
	local lockTargetName = ""

	-- Watermark Drawing elements
	local wmBg = maid:AddDrawing("Square", {
		Color = Color3.fromRGB(9, 13, 24),
		Filled = true,
		Transparency = 0.82,
		Visible = false,
	})
	local wmBorder = maid:AddDrawing("Square", {
		Color = accent,
		Filled = false,
		Thickness = 1.2,
		Transparency = 0.55,
		Visible = false,
	})
	local wmAccentBar = maid:AddDrawing("Square", {
		Color = accent,
		Filled = true,
		Transparency = 0.95,
		Visible = false,
	})
	local wmLine1 = maid:AddDrawing("Text", {
		Color = Color3.fromRGB(238, 246, 255),
		Size = 14,
		Outline = true,
		Center = false,
		Visible = false,
	})
	local wmLine2 = maid:AddDrawing("Text", {
		Color = Color3.fromRGB(162, 186, 214),
		Size = 13,
		Outline = true,
		Center = false,
		Visible = false,
	})

	-- Dynamic Crosshair Drawing elements (4 arms + center dot + lock label)
	local chTop = maid:AddDrawing("Line", { Thickness = 1.8, Transparency = 0.92, Visible = false })
	local chBot = maid:AddDrawing("Line", { Thickness = 1.8, Transparency = 0.92, Visible = false })
	local chLeft = maid:AddDrawing("Line", { Thickness = 1.8, Transparency = 0.92, Visible = false })
	local chRight = maid:AddDrawing("Line", { Thickness = 1.8, Transparency = 0.92, Visible = false })
	local chDot = maid:AddDrawing("Circle", { Radius = 2, Filled = true, Transparency = 0.95, Visible = false })
	local chLockText = maid:AddDrawing("Text", {
		Color = Color3.fromRGB(255, 206, 68),
		Size = 13,
		Center = true,
		Outline = true,
		Visible = false,
	})

	local fpsAccum = 0
	local fpsFrames = 0
	local currentFps = 60
	local lastPingRead = 0
	local currentPing = 0

	-- Dirty-check cache to avoid rewriting Drawing strings/positions 200x per second
	local wmDirty = true
	local wmWasVisible = false
	local chWasVisible = false
	local lastVpX = 0
	local lastVpY = 0
	local lastHeader = ""
	local lastSub = ""

	local function visualLen(str: string): number
		local ok, n = pcall(utf8.len, str)
		if ok and type(n) == "number" then
			return n
		end
		return #str
	end

	local function readPingMs(): number
		local ok, val = pcall(function()
			local net = StatsService:FindFirstChild("Network")
			local serverStats = net and net:FindFirstChild("ServerStatsItem")
			local dataPing = serverStats and serverStats:FindFirstChild("Data Ping")
			if dataPing then
				return math.floor((dataPing :: any):GetValue())
			end
			return 0
		end)
		return if ok and type(val) == "number" then val else 0
	end

	maid:Connect(RunService.RenderStepped, function(dt: number)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize

		fpsAccum += dt
		fpsFrames += 1
		if fpsAccum >= 0.5 then
			local newFps = math.floor((fpsFrames / fpsAccum) + 0.5)
			if newFps ~= currentFps then
				currentFps = newFps
				wmDirty = true
			end
			fpsAccum = 0
			fpsFrames = 0
		end

		local now = os.clock()
		if now - lastPingRead >= 1.5 then
			lastPingRead = now
			local newPing = readPingMs()
			if newPing ~= currentPing then
				currentPing = newPing
				wmDirty = true
			end
		end

		if vp.X ~= lastVpX or vp.Y ~= lastVpY then
			lastVpX = vp.X
			lastVpY = vp.Y
			wmDirty = true
		end

		-- Render Mini-HUD Watermark (only updates Drawing handles when state actually changes!)
		if wmEnabled and wmBg and wmLine1 and wmLine2 then
			if wmDirty or not wmWasVisible then
				wmDirty = false
				wmWasVisible = true
				local header = string.format("NEWSOYES HUB v%s  |  %d FPS  |  %dms", version, currentFps, currentPing)
				if header ~= lastHeader then
					lastHeader = header
					wmLine1.Text = header
				end
				if subtitleText ~= lastSub then
					lastSub = subtitleText
					wmLine2.Text = subtitleText
				end

				local w = math.max(260, math.max(visualLen(header) * 7.4, visualLen(subtitleText) * 6.8) + 24)
				local h = 44
				local padX = 14
				local padY = 58
				local x = if wmPosition == "TopLeft" then padX else (vp.X - w - padX)
				local y = padY

				wmBg.Position = Vector2.new(x, y)
				wmBg.Size = Vector2.new(w, h)
				wmBg.Visible = true

				if wmBorder then
					wmBorder.Color = accent
					wmBorder.Position = Vector2.new(x, y)
					wmBorder.Size = Vector2.new(w, h)
					wmBorder.Visible = true
				end
				if wmAccentBar then
					wmAccentBar.Color = accent
					wmAccentBar.Position = Vector2.new(x, y)
					wmAccentBar.Size = Vector2.new(w, 2.5)
					wmAccentBar.Visible = true
				end

				wmLine1.Position = Vector2.new(x + 10, y + 7)
				wmLine1.Visible = true
				wmLine2.Position = Vector2.new(x + 10, y + 24)
				wmLine2.Visible = true
			end
		elseif wmWasVisible then
			wmWasVisible = false
			if wmBg then wmBg.Visible = false end
			if wmBorder then wmBorder.Visible = false end
			if wmAccentBar then wmAccentBar.Visible = false end
			if wmLine1 then wmLine1.Visible = false end
			if wmLine2 then wmLine2.Visible = false end
		end

		-- Render Dynamic Crosshair
		if chEnabled and chTop and chBot and chLeft and chRight then
			chWasVisible = true
			local cx = vp.X * 0.5
			local cy = vp.Y * 0.5
			local gap = if lockActive then 4 else 6
			local len = if lockActive then 9 else 7
			local col = if lockActive then Color3.fromRGB(255, 76, 96) else accent

			chTop.Color = col
			chTop.From = Vector2.new(cx, cy - gap - len)
			chTop.To = Vector2.new(cx, cy - gap)
			chTop.Visible = true

			chBot.Color = col
			chBot.From = Vector2.new(cx, cy + gap)
			chBot.To = Vector2.new(cx, cy + gap + len)
			chBot.Visible = true

			chLeft.Color = col
			chLeft.From = Vector2.new(cx - gap - len, cy)
			chLeft.To = Vector2.new(cx - gap, cy)
			chLeft.Visible = true

			chRight.Color = col
			chRight.From = Vector2.new(cx + gap, cy)
			chRight.To = Vector2.new(cx + gap + len, cy)
			chRight.Visible = true

			if chDot then
				chDot.Color = col
				chDot.Position = Vector2.new(cx, cy)
				chDot.Visible = true
			end
			if chLockText then
				if lockActive and lockTargetName ~= "" then
					chLockText.Text = "LOCKED: " .. lockTargetName
					chLockText.Position = Vector2.new(cx, cy + gap + len + 8)
					chLockText.Visible = true
				else
					chLockText.Visible = false
				end
			end
		elseif chWasVisible then
			chWasVisible = false
			if chTop then chTop.Visible = false end
			if chBot then chBot.Visible = false end
			if chLeft then chLeft.Visible = false end
			if chRight then chRight.Visible = false end
			if chDot then chDot.Visible = false end
			if chLockText then chLockText.Visible = false end
		end
	end)

	return {
		SetWatermarkEnabled = function(v: boolean)
			wmEnabled = v
			wmDirty = true
		end,
		SetWatermarkPosition = function(pos: string)
			wmPosition = pos
			wmDirty = true
		end,
		SetCrosshairEnabled = function(v: boolean)
			chEnabled = v
		end,
		SetAccentColor = function(col: Color3)
			accent = col
			wmDirty = true
		end,
		SetSubtitle = function(text: string)
			if subtitleText ~= text then
				subtitleText = text
				wmDirty = true
			end
		end,
		SetAimbotLock = function(active: boolean, targetName: string?)
			lockActive = active
			lockTargetName = targetName or ""
		end,
	}
end

return HudOverlay
