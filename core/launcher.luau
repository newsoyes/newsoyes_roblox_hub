-- Newsoyes Hub | Pro Multi-Game Launcher (รองรับการค้นหา 100+ เกม)
-- ไฮไลต์เกมปัจจุบันด้านบนสุด + ค้นหาเกม + สวิตช์ Auto-Load + โหมด Universal Hub

local Launcher = {}

local function formatEntryLabel(entry: any, isDetected: boolean): string
	if isDetected then
		return string.format("★ %s  [%s • v%s]", entry.name, entry.category, entry.version)
	end
	return string.format("%s  [%s • v%s]", entry.name, entry.category, entry.version)
end

function Launcher.Open(ctx: any)
	local WindUI = ctx.WindUI
	local Registry = ctx.Registry
	local Config = ctx.Config
	local I18n = ctx.I18n
	local t = I18n.t
	local g = Config.LoadGlobal()

	ctx.ClearActiveSession()

	local maid = ctx.Maid.new(ctx.LiveState)
	ctx.SetActiveMaid(maid)

	local detected = Registry.DetectCurrentGame()
	local allGames = Registry.GetAll()
	local toggleKeyCode = (Enum.KeyCode :: any)[g.toggleKey or "RightControl"] or Enum.KeyCode.RightControl

	local Window = WindUI:CreateWindow({
		Title = t("hub_title"),
		Author = t("launcher_author"),
		Icon = "crown",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(600, 440),
		MinSize = Vector2.new(500, 360),
		MaxSize = Vector2.new(840, 600),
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
		Title = "v" .. tostring(if ctx.Themes and ctx.Themes.VERSION then ctx.Themes.VERSION else "3.8.0"),
		Icon = "sparkles",
		Color = Color3.fromHex("#7C4DFF"),
	})

	Window:Tag({
		Title = if detected then "MATCHED" else "LAUNCHER",
		Icon = if detected then "check" else "layers",
		Color = if detected then Color3.fromHex("#22C55E") else Color3.fromHex("#00E5FF"),
	})

	-- ============================================================
	--  TAB 1: Game Selector
	-- ============================================================
	local SelectTab = Window:Tab({
		Title = t("tab_launcher"),
		Icon = "layout-grid",
	})

	-- Detected Current Game Card (Highlighted at top!)
	if detected then
		SelectTab:Paragraph({
			Title = "★ " .. t("detected_title") .. ": " .. detected.name,
			Desc = t("detected_match", detected.name, detected.version, detected.category, detected.featuresCount),
		})

		SelectTab:Button({
			Title = t("btn_launch_detected", detected.name),
			Desc = t("btn_launch_detected_desc"),
			Icon = detected.icon or "play",
			Callback = function()
				task.defer(function()
					ctx.LaunchGame(detected.id)
				end)
			end,
		})

		SelectTab:Toggle({
			Title = t("toggle_autoload"),
			Desc = t("toggle_autoload_desc"),
			Icon = "fast-forward",
			Value = g.autoLoadGames[detected.id] == true,
			Callback = function(v: boolean)
				g.autoLoadGames[detected.id] = v
				Config.SaveGlobal()
				WindUI:Notify({
					Title = "Newsoyes Launcher",
					Content = if v
						then ("ตั้งค่า Auto-Load สำหรับ " .. detected.name .. " แล้ว")
						else ("ปิด Auto-Load สำหรับ " .. detected.name .. " แล้ว"),
					Icon = "fast-forward",
					Duration = 2.5,
				})
			end,
		})
	else
		SelectTab:Paragraph({
			Title = t("detected_title"),
			Desc = t("detected_none", game.PlaceId),
		})

		SelectTab:Button({
			Title = t("btn_launch_universal"),
			Desc = t("btn_launch_universal_desc"),
			Icon = "globe",
			Callback = function()
				task.defer(function()
					ctx.LaunchGame("universal")
				end)
			end,
		})
	end

	-- Quick Launch Cards (กดเลือกเกมและรันได้ทันทีในคลิกเดียว)
	SelectTab:Section({
		Title = if I18n.Language == "EN" then "Quick Launch — Choose a Game" else "เลือกเกมที่ต้องการรัน (กดปุ่มเดียวเข้าเลย)",
	})

	local quickLimit = math.min(#allGames, 8)
	for i = 1, quickLimit do
		local entry = allGames[i]
		local isMatch = detected ~= nil and detected.id == entry.id
		local titlePrefix = if isMatch then "★ " else ""
		local statusBadge = if isMatch then "  [เกมปัจจุบัน]" else ""
		if I18n.Language == "EN" and isMatch then
			statusBadge = "  [CURRENT]"
		end
		local btnTitle = titlePrefix .. entry.name .. statusBadge
		local btnDesc = string.format("%s  •  v%s  •  %d+ ฟีเจอร์\n%s", entry.category, entry.version, entry.featuresCount, entry.subtitle)
		if I18n.Language == "EN" then
			btnDesc = string.format("%s  •  v%s  •  %d+ features\n%s", entry.category, entry.version, entry.featuresCount, entry.subtitle)
		end
		local targetId = entry.id
		SelectTab:Button({
			Title = btnTitle,
			Desc = btnDesc,
			Icon = entry.icon or "play",
			Callback = function()
				task.defer(function()
					ctx.LaunchGame(targetId)
				end)
			end,
		})
	end

	-- Scalable Searchable Game Library (Ready for 100+ Games!)
	SelectTab:Section({
		Title = t("sec_browser", #allGames),
	})

	local labelToEntry: { [string]: any } = {}
	local function buildDropdownValues(entries: { any }): { string }
		table.clear(labelToEntry)
		local labels: { string } = {}
		for _, entry in ipairs(entries) do
			local isMatch = detected ~= nil and detected.id == entry.id
			local lbl = formatEntryLabel(entry, isMatch)
			labelToEntry[lbl] = entry
			table.insert(labels, lbl)
		end
		if #labels == 0 then
			table.insert(labels, "(ไม่พบเกมที่ค้นหา)")
		end
		return labels
	end

	local initialLabels = buildDropdownValues(allGames)
	local selectedEntry = detected or allGames[1]
	local initialSelectedLabel = if detected
		then formatEntryLabel(detected, true)
		else initialLabels[1]

	local SelectedDetailCard = SelectTab:Paragraph({
		Title = selectedEntry.name .. " (v" .. selectedEntry.version .. ")",
		Desc = string.format(
			"%s\nหมวดหมู่: %s  |  สถานะ: %s  |  ฟีเจอร์: %d+ ระบบ",
			selectedEntry.subtitle,
			selectedEntry.category,
			selectedEntry.status,
			selectedEntry.featuresCount
		),
	})

	local function updateDetailCard(entry: any)
		if not entry then
			return
		end
		selectedEntry = entry
		pcall(function()
			if type(setthreadidentity) == "function" then
				pcall(setthreadidentity, 8)
			end
			SelectedDetailCard:SetTitle(entry.name .. " (v" .. entry.version .. ")")
			SelectedDetailCard:SetDesc(string.format(
				"%s\nหมวดหมู่: %s  |  สถานะ: %s  |  ฟีเจอร์: %d+ ระบบ",
				entry.subtitle,
				entry.category,
				entry.status,
				entry.featuresCount
			))
		end)
	end

	local GameDropdown: any = nil

	SelectTab:Input({
		Title = t("input_search"),
		Placeholder = t("input_search_ph"),
		Callback = function(query: string)
			local filtered = Registry.Search(query)
			local newLabels = buildDropdownValues(filtered)
			if GameDropdown then
				pcall(function()
					GameDropdown:Refresh(newLabels)
				end)
			end
			if filtered[1] then
				updateDetailCard(filtered[1])
			end
		end,
	})

	GameDropdown = SelectTab:Dropdown({
		Title = t("dd_select_game"),
		Values = initialLabels,
		Value = initialSelectedLabel,
		Callback = function(lbl: string)
			local entry = labelToEntry[lbl]
			if entry then
				updateDetailCard(entry)
			end
		end,
	})

	SelectTab:Button({
		Title = t("btn_launch_selected"),
		Desc = t("btn_launch_selected_desc"),
		Icon = "play",
		Callback = function()
			if selectedEntry then
				local targetId = selectedEntry.id
				task.defer(function()
					ctx.LaunchGame(targetId)
				end)
			end
		end,
	})

	if detected then
		SelectTab:Button({
			Title = t("btn_launch_universal"),
			Desc = t("btn_launch_universal_desc"),
			Icon = "globe",
			Callback = function()
				task.defer(function()
					ctx.LaunchGame("universal")
				end)
			end,
		})
	end

	-- ============================================================
	--  TAB 2: Launcher Settings
	-- ============================================================
	local SettingsTab = Window:Tab({
		Title = t("tab_settings"),
		Icon = "settings",
	})

	SettingsTab:Section({ Title = t("sec_interface") })

	SettingsTab:Dropdown({
		Title = t("dd_language"),
		Values = { "TH", "EN" },
		Value = g.language or "TH",
		Callback = function(lang: string)
			if lang ~= g.language then
				g.language = lang
				I18n.SetLanguage(lang)
				Config.SaveGlobal()
				task.defer(function()
					ctx.OpenLauncher()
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
				Window:SetToggleKey(kc)
			end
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
			if not v and type(Config.ClearTeleportQueue) == "function" then
				Config.ClearTeleportQueue()
			end
		end,
	})

	SettingsTab:Button({
		Title = t("btn_reset_autoload"),
		Icon = "rotate-ccw",
		Callback = function()
			g.autoLoadGames = {}
			Config.SaveGlobal()
			WindUI:Notify({
				Title = "Newsoyes Launcher",
				Content = "รีเซ็ตการตั้งค่า Auto-Load ทุกเกมแล้ว",
				Icon = "rotate-ccw",
				Duration = 2.5,
			})
		end,
	})

	SettingsTab:Divider()

	SettingsTab:Button({
		Title = t("unload_hub"),
		Desc = t("unload_hub_desc"),
		Icon = "power",
		Callback = function()
			ctx.ShutdownAll()
		end,
	})

	-- ============================================================
	--  TAB 3: Team Newsoyes
	-- ============================================================
	local BrandTab = Window:Tab({
		Title = t("tab_about"),
		Icon = "crown",
	})

	local hubVer = tostring(if ctx.Themes and ctx.Themes.VERSION then ctx.Themes.VERSION else "3.8.0")

	local gameNames = {}
	for _, entry in ipairs(allGames) do
		table.insert(gameNames, entry.name)
	end

	BrandTab:Paragraph({
		Title = "Team Newsoyes  •  Multi-Game Hub v" .. hubVer,
		Desc = string.format(
			"แพลตฟอร์มรวมสคริปต์ระดับ Flagship ของทีม Newsoyes\n• สถาปัตยกรรม Modular รองรับการเพิ่มเกมใหม่ได้ 100+ เกม + Cloud Manifest\n• 3 ธีมเฉพาะทีม (Cyber / Gold / Crimson) + Mini-HUD + Discord Webhook + WebSocket Dashboard\n• ระบบ Multi-Profile JSON Config + แชร์โค้ด NEWSOYES:... + Auto-Reexecute ข้ามเซิร์ฟเวอร์\n• เกมที่พร้อมใช้งานตอนนี้: %d โมดูล (%s)",
			#allGames,
			table.concat(gameNames, " + ")
		),
	})

	BrandTab:Paragraph({
		Title = "Changelog (อัปเดตล่าสุด)",
		Desc = ctx.Themes.CHANGELOG,
	})

	pcall(function()
		Window:SelectTab(1)
	end)

	WindUI:Notify({
		Title = "Newsoyes Hub v" .. hubVer,
		Content = if detected
			then ("ตรวจพบเกม: " .. detected.name .. " — พร้อมเปิดใช้งาน!")
			else "เปิดหน้า Launcher แล้ว เลือกเกมหรือ Universal Hub ได้เลย",
		Icon = "crown",
		Duration = 3.5,
	})
end

return Launcher
