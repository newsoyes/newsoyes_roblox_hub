-- ============================================================
--  Newsoyes Hub v3.12.0 (Bundled Single-File Release)
--  Team: Newsoyes
--  Built: 2026-12-23 00:24:22
--  DO NOT EDIT DIRECTLY -- edit core/ or games/ and run: python build.py
-- ============================================================

local __NEWSOYES_MODULES = {}
rawset(getfenv(), '__NEWSOYES_MODULES', __NEWSOYES_MODULES)

-- >>> MODULE: core/maid
__NEWSOYES_MODULES['core/maid'] = function()
-- Newsoyes Hub | Core Maid & Anti-Crash Lifecycle Manager
-- จัดการ Connections, RenderSteps, Drawing, Table Overrides, และ Loops อย่างปลอดภัย
-- มาพร้อม pcall Guard + Error Circuit Breaker + Drawing Handle Cap เพื่อกันเกมค้างหรือ Crash

local RunService = game:GetService("RunService")

local Maid = {}
Maid.__index = Maid

local MAX_DRAWINGS_PER_MAID = 360

local function ensureIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, 8)
	end
end

type MaidObject = typeof(setmetatable({} :: {
	_alive: boolean,
	_connections: { RBXScriptConnection },
	_renderSteps: { string },
	_drawings: { any },
	_overrides: { { tbl: any, key: any, original: any } },
	_cleanups: { () -> () },
	_liveState: any,
	_errorCount: number,
}, Maid))

function Maid.new(liveState: any?): MaidObject
	local self = setmetatable({
		_alive = true,
		_connections = {},
		_renderSteps = {},
		_drawings = {},
		_overrides = {},
		_cleanups = {},
		_liveState = liveState,
		_errorCount = 0,
	}, Maid)
	return self
end

function Maid:IsAlive(): boolean
	if not self._alive then
		return false
	end
	if type(self._liveState) == "table" and type(self._liveState.alive) == "function" then
		local ok, res = pcall(self._liveState.alive)
		return ok and res == true
	end
	return true
end

function Maid:GetErrorCount(): number
	return self._errorCount
end

function Maid:GetDrawingCount(): number
	return #self._drawings
end

function Maid:Connect(signal: RBXScriptSignal, fn: (...any) -> ()): RBXScriptConnection
	local consecErrs = 0
	local pauseUntil = 0
	local lastWarnAt = 0

	local conn = signal:Connect(function(...)
		if not self:IsAlive() then
			return
		end
		if pauseUntil > 0 then
			if os.clock() < pauseUntil then
				return
			end
			pauseUntil = 0
		end
		local ok, err = pcall(fn, ...)
		if ok then
			consecErrs = 0
		else
			self._errorCount += 1
			consecErrs += 1
			local now = os.clock()
			if now - lastWarnAt >= 5.0 then
				lastWarnAt = now
				warn("[Newsoyes Shield] Signal error isolated:", tostring(err))
			end
			if consecErrs >= 12 then
				pauseUntil = now + 0.5
				consecErrs = 0
			end
		end
	end)
	table.insert(self._connections, conn)
	return conn
end

function Maid:BindRenderStep(name: string, priority: number, fn: (number) -> ())
	pcall(function()
		RunService:UnbindFromRenderStep(name)
	end)

	local consecErrs = 0
	local pauseUntil = 0
	local lastWarnAt = 0

	RunService:BindToRenderStep(name, priority, function(dt: number)
		if not self:IsAlive() then
			pcall(function()
				RunService:UnbindFromRenderStep(name)
			end)
			return
		end
		if pauseUntil > 0 then
			if os.clock() < pauseUntil then
				return
			end
			pauseUntil = 0
		end
		local ok, err = pcall(fn, dt)
		if ok then
			consecErrs = 0
		else
			self._errorCount += 1
			consecErrs += 1
			local now = os.clock()
			if now - lastWarnAt >= 5.0 then
				lastWarnAt = now
				warn("[Newsoyes Shield] RenderStep '" .. name .. "' error isolated:", tostring(err))
			end
			if consecErrs >= 10 then
				pauseUntil = now + 0.5
				consecErrs = 0
			end
		end
	end)
	table.insert(self._renderSteps, name)
end

function Maid:Add(fn: () -> ())
	if type(fn) == "function" then
		table.insert(self._cleanups, fn)
	end
end

function Maid:AddDrawing(drawType: string, props: { [string]: any }?): any
	if not self._alive then
		return nil
	end
	if #self._drawings >= MAX_DRAWINGS_PER_MAID then
		return nil
	end
	if typeof(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
		return nil
	end
	local drawNew: any = Drawing.new
	local ok, obj = pcall(drawNew, drawType)
	if not ok or not obj then
		return nil
	end
	if props then
		for k, v in pairs(props) do
			-- Real quirk: never set NumSides on Circle
			if not (drawType == "Circle" and k == "NumSides") then
				pcall(function()
					obj[k] = v
				end)
			end
		end
	end
	table.insert(self._drawings, obj)
	return obj
end

function Maid:RemoveDrawing(obj: any)
	if not obj then
		return
	end
	for i = #self._drawings, 1, -1 do
		if self._drawings[i] == obj then
			table.remove(self._drawings, i)
			break
		end
	end
	pcall(function()
		obj.Visible = false
		obj:Remove()
	end)
end

function Maid:Override(tbl: any, key: any, replacement: any)
	if type(tbl) ~= "table" then
		return
	end
	for _, entry in ipairs(self._overrides) do
		if entry.tbl == tbl and entry.key == key then
			pcall(function()
				tbl[key] = replacement
			end)
			return
		end
	end
	local origVal = tbl[key]
	table.insert(self._overrides, {
		tbl = tbl,
		key = key,
		original = origVal,
	})
	pcall(function()
		tbl[key] = replacement
	end)
end

function Maid:RestoreOverride(tbl: any, key: any)
	for i = #self._overrides, 1, -1 do
		local entry = self._overrides[i]
		if entry.tbl == tbl and entry.key == key then
			pcall(function()
				entry.tbl[entry.key] = entry.original
			end)
			table.remove(self._overrides, i)
			return
		end
	end
end

function Maid:Spawn(fn: (MaidObject) -> ())
	task.spawn(function()
		local ok, err = pcall(fn, self)
		if not ok and self._alive then
			self._errorCount += 1
			warn("[Newsoyes Maid] Task error:", err)
		end
	end)
end

function Maid:Destroy()
	if not self._alive then
		return
	end
	self._alive = false
	ensureIdentity()

	-- 1) Unbind render loops & disconnect signals FIRST so nothing touches Drawings during teardown
	for _, stepName in ipairs(self._renderSteps) do
		pcall(function()
			RunService:UnbindFromRenderStep(stepName)
		end)
	end
	table.clear(self._renderSteps)

	for _, conn in ipairs(self._connections) do
		pcall(function()
			if conn.Connected then
				conn:Disconnect()
			end
		end)
	end
	table.clear(self._connections)

	-- 2) Restore game table overrides before removing visuals
	for i = #self._overrides, 1, -1 do
		local entry = self._overrides[i]
		pcall(function()
			entry.tbl[entry.key] = entry.original
		end)
	end
	table.clear(self._overrides)

	-- 3) Remove native Drawing handles cleanly
	for _, obj in ipairs(self._drawings) do
		pcall(function()
			obj.Visible = false
			obj:Remove()
		end)
	end
	table.clear(self._drawings)

	-- 4) Run custom cleanup callbacks
	for i = #self._cleanups, 1, -1 do
		pcall(self._cleanups[i])
	end
	table.clear(self._cleanups)
end

return Maid

end

-- >>> MODULE: core/i18n
__NEWSOYES_MODULES['core/i18n'] = function()
-- Newsoyes Hub | Bilingual Localization (TH / EN)
-- ค่าเริ่มต้นภาษาไทย และสลับเป็นภาษาอังกฤษได้ทันทีใน Settings

local I18n = {}
I18n.Language = "TH"

local DICT: { [string]: { TH: string, EN: string } } = {
	-- Brand & Common
	hub_title = { TH = "Newsoyes Hub", EN = "Newsoyes Hub" },
	team_name = { TH = "Team Newsoyes", EN = "Team Newsoyes" },
	launcher_author = { TH = "Team Newsoyes  •  Multi-Game Hub", EN = "Team Newsoyes  •  Multi-Game Hub" },
	ready_title = { TH = "Newsoyes Hub พร้อมใช้งาน!", EN = "Newsoyes Hub Ready!" },
	switch_game = { TH = "สลับเกม / กลับหน้า Launcher", EN = "Switch Game / Open Launcher" },
	switch_game_desc = { TH = "ปิดหน้าต่างนี้แล้วกลับไปหน้าเลือกเกมของ Newsoyes Hub", EN = "Close this game menu and return to the Newsoyes Game Launcher" },
	unload_hub = { TH = "หยุดสคริปต์และปิด Newsoyes Hub", EN = "Unload & Close Newsoyes Hub" },
	unload_hub_desc = { TH = "ล้างลูป, ESP, Hook และปิดหน้าต่างทั้งหมดอย่างสะอาด", EN = "Cleanly tear down all loops, ESP, overrides and close the window" },

	-- Launcher
	tab_launcher = { TH = "เลือกเกม", EN = "Game Selector" },
	tab_settings = { TH = "ตั้งค่า", EN = "Settings" },
	tab_about = { TH = "Newsoyes", EN = "Newsoyes" },
	detected_title = { TH = "ตรวจพบแมพปัจจุบัน", EN = "Current Experience Detected" },
	detected_match = {
		TH = "เกม: %s (v%s)\nหมวดหมู่: %s  |  ฟีเจอร์: %d+ ระบบ\nสถานะ: รองรับเต็มรูปแบบ พร้อมใช้งานทันที!",
		EN = "Game: %s (v%s)\nCategory: %s  |  Features: %d+ systems\nStatus: Fully supported and ready to launch!",
	},
	detected_none = {
		TH = "ยังไม่มีสคริปต์เฉพาะสำหรับแมพนี้ (PlaceId: %d)\nคุณสามารถเปิด Universal Hub เพื่อใช้เครื่องมือพื้นฐานได้ทุกแมพทันที",
		EN = "No dedicated script for this experience yet (PlaceId: %d)\nYou can launch Universal Hub to use all core tools in any game.",
	},
	btn_launch_detected = { TH = "เข้าสคริปต์: %s", EN = "Launch: %s" },
	btn_launch_detected_desc = { TH = "เปิดหน้าต่าง Pro Hub สำหรับเกมที่กำลังเล่นอยู่ทันที", EN = "Open the full Pro Hub for your current game" },
	toggle_autoload = { TH = "เข้าเกมนี้อัตโนมัติครั้งถัดไป (Auto-Load)", EN = "Auto-Load This Game Next Time" },
	toggle_autoload_desc = { TH = "ข้ามหน้าเลือกเกมและโหลดสคริปต์เกมนี้ให้อัตโนมัติ (แก้คืนได้ใน Settings)", EN = "Skip the launcher next time for this game (can be reset in Settings)" },
	sec_browser = { TH = "คลังเกมทั้งหมด (%d เกม — รองรับ 100+ เกม)", EN = "Game Library (%d Games — Built for 100+)" },
	input_search = { TH = "ค้นหาเกม (Search Games)", EN = "Search Games" },
	input_search_ph = { TH = "พิมพ์ชื่อเกม, แท็ก หรือหมวดหมู่...", EN = "Type game name, tag, or category..." },
	dd_select_game = { TH = "เลือกเกมที่ต้องการรัน", EN = "Select Game to Launch" },
	btn_launch_selected = { TH = "รันเกมที่เลือก", EN = "Launch Selected Game" },
	btn_launch_selected_desc = { TH = "โหลดและเปิดเมนูของเกมที่เลือกจากรายการด้านบน", EN = "Load and open the hub for the selected game" },
	btn_launch_universal = { TH = "เปิด Universal Hub (ใช้ได้ทุกแมพ)", EN = "Launch Universal Hub (Any Game)" },
	btn_launch_universal_desc = { TH = "Movement, ESP, Visuals, Anti-AFK และเครื่องมือเซิร์ฟเวอร์", EN = "Movement, ESP, Visuals, Anti-AFK and server utilities" },

	-- Settings & Config
	sec_config = { TH = "ระบบโปรไฟล์ & เซฟค่า (Config Manager)", EN = "Config & Profiles Manager" },
	dd_profile = { TH = "เลือกโปรไฟล์ (Active Profile)", EN = "Active Profile" },
	input_new_profile = { TH = "สร้างโปรไฟล์ใหม่ (ชื่อโปรไฟล์)", EN = "Create New Profile (Name)" },
	input_new_profile_ph = { TH = "เช่น AFK Gym, Mission Raid...", EN = "e.g. AFK Gym, Mission Raid..." },
	btn_save_profile = { TH = "บันทึกโปรไฟล์ตอนนี้", EN = "Save Current Profile" },
	btn_load_profile = { TH = "โหลดโปรไฟล์ที่เลือก", EN = "Load Selected Profile" },
	btn_delete_profile = { TH = "ลบโปรไฟล์ที่เลือก", EN = "Delete Selected Profile" },
	sec_interface = { TH = "หน้าตาและระบบหลัก (Interface & Core)", EN = "Interface & Core" },
	dd_language = { TH = "ภาษา (Language)", EN = "Language" },
	dd_theme = { TH = "ธีมสี (Theme)", EN = "Theme" },
	key_toggle_ui = { TH = "ปุ่มซ่อน / แสดงเมนู", EN = "Toggle Menu Keybind" },
	toggle_teleport = { TH = "รันต่ออัตโนมัติเวลาวาร์ปแมพ (HQ ↔ Missions)", EN = "Auto-Reexecute on Teleport (HQ ↔ Missions)" },
	toggle_teleport_desc = { TH = "ใช้ queue_on_teleport เพื่อให้ Newsoyes Hub เปิดต่อเองเมื่อเปลี่ยนเซิร์ฟเวอร์", EN = "Uses queue_on_teleport to automatically reload Newsoyes Hub after server transfer" },
	btn_reset_autoload = { TH = "รีเซ็ตการจำ Auto-Load ทุกเกม", EN = "Reset All Auto-Load Preferences" },

	-- Universal Tabs / Features
	tab_movement = { TH = "Player", EN = "Player" },
	tab_visuals = { TH = "Visuals", EN = "Visuals" },
	tab_utility = { TH = "Utility", EN = "Utility" },
	sec_movement = { TH = "การเคลื่อนที่ (Movement)", EN = "Movement" },
	tgl_walkspeed = { TH = "ปลดล็อกความเร็วเดิน (WalkSpeed)", EN = "Custom WalkSpeed" },
	sld_walkspeed = { TH = "ความเร็วเดิน (Speed)", EN = "WalkSpeed Value" },
	tgl_jumppower = { TH = "ปลดล็อกพลังกระโดด (JumpPower)", EN = "Custom JumpPower" },
	sld_jumppower = { TH = "พลังกระโดด (JumpPower)", EN = "JumpPower Value" },
	tgl_infjump = { TH = "กระโดดไม่จำกัด (Infinite Jump)", EN = "Infinite Jump" },
	tgl_noclip = { TH = "ทะลุกำแพง (Noclip)", EN = "Noclip" },
	tgl_fly = { TH = "บินอิสระ (Smooth Fly)", EN = "Smooth Fly" },
	sld_flyspeed = { TH = "ความเร็วการบิน (Fly Speed)", EN = "Fly Speed" },
	sec_visuals = { TH = "การมองเห็นและภาพ (Visuals)", EN = "Visuals & Lighting" },
	tgl_fullbright = { TH = "ภาพสว่างเต็มที่ (Fullbright + No Fog)", EN = "Fullbright + No Fog" },
	tgl_noweather = { TH = "ปิดฝน / หิมะ / ฝุ่นพายุ", EN = "Disable Weather (Rain / Snow / Dust)" },
	tgl_fpsboost = { TH = "โหมดเพิ่ม FPS (ลดเงาและเอฟเฟกต์)", EN = "FPS Booster (Low FX)" },
	tgl_customfov = { TH = "ปรับมุมกล้อง (Custom FOV)", EN = "Custom Camera FOV" },
	sld_fov = { TH = "องศามุมกล้อง (Camera FOV)", EN = "Camera FOV" },
	tgl_player_esp = { TH = "ESP ผู้เล่น / เพื่อนร่วมทีม", EN = "Player / Ally ESP" },
	sec_utility = { TH = "เครื่องมือและเซิร์ฟเวอร์ (Utility)", EN = "Utility & Server" },
	tgl_antiafk = { TH = "กันหลุด AFK (Anti-AFK)", EN = "Anti-AFK Protection" },
	dd_tp_player = { TH = "วาร์ปไปหาผู้เล่น (Teleport to Player)", EN = "Teleport to Player" },
	btn_tp_player = { TH = "วาร์ปไปหาผู้เล่นที่เลือก", EN = "Teleport Now" },
	btn_refresh_players = { TH = "รีเฟรชรายชื่อผู้เล่น", EN = "Refresh Player List" },
	btn_rejoin = { TH = "เข้าเซิร์ฟเวอร์เดิมใหม่ (Rejoin)", EN = "Rejoin Current Server" },
	btn_serverhop = { TH = "ย้ายเซิร์ฟเวอร์ใหม่ (Server Hop)", EN = "Server Hop" },
	btn_copy_job = { TH = "คัดลอก JobId / PlaceId", EN = "Copy JobId & PlaceId" },

	-- Operation Z-Day Tabs
	tab_zday_gym = { TH = "Gym & Skill", EN = "Gym & Skill" },
	tab_zday_rewards = { TH = "Rewards", EN = "Rewards" },
	tab_zday_implants = { TH = "Implants", EN = "Implants" },
	tab_zday_combat = { TH = "Combat", EN = "Combat" },
	tab_zday_missions = { TH = "Missions", EN = "Missions" },
	tab_zday_esp = { TH = "ESP & View", EN = "ESP & View" },
}

function I18n.SetLanguage(lang: string)
	if lang == "EN" or lang == "TH" then
		I18n.Language = lang
	end
end

function I18n.t(key: string, ...: any): string
	local entry = DICT[key]
	if not entry then
		return key
	end
	local template = if I18n.Language == "EN" then entry.EN else entry.TH
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, template, ...)
		if ok then
			return formatted
		end
	end
	return template
end

return I18n

end

-- >>> MODULE: core/config
__NEWSOYES_MODULES['core/config'] = function()
-- Newsoyes Hub | Multi-Profile JSON Config & Teleport Persistence Manager
-- โครงสร้างโฟลเดอร์ใน Executor Workspace:
--   NewsoyesHub/global.json
--   NewsoyesHub/configs/<gameId>/<profileName>.json
--   NewsoyesHub/autoload_bundle.luau

local HttpService = game:GetService("HttpService")

local Config = {}

-- Capture getgenv() once per module load (Real notes-getgenv-identity safe)
local sharedGenv: { [string]: any } = if type(getgenv) == "function" then getgenv() else {}

local ROOT_DIR = "NewsoyesHub"
local CONFIGS_DIR = ROOT_DIR .. "/configs"
local GLOBAL_FILE = ROOT_DIR .. "/global.json"
local AUTOLOAD_BUNDLE_FILE = ROOT_DIR .. "/autoload_bundle.luau"

local hasFS = type(writefile) == "function"
	and type(readfile) == "function"
	and type(isfile) == "function"
	and type(isfolder) == "function"
	and type(makefolder) == "function"

local function ensureDir(path: string)
	if not hasFS then
		return
	end
	pcall(function()
		if not isfolder(path) then
			makefolder(path)
		end
	end)
end

local function sanitizeName(name: string): string
	local cleaned = string.gsub(name or "", "[^%w_%-%s]", "")
	cleaned = string.gsub(cleaned, "^%s*(.-)%s*$", "%1")
	if cleaned == "" then
		return "Default"
	end
	return string.sub(cleaned, 1, 32)
end

local function deepCopy(tbl: any): any
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy = {}
	for k, v in pairs(tbl) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function mergeDefaults(defaults: { [string]: any }, loaded: { [string]: any }?): { [string]: any }
	local out = deepCopy(defaults)
	if type(loaded) == "table" then
		for k, v in pairs(loaded) do
			if type(v) == "table" and type(out[k]) == "table" then
				out[k] = mergeDefaults(out[k], v)
			else
				out[k] = v
			end
		end
	end
	return out
end

local GLOBAL_DEFAULTS = {
	language = "TH",
	theme = "Newsoyes Cyber",
	toggleKey = "RightControl",
	autoTeleport = true,
	watermarkEnabled = true,
	watermarkPosition = "TopRight",
	crosshairEnabled = false,
	webhookUrl = "",
	webhookEnabled = false,
	webhookRebirthEvery = 1,
	webhookHourly = true,
	webhookLoot = true,
	webhookMission = true,
	companionEnabled = true,
	companionUrl = "ws://127.0.0.1:8765",
	autoLoadGames = {} :: { [string]: boolean },
	activeProfiles = {} :: { [string]: string },
}

local cachedGlobal: { [string]: any }? = nil

function Config.HasFilesystem(): boolean
	return hasFS
end

function Config.LoadGlobal(): { [string]: any }
	if cachedGlobal then
		return cachedGlobal
	end
	ensureDir(ROOT_DIR)
	ensureDir(CONFIGS_DIR)

	local loaded: { [string]: any }? = nil
	if hasFS and isfile(GLOBAL_FILE) then
		local ok, raw = pcall(readfile, GLOBAL_FILE)
		if ok and type(raw) == "string" and raw ~= "" then
			local decOk, decoded = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if decOk and type(decoded) == "table" then
				loaded = decoded
			end
		end
	end

	local merged = mergeDefaults(GLOBAL_DEFAULTS, loaded)
	cachedGlobal = merged
	return merged
end

function Config.SaveGlobal()
	if not hasFS or not cachedGlobal then
		return
	end
	ensureDir(ROOT_DIR)
	pcall(function()
		local encoded = HttpService:JSONEncode(cachedGlobal)
		writefile(GLOBAL_FILE, encoded)
	end)
end

function Config.GetActiveProfileName(gameId: string): string
	local g = Config.LoadGlobal()
	local name = g.activeProfiles[gameId]
	if type(name) == "string" and name ~= "" then
		return sanitizeName(name)
	end
	return "Default"
end

function Config.SetActiveProfileName(gameId: string, profileName: string)
	local g = Config.LoadGlobal()
	g.activeProfiles[gameId] = sanitizeName(profileName)
	Config.SaveGlobal()
end

function Config.ListProfiles(gameId: string): { string }
	local profiles = { "Default" }
	local seen: { [string]: boolean } = { Default = true }
	if not hasFS or type(listfiles) ~= "function" then
		return profiles
	end

	local dir = CONFIGS_DIR .. "/" .. gameId
	ensureDir(CONFIGS_DIR)
	ensureDir(dir)

	local ok, files = pcall(listfiles, dir)
	if ok and type(files) == "table" then
		for _, fullPath in ipairs(files) do
			local fileName = string.match(fullPath, "([^/\\]+)%.json$")
			if fileName and fileName ~= "" and not seen[fileName] then
				seen[fileName] = true
				table.insert(profiles, fileName)
			end
		end
	end
	table.sort(profiles, function(a, b)
		if a == "Default" then
			return true
		end
		if b == "Default" then
			return false
		end
		return a < b
	end)
	return profiles
end

function Config.LoadProfile(gameId: string, profileName: string, defaults: { [string]: any }): { [string]: any }
	local cleanName = sanitizeName(profileName)
	local dir = CONFIGS_DIR .. "/" .. gameId
	local path = dir .. "/" .. cleanName .. ".json"

	ensureDir(CONFIGS_DIR)
	ensureDir(dir)

	local loaded: { [string]: any }? = nil
	if hasFS and isfile(path) then
		local ok, raw = pcall(readfile, path)
		if ok and type(raw) == "string" and raw ~= "" then
			local decOk, decoded = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if decOk and type(decoded) == "table" then
				loaded = decoded
			end
		end
	end
	return mergeDefaults(defaults, loaded)
end

function Config.SaveProfile(gameId: string, profileName: string, data: { [string]: any }): boolean
	if not hasFS then
		return false
	end
	local cleanName = sanitizeName(profileName)
	local dir = CONFIGS_DIR .. "/" .. gameId
	local path = dir .. "/" .. cleanName .. ".json"

	ensureDir(CONFIGS_DIR)
	ensureDir(dir)

	local ok = pcall(function()
		writefile(path, HttpService:JSONEncode(data))
	end)
	return ok
end

function Config.DeleteProfile(gameId: string, profileName: string): boolean
	local cleanName = sanitizeName(profileName)
	if cleanName == "Default" then
		return false
	end
	if not hasFS or type(delfile) ~= "function" then
		return false
	end
	local path = CONFIGS_DIR .. "/" .. gameId .. "/" .. cleanName .. ".json"
	if isfile(path) then
		return pcall(delfile, path)
	end
	return false
end

-- Export / Import Config Share Code (NEWSOYES:<base64>) สำหรับแชร์ค่าตั้งค่าในทีม
local function b64Encode(str: string): string?
	local ok, res
	if type(crypt) == "table" then
		if type(crypt.base64_encode) == "function" then
			ok, res = pcall(crypt.base64_encode, str)
			if ok and type(res) == "string" then
				return res
			end
		elseif type(crypt.base64encode) == "function" then
			ok, res = pcall(crypt.base64encode, str)
			if ok and type(res) == "string" then
				return res
			end
		end
	end
	if type(base64_encode) == "function" then
		ok, res = pcall(base64_encode, str)
		if ok and type(res) == "string" then
			return res
		end
	end
	if type(base64) == "table" and type(base64.encode) == "function" then
		ok, res = pcall(base64.encode, str)
		if ok and type(res) == "string" then
			return res
		end
	end
	return nil
end

local function b64Decode(str: string): string?
	local ok, res
	if type(crypt) == "table" then
		if type(crypt.base64_decode) == "function" then
			ok, res = pcall(crypt.base64_decode, str)
			if ok and type(res) == "string" then
				return res
			end
		elseif type(crypt.base64decode) == "function" then
			ok, res = pcall(crypt.base64decode, str)
			if ok and type(res) == "string" then
				return res
			end
		end
	end
	if type(base64_decode) == "function" then
		ok, res = pcall(base64_decode, str)
		if ok and type(res) == "string" then
			return res
		end
	end
	if type(base64) == "table" and type(base64.decode) == "function" then
		ok, res = pcall(base64.decode, str)
		if ok and type(res) == "string" then
			return res
		end
	end
	return nil
end

function Config.ExportShareCode(gameId: string, data: { [string]: any }): (boolean, string)
	local ok, json = pcall(function()
		return HttpService:JSONEncode({
			g = gameId,
			v = 3,
			d = data,
		})
	end)
	if not ok or type(json) ~= "string" then
		return false, "JSON encode failed"
	end
	local enc = b64Encode(json)
	if not enc then
		return false, "Base64 API unavailable"
	end
	return true, "NEWSOYES:" .. enc
end

function Config.ImportShareCode(code: string, expectedGameId: string, defaults: { [string]: any }): (boolean, any)
	local trimmed = string.gsub(code or "", "^%s*(.-)%s*$", "%1")
	if string.sub(trimmed, 1, 9) ~= "NEWSOYES:" then
		return false, "โค้ดไม่ถูกต้อง (ต้องขึ้นต้นด้วย NEWSOYES:)"
	end
	local body = string.sub(trimmed, 10)
	local decOk, raw = pcall(b64Decode, body)
	if not decOk or type(raw) ~= "string" or raw == "" then
		return false, "ถอดรหัส Base64 ไม่สำเร็จ"
	end
	local jsonOk, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not jsonOk or type(decoded) ~= "table" or type(decoded.d) ~= "table" then
		return false, "โครงสร้าง Config ไม่ถูกต้อง"
	end
	if decoded.g ~= expectedGameId then
		return false, "โค้ดนี้เป็นของเกม '" .. tostring(decoded.g) .. "' ไม่ตรงกับเกมปัจจุบัน"
	end
	return true, mergeDefaults(defaults, decoded.d)
end

-- สร้าง Debounced Auto-Saver เพื่อไม่ให้เขียนไฟล์ถี่เกินไปตอนลาก Slider
function Config.CreateAutoSaver(gameId: string, getProfileName: () -> string, getData: () -> { [string]: any })
	local token = 0
	return function()
		token += 1
		local myToken = token
		task.delay(0.45, function()
			if myToken ~= token then
				return
			end
			Config.SaveProfile(gameId, getProfileName(), getData())
		end)
	end
end

-- บันทึก Bundle ไว้สำหรับ queue_on_teleport เวลาวาร์ปข้ามเซิร์ฟเวอร์ (เช่น HQ <-> Missions)
function Config.CacheBundleSource(sourceCode: string)
	if not hasFS or type(sourceCode) ~= "string" or #sourceCode < 100 then
		return
	end
	ensureDir(ROOT_DIR)
	pcall(writefile, AUTOLOAD_BUNDLE_FILE, sourceCode)
end

function Config.ClearTeleportQueue()
	sharedGenv.__NewsoyesTeleportQueued = false
	sharedGenv.__NewsoyesTeleportGameId = nil
	local clearFn = clear_teleport_queue or clearteleportqueue or clear_tp_queue
	if type(clearFn) == "function" then
		pcall(clearFn)
	end
end

function Config.ArmTeleportQueue(forceGameId: string?)
	local g = Config.LoadGlobal()
	if not g.autoTeleport then
		Config.ClearTeleportQueue()
		return
	end
	local queueFn = queue_on_teleport or queueonteleport
	if type(queueFn) ~= "function" then
		return
	end

	local targetTag = if type(forceGameId) == "string" and forceGameId ~= "" then forceGameId else "__LAUNCHER__"
	if sharedGenv.__NewsoyesTeleportQueued and sharedGenv.__NewsoyesTeleportGameId == targetTag then
		return
	end
	if sharedGenv.__NewsoyesTeleportQueued then
		Config.ClearTeleportQueue()
	end
	sharedGenv.__NewsoyesTeleportQueued = true
	sharedGenv.__NewsoyesTeleportGameId = targetTag

	local overrideLine = if type(forceGameId) == "string" and forceGameId ~= ""
		then string.format('getgenv().__NewsoyesForceGameId = %q\n', forceGameId)
		else ""

	local payload = overrideLine
		.. 'task.spawn(function()\n'
		.. '  pcall(function()\n'
		.. '    if not game:IsLoaded() then game.Loaded:Wait() end\n'
		.. '    local plrs = game:GetService("Players")\n'
		.. '    local t0 = os.clock()\n'
		.. '    while not plrs.LocalPlayer and (os.clock() - t0) < 10 do task.wait(0.1) end\n'
		.. '    task.wait(2.4)\n'
		.. string.format('    if type(isfile) == "function" and isfile(%q) then\n', AUTOLOAD_BUNDLE_FILE)
		.. '      local fn = nil\n'
		.. string.format('      if type(readfile) == "function" and type(loadstring) == "function" then\n        local src = readfile(%q)\n        if type(src) == "string" and #src > 100 then fn = loadstring(src, "@NewsoyesAutoload") end\n      elseif type(loadfile) == "function" then\n        fn = loadfile(%q)\n      end\n', AUTOLOAD_BUNDLE_FILE, AUTOLOAD_BUNDLE_FILE)
		.. '      if type(fn) == "function" then fn() end\n'
		.. '    end\n'
		.. '  end)\n'
		.. 'end)\n'

	pcall(queueFn, payload)
end

return Config

end

-- >>> MODULE: core/registry
__NEWSOYES_MODULES['core/registry'] = function()
-- Newsoyes Hub | Scalable Multi-Game Registry (รองรับ 100+ เกม)
-- วิธีเพิ่มเกมใหม่ในอนาคต:
--   1. สร้างไฟล์ games/<game_id>.luau ที่ return { Init = function(ctx) ... end }
--   2. เพิ่ม 1 รายการในตาราง GAMES ด้านล่างนี้
--   3. รัน python build.py เพื่อรวมไฟล์ dist/NewsoyesHub.luau

type GameEntry = {
	id: string,
	name: string,
	subtitle: string,
	category: string,
	universeId: number?,
	placeIds: { number },
	module: string,
	version: string,
	status: string,
	icon: string,
	tags: { string },
	featuresCount: number,
}

local Registry = {}

local GAMES: { GameEntry } = {
	{
		id = "operation_zday",
		name = "Operation Z-Day",
		subtitle = "HQ Gym + Free Rush + Implants Reforge Suite + Xmas Tree Daily + Meta Loadout + Auto-Daily + 360° Kiting & Combat",
		category = "Shooter / Simulator",
		universeId = 10774046818,
		placeIds = {
			137591092988284, -- HQ / Lobby / Gym
			83114359505103,  -- Missions / Raids / Gauntlet / Conquest
		},
		module = "games/operation_zday",
		version = "3.11.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "zday", "zombie", "shooter", "gym", "rebirth", "aimbot", "esp", "operation", "dodge", "reload", "autofarm", "autoquest", "nospread", "melee", "conquest", "trials", "autoclear", "blink", "xmas", "rapidfire", "fullauto", "overdrive", "daily", "routine", "loadout", "raid", "kiting", "gauntlet", "implants", "reforge", "guild", "rush", "revive", "crates", "slaybells", "weekend", "diagnostics" },
		featuresCount = 102,
	},
	{
		id = "voxel_wars",
		name = "Voxel Wars",
		subtitle = "Aim Lock + Bullet Drop + No-Recoil + Auto-Fire/ADS/Reload + Auto-Walk Bot + Auto Lobby Team + Players/Bots ESP + Radar",
		category = "Shooter / PvP",
		universeId = 10773416193,
		placeIds = { 78884249003161 },
		module = "games/voxel_wars",
		version = "3.11.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "voxel", "wars", "shooter", "pvp", "esp", "players", "bots", "visuals", "aimbot", "aimlock", "triggerbot", "autofire", "autoreload", "autoads", "norecoil", "hitbox", "chams", "skeleton", "radar", "autowalk", "autobot", "autoteam", "lobby", "autofarm" },
		featuresCount = 66,
	},
	{
		id = "fbi_raid_defense",
		name = "FBI Raid Defense",
		subtitle = "Priority Player Lock + Aim Lock (NPC/Zombie/Juggernaut/Krampus/Drone) + Gun Overdrive + Auto-Heal/Claim/Bot + ESP/Radar",
		category = "Shooter / Defense",
		universeId = 10777898685,
		placeIds = { 99574895096922 },
		module = "games/fbi_raid_defense",
		version = "3.11.0",
		status = "Supported",
		icon = "shield",
		tags = { "fbi", "raid", "defense", "shooter", "npc", "zombie", "juggernaut", "krampus", "boss", "priority", "target", "aimbot", "esp", "norecoil", "nospread", "autofire", "autobot", "autoheal", "autoclaim", "hitbox", "pickup", "plates", "radar" },
		featuresCount = 72,
	},
	{
		id = "survival_games",
		name = "Survival Games",
		subtitle = "Aim Lock + Kill Aura + Auto-Eat + Auto-Loot Chests/Pickups + Auto-Forage + Loot/Hunt Bot + Enemy/Chest/Trap ESP + 2D Radar",
		category = "Battle Royale / Survival",
		universeId = 10777148863,
		placeIds = {
			113891000465384, -- Arena
			124321724131587, -- Lobby
		},
		module = "games/survival_games",
		version = "3.11.0",
		status = "Supported",
		icon = "swords",
		tags = { "survival", "games", "sg", "br", "battle", "royale", "hollowmere", "dustwater", "rootfall", "aimbot", "killaura", "autoloot", "chest", "esp", "radar", "autoeat", "bot", "trap" },
		featuresCount = 42,
	},
	{
		id = "spin_and_hide",
		name = "Spin and Hide",
		subtitle = "Role-Aware Hard Sticky Aim Lock + Auto-Assassinate/Melee + Auto-Dodge Shooter + Floor Gun ESP + 8-Corner Role ESP/Radar + Auto Rewards",
		category = "Hide & Seek / Shooter",
		universeId = 10775439496,
		placeIds = { 122378709558996 },
		module = "games/spin_and_hide",
		version = "3.11.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "spin", "hide", "shooter", "survivor", "seeker", "hider", "aimbot", "esp", "chams", "radar", "assassinate", "dodge", "floorguns", "obby", "rewards" },
		featuresCount = 38,
	},
	{
		id = "dropzone_br",
		name = "Dropzone Battle Royale",
		subtitle = "AC-Safe Vehicle Driver Lock + Ballistics Lead + Smart Weapon/Attach/Crate Auto-Loot + No-Sway/Full-Auto + 360° Threat/Hit HUD + Zone Radar + Presets/Palettes",
		category = "Battle Royale / Shooter",
		universeId = 10769850944,
		placeIds = {
			97410220632721,  -- Lobby
			116409709288055, -- KOBALT (Match)
			120106997279538, -- Deathmatch (WAREHOUSE)
		},
		module = "games/dropzone_br",
		version = "3.11.0",
		status = "Supported",
		icon = "crosshair",
		tags = { "dropzone", "kobalt", "battle", "royale", "br", "pubg", "deathmatch", "warehouse", "shooter", "ballistics", "aimbot", "aimlock", "vehicle", "driver", "recoil", "spread", "nosway", "triggerbot", "esp", "radar", "loot", "autoweapon", "attach", "airdrop", "crates", "vehicles", "socks", "christmas", "zone", "autoheal", "autoloot", "autorevive", "autorefuel", "doors", "presets" },
		featuresCount = 78,
	},
	{
		id = "island_arena",
		name = "Island Arena",
		subtitle = "Island Arena Pro Script by Team Newsoyes",
		category = "Survival / PvP Arena",
		universeId = 7209131331,
		placeIds = { 72238253016204 },
		module = "games/island_arena",
		version = "1.0.0",
		status = "Supported",
		icon = "gamepad-2",
		tags = { "island_arena", "island", "arena" },
		featuresCount = 20,
	},
	{
		id = "hood_rivals",
		name = "Hood Rivals",
		subtitle = "Hood Rivals Pro Script by Team Newsoyes",
		category = "Shooter / PvP",
		universeId = 10648640958,
		placeIds = { 77463332823746 },
		module = "games/hood_rivals",
		version = "1.0.0",
		status = "Supported",
		icon = "gamepad-2",
		tags = { "hood_rivals", "hood", "rivals" },
		featuresCount = 20,
	},
	{
		id = "anime_pixel_legends",
		name = "Anime Pixel Legends",
		subtitle = "Anime Pixel Legends Pro Script by Team Newsoyes",
		category = "Anime / RPG",
		universeId = 10774764208,
		placeIds = { 127888232241302 },
		module = "games/anime_pixel_legends",
		version = "1.0.0",
		status = "Supported",
		icon = "gamepad-2",
		tags = { "anime_pixel_legends", "anime", "pixel", "legends" },
		featuresCount = 20,
	},
	{
		id = "universal",
		name = "Universal Hub",
		subtitle = "Movement, ESP, Visuals, Anti-AFK & Server Tools (Any Game)",
		category = "Universal",
		universeId = nil,
		placeIds = {},
		module = "games/universal",
		version = "3.11.0",
		status = "Universal",
		icon = "globe",
		tags = { "universal", "all", "any", "fly", "speed", "esp", "afk", "fps" },
		featuresCount = 20,
	},
}

function Registry.GetAll(): { GameEntry }
	return GAMES
end

function Registry.GetById(id: string): GameEntry?
	for _, entry in ipairs(GAMES) do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

function Registry.DetectCurrentGame(): GameEntry?
	local currentUniverse = game.GameId
	local currentPlace = game.PlaceId

	for _, entry in ipairs(GAMES) do
		if entry.id ~= "universal" then
			if entry.universeId and entry.universeId == currentUniverse then
				return entry
			end
			for _, pid in ipairs(entry.placeIds) do
				if pid == currentPlace then
					return entry
				end
			end
		end
	end
	return nil
end

function Registry.Search(query: string?): { GameEntry }
	local trimmed = (string.gsub(query or "", "^%s*(.-)%s*$", "%1"))
	local q = string.lower(trimmed)
	if q == "" then
		return GAMES
	end

	local results: { GameEntry } = {}
	for _, entry in ipairs(GAMES) do
		local haystack = string.lower(entry.name .. " " .. entry.id .. " " .. entry.category .. " " .. entry.subtitle)
		local matched = string.find(haystack, q, 1, true) ~= nil
		if not matched then
			for _, tag in ipairs(entry.tags) do
				if string.find(string.lower(tag), q, 1, true) ~= nil then
					matched = true
					break
				end
			end
		end
		if matched then
			table.insert(results, entry)
		end
	end
	return results
end

return Registry

end

-- >>> MODULE: core/themes
__NEWSOYES_MODULES['core/themes'] = function()
-- Newsoyes Hub v3.0 | Team Newsoyes Signature Themes & Changelog

local Themes = {}

Themes.VERSION = "3.11.0"

Themes.CUSTOM_THEMES = {
	{
		Name = "Newsoyes Cyber",
		Accent = Color3.fromHex("#00E5FF"),
		Background = Color3.fromHex("#070B14"),
		Dialog = Color3.fromHex("#0C1326"),
		ElementBackground = Color3.fromHex("#121C33"),
		ElementBackgroundTransparency = 0,
		Primary = Color3.fromHex("#7C4DFF"),
		Button = Color3.fromHex("#00C4E0"),
		Icon = Color3.fromHex("#00E5FF"),
		Placeholder = Color3.fromHex("#64748B"),
		Text = Color3.fromHex("#E8F4FF"),
	},
	{
		Name = "Newsoyes Gold",
		Accent = Color3.fromHex("#F5C542"),
		Background = Color3.fromHex("#0C0B08"),
		Dialog = Color3.fromHex("#17140D"),
		ElementBackground = Color3.fromHex("#211D14"),
		ElementBackgroundTransparency = 0,
		Primary = Color3.fromHex("#D99B26"),
		Button = Color3.fromHex("#E6B333"),
		Icon = Color3.fromHex("#F5C542"),
		Placeholder = Color3.fromHex("#8A7E66"),
		Text = Color3.fromHex("#FFF8E8"),
	},
	{
		Name = "Newsoyes Crimson",
		Accent = Color3.fromHex("#FF3B5C"),
		Background = Color3.fromHex("#0C070A"),
		Dialog = Color3.fromHex("#180C12"),
		ElementBackground = Color3.fromHex("#24111B"),
		ElementBackgroundTransparency = 0,
		Primary = Color3.fromHex("#FF7A30"),
		Button = Color3.fromHex("#E62E4D"),
		Icon = Color3.fromHex("#FF3B5C"),
		Placeholder = Color3.fromHex("#8C6270"),
		Text = Color3.fromHex("#FFF0F3"),
	},
}

Themes.ACCENT_BY_THEME = {
	["Newsoyes Cyber"] = Color3.fromHex("#00E5FF"),
	["Newsoyes Gold"] = Color3.fromHex("#F5C542"),
	["Newsoyes Crimson"] = Color3.fromHex("#FF3B5C"),
	["Midnight"] = Color3.fromHex("#3B82F6"),
	["Dark"] = Color3.fromHex("#00E5FF"),
	["Violet"] = Color3.fromHex("#A855F7"),
	["Indigo"] = Color3.fromHex("#6366F1"),
	["Sky"] = Color3.fromHex("#38BDF8"),
	["Emerald"] = Color3.fromHex("#10B981"),
	["Amber"] = Color3.fromHex("#F59E0B"),
	["Crimson"] = Color3.fromHex("#F43F5E"),
	["Rose"] = Color3.fromHex("#FB7185"),
	["MonokaiPro"] = Color3.fromHex("#FFD866"),
	["Light"] = Color3.fromHex("#0284C7"),
}

Themes.LIST = {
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

Themes.CHANGELOG = [[v3.11.0 — Full-System Performance Engine & Anti-Crash Teleport Shield (Team Newsoyes)
• ระบบกันเกมเด้ง/Crash แบบเต็มระบบ (Anti-Crash Shield ครอบคลุมทั้ง 7 เกม):
  - Teleport Shield (loader.luau): ผูก LocalPlayer.OnTeleport ล้าง RenderStep, Drawing C++ handles, Highlights และ Hooks ทั้งหมดทันทีก่อน Roblox ทำลาย DataModel ตอนเปลี่ยนแมพ (แก้ต้นเหตุเด้งหลุด Lobby <-> KOBALT <-> Deathmatch) พร้อมปรับ ArmTeleportQueue ให้รอโหลดโมดูลเกม 2.4 วิ + ห่อ pcall + fallback loadstring
  - Error Circuit Breaker (core/maid.luau): ห่อ pcall ครอบทุก BindRenderStep และ Signal พร้อมตัดวงจรพัก 0.5 วิอัตโนมัติหากเกิด Error ซ้ำต่อเนื่อง + จำกัดเพดาน Drawing Handles (MAX 360) กันหน่วยความจำรั่ว/Renderer Crash
  - แก้ Freeze Spike ใน core/universal_features.luau: ยกเลิกการสแกน workspace:GetDescendants() ทั้งแมพ 2.6 km ทุก 2.5 วินาที เปลี่ยนเป็นสแกนเจาะจงเฉพาะ Camera/Lighting/FX เท่านั้น
  - Dirty-Check Mini-HUD (core/hud_overlay.luau): เขียน Drawing Text/Position เฉพาะตอนค่า FPS/Ping/Subtitle เปลี่ยนจริง (ลดการเขียนจาก 200 ครั้ง/วิ เหลือ ~2 ครั้ง/วิ)
• ยกเครื่องประสิทธิภาพ Dropzone Battle Royale (ลดภาระ CPU/Drawing กว่า 60%):
  - ตัด setthreadidentity(8) และ pcall เรียกโมดูลเกมออกจากลูปรายเฟรม 96 ตัวทั้งหมด เปลี่ยนเป็น Snapshot Cache 15 Hz + Pure-Luau Vehicle Velocity Resolver
  - แยกจังหวะเรนเดอร์: Aim Lock ทำงานทุกเฟรม (0ms Latency) ส่วน ESP/Radar/HUD ปรับได้ 3 โหมด (Balanced 60 Hz / Ultra / Eco 30 Hz) + แคชผล Raycast Wall Check 60ms ลดจำนวน Raycast กว่า 80% + Lazy Pool จองเส้น Skeleton/Tracer เฉพาะตอนเปิดใช้จริง
  - เพิ่มตัวปิดหิมะตก KOBALT Snowfall FX (+15–30 FPS), สไลเดอร์จำกัดจำนวน ESP, ตัวตัดแคชอัตโนมัติ (Weak Tables + Pickup Prune), ปุ่ม Clear Cache & Free Memory (GC) และแถบแสดง FPS / Lua Mem MB / Drawings / Shield Isolated สด

v3.10.0 — Dropzone BR Pro Update: Vehicle Driver Lock, Smart Weapon/Crate Auto-Loot, Tactical Alerts & 1-Click Presets (Team Newsoyes)
• อัปเกรดระบบล็อคเป้าหมายในรถ (Vehicle Driver & Passenger Lock):
  - แยก Raycast Wall Check สำหรับคนในรถให้ทะลุตัวรถ/กระจก (สอดคล้องกับ VehicleFire.throughHit ของเกม) พร้อมดึงความเร็ว 3 มิติของรถจริงเข้าสูตร Ballistics Lead ยิงคนขับที่กำลังซิ่งโดนแม่นยำ
  - เพิ่มสวิตช์เลือกเน้นล็อคคนขับก่อน (Prioritize Vehicle Drivers) / ล็อคเฉพาะคนขับ + ป้าย ESP [DRV km/h] และสีเฉพาะรถที่มีคนขับบน ESP และ 2D Radar
• เพิ่มระบบ Smart Auto-Loot Weapons, Attachments & Open Crates:
  - เก็บปืนเข้าช่องว่าง (Primary1 / Primary2 / Pistol) และอัปเกรดปืนอัตโนมัติตามชุด Loadout Combo ที่เลือกได้ 5 แบบ (AR + Sniper/DMR, Double AR, AR + SMG, Meta Tier, Empty Slots Only) ครอบคลุมปืนทั้ง 29 กระบอก
  - ออโต้ใส่ของแต่งปืนจากพื้นเข้าช่องว่าง (Auto-Attach) และออโต้ดึงของอัปเกรด/ปืน/กระสุน/ยาจากกล่องศพและ Airdrop ทันทีที่เปิดกล่อง
• เพิ่มฟีเจอร์เสริม Tactical & Team QoL:
  - No Scope Sway (สโคปนิ่งสนิท), Auto Full-Auto (สลับ AR/SMG เป็นโหมดรัวอัตโนมัติ), Auto-Swap ปืนสำรองเมื่อกระสุนหมดเกลี้ยง
  - 360° Threat & Enemy Aiming Warning (เตือนศัตรูเข้าใกล้/กำลังเล็งมาหาเรา), Live Hit/Headshot/Damage Counter HUD, วาดวง Safe Zone + จุดรถบน 2D Radar
  - Auto-Revive เพื่อนร่วมทีมที่ล้มเมื่อเดินเข้าใกล้ และ Auto-Refuel เติมน้ำมันรถอัตโนมัติเมื่อถือถังน้ำมัน
• เพิ่มการปรับแต่ง UI & HUD ครบชุด: ปุ่ม Preset 1 คลิก 4 สาย (Legit Ranked / Balanced PvP / Aggressive Lock / Long-Range Sniper), เลือกปุ่มลัด Aim Keybind เอง, ชุดสี ESP 4 ธีม (ค่าเริ่มต้น Snow Contrast ตัดกับหิมะแมพ KOBALT ชัดเจน) และ Target Lock HUD Card + Snap Line

v3.9.0 — Dropzone Battle Royale (KOBALT/Deathmatch/Lobby), 7-Game Hub & Instant Smart-SHA Short Loader (Team Newsoyes)
• เพิ่มเกมใหม่ Dropzone Battle Royale (Universe 10769850944 — รองรับครบทั้ง Lobby, KOBALT และ Deathmatch WAREHOUSE) แบบ AC-Safe Full Suite:
  - Camera Aim Lock ผ่าน CameraClientService จริง + คำนวณ Ballistics (แรงโน้มถ่วง, แรงต้านอากาศ, หักล้างระยะ Zeroing อัตโนมัติ, ดักหน้าความเร็วเป้าหมาย) พร้อม Wall Check, Sticky Lock, FOV Circle และตัวกรองคน/บอท/คนล้ม/ร่มชูชีพ
  - Recoil & Camera Kick/Shake Control (0-100%) + Bullet Spread Control (0-100%) + Auto Hold Breath + Auto Reload + Triggerbot / Auto-Fire ผ่าน InputClientService จริง
  - Player & Bot ESP (กรอบ 8 มุม, HP Bar, ปืนที่ถือ, ระดับหมวก/เกราะ H/V, Skeleton, Tracers, Highlight Chams จำกัด 18 ตัวกันเกินลิมิต) + 2D Tactical Radar
  - World & Event ESP: Supply Airdrops / Death Crates, Vehicles (HP/น้ำมัน), High-Tier Loot Filter, Christmas Socks, Recall Uplink Towers, Grenade Danger และ Safe Zone / Red Barrage Alert
  - Anti-Cheat Safe Automation: Smart Auto-Loot (เฉพาะระยะเอื้อมจริงผ่าน LootClientService), Auto-Heal / Auto-Boost, Auto-Open Doors, Clear Scope Vignette, No-Fog, No Zone Blur และ Lobby Auto-Queue (หลีกเลี่ยง Honeypot Remotes ทั้งหมด)
• เพิ่มไฟล์รันสั้น 1 บรรทัด l.lua (และอัปเกรด cloud_loader.luau) ด้วยระบบ Smart SHA Cache-Buster: เช็ก commit SHA ล่าสุดผ่าน GitHub Git Ref API (354 bytes) แล้วดึง dist/NewsoyesHub.luau ตาม SHA นั้นทันทีแบบไม่ติดแคช 5 นาทีของ GitHub Raw CDN พร้อมแคชลงเครื่อง (เปิดทันทีหาก SHA ไม่เปลี่ยน + Fallback ออฟไลน์)
• รวมครบทั้งหมด 7 โมดูลบน GitHub: Operation Z-Day, Voxel Wars, FBI Raid Defense, Survival Games, Spin and Hide, Dropzone Battle Royale และ Universal Hub

v3.8.0 — Implant Reforge AI, Xmas Tree Daily Gift, Live Mythic Crate Decoder, Meta Loadout & 100% Error-Check (Team Newsoyes)
• เพิ่มระบบ Smart Implant Reforge Engine: จัดการข้อเสนอ Reforge ที่ค้างอยู่ (Auto-Resolve Offer) เลือกผลลัพธ์ที่ได้คะแนนสูงสุดระหว่างค่าเดิม/Roll 1/Roll 2 อัตโนมัติ พร้อมปุ่ม Reforge แถวที่อ่อนที่สุดของ Slot 1 / Slot 2 ในคลิกเดียว (เช็กกฎ canForge และราคา Credits จริง) และแสดง Top-5 อันดับ Implant ในกระเป๋าบนแดชบอร์ดสด
• เพิ่มระบบ Auto-Claim ของขวัญต้นคริสต์มาสประจำวัน (Christmas Tree Daily Gift: +50 Slay Bells & +5,000 Credits ฟรีทุกวันใน HQ) + ปุ่มวาร์ปไปต้นคริสต์มาส + Auto-Claim รางวัล Favorite (+1 Mutagen Vault & +2,500 Credits) + ตารางติดตาม Event Quests รายข้อแบบสด (รวมตรวจจับเควสยิม Curls ของอีเวนต์ในโหมด Auto-Quest)
• เพิ่มตัวติดตาม Double Weekend (2x Strength / 2x XP) บนแดชบอร์ด Gym + ปุ่ม "จัดชุดปืนแรงสุดอัตโนมัติ (Equip Best Primary & Pistol)" จากคลัง Arsenal จริง + ปุ่ม System Self-Diagnostics ตรวจสอบ Remote/Module/Bridge/Executor แบบละเอียดในคลิกเดียว
• แก้บั๊กสำคัญที่ตรวจพบจากการตรวจสอบสคริปต์เกมจริงผ่าน REAL MCP:
  - แก้บั๊กสกิลเล็งพื้น (Aimed Abilities เช่น Dominate / DropZone) ที่เดิมเช็กฟิลด์ .Aim ผิดเป็น .Aimed ทำให้ไม่ส่งพิกัดพื้น + เพิ่มการรองรับ MuleKick และกันไม่ให้เปลือง Gadget สายซัพพอร์ต (Lifeline / Floodlight / Smoke / Grapnel)
  - แก้บั๊ก LootRemote.OnClientEvent ที่เดิมแปลงตารางผลเปิดกล่องเป็น "table: 0x..." ทำให้แจ้งเตือน Mythic/Legendary (ทั้งในเกม, Discord Webhook และ Companion Dashboard) ไม่ทำงาน — ตอนนี้ถอดรหัสชื่อปืน/ตัวละคร, NEW/DUPLICATE และ Refund Credits ครบถ้วน
  - แก้ Luau TypeError จุดสุดท้าย (workspace.ZY_Presents), เสริมเกราะ setthreadidentity(8) ครอบทุกการแจ้งเตือน WindUI:Notify, แก้ความกว้างแถบ Mini-HUD กับภาษาไทย/อีโมจิด้วย utf8.len, แก้ Disable Weather ให้คืนค่าเดิมสะอาดตอนปิด และอัปเกรด Web Companion Dashboard v3.8.0

v3.7.0 — Implants Suite, Free +10x Rush, Self-Revive, Guild/Event Auto & Error-Free Core (Team Newsoyes)
• เพิ่มแท็บ Implants Manager ครบวงจร: การ์ดสถานะสด (Slot 1/2, กระเป๋า X/60, กล่อง Implant Case, Pity กล่อง Elite 50/50 ลุ้น Mythic), Auto-Open Implant Cases แยกเกรด, Auto-Lock Mythic/Legendary กันเผลอขาย, Smart Auto-Equip 2 ชิ้นที่ดีที่สุดตามสาย (DPS/Boss, AoE, Tank) ทั้งตัวเดียวหรือทุกตัวละครในคลิกเดียว, Safe Auto-Scrap ย่อยชิ้นกากเป็น Credits และปุ่มซื้อ Standard/Elite Implant Case ด้วย Credits
• เพิ่มระบบ Auto-Claim Free +10x Strength Rush ใน Gym อัตโนมัติทุกชั่วโมง + แสดงเวลานับถอยหลัง Rush บนแดชบอร์ด + รองรับเสื่อ Heavy Weights (+1.5x) อัตโนมัติสำหรับผู้มี Gamepass Heavy
• เพิ่มระบบ Auto Self-Revive (เฉพาะสิทธิ์ฟรี FreeRevive หรือโทเค็น Revives ที่มีในตัว — รับประกันไม่เด้งหน้าต่าง Robux 100%) ช่วยชีวิตใน Extinction / THE GAUNTLET Wave 40+
• อัปเกรดระบบ Rewards & Events: เพิ่ม Auto-Claim Guild Quests, การ์ดติดตาม Slay Bells Event Track (BellsEarned/4000) & Event Quests, ปุ่มซื้อกล่อง Crate ด้วย Credits + ตัวนับ Mutagen Pity สด และแก้บั๊ก Event Quests ยิงซ้ำก่อนเควสเสร็จ
• อัปเกรด Auto-Ability (Q/E) & Auto-Gadget ใหม่หมด: เล็งทิศทางและพิกัดพื้น (TargetPos) ไปหากลุ่มซอมบี้/บอสอัตโนมัติ, ใช้รหัสโยน Gadget ถูกต้องตามเกม, Auto-Detonate C4 เมื่อซอมบี้เข้าใกล้ และไม่เปลือง MedStation/AmmoCrate ตอนเลือด/กระสุนเต็ม
• ยกเครื่อง Error Check & Stability 100%: แก้บั๊ก Maid:Override ไม่คืนค่าตอนสลับเกม, แก้ WebSocket Reconnect Leak, แก้ Noclip Restore Collision, แก้ TeleportQueue Reset, แก้ prepareLoadoutBeforeDeploy เช็ก pcall ผิดตัวแปร, ป้องกัน Double-Boot และผ่านการตรวจ Luau Type-Check 0 Errors / 0 Warnings

v3.6.1 — Anti-Corner & Hidden-Bounds Smart Kiting v2 Fix (Team Newsoyes)
• แก้ปัญหาหลักที่ตัวละครวิ่งติดมุมกำแพง/ขอบแมพแล้วโดนซอมบี้รุมตาย: เพิ่ม Hidden Bounds OBB Raycaster ตรวจจับกำแพงล่องหนขอบแมพ (map.Bounds ที่เกมตั้ง CanQuery=false) + ตั้ง CollisionGroup="Players" + ขยายระยะสแกนรอบตัว 360° จาก 14 เป็น 30 studs
• เพิ่มระบบ Arena-Center Gravity & Wide ±45° Openness Ring: ดึงวงวนหลบกลับเข้ากลางลานและพลิกทิศโค้งเข้ากลางแมพก่อนถึงมุมกำแพงเสมอ ไม่ไหลออกขอบแมพ
• เพิ่มระบบ Corner Breakout & Anti-Stuck Escape: เมื่อเจอมุมอับจะลดแรงผลักฝูงฝั่งทางเปิดโล่งเพื่อให้ตัดฝ่าช่องบางที่สุดออกมาได้ พร้อมระบบตรวจจับติดแง็กใน 0.45 วิ (กระโดดข้ามสิ่งกีดขวาง + ฟันมีดผลักซอมบี้ + ดีดตัวออกมาจุดโล่งฉุกเฉินเมื่อติดมุมเกิน 1.35 วิ)

v3.6.0 — Auto-Daily Routine, Smart Quest Loadout, Conquest/Raid & 360° Smart Kiting (Team Newsoyes)
• เพิ่มระบบ Auto-Daily Routine (ทำกิจกรรมรายวันอัตโนมัติครบชุด): เช็กโควตาประจำวันและรันตามลำดับ รับรางวัลประจำวัน/เควส/อีเวนต์ → ลงด่าน CRADLE → ลงด่าน Extinction → ลงโหมด THE GAUNTLET จนถึง Wave 30 (ออกกลับ HQ อัตโนมัติเมื่อครบโควตา Vault/Mythic) → (ตัวเลือกเสริม Daily Raid / Conquest) → ต่อด้วย Auto-Clear All หรือ Gym AFK อัตโนมัติ
• เพิ่มระบบ Smart Quest Loadout (สลับอาวุธและตัวละครตามเควสอัตโนมัติ): ตรวจสอบคลังอาวุธ (Arsenal) และตัวละคร (Owned) เพื่อสลับปืน (Rifle/SMG/Shotgun/LMG/Sniper/Pistol/1–3★) และตัวละคร (1–3★) ที่แรงสุดในคลังให้ตรงเงื่อนไขเควสขณะอยู่ HQ (พร้อมสลับถือปืนพกอัตโนมัติในด่านสำหรับเควส Pistol) และสลับกลับชุดหลักอัตโนมัติเมื่อทำเควสสำเร็จ (จำชุดหลักข้ามเซิร์ฟเวอร์ HQ ↔ Missions)
• เพิ่มระบบเข้าร่วมโหมดพิเศษอัตโนมัติ (Conquest War & Daily Raid): สแกนพื้นที่ Conquest War ที่เปิดอยู่/ถูกบุก (Invaded → Open → Vault < 3) และ Daily Raid ประจำวัน (Nightmare / Extinction) พร้อมปุ่มเข้าร่วมทันทีและโหมด Auto-Farm วนอัตโนมัติ
• ยกระดับระบบเคลื่อนที่หลบหลีกอัตโนมัติ 360° (Smart Kiting 360° — 32 ทิศทาง): คำนวณทิศทางหลบและวนวงกลมรอบฝูงซอมบี้แบบเรียลไทม์ พร้อมคาดการณ์ความเร็วศัตรู (Predictive Lead), แยกน้ำหนัก Boss/Elite/Special, เช็กกำแพง/รั้วเตี้ย/ขอบเหว 3 ระยะ, ระบบหนีมุมอับอัตโนมัติ (Anti-Corner) และหลบวงสกิล/บ่อกรด เหมาะสุดสำหรับ Extinction และ THE GAUNTLET Wave 40+

v3.5.0 — Weapon Overdrive, Rapid Fire & Live DPS Telemetry (Team Newsoyes)
• เพิ่มระบบเร่งอัตราการยิง (Rapid Fire / Fire Rate Boost 1.1x–5.0x): เร่ง RPM ปืนทุกกระบอก, ตัดดีเลย์ Burst/Pump/Bolt, ปั่น Minigun ทันที (Instant Spin-Up) และลดเวลาชาร์จ Nova พร้อมคืนค่าเดิมสะอาดเมื่อปิด
• เพิ่ม Force Full-Auto: เปลี่ยนปืน Semi / Burst / Pump / Bolt ทุกกระบอกให้กดค้างยิงรัวต่อเนื่องได้ทันที (เช่น RedGiant, Deagle, Sunderlance, M16, FAMAS, KSG)
• เพิ่ม Instant Weapon Swap (ลด EquipTime เหลือ 0.04 วิ), No Weapon Slowdown (วิ่งเต็มสปีดขณะถือปืนหนัก/เล็ง ADS) และ Fast Melee (ฟันมีดและ Auto-Melee รัวขึ้นกว่าเดิม 2.4 เท่า)
• เพิ่มการ์ด Live Weapon & DPS Telemetry บนหน้า Combat (แสดงปืนปัจจุบัน, RPM จริง, Live DPS 3 วิ, Server Hits/วิ และคิล/เฮดช็อตสด) เพื่อปรับจุดสมดุล Rapid Fire ได้แม่นยำ
• แก้บั๊ก Fast Reload เดิมที่เผลอหดระยะบัฟ Overheat 2.5x ของปืน Overheart (คืนเวลาบัฟเต็ม 5 วิ) และเสริมเกราะ setthreadidentity(8) ก่อนอัปเดตการ์ด UI ทุกใบ

v3.4.0 — Auto-Clear All, Instant Blink-Collect & Smart Objective Nudge (Team Newsoyes)
• แก้ปัญหาวิ่งถึงจุดภารกิจแล้วเกมไม่ไปต่อ: ลดระยะเข้าศูนย์กลางเป็น 2.5 studs + เช็กความสูงหลายชั้น + เพิ่ม Smart Arrival Nudge ขยับกระตุ้นโซนอัตโนมัติ
• เพิ่มระบบ Instant Remote Blink-Collect: เก็บกล่องทองคำ Upgrade Cache (เด้งเปิดการ์ด 3 ใบทันที), กล่องกิจกรรมคริสต์มาส (ZY_Presents) และกล่อง Loot Crates (ZY_Loot) จากระยะไกลใน 0.1–0.3 วิแล้วดีดกลับจุดเดิมทันที
• เพิ่มระบบ Auto-Clear All: อ่านประวัติผ่านด่านจริง (Completed Bitmask) และไล่ลงเคลียร์ทุกด่านทุกระดับความยากที่ยังไม่ผ่านอัตโนมัติ (Normal → Hard → Nightmare → Extinction) พร้อมการ์ดเช็กลิสต์ความคืบหน้าสด
• จัดโครงสร้างหน้า Auto-Farm ใหม่ให้เข้าใจง่ายใน 2 ขั้นตอน (เลือกโหมด + เปิดสวิตช์เดียว + ปุ่มเริ่มลุย Auto-Clear All ทันที)

v3.3.0 — Precision Combat, Supply Nav & Trials/Conquest Pro Update (Team Newsoyes)
• แก้บั๊ก WindUI สร้าง ScreenGui ซ้อน 2 ชุด + ล้าง GUI ตกค้างอัตโนมัติ และเชื่อม live-reload STATE สมบูรณ์
• แก้บั๊ก Master Auto-Farm ไม่รีโหลด / ไม่คลิกยิม / ไม่ Rebirth อัตโนมัติ, เพิ่ม Auto-Replay Fallback ตอนหน้าจบด่าน, แคช Raycast Filter ลดแลคเวฟลึก และแก้แท็กเวอร์ชัน Launcher + ซ่อนวง FOV
• เพิ่ม No Spread (กระสุนไม่บาน เลเซอร์ 100% รองรับทุกปืนและลูกซอง คืนค่าเดิมสะอาด)
• เพิ่ม Auto-Switch Weapon (สลับปืนรองอัตโนมัติเมื่อกระสุนหมดเกลี้ยง) + Auto-Melee / Knife (ฟันมีดผลักซอมบี้เมื่อเข้าประชิดตัว)
• เพิ่ม Auto-Walk แวะเก็บ Supply Drop / Upgrade Cache อัตโนมัติ (ปลอดภัยไม่รบกวนช่วง Evac)
• เพิ่ม Daily Trials Mythic & Conquest War Live Tracker บนหน้า Missions และแถบ Mini-HUD Watermark

v3.2.0 — Auto-Mission, Auto-Quest & Auto-F Navigation (Team Newsoyes)
• โหมด Auto-Farm / Auto-Quest ครบวงจร (Master Mode): อ่านเควส Daily/Weekly/Vault + จุดหมายภารกิจจริง และทำจนจบด่านอัตโนมัติ (พร้อม Auto-Replay วนฟาร์ม)
• ระบบเดินไปจุดหมายภารกิจอัตโนมัติ (Hybrid Route + PathfindingService + หลบกำแพง/เหว/บ่อกรด 16 ทิศทาง + กระโดดข้ามสิ่งกีดขวางอัตโนมัติ)
• ระบบกด/ค้างปุ่ม F อัตโนมัติ (Auto-Interact F): วางระเบิด C4, แฮก/กดคอนโซล, เปิดเบรกเกอร์, เก็บ Supply/Upgrade Cache + Auto-Board ขึ้นเฮลิคอปเตอร์ Evac อัตโนมัติ
• รองรับ Auto-Deploy Solo จาก HQ (เลือกด่าน/ความยากได้ และสลับยิมอัตโนมัติเมื่อมีเควสยิมค้าง)

v3.1.0 — Combat & Survival Pro Update (Team Newsoyes)
• แก้ไข Luau Type Errors ทั้งหมด (0 Errors) + แก้บั๊ก Auto-Reload, Custom FOV และ Third-Person Aim Parallax
• Fast Reload (รีโหลดกระสุนไวขึ้น 1.5x–10x รองรับทุกปืน, ลูกซอง, ปืนชาร์จ และปืนความร้อน) + Auto-Reload ผ่าน WeaponController จริง
• ยิงซอมบี้ใกล้ตัวที่สุด (Closest 360° Mode) พร้อมยิงบนเฟรมเดียวกับเกม (Zero-Lag BindRenderStep)
• Auto-Dodge เดินหลบสกิลซอมบี้อัตโนมัติ (พิษ Acid/Sludge, บ่อกรด, ระเบิด Shell/Blast, หิน, บอส และวิ่งเข้าโซน SAFE) พร้อมเช็กกำแพงและเหว 16 ทิศทาง

v3.0.0 — Flagship Edition (Team Newsoyes)
• 3 ธีมเฉพาะทีม: Newsoyes Cyber, Newsoyes Gold, Newsoyes Crimson
• แถบ Mini-HUD Watermark ลอยบนจอ (FPS / Ping / Rebirth / ETA) + เป้า Crosshair ไดนามิก
• ระบบ Discord Webhook Embed (แจ้งเตือน Rebirth, รายงานรายชั่วโมง, Mythic Loot, จบด่าน)
• ระบบ Local WebSocket Companion Dashboard คุมเกมและดูกราฟสดจากเบราว์เซอร์/มือถือ
• Export / Import Config เป็นโค้ด NEWSOYES:... สำหรับแชร์ในทีม
• Operation Z-Day Deep Pro: Smart Auto-Upgrade (อ่านระดับ + Auto Reroll), Danger/Acid ESP, Auto-Replay/Continue, Auto-Open Crates แยกเกรด
• Cloud Manifest (manifest.json + cloud_loader.luau) + new_game.py สร้างเกมใหม่ใน 1 คำสั่ง

v2.0.0 — Multi-Game Architecture
• แยกโครงสร้าง Modular (core/ + games/ + build.py) รองรับ 100+ เกม
• หน้า Game Launcher ค้นหาเกมได้ + Auto-Load + Universal Hub + Multi-Profile Config + TH/EN]]

function Themes.RegisterAll(WindUI: any)
	if type(WindUI) ~= "table" or type(WindUI.AddTheme) ~= "function" then
		return
	end
	for _, theme in ipairs(Themes.CUSTOM_THEMES) do
		pcall(function()
			WindUI:AddTheme(theme)
		end)
	end
end

function Themes.GetAccent(themeName: string?): Color3
	return Themes.ACCENT_BY_THEME[themeName or "Newsoyes Cyber"] or Color3.fromHex("#00E5FF")
end

return Themes

end

-- >>> MODULE: core/hud_overlay
__NEWSOYES_MODULES['core/hud_overlay'] = function()
-- Newsoyes Hub v3.0 | Floating Mini-HUD Watermark & Dynamic Crosshair Overlay
-- ใช้ Drawing API + Maid (ล้าง 100% ทุกครั้งที่รีโหลดหรือปิดเมนู ไม่มีกล่องค้างบนจอ)

local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")

local HudOverlay = {}

type OverlayController = {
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

end

-- >>> MODULE: core/webhook
__NEWSOYES_MODULES['core/webhook'] = function()
-- Newsoyes Hub v3.0 | Discord Webhook Embed Reporter
-- ส่งรายงาน Rebirth, รายงานฟาร์มรายชั่วโมง, Mythic/Crate Loot, และสรุปจบด่านเข้า Discord

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Webhook = {}
Webhook.Version = "3.11.0"

local lastSentAt = 0
local MIN_INTERVAL = 1.2

local function getRequestFn(): ((any) -> any)?
	if type(request) == "function" then
		return request
	end
	if type(http_request) == "function" then
		return http_request
	end
	if type(http) == "table" and type(http.request) == "function" then
		return http.request
	end
	return nil
end

function Webhook.IsValidUrl(url: string?): boolean
	if type(url) ~= "string" then
		return false
	end
	local trimmed = string.gsub(url, "^%s*(.-)%s*$", "%1")
	return string.match(trimmed, "^https://discord%.com/api/webhooks/") ~= nil
		or string.match(trimmed, "^https://discordapp%.com/api/webhooks/") ~= nil
		or string.match(trimmed, "^https://ptb%.discord%.com/api/webhooks/") ~= nil
		or string.match(trimmed, "^https://canary%.discord%.com/api/webhooks/") ~= nil
end

function Webhook.SendEmbed(url: string, embed: {
	title: string,
	description: string?,
	color: number?,
	fields: { { name: string, value: string, inline: boolean? } }?,
}): (boolean, string)
	if not Webhook.IsValidUrl(url) then
		return false, "Invalid Discord Webhook URL"
	end
	local reqFn = getRequestFn()
	if not reqFn then
		return false, "Executor does not provide request()"
	end

	local now = os.clock()
	if now - lastSentAt < MIN_INTERVAL then
		task.wait(MIN_INTERVAL - (now - lastSentAt))
	end
	lastSentAt = os.clock()

	local lp = Players.LocalPlayer
	local payload = {
		username = "Newsoyes Hub",
		embeds = {
			{
				title = embed.title,
				description = embed.description or "",
				color = embed.color or 0x00E5FF,
				fields = embed.fields or {},
				footer = {
					text = string.format(
						"Team Newsoyes  •  Newsoyes Hub v%s  •  %s",
						tostring(Webhook.Version or "3.11.0"),
						if lp then lp.DisplayName else "Player"
					),
				},
				timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
			},
		},
	}

	local ok, resp = pcall(function()
		return reqFn({
			Url = string.gsub(url, "^%s*(.-)%s*$", "%1"),
			Method = "POST",
			Headers = {
				["Content-Type"] = "application/json",
			},
			Body = HttpService:JSONEncode(payload),
		})
	end)

	if not ok then
		return false, tostring(resp)
	end
	if type(resp) == "table" then
		local code = resp.StatusCode or resp.status_code or 0
		if code >= 200 and code < 300 then
			return true, "HTTP " .. tostring(code)
		end
		return false, "HTTP " .. tostring(code)
	end
	return true, "Sent"
end

function Webhook.SendAsync(url: string, embed: any)
	if not Webhook.IsValidUrl(url) then
		return
	end
	task.spawn(function()
		Webhook.SendEmbed(url, embed)
	end)
end

function Webhook.SendTest(url: string): (boolean, string)
	local lp = Players.LocalPlayer
	return Webhook.SendEmbed(url, {
		title = "👑 Newsoyes Hub v" .. tostring(Webhook.Version or "3.11.0") .. " — Webhook Connected!",
		description = "เชื่อมต่อ Discord Webhook สำเร็จแล้ว ระบบพร้อมส่งรายงานการฟาร์มและแจ้งเตือนแบบเรียลไทม์ครับ",
		color = 0x00E5FF,
		fields = {
			{ name = "Player", value = if lp then (lp.DisplayName .. " (@" .. lp.Name .. ")") else "-", inline = true },
			{ name = "PlaceId", value = tostring(game.PlaceId), inline = true },
			{ name = "Team", value = "Team Newsoyes", inline = true },
		},
	})
end

function Webhook.SendRebirth(url: string, info: {
	rebirths: number,
	maxRebirths: number,
	skillPoints: number,
	nextTarget: number,
	sessionGained: number,
})
	Webhook.SendAsync(url, {
		title = string.format("⚡ Rebirth #%d สำเร็จ!", info.rebirths),
		description = "Operation Z-Day — Gym Auto-Rebirth โดย Team Newsoyes",
		color = 0x7C4DFF,
		fields = {
			{ name = "Rebirths", value = string.format("%d / %d (+%d รอบ)", info.rebirths, info.maxRebirths, info.sessionGained), inline = true },
			{ name = "Skill Points", value = tostring(info.skillPoints), inline = true },
			{ name = "เป้าถัดไป", value = "Lv. " .. tostring(info.nextTarget), inline = true },
		},
	})
end

function Webhook.SendHourlySummary(url: string, info: {
	gameName: string,
	rebirths: number,
	sessionRebirths: number,
	strengthLevel: number,
	rebirthAt: number,
	credits: string,
	bells: string,
	uptimeStr: string,
})
	Webhook.SendAsync(url, {
		title = "📊 รายงานสรุปการฟาร์มประจำชั่วโมง",
		description = info.gameName .. " — รายงานอัตโนมัติจาก Newsoyes Hub",
		color = 0x22C55E,
		fields = {
			{ name = "Rebirths", value = string.format("%d (+%d เซสชันนี้)", info.rebirths, info.sessionRebirths), inline = true },
			{ name = "Strength Lv", value = string.format("%d / %d", info.strengthLevel, info.rebirthAt), inline = true },
			{ name = "Credits / Bells", value = info.credits .. " / " .. info.bells, inline = true },
			{ name = "เวลาฟาร์มสะสม", value = info.uptimeStr, inline = true },
		},
	})
end

function Webhook.SendLootAlert(url: string, title: string, detail: string)
	Webhook.SendAsync(url, {
		title = "🎁 " .. title,
		description = detail,
		color = 0xF5C542,
	})
end

function Webhook.SendMissionSummary(url: string, detail: string)
	Webhook.SendAsync(url, {
		title = "🏆 จบด่าน Mission — Operation Z-Day",
		description = detail,
		color = 0xF97316,
	})
end

function Webhook.SendImplantAlert(url: string, title: string, detail: string)
	Webhook.SendAsync(url, {
		title = "🧬 " .. title,
		description = detail,
		color = 0xFF3670,
	})
end

return Webhook

end

-- >>> MODULE: core/companion
__NEWSOYES_MODULES['core/companion'] = function()
-- Newsoyes Hub v3.0 | Local WebSocket Companion Client
-- เชื่อมต่อแบบเรียลไทม์กับ Newsoyes Web Companion Dashboard (ws://127.0.0.1:8765)
-- หากไม่ได้เปิดเซิร์ฟเวอร์ Dashboard ไว้ จะรอเงียบๆ โดยไม่หน่วงเกมและไม่มี error

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")

local Companion = {}

local function getWebSocketConnect(): ((string) -> any)?
	if type(WebSocket) == "table" and type(WebSocket.connect) == "function" then
		return WebSocket.connect
	end
	if type(websocket) == "table" and type(websocket.connect) == "function" then
		return websocket.connect
	end
	return nil
end

function Companion.Attach(maid: any, opts: {
	getEnabled: () -> boolean,
	getUrl: () -> string,
	getTelemetry: () -> { [string]: any },
	onCommand: (string, { [string]: any }) -> (),
	version: string?,
})
	local connectFn = getWebSocketConnect()
	local activeSocket: any = nil
	local socketConns: { RBXScriptConnection } = {}
	local connected = false
	local startClock = os.clock()
	local hubVersion = opts.version or "3.11.0"

	local fpsAccum = 0
	local fpsFrames = 0
	local currentFps = 60

	maid:Connect(RunService.RenderStepped, function(dt: number)
		fpsAccum += dt
		fpsFrames += 1
		if fpsAccum >= 0.5 then
			currentFps = math.floor((fpsFrames / fpsAccum) + 0.5)
			fpsAccum = 0
			fpsFrames = 0
		end
	end)

	local function getPing(): number
		local ok, val = pcall(function()
			local net = StatsService:FindFirstChild("Network")
			local s = net and net:FindFirstChild("ServerStatsItem")
			local p = s and s:FindFirstChild("Data Ping")
			return if p then math.floor((p :: any):GetValue()) else 0
		end)
		return if ok and type(val) == "number" then val else 0
	end

	local function safeSend(tbl: { [string]: any })
		if not connected or not activeSocket then
			return
		end
		local ok, raw = pcall(function()
			return HttpService:JSONEncode(tbl)
		end)
		if not ok or type(raw) ~= "string" then
			return
		end
		local sendOk = pcall(function()
			if type(activeSocket.Send) == "function" then
				activeSocket:Send(raw)
			elseif type(WebSocket) == "table" and type(WebSocket.Send) == "function" then
				WebSocket.Send(activeSocket, raw)
			end
		end)
		if not sendOk then
			connected = false
			activeSocket = nil
		end
	end

	local function clearSocketConns()
		for _, c in ipairs(socketConns) do
			pcall(function()
				if c.Connected then
					c:Disconnect()
				end
			end)
		end
		table.clear(socketConns)
	end

	local function closeSocket()
		connected = false
		clearSocketConns()
		if activeSocket then
			local s = activeSocket
			activeSocket = nil
			pcall(function()
				if type(s.Close) == "function" then
					s:Close()
				elseif type(WebSocket) == "table" and type(WebSocket.Close) == "function" then
					WebSocket.Close(s)
				end
			end)
		end
	end

	maid:Add(closeSocket)

	-- Background connection & telemetry heartbeat loop
	maid:Spawn(function(m)
		local lastAttempt = -999
		while m:IsAlive() do
			if not opts.getEnabled() or not connectFn then
				if connected then
					closeSocket()
				end
				task.wait(1.5)
				continue
			end

			if not connected then
				local now = os.clock()
				if now - lastAttempt >= 5.0 then
					lastAttempt = now
					local url = opts.getUrl()
					if type(url) == "string" and (string.sub(url, 1, 5) == "ws://" or string.sub(url, 1, 6) == "wss://") then
						local ok, sock = pcall(connectFn, url)
						if ok and sock and m:IsAlive() then
							activeSocket = sock
							connected = true

							clearSocketConns()
							pcall(function()
								if sock.OnMessage then
									local msgConn = sock.OnMessage:Connect(function(msg: any)
										if not m:IsAlive() or type(msg) ~= "string" then
											return
										end
										local decOk, data = pcall(function()
											return HttpService:JSONDecode(msg)
										end)
										if decOk and type(data) == "table" and data.type == "cmd" and type(data.action) == "string" then
											pcall(opts.onCommand, data.action, data)
										end
									end)
									table.insert(socketConns, msgConn)
								end
								if sock.OnClose then
									local closeConn = sock.OnClose:Connect(function()
										connected = false
										activeSocket = nil
										clearSocketConns()
									end)
									table.insert(socketConns, closeConn)
								end
							end)

							local lp = Players.LocalPlayer
							safeSend({
								type = "hello",
								version = hubVersion,
								team = "Newsoyes",
								player = if lp then lp.DisplayName else "Unknown",
								username = if lp then lp.Name else "Unknown",
								placeId = game.PlaceId,
								gameId = game.GameId,
							})
						end
					end
				end
				task.wait(1.0)
				continue
			end

			-- Stream live telemetry every 1.0s
			local ok, payload = pcall(opts.getTelemetry)
			if ok and type(payload) == "table" then
				payload.type = "telemetry"
				payload.fps = currentFps
				payload.ping = getPing()
				payload.uptime = math.floor(os.clock() - startClock)
				safeSend(payload)
			end

			task.wait(1.0)
		end
	end)

	return {
		IsConnected = function(): boolean
			return connected
		end,
		SendEvent = function(eventName: string, detail: string, extra: { [string]: any }?)
			safeSend({
				type = "event",
				event = eventName,
				detail = detail,
				extra = extra,
				ts = os.time(),
			})
		end,
		Disconnect = closeSocket,
	}
end

return Companion

end

-- >>> MODULE: core/universal_features
__NEWSOYES_MODULES['core/universal_features'] = function()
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

end

-- >>> MODULE: core/launcher
__NEWSOYES_MODULES['core/launcher'] = function()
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

end

-- >>> MODULE: games/anime_pixel_legends
__NEWSOYES_MODULES['games/anime_pixel_legends'] = function()
-- ============================================================
--  Newsoyes Hub | Anime Pixel Legends
--  Team: Newsoyes
--  Universe: 10774764208 | Place: 127888232241302
-- ============================================================

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimePixelLegends = {}

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		autoReady = false,
		opAutoMode = false,
		fastLoop = false,
		autoBattle = false,
		autoTarget = false,
		autoSpecial = false,
		autoGear = false,
		autoRevive = false,
		autoClaim = false,
		autoRoll = false,
		autoStory = false,
		autoRush = false,
		autoWorldBoss = false,
		autoArena = false,
		autoEvolve = false,
		autoSkill = false,
		autoBond = false,
		autoGearUpgrade = false,
		autoTavern = false,
		smartUpgrade = false,
		autoOpenBanners = false,
		bannerChoice = "All",
		autoClaimAll = false,
		battleSpeed = 2,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

local function getRemote(name: string): Instance?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return if remotes then remotes:FindFirstChild(name) else nil
end

function AnimePixelLegends.Init(ctx: any)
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
		Title = "Newsoyes Hub  •  Anime Pixel Legends",
		Author = "Team Newsoyes",
		Icon = "crown",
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
	--  Battle & Farm Tab
	-- ============================================================
	local FarmTab = Window:Tab({ Title = "Battle & Farm", Icon = "swords" })
	FarmTab:Section({ Title = "OP Auto Mode & Speed" })

	FarmTab:Toggle({
		Title = "OP Auto-All (โหมดออโต้โหดๆ)",
		Desc = "Auto Ready, Battle, Target, Special, Gear, Revive & Claim (0.15s)",
		Value = state.opAutoMode,
		Callback = function(v: boolean)
			state.opAutoMode = v
			state.fastLoop = v
			autoSave()
		end,
	})

	FarmTab:Button({
		Title = "Boost Game FPS (240 FPS)",
		Desc = "Unlocks FPS cap for faster animations & ticks",
		Callback = function()
			if typeof(setfpscap) == "function" then
				pcall(setfpscap, 240)
			end
		end,
	})

	FarmTab:Section({ Title = "Auto Combat" })

	FarmTab:Toggle({
		Title = "Auto Ready",
		Desc = "Automatically readies up in battles",
		Value = state.autoReady,
		Callback = function(v: boolean)
			state.autoReady = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Battle Start",
		Desc = "Automatically fires Battle remote",
		Value = state.autoBattle,
		Callback = function(v: boolean)
			state.autoBattle = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Target",
		Desc = "Automatically fires Target remote",
		Value = state.autoTarget,
		Callback = function(v: boolean)
			state.autoTarget = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Revive",
		Desc = "Automatically revives when downed",
		Value = state.autoRevive,
		Callback = function(v: boolean)
			state.autoRevive = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Special / Ultimate",
		Desc = "Automatically triggers Special ability",
		Value = state.autoSpecial,
		Callback = function(v: boolean)
			state.autoSpecial = v
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Gear Ability",
		Desc = "Automatically triggers GearAbility",
		Value = state.autoGear,
		Callback = function(v: boolean)
			state.autoGear = v
			autoSave()
		end,
	})

	FarmTab:Section({ Title = "Speed & Rewards" })

	FarmTab:Slider({
		Title = "Battle Speed",
		Step = 1,
		Value = { Min = 1, Max = 5, Default = state.battleSpeed },
		Callback = function(v: number)
			state.battleSpeed = v
			local spd = getRemote("Speed")
			if spd and spd:IsA("RemoteFunction") then
				task.spawn(function()
					pcall(function()
						spd:InvokeServer(v)
					end)
				end)
			end
			autoSave()
		end,
	})

	FarmTab:Toggle({
		Title = "Auto Claim Rewards",
		Desc = "Auto-claims Claim & PixelmasClaim",
		Value = state.autoClaim,
		Callback = function(v: boolean)
			state.autoClaim = v
			autoSave()
		end,
	})

	-- ============================================================
	--  Gacha & Modes Tab
	-- ============================================================
	local GachaTab = Window:Tab({ Title = "Gacha & Modes", Icon = "sparkles" })
	GachaTab:Section({ Title = "Summon / Roll" })

	GachaTab:Toggle({
		Title = "Auto Roll (Summon)",
		Value = state.autoRoll,
		Callback = function(v: boolean)
			state.autoRoll = v
			autoSave()
		end,
	})

	GachaTab:Button({
		Title = "Roll Once",
		Callback = function()
			local r = getRemote("Roll")
			if r and r:IsA("RemoteFunction") then
				task.spawn(function()
					pcall(function()
						r:InvokeServer()
					end)
				end)
			end
		end,
	})

	GachaTab:Section({ Title = "Auto Modes" })

	GachaTab:Toggle({
		Title = "Auto Story",
		Value = state.autoStory,
		Callback = function(v: boolean)
			state.autoStory = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Rush",
		Value = state.autoRush,
		Callback = function(v: boolean)
			state.autoRush = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto WorldBoss",
		Value = state.autoWorldBoss,
		Callback = function(v: boolean)
			state.autoWorldBoss = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Arena",
		Value = state.autoArena,
		Callback = function(v: boolean)
			state.autoArena = v
			autoSave()
		end,
	})

	GachaTab:Section({ Title = "Auto Upgrades" })

	GachaTab:Toggle({
		Title = "Auto Evolve",
		Value = state.autoEvolve,
		Callback = function(v: boolean)
			state.autoEvolve = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Skill Upgrade",
		Value = state.autoSkill,
		Callback = function(v: boolean)
			state.autoSkill = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Bond",
		Value = state.autoBond,
		Callback = function(v: boolean)
			state.autoBond = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Gear Upgrade",
		Value = state.autoGearUpgrade,
		Callback = function(v: boolean)
			state.autoGearUpgrade = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Tavern",
		Value = state.autoTavern,
		Callback = function(v: boolean)
			state.autoTavern = v
			autoSave()
		end,
	})

	GachaTab:Section({ Title = "Smart Systems" })

	GachaTab:Toggle({
		Title = "Auto Smart Upgrade (All)",
		Desc = "Safely cycles Evolve, Skill, Bond, Gear without blocking",
		Value = state.smartUpgrade,
		Callback = function(v: boolean)
			state.smartUpgrade = v
			autoSave()
		end,
	})

	GachaTab:Dropdown({
		Title = "Banner / Case Target",
		Values = { "All", "Roll", "PixelmasCrystal", "Tavern" },
		Value = state.bannerChoice,
		Callback = function(v: string)
			state.bannerChoice = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Open Banners / Cases",
		Desc = "Opens selected banners/cases automatically",
		Value = state.autoOpenBanners,
		Callback = function(v: boolean)
			state.autoOpenBanners = v
			autoSave()
		end,
	})

	GachaTab:Toggle({
		Title = "Auto Claim All (Events & Rewards)",
		Desc = "Claims Claim, PixelmasClaim, and GiveReward",
		Value = state.autoClaimAll,
		Callback = function(v: boolean)
			state.autoClaimAll = v
			autoSave()
		end,
	})

	GachaTab:Section({ Title = "Script Control" })

	GachaTab:Button({
		Title = "Unload / Close Script",
		Desc = "Stops all loops and closes Hub",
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
	--  Runtime Loop (1s throttled)
	-- ============================================================
	local lastTick = 0
	maid:Connect(RunService.Heartbeat, function()
		local now = os.clock()
		local interval = if (state.opAutoMode or state.fastLoop) then 0.15 else 1.0
		if (now - lastTick) < interval then
			return
		end
		lastTick = now

		local op = state.opAutoMode
		local eventMap = {
			{ flag = op or state.autoReady, name = "Ready" },
			{ flag = op or state.autoBattle, name = "Battle" },
			{ flag = op or state.autoTarget, name = "Target" },
			{ flag = op or state.autoSpecial, name = "Special" },
			{ flag = op or state.autoGear, name = "GearAbility" },
		}
		for _, item in ipairs(eventMap) do
			if item.flag then
				local r = getRemote(item.name)
				if r and r:IsA("RemoteEvent") then
					pcall(function()
						r:FireServer()
					end)
				end
			end
		end

		local fnMap = {
			{ flag = op or state.autoRevive, name = "Revive" },
			{ flag = state.autoRoll, name = "Roll" },
			{ flag = state.autoStory, name = "Story" },
			{ flag = state.autoRush, name = "Rush" },
			{ flag = state.autoWorldBoss, name = "WorldBoss" },
			{ flag = state.autoArena, name = "Arena" },
			{ flag = state.autoEvolve, name = "Evolve" },
			{ flag = state.autoSkill, name = "Skill" },
			{ flag = state.autoBond, name = "Bond" },
			{ flag = state.autoGearUpgrade, name = "Gear" },
			{ flag = state.autoTavern, name = "Tavern" },
		}
		for _, item in ipairs(fnMap) do
			if item.flag then
				local r = getRemote(item.name)
				if r and r:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							r:InvokeServer()
						end)
					end)
				end
			end
		end

		if op or state.autoClaim or state.autoClaimAll then
			for _, name in ipairs({ "Claim", "PixelmasClaim" }) do
				local r = getRemote(name)
				if r and r:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							r:InvokeServer()
						end)
					end)
				end
			end
			if state.autoClaimAll then
				local gr = getRemote("GiveReward")
				if gr and gr:IsA("RemoteEvent") then
					pcall(function()
						gr:FireServer()
					end)
				end
			end
		end

		if state.smartUpgrade then
			for _, name in ipairs({ "Evolve", "Skill", "Bond", "Gear" }) do
				local r = getRemote(name)
				if r and r:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							r:InvokeServer()
						end)
					end)
				end
			end
		end

		if state.autoOpenBanners then
			local targets = if state.bannerChoice == "All"
				then { "Roll", "PixelmasCrystal", "Tavern" }
				else { state.bannerChoice }
			for _, name in ipairs(targets) do
				local r = getRemote(name)
				if r and r:IsA("RemoteFunction") then
					task.spawn(function()
						pcall(function()
							r:InvokeServer()
						end)
					end)
				end
			end
		end
	end)

	Window:OnDestroy(function()
		autoSave(true)
		maid:Destroy()
	end)
end

return AnimePixelLegends

end

-- >>> MODULE: games/dropzone_br
__NEWSOYES_MODULES['games/dropzone_br'] = function()
-- ============================================================
--  Newsoyes Hub v3.11.0 | Dropzone Battle Royale (KOBALT / Deathmatch / Lobby)
--  Team: Newsoyes
--  Universe: 10769850944
--  Places: 97410220632721 (Lobby), 116409709288055 (KOBALT), 120106997279538 (Deathmatch)
--  Performance-Hardened & Anti-Crash Full Suite — Strictly avoids Shared.AdminTools honeypots
-- ============================================================

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local DropzoneBR = {}

local METERS_PER_STUD = 0.36
local STUDS_PER_METER = 1 / 0.36
local DEFAULT_GRAVITY = 27.25
local MAX_ESP_SLOTS = 32
local MAX_WORLD_SLOTS = 30
local MAX_CHAM_HIGHLIGHTS = 14
local RADAR_ZONE_SEGMENTS = 16

local function ensureIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, 8)
	end
end

-- Fast dirty-checked Drawing setters (prevent redundant C++ property / font relayout allocations)
local function setVis(obj: any, vis: boolean)
	if obj and obj.Visible ~= vis then
		obj.Visible = vis
	end
end

-- ============================================================
--  ESP Color Palettes (Snow Contrast default for KOBALT!)
-- ============================================================
local ESP_PALETTES: { [string]: { player: Color3, bot: Color3, team: Color3, lock: Color3, driver: Color3, knocked: Color3, fov: Color3 } } = {
	["Snow Contrast"] = {
		player = Color3.fromRGB(220, 20, 60),
		bot = Color3.fromRGB(234, 88, 12),
		team = Color3.fromRGB(16, 185, 129),
		lock = Color3.fromRGB(0, 180, 255),
		driver = Color3.fromRGB(168, 0, 255),
		knocked = Color3.fromRGB(202, 138, 4),
		fov = Color3.fromRGB(0, 180, 255),
	},
	["Cyber Neon"] = {
		player = Color3.fromRGB(255, 59, 92),
		bot = Color3.fromRGB(251, 146, 60),
		team = Color3.fromRGB(52, 211, 153),
		lock = Color3.fromRGB(0, 229, 255),
		driver = Color3.fromRGB(217, 70, 239),
		knocked = Color3.fromRGB(250, 204, 21),
		fov = Color3.fromRGB(0, 229, 255),
	},
	["Tactical Military"] = {
		player = Color3.fromRGB(239, 68, 68),
		bot = Color3.fromRGB(245, 158, 11),
		team = Color3.fromRGB(132, 204, 22),
		lock = Color3.fromRGB(250, 204, 21),
		driver = Color3.fromRGB(249, 115, 22),
		knocked = Color3.fromRGB(163, 163, 163),
		fov = Color3.fromRGB(250, 204, 21),
	},
	["Stealth Minimal"] = {
		player = Color3.fromRGB(244, 114, 182),
		bot = Color3.fromRGB(253, 186, 116),
		team = Color3.fromRGB(110, 231, 183),
		lock = Color3.fromRGB(125, 211, 252),
		driver = Color3.fromRGB(196, 181, 253),
		knocked = Color3.fromRGB(203, 213, 225),
		fov = Color3.fromRGB(148, 163, 184),
	},
}

-- ============================================================
--  Weapon Meta Tier Table (All 29 Guns Verified from WeaponConfig)
-- ============================================================
local WEAPON_META: { [string]: { class: string, tier: number, slot: string } } = {
	Groza     = { class = "AR",  tier = 100, slot = "Primary" },
	AUG       = { class = "AR",  tier = 96,  slot = "Primary" },
	M249      = { class = "LMG", tier = 95,  slot = "Primary" },
	HK416     = { class = "AR",  tier = 94,  slot = "Primary" },
	BerylM762 = { class = "AR",  tier = 92,  slot = "Primary" },
	AKM       = { class = "AR",  tier = 88,  slot = "Primary" },
	SCARL     = { class = "AR",  tier = 86,  slot = "Primary" },
	M16A4     = { class = "AR",  tier = 74,  slot = "Primary" },
	AWM       = { class = "SR",  tier = 100, slot = "Primary" },
	Mk14      = { class = "DMR", tier = 96,  slot = "Primary" },
	M24       = { class = "SR",  tier = 90,  slot = "Primary" },
	SLR       = { class = "DMR", tier = 86,  slot = "Primary" },
	Kar98k    = { class = "SR",  tier = 84,  slot = "Primary" },
	SKS       = { class = "DMR", tier = 80,  slot = "Primary" },
	Mini14    = { class = "DMR", tier = 78,  slot = "Primary" },
	VSS       = { class = "DMR", tier = 72,  slot = "Primary" },
	Vector    = { class = "SMG", tier = 78,  slot = "Primary" },
	UMP45     = { class = "SMG", tier = 74,  slot = "Primary" },
	Tommy     = { class = "SMG", tier = 68,  slot = "Primary" },
	MicroUZI  = { class = "SMG", tier = 64,  slot = "Primary" },
	DBS       = { class = "SG",  tier = 62,  slot = "Primary" },
	S12K      = { class = "SG",  tier = 58,  slot = "Primary" },
	S686      = { class = "SG",  tier = 52,  slot = "Primary" },
	S1897     = { class = "SG",  tier = 50,  slot = "Primary" },
	FlareGun  = { class = "Pistol", tier = 99, slot = "Pistol" },
	P18C      = { class = "Pistol", tier = 75, slot = "Pistol" },
	R1895     = { class = "Pistol", tier = 62, slot = "Pistol" },
	P92       = { class = "Pistol", tier = 55, slot = "Pistol" },
	Crossbow  = { class = "Special", tier = 40, slot = "Primary" },
}

local function weaponRoleScore(weaponId: string, combo: string, targetSlot: string): number
	local info = WEAPON_META[weaponId]
	if not info then return 30 end
	if info.slot == "Pistol" then
		return targetSlot == "Pistol" and info.tier or -1
	end
	if targetSlot == "Pistol" then return -1 end
	local base = info.tier
	if combo == "AR + Sniper/DMR" then
		if targetSlot == "Primary1" then
			if info.class == "AR" or info.class == "LMG" then return base + 60 end
			if info.class == "SMG" then return base + 25 end
			return base
		else
			if info.class == "SR" or info.class == "DMR" then return base + 60 end
			if info.class == "AR" or info.class == "LMG" then return base + 15 end
			return base
		end
	elseif combo == "Double AR" then
		if info.class == "AR" or info.class == "LMG" then return base + 60 end
		if info.class == "DMR" or info.class == "SMG" then return base + 20 end
		return base
	elseif combo == "AR + SMG" then
		if targetSlot == "Primary1" then
			if info.class == "AR" or info.class == "LMG" then return base + 60 end
			return base
		else
			if info.class == "SMG" then return base + 60 end
			if info.class == "SG" then return base + 20 end
			return base
		end
	end
	return base
end

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		-- Combat / Aim Lock
		aimLock = true,
		aimTriggerMode = "Hold RMB",
		aimToggleKey = "Q",
		aimPart = "Head",
		aimSmooth = 0.32,
		aimSticky = true,
		aimFov = 185,
		aimMaxDist = 480,
		aimVisCheck = true,
		aimBallistics = true,
		aimLeadScale = 1.0,
		aimTargetPlayers = true,
		aimTargetBots = true,
		aimIgnoreKnocked = true,
		aimIgnoreParachute = false,
		aimLockVehicles = true,
		aimPrioritizeDrivers = false,
		aimDriversOnlyInVeh = false,
		showFovCircle = true,
		targetHud = true,
		lockLine = true,

		-- Gun Control & Triggerbot
		recoilControl = true,
		recoilReduction = 85,
		spreadControl = true,
		spreadReduction = 75,
		noSway = true,
		autoFullAuto = true,
		autoHoldBreath = true,
		autoReload = true,
		autoSwapOnEmpty = true,
		triggerbot = false,
		triggerMaxDist = 180,
		triggerDelayMs = 35,
		autoFireOnLock = false,

		-- Player & Bot ESP / Radar / Tactical HUD
		espEnabled = true,
		espPalette = "Snow Contrast",
		espMaxDist = 500,
		espMaxTargets = 24,
		espShowPlayers = true,
		espShowBots = true,
		espShowTeammates = false,
		espBoxes = true,
		espSkeleton = false,
		espNames = true,
		espWeaponGear = true,
		espHealth = true,
		espTracers = false,
		espChams = false,
		threatWarning = true,
		threatProximityDist = 35,
		hitCounterHud = true,
		radarEnabled = true,
		radarSize = 155,
		radarRange = 250,
		radarShowZone = true,
		radarShowVehicles = true,

		-- World & Loot ESP
		espCrates = true,
		espVehicles = true,
		espLoot = true,
		espLootMaxDist = 110,
		espLootTier = "High-Tier",
		espSocks = true,
		espRecall = true,
		espZoneInfo = true,
		espGrenades = true,

		-- Smart Auto-Loot
		autoLoot = true,
		autoLootUpgradesOnly = true,
		autoLootWeapons = true,
		autoLootWeaponCombo = "AR + Sniper/DMR",
		autoLootAttachments = true,
		autoLootCrates = true,

		-- Survival, Team & QoL
		autoHeal = true,
		autoHealThreshold = 65,
		autoBoost = false,
		autoBoostThreshold = 35,
		autoOpenDoors = true,
		autoRevive = true,
		autoRefuel = true,
		clearScope = false,
		noFog = false,
		noZoneBlur = true,
		lobbyAutoQueue = false,

		-- Performance & Anti-Crash Stability
		perfMode = "Balanced (60 Hz)",
		disableSnowfall = true,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

local function findPath(root: Instance?, segments: { string }): Instance?
	local cur: Instance? = root
	for _, seg in ipairs(segments) do
		if not cur then return nil end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function safeRequire(root: Instance?, segments: { string }): any
	local inst = findPath(root, segments)
	if not inst or not inst:IsA("ModuleScript") then return nil end
	local ok, mod = pcall(require, inst)
	ensureIdentity()
	if ok and type(mod) == "table" then return mod end
	return nil
end

local HIGH_TIER_IDS: { [string]: boolean } = {
	Helmet2 = true, Helmet3 = true,
	Vest2 = true, Vest3 = true,
	Backpack2 = true, Backpack3 = true,
	MedKit = true, FirstAid = true, Adrenaline = true, Painkiller = true,
	Frag = true, FlareGun = true,
	AWM = true, M24 = true, Kar98k = true, Mk14 = true,
	Groza = true, AUG = true, M249 = true, HK416 = true,
	AKM = true, BerylM762 = true, SCARL = true, Vector = true,
	SKS = true, Mini14 = true, SLR = true, VSS = true,
}

local function isHighTierItem(itemId: string, cat: string, isWeapon: boolean): boolean
	if HIGH_TIER_IDS[itemId] then return true end
	if (string.find(itemId, "3", 1, true) or string.find(itemId, "2", 1, true))
		and (cat == "Helmet" or cat == "Vest" or cat == "Backpack") then
		return true
	end
	if cat == "Attachment" then
		if string.find(itemId, "Scope", 1, true)
			or string.find(itemId, "4x", 1, true)
			or string.find(itemId, "6x", 1, true)
			or string.find(itemId, "8x", 1, true)
			or string.find(itemId, "15x", 1, true)
			or string.find(itemId, "Suppressor", 1, true)
			or string.find(itemId, "Compensator", 1, true)
			or string.find(itemId, "ExtQuick", 1, true) then
			return true
		end
	end
	return isWeapon and WEAPON_META[itemId] ~= nil and WEAPON_META[itemId].tier >= 80
end

local function dirToYawPitch(dir: Vector3): (number, number)
	local u = dir.Unit
	local yaw = math.deg(math.atan2(-u.X, -u.Z))
	if yaw < 0 then yaw += 360 end
	local pitch = math.deg(math.asin(math.clamp(u.Y, -1, 1)))
	return yaw, pitch
end

local function angleDeltaDeg(targetDeg: number, currentDeg: number): number
	return ((targetDeg - currentDeg + 540) % 360) - 180
end

local function ballisticsTimeFor(v0: number, drag: number, dist: number): number
	if dist <= 0 or v0 <= 1 then return 0 end
	if drag < 0.0001 then return dist / v0 end
	local ratio = 1 - (drag * dist) / v0
	if ratio <= 1e-5 then return dist / v0 end
	return -math.log(ratio) / drag
end

local function ballisticsZeroRad(v0: number, drag: number, zeroStuds: number, gravity: number): number
	if zeroStuds <= 1 or v0 <= 1 then return 0 end
	local t = ballisticsTimeFor(v0, drag, zeroStuds)
	return math.atan2(0.5 * gravity * t * t, zeroStuds)
end

local function cardinalDir(delta: Vector3, camLook: Vector3, camRight: Vector3): string
	local fwd = delta:Dot(camLook)
	local rgt = delta:Dot(camRight)
	if math.abs(fwd) > math.abs(rgt) then
		return fwd >= 0 and "FRONT" or "BEHIND"
	end
	return rgt >= 0 and "RIGHT" or "LEFT"
end

function DropzoneBR.Init(ctx: any)
	ensureIdentity()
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

	-- ============================================================
	--  Game Services & Module Bindings
	-- ============================================================
	local Reloc = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
	local CameraService = safeRequire(Reloc, { "Systems", "Presentation", "CameraSystem", "SystemPackage", "CameraClientService" })
	local WeaponService = safeRequire(Reloc, { "Systems", "Gameplay", "WeaponSystem", "SystemPackage", "WeaponClientService" })
	local WeaponStatsMod = safeRequire(Reloc, { "Systems", "Gameplay", "WeaponSystem", "SystemPackage", "WeaponStats" })
	local VehicleService = safeRequire(Reloc, { "Systems", "Gameplay", "VehicleSystem", "SystemPackage", "VehicleClientService" })
	local LootService = safeRequire(Reloc, { "Systems", "Gameplay", "LootSystem", "SystemPackage", "LootClientService" })
	local InventoryService = safeRequire(Reloc, { "Systems", "Gameplay", "InventorySystem", "SystemPackage", "InventoryClientService" })
	local ItemConfigMod = safeRequire(Reloc, { "Systems", "Gameplay", "InventorySystem", "SystemPackage", "ItemConfig" })
	local HealService = safeRequire(Reloc, { "Systems", "Gameplay", "HealSystem", "SystemPackage", "HealClientService" })
	local DoorService = safeRequire(Reloc, { "Systems", "Gameplay", "DoorSystem", "SystemPackage", "DoorClientService" })
	local KnockService = safeRequire(Reloc, { "Systems", "Gameplay", "KnockSystem", "SystemPackage", "KnockClientService" })
	local ZoneService = safeRequire(Reloc, { "Systems", "Gameplay", "ZoneSystem", "SystemPackage", "ZoneClientService" })
	local LobbyService = safeRequire(Reloc, { "Systems", "Gameplay", "LobbySystem", "SystemPackage", "LobbyClientService" })
	local InputService = safeRequire(Reloc, { "Systems", "Core", "InputSystem", "SystemPackage", "InputClientService" })
	local SupplyMarkersMod = safeRequire(Reloc, { "Systems", "Gameplay", "SupplyDropSystem", "SystemPackage", "SupplyMarkers" })
	local UnitsMod = safeRequire(Reloc, { "Utilities", "Units" })

	if type(UnitsMod) == "table" then
		if type(UnitsMod.MetersPerStud) == "number" and UnitsMod.MetersPerStud > 0 then
			METERS_PER_STUD = UnitsMod.MetersPerStud
			STUDS_PER_METER = 1 / METERS_PER_STUD
		end
		if type(UnitsMod.Gravity) == "number" and UnitsMod.Gravity > 0 then
			DEFAULT_GRAVITY = UnitsMod.Gravity
		end
	end

	-- ============================================================
	--  WindUI Window & Mini-HUD Setup
	-- ============================================================
	local toggleKeyCode = (Enum.KeyCode :: any)[g.toggleKey or "RightControl"] or Enum.KeyCode.RightControl

	local Window = WindUI:CreateWindow({
		Title = "Newsoyes Hub  •  Dropzone BR",
		Author = "Team Newsoyes",
		Icon = "crown",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(675, 495),
		MinSize = Vector2.new(540, 380),
		MaxSize = Vector2.new(960, 680),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 176,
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
	Window:Tag({ Title = "ANTI-CRASH PRO", Icon = "shield-check", Color = Color3.fromHex("#22C55E") })

	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})
	overlay.SetSubtitle("Dropzone BR  •  Team Newsoyes")

	local engine = UF.AttachEngine(maid, state)
	if state.fullbright then engine.ApplyFullbright(true) end
	if state.fpsBoost then engine.ApplyFpsBoost(true) end

	-- ============================================================
	--  Safe Recoil, Spread & Scope Sway Overrides (Weak-Keyed Cleanup)
	-- ============================================================
	if type(CameraService) == "table" then
		if type(CameraService.addRecoil) == "function" then
			local origAddRecoil = CameraService.addRecoil
			maid:Override(CameraService, "addRecoil", function(v: number?, h: number?)
				if state.recoilControl then
					local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
					if scale <= 0.001 then return end
					return origAddRecoil((v or 0) * scale, (h or 0) * scale)
				end
				return origAddRecoil(v, h)
			end)
		end
		if type(CameraService.kick) == "function" then
			local origKick = CameraService.kick
			maid:Override(CameraService, "kick", function(a1: number?, a2: number?, a3: number?, a4: number?, a5: number?)
				if state.recoilControl then
					local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
					if scale <= 0.001 then return end
					return origKick((a1 or 0) * scale, (a2 or 0) * scale, (a3 or 0) * scale, a4, a5)
				end
				return origKick(a1, a2, a3, a4, a5)
			end)
		end
		if type(CameraService.shake) == "function" then
			local origShake = CameraService.shake
			maid:Override(CameraService, "shake", function(amount: number?)
				if state.recoilControl then
					local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
					if scale <= 0.001 then return end
					return origShake((amount or 0) * scale)
				end
				return origShake(amount)
			end)
		end
	end

	if type(VehicleService) == "table" and type(VehicleService.addRecoil) == "function" then
		local origVehRecoil = VehicleService.addRecoil
		maid:Override(VehicleService, "addRecoil", function(v: number?, h: number?)
			if state.recoilControl then
				local scale = math.clamp(1 - (tonumber(state.recoilReduction) or 0) / 100, 0, 1)
				if scale <= 0.001 then return end
				return origVehRecoil((v or 0) * scale, (h or 0) * scale)
			end
			return origVehRecoil(v, h)
		end)
	end

	if type(WeaponStatsMod) == "table" and type(WeaponStatsMod.spreadOf) == "function" then
		local origSpreadOf = WeaponStatsMod.spreadOf
		maid:Override(WeaponStatsMod, "spreadOf", function(...)
			local val = origSpreadOf(...)
			if state.spreadControl and type(val) == "number" then
				local scale = math.clamp(1 - (tonumber(state.spreadReduction) or 0) / 100, 0, 1)
				return val * scale
			end
			return val
		end)
	end

	local savedSwayByStats: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
	if type(WeaponService) == "table" and type(WeaponService.getSwayLevel) == "function" then
		local origSwayLevel = WeaponService.getSwayLevel
		maid:Override(WeaponService, "getSwayLevel", function(...)
			if state.noSway then return 0 end
			return origSwayLevel(...)
		end)
	end
	maid:Add(function()
		for st, origVal in pairs(savedSwayByStats) do
			if type(st) == "table" then
				pcall(function() st.sway = origVal end)
			end
		end
	end)

	-- Live Hitmarker / Headshot Telemetry Hook
	local sessionHits = 0
	local sessionHeadshots = 0
	local lastHitText = ""
	local lastHitAt = 0
	if type(WeaponService) == "table" and type(WeaponService.HitMarker) == "table" and type(WeaponService.HitMarker.Connect) == "function" then
		local okConn, hitConn = pcall(function()
			return WeaponService.HitMarker:Connect(function(info: any, arg2: any)
				if not maid:IsAlive() then return end
				sessionHits += 1
				local isHead = false
				local isKill = false
				if type(info) == "table" then
					isHead = info.head == true or info.headshot == true or info.zone == "Head"
					isKill = info.kill == true or info.elim == true
				elseif type(info) == "boolean" then
					isHead = info
					isKill = arg2 == true
				elseif type(info) == "string" then
					local low = string.lower(info)
					isHead = string.find(low, "head") ~= nil
					isKill = string.find(low, "kill") ~= nil
				end
				if isHead then sessionHeadshots += 1 end
				lastHitText = isKill and "ELIMINATION!" or (isHead and "HEADSHOT!" or "HIT")
				lastHitAt = os.clock()
			end)
		end)
		ensureIdentity()
		if okConn and hitConn then
			maid:Add(function()
				pcall(function()
					if type(hitConn) == "table" and type(hitConn.Disconnect) == "function" then
						hitConn:Disconnect()
					elseif typeof(hitConn) == "RBXScriptConnection" then
						hitConn:Disconnect()
					end
				end)
			end)
		end
	end

	-- ============================================================
	--  No-Fog, Snowfall Reducer & CombatScope Restoration Helpers
	-- ============================================================
	local origFogEnd = Lighting.FogEnd
	local origFogStart = Lighting.FogStart
	local savedAtmos: { { inst: Atmosphere, density: number, haze: number } } = {}
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") then
			table.insert(savedAtmos, { inst = child, density = child.Density, haze = child.Haze })
		end
	end

	local function applyNoFog(enabled: boolean)
		pcall(function()
			if enabled then
				Lighting.FogStart = 99999
				Lighting.FogEnd = 100000
				for _, entryAtm in ipairs(savedAtmos) do
					if entryAtm.inst and entryAtm.inst.Parent then
						entryAtm.inst.Density = 0
						entryAtm.inst.Haze = 0
					end
				end
			else
				Lighting.FogStart = origFogStart
				Lighting.FogEnd = origFogEnd
				for _, entryAtm in ipairs(savedAtmos) do
					if entryAtm.inst and entryAtm.inst.Parent then
						entryAtm.inst.Density = entryAtm.density
						entryAtm.inst.Haze = entryAtm.haze
					end
				end
			end
		end)
	end

	-- Targeted Snowfall particle toggle (KOBALT Camera.ChristmasSnowfall -> instant +15-30 FPS, zero map scan!)
	local savedSnowEmitters: { [ParticleEmitter]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function applySnowfallToggle(disable: boolean)
		pcall(function()
			local cam = Workspace.CurrentCamera
			local snow = cam and cam:FindFirstChild("ChristmasSnowfall")
			if snow then
				for _, d in ipairs(snow:GetDescendants()) do
					if d:IsA("ParticleEmitter") then
						if disable then
							if savedSnowEmitters[d] == nil then
								savedSnowEmitters[d] = d.Enabled
							end
							if d.Enabled then
								d.Enabled = false
							end
						elseif savedSnowEmitters[d] ~= nil then
							d.Enabled = savedSnowEmitters[d]
						end
					end
				end
			end
		end)
	end

	maid:Add(function()
		applyNoFog(false)
		applySnowfallToggle(false)
		pcall(function()
			local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
			local scopeGui = pgui and pgui:FindFirstChild("CombatScope")
			if scopeGui then
				for _, d in ipairs(scopeGui:GetDescendants()) do
					if d:IsA("Frame") and d:GetAttribute("_nyOrigBgT") ~= nil then
						d.BackgroundTransparency = tonumber(d:GetAttribute("_nyOrigBgT")) or 0
					end
				end
			end
		end)
	end)
	if state.noFog then applyNoFog(true) end
	if state.disableSnowfall then applySnowfallToggle(true) end

	-- ============================================================
	--  Pure-Luau Entity, Vehicle, Team & Cached Visibility Helpers
	--  (Zero game-module calls & zero setthreadidentity in per-frame loops!)
	-- ============================================================
	local function getMyChar(): Model?
		local c = LocalPlayer.Character
		if c and c.Parent then return c end
		return nil
	end

	local function getMyTeamId(): number?
		local c = getMyChar()
		if c then
			local t = c:GetAttribute("TeamId")
			if type(t) == "number" then return t end
		end
		return nil
	end

	local function isSameTeam(char: Model, myTeamId: number?): boolean
		if myTeamId == nil then return false end
		local t = char:GetAttribute("TeamId")
		return type(t) == "number" and t == myTeamId
	end

	local function isAliveChar(char: Model): (boolean, Humanoid?, BasePart?)
		if not char or not char.Parent then return false, nil, nil end
		if char:GetAttribute("Eliminated") == true then return false, nil, nil end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return false, nil, nil end
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then return false, hum, nil end
		return true, hum, root
	end

	-- Pure Luau vehicle velocity resolver (zero pcall/identity overhead per entity!)
	local function getCharVehicleInfoFast(char: Model, root: BasePart): (boolean, boolean, Vector3, number)
		local inVeh = char:GetAttribute("InVehicle") == true
		if not inVeh then
			local vel = root.AssemblyLinearVelocity
			return false, false, vel, vel.Magnitude * METERS_PER_STUD * 3.6
		end
		local seatIdx = tonumber(char:GetAttribute("VehicleSeat")) or 0
		local vel = root.AssemblyLinearVelocity
		local arp = root.AssemblyRootPart
		if arp and arp ~= root then
			local p = arp.Parent
			if p and p:IsA("Model") and p:GetAttribute("Kind") ~= nil then
				local prim = p.PrimaryPart or arp
				if prim and prim:IsA("BasePart") then
					vel = prim.AssemblyLinearVelocity
				end
			else
				vel = arp.AssemblyLinearVelocity
			end
		end
		return true, seatIdx == 1, vel, vel.Magnitude * METERS_PER_STUD * 3.6
	end

	local function getAimPartOf(char: Model, cam: Camera, pref: string): BasePart?
		local head = char:FindFirstChild("Head") :: BasePart?
		local torso = (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if pref == "Head" then return head or torso end
		if pref == "Torso" then return torso or head end
		local vp = cam.ViewportSize
		local cx, cy = vp.X * 0.5, vp.Y * 0.5
		local bestPart: BasePart? = nil
		local bestDistSq = math.huge
		for _, candidate in ipairs({ head, torso }) do
			if candidate then
				local sp, onScr = cam:WorldToViewportPoint(candidate.Position)
				if onScr and sp.Z > 0 then
					local dx, dy = sp.X - cx, sp.Y - cy
					local d2 = dx * dx + dy * dy
					if d2 < bestDistSq then
						bestDistSq = d2
						bestPart = candidate
					end
				end
			end
		end
		return bestPart or head or torso
	end

	-- Dual Visibility Raycasters + Weak-Keyed 60ms Cache (cuts raycasts by ~80%!)
	local visParamsFoot = RaycastParams.new()
	visParamsFoot.FilterType = Enum.RaycastFilterType.Exclude
	visParamsFoot.IgnoreWater = true
	pcall(function() visParamsFoot.RespectCanCollide = true end)

	local visParamsVeh = RaycastParams.new()
	visParamsVeh.FilterType = Enum.RaycastFilterType.Exclude
	visParamsVeh.IgnoreWater = true
	pcall(function() visParamsVeh.RespectCanCollide = true end)

	local lastFilterChar: Model? = nil
	local lastFilterAt = 0
	local function refreshVisFilters(now: number)
		local myChar = getMyChar()
		if myChar == lastFilterChar and (now - lastFilterAt) < 3.0 then
			return
		end
		lastFilterChar = myChar
		lastFilterAt = now
		local listFoot: { Instance } = {}
		if myChar then table.insert(listFoot, myChar) end
		for _, fname in ipairs({ "Live", "Loot", "FX", "Projectiles", "DeployFX", "GlassShards", "ZoneFX", "ChristmasSocks", "FootstepFX" }) do
			local f = Workspace:FindFirstChild(fname)
			if f then table.insert(listFoot, f) end
		end
		visParamsFoot.FilterDescendantsInstances = listFoot

		local listVeh = table.clone(listFoot)
		local vehFolder = Workspace:FindFirstChild("Vehicles")
		if vehFolder then table.insert(listVeh, vehFolder) end
		visParamsVeh.FilterDescendantsInstances = listVeh
	end

	local visCache: { [Instance]: { t: number, v: boolean, ok: boolean } } = setmetatable({}, { __mode = "k" }) :: any
	local function hasLineOfSightCached(keyInst: Instance?, origin: Vector3, targetPos: Vector3, throughVehicles: boolean, now: number): boolean
		if keyInst then
			local cached = visCache[keyInst]
			if cached and cached.v == throughVehicles and (now - cached.t) < 0.06 then
				return cached.ok
			end
		end
		refreshVisFilters(now)
		local diff = targetPos - origin
		local dist = diff.Magnitude
		local ok = true
		if dist >= 1 then
			local res = Workspace:Raycast(origin, diff, throughVehicles and visParamsVeh or visParamsFoot)
			if res then
				ok = res.Distance >= (dist - 1.5)
			end
		end
		if keyInst then
			visCache[keyInst] = { t = now, v = throughVehicles, ok = ok }
		end
		return ok
	end

	-- ============================================================
	--  15 Hz Service Snapshot Cache (Removes 1,500+ pcalls/sec from RenderStep!)
	-- ============================================================
	local cachedCamMode = "TPP"
	local cachedIsAds = false
	local cachedIsAimHeld = false
	local cachedWepStats: any = nil
	local cachedWepState: any = nil
	local cachedZoneOutside = false
	local cachedZoneDistM = 0
	local lastServiceSnapAt = 0

	local function refreshServiceSnapshot(now: number)
		if (now - lastServiceSnapAt) < 0.066 then
			return
		end
		lastServiceSnapAt = now
		if type(CameraService) == "table" then
			local okM, m = pcall(CameraService.getMode)
			local okA, a = pcall(CameraService.isADS)
			local okH, h = pcall(CameraService.isAimHeld)
			if okM and type(m) == "string" then cachedCamMode = m end
			if okA then cachedIsAds = a == true end
			if okH then cachedIsAimHeld = h == true end
		end
		if type(WeaponService) == "table" then
			local ok1, s = pcall(WeaponService.getStats)
			local ok2, ws = pcall(WeaponService.getState)
			if ok1 then cachedWepStats = type(s) == "table" and s or nil end
			if ok2 then cachedWepState = type(ws) == "table" and ws or nil end
		end
		if type(ZoneService) == "table" then
			local okO, o = pcall(ZoneService.isOutside)
			local okD, d = pcall(ZoneService.getDistanceOutside)
			if okO then cachedZoneOutside = o == true end
			if okD and type(d) == "number" then cachedZoneDistM = d * METERS_PER_STUD end
		end
	end

	-- ============================================================
	--  Combat Runtime State
	-- ============================================================
	local aimToggleActive = false
	local lockedTargetChar: Model? = nil
	local triggerFiring = false
	local triggerAcquireAt = 0
	local breathHeldByScript = false

	local function stopScriptFire()
		if triggerFiring then
			triggerFiring = false
			if type(InputService) == "table" and type(InputService.trigger) == "function" then
				pcall(InputService.trigger, "Fire", "End")
			end
		end
	end

	local function stopScriptBreath()
		if breathHeldByScript then
			breathHeldByScript = false
			if type(InputService) == "table" and type(InputService.trigger) == "function" then
				pcall(InputService.trigger, "HoldBreath", "End")
			end
		end
	end

	maid:Add(stopScriptFire)
	maid:Add(stopScriptBreath)

	maid:Connect(UserInputService.InputBegan, function(input: InputObject, gpe: boolean)
		if gpe then return end
		local keyEnum = (Enum.KeyCode :: any)[state.aimToggleKey or "Q"]
		if keyEnum and input.KeyCode == keyEnum then
			aimToggleActive = not aimToggleActive
		end
	end)

	local function isAimTriggerHeld(): boolean
		if not state.aimLock then return false end
		local mode = state.aimTriggerMode or "Hold RMB"
		if mode == "Always" then return true end
		if mode == "Toggle Key" then return aimToggleActive end
		if mode == "ADS / Aim" then
			return cachedIsAds or cachedIsAimHeld or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		end
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end

	local function computeBallisticsPointFast(origin: Vector3, part: BasePart, targetVel: Vector3): (Vector3, number)
		local pos = part.Position
		if not state.aimBallistics then return pos, 0 end
		local stats = cachedWepStats
		local wState = cachedWepState
		if not stats or stats.isGun ~= true or type(stats.v0) ~= "number" or stats.v0 < 50 then
			return pos, 0
		end
		local v0 = stats.v0
		local drag = tonumber(stats.drag) or 0
		local leadScale = tonumber(state.aimLeadScale) or 1.0

		local predicted = pos
		local dist = (predicted - origin).Magnitude
		local flightT = 0
		for _ = 1, 3 do
			flightT = math.clamp(ballisticsTimeFor(v0, drag, dist), 0, 2.5)
			predicted = pos + targetVel * (flightT * leadScale)
			dist = (predicted - origin).Magnitude
		end
		flightT = math.clamp(ballisticsTimeFor(v0, drag, dist), 0, 2.5)

		local dropY = 0.5 * DEFAULT_GRAVITY * flightT * flightT
		local zeroMeters = (type(wState) == "table" and tonumber(wState.zeroing)) or 100
		local zeroStuds = zeroMeters * STUDS_PER_METER
		local zeroRad = ballisticsZeroRad(v0, drag, zeroStuds, DEFAULT_GRAVITY)
		local targetDropRad = math.atan2(dropY, math.max(dist, 1))
		local netOffsetY = math.clamp(math.tan(targetDropRad - zeroRad) * dist, -4, 180)
		return predicted + Vector3.new(0, netOffsetY, 0), flightT
	end

	-- ============================================================
	--  Optimized Drawing Pools (Lazy Bones/Tracers + Dirty Flags)
	-- ============================================================
	local fovCircle = maid:AddDrawing("Circle", { Thickness = 1.5, Color = Color3.fromRGB(0, 180, 255), Filled = false, Transparency = 0.85, Visible = false })
	local lockLineDraw = maid:AddDrawing("Line", { Thickness = 1.4, Color = Color3.fromRGB(0, 229, 255), Transparency = 0.85, Visible = false })
	local targetHudBg = maid:AddDrawing("Square", { Filled = true, Color = Color3.fromRGB(10, 14, 24), Transparency = 0.82, Visible = false })
	local targetHudBorder = maid:AddDrawing("Square", { Filled = false, Thickness = 1.4, Color = Color3.fromRGB(0, 229, 255), Transparency = 0.9, Visible = false })
	local targetHudText = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Color = Color3.fromRGB(235, 246, 255), Visible = false })
	local threatBanner = maid:AddDrawing("Text", { Size = 15, Center = true, Outline = true, Color = Color3.fromRGB(255, 65, 80), Visible = false })
	local hitHudText = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Color = Color3.fromRGB(125, 211, 252), Visible = false })
	local zoneBanner = maid:AddDrawing("Text", { Size = 15, Center = true, Outline = true, Color = Color3.fromRGB(255, 196, 0), Visible = false })
	local zoneArrowText = maid:AddDrawing("Text", { Size = 14, Center = true, Outline = true, Color = Color3.fromRGB(0, 229, 255), Visible = false })

	local lastTargetHudStr = ""
	local lastThreatStr = ""
	local lastHitHudStr = ""
	local lastZoneStr = ""
	local lastZoneArrowStr = ""

	local espSlots: { any } = {}
	local function getEspSlot(idx: number): any
		local slot = espSlots[idx]
		if slot then return slot end
		slot = {
			active = false,
			lastName = "",
			lastSub = "",
			corners = {
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
				maid:AddDrawing("Line", { Thickness = 1.7, Visible = false }),
			},
			hpBg = maid:AddDrawing("Line", { Thickness = 3.5, Color = Color3.fromRGB(15, 15, 18), Visible = false }),
			hpFill = maid:AddDrawing("Line", { Thickness = 2.0, Color = Color3.fromRGB(46, 204, 113), Visible = false }),
			nameText = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Visible = false }),
			subText = maid:AddDrawing("Text", { Size = 12, Center = true, Outline = true, Color = Color3.fromRGB(220, 232, 248), Visible = false }),
			-- Lazily allocated ONLY if user turns on Tracers or Skeleton!
			tracer = nil,
			bones = nil,
		}
		espSlots[idx] = slot
		return slot
	end

	local function hideEspSlot(slot: any)
		if not slot.active then return end
		slot.active = false
		for _, ln in ipairs(slot.corners) do setVis(ln, false) end
		setVis(slot.hpBg, false)
		setVis(slot.hpFill, false)
		setVis(slot.nameText, false)
		setVis(slot.subText, false)
		if slot.tracer then setVis(slot.tracer, false) end
		if slot.bones then
			for _, b in ipairs(slot.bones) do setVis(b, false) end
		end
	end

	local worldSlots: { any } = {}
	local function getWorldSlot(idx: number): any
		local slot = worldSlots[idx]
		if slot then return slot end
		slot = {
			active = false,
			lastText = "",
			dot = maid:AddDrawing("Circle", { Radius = 3.2, Filled = true, Transparency = 0.9, Visible = false }),
			label = maid:AddDrawing("Text", { Size = 12, Center = true, Outline = true, Visible = false }),
		}
		worldSlots[idx] = slot
		return slot
	end

	local function hideWorldSlot(slot: any)
		if not slot.active then return end
		slot.active = false
		setVis(slot.dot, false)
		setVis(slot.label, false)
	end

	-- 2D Minimap Radar Drawings
	local radarBg = maid:AddDrawing("Square", { Filled = true, Color = Color3.fromRGB(10, 14, 24), Transparency = 0.78, Visible = false })
	local radarBorder = maid:AddDrawing("Square", { Filled = false, Thickness = 1.5, Color = Color3.fromRGB(0, 229, 255), Transparency = 0.85, Visible = false })
	local radarCrossH = maid:AddDrawing("Line", { Thickness = 1, Color = Color3.fromRGB(55, 75, 105), Transparency = 0.65, Visible = false })
	local radarCrossV = maid:AddDrawing("Line", { Thickness = 1, Color = Color3.fromRGB(55, 75, 105), Transparency = 0.65, Visible = false })
	local radarSelf = maid:AddDrawing("Circle", { Radius = 3.5, Filled = true, Color = Color3.fromRGB(0, 229, 255), Visible = false })
	local radarBlips: { any } = {}
	local function getRadarBlip(idx: number): any
		local b = radarBlips[idx]
		if b then return b end
		b = maid:AddDrawing("Circle", { Radius = 2.8, Filled = true, Visible = false })
		radarBlips[idx] = b
		return b
	end
	local radarVehBlips: { any } = {}
	local function getRadarVehBlip(idx: number): any
		local b = radarVehBlips[idx]
		if b then return b end
		b = maid:AddDrawing("Square", { Size = Vector2.new(4.5, 4.5), Filled = true, Color = Color3.fromRGB(56, 189, 248), Visible = false })
		radarVehBlips[idx] = b
		return b
	end
	local radarZoneLines: { any } = {}
	for i = 1, RADAR_ZONE_SEGMENTS do
		radarZoneLines[i] = maid:AddDrawing("Line", { Thickness = 1.3, Color = Color3.fromRGB(59, 130, 246), Transparency = 0.85, Visible = false })
	end

	-- Highlight Chams manager
	local chamFolder = Instance.new("Folder")
	chamFolder.Name = "NewsoyesDropzoneChams"
	pcall(function()
		local hui = type(gethui) == "function" and gethui() or nil
		chamFolder.Parent = hui or game:GetService("CoreGui")
	end)
	local activeChams: { [Model]: Highlight } = {}
	local function clearAllChams()
		for m, hl in pairs(activeChams) do
			pcall(function() hl:Destroy() end)
			activeChams[m] = nil
		end
	end
	maid:Add(function()
		clearAllChams()
		pcall(function() chamFolder:Destroy() end)
	end)

	local function hideAllCombatVisuals()
		setVis(fovCircle, false)
		setVis(lockLineDraw, false)
		setVis(targetHudBg, false)
		setVis(targetHudBorder, false)
		setVis(targetHudText, false)
		setVis(threatBanner, false)
		setVis(hitHudText, false)
		setVis(zoneBanner, false)
		setVis(zoneArrowText, false)
		setVis(radarBg, false)
		setVis(radarBorder, false)
		setVis(radarCrossH, false)
		setVis(radarCrossV, false)
		setVis(radarSelf, false)
		for i = 1, #espSlots do hideEspSlot(espSlots[i]) end
		for i = 1, #worldSlots do hideWorldSlot(worldSlots[i]) end
		for i = 1, #radarBlips do setVis(radarBlips[i], false) end
		for i = 1, #radarVehBlips do setVis(radarVehBlips[i], false) end
		for i = 1, RADAR_ZONE_SEGMENTS do setVis(radarZoneLines[i], false) end
		if next(activeChams) ~= nil then clearAllChams() end
	end

	-- ============================================================
	--  World Targets & Vehicles Cache (0.55s interval)
	-- ============================================================
	type WorldMarker = { pos: Vector3, text: string, color: Color3, distM: number, priority: number }
	local cachedWorldMarkers: { WorldMarker } = {}
	local cachedVehiclePositions: { { pos: Vector3, occupied: boolean } } = {}

	local function refreshWorldMarkers()
		local markers: { WorldMarker } = {}
		local vehPositions: { { pos: Vector3, occupied: boolean } } = {}
		local cam = Workspace.CurrentCamera
		if not cam or cachedCamMode == "Lobby" then
			cachedWorldMarkers = markers
			cachedVehiclePositions = vehPositions
			return
		end
		local myChar = getMyChar()
		local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
		local refPos = myRoot and myRoot.Position or cam.CFrame.Position

		if state.espCrates then
			if type(SupplyMarkersMod) == "table" and type(SupplyMarkersMod.list) == "function" then
				local ok, list = pcall(SupplyMarkersMod.list)
				if ok and type(list) == "table" then
					for _, m in ipairs(list) do
						local p = typeof(m.pos) == "Vector3" and m.pos or (typeof(m.position) == "Vector3" and m.position or nil)
						if p then
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							table.insert(markers, { pos = p, text = string.format("[AIRDROP] %.0fm", dm), color = Color3.fromRGB(255, 80, 110), distM = dm, priority = 1 })
						end
					end
				end
			end

			local cratesFolder = Workspace:FindFirstChild("Crates")
			if cratesFolder then
				for _, cr in ipairs(cratesFolder:GetChildren()) do
					if cr:IsA("Model") or cr:IsA("BasePart") then
						local okP, cf = pcall(function()
							return cr:IsA("Model") and cr:GetPivot() or (cr :: BasePart).CFrame
						end)
						if okP and cf then
							local p = cf.Position
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							if dm <= 450 then
								local kind = tostring(cr:GetAttribute("ContainerKind") or cr.Name)
								local owner = tostring(cr:GetAttribute("OwnerName") or "")
								local isSupply = string.find(string.lower(kind), "supply") ~= nil or string.find(string.lower(kind), "drop") ~= nil
								local label = isSupply
									and string.format("[SUPPLY] %.0fm", dm)
									or (owner ~= "" and string.format("[CRATE: %s] %.0fm", owner, dm) or string.format("[%s] %.0fm", kind, dm))
								table.insert(markers, {
									pos = p + Vector3.new(0, 2, 0),
									text = label,
									color = isSupply and Color3.fromRGB(255, 70, 95) or Color3.fromRGB(255, 200, 65),
									distM = dm,
									priority = isSupply and 1 or 3,
								})
							end
						end
					end
				end
			end
		end

		if state.espGrenades then
			local projFolder = Workspace:FindFirstChild("Projectiles")
			if projFolder then
				for _, pr in ipairs(projFolder:GetChildren()) do
					local okP, p = pcall(function()
						if pr:IsA("Model") then return pr:GetPivot().Position end
						if pr:IsA("BasePart") then return pr.Position end
						return nil
					end)
					if okP and typeof(p) == "Vector3" then
						local dm = (p - refPos).Magnitude * METERS_PER_STUD
						if dm <= 60 then
							table.insert(markers, { pos = p + Vector3.new(0, 1, 0), text = string.format("[! %s !] %.0fm", pr.Name, dm), color = Color3.fromRGB(255, 50, 50), distM = dm, priority = 0 })
						end
					end
				end
			end
		end

		if state.espVehicles or state.radarShowVehicles then
			local vehFolder = Workspace:FindFirstChild("Vehicles")
			if vehFolder then
				for _, vh in ipairs(vehFolder:GetChildren()) do
					if vh:IsA("Model") and vh:GetAttribute("Destroyed") ~= true then
						local okP, cf = pcall(vh.GetPivot, vh)
						if okP and cf then
							local p = cf.Position
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							local driverName = tostring(vh:GetAttribute("Driver") or "")
							local occupied = driverName ~= ""
							if dm <= 600 then
								table.insert(vehPositions, { pos = p, occupied = occupied })
								if state.espVehicles then
									local dname = tostring(vh:GetAttribute("DisplayName") or vh.Name)
									local fuel = tonumber(vh:GetAttribute("Fuel")) or 0
									local hp = tonumber(vh:GetAttribute("Health")) or 0
									local maxHp = tonumber(vh:GetAttribute("MaxHealth")) or 1
									local hpPct = math.floor(math.clamp(hp / math.max(maxHp, 1), 0, 1) * 100)
									local spd = math.floor(tonumber(vh:GetAttribute("Speed")) or 0)
									local lbl = occupied
										and string.format("[%s | DRV:%s %dkm/h] %.0fm", dname, driverName, spd, dm)
										or string.format("[%s] %d%%HP %d%%F %.0fm", dname, hpPct, math.floor(fuel), dm)
									table.insert(markers, {
										pos = p + Vector3.new(0, 4.2, 0),
										text = lbl,
										color = occupied and Color3.fromRGB(217, 70, 239) or Color3.fromRGB(56, 189, 248),
										distM = dm,
										priority = occupied and 1 or 4,
									})
								end
							end
						end
					end
				end
			end
		end

		if state.espSocks then
			local socksFolder = Workspace:FindFirstChild("ChristmasSocks")
			if socksFolder then
				for _, sk in ipairs(socksFolder:GetChildren()) do
					local okP, p = pcall(function()
						if sk:IsA("BasePart") then return sk.Position end
						if sk:IsA("Model") then return sk:GetPivot().Position end
						return nil
					end)
					if okP and typeof(p) == "Vector3" then
						local dm = (p - refPos).Magnitude * METERS_PER_STUD
						if dm <= 350 then
							table.insert(markers, { pos = p + Vector3.new(0, 1.5, 0), text = string.format("[SOCK] %.0fm", dm), color = Color3.fromRGB(244, 114, 182), distM = dm, priority = 2 })
						end
					end
				end
			end
		end

		if state.espRecall then
			local recFolder = Workspace:FindFirstChild("Recall")
			if recFolder then
				for _, tw in ipairs(recFolder:GetChildren()) do
					if tw:IsA("Model") then
						local okP, cf = pcall(tw.GetPivot, tw)
						if okP and cf then
							local p = cf.Position
							local dm = (p - refPos).Magnitude * METERS_PER_STUD
							local st = tostring(tw:GetAttribute("State") or "Tower")
							table.insert(markers, { pos = p + Vector3.new(0, 12, 0), text = string.format("[RECALL:%s] %.0fm", st, dm), color = Color3.fromRGB(168, 85, 247), distM = dm, priority = 5 })
						end
					end
				end
			end
		end

		if state.espLoot then
			local lootFolder = Workspace:FindFirstChild("Loot")
			if lootFolder then
				local maxLootDist = tonumber(state.espLootMaxDist) or 110
				local tierMode = state.espLootTier or "High-Tier"
				for _, child in ipairs(lootFolder:GetChildren()) do
					local uid = child:GetAttribute("LootUid")
					if type(uid) == "number" then
						local okE, entryL = pcall(function()
							return type(LootService) == "table" and LootService.getEntry(uid) or nil
						end)
						if okE and type(entryL) == "table" and typeof(entryL.pos) == "Vector3" then
							local dm = (entryL.pos - refPos).Magnitude * METERS_PER_STUD
							if dm <= maxLootDist then
								local itemId = tostring(entryL.itemId or child.Name)
								local isWep = entryL.weapon ~= nil
								local cat = "Item"
								local dName = itemId
								if type(ItemConfigMod) == "table" then
									local okC, cVal = pcall(ItemConfigMod.categoryOf, itemId)
									local okD, dVal = pcall(ItemConfigMod.displayName, itemId)
									if okC and type(cVal) == "string" then cat = cVal end
									if okD and type(dVal) == "string" then dName = dVal end
								end
								if isWep then cat = "Weapon" end

								local include = false
								if tierMode == "All" then include = true
								elseif tierMode == "Weapons + Gear" then include = isWep or cat == "Helmet" or cat == "Vest" or cat == "Backpack"
								elseif tierMode == "Meds + Armor" then include = cat == "Heal" or cat == "Boost" or cat == "Helmet" or cat == "Vest" or cat == "Backpack"
								else include = isHighTierItem(itemId, cat, isWep) end

								if include then
									local col = Color3.fromRGB(250, 204, 21)
									if isWep then col = Color3.fromRGB(251, 146, 60)
									elseif cat == "Heal" or cat == "Boost" then col = Color3.fromRGB(74, 222, 128)
									elseif cat == "Helmet" or cat == "Vest" or cat == "Backpack" then col = Color3.fromRGB(96, 165, 250)
									elseif cat == "Attachment" then col = Color3.fromRGB(192, 132, 252) end
									table.insert(markers, {
										pos = entryL.pos + Vector3.new(0, 1.0, 0),
										text = string.format("%s (%.0fm)", dName, dm),
										color = col,
										distM = dm,
										priority = isWep and 3 or 6,
									})
								end
							end
						end
					end
				end
			end
		end

		table.sort(markers, function(a, b)
			if a.priority ~= b.priority then return a.priority < b.priority end
			return a.distM < b.distM
		end)
		cachedWorldMarkers = markers
		cachedVehiclePositions = vehPositions
	end

	-- ============================================================
	--  Main Render Loop: Full-FPS Aim Lock + Throttled ESP/Radar (Zero Lag!)
	-- ============================================================
	local wasHiddenForNonCombat = false
	local lastVisualTickAt = 0
	local lastThreatTickAt = 0
	local lastAimingAtMeName: string? = nil
	local lastAimingAtMeDist = math.huge
	local lastNearEnemyName: string? = nil
	local lastNearEnemyDist = math.huge
	local lastNearEnemyDir = ""
	local fpsSmooth = 60

	local function getVisualInterval(): number
		local mode = state.perfMode or "Balanced (60 Hz)"
		if mode == "Eco (30 Hz)" then return 1 / 30 end
		if mode == "Ultra (Max FPS)" then return 0 end
		return 1 / 60
	end

	local function renderStep(dt: number)
		local now = os.clock()
		if dt > 0.0005 and dt < 0.5 then
			fpsSmooth = fpsSmooth * 0.9 + (1 / dt) * 0.1
		end
		refreshServiceSnapshot(now)

		local cam = Workspace.CurrentCamera
		if not cam then return end

		local myChar = getMyChar()
		local inCombatView = (cachedCamMode ~= "Lobby" and cachedCamMode ~= "Spectate" and cachedCamMode ~= "Deploy")
			and (myChar == nil or myChar:GetAttribute("Deploy") == nil)

		-- Ultra-fast early exit when in Lobby / Spectate / Parachute (< 0.02ms!)
		if not inCombatView then
			stopScriptFire()
			stopScriptBreath()
			lockedTargetChar = nil
			if not wasHiddenForNonCombat then
				wasHiddenForNonCombat = true
				hideAllCombatVisuals()
			end
			return
		end
		wasHiddenForNonCombat = false

		local palette = ESP_PALETTES[state.espPalette or "Snow Contrast"] or ESP_PALETTES["Snow Contrast"]
		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
		local myPos = myRoot and myRoot.Position or cam.CFrame.Position
		local myTeamId = getMyTeamId()

		-- Auto Hold Breath while ADS
		if state.autoHoldBreath and cachedIsAds then
			if not breathHeldByScript and type(InputService) == "table" and type(InputService.trigger) == "function" then
				breathHeldByScript = true
				pcall(InputService.trigger, "HoldBreath", "Begin")
			end
		elseif breathHeldByScript then
			stopScriptBreath()
		end

		-- No Zone Blur
		if state.noZoneBlur then
			local zb = Lighting:FindFirstChild("ZoneBlur")
			if zb and zb:IsA("BlurEffect") and zb.Enabled then
				zb.Enabled = false
			end
		end

		local liveFolder = Workspace:FindFirstChild("Live")
		local aimActive = isAimTriggerHeld()
			and (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
		local doVisuals = (now - lastVisualTickAt) >= getVisualInterval()
		if doVisuals then
			lastVisualTickAt = now
		end
		local doThreat = state.threatWarning and ((now - lastThreatTickAt) >= 0.10)
		if doThreat then
			lastThreatTickAt = now
			lastAimingAtMeName = nil
			lastAimingAtMeDist = math.huge
			lastNearEnemyName = nil
			lastNearEnemyDist = math.huge
			lastNearEnemyDir = ""
		end

		-- Only scan Live folder if Aim, Triggerbot, Visuals, or Threat needs it this frame!
		local needScan = aimActive or state.triggerbot or doVisuals or doThreat
		if not needScan then
			return
		end

		local aimOrigin = cam.CFrame.Position
		if aimActive and type(CameraService) == "table" and type(CameraService.getAimFrom) == "function" then
			local okO, af = pcall(CameraService.getAimFrom)
			if okO and typeof(af) == "Vector3" then aimOrigin = af end
		end

		local fovRadius = tonumber(state.aimFov) or 185
		local aimMaxDistM = tonumber(state.aimMaxDist) or 480
		local espMaxDistM = tonumber(state.espMaxDist) or 500
		local maxEspRender = math.clamp(math.floor(tonumber(state.espMaxTargets) or 24), 4, MAX_ESP_SLOTS)

		local camLookFlat = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if camLookFlat.Magnitude < 0.001 then camLookFlat = Vector3.new(0, 0, -1) else camLookFlat = camLookFlat.Unit end
		local camRightFlat = Vector3.new(-camLookFlat.Z, 0, camLookFlat.X)

		local bestTargetChar: Model? = nil
		local bestTargetPart: BasePart? = nil
		local bestTargetHum: Humanoid? = nil
		local bestTargetVel = Vector3.zero
		local bestTargetDistM = 0
		local bestTargetInVeh = false
		local bestTargetIsDriver = false
		local bestTargetSpdKmh = 0
		local bestTargetScore = math.huge

		local stickyStillValid = false
		local stickyPart: BasePart? = nil
		local stickyHum: Humanoid? = nil
		local stickyVel = Vector3.zero
		local stickyDistM = 0
		local stickyInVeh = false
		local stickyIsDriver = false
		local stickySpdKmh = 0

		local triggerCandidate = false
		local proxLimitM = tonumber(state.threatProximityDist) or 35

		local espRenderQueue: { any } = {}
		local chamCandidates: { { char: Model, distM: number, col: Color3 } } = {}

		local showRadar = doVisuals and state.radarEnabled and liveFolder ~= nil
		local rSize = tonumber(state.radarSize) or 155
		local rRangeM = tonumber(state.radarRange) or 250
		local rPosX = 18
		local rPosY = vp.Y - rSize - 22
		local rCenterX = rPosX + rSize * 0.5
		local rCenterY = rPosY + rSize * 0.5
		local halfR = (rSize * 0.5) - 4
		local radarUsed = 0

		if liveFolder then
			for _, char in ipairs(liveFolder:GetChildren()) do
				if char:IsA("Model") and char ~= myChar then
					local alive, hum, root = isAliveChar(char)
					if alive and hum and root then
						local teammate = isSameTeam(char, myTeamId)
						local isBot = char:GetAttribute("IsBot") == true
						local isKnocked = char:GetAttribute("Knocked") == true
						local deployState = char:GetAttribute("Deploy")
						local isPara = (deployState == "Parachute" or deployState == "FreeFall")
						local inVeh, isDriver, targetVel, spdKmh = getCharVehicleInfoFast(char, root)

						local distM = (root.Position - myPos).Magnitude * METERS_PER_STUD

						-- 10 Hz Threat Warning Scan
						if doThreat and not teammate and not isKnocked then
							if distM <= proxLimitM and distM < lastNearEnemyDist then
								lastNearEnemyDist = distM
								lastNearEnemyName = tostring(char:GetAttribute("DisplayName") or char.Name)
								lastNearEnemyDir = cardinalDir(root.Position - myPos, camLookFlat, camRightFlat)
							end
							if distM <= 180 and distM < lastAimingAtMeDist then
								local eHead = char:FindFirstChild("Head") :: BasePart?
								if eHead then
									local toMe = myPos - eHead.Position
									if toMe.Magnitude > 2 then
										local dot = eHead.CFrame.LookVector:Dot(toMe.Unit)
										if dot > 0.968 and (char:GetAttribute("ADS") == true or char:GetAttribute("Aiming") == true or dot > 0.985) then
											if hasLineOfSightCached(char, eHead.Position, myPos + Vector3.new(0, 1.5, 0), inVeh, now) then
												lastAimingAtMeDist = distM
												lastAimingAtMeName = tostring(char:GetAttribute("DisplayName") or char.Name)
											end
										end
									end
								end
							end
						end

						-- 2D Radar Entity Blip (only on visual cadence)
						if showRadar and radarUsed < MAX_ESP_SLOTS and distM <= rRangeM then
							if (teammate and state.espShowTeammates) or (not teammate and ((isBot and state.espShowBots) or (not isBot and state.espShowPlayers))) then
								local delta = root.Position - myPos
								local fwd = delta:Dot(camLookFlat) * METERS_PER_STUD
								local rgt = delta:Dot(camRightFlat) * METERS_PER_STUD
								radarUsed += 1
								local blip = getRadarBlip(radarUsed)
								if blip then
									blip.Position = Vector2.new(rCenterX + math.clamp(rgt / rRangeM, -1, 1) * halfR, rCenterY - math.clamp(fwd / rRangeM, -1, 1) * halfR)
									blip.Color = teammate and palette.team
										or (inVeh and palette.driver
										or (isKnocked and palette.knocked
										or (isBot and palette.bot or palette.player)))
									setVis(blip, true)
								end
							end
						end

						-- Full-FPS Aim Lock Target Selection
						if aimActive and not teammate and distM <= aimMaxDistM then
							local allowAim = ((isBot and state.aimTargetBots) or (not isBot and state.aimTargetPlayers))
								and (not (state.aimIgnoreKnocked and isKnocked))
								and (not (state.aimIgnoreParachute and isPara))
							if inVeh then
								if not state.aimLockVehicles then allowAim = false
								elseif state.aimDriversOnlyInVeh and not isDriver then allowAim = false end
							end
							if allowAim then
								local part = getAimPartOf(char, cam, state.aimPart or "Head")
								if part then
									local sp, onScr = cam:WorldToViewportPoint(part.Position)
									if onScr and sp.Z > 0 then
										local screenDist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
										local effectiveFov = (state.aimSticky and char == lockedTargetChar) and (fovRadius * 1.40) or fovRadius
										if screenDist <= effectiveFov then
											local visibleOk = (not state.aimVisCheck) or hasLineOfSightCached(char, aimOrigin, part.Position, inVeh and state.aimLockVehicles, now)
											if visibleOk then
												if state.aimSticky and char == lockedTargetChar then
													stickyStillValid = true
													stickyPart = part
													stickyHum = hum
													stickyVel = targetVel
													stickyDistM = distM
													stickyInVeh = inVeh
													stickyIsDriver = isDriver
													stickySpdKmh = spdKmh
												end
												local score = screenDist
												if state.aimPrioritizeDrivers and inVeh then
													score = score * (isDriver and 0.35 or 0.60)
												end
												if score < bestTargetScore then
													bestTargetScore = score
													bestTargetChar = char
													bestTargetPart = part
													bestTargetHum = hum
													bestTargetVel = targetVel
													bestTargetDistM = distM
													bestTargetInVeh = inVeh
													bestTargetIsDriver = isDriver
													bestTargetSpdKmh = spdKmh
												end
											end
										end
									end
								end
							end
						end

						-- Triggerbot Crosshair Check
						if (state.triggerbot and not state.autoFireOnLock) and not teammate and distM <= (tonumber(state.triggerMaxDist) or 180) then
							local allowTrig = ((isBot and state.aimTargetBots) or (not isBot and state.aimTargetPlayers))
								and (not (state.aimIgnoreKnocked and isKnocked))
								and (not inVeh or state.aimLockVehicles)
							if allowTrig then
								local head = char:FindFirstChild("Head") :: BasePart?
								local torso = (char:FindFirstChild("Torso") or root) :: BasePart?
								for _, checkPart in ipairs({ head, torso }) do
									if checkPart then
										local sp, onScr = cam:WorldToViewportPoint(checkPart.Position)
										if onScr and sp.Z > 0 then
											local pxTol = math.clamp(950 / math.max(sp.Z, 8), 7, 36)
											if (Vector2.new(sp.X, sp.Y) - center).Magnitude <= pxTol then
												if hasLineOfSightCached(char, aimOrigin, checkPart.Position, inVeh and state.aimLockVehicles, now) then
													triggerCandidate = true
													break
												end
											end
										end
									end
								end
							end
						end

						-- Queue nearest enemies for ESP rendering (only on visual cadence!)
						if doVisuals and state.espEnabled and distM <= espMaxDistM then
							local showEnt = (teammate and state.espShowTeammates)
								or (not teammate and ((isBot and state.espShowBots) or (not isBot and state.espShowPlayers)))
							if showEnt then
								local mainColor = teammate and palette.team
									or (char == lockedTargetChar and palette.lock
									or (inVeh and palette.driver
									or (isKnocked and palette.knocked
									or (isBot and palette.bot or palette.player))))
								if state.espChams then
									table.insert(chamCandidates, { char = char, distM = distM, col = mainColor })
								end
								table.insert(espRenderQueue, {
									char = char, hum = hum, root = root, distM = distM,
									teammate = teammate, isBot = isBot, isKnocked = isKnocked, isPara = isPara,
									inVeh = inVeh, isDriver = isDriver, spdKmh = spdKmh, col = mainColor,
								})
							end
						end
					end
				end
			end
		end

		-- Sticky Target Resolution & Full-FPS Native Camera Aim Lock
		if aimActive then
			if stickyStillValid and stickyPart and stickyHum then
				bestTargetChar = lockedTargetChar
				bestTargetPart = stickyPart
				bestTargetHum = stickyHum
				bestTargetVel = stickyVel
				bestTargetDistM = stickyDistM
				bestTargetInVeh = stickyInVeh
				bestTargetIsDriver = stickyIsDriver
				bestTargetSpdKmh = stickySpdKmh
			else
				lockedTargetChar = bestTargetChar
			end
		else
			lockedTargetChar = nil
		end

		local lockedFlightMs = 0
		local aimScreenPos: Vector2? = nil
		if aimActive and bestTargetChar and bestTargetPart and type(CameraService) == "table" and type(CameraService.setViewAngles) == "function" then
			local aimPt, flightT = computeBallisticsPointFast(aimOrigin, bestTargetPart, bestTargetVel)
			lockedFlightMs = math.floor(flightT * 1000)
			if state.lockLine then
				local spAim, onAim = cam:WorldToViewportPoint(aimPt)
				if onAim and spAim.Z > 0 then aimScreenPos = Vector2.new(spAim.X, spAim.Y) end
			end
			local dir = aimPt - aimOrigin
			if dir.Magnitude > 0.1 then
				local targetYaw, targetPitch = dirToYawPitch(dir)
				local okY, curYaw = pcall(CameraService.getYaw)
				local okP, curPitch = pcall(CameraService.getPitch)
				if okY and okP and type(curYaw) == "number" and type(curPitch) == "number" then
					local smooth = math.clamp(tonumber(state.aimSmooth) or 0.32, 0.05, 1.0)
					local alpha = smooth >= 0.98 and 1.0 or math.clamp(1 - math.exp(-smooth * 32 * math.max(dt, 0.001)), 0.02, 1.0)
					local newYaw = (curYaw + angleDeltaDeg(targetYaw, curYaw) * alpha) % 360
					local newPitch = math.clamp(curPitch + (targetPitch - curPitch) * alpha, -85, 85)
					pcall(CameraService.setViewAngles, newYaw, newPitch)
				end
			end
		end

		-- Auto-Fire / Triggerbot
		local shouldFireNow = (state.autoFireOnLock and aimActive and bestTargetChar ~= nil) or (state.triggerbot and triggerCandidate)
		if shouldFireNow then
			if triggerAcquireAt == 0 then triggerAcquireAt = now end
			local delaySec = math.clamp(tonumber(state.triggerDelayMs) or 35, 0, 300) / 1000
			if (now - triggerAcquireAt) >= delaySec then
				if not triggerFiring and type(InputService) == "table" and type(InputService.trigger) == "function" then
					triggerFiring = true
					pcall(InputService.trigger, "Fire", "Begin")
				end
			end
		else
			triggerAcquireAt = 0
			stopScriptFire()
		end

		-- Lock Line updates every frame while locked
		if lockLineDraw then
			if state.lockLine and aimScreenPos and lockedTargetChar then
				lockLineDraw.From = center
				lockLineDraw.To = aimScreenPos
				lockLineDraw.Color = palette.lock
				setVis(lockLineDraw, true)
			else
				setVis(lockLineDraw, false)
			end
		end

		-- Everything below runs on visual cadence (60Hz Balanced / 30Hz Eco / Ultra)!
		if not doVisuals then
			return
		end

		-- FOV Circle
		if fovCircle then
			local showFov = state.aimLock and state.showFovCircle
			setVis(fovCircle, showFov)
			if showFov then
				fovCircle.Position = center
				fovCircle.Radius = fovRadius
				fovCircle.Color = lockedTargetChar and palette.lock or palette.fov
			end
		end

		-- Sort ESP queue by distance so nearest threats ALWAYS render first!
		if #espRenderQueue > maxEspRender then
			table.sort(espRenderQueue, function(a, b) return a.distM < b.distM end)
		end

		local espUsed = 0
		for _, item in ipairs(espRenderQueue) do
			if espUsed >= maxEspRender then break end
			local char = item.char
			local hum = item.hum
			local root = item.root
			local head = char:FindFirstChild("Head") :: BasePart?
			local topWorld = (head and head.Position or (root.Position + Vector3.new(0, 1.5, 0))) + Vector3.new(0, 0.9, 0)
			local botWorld = root.Position - Vector3.new(0, item.inVeh and 2.1 or 3.0, 0)
			local topSp, topOn = cam:WorldToViewportPoint(topWorld)
			local botSp, botOn = cam:WorldToViewportPoint(botWorld)
			if (topOn or botOn) and topSp.Z > 0 and botSp.Z > 0 then
				espUsed += 1
				local slot = getEspSlot(espUsed)
				slot.active = true
				local boxH = math.max(math.abs(botSp.Y - topSp.Y), 10)
				local boxW = boxH * 0.56
				local cx = (topSp.X + botSp.X) * 0.5
				local x1 = cx - boxW * 0.5
				local x2 = cx + boxW * 0.5
				local y1 = math.min(topSp.Y, botSp.Y)
				local y2 = y1 + boxH
				local mainColor = item.col

				if state.espBoxes then
					local cLen = math.clamp(boxW * 0.28, 4, 16)
					local cs = slot.corners
					if cs[1] then
						cs[1].From = Vector2.new(x1, y1); cs[1].To = Vector2.new(x1 + cLen, y1)
						cs[2].From = Vector2.new(x1, y1); cs[2].To = Vector2.new(x1, y1 + cLen)
						cs[3].From = Vector2.new(x2, y1); cs[3].To = Vector2.new(x2 - cLen, y1)
						cs[4].From = Vector2.new(x2, y1); cs[4].To = Vector2.new(x2, y1 + cLen)
						cs[5].From = Vector2.new(x1, y2); cs[5].To = Vector2.new(x1 + cLen, y2)
						cs[6].From = Vector2.new(x1, y2); cs[6].To = Vector2.new(x1, y2 - cLen)
						cs[7].From = Vector2.new(x2, y2); cs[7].To = Vector2.new(x2 - cLen, y2)
						cs[8].From = Vector2.new(x2, y2); cs[8].To = Vector2.new(x2, y2 - cLen)
						for _, ln in ipairs(cs) do
							if ln then ln.Color = mainColor; setVis(ln, true) end
						end
					end
				else
					for _, ln in ipairs(slot.corners) do setVis(ln, false) end
				end

				if state.espHealth and slot.hpBg and slot.hpFill then
					local hpFrac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
					local barX = x1 - 5
					slot.hpBg.From = Vector2.new(barX, y1)
					slot.hpBg.To = Vector2.new(barX, y2)
					setVis(slot.hpBg, true)
					slot.hpFill.From = Vector2.new(barX, y2)
					slot.hpFill.To = Vector2.new(barX, y2 - boxH * hpFrac)
					slot.hpFill.Color = Color3.fromRGB(math.floor(255 * (1 - hpFrac)), math.floor(235 * hpFrac), 70)
					setVis(slot.hpFill, true)
				else
					setVis(slot.hpBg, false)
					setVis(slot.hpFill, false)
				end

				if state.espTracers and not item.teammate then
					if not slot.tracer then
						slot.tracer = maid:AddDrawing("Line", { Thickness = 1.2, Transparency = 0.75, Visible = false })
					end
					if slot.tracer then
						slot.tracer.From = Vector2.new(center.X, vp.Y)
						slot.tracer.To = Vector2.new(cx, y2)
						slot.tracer.Color = mainColor
						setVis(slot.tracer, true)
					end
				elseif slot.tracer then
					setVis(slot.tracer, false)
				end

				if state.espNames and slot.nameText then
					local dName = tostring(char:GetAttribute("DisplayName") or char.Name)
					local tag = item.teammate and "[TEAM] " or (item.isBot and "[BOT] " or "")
					if item.inVeh then
						tag = tag .. (item.isDriver and string.format("[DRV %dkm/h] ", math.floor(item.spdKmh)) or string.format("[CAR %dkm/h] ", math.floor(item.spdKmh)))
					elseif item.isKnocked then tag = tag .. "[DOWN] "
					elseif item.isPara then tag = tag .. "[AIR] " end
					local newName = string.format("%s%s  %.0fm", tag, dName, item.distM)
					if newName ~= slot.lastName then
						slot.lastName = newName
						slot.nameText.Text = newName
					end
					slot.nameText.Position = Vector2.new(cx, y1 - 15)
					slot.nameText.Color = mainColor
					setVis(slot.nameText, true)
				else
					setVis(slot.nameText, false)
				end

				if state.espWeaponGear and slot.subText then
					local gun = tostring(char:GetAttribute("Equipped") or "")
					local hLv = tonumber(char:GetAttribute("HelmetLevel")) or 0
					local vLv = tonumber(char:GetAttribute("VestLevel")) or 0
					local newSub = ""
					if gun ~= "" and (hLv > 0 or vLv > 0) then
						newSub = string.format("%s | H%d/V%d", gun, hLv, vLv)
					elseif gun ~= "" then
						newSub = gun
					elseif hLv > 0 or vLv > 0 then
						newSub = string.format("H%d/V%d", hLv, vLv)
					end
					if newSub ~= "" then
						if newSub ~= slot.lastSub then
							slot.lastSub = newSub
							slot.subText.Text = newSub
						end
						slot.subText.Position = Vector2.new(cx, y2 + 2)
						setVis(slot.subText, true)
					else
						setVis(slot.subText, false)
					end
				else
					setVis(slot.subText, false)
				end

				if state.espSkeleton then
					if not slot.bones then
						slot.bones = {
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
							maid:AddDrawing("Line", { Thickness = 1.3, Visible = false }),
						}
					end
					local torso = (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")) :: BasePart?
					local lArm = (char:FindFirstChild("Left Arm") or char:FindFirstChild("LeftUpperArm")) :: BasePart?
					local rArm = (char:FindFirstChild("Right Arm") or char:FindFirstChild("RightUpperArm")) :: BasePart?
					local lLeg = (char:FindFirstChild("Left Leg") or char:FindFirstChild("LeftUpperLeg")) :: BasePart?
					local rLeg = (char:FindFirstChild("Right Leg") or char:FindFirstChild("RightUpperLeg")) :: BasePart?
					local pairsList = { { head, torso }, { torso, lArm }, { torso, rArm }, { torso, lLeg }, { torso, rLeg } }
					for bi, bp in ipairs(pairsList) do
						local ln = slot.bones[bi]
						if ln and bp[1] and bp[2] then
							local p1, on1 = cam:WorldToViewportPoint(bp[1].Position)
							local p2, on2 = cam:WorldToViewportPoint(bp[2].Position)
							if (on1 or on2) and p1.Z > 0 and p2.Z > 0 then
								ln.From = Vector2.new(p1.X, p1.Y)
								ln.To = Vector2.new(p2.X, p2.Y)
								ln.Color = mainColor
								setVis(ln, true)
							else
								setVis(ln, false)
							end
						else
							setVis(ln, false)
						end
					end
				elseif slot.bones then
					for _, ln in ipairs(slot.bones) do setVis(ln, false) end
				end
			end
		end

		for i = espUsed + 1, #espSlots do hideEspSlot(espSlots[i]) end
		for i = radarUsed + 1, #radarBlips do setVis(radarBlips[i], false) end

		-- Radar Frame, Safe Zone Ring & Vehicles
		setVis(radarBg, showRadar)
		setVis(radarBorder, showRadar)
		setVis(radarCrossH, showRadar)
		setVis(radarCrossV, showRadar)
		setVis(radarSelf, showRadar)
		if showRadar then
			radarBg.Position = Vector2.new(rPosX, rPosY)
			radarBg.Size = Vector2.new(rSize, rSize)
			radarBorder.Position = Vector2.new(rPosX, rPosY)
			radarBorder.Size = Vector2.new(rSize, rSize)
			radarBorder.Color = palette.fov
			radarCrossH.From = Vector2.new(rPosX, rCenterY)
			radarCrossH.To = Vector2.new(rPosX + rSize, rCenterY)
			radarCrossV.From = Vector2.new(rCenterX, rPosY)
			radarCrossV.To = Vector2.new(rCenterX, rPosY + rSize)
			radarSelf.Position = Vector2.new(rCenterX, rCenterY)
			radarSelf.Color = palette.fov
		end

		local zoneRingDrawn = false
		if showRadar and state.radarShowZone then
			local matchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")
			if matchInfo then
				local zR = tonumber(matchInfo:GetAttribute("ZoneR")) or 0
				local zCX = tonumber(matchInfo:GetAttribute("ZoneCX")) or 0
				local zCZ = tonumber(matchInfo:GetAttribute("ZoneCZ")) or 0
				if zR > 10 then
					zoneRingDrawn = true
					local stepAng = (math.pi * 2) / RADAR_ZONE_SEGMENTS
					local function toRadarPt(wx: number, wz: number): (number, number, boolean)
						local dx = wx - myPos.X
						local dz = wz - myPos.Z
						local fwd = (dx * camLookFlat.X + dz * camLookFlat.Z) * METERS_PER_STUD
						local rgt = (dx * camRightFlat.X + dz * camRightFlat.Z) * METERS_PER_STUD
						local nx = rgt / rRangeM
						local ny = -fwd / rRangeM
						return rCenterX + math.clamp(nx, -1, 1) * halfR, rCenterY + math.clamp(ny, -1, 1) * halfR, (math.abs(nx) <= 1.05 and math.abs(ny) <= 1.05)
					end
					for i = 1, RADAR_ZONE_SEGMENTS do
						local a1 = (i - 1) * stepAng
						local a2 = i * stepAng
						local rx1, ry1, in1 = toRadarPt(zCX + math.cos(a1) * zR, zCZ + math.sin(a1) * zR)
						local rx2, ry2, in2 = toRadarPt(zCX + math.cos(a2) * zR, zCZ + math.sin(a2) * zR)
						local ln = radarZoneLines[i]
						if ln then
							if in1 or in2 then
								ln.From = Vector2.new(rx1, ry1)
								ln.To = Vector2.new(rx2, ry2)
								setVis(ln, true)
							else
								setVis(ln, false)
							end
						end
					end
				end
			end
		end
		if not zoneRingDrawn then
			for i = 1, RADAR_ZONE_SEGMENTS do setVis(radarZoneLines[i], false) end
		end

		local radarVehUsed = 0
		if showRadar and state.radarShowVehicles then
			for _, vpEntry in ipairs(cachedVehiclePositions) do
				if radarVehUsed >= 18 then break end
				local delta = vpEntry.pos - myPos
				if (delta.Magnitude * METERS_PER_STUD) <= rRangeM then
					local fwd = delta:Dot(camLookFlat) * METERS_PER_STUD
					local rgt = delta:Dot(camRightFlat) * METERS_PER_STUD
					radarVehUsed += 1
					local vb = getRadarVehBlip(radarVehUsed)
					if vb then
						vb.Position = Vector2.new(rCenterX + math.clamp(rgt / rRangeM, -1, 1) * halfR - 2, rCenterY - math.clamp(fwd / rRangeM, -1, 1) * halfR - 2)
						vb.Color = vpEntry.occupied and palette.driver or Color3.fromRGB(56, 189, 248)
						setVis(vb, true)
					end
				end
			end
		end
		for i = radarVehUsed + 1, #radarVehBlips do setVis(radarVehBlips[i], false) end

		-- Highlight Chams (ensureIdentity only when creating/destroying CoreGui instances!)
		if state.espEnabled and state.espChams then
			if #chamCandidates > MAX_CHAM_HIGHLIGHTS then
				table.sort(chamCandidates, function(a, b) return a.distM < b.distM end)
			end
			local keepMap: { [Model]: boolean } = {}
			local limit = math.min(#chamCandidates, MAX_CHAM_HIGHLIGHTS)
			for i = 1, limit do
				local c = chamCandidates[i]
				keepMap[c.char] = true
				local hl = activeChams[c.char]
				if not hl or not hl.Parent then
					ensureIdentity()
					hl = Instance.new("Highlight")
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.FillTransparency = 0.65
					hl.OutlineTransparency = 0.1
					hl.Adornee = c.char
					hl.Parent = chamFolder
					activeChams[c.char] = hl
				end
				hl.FillColor = c.col
				hl.OutlineColor = c.col
			end
			for m, hl in pairs(activeChams) do
				if not keepMap[m] or not m.Parent then
					pcall(function() hl:Destroy() end)
					activeChams[m] = nil
				end
			end
		elseif next(activeChams) ~= nil then
			clearAllChams()
		end

		-- Target Lock HUD Card
		if targetHudBg and targetHudBorder and targetHudText then
			if state.targetHud and lockedTargetChar and bestTargetHum then
				local tName = tostring(lockedTargetChar:GetAttribute("DisplayName") or lockedTargetChar.Name)
				local tHp = math.floor(bestTargetHum.Health)
				local tMaxHp = math.max(1, math.floor(bestTargetHum.MaxHealth))
				local hLv = tonumber(lockedTargetChar:GetAttribute("HelmetLevel")) or 0
				local vLv = tonumber(lockedTargetChar:GetAttribute("VestLevel")) or 0
				local vehBadge = bestTargetInVeh
					and (bestTargetIsDriver and string.format(" [DRV %dkm/h]", math.floor(bestTargetSpdKmh)) or string.format(" [CAR %dkm/h]", math.floor(bestTargetSpdKmh)))
					or ""
				local txt = string.format("LOCK: %s%s | HP %d/%d | %.0fm | Lead %dms | H%d/V%d", tName, vehBadge, tHp, tMaxHp, bestTargetDistM, lockedFlightMs, hLv, vLv)
				if txt ~= lastTargetHudStr then
					lastTargetHudStr = txt
					targetHudText.Text = txt
				end
				local boxW = math.clamp(#txt * 7.2 + 24, 240, 560)
				local bx = center.X - boxW * 0.5
				local by = vp.Y - 96
				targetHudBg.Position = Vector2.new(bx, by)
				targetHudBg.Size = Vector2.new(boxW, 26)
				setVis(targetHudBg, true)
				targetHudBorder.Position = Vector2.new(bx, by)
				targetHudBorder.Size = Vector2.new(boxW, 26)
				targetHudBorder.Color = bestTargetInVeh and palette.driver or palette.lock
				setVis(targetHudBorder, true)
				targetHudText.Position = Vector2.new(center.X, by + 6)
				setVis(targetHudText, true)
			else
				setVis(targetHudBg, false)
				setVis(targetHudBorder, false)
				setVis(targetHudText, false)
			end
		end

		-- Threat Banner
		if threatBanner then
			if state.threatWarning and (lastAimingAtMeName or lastNearEnemyName) then
				local txt = lastAimingAtMeName
					and string.format("!! AIMING AT YOU: %s (%.0fm) !!", lastAimingAtMeName, lastAimingAtMeDist)
					or string.format("NEARBY ENEMY: %s (%.0fm %s)", tostring(lastNearEnemyName), lastNearEnemyDist, lastNearEnemyDir)
				if txt ~= lastThreatStr then
					lastThreatStr = txt
					threatBanner.Text = txt
				end
				threatBanner.Color = lastAimingAtMeName and Color3.fromRGB(255, 55, 75) or Color3.fromRGB(251, 146, 60)
				threatBanner.Position = Vector2.new(center.X, 48)
				setVis(threatBanner, true)
			else
				setVis(threatBanner, false)
			end
		end

		-- Hit / Headshot / Damage Counter HUD
		if hitHudText then
			local dmgNow = math.floor(tonumber(LocalPlayer:GetAttribute("Damage")) or 0)
			if state.hitCounterHud and (sessionHits > 0 or dmgNow > 0) then
				local killsNow = tonumber(LocalPlayer:GetAttribute("Kills")) or 0
				local recent = (now - lastHitAt) < 2.2 and (" | " .. lastHitText) or ""
				local txt = string.format("HITS: %d | HS: %d | DMG: %d | KILLS: %d%s", sessionHits, sessionHeadshots, dmgNow, killsNow, recent)
				if txt ~= lastHitHudStr then
					lastHitHudStr = txt
					hitHudText.Text = txt
				end
				hitHudText.Position = Vector2.new(center.X, vp.Y - 62)
				hitHudText.Color = (now - lastHitAt) < 0.7 and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(148, 226, 255)
				setVis(hitHudText, true)
			else
				setVis(hitHudText, false)
			end
		end

		-- World Markers Rendering
		local wUsed = 0
		for _, mk in ipairs(cachedWorldMarkers) do
			if wUsed >= MAX_WORLD_SLOTS then break end
			local sp, onScr = cam:WorldToViewportPoint(mk.pos)
			if onScr and sp.Z > 0 then
				wUsed += 1
				local ws = getWorldSlot(wUsed)
				ws.active = true
				if ws.dot then
					ws.dot.Position = Vector2.new(sp.X, sp.Y)
					ws.dot.Color = mk.color
					setVis(ws.dot, true)
				end
				if ws.label then
					if mk.text ~= ws.lastText then
						ws.lastText = mk.text
						ws.label.Text = mk.text
					end
					ws.label.Position = Vector2.new(sp.X, sp.Y - 14)
					ws.label.Color = mk.color
					setVis(ws.label, true)
				end
			end
		end
		for i = wUsed + 1, #worldSlots do hideWorldSlot(worldSlots[i]) end

		-- Safe Zone & Red Barrage Alerts
		if state.espZoneInfo then
			local matchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")
			if matchInfo then
				local bR = tonumber(matchInfo:GetAttribute("BarrageR")) or -1
				local inBarrage = false
				if bR > 0 then
					local bCX = tonumber(matchInfo:GetAttribute("BarrageCX")) or 0
					local bCZ = tonumber(matchInfo:GetAttribute("BarrageCZ")) or 0
					inBarrage = Vector2.new(myPos.X - bCX, myPos.Z - bCZ).Magnitude <= (bR + 40)
				end

				if inBarrage then
					local zTxt = "!! RED BARRAGE ARTILLERY ZONE - TAKE COVER !!"
					if zTxt ~= lastZoneStr then lastZoneStr = zTxt; zoneBanner.Text = zTxt end
					zoneBanner.Color = Color3.fromRGB(255, 65, 65)
					zoneBanner.Position = Vector2.new(center.X, 74)
					setVis(zoneBanner, true)
				elseif cachedZoneOutside then
					local zTxt = string.format("OUTSIDE SAFE ZONE (%.0fm) - HEAD TO SAFE CENTER", cachedZoneDistM)
					if zTxt ~= lastZoneStr then lastZoneStr = zTxt; zoneBanner.Text = zTxt end
					zoneBanner.Color = Color3.fromRGB(255, 196, 0)
					zoneBanner.Position = Vector2.new(center.X, 74)
					setVis(zoneBanner, true)
				else
					setVis(zoneBanner, false)
				end

				local nextR = tonumber(matchInfo:GetAttribute("ZoneNextR")) or -1
				local zCX = nextR > 0 and (tonumber(matchInfo:GetAttribute("ZoneNextCX")) or 0) or (tonumber(matchInfo:GetAttribute("ZoneCX")) or 0)
				local zCZ = nextR > 0 and (tonumber(matchInfo:GetAttribute("ZoneNextCZ")) or 0) or (tonumber(matchInfo:GetAttribute("ZoneCZ")) or 0)
				if cachedZoneOutside and (zCX ~= 0 or zCZ ~= 0) then
					local zWorld = Vector3.new(zCX, myPos.Y + 25, zCZ)
					local zDistM = Vector2.new(zCX - myPos.X, zCZ - myPos.Z).Magnitude * METERS_PER_STUD
					local zSp, zOn = cam:WorldToViewportPoint(zWorld)
					if zOn and zSp.Z > 0 then
						local aTxt = string.format("[SAFE ZONE CENTER] %.0fm", zDistM)
						if aTxt ~= lastZoneArrowStr then lastZoneArrowStr = aTxt; zoneArrowText.Text = aTxt end
						zoneArrowText.Position = Vector2.new(math.clamp(zSp.X, 80, vp.X - 80), math.clamp(zSp.Y, 95, vp.Y - 60))
						setVis(zoneArrowText, true)
					else
						setVis(zoneArrowText, false)
					end
				else
					setVis(zoneArrowText, false)
				end
			else
				setVis(zoneBanner, false)
				setVis(zoneArrowText, false)
			end
		else
			setVis(zoneBanner, false)
			setVis(zoneArrowText, false)
		end
	end

	maid:BindRenderStep("NewsoyesDropzoneBRRender", Enum.RenderPriority.Camera.Value + 5, renderStep)

	-- ============================================================
	--  Background Loop 1: World Marker Refresh (0.55s)
	-- ============================================================
	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(refreshWorldMarkers)
			task.wait(0.55)
		end
	end)

	-- ============================================================
	--  Background Loop 2: Smart Auto-Loot + Bounded Cache Pruning
	-- ============================================================
	local function decideWeaponSlot(itemId: string): string?
		if type(InventoryService) ~= "table" or type(InventoryService.getWeapon) ~= "function" then
			return nil
		end
		local info = WEAPON_META[itemId]
		local isPistol = (info and info.slot == "Pistol")
			or (type(ItemConfigMod) == "table" and type(ItemConfigMod.weaponSlotKind) == "function" and ItemConfigMod.weaponSlotKind(itemId) == "Pistol")
		local combo = state.autoLootWeaponCombo or "AR + Sniper/DMR"

		local w1 = InventoryService.getWeapon("Primary1")
		local w2 = InventoryService.getWeapon("Primary2")
		local wp = InventoryService.getWeapon("Pistol")

		if isPistol then
			if not wp then return "Pistol" end
			if combo ~= "Empty Slots Only" and wp.id ~= itemId then
				if weaponRoleScore(itemId, combo, "Pistol") > weaponRoleScore(wp.id, combo, "Pistol") + 5 then
					return "Pistol"
				end
			end
			return nil
		end

		if (w1 and w1.id == itemId) or (w2 and w2.id == itemId) then return nil end

		if not w1 and not w2 then
			if combo == "AR + Sniper/DMR" and info and (info.class == "SR" or info.class == "DMR") then
				return "Primary2"
			end
			return "Primary1"
		elseif not w1 then return "Primary1"
		elseif not w2 then return "Primary2" end

		if combo == "Empty Slots Only" then return nil end

		local gain1 = weaponRoleScore(itemId, combo, "Primary1") - weaponRoleScore(w1.id, combo, "Primary1")
		local gain2 = weaponRoleScore(itemId, combo, "Primary2") - weaponRoleScore(w2.id, combo, "Primary2")
		if gain1 >= gain2 and gain1 >= 8 then return "Primary1"
		elseif gain2 > gain1 and gain2 >= 8 then return "Primary2" end
		return nil
	end

	local recentPickups: { [any]: number } = {}
	local lastPruneAt = 0

	maid:Spawn(function()
		while maid:IsAlive() do
			local now = os.clock()
			-- Periodically prune pickup debounce table so memory never grows over long sessions
			if (now - lastPruneAt) >= 6.0 then
				lastPruneAt = now
				for k, ts in pairs(recentPickups) do
					if (now - ts) > 5.0 then
						recentPickups[k] = nil
					end
				end
			end

			if state.autoLoot and cachedCamMode ~= "Lobby" and type(LootService) == "table" and type(LootService.getNearby) == "function" then
				pcall(function()
					local char = getMyChar()
					if not char or char:GetAttribute("Knocked") == true or char:GetAttribute("Deploy") ~= nil or char:GetAttribute("InVehicle") == true or triggerFiring then
						return
					end

					if state.autoLootCrates and type(LootService.getOpenContainer) == "function" and type(InventoryService) == "table" then
						local container = LootService.getOpenContainer()
						if type(container) == "table" and container.uid and type(container.items) == "table" then
							local ammoNeeds = type(InventoryService.weaponAmmoIds) == "function" and InventoryService.weaponAmmoIds() or {}
							for idx, cItem in ipairs(container.items) do
								if type(cItem) == "table" then
									local cKey = tostring(container.uid) .. ":" .. tostring(idx)
									if not recentPickups[cKey] or (now - recentPickups[cKey]) > 0.9 then
										local cid = tostring(cItem.itemId or cItem.id or "")
										local cWep = cItem.weapon ~= nil or WEAPON_META[cid] ~= nil
										local cCat = (type(ItemConfigMod) == "table" and ItemConfigMod.categoryOf(cid)) or ""
										if cWep and state.autoLootWeapons then
											local slot = decideWeaponSlot(cid)
											if slot and type(InventoryService.take) == "function" then
												recentPickups[cKey] = now
												pcall(InventoryService.take, container.uid, idx, 1, slot)
												return
											end
										elseif cCat == "Attachment" and state.autoLootAttachments and type(InventoryService.compatibleTargets) == "function" and type(InventoryService.attachFromContainer) == "function" then
											local targets = InventoryService.compatibleTargets(cid)
											if type(targets) == "table" then
												for _, tgt in ipairs(targets) do
													if tgt.occupied == nil then
														recentPickups[cKey] = now
														pcall(InventoryService.attachFromContainer, tgt.slot, container.uid, idx)
														return
													end
												end
											end
										else
											local isUpg = type(InventoryService.isUpgrade) == "function" and InventoryService.isUpgrade(cid, cItem.dur) or false
											local fit = type(InventoryService.canFit) == "function" and (tonumber(InventoryService.canFit(cid, cItem.count or 1)) or 0) or 0
											local want = isUpg or (fit > 0 and (cCat == "Heal" or cCat == "Boost" or ammoNeeds[cid] == true or not state.autoLootUpgradesOnly))
											if want and type(InventoryService.take) == "function" then
												recentPickups[cKey] = now
												pcall(InventoryService.take, container.uid, idx, cItem.count or 1)
												return
											end
										end
									end
								end
							end
						end
					end

					local nearby = LootService.getNearby()
					if type(nearby) ~= "table" then return end
					for _, item in ipairs(nearby) do
						local uid = item.uid
						if type(uid) == "number" and (not recentPickups[uid] or (now - recentPickups[uid]) > 0.85) then
							local itemId = tostring(item.itemId or "")
							local canTake = tonumber(item.canTake) or 0
							local isWeapon = item.weapon ~= nil
							local cat = tostring(item.category or "")

							if isWeapon and state.autoLootWeapons then
								local targetSlot = decideWeaponSlot(itemId)
								if targetSlot then
									recentPickups[uid] = now
									pcall(LootService.pickUp, uid, 1, targetSlot)
									break
								end
							elseif cat == "Attachment" and state.autoLootAttachments and type(InventoryService) == "table" and type(InventoryService.compatibleTargets) == "function" and type(InventoryService.attachFromGround) == "function" then
								local targets = InventoryService.compatibleTargets(itemId)
								local attached = false
								if type(targets) == "table" then
									for _, tgt in ipairs(targets) do
										if tgt.occupied == nil then
											recentPickups[uid] = now
											pcall(InventoryService.attachFromGround, tgt.slot, uid)
											attached = true
											break
										end
									end
								end
								if attached then break end
							elseif not isWeapon then
								local shouldPick = false
								if state.autoLootUpgradesOnly then
									if item.upgrade == true or (item.need == true and canTake > 0) or ((cat == "Heal" or cat == "Boost") and canTake > 0) then
										shouldPick = true
									end
								elseif canTake > 0 or item.upgrade == true then
									shouldPick = true
								end
								if shouldPick then
									recentPickups[uid] = now
									pcall(LootService.pickUp, uid)
									break
								end
							end
						end
					end
				end)
			end
			task.wait(0.22)
		end
	end)

	-- ============================================================
	--  Background Loop 3: Heal, Boost, Doors, Revive, Refuel, Full-Auto, Swap, Scope, Lobby
	-- ============================================================
	local lastDoorToggleAt = 0
	local lastHealTryAt = 0
	local lastReloadTryAt = 0
	local lastSwapTryAt = 0
	local lastFireModeTryAt = 0
	local lastReviveTryAt = 0
	local lastRefuelTryAt = 0
	local lastQueueTryAt = 0
	local lastSnowCheckAt = 0

	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(function()
				local now = os.clock()
				local char = getMyChar()
				local alive, hum = false, nil
				if char then alive, hum = isAliveChar(char) end

				-- Re-enforce Snowfall FX reduction gently every 4s (in case new match starts)
				if state.disableSnowfall and (now - lastSnowCheckAt) >= 4.0 then
					lastSnowCheckAt = now
					applySnowfallToggle(true)
				end

				-- Clear Scope Vignette
				local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
				if pgui then
					local scopeGui = pgui:FindFirstChild("CombatScope")
					if scopeGui and scopeGui:IsA("ScreenGui") then
						for _, d in ipairs(scopeGui:GetDescendants()) do
							if d:IsA("Frame") and d.BackgroundColor3 == Color3.new(0, 0, 0) and d.Size.X.Scale >= 0.4 then
								if state.clearScope then
									if d:GetAttribute("_nyOrigBgT") == nil then d:SetAttribute("_nyOrigBgT", d.BackgroundTransparency) end
									if d.BackgroundTransparency ~= 1 then d.BackgroundTransparency = 1 end
								elseif d:GetAttribute("_nyOrigBgT") ~= nil then
									local orig = tonumber(d:GetAttribute("_nyOrigBgT")) or 0
									if d.BackgroundTransparency ~= orig then d.BackgroundTransparency = orig end
								end
							end
						end
					end
				end

				if alive and hum and char and char:GetAttribute("Knocked") ~= true and char:GetAttribute("Deploy") == nil then
					local usingItem = char:GetAttribute("UsingItem") ~= nil

					local ws = cachedWepState
					local wStats = cachedWepStats
					if type(wStats) == "table" and type(wStats.sway) == "number" then
						if savedSwayByStats[wStats] == nil then savedSwayByStats[wStats] = wStats.sway end
						local desiredSway = state.noSway and 0 or savedSwayByStats[wStats]
						if wStats.sway ~= desiredSway then wStats.sway = desiredSway end
					end

					if type(ws) == "table" and ws.isGun == true then
						if state.autoFullAuto and (now - lastFireModeTryAt) > 0.65 and type(wStats) == "table" and type(wStats.fireModes) == "table" then
							if table.find(wStats.fireModes, "Auto") and ws.fireMode ~= "Auto" then
								if type(InputService) == "table" and type(InputService.trigger) == "function" then
									lastFireModeTryAt = now
									pcall(InputService.trigger, "FireMode", "Tap")
								end
							end
						end

						local curAmmo = tonumber(ws.ammo) or 0
						local curReserve = tonumber(ws.reserve) or 0
						if ws.reloading ~= true and curAmmo <= 0 then
							if state.autoReload and curReserve > 0 and (now - lastReloadTryAt) > 0.7 and not usingItem and type(WeaponService) == "table" and type(WeaponService.reload) == "function" then
								lastReloadTryAt = now
								pcall(WeaponService.reload)
							elseif state.autoSwapOnEmpty and curReserve <= 0 and (now - lastSwapTryAt) > 1.0 and type(WeaponService) == "table" and type(WeaponService.equip) == "function" and type(InventoryService) == "table" then
								for _, candSlot in ipairs({ "Primary1", "Primary2", "Pistol" }) do
									if candSlot ~= ws.slot then
										local cw = InventoryService.getWeapon(candSlot)
										if cw and ((tonumber(cw.ammo) or 0) > 0 or (InventoryService.ammoFor(cw.id) or 0) > 0) then
											lastSwapTryAt = now
											pcall(WeaponService.equip, candSlot)
											break
										end
									end
								end
							end
						end
					end

					if not usingItem then
						if type(HealService) == "table" and type(HealService.useBest) == "function" and (now - lastHealTryAt) > 1.2 then
							local hState = type(HealService.getState) == "function" and HealService.getState() or nil
							if hState == nil and not triggerFiring then
								local hpPct = (hum.Health / math.max(hum.MaxHealth, 1)) * 100
								if state.autoHeal and hpPct <= (tonumber(state.autoHealThreshold) or 65) then
									lastHealTryAt = now
									pcall(HealService.useBest, "Heal")
								elseif state.autoBoost then
									local boost = tonumber(char:GetAttribute("Boost")) or 0
									if boost <= (tonumber(state.autoBoostThreshold) or 35) then
										lastHealTryAt = now
										pcall(HealService.useBest, "Boost")
									end
								end
							end
						end

						if state.autoOpenDoors and type(DoorService) == "table" and type(DoorService.getTarget) == "function" and type(DoorService.toggle) == "function" then
							if (now - lastDoorToggleAt) > 0.65 then
								local doorTarget = DoorService.getTarget()
								if typeof(doorTarget) == "Instance" and doorTarget:GetAttribute("Open") ~= true then
									lastDoorToggleAt = now
									pcall(DoorService.toggle)
								end
							end
						end

						if state.autoRevive and not triggerFiring and type(KnockService) == "table" and type(KnockService.isReviving) == "function" and type(KnockService.findTarget) == "function" and type(KnockService.toggleRevive) == "function" then
							if (now - lastReviveTryAt) > 1.2 then
								if not KnockService.isReviving() then
									local revTgt = KnockService.findTarget()
									if revTgt then
										lastReviveTryAt = now
										pcall(KnockService.toggleRevive)
									end
								end
							end
						end

						if state.autoRefuel and not triggerFiring and type(VehicleService) == "table" and type(VehicleService.refuel) == "function" and type(InventoryService) == "table" then
							if (now - lastRefuelTryAt) > 2.0 then
								local gasCount = tonumber(InventoryService.count("GasCan")) or 0
								if gasCount > 0 then
									local veh = (type(VehicleService.getVehicle) == "function" and VehicleService.getVehicle())
										or (type(VehicleService.getInteractTarget) == "function" and VehicleService.getInteractTarget())
									if typeof(veh) == "Instance" then
										local fuel = tonumber(veh:GetAttribute("Fuel")) or 100
										if fuel < 75 then
											lastRefuelTryAt = now
											pcall(VehicleService.refuel)
										end
									end
								end
							end
						end
					end
				end

				if state.lobbyAutoQueue and type(LobbyService) == "table" and type(LobbyService.isInLobby) == "function" and (now - lastQueueTryAt) > 3.0 then
					local okIn, inLobby = pcall(LobbyService.isInLobby)
					if okIn and inLobby == true and LocalPlayer:GetAttribute("Ready") ~= true then
						lastQueueTryAt = now
						if type(LobbyService.ready) == "function" then
							pcall(LobbyService.ready)
						end
					end
				end
			end)
			task.wait(0.28)
		end
	end)

	-- ============================================================
	--  Preset Applier Helper
	-- ============================================================
	local function applyPreset(name: string, patch: { [string]: any })
		for k, v in pairs(patch) do
			state[k] = v
		end
		autoSave()
		ensureIdentity()
		WindUI:Notify({
			Title = "Preset Applied  •  " .. name,
			Content = "ปรับค่า Combat เรียบร้อย! (เปิดใช้งานทันที)",
			Icon = "sparkles",
			Duration = 3,
		})
	end

	-- ============================================================
	--  WindUI Tabs & Controls
	-- ============================================================
	local CombatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })

	CombatTab:Section({ Title = "1-Click Combat Presets" })
	CombatTab:Button({
		Title = "Preset: Legit Ranked (เนียนลงแรงก์)",
		Desc = "Smooth 0.18 | FOV 130 | Recoil 65% | Spread 50% | VisCheck ON",
		Icon = "shield-check",
		Callback = function()
			applyPreset("Legit Ranked", {
				aimLock = true, aimSmooth = 0.18, aimFov = 130, aimMaxDist = 380, aimVisCheck = true,
				aimBallistics = true, aimLockVehicles = true, aimPrioritizeDrivers = false,
				recoilControl = true, recoilReduction = 65, spreadControl = true, spreadReduction = 50,
				noSway = true, triggerbot = false, autoFireOnLock = false,
			})
		end,
	})
	CombatTab:Button({
		Title = "Preset: Balanced PvP (แนะนำ)",
		Desc = "Smooth 0.35 | FOV 190 | Recoil 85% | Spread 75% | Vehicle Lock ON",
		Icon = "crosshair",
		Callback = function()
			applyPreset("Balanced PvP", {
				aimLock = true, aimSmooth = 0.35, aimFov = 190, aimMaxDist = 500, aimVisCheck = true,
				aimBallistics = true, aimLockVehicles = true, aimPrioritizeDrivers = true,
				recoilControl = true, recoilReduction = 85, spreadControl = true, spreadReduction = 75,
				noSway = true, triggerbot = false, autoFireOnLock = false,
			})
		end,
	})
	CombatTab:Button({
		Title = "Preset: Aggressive Lock + Auto-Fire",
		Desc = "Smooth 0.78 | FOV 280 | Recoil 100% | Spread 100% | Auto-Fire & Driver Priority ON",
		Icon = "flame",
		Callback = function()
			applyPreset("Aggressive Lock", {
				aimLock = true, aimSmooth = 0.78, aimFov = 280, aimMaxDist = 600, aimVisCheck = true,
				aimBallistics = true, aimLockVehicles = true, aimPrioritizeDrivers = true,
				recoilControl = true, recoilReduction = 100, spreadControl = true, spreadReduction = 100,
				noSway = true, autoFireOnLock = true, triggerDelayMs = 20,
			})
		end,
	})
	CombatTab:Button({
		Title = "Preset: Long-Range Sniper",
		Desc = "MaxDist 850m | Ballistics + Zeroing Lead | No Sway + Auto Breath + Clear Scope ON",
		Icon = "target",
		Callback = function()
			applyPreset("Long-Range Sniper", {
				aimLock = true, aimPart = "Head", aimSmooth = 0.42, aimFov = 210, aimMaxDist = 850,
				aimVisCheck = true, aimBallistics = true, aimLeadScale = 1.0, aimLockVehicles = true,
				recoilControl = true, recoilReduction = 90, spreadControl = true, spreadReduction = 100,
				noSway = true, autoHoldBreath = true, clearScope = true, autoFireOnLock = false,
			})
		end,
	})

	CombatTab:Section({ Title = "Ballistics Camera Aim Lock & Vehicle Lock" })
	CombatTab:Toggle({ Title = "Enable Aim Lock", Desc = "ทำงานทุกเฟรม 0ms Latency ผ่าน CameraClientService จริง", Icon = "crosshair", Value = state.aimLock, Callback = function(v: boolean) state.aimLock = v autoSave() end })
	CombatTab:Dropdown({ Title = "Aim Activation Mode", Values = { "Hold RMB", "ADS / Aim", "Toggle Key", "Always" }, Value = state.aimTriggerMode, Callback = function(v: string) state.aimTriggerMode = v autoSave() end })
	CombatTab:Dropdown({ Title = "Aim Toggle Keybind (โหมด Toggle Key)", Values = { "Q", "E", "F", "X", "Z", "C", "V", "LeftAlt", "LeftShift", "Tab" }, Value = state.aimToggleKey, Callback = function(v: string) state.aimToggleKey = v autoSave() end })
	CombatTab:Dropdown({ Title = "Target Hitbox Part", Values = { "Head", "Torso", "Nearest" }, Value = state.aimPart, Callback = function(v: string) state.aimPart = v autoSave() end })
	CombatTab:Slider({ Title = "Aim Smoothness (0.1 = Legit, 1.0 = Snap)", Step = 0.05, Value = { Min = 0.05, Max = 1.0, Default = state.aimSmooth }, Callback = function(v: number) state.aimSmooth = v autoSave() end })
	CombatTab:Slider({ Title = "Aim FOV Radius (px)", Step = 10, Value = { Min = 40, Max = 450, Default = state.aimFov }, Callback = function(v: number) state.aimFov = v autoSave() end })
	CombatTab:Slider({ Title = "Aim Max Distance (m)", Step = 25, Value = { Min = 50, Max = 900, Default = state.aimMaxDist }, Callback = function(v: number) state.aimMaxDist = v autoSave() end })
	CombatTab:Toggle({ Title = "Lock Vehicle Drivers & Passengers (ทะลุตัวรถ + ดักความเร็วรถ)", Icon = "navigation", Value = state.aimLockVehicles, Callback = function(v: boolean) state.aimLockVehicles = v autoSave() end })
	CombatTab:Toggle({ Title = "Prioritize Vehicle Drivers (เน้นล็อคคนขับรถก่อน)", Icon = "zap", Value = state.aimPrioritizeDrivers, Callback = function(v: boolean) state.aimPrioritizeDrivers = v autoSave() end })
	CombatTab:Toggle({ Title = "Drivers Only Inside Vehicles (ข้ามผู้โดยสาร ยิงคนขับก่อน)", Icon = "user", Value = state.aimDriversOnlyInVeh, Callback = function(v: boolean) state.aimDriversOnlyInVeh = v autoSave() end })
	CombatTab:Toggle({ Title = "Ballistics Drop & Velocity Lead", Icon = "target", Value = state.aimBallistics, Callback = function(v: boolean) state.aimBallistics = v autoSave() end })
	CombatTab:Slider({ Title = "Velocity Lead Multiplier", Step = 0.05, Value = { Min = 0.0, Max = 1.5, Default = state.aimLeadScale }, Callback = function(v: number) state.aimLeadScale = v autoSave() end })
	CombatTab:Toggle({ Title = "Sticky Target Lock", Icon = "lock", Value = state.aimSticky, Callback = function(v: boolean) state.aimSticky = v autoSave() end })
	CombatTab:Toggle({ Title = "Visibility / Wall Check (60ms Cached)", Icon = "eye", Value = state.aimVisCheck, Callback = function(v: boolean) state.aimVisCheck = v autoSave() end })
	CombatTab:Toggle({ Title = "Show FOV Circle", Icon = "circle", Value = state.showFovCircle, Callback = function(v: boolean) state.showFovCircle = v autoSave() end })
	CombatTab:Toggle({ Title = "Target Lock HUD Card (ชื่อ/HP/ระยะ/ความเร็วรถ/Lead ms)", Icon = "info", Value = state.targetHud, Callback = function(v: boolean) state.targetHud = v autoSave() end })
	CombatTab:Toggle({ Title = "Aim Lock Snap Line (เส้นชี้จุดดักเป้า)", Icon = "activity", Value = state.lockLine, Callback = function(v: boolean) state.lockLine = v autoSave() end })
	CombatTab:Toggle({ Title = "Target Real Players", Icon = "user", Value = state.aimTargetPlayers, Callback = function(v: boolean) state.aimTargetPlayers = v autoSave() end })
	CombatTab:Toggle({ Title = "Target AI Bots", Icon = "bot", Value = state.aimTargetBots, Callback = function(v: boolean) state.aimTargetBots = v autoSave() end })
	CombatTab:Toggle({ Title = "Ignore Knocked / Downed", Icon = "shield", Value = state.aimIgnoreKnocked, Callback = function(v: boolean) state.aimIgnoreKnocked = v autoSave() end })
	CombatTab:Toggle({ Title = "Ignore Parachuting Players", Icon = "plane", Value = state.aimIgnoreParachute, Callback = function(v: boolean) state.aimIgnoreParachute = v autoSave() end })

	CombatTab:Section({ Title = "Recoil, Spread, Sway & Auto-Fire" })
	CombatTab:Toggle({ Title = "Recoil & Camera Kick Control", Icon = "sliders-horizontal", Value = state.recoilControl, Callback = function(v: boolean) state.recoilControl = v autoSave() end })
	CombatTab:Slider({ Title = "Recoil Reduction (%)", Step = 5, Value = { Min = 0, Max = 100, Default = state.recoilReduction }, Callback = function(v: number) state.recoilReduction = v autoSave() end })
	CombatTab:Toggle({ Title = "Bullet Spread Control", Icon = "wind", Value = state.spreadControl, Callback = function(v: boolean) state.spreadControl = v autoSave() end })
	CombatTab:Slider({ Title = "Spread Reduction (%)", Step = 5, Value = { Min = 0, Max = 100, Default = state.spreadReduction }, Callback = function(v: number) state.spreadReduction = v autoSave() end })
	CombatTab:Toggle({ Title = "No Scope Sway (สโคปนิ่งสนิทไม่ส่าย)", Icon = "target", Value = state.noSway, Callback = function(v: boolean) state.noSway = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Full-Auto Fire Mode (สลับ AR/SMG เป็นรัวอัตโนมัติ)", Icon = "repeat", Value = state.autoFullAuto, Callback = function(v: boolean) state.autoFullAuto = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Hold Breath (ADS Stability)", Icon = "activity", Value = state.autoHoldBreath, Callback = function(v: boolean) state.autoHoldBreath = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto Reload When Mag Empty", Icon = "rotate-cw", Value = state.autoReload, Callback = function(v: boolean) state.autoReload = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto-Swap Weapon When Out of Ammo", Icon = "refresh-cw", Value = state.autoSwapOnEmpty, Callback = function(v: boolean) state.autoSwapOnEmpty = v autoSave() end })
	CombatTab:Toggle({ Title = "Triggerbot (Auto-Shoot On Crosshair)", Icon = "zap", Value = state.triggerbot, Callback = function(v: boolean) state.triggerbot = v autoSave() end })
	CombatTab:Toggle({ Title = "Auto-Fire While Aim Locked", Icon = "flame", Value = state.autoFireOnLock, Callback = function(v: boolean) state.autoFireOnLock = v autoSave() end })
	CombatTab:Slider({ Title = "Triggerbot Reaction Delay (ms)", Step = 5, Value = { Min = 0, Max = 250, Default = state.triggerDelayMs }, Callback = function(v: number) state.triggerDelayMs = v autoSave() end })
	CombatTab:Slider({ Title = "Triggerbot Max Distance (m)", Step = 20, Value = { Min = 30, Max = 400, Default = state.triggerMaxDist }, Callback = function(v: number) state.triggerMaxDist = v autoSave() end })

	local EspTab = Window:Tab({ Title = "ESP & Radar", Icon = "eye" })
	EspTab:Section({ Title = "Players, Bots & Vehicle Drivers ESP" })
	EspTab:Toggle({ Title = "Enable Player / Bot ESP", Icon = "eye", Value = state.espEnabled, Callback = function(v: boolean) state.espEnabled = v autoSave() end })
	EspTab:Dropdown({ Title = "ESP Color Palette (ชุดสีตัดกับแมพหิมะ)", Values = { "Snow Contrast", "Cyber Neon", "Tactical Military", "Stealth Minimal" }, Value = state.espPalette, Callback = function(v: string) state.espPalette = v autoSave() end })
	EspTab:Slider({ Title = "ESP Max Distance (m)", Step = 25, Value = { Min = 100, Max = 1000, Default = state.espMaxDist }, Callback = function(v: number) state.espMaxDist = v autoSave() end })
	EspTab:Slider({ Title = "Max ESP Targets Rendered (ประหยัด FPS)", Step = 2, Value = { Min = 8, Max = MAX_ESP_SLOTS, Default = state.espMaxTargets }, Callback = function(v: number) state.espMaxTargets = v autoSave() end })
	EspTab:Toggle({ Title = "Show Real Players", Icon = "user", Value = state.espShowPlayers, Callback = function(v: boolean) state.espShowPlayers = v autoSave() end })
	EspTab:Toggle({ Title = "Show AI Bots", Icon = "bot", Value = state.espShowBots, Callback = function(v: boolean) state.espShowBots = v autoSave() end })
	EspTab:Toggle({ Title = "Show Teammates", Icon = "users", Value = state.espShowTeammates, Callback = function(v: boolean) state.espShowTeammates = v autoSave() end })
	EspTab:Toggle({ Title = "8-Corner Tactical Boxes", Icon = "square", Value = state.espBoxes, Callback = function(v: boolean) state.espBoxes = v autoSave() end })
	EspTab:Toggle({ Title = "Names, Distance & [DRV km/h] Tags", Icon = "tag", Value = state.espNames, Callback = function(v: boolean) state.espNames = v autoSave() end })
	EspTab:Toggle({ Title = "Equipped Gun & Armor (H/V Level)", Icon = "shield", Value = state.espWeaponGear, Callback = function(v: boolean) state.espWeaponGear = v autoSave() end })
	EspTab:Toggle({ Title = "Health Bars", Icon = "heart", Value = state.espHealth, Callback = function(v: boolean) state.espHealth = v autoSave() end })
	EspTab:Toggle({ Title = "Bone Skeleton Lines (Lazy Pool)", Icon = "activity", Value = state.espSkeleton, Callback = function(v: boolean) state.espSkeleton = v autoSave() end })
	EspTab:Toggle({ Title = "Snapline Tracers (Lazy Pool)", Icon = "navigation", Value = state.espTracers, Callback = function(v: boolean) state.espTracers = v autoSave() end })
	EspTab:Toggle({ Title = "Highlight Chams (Nearest 14)", Icon = "sparkles", Value = state.espChams, Callback = function(v: boolean) state.espChams = v autoSave() end })

	EspTab:Section({ Title = "Tactical Alerts & Hit Counter" })
	EspTab:Toggle({ Title = "360° Threat & Enemy Aiming Warning (10 Hz)", Icon = "bell", Value = state.threatWarning, Callback = function(v: boolean) state.threatWarning = v autoSave() end })
	EspTab:Slider({ Title = "Proximity Threat Distance (m)", Step = 5, Value = { Min = 15, Max = 80, Default = state.threatProximityDist }, Callback = function(v: number) state.threatProximityDist = v autoSave() end })
	EspTab:Toggle({ Title = "Live Hit / Headshot / Damage Counter HUD", Icon = "trending-up", Value = state.hitCounterHud, Callback = function(v: boolean) state.hitCounterHud = v autoSave() end })

	EspTab:Section({ Title = "2D Tactical Radar" })
	EspTab:Toggle({ Title = "Enable 2D Minimap Radar", Icon = "radar", Value = state.radarEnabled, Callback = function(v: boolean) state.radarEnabled = v autoSave() end })
	EspTab:Toggle({ Title = "Draw Safe Zone Circle on Radar", Icon = "circle", Value = state.radarShowZone, Callback = function(v: boolean) state.radarShowZone = v autoSave() end })
	EspTab:Toggle({ Title = "Draw Vehicles on Radar (Occupied = Purple)", Icon = "compass", Value = state.radarShowVehicles, Callback = function(v: boolean) state.radarShowVehicles = v autoSave() end })
	EspTab:Slider({ Title = "Radar Box Size (px)", Step = 10, Value = { Min = 100, Max = 260, Default = state.radarSize }, Callback = function(v: number) state.radarSize = v autoSave() end })
	EspTab:Slider({ Title = "Radar Scan Range (m)", Step = 25, Value = { Min = 75, Max = 500, Default = state.radarRange }, Callback = function(v: number) state.radarRange = v autoSave() end })

	local WorldTab = Window:Tab({ Title = "World & Loot", Icon = "package" })
	WorldTab:Section({ Title = "World, Vehicles & Event ESP" })
	WorldTab:Toggle({ Title = "Supply Airdrops & Death Crates", Icon = "box", Value = state.espCrates, Callback = function(v: boolean) state.espCrates = v autoSave() end })
	WorldTab:Toggle({ Title = "Vehicles ESP (Driver/Speed/HP/Fuel)", Icon = "compass", Value = state.espVehicles, Callback = function(v: boolean) state.espVehicles = v autoSave() end })
	WorldTab:Toggle({ Title = "Christmas Socks ESP", Icon = "gift", Value = state.espSocks, Callback = function(v: boolean) state.espSocks = v autoSave() end })
	WorldTab:Toggle({ Title = "Recall Uplink Towers ESP", Icon = "flag", Value = state.espRecall, Callback = function(v: boolean) state.espRecall = v autoSave() end })
	WorldTab:Toggle({ Title = "Grenade / Explosive Danger ESP", Icon = "triangle-alert", Value = state.espGrenades, Callback = function(v: boolean) state.espGrenades = v autoSave() end })
	WorldTab:Toggle({ Title = "Safe Zone & Red Barrage HUD Alert", Icon = "map-pin", Value = state.espZoneInfo, Callback = function(v: boolean) state.espZoneInfo = v autoSave() end })

	WorldTab:Section({ Title = "Ground Loot ESP Filter" })
	WorldTab:Toggle({ Title = "Enable Ground Loot ESP", Icon = "package", Value = state.espLoot, Callback = function(v: boolean) state.espLoot = v autoSave() end })
	WorldTab:Dropdown({ Title = "Loot Filter Tier", Values = { "High-Tier", "Weapons + Gear", "Meds + Armor", "All" }, Value = state.espLootTier, Callback = function(v: string) state.espLootTier = v autoSave() end })
	WorldTab:Slider({ Title = "Loot ESP Max Distance (m)", Step = 10, Value = { Min = 30, Max = 250, Default = state.espLootMaxDist }, Callback = function(v: number) state.espLootMaxDist = v autoSave() end })

	local AutoTab = Window:Tab({ Title = "Auto & QoL", Icon = "zap" })
	local statusPara = AutoTab:Paragraph({ Title = "Live Match & Performance Telemetry", Desc = "Loading telemetry..." })

	AutoTab:Section({ Title = "Performance & Anti-Crash Shield" })
	AutoTab:Dropdown({
		Title = "ESP / Radar Refresh Mode (Aim Lock ยังทำงานทุกเฟรม!)",
		Values = { "Balanced (60 Hz)", "Ultra (Max FPS)", "Eco (30 Hz)" },
		Value = state.perfMode,
		Callback = function(v: string) state.perfMode = v autoSave() end,
	})
	AutoTab:Toggle({
		Title = "Disable KOBALT Snowfall FX (+15–30 FPS)",
		Desc = "ปิดอนุภาคหิมะตกใน Camera.ChristmasSnowfall โดยไม่สแกนแมพ",
		Icon = "cloud-off",
		Value = state.disableSnowfall,
		Callback = function(v: boolean)
			state.disableSnowfall = v
			applySnowfallToggle(v)
			autoSave()
		end,
	})
	AutoTab:Button({
		Title = "Clear Cache & Free Memory (GC)",
		Desc = "ล้างแคช Raycast/Pickup/Chams ค้าง และคืนหน่วยความจำทันที",
		Icon = "trash-2",
		Callback = function()
			table.clear(recentPickups)
			table.clear(visCache)
			if not state.espChams then clearAllChams() end
			pcall(function()
				if type(collectgarbage) == "function" then
					(collectgarbage :: any)("collect")
				end
			end)
			ensureIdentity()
			WindUI:Notify({
				Title = "Performance Optimizer",
				Content = string.format("ล้างแคชเรียบร้อย! Lua Mem: %.1f MB | Drawings: %d", gcinfo() / 1024, maid:GetDrawingCount()),
				Icon = "shield-check",
				Duration = 2.5,
			})
		end,
	})

	AutoTab:Section({ Title = "Smart Auto-Loot (Weapons, Attachments, Crates & Gear)" })
	AutoTab:Toggle({ Title = "Master Smart Auto-Loot (Legit Reach)", Icon = "package", Value = state.autoLoot, Callback = function(v: boolean) state.autoLoot = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Loot Weapons (เก็บปืนเข้าช่องว่าง & อัปเกรด)", Icon = "swords", Value = state.autoLootWeapons, Callback = function(v: boolean) state.autoLootWeapons = v autoSave() end })
	AutoTab:Dropdown({ Title = "Weapon Loadout Combo", Values = { "AR + Sniper/DMR", "Double AR", "AR + SMG", "Meta Tier", "Empty Slots Only" }, Value = state.autoLootWeaponCombo, Callback = function(v: string) state.autoLootWeaponCombo = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Attach Ground Attachments (ใส่ของแต่งปืนอัตโนมัติ)", Icon = "wrench", Value = state.autoLootAttachments, Callback = function(v: boolean) state.autoLootAttachments = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Loot Open Death Crates / Airdrops", Icon = "box", Value = state.autoLootCrates, Callback = function(v: boolean) state.autoLootCrates = v autoSave() end })
	AutoTab:Toggle({ Title = "Only Auto-Loot Upgrades / Needs / Meds", Icon = "square-check", Value = state.autoLootUpgradesOnly, Callback = function(v: boolean) state.autoLootUpgradesOnly = v autoSave() end })

	AutoTab:Section({ Title = "Survival, Team & Vehicle Automation" })
	AutoTab:Toggle({ Title = "Auto-Heal (Best MedKit/FirstAid/Bandage)", Icon = "heart-pulse", Value = state.autoHeal, Callback = function(v: boolean) state.autoHeal = v autoSave() end })
	AutoTab:Slider({ Title = "Auto-Heal HP Threshold (%)", Step = 5, Value = { Min = 20, Max = 90, Default = state.autoHealThreshold }, Callback = function(v: number) state.autoHealThreshold = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Boost (Energy Drink / Painkiller)", Icon = "sparkles", Value = state.autoBoost, Callback = function(v: boolean) state.autoBoost = v autoSave() end })
	AutoTab:Slider({ Title = "Auto-Boost Threshold", Step = 5, Value = { Min = 10, Max = 80, Default = state.autoBoostThreshold }, Callback = function(v: number) state.autoBoostThreshold = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Open Doors On Approach", Icon = "folder-open", Value = state.autoOpenDoors, Callback = function(v: boolean) state.autoOpenDoors = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Revive Downed Teammates", Icon = "user-plus", Value = state.autoRevive, Callback = function(v: boolean) state.autoRevive = v autoSave() end })
	AutoTab:Toggle({ Title = "Auto-Refuel Vehicle (เมื่อถือถังน้ำมันใกล้รถ)", Icon = "gauge", Value = state.autoRefuel, Callback = function(v: boolean) state.autoRefuel = v autoSave() end })
	AutoTab:Toggle({ Title = "Lobby Auto-Queue (Auto Ready)", Icon = "play", Value = state.lobbyAutoQueue, Callback = function(v: boolean) state.lobbyAutoQueue = v autoSave() end })

	AutoTab:Section({ Title = "Visual Clarity" })
	AutoTab:Toggle({ Title = "Clear Scope Black Vignette", Icon = "maximize-2", Value = state.clearScope, Callback = function(v: boolean) state.clearScope = v autoSave() end })
	AutoTab:Toggle({ Title = "Remove Fog & Haze", Icon = "cloud-off", Value = state.noFog, Callback = function(v: boolean) state.noFog = v applyNoFog(v) autoSave() end })
	AutoTab:Toggle({ Title = "Disable Zone Screen Blur", Icon = "sun", Value = state.noZoneBlur, Callback = function(v: boolean) state.noZoneBlur = v autoSave() end })

	-- Live Telemetry & Performance Monitor (1.0s interval)
	maid:Spawn(function()
		while maid:IsAlive() do
			pcall(function()
				local mapId = tostring(Workspace:GetAttribute("MapId") or "Lobby")
				local role = tostring(Workspace:GetAttribute("PlaceRole") or "Match")
				local matchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")
				local aliveCnt = matchInfo and tonumber(matchInfo:GetAttribute("Alive")) or 0
				local teamsCnt = matchInfo and tonumber(matchInfo:GetAttribute("AliveTeams")) or 0
				local zPhase = matchInfo and tonumber(matchInfo:GetAttribute("ZonePhase")) or 0
				local zState = matchInfo and tostring(matchInfo:GetAttribute("ZoneState") or "-") or "-"
				local kills = tonumber(LocalPlayer:GetAttribute("Kills")) or 0
				local dmg = math.floor(tonumber(LocalPlayer:GetAttribute("Damage")) or 0)
				local socks = tonumber(LocalPlayer:GetAttribute("ChristmasSocks")) or 0

				local gunText = "None"
				local ws = cachedWepState
				if type(ws) == "table" and ws.weaponId then
					gunText = string.format("%s [%s] (%d/%d | %dm)", tostring(ws.weaponId), tostring(ws.fireMode or "-"), tonumber(ws.ammo) or 0, tonumber(ws.reserve) or 0, tonumber(ws.zeroing) or 100)
				end

				local liveFolderNow = Workspace:FindFirstChild("Live")
				local humans, bots, inCars = 0, 0, 0
				if liveFolderNow then
					for _, c in ipairs(liveFolderNow:GetChildren()) do
						if c:IsA("Model") and c:GetAttribute("Eliminated") ~= true then
							if c:GetAttribute("IsBot") == true then bots += 1 else humans += 1 end
							if c:GetAttribute("InVehicle") == true then inCars += 1 end
						end
					end
				end

				local memMb = gcinfo() / 1024
				local drawCnt = maid:GetDrawingCount()
				local shieldErrs = maid:GetErrorCount()

				ensureIdentity()
				statusPara:SetDesc(string.format(
					"Map: %s (%s) | Alive: %d (%d Teams) | Entities: %dP / %dB / %d Veh\nZone P%d (%s) | Weapon: %s\nKills: %d | Damage: %d | Hits: %d (HS %d) | Socks: %d\nPerf: %.0f FPS | Lua Mem: %.1f MB | Drawings: %d | Shield Isolated: %d",
					mapId, role, aliveCnt, teamsCnt, humans, bots, inCars, zPhase, zState, gunText, kills, dmg, sessionHits, sessionHeadshots, socks, fpsSmooth, memMb, drawCnt, shieldErrs
				))
				overlay.SetSubtitle(string.format("Dropzone %s | Alive:%d | K:%d | %.0fMB", mapId, aliveCnt, kills, memMb))
			end)
			task.wait(1.0)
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

	ensureIdentity()
	WindUI:Notify({
		Title = "Newsoyes Hub v" .. entry.version .. "  •  Dropzone BR",
		Content = "โหลด Dropzone BR (Anti-Crash & Performance Hardened) สำเร็จ!",
		Icon = "shield-check",
		Duration = 3,
	})
end

return DropzoneBR

end

-- >>> MODULE: games/fbi_raid_defense
__NEWSOYES_MODULES['games/fbi_raid_defense'] = function()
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

end

-- >>> MODULE: games/hood_rivals
__NEWSOYES_MODULES['games/hood_rivals'] = function()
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

end

-- >>> MODULE: games/island_arena
__NEWSOYES_MODULES['games/island_arena'] = function()
-- ============================================================
--  Newsoyes Hub | Island Arena
--  Team: Newsoyes
--  Auto-generated by new_game.py — ready to customize!
-- ============================================================

local Players = game:GetService("Players")

local IslandArena = {}

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		iaAimLock = true, iaAimHoldRmb = true, iaPredict = true, iaTeamCheck = true,
		iaAimPart = "Head", iaAimSmooth = 1, iaAimFov = 300, iaAimDist = 250,
		iaKillAura = false, iaAuraRange = 10, iaEsp = true, iaInfoEsp = true, iaLootEsp = false, iaAutoLoot = false, iaLootRange = 10,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

function IslandArena.Init(ctx: any)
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
		Title = "Newsoyes Hub  •  Island Arena",
		Author = "Team Newsoyes",
		Icon = "crown",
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
	Window:Tag({ Title = "ACTIVE", Icon = "activity", Color = Color3.fromHex("#22C55E") })

	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})
	overlay.SetSubtitle("Island Arena  •  Team Newsoyes")

	local engine = UF.AttachEngine(maid, state)
	if state.fullbright then engine.ApplyFullbright(true) end
	if state.fpsBoost then engine.ApplyFpsBoost(true) end

	-- Island Arena combat / visuals (PvP survival arena, universe 7209131331)
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")
	local LocalPlayer = Players.LocalPlayer

	local function getRoot(model: Model?): BasePart?
		return model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	end

	local function isAliveEnemy(plr: Player): boolean
		if plr == LocalPlayer then return false end
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 or not getRoot(char) then return false end
		if state.iaTeamCheck and plr.Team and plr.Team == LocalPlayer.Team then return false end
		return true
	end

	local function nearestEnemy(maxDist: number, fovPx: number?)
		local cam = Workspace.CurrentCamera
		local myRoot = getRoot(LocalPlayer.Character)
		if not cam or not myRoot then return nil end
		local best, bestScore = nil, math.huge
		local center = cam.ViewportSize / 2
		for _, plr in ipairs(Players:GetPlayers()) do
			if isAliveEnemy(plr) then
				local part = plr.Character:FindFirstChild(state.iaAimPart or "Head") or getRoot(plr.Character)
				local dist = (part.Position - myRoot.Position).Magnitude
				if dist <= maxDist then
					local score = dist
					if fovPx then
						local v, on = cam:WorldToViewportPoint(part.Position)
						if not on then continue end
						score = (Vector2.new(v.X, v.Y) - center).Magnitude
						if score > fovPx then continue end
					end
					if score < bestScore then best, bestScore = part, score end
				end
			end
		end
		return best
	end

	-- Aim lock
	maid:BindRenderStep("IslandArena_Aim", Enum.RenderPriority.Camera.Value + 1, function()
		if not state.iaAimLock then return end
		if state.iaAimHoldRmb and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
		local cam = Workspace.CurrentCamera
		local part = cam and nearestEnemy(state.iaAimDist, state.iaAimFov)
		if part then
			local aimPos = part.Position + part.AssemblyLinearVelocity * (state.iaPredict and 0.1 or 0)
			local target = CFrame.lookAt(cam.CFrame.Position, aimPos)
			cam.CFrame = state.iaAimSmooth >= 0.99 and target or cam.CFrame:Lerp(target, state.iaAimSmooth)
		end
	end)

	-- Highlight ESP
	local highlights: { [Player]: Highlight } = {}
	local function clearHighlight(plr: Player)
		local h = highlights[plr]
		if h then h:Destroy() highlights[plr] = nil end
	end
	maid:Connect(Players.PlayerRemoving, clearHighlight)
	maid:Add(function()
		for plr in pairs(highlights) do clearHighlight(plr) end
	end)
	maid:Spawn(function(m)
		while m:IsAlive() do
			for _, plr in ipairs(Players:GetPlayers()) do
				local want = state.iaEsp and isAliveEnemy(plr)
				local h = highlights[plr]
				if want then
					if not h or not h.Parent or h.Adornee ~= plr.Character then
						clearHighlight(plr)
						h = Instance.new("Highlight")
						h.FillColor = Color3.fromHex("#FF3B5C")
						h.OutlineColor = Color3.new(1, 1, 1)
						h.FillTransparency = 0.6
						h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						h.Adornee = plr.Character
						h.Parent = plr.Character
						highlights[plr] = h
					end
				elseif h then
					clearHighlight(plr)
				end
			end
			task.wait(0.5)
		end
	end)

	-- Kill aura (auto swing when an enemy is in melee range)
	maid:Spawn(function(m)
		while m:IsAlive() do
			if state.iaKillAura then
				local part = nearestEnemy(state.iaAuraRange, nil)
				if part then
					pcall(function()
						local VIM = game:GetService("VirtualInputManager")
						VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
						VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
					end)
				end
			end
			task.wait(0.15)
		end
	end)

	-- Loot helpers (Workspace.Loot holds ProximityPrompt "Pick Up")
	local function lootPrompts(): { ProximityPrompt }
		local out = {}
		local loot = Workspace:FindFirstChild("Loot")
		if loot then
			for _, d in ipairs(loot:GetDescendants()) do
				if d:IsA("ProximityPrompt") and d.Enabled then table.insert(out, d) end
			end
		end
		return out
	end
	local function promptPos(pp: ProximityPrompt): Vector3?
		local par = pp.Parent
		if par and par:IsA("BasePart") then return par.Position end
		if par and par:IsA("Attachment") then return par.WorldPosition end
		local m = pp:FindFirstAncestorOfClass("Model")
		return m and m:GetPivot().Position
	end

	-- Auto Loot
	maid:Spawn(function(m)
		while m:IsAlive() do
			if state.iaAutoLoot then
				local root = getRoot(LocalPlayer.Character)
				if root then
					for _, pp in ipairs(lootPrompts()) do
						local pos = promptPos(pp)
						if pos and (pos - root.Position).Magnitude <= math.min(state.iaLootRange, pp.MaxActivationDistance + 2) then
							pcall(fireproximityprompt, pp)
							task.wait(0.1)
						end
					end
				end
			end
			task.wait(0.3)
		end
	end)

	-- Loot ESP (billboards)
	local lootTags: { [Instance]: BillboardGui } = {}
	maid:Add(function()
		for _, g in pairs(lootTags) do g:Destroy() end
		table.clear(lootTags)
	end)
	maid:Spawn(function(m)
		while m:IsAlive() do
			local live = {}
			if state.iaLootEsp then
				local root = getRoot(LocalPlayer.Character)
				for _, pp in ipairs(lootPrompts()) do
					local par = pp.Parent
					if par and par:IsA("BasePart") and root then
						live[par] = true
						local g = lootTags[par]
						if not g then
							g = Instance.new("BillboardGui")
							g.AlwaysOnTop = true
							g.Size = UDim2.fromOffset(120, 18)
							g.StudsOffset = Vector3.new(0, 1.5, 0)
							local l = Instance.new("TextLabel")
							l.Name = "L"
							l.BackgroundTransparency = 1
							l.Size = UDim2.fromScale(1, 1)
							l.TextColor3 = Color3.fromHex("#FFD54F")
							l.TextStrokeTransparency = 0.4
							l.TextSize = 12
							l.Font = Enum.Font.GothamBold
							l.Parent = g
							g.Adornee = par
							g.Parent = par
							lootTags[par] = g
						end
						local name = (pp:FindFirstAncestorOfClass("Model") or par).Name
						g.L.Text = string.format("%s [%dm]", name, (par.Position - root.Position).Magnitude)
					end
				end
			end
			for part, g in pairs(lootTags) do
				if not live[part] then g:Destroy() lootTags[part] = nil end
			end
			task.wait(0.5)
		end
	end)

	-- Player info ESP (name / HP / distance)
	local infoTags: { [Player]: BillboardGui } = {}
	maid:Add(function()
		for _, g in pairs(infoTags) do g:Destroy() end
		table.clear(infoTags)
	end)
	maid:Spawn(function(m)
		while m:IsAlive() do
			local myRoot = getRoot(LocalPlayer.Character)
			for _, plr in ipairs(Players:GetPlayers()) do
				local g = infoTags[plr]
				if state.iaInfoEsp and myRoot and isAliveEnemy(plr) then
					local head = plr.Character:FindFirstChild("Head") :: BasePart?
					local hum = plr.Character:FindFirstChildOfClass("Humanoid")
					if head and hum then
						if not g or not g.Parent then
							g = Instance.new("BillboardGui")
							g.AlwaysOnTop = true
							g.Size = UDim2.fromOffset(160, 20)
							g.StudsOffset = Vector3.new(0, 2.5, 0)
							local l = Instance.new("TextLabel")
							l.Name = "L"
							l.BackgroundTransparency = 1
							l.Size = UDim2.fromScale(1, 1)
							l.TextColor3 = Color3.new(1, 1, 1)
							l.TextStrokeTransparency = 0.3
							l.TextSize = 13
							l.Font = Enum.Font.GothamBold
							l.Parent = g
							g.Adornee = head
							g.Parent = head
							infoTags[plr] = g
						end
						g.L.Text = string.format("%s | %d HP | %dm", plr.DisplayName, hum.Health, (head.Position - myRoot.Position).Magnitude)
					end
				elseif g then
					g:Destroy()
					infoTags[plr] = nil
				end
			end
			task.wait(0.2)
		end
	end)
	local MainTab = Window:Tab({ Title = "Combat", Icon = "swords" })
	MainTab:Section({ Title = "Aim Lock" })
	MainTab:Toggle({ Title = "Aim Lock", Icon = "crosshair", Value = state.iaAimLock, Callback = function(v: boolean) state.iaAimLock = v autoSave() end })
	MainTab:Toggle({ Title = "Hold Right-Click", Icon = "mouse-pointer", Value = state.iaAimHoldRmb, Callback = function(v: boolean) state.iaAimHoldRmb = v autoSave() end })
	MainTab:Toggle({ Title = "Velocity Prediction", Icon = "target", Value = state.iaPredict, Callback = function(v: boolean) state.iaPredict = v autoSave() end })
	MainTab:Toggle({ Title = "Team Check", Icon = "shield", Value = state.iaTeamCheck, Callback = function(v: boolean) state.iaTeamCheck = v autoSave() end })
	MainTab:Dropdown({ Title = "Target Part", Values = { "Head", "Torso", "HumanoidRootPart" }, Value = state.iaAimPart, Callback = function(v: string) state.iaAimPart = v autoSave() end })
	MainTab:Slider({ Title = "Smoothness (1 = Hard Lock)", Step = 0.05, Value = { Min = 0.05, Max = 1, Default = state.iaAimSmooth }, Callback = function(v: number) state.iaAimSmooth = v autoSave() end })
	MainTab:Slider({ Title = "FOV (px)", Step = 10, Value = { Min = 50, Max = 800, Default = state.iaAimFov }, Callback = function(v: number) state.iaAimFov = v autoSave() end })
	MainTab:Slider({ Title = "Max Distance", Step = 10, Value = { Min = 20, Max = 600, Default = state.iaAimDist }, Callback = function(v: number) state.iaAimDist = v autoSave() end })
	MainTab:Section({ Title = "Melee" })
	MainTab:Toggle({ Title = "Kill Aura (Auto Swing)", Icon = "sword", Value = state.iaKillAura, Callback = function(v: boolean) state.iaKillAura = v autoSave() end })
	MainTab:Slider({ Title = "Aura Range", Step = 1, Value = { Min = 4, Max = 25, Default = state.iaAuraRange }, Callback = function(v: number) state.iaAuraRange = v autoSave() end })

	local VisTab = Window:Tab({ Title = "Visuals", Icon = "eye" })
	VisTab:Toggle({ Title = "Enemy Highlight ESP", Icon = "scan", Value = state.iaEsp, Callback = function(v: boolean) state.iaEsp = v autoSave() end })
	VisTab:Toggle({ Title = "Player Info ESP (Name/HP/Dist)", Icon = "user", Value = state.iaInfoEsp, Callback = function(v: boolean) state.iaInfoEsp = v autoSave() end })
	VisTab:Toggle({ Title = "Loot ESP", Icon = "package", Value = state.iaLootEsp, Callback = function(v: boolean) state.iaLootEsp = v autoSave() end })
	local LootTab = Window:Tab({ Title = "Loot", Icon = "package" })
	LootTab:Toggle({ Title = "Auto Loot (Pick Up)", Icon = "hand", Value = state.iaAutoLoot, Callback = function(v: boolean) state.iaAutoLoot = v autoSave() end })
	LootTab:Slider({ Title = "Loot Range", Step = 1, Value = { Min = 4, Max = 12, Default = state.iaLootRange }, Callback = function(v: number) state.iaLootRange = v autoSave() end })	VisTab:Paragraph({ Title = "Island Arena", Desc = "Survival PvP arena. Match role attr: " .. tostring(LocalPlayer:GetAttribute("MatchRole")) })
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
		Title = "Newsoyes Hub  •  Island Arena",
		Content = "โหลดโมดูลสำเร็จโดย Team Newsoyes!",
		Icon = "crown",
		Duration = 3,
	})
end

return IslandArena

end

-- >>> MODULE: games/operation_zday
__NEWSOYES_MODULES['games/operation_zday'] = function()
-- ============================================================
--  Newsoyes Hub v3.8 | Operation Z-Day (Deep Pro Flagship Suite)
--  Team: Newsoyes
--  Supports BOTH HQ (137591092988284) & Missions (83114359505103)
--  Includes: Implants Full Manager + Smart Reforge AI,
--  Free +10x Strength Rush + Double Weekend Tracker + Heavy Weights,
--  Xmas Tree Daily Gift (+50 Bells + 5k Cr) + Mythic Crate Decoder,
--  Auto Self-Revive (Free/Stock Only), Guild & Event Track Auto,
--  Auto-Daily Routine, Smart Quest/Meta Loadout, Conquest/Raid,
--  Smart Kiting 360°, Rapid Fire Overdrive, Instant Blink-Collect,
--  Smart Aimed Abilities/Gadgets, Closest 360° Aimbot, ESP & Self-Check
-- ============================================================

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local OperationZDay = {}

local FARM_MISSION_CHOICES = {
	"IRONGATE (Wave Defense)",
	"DEADWELL (Wave Defense)",
	"WHITEOUT (Demolition)",
	"MELTDOWN (Demolition)",
	"ERUPTION (Escape)",
	"CRADLE (Daily Boss)",
	"THE GAUNTLET (Survival)",
}

local FARM_MISSION_KEY_BY_LABEL: { [string]: string } = {
	["IRONGATE (Wave Defense)"] = "Bunker",
	["DEADWELL (Wave Defense)"] = "Oilfield",
	["WHITEOUT (Demolition)"] = "Pass",
	["MELTDOWN (Demolition)"] = "Lab",
	["ERUPTION (Escape)"] = "Island",
	["CRADLE (Daily Boss)"] = "Cradle",
	["THE GAUNTLET (Survival)"] = "Stadium",
}

local FARM_DIFFICULTY_CHOICES = {
	"Normal (1)",
	"Hard (2)",
	"Nightmare (3)",
	"Extinction (4)",
}

local FARM_DIFFICULTY_NUM: { [string]: number } = {
	["Normal (1)"] = 1,
	["Hard (2)"] = 2,
	["Nightmare (3)"] = 3,
	["Extinction (4)"] = 4,
}

local FARM_MODE_DAILY_ROUTINE = "Auto-Daily Routine (กิจวัตรรายวันครบวงจร)"
local FARM_MODE_CLEAR_ALL = "Auto-Clear All (ไล่เคลียร์ทุกด่านที่ยังไม่ผ่าน)"
local FARM_MODE_CONQUEST = "Conquest War Auto-Push (ลงสงครามพื้นที่เปิด)"
local FARM_MODE_DAILY_RAID = "Daily Raid Auto-Farm (ลง Raid ประจำวัน)"
local FARM_MODE_REPEAT = "Repeat Mission (ฟาร์มด่านที่เลือกวนซ้ำ)"
local FARM_MODE_QUEST = "Auto-Quest & Farm (ทำเควสยิม + ด่านอัตโนมัติ)"

local FARM_MODE_CHOICES = {
	FARM_MODE_DAILY_ROUTINE,
	FARM_MODE_CLEAR_ALL,
	FARM_MODE_CONQUEST,
	FARM_MODE_DAILY_RAID,
	FARM_MODE_REPEAT,
	FARM_MODE_QUEST,
}

local DAILY_AFTER_CLEAR_ALL = "Auto-Clear All (ไล่เคลียร์ทุกด่านที่ยังไม่ผ่าน)"
local DAILY_AFTER_GYM_AFK = "Gym AFK (วาร์ปขึ้นเสื่อ Gym + Auto Click/Rebirth)"
local DAILY_AFTER_CONQUEST = "Conquest War Auto-Push (ช่วยดันพื้นที่สงคราม)"
local DAILY_AFTER_REPEAT = "Repeat Mission (ฟาร์มด่านที่เลือกวนซ้ำ)"
local DAILY_AFTER_STOP = "Stop & Notify (หยุดรอที่ HQ)"

local DAILY_AFTER_CHOICES = {
	DAILY_AFTER_CLEAR_ALL,
	DAILY_AFTER_GYM_AFK,
	DAILY_AFTER_CONQUEST,
	DAILY_AFTER_REPEAT,
	DAILY_AFTER_STOP,
}

local DAILY_CRADLE_DIFF_CHOICES = {
	"Normal (1)",
	"Hard (2)",
	"Nightmare (3)",
	"Extinction (4)",
	"Auto Highest Unlocked",
}

local DAILY_EXT_MAP_CHOICES = {
	"Auto Best Unlocked",
	"ERUPTION (Island)",
	"WHITEOUT (Pass)",
	"IRONGATE (Bunker)",
	"DEADWELL (Oilfield)",
	"MELTDOWN (Lab)",
	"CRADLE (Cradle)",
}

local DAILY_EXT_MAP_KEY: { [string]: string } = {
	["ERUPTION (Island)"] = "Island",
	["WHITEOUT (Pass)"] = "Pass",
	["IRONGATE (Bunker)"] = "Bunker",
	["DEADWELL (Oilfield)"] = "Oilfield",
	["MELTDOWN (Lab)"] = "Lab",
	["CRADLE (Cradle)"] = "Cradle",
}

local CONQUEST_SECTOR_AUTO = "Auto Best (Invaded → Open → Vault < 3)"
local CONQUEST_SECTOR_OPEN = "Open Only (พื้นที่เปิดอยู่เท่านั้น)"
local CONQUEST_SECTOR_ANY = "Any Playable (รวมพื้นที่ปลดปล่อยแล้ว)"

local CONQUEST_SECTOR_MODES = {
	CONQUEST_SECTOR_AUTO,
	CONQUEST_SECTOR_OPEN,
	CONQUEST_SECTOR_ANY,
}

local CONQUEST_DIFF_EXT = "Extinction (4 • +3 Push)"
local CONQUEST_DIFF_NM = "Nightmare (3 • +1 Push)"

local CONQUEST_DIFF_CHOICES = {
	CONQUEST_DIFF_EXT,
	CONQUEST_DIFF_NM,
}

local DAILY_RAID_BOTH = "Auto Both (Nightmare → Extinction)"
local DAILY_RAID_NM = "Nightmare Only (3)"
local DAILY_RAID_EXT = "Extinction Only (4)"

local DAILY_RAID_TARGET_CHOICES = {
	DAILY_RAID_BOTH,
	DAILY_RAID_NM,
	DAILY_RAID_EXT,
}

local KITE_ORBIT_SMART = "Smart 360° Orbital (วนหลบ + หนีมุมอับ)"
local KITE_ORBIT_RETREAT = "Pure Retreat (ถอยห่างอย่างเดียว)"
local KITE_ORBIT_TIGHT = "Tight Objective Kite (วนรอบจุดภารกิจ)"

local KITE_ORBIT_MODES = {
	KITE_ORBIT_SMART,
	KITE_ORBIT_RETREAT,
	KITE_ORBIT_TIGHT,
}

local QUEST_WEAPON_CLASS_BY_STAT: { [string]: string } = {
	KillsRifle = "Rifle",
	KillsSMG = "SMG",
	KillsShotgun = "Shotgun",
	KillsLMG = "LMG",
	KillsSniper = "Sniper",
}

local QUEST_GUN_MAX_STARS_BY_STAT: { [string]: number } = {
	KillsGunUpTo2 = 2,
	KillsGunUpTo3 = 3,
}

local QUEST_OP_MAX_STARS_BY_STAT: { [string]: number } = {
	ExtractsOpUpTo1 = 1,
	ExtractsOpUpTo2 = 2,
	ExtractsOpUpTo3 = 3,
}

local AUTO_CLEAR_MAX_DIFF_CHOICES = {
	"Normal เท่านั้น (1)",
	"ถึง Hard (1-2)",
	"ถึง Nightmare (1-3)",
	"ถึง Extinction (ครบทุกระดับ 1-4)",
}

local AUTO_CLEAR_MAX_DIFF_NUM: { [string]: number } = {
	["Normal เท่านั้น (1)"] = 1,
	["ถึง Hard (1-2)"] = 2,
	["ถึง Nightmare (1-3)"] = 3,
	["ถึง Extinction (ครบทุกระดับ 1-4)"] = 4,
}

local DIFF_SHORT_BADGE = { "N", "H", "NM", "EX" }

local ACTIVE_CODES = {
	"HAPPYHOLIDAYS",
	"ILIKEZOMBIES",
	"70KEVENT",
}

local CRATE_TIERS = { "Standard", "Military", "Prototype", "Mutagen", "Mythic" }

local IMPLANT_PRESET_BALANCED = "Balanced DPS (Boss & Wave)"
local IMPLANT_PRESET_BOSS = "Pure Boss / Headshot DPS"
local IMPLANT_PRESET_AOE = "Wave Clear / AoE Swarm"
local IMPLANT_PRESET_TANK = "Survival / Tank (Wave 40+)"

local IMPLANT_PRESET_CHOICES = {
	IMPLANT_PRESET_BALANCED,
	IMPLANT_PRESET_BOSS,
	IMPLANT_PRESET_AOE,
	IMPLANT_PRESET_TANK,
}

local IMPLANT_SCRAP_EPIC = "Epic Only (Tier 3)"
local IMPLANT_SCRAP_EPIC_LOW_LEG = "Epic + Low Legendary (T3 + Weak T4)"

local IMPLANT_SCRAP_CHOICES = {
	IMPLANT_SCRAP_EPIC,
	IMPLANT_SCRAP_EPIC_LOW_LEG,
}

local IMPLANT_LOCK_MYTHIC = "Mythic Only (Tier 5)"
local IMPLANT_LOCK_LEG_MYTHIC = "Legendary & Mythic (Tier 4-5)"

local IMPLANT_LOCK_CHOICES = {
	IMPLANT_LOCK_MYTHIC,
	IMPLANT_LOCK_LEG_MYTHIC,
}

local RUSH_MODE_ONLY_CURLING = "เฉพาะตอนยกเวทบนเสื่อ (ไม่เสียบัฟเปล่า)"
local RUSH_MODE_AUTO_MAT = "วาร์ปขึ้นเสื่อ + กดรับ Rush อัตโนมัติ (HQ)"
local RUSH_MODE_IMMEDIATE = "กดรับทันทีเมื่ออยู่ HQ"

local RUSH_MODE_CHOICES = {
	RUSH_MODE_ONLY_CURLING,
	RUSH_MODE_AUTO_MAT,
	RUSH_MODE_IMMEDIATE,
}

local SKILL_PRESETS: { [string]: { string } } = {
	["Gym & Farm"] = {
		"Conditioning", "Bounty", "PowerClicks", "GymRat", "MuscleMemory", "Scholar", "Payday",
		"Reroll", "TreasureHunter", "DoubleDraft", "Lucky",
	},
	["Full DPS"] = {
		"Conditioning", "Firepower", "HairTrigger", "QuickHands", "Deadeye", "DeepMags",
		"GiantSlayer", "FirstStrike", "FragRounds", "MetalJacket", "Executioner", "Rampage",
	},
	["Survival & Tank"] = {
		"Conditioning", "Toughness", "SecondWind", "IronSkin", "TitanFrame", "Recovery",
		"Painkillers", "Siphon", "Vampire", "BlastGuard", "HardShell", "FirstAid",
	},
	["Tactics & Abilities"] = {
		"Conditioning", "Amplifier", "Focus", "Overdrive", "Bloodrush", "FleetFoot",
		"Momentum", "Volatile", "Gadgeteer", "Reflex", "Stockpile", "StaticField",
	},
	["Auto Any Open"] = {},
}

local HIGH_VALUE_UPGRADE_CARDS: { [string]: number } = {
	Damage = 18,
	Headshot = 15,
	FireRate = 14,
	Magazine = 12,
	Leech = 11,
	Reload = 10,
	Pierce = 10,
}

-- Precomputed 16 evenly spaced horizontal directions for Auto-Walk / Safe-Zone steering
local DODGE_DIRS: { Vector3 } = {}
for i = 0, 15 do
	local ang = (i / 16) * math.pi * 2
	table.insert(DODGE_DIRS, Vector3.new(math.cos(ang), 0, math.sin(ang)))
end

-- Precomputed 32 evenly spaced 360° directions (every 11.25°) for High-Precision Smart Kiting 360°
local KITE_DIRS_32: { Vector3 } = {}
for i = 0, 31 do
	local ang = (i / 32) * math.pi * 2
	table.insert(KITE_DIRS_32, Vector3.new(math.cos(ang), 0, math.sin(ang)))
end

local DANGER_COLORS: { [string]: Color3 } = {
	Acid = Color3.fromRGB(140, 255, 70),
	Sludge = Color3.fromRGB(170, 235, 50),
	Pool = Color3.fromRGB(110, 255, 110),
	Shell = Color3.fromRGB(255, 120, 48),
	Blast = Color3.fromRGB(255, 70, 56),
	Rock = Color3.fromRGB(255, 190, 110),
	Pounce = Color3.fromRGB(255, 196, 120),
	Storm = Color3.fromRGB(130, 200, 255),
	Frost = Color3.fromRGB(150, 230, 255),
	Lance = Color3.fromRGB(255, 60, 80),
	Quake = Color3.fromRGB(255, 150, 70),
	Beam = Color3.fromRGB(255, 64, 64),
}

local DANGER_URGENCY: { [string]: number } = {
	Blast = 4.6,
	Shell = 4.5,
	Beam = 4.8,
	Quake = 4.4,
	Acid = 4.2,
	Sludge = 4.2,
	Pool = 4.0,
	Rock = 4.0,
	Pounce = 4.0,
	Lance = 4.3,
	Storm = 3.8,
	Frost = 3.6,
}

local IGNORED_PROMPT_NAMES: { [string]: boolean } = {
	Revive = true,
	TrainPrompt = true,
	TreePrompt = true,
	Operations = true,
}

type RouteNode = { p: Vector3, s: number }

local function lerpAngle(a: number, b: number, alpha: number): number
	local diff = (b - a + math.pi) % (math.pi * 2) - math.pi
	return a + diff * alpha
end

local function isUserHoldingWasd(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.W)
		or UserInputService:IsKeyDown(Enum.KeyCode.A)
		or UserInputService:IsKeyDown(Enum.KeyCode.S)
		or UserInputService:IsKeyDown(Enum.KeyCode.D)
end

local function hasItemLanded(item: Instance): boolean
	local land = tonumber(item:GetAttribute("Land"))
	if land == nil then
		return true
	end
	return land <= workspace:GetServerTimeNow() + 0.05
end

local function getItemWorldPos(item: Instance): Vector3?
	if item:IsA("Model") then
		local ok, cf = pcall(function()
			return item:GetPivot()
		end)
		if ok and typeof(cf) == "CFrame" then
			return cf.Position
		end
		local pp = item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)
		return if pp then pp.Position else nil
	elseif item:IsA("BasePart") then
		return item.Position
	end
	local bp = item:FindFirstChildWhichIsA("BasePart", true)
	return if bp then bp.Position else nil
end

local function getAllSupplyModels(): { Instance }
	local models: { Instance } = {}
	local seenModel: { [Instance]: boolean } = {}
	for _, m in ipairs(CollectionService:GetTagged("SupplyDrop")) do
		if m.Parent and not seenModel[m] then
			seenModel[m] = true
			table.insert(models, m)
		end
	end
	local supplyFolder = workspace:FindFirstChild("ZY_Supply")
	if supplyFolder then
		for _, m in ipairs(supplyFolder:GetChildren()) do
			if m.Parent and not seenModel[m] then
				seenModel[m] = true
				table.insert(models, m)
			end
		end
	end
	return models
end

local function getPromptWorldPos(prompt: ProximityPrompt): Vector3?
	local p = prompt.Parent
	if not p then
		return nil
	end
	if p:IsA("BasePart") then
		return p.Position
	elseif p:IsA("Attachment") then
		return p.WorldPosition
	elseif p:IsA("Model") then
		return p:GetPivot().Position
	end
	local ancPart = prompt:FindFirstAncestorWhichIsA("BasePart")
	if ancPart then
		return ancPart.Position
	end
	local ancModel = prompt:FindFirstAncestorWhichIsA("Model")
	if ancModel then
		return ancModel:GetPivot().Position
	end
	return nil
end

local function findActiveSafeZones(): { { pos: Vector3, radius: number } }
	local zones: { { pos: Vector3, radius: number } } = {}
	local folder = workspace:FindFirstChild("ZY_Telegraphs")
	if not folder then
		return zones
	end
	for _, parentInst in ipairs(folder:GetChildren()) do
		if parentInst:IsA("BasePart") then
			for _, sub in ipairs(parentInst:GetChildren()) do
				if sub:IsA("BasePart") then
					local bb = sub:FindFirstChildOfClass("BillboardGui")
					if bb then
						local isSafe = false
						for _, lbl in ipairs(bb:GetChildren()) do
							if lbl:IsA("TextLabel") and lbl.Text == "SAFE" then
								isSafe = true
								break
							end
						end
						if isSafe then
							local safeR = 8
							local sphere = sub:FindFirstChildOfClass("SphereHandleAdornment")
							if sphere then
								safeR = sphere.Radius
							else
								for _, cyl in ipairs(sub:GetChildren()) do
									if cyl:IsA("CylinderHandleAdornment") and cyl.InnerRadius > 0 then
										safeR = cyl.Radius
										break
									end
								end
							end
							table.insert(zones, { pos = sub.Position, radius = safeR })
						end
					end
				end
			end
		end
	end
	return zones
end

local function routeProject(nodes: { RouteNode }, pos: Vector3): (number, number)
	local bestDist = math.huge
	local bestS = 0
	for i = 1, #nodes - 1 do
		local a = nodes[i].p
		local b = nodes[i + 1].p
		local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local ap = Vector3.new(pos.X - a.X, 0, pos.Z - a.Z)
		local abLenSq = ab:Dot(ab)
		local tFrac = if abLenSq > 0.001 then math.clamp(ap:Dot(ab) / abLenSq, 0, 1) else 0
		local closest = ab * tFrac
		local dist = (ap - closest).Magnitude
		if dist < bestDist then
			bestDist = dist
			bestS = nodes[i].s + tFrac * (nodes[i + 1].s - nodes[i].s)
		end
	end
	return bestS, bestDist
end

local function routeSample(nodes: { RouteNode }, targetS: number): Vector3
	local total = #nodes
	if total == 0 then
		return Vector3.zero
	end
	if targetS <= nodes[1].s then
		return nodes[1].p
	end
	if targetS >= nodes[total].s then
		return nodes[total].p
	end
	for i = 1, total - 1 do
		local n1 = nodes[i]
		local n2 = nodes[i + 1]
		if targetS <= n2.s or i == total - 1 then
			local alpha = math.clamp((targetS - n1.s) / math.max(0.01, n2.s - n1.s), 0, 1)
			return n1.p:Lerp(n2.p, alpha)
		end
	end
	return nodes[total].p
end

local function safeRequire(inst: Instance?): any
	if not inst or not inst:IsA("ModuleScript") then
		return nil
	end
	local ok, mod = pcall(require, inst)
	if ok then
		return mod
	end
	return nil
end

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }
local function formatNum(n: number): string
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return "0"
	end
	local neg = n < 0
	local v = math.floor(math.abs(n))
	if v < 1000 then
		return (if neg then "-" else "") .. tostring(v)
	end
	local tier = math.clamp(math.floor(math.log10(v) / 3), 1, #SUFFIXES)
	return string.format("%s%.2f%s", if neg then "-" else "", v / (10 ^ (tier * 3)), SUFFIXES[tier])
end

local function formatDuration(seconds: number): string
	if seconds <= 0 or seconds ~= seconds or seconds == math.huge then
		return "--"
	end
	local s = math.floor(seconds)
	local m = math.floor(s / 60)
	local rem = s % 60
	if m >= 60 then
		local h = math.floor(m / 60)
		return string.format("%dh %dm", h, m % 60)
	elseif m > 0 then
		return string.format("%dm %ds", m, rem)
	end
	return string.format("%ds", rem)
end

local function parseCratesAttr(raw: any): { [string]: number }
	local out: { [string]: number } = {
		Standard = 0,
		Military = 0,
		Prototype = 0,
		Mutagen = 0,
		Mythic = 0,
	}
	if type(raw) ~= "string" then
		return out
	end
	for tier, countStr in string.gmatch(raw, "(%w+)=(%d+)") do
		out[tier] = tonumber(countStr) or 0
	end
	return out
end

local function getDefaultState(universalDefaults: { [string]: any }): { [string]: any }
	local s: { [string]: any } = {
		-- HQ Gym (Safe defaults: Auto Click + Auto Rebirth + Free Rush ON; everything else OFF)
		autoClick = true,
		autoRebirth = true,
		clicksPerSec = 8,
		rebirthNotify = true,
		autoJoinMat = false,
		preferHeavyGymMat = true,
		autoClaimFreeRush = true,
		rushClaimMode = RUSH_MODE_ONLY_CURLING,
		rushPauseDeploy = false,
		autoSpendSkills = false,
		skillPreset = "Gym & Farm",

		-- Rewards, Events, Guild Quests & Per-Tier Crate Opener
		autoClaimRewards = false,
		autoClaimEvents = false,
		autoClaimGuildQuests = true,
		autoClaimTreeGift = true,
		autoCollectPresents = true,
		autoOpenCrates = false,
		crateOpenStandard = false,
		crateOpenMilitary = false,
		crateOpenPrototype = false,
		crateOpenMutagen = false,
		crateOpenMythic = false,

		-- Implants Manager & Reforge AI (v3.7–v3.8)
		autoOpenImplantCases = false,
		implantOpenStandard = true,
		implantOpenElite = false,
		implantOpenMythic = false,
		autoLockHighImplants = true,
		implantLockTierMode = IMPLANT_LOCK_MYTHIC,
		autoScrapWeakImplants = false,
		implantScrapMode = IMPLANT_SCRAP_EPIC,
		autoResolveImplantOffer = true,
		implantBuildPreset = IMPLANT_PRESET_BALANCED,
		implantApplyAllOps = true,

		-- Combat (Missions & Range)
		autoSelfRevive = true,
		noRecoil = false,
		noShake = false,
		noSpread = false,
		rapidFire = true,
		rapidFireMult = 1.5,
		forceFullAuto = true,
		instantEquip = true,
		noWeaponSlow = false,
		fastMelee = false,
		autoFire = false,
		autoReload = false,
		fastReload = true,
		fastReloadSpeed = 3.0,
		autoSwitchWeapon = true,
		autoMelee = false,
		autoMeleeRange = 6.5,
		aimbotEnabled = false,
		aimbotMode = "Soft Aim (Smooth)",
		aimbotActivation = "Hold Right Click (ADS)",
		aimbotPart = "Head (Headshot)",
		aimbotPriority = "Closest",
		aimbotClosest360 = true,
		aimbotMaxRange = 250,
		aimbotSmooth = 7,
		aimbotFov = 180,
		aimbotShowFov = false,
		aimbotWallCheck = true,
		autoAbilityQ = false,
		autoAbilityE = false,
		autoGadget = false,

		-- Auto-Dodge Zombie Skills & Smart Kiting 360° (Extinction / Wave 40+)
		autoDodge = true,
		autoDodgeMargin = 5,
		autoDodgeZombies = false,
		autoKiteDistance = 12,
		autoDodgeVisual = true,
		smartKiteEnabled = false,
		smartKiteAutoInMaster = true,
		smartKiteDistance = 16,
		smartKiteBossMargin = 8,
		smartKiteOrbitMode = KITE_ORBIT_SMART,
		smartKitePredictive = true,
		smartKiteAntiCorner = true,
		smartKiteAntiStuckBlink = true,
		smartKiteYieldWasd = true,

		-- Auto-Daily Routine (Rewards → CRADLE → Extinction → THE GAUNTLET W30 → Auto-Clear / Gym AFK)
		dailyDoCradle = true,
		dailyCradleDiff = "Normal (1)",
		dailyDoExtinction = true,
		dailyExtinctionMap = "Auto Best Unlocked",
		dailyDoGauntlet = true,
		dailyGauntletTargetWave = 30,
		dailyDoRaid = false,
		dailyDoConquest = false,
		dailyAfterMode = DAILY_AFTER_CLEAR_ALL,

		-- Smart Quest Loadout (Auto Weapon & Operator Swap at HQ + Auto-Restore Main Loadout)
		smartQuestLoadout = false,
		smartQuestIncludeWeekly = true,
		smartQuestAutoRestore = true,
		smartQuestSwitchPistolInMission = true,
		smartQuestMainClass = "",
		smartQuestMainPrimary = "",
		smartQuestMainSecondary = "",
		smartQuestSwapped = false,

		-- Auto Special Modes (Conquest War & Daily Raid)
		conquestSectorMode = CONQUEST_SECTOR_AUTO,
		conquestDiff = CONQUEST_DIFF_EXT,
		dailyRaidTarget = DAILY_RAID_BOTH,

		-- Missions Deep Pro Automation + Auto-Farm / Auto-Clear All / Remote Blink-Collect
		autoFarmMaster = false,
		farmMode = FARM_MODE_CLEAR_ALL,
		autoClearMaxDiff = "ถึง Extinction (ครบทุกระดับ 1-4)",
		autoClearIncludeDaily = true,
		autoClearRetryOnFail = true,
		remoteBlinkCollect = true,
		autoCollectCaches = true,
		autoCollectAmmoDrops = false,
		autoMissionWalk = true,
		autoWalkSupply = true,
		autoInteractF = true,
		autoWalkYieldWasd = true,
		autoWalkVisual = true,
		autoDeployFromHq = false,
		autoQuestHqGym = true,
		farmMissionLabel = "IRONGATE (Wave Defense)",
		farmDifficultyLabel = "Normal (1)",
		autoFastForward = false,
		autoPickUpgrade = false,
		upgradeMode = "Smart Best Rarity",
		autoRerollUpgrade = false,
		autoCollectLoot = true,
		autoRevive = false,
		autoContinueRest = false,
		autoReplayMission = false,

		-- ESP & Danger Zones
		zombieEsp = false,
		bossHighlight = true,
		zombieTracers = false,
		espMaxDistance = 260,
		lootEsp = false,
		dangerEsp = false,
	}
	for k, v in pairs(universalDefaults) do
		s[k] = v
	end
	return s
end

function OperationZDay.Init(ctx: any)
	local WindUI = ctx.WindUI
	local Config = ctx.Config
	local I18n = ctx.I18n
	local UF = ctx.UniversalFeatures
	local Webhook = ctx.Webhook
	local t = I18n.t
	local entry = ctx.GameEntry
	local g = Config.LoadGlobal()

	local lp = Players.LocalPlayer
	local Remotes = ReplicatedStorage:WaitForChild("Remotes")
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local SharedConfig = Shared:WaitForChild("Config")

	-- Game RemoteEvents
	local GymRemote = Remotes:FindFirstChild("Gym") :: RemoteEvent?
	local RewardsRemote = Remotes:FindFirstChild("Rewards") :: RemoteEvent?
	local EventRemote = Remotes:FindFirstChild("Event") :: RemoteEvent?
	local CodesRemote = Remotes:FindFirstChild("Codes") :: RemoteEvent?
	local ShopRemote = Remotes:FindFirstChild("Shop") :: RemoteEvent?
	local LootRemote = Remotes:FindFirstChild("Loot") :: RemoteEvent?
	local FastForwardRemote = Remotes:FindFirstChild("FastForward") :: RemoteEvent?
	local ReloadRemote = Remotes:FindFirstChild("Reload") :: RemoteEvent?
	local AbilityRemote = Remotes:FindFirstChild("Ability") :: RemoteEvent?
	local GadgetRemote = Remotes:FindFirstChild("Gadget") :: RemoteEvent?
	local UpgradeDraftRemote = Remotes:FindFirstChild("UpgradeDraft") :: RemoteEvent?
	local ReplayRemote = Remotes:FindFirstChild("Replay") :: RemoteEvent?
	local ContinueRemote = Remotes:FindFirstChild("Continue") :: RemoteEvent?
	local MissionResultRemote = Remotes:FindFirstChild("MissionResult") :: RemoteEvent?
	local BoardRemote = Remotes:FindFirstChild("Board") :: RemoteEvent?
	local PlayRemote = Remotes:FindFirstChild("Play") :: RemoteEvent?
	local LeaveRemote = Remotes:FindFirstChild("Leave") :: RemoteEvent?
	local ConquestRemote = Remotes:FindFirstChild("Conquest") :: RemoteEvent?
	local RaidRemote = Remotes:FindFirstChild("Raid") :: RemoteEvent?
	local SelectClassRemote = Remotes:FindFirstChild("SelectClass") :: RemoteEvent?

	-- Game Shared & Client Modules
	local NetMod = safeRequire(Shared:FindFirstChild("Net"))
	local CombatMod = safeRequire(Shared:FindFirstChild("Combat"))
	local WorldMod = safeRequire(Shared:FindFirstChild("World"))
	local RotationMod = safeRequire(Shared:FindFirstChild("Rotation"))
	local StrengthCfg = safeRequire(SharedConfig:FindFirstChild("Strength"))
	local PlacesCfg = safeRequire(SharedConfig:FindFirstChild("Places"))
	local AbilitiesCfg = safeRequire(SharedConfig:FindFirstChild("Abilities"))
	local EventsCfg = safeRequire(SharedConfig:FindFirstChild("Events"))
	local UpgradesCfg = safeRequire(SharedConfig:FindFirstChild("Upgrades"))
	local WeaponsCfg = safeRequire(SharedConfig:FindFirstChild("Weapons"))
	local OperatorCfg = safeRequire(SharedConfig:FindFirstChild("Operator"))
	local RewardsCfg = safeRequire(SharedConfig:FindFirstChild("Rewards"))
	local LootCfg = safeRequire(SharedConfig:FindFirstChild("Loot"))
	local ConquestCfg = safeRequire(SharedConfig:FindFirstChild("Conquest"))
	local MissionsCfg = safeRequire(SharedConfig:FindFirstChild("Missions"))
	local DifficultyCfg = safeRequire(SharedConfig:FindFirstChild("Difficulty"))

	local ps = lp:FindFirstChild("PlayerScripts")
	local clientFolder = ps and ps:FindFirstChild("Client")
	local CameraController = safeRequire(clientFolder and clientFolder:FindFirstChild("CameraController"))
	local WeaponController = safeRequire(clientFolder and clientFolder:FindFirstChild("WeaponController"))
	local ZombieRenderer = safeRequire(clientFolder and clientFolder:FindFirstChild("ZombieRenderer"))
	local UpgradesMod = safeRequire(clientFolder and clientFolder:FindFirstChild("Upgrades"))
	local DangerMod = safeRequire(clientFolder and clientFolder:FindFirstChild("Danger"))
	local MissionMod = safeRequire(clientFolder and clientFolder:FindFirstChild("Mission"))

	local isMissions = if PlacesCfg and type(PlacesCfg.isMissions) == "function"
		then PlacesCfg.isMissions()
		else (game.PlaceId == 83114359505103)

	-- Lifecycle & Config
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

	-- ============================================================
	--  Create WindUI Window
	-- ============================================================
	local Window = WindUI:CreateWindow({
		Title = "Newsoyes Hub  •  Z-Day",
		Author = "Team Newsoyes",
		Icon = "crown",
		Folder = "NewsoyesHub",
		Size = UDim2.fromOffset(650, 465),
		MinSize = Vector2.new(520, 360),
		MaxSize = Vector2.new(920, 660),
		Transparent = true,
		Theme = g.theme or "Newsoyes Cyber",
		Resizable = true,
		SideBarWidth = 162,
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
		Title = if isMissions then "MISSIONS" else "HQ",
		Icon = if isMissions then "swords" else "house",
		Color = if isMissions then Color3.fromHex("#F97316") else Color3.fromHex("#7C4DFF"),
	})

	local StatusTag = Window:Tag({
		Title = "ACTIVE",
		Icon = "activity",
		Color = Color3.fromHex("#22C55E"),
	})

	-- Attach Mini-HUD Watermark & Dynamic Crosshair Overlay
	local overlay = ctx.HudOverlay.Attach(maid, {
		watermarkEnabled = g.watermarkEnabled ~= false,
		watermarkPosition = g.watermarkPosition or "TopRight",
		crosshairEnabled = g.crosshairEnabled == true,
		accentColor = ctx.Themes.GetAccent(g.theme),
		version = entry.version,
	})

	-- ============================================================
	--  Game State & Helpers
	-- ============================================================
	local sessionStartClock = os.clock()
	local startRebirths = (lp:GetAttribute("Rebirths") :: number?) or 0
	local curlTimestamps: { number } = {}
	local lastRebirthAttempt = 0
	local lastSkillSpend = 0
	local lastStrengthSample = { t = os.clock(), v = (lp:GetAttribute("Strength") :: number?) or 0 }
	local strengthPerSec = 0
	local latestEtaStr = "--"
	local latestDraftChoices: { any }? = nil
	local latestDraftId: any = nil
	local companionRef: any = nil
	local V37: { [string]: any } = {
		ImplantsRemote = Remotes:FindFirstChild("Implants") :: RemoteEvent?,
		GuildRemote = Remotes:FindFirstChild("Guild") :: RemoteEvent?,
		RobuxRemote = Remotes:FindFirstChild("Robux") :: RemoteEvent?,
		ImplantsCfg = safeRequire(SharedConfig:FindFirstChild("Implants")),
		GuildCfg = safeRequire(SharedConfig:FindFirstChild("Guild")),
		RobuxCfg = safeRequire(SharedConfig:FindFirstChild("Robux")),
		GadgetsCfg = safeRequire(SharedConfig:FindFirstChild("Gadgets")),
		WeekendCfg = safeRequire(SharedConfig:FindFirstChild("Weekend")),
		sharedGenv = if type(getgenv) == "function" then getgenv() else {},
		gadgetShotSeq = 0,
		downedSince = nil :: number?,
		lastSelfReviveTry = 0,
		lastRushClaimTry = 0,
		rushBackoffUntil = 0,
		rushNeedsGroup = false,
		rushBurstStartRebirths = nil :: number?,
		rushWasActive = false,
		lastImplantTick = 0,
		lastAmmoCratePlace = 0,
		lastTreeGiftTry = 0,
		reforgeBusy = false,
		ImplantsCard = nil :: any,
		EventTrackCard = nil :: any,
		DiagnosticsCard = nil :: any,
		ensureUiIdentity = function()
			if type(setthreadidentity) == "function" then
				pcall(setthreadidentity, 8)
			end
		end,
		safeNotify = function(opts: { [string]: any })
			if type(setthreadidentity) == "function" then
				pcall(setthreadidentity, 8)
			end
			pcall(function()
				WindUI:Notify(opts)
			end)
		end,
	}

	local function isCurling(): boolean
		local ch = lp.Character
		return ch ~= nil and ch:GetAttribute("Curling") == true
	end

	local function getGymStats()
		local strength = (lp:GetAttribute("Strength") :: number?) or 0
		local strengthLevel = (lp:GetAttribute("StrengthLevel") :: number?)
			or (if StrengthCfg then StrengthCfg.level(strength) else 0)
		local rebirthAt = (lp:GetAttribute("RebirthAt") :: number?)
			or (if StrengthCfg then StrengthCfg.First else 10)
		local rebirths = (lp:GetAttribute("Rebirths") :: number?) or 0
		local skillPoints = (lp:GetAttribute("SkillPoints") :: number?) or 0
		local maxRebirths = (StrengthCfg and StrengthCfg.MaxRebirths) or 130
		local canRebirth = strengthLevel >= rebirthAt
			and (if StrengthCfg then StrengthCfg.canRebirth(rebirths) else (rebirths < maxRebirths))
		local targetStrength = if StrengthCfg and type(StrengthCfg.need) == "function"
			then StrengthCfg.need(rebirthAt)
			else 0
		return {
			strength = strength,
			strengthLevel = strengthLevel,
			rebirthAt = rebirthAt,
			rebirths = rebirths,
			skillPoints = skillPoints,
			maxRebirths = maxRebirths,
			canRebirth = canRebirth,
			targetStrength = targetStrength,
			curling = isCurling(),
			credits = (lp:GetAttribute("Credits") :: number?) or 0,
			bells = (lp:GetAttribute("Bells") :: number?) or 0,
			operatorLevel = (lp:GetAttribute("Level") :: number?) or 1,
			crates = parseCratesAttr(lp:GetAttribute("Crates")),
		}
	end

	local function getCurlsPerSec(): number
		local now = os.clock()
		while curlTimestamps[1] and (now - curlTimestamps[1] > 5) do
			table.remove(curlTimestamps, 1)
		end
		return #curlTimestamps / 5
	end

	local function tryRebirth(manual: boolean?): boolean
		if not maid:IsAlive() or not GymRemote then
			return false
		end
		if not manual and not (state.autoRebirth or state.autoFarmMaster) then
			return false
		end

		local s = getGymStats()
		if not s.canRebirth then
			if manual then
				local rem = math.max(0, s.rebirthAt - s.strengthLevel)
				WindUI:Notify({
					Title = "Rebirth",
					Content = if s.rebirths >= s.maxRebirths
						then "ครบจำนวน Rebirth สูงสุดแล้ว (" .. tostring(s.maxRebirths) .. ")"
						else string.format("ยังไม่ถึงเป้า — เหลืออีก %d เลเวล (Lv.%d / %d)", rem, s.strengthLevel, s.rebirthAt),
					Icon = "info",
					Duration = 3,
				})
			end
			return false
		end

		local now = os.clock()
		if not manual and (now - lastRebirthAttempt < 1.0) then
			return false
		end
		lastRebirthAttempt = now
		GymRemote:FireServer("Rebirth")

		local newRebirth = s.rebirths + 1
		local nextTarget = if StrengthCfg and type(StrengthCfg.rebirthAt) == "function"
			then StrengthCfg.rebirthAt(newRebirth)
			else (s.rebirthAt + 3)

		if state.rebirthNotify or manual then
			WindUI:Notify({
				Title = "Newsoyes  •  Rebirth!",
				Content = string.format("รีเบิร์ดรอบที่ %d แล้ว (+%d Skill Points)", newRebirth, (StrengthCfg and StrengthCfg.RebirthPoints) or 3),
				Icon = "sparkles",
				Duration = 3.5,
			})
		end

		if companionRef then
			companionRef.SendEvent("rebirth", string.format("Rebirth #%d สำเร็จ! (เป้าถัดไป Lv.%d)", newRebirth, nextTarget), {
				rebirths = newRebirth,
			})
		end

		-- Discord Webhook notification
		if g.webhookEnabled and Webhook.IsValidUrl(g.webhookUrl) then
			local every = tonumber(g.webhookRebirthEvery) or 1
			if every > 0 and (newRebirth % every == 0) then
				Webhook.SendRebirth(g.webhookUrl, {
					rebirths = newRebirth,
					maxRebirths = s.maxRebirths,
					skillPoints = s.skillPoints + ((StrengthCfg and StrengthCfg.RebirthPoints) or 3),
					nextTarget = nextTarget,
					sessionGained = math.max(1, newRebirth - startRebirths),
				})
			end
		end
		return true
	end

	local function teleportToCFrame(cf: CFrame): boolean
		local ch = lp.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return false
		end
		hrp.CFrame = cf
		return true
	end

	local function findOpenGymStation(): (BasePart?, ProximityPrompt?)
		local stations = CollectionService:GetTagged("GymStation")
		local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local ownsHeavy = lp:GetAttribute("PassHeavy") == true and state.preferHeavyGymMat ~= false
		local bestHeavyPart: BasePart? = nil
		local bestHeavyPrompt: ProximityPrompt? = nil
		local bestHeavyDist = math.huge
		local bestNormPart: BasePart? = nil
		local bestNormPrompt: ProximityPrompt? = nil
		local bestNormDist = math.huge

		for _, inst in ipairs(stations) do
			if inst:IsA("BasePart") then
				local isHeavy = inst:GetAttribute("Heavy") == true
				if not isHeavy or ownsHeavy then
					local promptAt = inst:FindFirstChild("PromptAt")
					local prompt = promptAt and promptAt:FindFirstChild("TrainPrompt") :: ProximityPrompt?
					if prompt and prompt.Enabled then
						local d = if myHrp then (inst.Position - myHrp.Position).Magnitude else 0
						if isHeavy then
							if d < bestHeavyDist then
								bestHeavyDist = d
								bestHeavyPart = inst
								bestHeavyPrompt = prompt
							end
						else
							if d < bestNormDist then
								bestNormDist = d
								bestNormPart = inst
								bestNormPrompt = prompt
							end
						end
					end
				end
			end
		end
		if bestHeavyPart then
			return bestHeavyPart, bestHeavyPrompt
		end
		return bestNormPart, bestNormPrompt
	end

	local function joinGymMatNow(): boolean
		if isMissions then
			return false
		end
		if isCurling() then
			return true
		end
		local part, prompt = findOpenGymStation()
		if not part then
			return false
		end
		teleportToCFrame(part.CFrame + Vector3.new(0, 3.2, 0))
		task.wait(0.2)
		if prompt and type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, prompt)
		end
		return true
	end

	local function spendOneSkillPoint(silent: boolean?): boolean
		if not StrengthCfg or not GymRemote then
			return false
		end
		local sp = (lp:GetAttribute("SkillPoints") :: number?) or 0
		if sp <= 0 then
			return false
		end
		local owned = StrengthCfg.decode(lp:GetAttribute("Skills"))
		local order = SKILL_PRESETS[state.skillPreset] or {}

		local function canBuy(skillKey: string): boolean
			if not StrengthCfg.Skills[skillKey] then
				return false
			end
			local curRank = owned[skillKey] or 0
			local maxRank = StrengthCfg.ranksOf(skillKey)
			if curRank >= maxRank then
				return false
			end
			if not StrengthCfg.isOpen(skillKey, owned) then
				return false
			end
			return sp >= StrengthCfg.cost(skillKey)
		end

		for _, skillKey in ipairs(order) do
			if canBuy(skillKey) then
				GymRemote:FireServer("Rank", skillKey)
				if not silent then
					WindUI:Notify({
						Title = "Auto Skill Tree",
						Content = string.format("อัปเกรด %s (+1) ใช้ %d แต้ม", StrengthCfg.Skills[skillKey].DisplayName or skillKey, StrengthCfg.cost(skillKey)),
						Icon = "sparkles",
						Duration = 2.5,
					})
				end
				return true
			end
		end

		if state.skillPreset == "Auto Any Open" then
			local bestKey: string? = nil
			local bestCost = math.huge
			for skillKey in pairs(StrengthCfg.Skills) do
				if canBuy(skillKey) then
					local c = StrengthCfg.cost(skillKey)
					if c < bestCost then
						bestCost = c
						bestKey = skillKey
					end
				end
			end
			if bestKey then
				GymRemote:FireServer("Rank", bestKey)
				if not silent then
					WindUI:Notify({
						Title = "Auto Skill Tree",
						Content = string.format("อัปเกรด %s (+1)", StrengthCfg.Skills[bestKey].DisplayName or bestKey),
						Icon = "sparkles",
						Duration = 2.5,
					})
				end
				return true
			end
		end

		return false
	end

	local function claimAllRewardsAndChallenges(): number
		if not RewardsRemote then
			return 0
		end
		local claimed = 0
		if lp:GetAttribute("DailyReady") == true then
			RewardsRemote:FireServer("Claim")
			claimed += 1
		end
		-- Free Favorite Reward (+1 Mutagen Vault + 2,500 Credits when prompt unlocked)
		if lp:GetAttribute("FavoriteAsk") == true and lp:GetAttribute("Favorited") ~= true then
			RewardsRemote:FireServer("Favorite")
			claimed += 1
		end
		local rawChallenges = lp:GetAttribute("Challenges")
		if type(rawChallenges) == "string" and rawChallenges ~= "" then
			local ok, data = pcall(function()
				return HttpService:JSONDecode(rawChallenges)
			end)
			if ok and type(data) == "table" then
				for _, bucket in ipairs({ "Daily", "Weekly", "Vault" }) do
					local list = data[bucket]
					if type(list) == "table" then
						for idx, entryRow in ipairs(list) do
							if type(entryRow) == "table" and entryRow[3] == true and entryRow[4] == false then
								RewardsRemote:FireServer("Quest", bucket, idx)
								claimed += 1
							end
						end
					end
				end
			end
		end
		-- Also claim completed Guild Quests if player is in a Guild
		if state.autoClaimGuildQuests ~= false and V37.GuildRemote then
			local rawGq = lp:GetAttribute("GuildQuests")
			if type(rawGq) == "string" and rawGq ~= "" then
				local okGq, gqData = pcall(function()
					return HttpService:JSONDecode(rawGq)
				end)
				if okGq and type(gqData) == "table" and type(gqData.List) == "table" then
					for idx, row in ipairs(gqData.List) do
						if type(row) == "table" and row.Claimed ~= true then
							local need = math.max(1, tonumber(row.Need) or 1)
							local have = tonumber(row.Have) or 0
							if have >= need then
								V37.GuildRemote:FireServer("Claim", idx)
								claimed += 1
							end
						end
					end
				end
			end
		end
		return claimed
	end

	local function claimAllEventRewards(): number
		if not EventRemote then
			return 0
		end
		local claimed = 0
		if lp:GetAttribute("InGroup") == true
			and lp:GetAttribute("EventGift") == true
			and lp:GetAttribute("EventGroup") == false then
			EventRemote:FireServer("Group")
			claimed += 1
		end

		local evCfg: any = nil
		if EventsCfg and type(EventsCfg.get) == "function" then
			local okEv, evVal = pcall(EventsCfg.get)
			if okEv and type(evVal) == "table" then
				evCfg = evVal
			end
		end

		local rawQuests = lp:GetAttribute("EventQuests")
		if type(rawQuests) == "string" and rawQuests ~= "" then
			local ok, data = pcall(function()
				return HttpService:JSONDecode(rawQuests)
			end)
			if ok and type(data) == "table" and type(data.List) == "table" then
				local qListCfg = evCfg and type(evCfg.Quests) == "table" and evCfg.Quests.List
				for _, q in ipairs(data.List) do
					if type(q) == "table" and q[3] == false and type(q[1]) == "number" then
						local qId = q[1]
						local prog = tonumber(q[2]) or 0
						local qDef = qListCfg and qListCfg[qId]
						local goal = if type(qDef) == "table" and type(qDef.Goal) == "number" then qDef.Goal else nil
						if goal ~= nil and prog >= goal then
							EventRemote:FireServer("Quest", qId)
							claimed += 1
						end
					end
				end
			end
		end

		if evCfg and type(evCfg.Track) == "table" then
			local bellsEarned = math.floor(tonumber(lp:GetAttribute("BellsEarned")) or 0)
			local claimedStr = "," .. tostring(lp:GetAttribute("EventTrack") or "") .. ","
			local implantsOpen = not V37.ImplantsCfg or V37.ImplantsCfg.Open == "All" or lp:GetAttribute("Admin") == true
			for tierIdx, tierData in ipairs(evCfg.Track) do
				if type(tierData) == "table" then
					local need = tonumber(tierData.Need or tierData.Bells or tierData.At) or math.huge
					local canClaimTier = (tierData.ImplantCase == nil) or implantsOpen
					if canClaimTier and bellsEarned >= need and not string.find(claimedStr, "," .. tostring(tierIdx) .. ",", 1, true) then
						EventRemote:FireServer("Claim", tierIdx)
						claimed += 1
					end
				end
			end
		end
		return claimed
	end

	-- Per-Tier Crate Opener (only opens tiers explicitly enabled by the user)
	local function openSelectedCratesOnce(): number
		if not ShopRemote then
			return 0
		end
		local crates = parseCratesAttr(lp:GetAttribute("Crates"))
		local tierAllowed: { [string]: boolean } = {
			Standard = state.crateOpenStandard == true,
			Military = state.crateOpenMilitary == true,
			Prototype = state.crateOpenPrototype == true,
			Mutagen = state.crateOpenMutagen == true,
			Mythic = state.crateOpenMythic == true,
		}
		for _, tier in ipairs(CRATE_TIERS) do
			if tierAllowed[tier] and (crates[tier] or 0) > 0 then
				ShopRemote:FireServer("OpenCrate", tier)
				if companionRef then
					companionRef.SendEvent("crate", "เปิดกล่อง " .. tier .. " Crate")
				end
				return 1
			end
		end
		return 0
	end

	-- Smart Auto-Upgrade Scoring (reads real UpgradeDraft choices & rarities!)
	local function scoreDraftChoice(choice: any): (number, number, boolean)
		if type(choice) ~= "table" then
			return 0, 0, false
		end
		local cardKey = tostring(choice[1] or "")
		local rarityName = tostring(choice[2] or "")
		local canReroll = choice[3] == true

		local rarities = UpgradesCfg and UpgradesCfg.Rarities
		local rarityOrder = 1
		if rarities then
			if rarities[rarityName] then
				rarityOrder = rarities[rarityName].Order or 1
			elseif rarities[cardKey] then
				-- Handle reversed order defensively
				rarityOrder = rarities[cardKey].Order or 1
				cardKey = rarityName
			end
		end

		local cardBonus = HIGH_VALUE_UPGRADE_CARDS[cardKey] or 0
		return rarityOrder * 100 + cardBonus, rarityOrder, canReroll
	end

	local function executeSmartUpgradePick()
		if not UpgradesMod or type(UpgradesMod.choose) ~= "function" then
			return
		end
		if state.upgradeMode == "Slot 1" then
			pcall(UpgradesMod.choose, 1)
			return
		elseif state.upgradeMode == "Slot 2" then
			pcall(UpgradesMod.choose, 2)
			return
		elseif state.upgradeMode == "Slot 3" then
			pcall(UpgradesMod.choose, 3)
			return
		elseif state.upgradeMode == "Random" then
			pcall(UpgradesMod.choose, math.random(1, 3))
			return
		end

		-- Smart Best Rarity mode
		local choices = latestDraftChoices
		if type(choices) ~= "table" or #choices == 0 then
			pcall(UpgradesMod.choose, 1)
			return
		end

		local bestIdx = 1
		local bestScore = -1
		local bestRarityOrder = 0
		local rerollCandidateIdx: number? = nil

		for idx, ch in ipairs(choices) do
			local score, rOrder, canReroll = scoreDraftChoice(ch)
			if score > bestScore then
				bestScore = score
				bestIdx = idx
				bestRarityOrder = rOrder
			end
			if canReroll and rOrder <= 2 and not rerollCandidateIdx then
				rerollCandidateIdx = idx
			end
		end

		-- If auto-reroll enabled and best card is below Epic (Order < 3), reroll a weak card first!
		if state.autoRerollUpgrade and bestRarityOrder < 3 and rerollCandidateIdx and type(UpgradesMod.reroll) == "function" then
			pcall(UpgradesMod.reroll, rerollCandidateIdx)
			return
		end

		pcall(UpgradesMod.choose, bestIdx)
	end

	local function getHqWaypoints(): { [string]: CFrame }
		local spots: { [string]: CFrame } = {}
		local matPart = select(1, findOpenGymStation())
		if matPart then
			spots["Gym Mats"] = matPart.CFrame + Vector3.new(0, 3.5, 0)
		end
		local trees = CollectionService:GetTagged("GymTree")
		if trees[1] and trees[1]:IsA("BasePart") then
			spots["Skill Tree"] = trees[1].CFrame + Vector3.new(0, 3.5, 4)
		end
		local lobby = workspace:FindFirstChild("Lobby")
		if lobby then
			local solid = lobby:FindFirstChild("Solid")
			local ops = solid and solid:FindFirstChild("OpsTable")
			if ops and ops:IsA("Model") then
				spots["Missions Table"] = ops:GetPivot() + Vector3.new(0, 4, 5)
			elseif ops and ops:IsA("BasePart") then
				spots["Missions Table"] = ops.CFrame + Vector3.new(0, 4, 5)
			end
			local gun = solid and solid:FindFirstChild("GunCounterTop")
			if gun and gun:IsA("BasePart") then
				spots["Gunsmith / Store"] = gun.CFrame + Vector3.new(0, 4, 5)
			end
			local range = lobby:FindFirstChild("Range")
			local lanes = range and range:FindFirstChild("Lanes")
			local lane1 = lanes and lanes:FindFirstChild("Lane1")
			if lane1 and lane1:IsA("Model") then
				spots["Shooting Range"] = lane1:GetPivot() + Vector3.new(0, 4, 4)
			end
			local spawns = lobby:FindFirstChild("PlayerSpawns")
			local sp1 = spawns and spawns:GetChildren()[1]
			if sp1 and sp1:IsA("BasePart") then
				spots["Lobby Spawn"] = sp1.CFrame + Vector3.new(0, 3.5, 0)
			end
			local evName = (EventsCfg and type(EventsCfg.Current) == "string" and EventsCfg.Current) or "SlayBells"
			local decor = lobby:FindFirstChild(evName .. "Decor") or lobby:FindFirstChild("SlayBellsDecor")
			local treeFolder = decor and decor:FindFirstChild("Tree")
			local xmasTree = treeFolder and treeFolder:FindFirstChild("XmasTree")
			if xmasTree then
				local tPos = getItemWorldPos(xmasTree)
				if tPos then
					spots["Christmas Tree (Daily Gift)"] = CFrame.new(tPos + Vector3.new(0, 3.5, 4))
				end
			end
		end
		return spots
	end

	-- ============================================================
	--  Combat Overrides (No Recoil / No Shake / Fast Reload / Custom FOV)
	-- ============================================================
	local origRecoil = CameraController and CameraController.recoil
	local origShake = CameraController and CameraController.shake

	if CameraController and type(origRecoil) == "function" then
		maid:Override(CameraController, "recoil", function(...)
			if state.noRecoil then
				return
			end
			return origRecoil(...)
		end)
	end

	if CameraController and type(origShake) == "function" then
		maid:Override(CameraController, "shake", function(...)
			if state.noShake then
				return
			end
			return origShake(...)
		end)
	end

	-- Fast Reload Engine: snapshot pristine weapon reload timings once per JobId so reloads never compound
	type WeaponReloadBackup = {
		tbl: { [string]: any },
		ReloadTime: number?,
		EmptyReloadTime: number?,
		ShellTime: number?,
		Recharge: number?,
		PumpTime: number?,
		BoltTime: number?,
		HeatOverTime: number?,
		HeatCool: number?,
		HeatRest: number?,
	}
	local weaponReloadBackups: { [string]: WeaponReloadBackup } = {}
	do
		local genv = V37.sharedGenv
		local cacheKey = "__NewsoyesZDayOrigWeapons_" .. tostring(game.JobId)
		local cached = genv[cacheKey]
		if type(cached) == "table" then
			weaponReloadBackups = cached
		elseif type(WeaponsCfg) == "table" then
			for wKey, wVal in pairs(WeaponsCfg) do
				if type(wKey) == "string" and type(wVal) == "table" and (
					type(wVal.ReloadTime) == "number"
					or type(wVal.EmptyReloadTime) == "number"
					or type(wVal.ShellTime) == "number"
					or type(wVal.Recharge) == "number"
					or type(wVal.Heat) == "table"
				) then
					weaponReloadBackups[wKey] = {
						tbl = wVal,
						ReloadTime = if type(wVal.ReloadTime) == "number" then wVal.ReloadTime else nil,
						EmptyReloadTime = if type(wVal.EmptyReloadTime) == "number" then wVal.EmptyReloadTime else nil,
						ShellTime = if type(wVal.ShellTime) == "number" then wVal.ShellTime else nil,
						Recharge = if type(wVal.Recharge) == "number" then wVal.Recharge else nil,
						PumpTime = if type(wVal.Pump) == "table" and type(wVal.Pump.Time) == "number" then wVal.Pump.Time else nil,
						BoltTime = if type(wVal.BoltAction) == "table" and type(wVal.BoltAction.Time) == "number" then wVal.BoltAction.Time else nil,
						HeatOverTime = if type(wVal.Heat) == "table" and type(wVal.Heat.Over) == "table" and type(wVal.Heat.Over.Time) == "number" then wVal.Heat.Over.Time else nil,
						HeatCool = if type(wVal.Heat) == "table" and type(wVal.Heat.Cool) == "number" then wVal.Heat.Cool else nil,
						HeatRest = if type(wVal.Heat) == "table" and type(wVal.Heat.Rest) == "number" then wVal.Heat.Rest else nil,
					}
				end
			end
			genv[cacheKey] = weaponReloadBackups
		end
	end

	local function applyFastReload(forceRestore: boolean?)
		local enabled = (not forceRestore) and (state.fastReload == true or state.autoFarmMaster == true)
		local speed = math.clamp(tonumber(state.fastReloadSpeed) or 3.0, 1.0, 10.0)
		local scale = if enabled then (1 / speed) else 1.0
		for _, bak in pairs(weaponReloadBackups) do
			local w = bak.tbl
			if type(w) == "table" then
				if bak.ReloadTime then
					w.ReloadTime = if enabled then math.max(0.05, bak.ReloadTime * scale) else bak.ReloadTime
				end
				if bak.EmptyReloadTime then
					w.EmptyReloadTime = if enabled then math.max(0.05, bak.EmptyReloadTime * scale) else bak.EmptyReloadTime
				end
				if bak.ShellTime then
					w.ShellTime = if enabled then math.max(0.04, bak.ShellTime * scale) else bak.ShellTime
				end
				if bak.Recharge then
					w.Recharge = if enabled then math.max(0.05, bak.Recharge * scale) else bak.Recharge
				end
				if bak.PumpTime and type(w.Pump) == "table" then
					w.Pump.Time = if enabled then math.max(0.05, bak.PumpTime * scale) else bak.PumpTime
				end
				if bak.BoltTime and type(w.BoltAction) == "table" then
					w.BoltAction.Time = if enabled then math.max(0.05, bak.BoltTime * scale) else bak.BoltTime
				end
				if type(w.Heat) == "table" then
					-- Preserve Heat.Over.Time (it is Overheart's 5s 2.5x Overheat damage buff window, not a penalty!)
					if bak.HeatOverTime and type(w.Heat.Over) == "table" then
						w.Heat.Over.Time = bak.HeatOverTime
					end
					if bak.HeatCool then
						w.Heat.Cool = if enabled then (bak.HeatCool * speed) else bak.HeatCool
					end
					if bak.HeatRest then
						w.Heat.Rest = if enabled then math.max(0.05, bak.HeatRest * scale) else bak.HeatRest
					end
				end
			end
		end
	end

	applyFastReload(false)
	maid:Add(function()
		pcall(applyFastReload, true)
	end)

	-- No Spread Engine: snapshot pristine weapon Spread & PelletSpread once per JobId (separate cache key)
	type WeaponSpreadBackup = {
		tbl: { [string]: any },
		Hip: number?,
		Move: number?,
		Air: number?,
		Aim: number?,
		Max: number?,
		PerShot: number?,
		PelletSpread: number?,
	}
	local weaponSpreadBackups: { [string]: WeaponSpreadBackup } = {}
	do
		local genv = V37.sharedGenv
		local spreadKey = "__NewsoyesZDayOrigSpread_" .. tostring(game.JobId)
		local cachedSpread = genv[spreadKey]
		if type(cachedSpread) == "table" then
			weaponSpreadBackups = cachedSpread
		elseif type(WeaponsCfg) == "table" then
			for wKey, wVal in pairs(WeaponsCfg) do
				if type(wKey) == "string" and type(wVal) == "table" and (type(wVal.Spread) == "table" or type(wVal.PelletSpread) == "number") then
					local sp = if type(wVal.Spread) == "table" then wVal.Spread else nil
					weaponSpreadBackups[wKey] = {
						tbl = wVal,
						Hip = if sp and type(sp.Hip) == "number" then sp.Hip else nil,
						Move = if sp and type(sp.Move) == "number" then sp.Move else nil,
						Air = if sp and type(sp.Air) == "number" then sp.Air else nil,
						Aim = if sp and type(sp.Aim) == "number" then sp.Aim else nil,
						Max = if sp and type(sp.Max) == "number" then sp.Max else nil,
						PerShot = if sp and type(sp.PerShot) == "number" then sp.PerShot else nil,
						PelletSpread = if type(wVal.PelletSpread) == "number" then wVal.PelletSpread else nil,
					}
				end
			end
			genv[spreadKey] = weaponSpreadBackups
		end
	end

	local function applyNoSpread(forceRestore: boolean?)
		local enabled = (not forceRestore) and (state.noSpread == true or state.autoFarmMaster == true)
		for _, bak in pairs(weaponSpreadBackups) do
			local w = bak.tbl
			if type(w) == "table" then
				if type(w.Spread) == "table" then
					if bak.Hip ~= nil then
						w.Spread.Hip = if enabled then 0 else bak.Hip
					end
					if bak.Move ~= nil then
						w.Spread.Move = if enabled then 0 else bak.Move
					end
					if bak.Air ~= nil then
						w.Spread.Air = if enabled then 0 else bak.Air
					end
					if bak.Aim ~= nil then
						w.Spread.Aim = if enabled then 0 else bak.Aim
					end
					if bak.Max ~= nil then
						w.Spread.Max = if enabled then 0 else bak.Max
					end
					if bak.PerShot ~= nil then
						w.Spread.PerShot = if enabled then 0 else bak.PerShot
					end
				end
				if bak.PelletSpread ~= nil then
					w.PelletSpread = if enabled then 0 else bak.PelletSpread
				end
			end
		end
	end

	applyNoSpread(false)
	maid:Add(function()
		pcall(applyNoSpread, true)
	end)

	-- Weapon Overdrive Engine (Rapid Fire / Force Full-Auto / Instant Equip / No Weapon Slow / Fast Melee)
	-- Snapshots pristine weapon & knife fields once per JobId so toggles and reloads never compound values.
	type WeaponOverdriveBackup = {
		tbl: { [string]: any },
		RPM: number,
		Mode: string?,
		BurstDelay: number?,
		EquipTime: number?,
		WalkSpeed: number?,
		AimWalkSpeed: number?,
		PumpDelay: number?,
		BoltDelay: number?,
		SpinFrom: number?,
		SpinUp: number?,
		ChargeTime: number?,
		NovaCharge: number?,
		NovaHold: number?,
	}
	local weaponOverdriveBackups: { [string]: WeaponOverdriveBackup } = {}
	local knifeOrigBackup: { tbl: { [string]: any }, Cooldown: number?, Time: number? }? = nil
	do
		local genv = V37.sharedGenv
		local odKey = "__NewsoyesZDayOrigOverdrive_" .. tostring(game.JobId)
		local cachedOd = genv[odKey]
		if type(cachedOd) == "table" then
			weaponOverdriveBackups = cachedOd
		elseif type(WeaponsCfg) == "table" then
			for wKey, wVal in pairs(WeaponsCfg) do
				if type(wKey) == "string" and type(wVal) == "table" and type(wVal.RPM) == "number" then
					local aimTbl = if type(wVal.Aim) == "table" then wVal.Aim else nil
					local pumpTbl = if type(wVal.Pump) == "table" then wVal.Pump else nil
					local boltTbl = if type(wVal.BoltAction) == "table" then wVal.BoltAction else nil
					local spinTbl = if type(wVal.Spin) == "table" then wVal.Spin else nil
					local chargeTbl = if type(wVal.Charge) == "table" then wVal.Charge else nil
					local powerTbl = if type(wVal.Power) == "table" then wVal.Power else nil
					local novaTbl = if powerTbl and type(powerTbl.Nova) == "table" then powerTbl.Nova else nil
					weaponOverdriveBackups[wKey] = {
						tbl = wVal,
						RPM = wVal.RPM,
						Mode = if type(wVal.Mode) == "string" then wVal.Mode else nil,
						BurstDelay = if type(wVal.BurstDelay) == "number" then wVal.BurstDelay else nil,
						EquipTime = if type(wVal.EquipTime) == "number" then wVal.EquipTime else nil,
						WalkSpeed = if type(wVal.WalkSpeed) == "number" then wVal.WalkSpeed else nil,
						AimWalkSpeed = if aimTbl and type(aimTbl.WalkSpeed) == "number" then aimTbl.WalkSpeed else nil,
						PumpDelay = if pumpTbl and type(pumpTbl.Delay) == "number" then pumpTbl.Delay else nil,
						BoltDelay = if boltTbl and type(boltTbl.Delay) == "number" then boltTbl.Delay else nil,
						SpinFrom = if spinTbl and type(spinTbl.From) == "number" then spinTbl.From else nil,
						SpinUp = if spinTbl and type(spinTbl.Up) == "number" then spinTbl.Up else nil,
						ChargeTime = if chargeTbl and type(chargeTbl.Time) == "number" then chargeTbl.Time else nil,
						NovaCharge = if novaTbl and type(novaTbl.Charge) == "number" then novaTbl.Charge else nil,
						NovaHold = if novaTbl and type(novaTbl.Hold) == "number" then novaTbl.Hold else nil,
					}
				end
			end
			genv[odKey] = weaponOverdriveBackups
		end

		local knifeKey = "__NewsoyesZDayOrigKnife_" .. tostring(game.JobId)
		local cachedKnife = genv[knifeKey]
		if type(cachedKnife) == "table" then
			knifeOrigBackup = cachedKnife
		elseif type(CombatMod) == "table" and type(CombatMod.Knife) == "table" then
			local kTbl = CombatMod.Knife
			knifeOrigBackup = {
				tbl = kTbl,
				Cooldown = if type(kTbl.Cooldown) == "number" then kTbl.Cooldown else nil,
				Time = if type(kTbl.Time) == "number" then kTbl.Time else nil,
			}
			genv[knifeKey] = knifeOrigBackup
		end
	end

	local function applyWeaponOverdrive(forceRestore: boolean?)
		local rapidOn = (not forceRestore) and (state.rapidFire == true)
		local mult = math.clamp(tonumber(state.rapidFireMult) or 1.5, 1.0, 5.0)
		local fullAutoOn = (not forceRestore) and (state.forceFullAuto == true)
		local instEquipOn = (not forceRestore) and (state.instantEquip == true)
		local noSlowOn = (not forceRestore) and (state.noWeaponSlow == true)
		local fastMeleeOn = (not forceRestore) and (state.fastMelee == true)

		for _, bak in pairs(weaponOverdriveBackups) do
			local w = bak.tbl
			if type(w) == "table" then
				local targetRpm = if rapidOn then math.clamp(bak.RPM * mult, bak.RPM, 6000) else bak.RPM
				w.RPM = targetRpm
				if bak.BurstDelay ~= nil then
					w.BurstDelay = if rapidOn then math.max(0.015, bak.BurstDelay / mult) else bak.BurstDelay
				end
				if bak.PumpDelay ~= nil and type(w.Pump) == "table" then
					w.Pump.Delay = if rapidOn then math.max(0.01, bak.PumpDelay / mult) else bak.PumpDelay
				end
				if bak.BoltDelay ~= nil and type(w.BoltAction) == "table" then
					w.BoltAction.Delay = if rapidOn then math.max(0.01, bak.BoltDelay / mult) else bak.BoltDelay
				end
				if type(w.Spin) == "table" then
					if bak.SpinFrom ~= nil then
						w.Spin.From = if rapidOn then targetRpm else bak.SpinFrom
					end
					if bak.SpinUp ~= nil then
						w.Spin.Up = if rapidOn then 0.01 else bak.SpinUp
					end
				end
				if bak.ChargeTime ~= nil and type(w.Charge) == "table" then
					w.Charge.Time = if rapidOn then math.max(0.05, bak.ChargeTime / mult) else bak.ChargeTime
				end
				if type(w.Power) == "table" and type(w.Power.Nova) == "table" then
					if bak.NovaCharge ~= nil then
						w.Power.Nova.Charge = if rapidOn then math.max(0.05, bak.NovaCharge / mult) else bak.NovaCharge
					end
					if bak.NovaHold ~= nil then
						w.Power.Nova.Hold = if rapidOn then math.max(0.03, bak.NovaHold / mult) else bak.NovaHold
					end
				end
				if bak.Mode ~= nil then
					if fullAutoOn and bak.Mode ~= "Charge" then
						w.Mode = "Auto"
					else
						w.Mode = bak.Mode
					end
				end
				if bak.EquipTime ~= nil then
					w.EquipTime = if instEquipOn then math.min(bak.EquipTime, 0.04) else bak.EquipTime
				end
				if bak.WalkSpeed ~= nil then
					w.WalkSpeed = if noSlowOn then math.max(bak.WalkSpeed, 17.5) else bak.WalkSpeed
				end
				if bak.AimWalkSpeed ~= nil and type(w.Aim) == "table" then
					w.Aim.WalkSpeed = if noSlowOn then math.max(bak.AimWalkSpeed, 16.5) else bak.AimWalkSpeed
				end
			end
		end

		if knifeOrigBackup and type(knifeOrigBackup.tbl) == "table" then
			local kt = knifeOrigBackup.tbl
			if knifeOrigBackup.Cooldown ~= nil then
				kt.Cooldown = if fastMeleeOn then math.max(0.22, knifeOrigBackup.Cooldown * 0.42) else knifeOrigBackup.Cooldown
			end
			if knifeOrigBackup.Time ~= nil then
				kt.Time = if fastMeleeOn then math.max(0.16, knifeOrigBackup.Time * 0.43) else knifeOrigBackup.Time
			end
		end
	end

	applyWeaponOverdrive(false)
	maid:Add(function()
		pcall(applyWeaponOverdrive, true)
	end)

	-- Live Combat DPS & Server Hit-Rate Telemetry (decodes HitConfirm 7-byte Dealt buffers)
	local hitWindow: { { t: number, dmg: number, hits: number } } = {}
	local sessionConfirmedKills = 0
	local sessionConfirmedHeadshots = 0
	local function getRollingCombatMetrics(): (number, number)
		local now = os.clock()
		local cutoff = now - 3.0
		local totalDmg = 0
		local totalHits = 0
		local writeIdx = 1
		for i = 1, #hitWindow do
			local rec = hitWindow[i]
			if rec.t >= cutoff then
				hitWindow[writeIdx] = rec
				writeIdx += 1
				totalDmg += rec.dmg
				totalHits += rec.hits
			end
		end
		for i = writeIdx, #hitWindow do
			hitWindow[i] = nil
		end
		return totalDmg / 3.0, totalHits / 3.0
	end
	do
		local hitConfirmEv: RemoteEvent? = Remotes:FindFirstChild("HitConfirm") :: RemoteEvent?
		if not hitConfirmEv and type(NetMod) == "table" and type(NetMod.get) == "function" then
			local okHc, ev = pcall(NetMod.get, "HitConfirm")
			if okHc and typeof(ev) == "Instance" and ev:IsA("RemoteEvent") then
				hitConfirmEv = ev
			end
		end
		if hitConfirmEv then
			maid:Connect(hitConfirmEv.OnClientEvent, function(kind: any, a2: any, _a3: any, _a4: any, a5: any)
				local now = os.clock()
				if kind == "Dealt" and typeof(a2) == "buffer" then
					local bLen = buffer.len(a2)
					local dmgSum = 0
					local hitsCount = 0
					for off = 0, bLen - 7, 7 do
						dmgSum += buffer.readf32(a2, off + 2)
						local flags = buffer.readu8(a2, off + 6)
						hitsCount += 1
						if flags % 2 == 1 then
							sessionConfirmedHeadshots += 1
						end
						if flags >= 2 then
							sessionConfirmedKills += 1
						end
					end
					if hitsCount > 0 then
						table.insert(hitWindow, { t = now, dmg = dmgSum, hits = hitsCount })
					end
				elseif kind == "Hit" then
					local d = tonumber(a5) or 0
					if a2 == true then
						sessionConfirmedHeadshots += 1
					end
					if d > 0 then
						table.insert(hitWindow, { t = now, dmg = d, hits = 1 })
					end
				elseif kind == "Kill" then
					sessionConfirmedKills += 1
				end
			end)
		end
	end

	-- Dynamic WeaponController bridge: startReload, equip, slash, live ammo & loadout upvalues
	local wb: { [string]: any } = {
		lastSwitch = 0,
		lastMelee = 0,
		lastReload = 0,
	}

	local function resolveWeaponReloadBridge(): boolean
		if wb.startReload and wb.ammoTbl and wb.eqIdx and wb.equip and wb.slash and wb.loadoutFn and wb.loadoutIdx then
			return true
		end
		if not WeaponController then
			return false
		end
		if type(debug) ~= "table" or type(debug.getupvalues) ~= "function" then
			return false
		end
		pcall(function()
			if not wb.startReload and type(WeaponController.update) == "function" then
				local updUps = debug.getupvalues(WeaponController.update)
				for _, val in pairs(updUps) do
					if type(val) == "function" then
						local info = debug.getinfo(val)
						if info and info.name == "startReload" then
							wb.startReload = val
							break
						end
					end
				end
			end
			if (not wb.equip or not wb.slash or not wb.loadoutFn) and type(WeaponController.start) == "function" then
				local onInputFn: any = nil
				local startUps = debug.getupvalues(WeaponController.start)
				for idx, val in pairs(startUps) do
					if type(val) == "function" then
						local info = debug.getinfo(val)
						local nm = info and info.name or ""
						if nm == "equip" and not wb.equip then
							wb.equip = val
						elseif nm == "onInputBegan" then
							onInputFn = val
						end
					elseif not wb.loadoutFn and type(val) == "table" and type(WeaponsCfg) == "table" and type(val[1]) == "string" and WeaponsCfg[val[1]] ~= nil then
						wb.loadoutFn = WeaponController.start
						wb.loadoutIdx = idx
					end
				end
				if type(onInputFn) == "function" then
					local inpUps = debug.getupvalues(onInputFn)
					for idx, val in pairs(inpUps) do
						if type(val) == "function" then
							local info = debug.getinfo(val)
							local nm = info and info.name or ""
							if nm == "slash" and not wb.slash then
								wb.slash = val
							elseif nm == "equip" and not wb.equip then
								wb.equip = val
							elseif nm == "startReload" and not wb.startReload then
								wb.startReload = val
							end
						elseif not wb.loadoutFn and type(val) == "table" and type(WeaponsCfg) == "table" and type(val[1]) == "string" and WeaponsCfg[val[1]] ~= nil then
							wb.loadoutFn = onInputFn
							wb.loadoutIdx = idx
						end
					end
				end
			end
			if wb.startReload and type(WeaponsCfg) == "table" then
				local srUps = debug.getupvalues(wb.startReload)
				for idx, val in pairs(srUps) do
					if not wb.ammoTbl and type(val) == "table" then
						for k, entryRow in pairs(val) do
							if type(k) == "string" and WeaponsCfg[k] ~= nil and type(entryRow) == "table" and type(rawget(entryRow, "mag")) == "number" then
								wb.ammoTbl = val
								break
							end
						end
					elseif not wb.eqIdx and type(val) == "string" and WeaponsCfg[val] ~= nil then
						wb.eqIdx = idx
					end
				end
			end
		end)
		return wb.startReload ~= nil and wb.ammoTbl ~= nil and wb.eqIdx ~= nil
	end

	resolveWeaponReloadBridge()

	local function checkAndAutoSwitchWeapon(now: number)
		if not (state.autoSwitchWeapon or state.autoFarmMaster) or (now - wb.lastSwitch < 0.85) then
			return
		end
		if not resolveWeaponReloadBridge() or not wb.startReload or not wb.ammoTbl or not wb.eqIdx or not wb.equip or not wb.loadoutFn or not wb.loadoutIdx or type(WeaponsCfg) ~= "table" then
			return
		end
		local okKey, eqKey = pcall(debug.getupvalue :: any, wb.startReload, wb.eqIdx)
		if not okKey or type(eqKey) ~= "string" then
			return
		end
		local curCfg = WeaponsCfg[eqKey]
		local curAmmo = wb.ammoTbl[eqKey]
		if type(curCfg) ~= "table" or type(curAmmo) ~= "table" then
			return
		end
		if curCfg.Heat or curCfg.Recharge then
			return
		end
		if type(WeaponsCfg.endless) == "function" then
			local okEnd, isEnd = pcall(WeaponsCfg.endless, curCfg)
			if okEnd and isEnd then
				return
			end
		end
		if (tonumber(curAmmo.mag) or 0) > 0 or (tonumber(curAmmo.reserve) or 0) > 0 then
			return
		end
		local okLoad, loadout = pcall(debug.getupvalue :: any, wb.loadoutFn, wb.loadoutIdx)
		if not okLoad or type(loadout) ~= "table" then
			return
		end
		for _, otherKey in ipairs(loadout) do
			if type(otherKey) == "string" and otherKey ~= eqKey then
				local oCfg = WeaponsCfg[otherKey]
				local oAmmo = wb.ammoTbl[otherKey]
				local hasAmmo = false
				if type(oCfg) == "table" then
					if oCfg.Heat or oCfg.Recharge then
						hasAmmo = true
					elseif type(WeaponsCfg.endless) == "function" then
						local okE, isE = pcall(WeaponsCfg.endless, oCfg)
						if okE and isE then
							hasAmmo = true
						end
					end
				end
				if not hasAmmo and type(oAmmo) == "table" then
					hasAmmo = ((tonumber(oAmmo.mag) or 0) > 0) or ((tonumber(oAmmo.reserve) or 0) > 0)
				end
				if hasAmmo then
					wb.lastSwitch = now
					pcall(wb.equip, otherKey)
					return
				end
			end
		end
	end

	local function checkAndTriggerAutoMelee(now: number, myPos: Vector3, targetsBuf: { any }, count: number)
		local meleeCd = if state.fastMelee then 0.26 else 0.65
		if not isMissions or not (state.autoMelee or state.autoFarmMaster) or (now - wb.lastMelee < meleeCd) then
			return
		end
		if count <= 0 then
			return
		end
		if not wb.slash then
			resolveWeaponReloadBridge()
		end
		if not wb.slash then
			return
		end
		local meleeRange = math.clamp(tonumber(state.autoMeleeRange) or 6.5, 4.0, 7.5)
		for i = 1, count do
			local z = targetsBuf[i]
			if z and not z.thrall and typeof(z.position) == "Vector3" then
				local dy = math.abs(z.position.Y - myPos.Y)
				if dy <= 5.5 then
					local d = Vector3.new(z.position.X - myPos.X, 0, z.position.Z - myPos.Z).Magnitude
					if d <= meleeRange then
						wb.lastMelee = now
						pcall(wb.slash)
						return
					end
				end
			end
		end
	end

	local function checkAndTriggerAutoReload(now: number)
		if not (state.autoReload or state.autoFarmMaster) or (now - wb.lastReload < 0.12) then
			return
		end
		if resolveWeaponReloadBridge() and wb.startReload and wb.ammoTbl and wb.eqIdx then
			local okKey, eqKey = pcall(debug.getupvalue :: any, wb.startReload, wb.eqIdx)
			if okKey and type(eqKey) == "string" then
				local ammo = wb.ammoTbl[eqKey]
				if type(ammo) == "table" and type(ammo.mag) == "number" and ammo.mag <= 0 then
					wb.lastReload = now
					pcall(wb.startReload)
				end
			end
		elseif ReloadRemote and isMissions and (now - wb.lastReload > 1.2) then
			local ch = lp.Character
			local mag = lp:GetAttribute("Mag") or (ch and ch:GetAttribute("Mag"))
			if type(mag) == "number" and mag <= 0 then
				wb.lastReload = now
				ReloadRemote:FireServer()
			end
		end
	end

	local universalEngine = UF.AttachEngine(maid, state, {
		customFovSetter = function(fovVal: number?)
			if workspace.CurrentCamera then
				if fovVal then
					workspace.CurrentCamera.FieldOfView = fovVal
				elseif CameraController and type(CameraController.fov) == "number" then
					workspace.CurrentCamera.FieldOfView = CameraController.fov
				end
			end
		end,
	})

	if state.fullbright then
		universalEngine.ApplyFullbright(true)
	end
	if state.fpsBoost then
		universalEngine.ApplyFpsBoost(true)
	end

	-- ============================================================
	--  v3.7 Pro Engines (Implants Suite, Free +10x Rush, Self-Revive,
	--  Event Track/Pity Tracker, Smart Targeted Abilities & Gadgets)
	-- ============================================================
	;(function()
		local SPECIAL_WEIGHTS: { [string]: { [string]: number } } = {
			[IMPLANT_PRESET_BALANCED] = {
				Reaper = 100, Afterimage = 98, Void = 92, Phoenix = 85,
				GiantKiller = 76, Arc = 74, Mark = 70, Volatile = 68,
				Permafrost = 64, Executioner = 58, Tungsten = 56,
				Leech = 50, Failsafe = 52, Tempo = 48, Scavenger = 42,
				RedMist = 40, DeadMan = 28,
			},
			[IMPLANT_PRESET_BOSS] = {
				Afterimage = 100, GiantKiller = 96, Mark = 92, Reaper = 88,
				Executioner = 84, Tungsten = 76, Void = 72, Phoenix = 70,
				Tempo = 64, RedMist = 60, Arc = 55, Volatile = 50,
				Permafrost = 48, Failsafe = 44, Leech = 40, Scavenger = 38, DeadMan = 22,
			},
			[IMPLANT_PRESET_AOE] = {
				Void = 100, Afterimage = 96, Reaper = 92, Arc = 88,
				Volatile = 86, Permafrost = 78, Tungsten = 72, Phoenix = 68,
				GiantKiller = 64, Mark = 60, Tempo = 58, Executioner = 54,
				Leech = 50, Scavenger = 46, Failsafe = 44, RedMist = 36, DeadMan = 25,
			},
			[IMPLANT_PRESET_TANK] = {
				Phoenix = 100, Failsafe = 92, Permafrost = 86, Leech = 84,
				Void = 82, Reaper = 78, Afterimage = 74, GiantKiller = 64,
				Arc = 60, Volatile = 58, Mark = 54, Tempo = 52,
				RedMist = 50, Executioner = 46, Tungsten = 44, Scavenger = 42, DeadMan = 35,
			},
		}

		local STAT_WEIGHTS: { [string]: { [string]: number } } = {
			[IMPLANT_PRESET_BALANCED] = {
				Damage = 3.2, Head = 2.4, FireRate = 2.8, Reload = 1.8, Mag = 1.6,
				Health = 1.5, Armor = 2.2, Speed = 1.4, Ability = 1.3, Ultimate = 1.4, Gadget = 1.0,
			},
			[IMPLANT_PRESET_BOSS] = {
				Damage = 3.8, Head = 3.2, FireRate = 3.0, Reload = 2.0, Mag = 1.8,
				Ultimate = 1.4, Ability = 1.2, Armor = 1.2, Health = 1.0, Speed = 1.1, Gadget = 0.8,
			},
			[IMPLANT_PRESET_AOE] = {
				Damage = 3.0, FireRate = 2.8, Mag = 2.2, Reload = 2.2, Head = 1.8,
				Ability = 2.0, Ultimate = 2.2, Gadget = 1.8, Speed = 1.6, Armor = 1.2, Health = 1.1,
			},
			[IMPLANT_PRESET_TANK] = {
				Armor = 4.0, Health = 3.4, Speed = 2.5, Damage = 2.0, Reload = 1.8,
				Ability = 1.8, Ultimate = 1.6, FireRate = 1.6, Head = 1.2, Mag = 1.2, Gadget = 1.2,
			},
		}

		local TIER_LABELS = { "COMMON", "RARE", "EPIC", "LEGENDARY", "MYTHIC" }

		local function parseImplantsData(): { Items: { any }, Cases: { [string]: number }, On: { [string]: { number } }, Pity: { [string]: number } }
			local raw = lp:GetAttribute("Implants")
			if type(raw) == "string" and raw ~= "" then
				local ok, data = pcall(function()
					return HttpService:JSONDecode(raw)
				end)
				if ok and type(data) == "table" then
					return {
						Items = if type(data.Items) == "table" then data.Items else {},
						Cases = if type(data.Cases) == "table" then data.Cases else {},
						On = if type(data.On) == "table" then data.On else {},
						Pity = if type(data.Pity) == "table" then data.Pity else {},
					}
				end
			end
			return { Items = {}, Cases = {}, On = {}, Pity = {} }
		end

		local function getImplantWearerCount(data: any, implantId: number): number
			local count = 0
			if type(data.On) ~= "table" then
				return 0
			end
			for _, slots in pairs(data.On) do
				if type(slots) == "table" then
					for _, wornId in ipairs(slots) do
						if wornId == implantId then
							count += 1
							break
						end
					end
				end
			end
			return count
		end

		local function scoreImplantItem(item: any, presetName: string?): number
			if type(item) ~= "table" then
				return 0
			end
			local preset = presetName or tostring(state.implantBuildPreset or IMPLANT_PRESET_BALANCED)
			local spWeights = SPECIAL_WEIGHTS[preset] or SPECIAL_WEIGHTS[IMPLANT_PRESET_BALANCED]
			local stWeights = STAT_WEIGHTS[preset] or STAT_WEIGHTS[IMPLANT_PRESET_BALANCED]

			local tier = tonumber(item.Tier) or 3
			local specKey = tostring(item.Special or "")
			local specBase = spWeights[specKey] or 40

			local rollBonus = 0
			local specDef = V37.ImplantsCfg and V37.ImplantsCfg.Specials and V37.ImplantsCfg.Specials[specKey]
			if type(specDef) == "table" and type(specDef.Range) == "table" then
				local lo = tonumber(specDef.Range[1]) or 0
				local hi = tonumber(specDef.Range[2]) or lo
				local val = tonumber(item.Value) or lo
				if hi > lo then
					local frac = math.clamp((val - lo) / (hi - lo), 0, 1)
					if specDef.Least == true then
						frac = 1 - frac
					end
					rollBonus = frac * 22
				end
			end

			local linesScore = 0
			if type(item.Lines) == "table" then
				for _, lineRow in ipairs(item.Lines) do
					if type(lineRow) == "table" then
						local statKey = tostring(lineRow[1] or "")
						local statVal = tonumber(lineRow[2]) or 0
						local statTier = tonumber(lineRow[3]) or 3
						local w = stWeights[statKey] or 1.2
						linesScore += statVal * w + statTier * 4
					end
				end
			end

			return tier * 110 + specBase + rollBonus + linesScore
		end

		local function formatImplantShort(item: any): string
			if type(item) ~= "table" then
				return "ว่าง"
			end
			local tierTag = TIER_LABELS[tonumber(item.Tier) or 3] or "EPIC"
			local specKey = tostring(item.Special or "?")
			local specDef = V37.ImplantsCfg and V37.ImplantsCfg.Specials and V37.ImplantsCfg.Specials[specKey]
			local dispName = if type(specDef) == "table" and type(specDef.Name) == "string" then specDef.Name else specKey
			local valStr = if type(item.Value) == "number" then (" " .. tostring(item.Value)) else ""
			local statParts: { string } = {}
			if type(item.Lines) == "table" then
				for _, row in ipairs(item.Lines) do
					if type(row) == "table" then
						table.insert(statParts, string.format("%s+%s", tostring(row[1] or ""), tostring(row[2] or "")))
					end
				end
			end
			local lockMark = if item.Lock == true then "🔒" else ""
			return string.format(
				"%s[%s] %s%s%s",
				lockMark,
				string.sub(tierTag, 1, 3),
				dispName,
				valStr,
				if #statParts > 0 then (" (" .. table.concat(statParts, ", ") .. ")") else ""
			)
		end

		local function autoEquipBestImplants(manual: boolean?): (boolean, string)
			if not V37.ImplantsRemote then
				return false, "ไม่พบ Remote Implants"
			end
			local data = parseImplantsData()
			if #data.Items == 0 then
				return false, "ยังไม่มี Implant ในกระเป๋า"
			end
			local ranked: { { item: any, score: number } } = {}
			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" then
					table.insert(ranked, { item = item, score = scoreImplantItem(item, state.implantBuildPreset) })
				end
			end
			table.sort(ranked, function(a, b)
				return a.score > b.score
			end)
			if #ranked == 0 then
				return false, "ไม่พบ Implant ที่ใช้งานได้"
			end

			local pick1 = ranked[1].item
			local pick2: any = nil
			local pick1Spec = tostring(pick1.Special or "")
			local pick1Def = V37.ImplantsCfg and V37.ImplantsCfg.Specials and V37.ImplantsCfg.Specials[pick1Spec]
			local pick1Alone = type(pick1Def) == "table" and pick1Def.Alone == true
			for i = 2, #ranked do
				local cand = ranked[i].item
				local candSpec = tostring(cand.Special or "")
				if not (pick1Alone and candSpec == pick1Spec) then
					pick2 = cand
					break
				end
			end

			local applyAll = state.implantApplyAllOps ~= false
			local curClass = tostring(lp:GetAttribute("Class") or "")
			local curSlots = if type(data.On[curClass]) == "table" then data.On[curClass] else { 0, 0 }
			local changed = false

			if curSlots[1] ~= pick1.Id or applyAll then
				V37.ImplantsRemote:FireServer("Wear", pick1.Id, 1, applyAll)
				changed = true
				task.wait(0.22)
			end
			if pick2 and (curSlots[2] ~= pick2.Id or applyAll) then
				V37.ImplantsRemote:FireServer("Wear", pick2.Id, 2, applyAll)
				changed = true
			end

			local summary = string.format(
				"สวมใส่ดีที่สุด (%s): #1 %s%s",
				if applyAll then "ทุกตัวละคร" else curClass,
				formatImplantShort(pick1),
				if pick2 then (" | #2 " .. formatImplantShort(pick2)) else ""
			)
			if manual then
				WindUI:Notify({
					Title = "Implants Auto-Equip",
					Content = summary,
					Icon = "sparkles",
					Duration = 4,
				})
			end
			return changed, summary
		end

		local function getScrapCandidateIds(data: any): ({ number }, number)
			local ids: { number } = {}
			local estCredits = 0
			local scrapTbl = (V37.ImplantsCfg and V37.ImplantsCfg.Scrap) or { 100, 250, 600, 1500, 4000 }
			local mode = tostring(state.implantScrapMode or IMPLANT_SCRAP_EPIC)
			local includeLowLeg = (mode == IMPLANT_SCRAP_EPIC_LOW_LEG)

			-- Protect top 6 ranked Legendary/Mythic implants whenever scraping Tier 4
			local protectedTopIds: { [number]: boolean } = {}
			if includeLowLeg then
				local scored: { { id: number, score: number } } = {}
				for _, item in ipairs(data.Items) do
					if type(item) == "table" and type(item.Id) == "number" then
						table.insert(scored, { id = item.Id, score = scoreImplantItem(item, state.implantBuildPreset) })
					end
				end
				table.sort(scored, function(a, b)
					return a.score > b.score
				end)
				for i = 1, math.min(6, #scored) do
					protectedTopIds[scored[i].id] = true
				end
			end

			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" then
					local tier = tonumber(item.Tier) or 3
					local hasOffer = type(item.Offer) == "table" and type(item.Offer.Rolls) == "table"
					local isWorn = getImplantWearerCount(data, item.Id) > 0
					if item.Lock ~= true and not hasOffer and not isWorn and tier < 5 then
						local match = (tier <= 3) or (includeLowLeg and tier == 4 and not protectedTopIds[item.Id])
						if match then
							table.insert(ids, item.Id)
							estCredits += tonumber(scrapTbl[tier]) or 600
						end
					end
				end
			end
			return ids, estCredits
		end

		local function scrapWeakImplantsNow(manual: boolean?): (number, number)
			if not V37.ImplantsRemote then
				return 0, 0
			end
			local data = parseImplantsData()
			local ids, estCredits = getScrapCandidateIds(data)
			if #ids == 0 then
				if manual then
					WindUI:Notify({
						Title = "Implant Auto-Scrap",
						Content = "ไม่มี Implant ที่เข้าเกณฑ์ย่อย (ชิ้นที่สวมใส่/ล็อกไว้จะไม่ถูกแตะต้อง)",
						Icon = "info",
						Duration = 3,
					})
				end
				return 0, 0
			end
			V37.ImplantsRemote:FireServer("Scrap", ids)
			if manual then
				WindUI:Notify({
					Title = "Implants Scrapped!",
					Content = string.format("ย่อย %d ชิ้น ได้รับ +%s Credits!", #ids, formatNum(estCredits)),
					Icon = "trash-2",
					Duration = 3.5,
				})
			end
			return #ids, estCredits
		end

		local function openSelectedImplantCaseOnce(manual: boolean?): boolean
			if not V37.ImplantsRemote then
				return false
			end
			local data = parseImplantsData()
			local cap = (V37.ImplantsCfg and tonumber(V37.ImplantsCfg.Most)) or 60
			if #data.Items >= cap then
				if manual then
					WindUI:Notify({
						Title = "Implants Bag Full",
						Content = string.format("กระเป๋าเต็ม (%d/%d) — ย่อยชิ้นเก่าก่อนเปิดกล่องครับ", #data.Items, cap),
						Icon = "triangle-alert",
						Duration = 3.5,
					})
				end
				return false
			end
			local allowed: { [string]: boolean } = {
				Standard = state.implantOpenStandard ~= false,
				Elite = state.implantOpenElite == true,
				Mythic = state.implantOpenMythic == true,
			}
			for _, caseKind in ipairs({ "Standard", "Elite", "Mythic" }) do
				local cnt = tonumber(data.Cases[caseKind]) or 0
				if cnt > 0 and allowed[caseKind] then
					V37.ImplantsRemote:FireServer("Open", caseKind)
					if companionRef then
						companionRef.SendEvent("implant", "เปิดกล่อง " .. caseKind .. " Implant Case")
					end
					return true
				end
			end
			if manual then
				WindUI:Notify({
					Title = "Implant Cases",
					Content = "ไม่มีกล่อง Implant Case ในเกรดที่ติ๊กเลือกไว้",
					Icon = "info",
					Duration = 2.5,
				})
			end
			return false
		end

		local function scoreImplantLine(lineRow: any, presetName: string?): number
			if type(lineRow) ~= "table" then
				return 0
			end
			local preset = presetName or tostring(state.implantBuildPreset or IMPLANT_PRESET_BALANCED)
			local stWeights = STAT_WEIGHTS[preset] or STAT_WEIGHTS[IMPLANT_PRESET_BALANCED]
			local statKey = tostring(lineRow[1] or "")
			local statVal = tonumber(lineRow[2]) or 0
			local statTier = tonumber(lineRow[3]) or 3
			local w = stWeights[statKey] or 1.2
			return statVal * w + statTier * 4
		end

		local function getImplantReforgeCost(item: any): number
			if type(item) ~= "table" then
				return 7500
			end
			local rf = (V37.ImplantsCfg and V37.ImplantsCfg.Reforge) or { Grow = 1.5, Round = 50, Cost = { 0, 0, 2500, 7500, 20000 } }
			local costTbl = rf.Cost or { 0, 0, 2500, 7500, 20000 }
			local tier = tonumber(item.Tier) or 3
			local baseCost = tonumber(costTbl[tier]) or tonumber(costTbl[#costTbl]) or 7500
			local forged = tonumber(item.Forged) or 0
			local grow = tonumber(rf.Grow) or 1.5
			local roundStep = math.max(1, tonumber(rf.Round) or 50)
			return math.floor((baseCost * (grow ^ forged)) / roundStep + 0.5) * roundStep
		end

		local function resolvePendingImplantOffers(manual: boolean?): (number, string)
			if not V37.ImplantsRemote then
				return 0, "ไม่พบ Remote Implants"
			end
			local data = parseImplantsData()
			local resolved = 0
			local lastSummary = "ไม่มีข้อเสนอ Reforge ที่ค้างอยู่"
			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" and type(item.Offer) == "table" then
					local offer = item.Offer
					local lineIdx = tonumber(offer.Line)
					local rolls = offer.Rolls
					if lineIdx and type(rolls) == "table" and type(item.Lines) == "table" and type(item.Lines[lineIdx]) == "table" then
						local origLine = item.Lines[lineIdx]
						local origScore = scoreImplantLine(origLine, state.implantBuildPreset)
						local bestChoice = 0
						local bestScore = origScore
						local bestLine = origLine
						for rIdx, rollRow in ipairs(rolls) do
							if type(rollRow) == "table" then
								local rScore = scoreImplantLine(rollRow, state.implantBuildPreset)
								if rScore > bestScore + 0.01 then
									bestScore = rScore
									bestChoice = rIdx
									bestLine = rollRow
								end
							end
						end
						V37.ImplantsRemote:FireServer("Keep", item.Id, bestChoice)
						resolved += 1
						local origTxt = string.format("%s+%s (T%s)", tostring(origLine[1] or "?"), tostring(origLine[2] or "?"), tostring(origLine[3] or "?"))
						local pickTxt = string.format("%s+%s (T%s)", tostring(bestLine[1] or "?"), tostring(bestLine[2] or "?"), tostring(bestLine[3] or "?"))
						lastSummary = if bestChoice == 0
							then string.format("เก็บค่าเดิม %s (ดีกว่าผลสุ่มใหม่)", origTxt)
							else string.format("อัปเกรดสำเร็จ! %s → %s (+%.1f pts)", origTxt, pickTxt, bestScore - origScore)
					end
				end
			end
			if manual then
				V37.safeNotify({
					Title = "Implant Reforge Picker",
					Content = lastSummary,
					Icon = if resolved > 0 then "sparkles" else "info",
					Duration = 4,
				})
			end
			return resolved, lastSummary
		end

		local function smartReforgeEquippedSlot(slotIndex: number)
			if not V37.ImplantsRemote then
				V37.safeNotify({ Title = "Smart Reforge", Content = "ไม่พบ Remote Implants", Icon = "triangle-alert", Duration = 3 })
				return
			end
			if V37.reforgeBusy then
				V37.safeNotify({ Title = "Smart Reforge", Content = "กำลัง Reforge อยู่ กรุณารอสักครู่...", Icon = "info", Duration = 2.5 })
				return
			end
			local data = parseImplantsData()
			local curClass = tostring(lp:GetAttribute("Class") or "")
			local curSlots = if type(data.On[curClass]) == "table" then data.On[curClass] else {}
			local targetId = tonumber(curSlots[slotIndex])
			local targetItem: any = nil
			if targetId then
				for _, it in ipairs(data.Items) do
					if type(it) == "table" and it.Id == targetId then
						targetItem = it
						break
					end
				end
			end
			if not targetItem then
				V37.safeNotify({
					Title = "Smart Reforge",
					Content = string.format("ไม่พบ Implant ใน Slot %d ของ %s", slotIndex, curClass),
					Icon = "info",
					Duration = 3,
				})
				return
			end
			-- If this item already has an open Offer, resolve it first without spending Credits!
			if type(targetItem.Offer) == "table" and type(targetItem.Offer.Rolls) == "table" then
				resolvePendingImplantOffers(true)
				return
			end
			if type(targetItem.Lines) ~= "table" or #targetItem.Lines == 0 then
				V37.safeNotify({ Title = "Smart Reforge", Content = "Implant นี้ไม่มีแถวสเตตัสให้ Reforge", Icon = "info", Duration = 3 })
				return
			end

			-- Respect game's canForge rule: if Forge lock exists, only that line can be reforged; else pick weakest line
			local lineIdx: number? = nil
			if type(targetItem.Forge) == "number" and targetItem.Lines[targetItem.Forge] ~= nil then
				lineIdx = targetItem.Forge
			else
				local worstScore = math.huge
				for i, lRow in ipairs(targetItem.Lines) do
					local sc = scoreImplantLine(lRow, state.implantBuildPreset)
					if sc < worstScore then
						worstScore = sc
						lineIdx = i
					end
				end
			end
			if not lineIdx then
				return
			end

			local cost = getImplantReforgeCost(targetItem)
			local curCredits = tonumber(lp:GetAttribute("Credits")) or 0
			if curCredits < cost then
				V37.safeNotify({
					Title = "Credits ไม่พอสำหรับ Reforge",
					Content = string.format("ต้องใช้ %s Credits (มี %s)", formatNum(cost), formatNum(curCredits)),
					Icon = "triangle-alert",
					Duration = 3.5,
				})
				return
			end

			V37.reforgeBusy = true
			local origRow = targetItem.Lines[lineIdx]
			V37.safeNotify({
				Title = string.format("Smart Reforge Slot %d...", slotIndex),
				Content = string.format("กำลังสุ่มแถว #%d (%s+%s) ใช้ %s Credits...", lineIdx, tostring(origRow[1] or "?"), tostring(origRow[2] or "?"), formatNum(cost)),
				Icon = "sparkles",
				Duration = 2.5,
			})
			V37.ImplantsRemote:FireServer("Reforge", targetItem.Id, lineIdx)

			-- Wait for server to populate item.Offer, then automatically keep highest-scored roll!
			local deadline = os.clock() + 4.2
			local foundOffer = false
			while maid:IsAlive() and os.clock() < deadline do
				task.wait(0.25)
				local fresh = parseImplantsData()
				for _, it in ipairs(fresh.Items) do
					if type(it) == "table" and it.Id == targetItem.Id and type(it.Offer) == "table" and type(it.Offer.Rolls) == "table" then
						foundOffer = true
						break
					end
				end
				if foundOffer then
					break
				end
			end
			V37.reforgeBusy = false
			if foundOffer then
				resolvePendingImplantOffers(true)
			else
				V37.safeNotify({
					Title = "Smart Reforge",
					Content = "รอผลจากเซิร์ฟเวอร์เกินกำหนด (ถ้ามี Offer เด้งขึ้นระบบจะเลือกค่าที่ดีที่สุดให้อัตโนมัติ)",
					Icon = "info",
					Duration = 3.5,
				})
			end
		end

		local function autoLockHighTierImplantsOnce(): boolean
			if not V37.ImplantsRemote or state.autoLockHighImplants == false then
				return false
			end
			local minTier = if state.implantLockTierMode == IMPLANT_LOCK_LEG_MYTHIC then 4 else 5
			local data = parseImplantsData()
			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" and (tonumber(item.Tier) or 0) >= minTier and item.Lock ~= true then
					V37.ImplantsRemote:FireServer("Lock", item.Id)
					return true
				end
			end
			return false
		end

		local function buyImplantCaseWithCredits(caseKind: string)
			if not V37.ImplantsRemote then
				return
			end
			local cDef = V37.ImplantsCfg and V37.ImplantsCfg.Cases and V37.ImplantsCfg.Cases[caseKind]
			local price = (type(cDef) == "table" and tonumber(cDef.Price)) or (if caseKind == "Elite" then 30000 else 15000)
			local curCredits = tonumber(lp:GetAttribute("Credits")) or 0
			if curCredits < price then
				WindUI:Notify({
					Title = "Credits ไม่พอ",
					Content = string.format("ต้องการ %s Credits (มี %s)", formatNum(price), formatNum(curCredits)),
					Icon = "triangle-alert",
					Duration = 3,
				})
				return
			end
			V37.ImplantsRemote:FireServer("Buy", caseKind)
			WindUI:Notify({
				Title = "Bought Implant Case!",
				Content = string.format("ซื้อ %s Implant Case แล้ว (-%s Credits)", caseKind, formatNum(price)),
				Icon = "box",
				Duration = 3,
			})
		end

		local function buyCrateWithCredits(tierName: string)
			if not ShopRemote then
				return
			end
			local cDef = LootCfg and LootCfg.Crates and LootCfg.Crates[tierName]
			local price = type(cDef) == "table" and tonumber(cDef.Price)
			if not price or price <= 0 then
				return
			end
			local curCredits = tonumber(lp:GetAttribute("Credits")) or 0
			if curCredits < price then
				WindUI:Notify({
					Title = "Credits ไม่พอ",
					Content = string.format("ซื้อ %s Crate ต้องใช้ %s Credits (มี %s)", tierName, formatNum(price), formatNum(curCredits)),
					Icon = "triangle-alert",
					Duration = 3,
				})
				return
			end
			ShopRemote:FireServer("BuyCrate", tierName)
			WindUI:Notify({
				Title = "Crate Purchased!",
				Content = string.format("ซื้อ %s Crate แล้ว (-%s Credits)", tierName, formatNum(price)),
				Icon = "box",
				Duration = 3,
			})
		end

		-- Pure-Executor Free Strength Rush Status (zero capability stripping!)
		local function getStrengthRushStatus(): {
			activeLeft: number,
			freeIn: number,
			canClaimFree: boolean,
			inGroup: boolean,
			addMult: number,
			baseBoostMult: number,
			totalMult: number,
			isPaid: boolean,
		}
			local nowSrv = workspace:GetServerTimeNow()
			local rushCfg = (V37.RobuxCfg and V37.RobuxCfg.Rush) or { Add = 10, Bought = 20, Seconds = 600, Every = 3600 }
			local rushUntil = tonumber(lp:GetAttribute("RushUntil")) or 0
			local rushPaid = tonumber(lp:GetAttribute("RushPaid")) or 0
			local adAt = tonumber(lp:GetAttribute("AdAt")) or 0
			local inGroup = lp:GetAttribute("InGroup") == true
			local paidLeft = math.max(0, rushPaid - nowSrv)
			local freeLeft = math.max(0, rushUntil - nowSrv)
			local activeLeft = math.max(paidLeft, freeLeft)
			local freeIn = math.max(0, adAt + (tonumber(rushCfg.Seconds) or 600) + (tonumber(rushCfg.Every) or 3600) - nowSrv)
			local addMult = if paidLeft > 0 then (tonumber(rushCfg.Bought) or 20) elseif activeLeft > 0 then (tonumber(rushCfg.Add) or 10) else 0
			local boostsCount = math.max(
				tonumber(lp:GetAttribute("StrengthBoosts")) or 0,
				if lp:GetAttribute("PassStrength") == true then 4 else 0
			)
			local baseBoostMult = 2 ^ boostsCount
			return {
				activeLeft = activeLeft,
				freeIn = freeIn,
				canClaimFree = inGroup and activeLeft <= 0 and freeIn <= 0,
				inGroup = inGroup,
				addMult = addMult,
				baseBoostMult = baseBoostMult,
				totalMult = baseBoostMult + addMult,
				isPaid = paidLeft > 0,
			}
		end

		local function tryClaimFreeStrengthRush(manual: boolean?): boolean
			if not V37.RobuxRemote then
				return false
			end
			local rSt = getStrengthRushStatus()
			if not rSt.canClaimFree then
				if manual then
					local msg = if not rSt.inGroup
						then "ต้องเข้ากลุ่มเกม (ID: 15813754) ก่อนถึงจะกดรับ Free +10x Rush ได้"
						elseif rSt.activeLeft > 0 then string.format("Strength Rush กำลังทำงานอยู่ (+%dx • เหลือ %s)", rSt.addMult, formatDuration(rSt.activeLeft))
						else ("ยังไม่ถึงรอบรับฟรี — เหลือเวลา " .. formatDuration(rSt.freeIn))
					WindUI:Notify({ Title = "Free Strength Rush", Content = msg, Icon = "info", Duration = 3 })
				end
				return false
			end
			local now = os.clock()
			if not manual then
				if V37.rushNeedsGroup or now < (V37.rushBackoffUntil or 0) or (now - V37.lastRushClaimTry < 10.0) then
					return false
				end
				local mode = tostring(state.rushClaimMode or RUSH_MODE_ONLY_CURLING)
				if mode == RUSH_MODE_ONLY_CURLING then
					if not isCurling() then
						return false
					end
				elseif mode == RUSH_MODE_AUTO_MAT then
					if not isCurling() then
						local joined = joinGymMatNow()
						if not joined then
							return false
						end
						task.wait(0.35)
						if not isCurling() then
							return false
						end
					end
				end
			end
			V37.lastRushClaimTry = now
			V37.RobuxRemote:FireServer("ClaimRush")
			if manual then
				WindUI:Notify({
					Title = "Free +10x Strength Rush",
					Content = "ส่งคำขอรับ Free +10x Strength Rush แล้ว (รอเซิร์ฟเวอร์ยืนยัน)...",
					Icon = "flame",
					Duration = 2.5,
				})
			end
			return true
		end

		-- Safe Auto Self-Revive (ONLY uses FreeRevive or owned Revives tokens — NEVER opens Robux prompt!)
		local function checkAutoSelfRevive(now: number)
			if not isMissions or state.autoSelfRevive == false or not V37.RobuxRemote then
				V37.downedSince = nil
				return
			end
			if lp:GetAttribute("Downed") ~= true then
				V37.downedSince = nil
				return
			end
			local hasFree = lp:GetAttribute("FreeRevive") == true
			local stock = tonumber(lp:GetAttribute("Revives")) or 0
			if not hasFree and stock <= 0 then
				return
			end
			if not V37.downedSince then
				V37.downedSince = now
				return
			end
			if (now - V37.downedSince) >= 0.75 and (now - V37.lastSelfReviveTry) >= 2.5 then
				V37.lastSelfReviveTry = now
				V37.RobuxRemote:FireServer("Revive")
				WindUI:Notify({
					Title = "Auto Self-Revive!",
					Content = if hasFree then "ใช้สิทธิ์ Free Revive ชุบตัวเองอัตโนมัติแล้ว!" else string.format("ใช้ Revive Token ชุบตัวเองแล้ว (เหลือ %d)", math.max(0, stock - 1)),
					Icon = "heart-pulse",
					Duration = 3.5,
				})
			end
		end

		-- Smart Targeted Auto-Abilities (Q/E with ground TargetPos) & Auto-Gadget (Seq + C4 Auto-Detonate)
		local abilityTargetsBuf: { any } = {}
		local function runSmartAbilitiesAndGadgets(now: number, lastCastAt: number): number
			if not (state.autoAbilityQ or state.autoAbilityE or state.autoGadget or state.autoFarmMaster) then
				return lastCastAt
			end
			if not isMissions or not CameraController or CameraController.lobby or (now - lastCastAt < 0.85) then
				return lastCastAt
			end
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if not hrp or not hum or hum.Health <= 0 or lp:GetAttribute("Downed") == true or lp:GetAttribute("Floored") == true then
				return lastCastAt
			end

			table.clear(abilityTargetsBuf)
			if ZombieRenderer and type(ZombieRenderer.targets) == "function" then
				pcall(ZombieRenderer.targets, abilityTargetsBuf)
			end
			local zCount = #abilityTargetsBuf
			if zCount <= 0 then
				return lastCastAt
			end

			local myPos = hrp.Position
			local nearestPos: Vector3? = nil
			local nearestDist = math.huge
			local bossPos: Vector3? = nil
			local bossDist = math.huge
			for i = 1, zCount do
				local z = abilityTargetsBuf[i]
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local d = (z.position - myPos).Magnitude
					if d < nearestDist then
						nearestDist = d
						nearestPos = z.position
					end
					if type(z.cfg) == "table" and z.cfg.Boss == true and d < bossDist then
						bossDist = d
						bossPos = z.position
					end
				end
			end

			local target3d = if bossPos and bossDist <= 110 then bossPos else nearestPos
			local aimCf = CameraController.aimCFrame or (workspace.CurrentCamera and workspace.CurrentCamera.CFrame)
			if not aimCf then
				return lastCastAt
			end

			local origin = myPos + Vector3.new(0, 1.5, 0)
			local look = aimCf.LookVector
			if target3d then
				local toTgt = (target3d + Vector3.new(0, 2.0, 0)) - origin
				if toTgt.Magnitude > 0.2 then
					look = toTgt.Unit
				end
			end

			local nowSrv = workspace:GetServerTimeNow()
			if (state.autoAbilityQ or state.autoFarmMaster) and AbilityRemote then
				local readyAt = tonumber(lp:GetAttribute("AbilityQReady")) or math.huge
				if readyAt <= nowSrv then
					local abName = tostring(lp:GetAttribute("AbilityQ") or "")
					local abCfg = AbilitiesCfg and AbilitiesCfg[abName]
					local maxR = (type(abCfg) == "table" and tonumber(abCfg.Range)) or 140
					if not target3d or nearestDist <= maxR then
						if type(abCfg) == "table" and abCfg.Aimed == true then
							local spotPos = if abName == "Lifebloom" then myPos elseif target3d then target3d else (myPos + look * 20)
							AbilityRemote:FireServer("Q", origin, look, spotPos)
						else
							local castDir = look
							if type(abCfg) == "table" and abCfg.Kind == "MuleKick" and hum.MoveDirection.Magnitude > 0.1 then
								castDir = hum.MoveDirection.Unit
							end
							AbilityRemote:FireServer("Q", origin, castDir)
						end
						return now
					end
				end
			end

			if (state.autoAbilityE or state.autoFarmMaster) and AbilityRemote and AbilitiesCfg then
				local abName = tostring(lp:GetAttribute("AbilityE") or "")
				local abCfg = AbilitiesCfg[abName]
				local charge = tonumber(lp:GetAttribute("AbilityCharge")) or 0
				if type(abCfg) == "table" and type(abCfg.Charge) == "number" and charge >= abCfg.Charge then
					if abCfg.Aimed == true then
						local spotPos = target3d or (myPos + look * 20)
						AbilityRemote:FireServer("E", origin, look, spotPos)
					else
						local castDir = look
						if abCfg.Kind == "MuleKick" and hum.MoveDirection.Magnitude > 0.1 then
							castDir = hum.MoveDirection.Unit
						end
						AbilityRemote:FireServer("E", origin, castDir)
					end
					return now
				end
			end

			if (state.autoGadget or state.autoFarmMaster) and GadgetRemote then
				local gadgetName = tostring(lp:GetAttribute("Gadget") or "")
				local gCfg = V37.GadgetsCfg and V37.GadgetsCfg[gadgetName]
				if lp:GetAttribute("GadgetArmed") == true then
					if nearestDist <= 38 then
						GadgetRemote:FireServer("Use", 0, origin, look)
						return now
					end
				else
					local charges = tonumber(lp:GetAttribute("GadgetCharges")) or 0
					if charges > 0 then
						local shouldSkip = false
						local gKind = if type(gCfg) == "table" then tostring(gCfg.Kind or "") else ""
						if gadgetName == "MedStation" or gadgetName == "Lifeline" or gKind == "Mend" then
							local allyDown = false
							if gKind == "Mend" then
								for _, plr in ipairs(Players:GetPlayers()) do
									if plr ~= lp and plr:GetAttribute("Downed") == true then
										allyDown = true
										break
									end
								end
							end
							shouldSkip = (not allyDown) and ((hum.Health / math.max(1, hum.MaxHealth)) >= 0.78)
						elseif gadgetName == "AmmoCrate" then
							shouldSkip = (now - V37.lastAmmoCratePlace) < 42.0
						elseif gadgetName == "Floodlight" or gadgetName == "SmokeCanister" or gadgetName == "Grapnel" or gadgetName == "Parachute" or gKind == "Grapnel" then
							shouldSkip = true
						elseif gKind == "Place" and nearestDist > 42 then
							shouldSkip = true
						elseif nearestDist > 75 then
							shouldSkip = true
						end
						if not shouldSkip then
							if gadgetName == "AmmoCrate" then
								V37.lastAmmoCratePlace = now
							end
							V37.gadgetShotSeq += 1
							GadgetRemote:FireServer("Use", V37.gadgetShotSeq, origin, look)
							return now
						end
					end
				end
			end

			return lastCastAt
		end

		local function findEventXmasTreePos(): Vector3?
			local lobby = workspace:FindFirstChild("Lobby")
			if not lobby then
				return nil
			end
			local evName = (EventsCfg and type(EventsCfg.Current) == "string" and EventsCfg.Current) or "SlayBells"
			local decor = lobby:FindFirstChild(evName .. "Decor") or lobby:FindFirstChild("SlayBellsDecor")
			local treeFolder = decor and decor:FindFirstChild("Tree")
			local xmasTree = treeFolder and treeFolder:FindFirstChild("XmasTree")
			return if xmasTree then getItemWorldPos(xmasTree) else nil
		end

		local function claimDailyEventTreeGift(manual: boolean?): boolean
			if isMissions then
				if manual then
					V37.safeNotify({ Title = "Christmas Tree Gift", Content = "รับของขวัญใต้ต้นคริสต์มาสได้เฉพาะใน HQ เท่านั้น", Icon = "info", Duration = 3 })
				end
				return false
			end
			if lp:GetAttribute("EventGift") == true then
				if lp:GetAttribute("InGroup") == true and lp:GetAttribute("EventGroup") == false and EventRemote then
					EventRemote:FireServer("Group")
				end
				if manual then
					V37.safeNotify({ Title = "Christmas Tree Gift", Content = "วันนี้คุณรับของขวัญใต้ต้นคริสต์มาสครบแล้ว ✓ (+50 Bells + 5,000 Cr)", Icon = "check", Duration = 3 })
				end
				return false
			end
			local now = os.clock()
			if not manual and (now - V37.lastTreeGiftTry < 15.0) then
				return false
			end
			local treePos = findEventXmasTreePos()
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not treePos or not hrp then
				if manual then
					V37.safeNotify({ Title = "Christmas Tree Gift", Content = "ไม่พบต้นคริสต์มาสใน HQ", Icon = "info", Duration = 3 })
				end
				return false
			end
			V37.lastTreeGiftTry = now
			local wasCurling = isCurling()
			local origCf = hrp.CFrame
			local grabCf = CFrame.new(treePos + Vector3.new(0, 2.8, 3.0))
			local deadline = os.clock() + 0.85
			while maid:IsAlive() and hrp.Parent and os.clock() < deadline do
				if lp:GetAttribute("EventGift") == true then
					break
				end
				pcall(function()
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = grabCf
				end)
				task.wait(0.08)
			end
			if lp:GetAttribute("InGroup") == true and lp:GetAttribute("EventGroup") == false and EventRemote then
				EventRemote:FireServer("Group")
			end
			if hrp.Parent then
				pcall(function()
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = origCf
				end)
			end
			if wasCurling and not isCurling() then
				task.wait(0.15)
				pcall(joinGymMatNow)
			end
			local gotIt = lp:GetAttribute("EventGift") == true
			if gotIt or manual then
				V37.safeNotify({
					Title = if gotIt then "🎄 Christmas Tree Daily Gift!" else "Christmas Tree Gift",
					Content = if gotIt then "รับของขวัญประจำวันใต้ต้นคริสต์มาสแล้ว (+50 Slay Bells + 5,000 Credits)!" else "ลองเข้าใกล้ต้นคริสต์มาสแล้ว (รอเซิร์ฟเวอร์ยืนยัน)",
					Icon = "gift",
					Duration = 4,
				})
				if gotIt and companionRef then
					companionRef.SendEvent("event", "รับของขวัญต้นคริสต์มาสประจำวัน (+50 Bells + 5,000 Cr)")
				end
			end
			return gotIt
		end

		local function getWeekendStatusText(): string
			local wCfg = V37.WeekendCfg
			if type(wCfg) ~= "table" then
				return "ปกติ (1x)"
			end
			local nowSrv = workspace:GetServerTimeNow()
			local starts = tonumber(wCfg.Starts) or 0
			local ends = tonumber(wCfg.Ends) or 0
			local strMul = tonumber(wCfg.Strength) or 2
			local xpMul = tonumber(wCfg.Xp) or 2
			if starts > 0 and ends > nowSrv and nowSrv >= starts then
				return string.format("🔥 ACTIVE %dx STR • %dx XP (เหลือ %s)", strMul, xpMul, formatDuration(ends - nowSrv))
			elseif starts > nowSrv then
				return string.format("เริ่มใน %s (%dx STR • %dx XP)", formatDuration(starts - nowSrv), strMul, xpMul)
			end
			return "ปกติ (1x — รอรอบถัดไป)"
		end

		local function getEventTrackAndPitySummary(): string
			local bells = math.floor(tonumber(lp:GetAttribute("Bells")) or 0)
			local bellsEarned = math.floor(tonumber(lp:GetAttribute("BellsEarned")) or 0)
			local claimedStr = "," .. tostring(lp:GetAttribute("EventTrack") or "") .. ","
			local claimedCount = 0
			local totalTiers = 0
			local nextTierText = "ครบทุกขั้นแล้ว ✓"
			local evCfg: any = nil
			if EventsCfg and type(EventsCfg.get) == "function" then
				local okEv, evVal = pcall(EventsCfg.get)
				if okEv and type(evVal) == "table" then
					evCfg = evVal
				end
			end
			if evCfg and type(evCfg.Track) == "table" then
				totalTiers = #evCfg.Track
				for idx, tier in ipairs(evCfg.Track) do
					local isDone = string.find(claimedStr, "," .. tostring(idx) .. ",", 1, true) ~= nil
					if isDone then
						claimedCount += 1
					elseif nextTierText == "ครบทุกขั้นแล้ว ✓" and type(tier) == "table" then
						local need = tonumber(tier.Need) or 0
						local rewardParts: { string } = {}
						if tier.ImplantCase then table.insert(rewardParts, tostring(tier.ImplantCase) .. " Implant") end
						if tier.Crate then table.insert(rewardParts, tostring(tier.Crate) .. " Crate") end
						if tier.SkinCrate then table.insert(rewardParts, "Skin Crate") end
						if tier.Wrap then table.insert(rewardParts, "Wrap:" .. tostring(tier.Wrap)) end
						if tier.Plate then table.insert(rewardParts, "Plate:" .. tostring(tier.Plate)) end
						if tier.Frame then table.insert(rewardParts, "Frame:" .. tostring(tier.Frame)) end
						if tier.Title then table.insert(rewardParts, "Title:" .. tostring(tier.Title)) end
						nextTierText = string.format("ขั้น %d (%d/%d): %s", idx, bellsEarned, need, table.concat(rewardParts, " + "))
					end
				end
			end

			local eqDone = 0
			local eqTotal = 0
			local eqDetailParts: { string } = {}
			local rawEq = lp:GetAttribute("EventQuests")
			if type(rawEq) == "string" and rawEq ~= "" then
				local okEq, eqData = pcall(function() return HttpService:JSONDecode(rawEq) end)
				if okEq and type(eqData) == "table" and type(eqData.List) == "table" then
					local qListCfg = evCfg and type(evCfg.Quests) == "table" and evCfg.Quests.List
					eqTotal = #eqData.List
					for _, row in ipairs(eqData.List) do
						if type(row) == "table" then
							local qId = tonumber(row[1]) or 0
							local prog = math.floor(tonumber(row[2]) or 0)
							local claimed = row[3] == true
							if claimed then
								eqDone += 1
							end
							local qDef = qListCfg and qListCfg[qId]
							local goal = (type(qDef) == "table" and tonumber(qDef.Goal)) or 1
							local statShort = (type(qDef) == "table" and tostring(qDef.Stat or ("#" .. tostring(qId)))) or ("#" .. tostring(qId))
							local badge = if claimed then "✓" elseif prog >= goal then "CLAIM!" else string.format("%d/%d", prog, goal)
							table.insert(eqDetailParts, string.format("%s [%s]", statShort, badge))
						end
					end
				end
			end

			local pityStr = tostring(lp:GetAttribute("Pity") or "")
			local mutPity = tonumber(string.match(pityStr, "Mutagen=(%d+)")) or 0
			local mutPityNeed = (LootCfg and LootCfg.Pity and LootCfg.Pity.Mutagen and tonumber(LootCfg.Pity.Mutagen.After)) or 50
			local gId = tostring(lp:GetAttribute("GuildId") or "")
			local guildLine = if gId ~= "" then "Guild: เชื่อมต่อแล้ว (Auto-Claim ON)" else "Guild: ยังไม่ได้เข้ากิลด์"
			local treeGiftStatus = if lp:GetAttribute("EventGift") == true then "✓ รับแล้ว" else "🎁 พร้อมรับ (+50 Bells + 5k Cr)!"

			return string.format(
				"Slay Bells: %s (สะสม %s)  |  Event Track: %d/%d ขั้น\nรางวัลถัดไป: %s\nของขวัญต้นคริสต์มาสวันนี้: %s  |  Mutagen Pity: %d/%d\nEvent Quests (%d/%d): %s\n%s",
				formatNum(bells),
				formatNum(bellsEarned),
				claimedCount,
				totalTiers,
				nextTierText,
				treeGiftStatus,
				mutPity,
				mutPityNeed,
				eqDone,
				eqTotal,
				if #eqDetailParts > 0 then table.concat(eqDetailParts, " • ") else "-",
				guildLine
			)
		end

		local function getImplantsDashboardText(): string
			local data = parseImplantsData()
			local cap = (V37.ImplantsCfg and tonumber(V37.ImplantsCfg.Most)) or 60
			local curClass = tostring(lp:GetAttribute("Class") or "-")
			local byId: { [number]: any } = {}
			local mythicCnt = 0
			local legCnt = 0
			local epicCnt = 0
			local pendingOffers = 0
			local rankedTop: { { item: any, score: number } } = {}
			for _, item in ipairs(data.Items) do
				if type(item) == "table" and type(item.Id) == "number" then
					byId[item.Id] = item
					local tr = tonumber(item.Tier) or 3
					if tr >= 5 then mythicCnt += 1 elseif tr == 4 then legCnt += 1 else epicCnt += 1 end
					if type(item.Offer) == "table" and type(item.Offer.Rolls) == "table" then
						pendingOffers += 1
					end
					table.insert(rankedTop, { item = item, score = scoreImplantItem(item, state.implantBuildPreset) })
				end
			end
			table.sort(rankedTop, function(a, b)
				return a.score > b.score
			end)
			local curSlots = if type(data.On[curClass]) == "table" then data.On[curClass] else {}
			local s1 = if type(curSlots[1]) == "number" then byId[curSlots[1]] else nil
			local s2 = if type(curSlots[2]) == "number" then byId[curSlots[2]] else nil

			local stdCases = tonumber(data.Cases.Standard) or 0
			local eliteCases = tonumber(data.Cases.Elite) or 0
			local mythCases = tonumber(data.Cases.Mythic) or 0
			local elitePity = tonumber(data.Pity.Elite) or 0
			local elitePityMax = (V37.ImplantsCfg and V37.ImplantsCfg.Cases and V37.ImplantsCfg.Cases.Elite and tonumber(V37.ImplantsCfg.Cases.Elite.Pity)) or 50
			local scrapIds, estCr = getScrapCandidateIds(data)
			local s1Rf = if s1 then (" • Reforge " .. formatNum(getImplantReforgeCost(s1)) .. " Cr") else ""
			local s2Rf = if s2 then (" • Reforge " .. formatNum(getImplantReforgeCost(s2)) .. " Cr") else ""

			local topLines: { string } = {}
			for i = 1, math.min(3, #rankedTop) do
				table.insert(topLines, string.format("#%d %s (%.0f pts)", i, formatImplantShort(rankedTop[i].item), rankedTop[i].score))
			end
			local offerTag = if pendingOffers > 0 then string.format("  |  ⚠ Pending Offer: %d", pendingOffers) else ""

			return string.format(
				"ตัวละครปัจจุบัน (%s)\n• Slot 1: %s%s\n• Slot 2: %s%s\nกระเป๋า: %d/%d (Mythic %d • Leg %d • Epic %d)  |  ย่อยได้: %d ชิ้น (+%s Cr)%s\nกล่อง Cases: Std %d • Elite %d • Mythic %d  |  Elite Pity: %d/%d (เหลือ %d)\nTop 3 ในกระเป๋า: %s",
				curClass,
				formatImplantShort(s1),
				s1Rf,
				formatImplantShort(s2),
				s2Rf,
				#data.Items,
				cap,
				mythicCnt,
				legCnt,
				epicCnt,
				#scrapIds,
				formatNum(estCr),
				offerTag,
				stdCases,
				eliteCases,
				mythCases,
				elitePity,
				elitePityMax,
				math.max(1, elitePityMax - elitePity),
				if #topLines > 0 then table.concat(topLines, " | ") else "-"
			)
		end

		local function runSystemDiagnostics(notifyUser: boolean?): string
			local remoteMap: { [string]: any } = {
				Gym = GymRemote, Rewards = RewardsRemote, Event = EventRemote, Codes = CodesRemote,
				Shop = ShopRemote, Loot = LootRemote, FastForward = FastForwardRemote, Reload = ReloadRemote,
				Ability = AbilityRemote, Gadget = GadgetRemote, UpgradeDraft = UpgradeDraftRemote,
				Replay = ReplayRemote, Continue = ContinueRemote, MissionResult = MissionResultRemote,
				Board = BoardRemote, Play = PlayRemote, Leave = LeaveRemote, Conquest = ConquestRemote,
				Raid = RaidRemote, SelectClass = SelectClassRemote, Implants = V37.ImplantsRemote,
				Guild = V37.GuildRemote, Robux = V37.RobuxRemote,
			}
			local rOk, rTot = 0, 0
			local missingR: { string } = {}
			for k, v in pairs(remoteMap) do
				rTot += 1
				if v ~= nil then rOk += 1 else table.insert(missingR, k) end
			end
			local modMap: { [string]: any } = {
				Camera = CameraController, Weapon = WeaponController, Zombie = ZombieRenderer,
				Upgrades = UpgradesMod, Danger = DangerMod, Mission = MissionMod,
				Strength = StrengthCfg, Weapons = WeaponsCfg, Operator = OperatorCfg,
				Implants = V37.ImplantsCfg, Events = EventsCfg, Rewards = RewardsCfg,
				Loot = LootCfg, Conquest = ConquestCfg, Weekend = V37.WeekendCfg,
			}
			local mOk, mTot = 0, 0
			local missingM: { string } = {}
			for k, v in pairs(modMap) do
				mTot += 1
				if v ~= nil then mOk += 1 else table.insert(missingM, k) end
			end
			local bridgeReady = resolveWeaponReloadBridge()
			local execName = "Unknown"
			if type(identifyexecutor) == "function" then
				local okE, n, v = pcall(identifyexecutor)
				if okE then
					execName = tostring(n) .. (if v then (" " .. tostring(v)) else "")
				end
			end
			local tid = if type(getthreadidentity) == "function" then getthreadidentity() else -1
			local report = string.format(
				"Executor: %s (Identity %d)  |  Zone: %s\nRemotes: %d/%d OK%s  |  Modules: %d/%d OK%s\nWeapon Bridge: %s  |  Config FS: %s  |  WS Companion: %s\nAPIs: Drawing=%s • Prompt=%s • QueueTP=%s • Request=%s",
				execName,
				tid,
				if isMissions then "MISSIONS" else "HQ",
				rOk,
				rTot,
				if #missingR > 0 then (" (ขาด: " .. table.concat(missingR, ",") .. ")") else "",
				mOk,
				mTot,
				if #missingM > 0 then (" (ขาด: " .. table.concat(missingM, ",") .. ")") else "",
				if bridgeReady then "READY ✓" else "STANDBY",
				if Config.HasFilesystem() then "READY ✓" else "MEMORY",
				if companionRef and companionRef.IsConnected() then "CONNECTED ✓" else "STANDBY",
				if typeof(Drawing) == "table" then "✓" else "✗",
				if type(fireproximityprompt) == "function" then "✓" else "✗",
				if type(queue_on_teleport) == "function" then "✓" else "✗",
				if type(request) == "function" or type(http_request) == "function" then "✓" else "✗"
			)
			if V37.DiagnosticsCard then
				pcall(function()
					V37.ensureUiIdentity()
					V37.DiagnosticsCard:SetDesc(report)
				end)
			end
			if notifyUser then
				V37.safeNotify({
					Title = "System Self-Check: " .. (if rOk == rTot and mOk == mTot then "100% HEALTHY ✓" else "CHECK DETAILS"),
					Content = string.format("Remotes %d/%d • Modules %d/%d • Bridge %s • Identity %d", rOk, rTot, mOk, mTot, if bridgeReady then "OK" else "Standby", tid),
					Icon = if rOk == rTot and mOk == mTot then "shield-check" else "triangle-alert",
					Duration = 4,
				})
			end
			return report
		end

		V37.parseImplantsData = parseImplantsData
		V37.scoreImplantItem = scoreImplantItem
		V37.scoreImplantLine = scoreImplantLine
		V37.getImplantReforgeCost = getImplantReforgeCost
		V37.resolvePendingImplantOffers = resolvePendingImplantOffers
		V37.smartReforgeEquippedSlot = smartReforgeEquippedSlot
		V37.formatImplantShort = formatImplantShort
		V37.autoEquipBestImplants = autoEquipBestImplants
		V37.scrapWeakImplantsNow = scrapWeakImplantsNow
		V37.openSelectedImplantCaseOnce = openSelectedImplantCaseOnce
		V37.autoLockHighTierImplantsOnce = autoLockHighTierImplantsOnce
		V37.buyImplantCaseWithCredits = buyImplantCaseWithCredits
		V37.buyCrateWithCredits = buyCrateWithCredits
		V37.getStrengthRushStatus = getStrengthRushStatus
		V37.tryClaimFreeStrengthRush = tryClaimFreeStrengthRush
		V37.checkAutoSelfRevive = checkAutoSelfRevive
		V37.runSmartAbilitiesAndGadgets = runSmartAbilitiesAndGadgets
		V37.claimDailyEventTreeGift = claimDailyEventTreeGift
		V37.getWeekendStatusText = getWeekendStatusText
		V37.getEventTrackAndPitySummary = getEventTrackAndPitySummary
		V37.getImplantsDashboardText = getImplantsDashboardText
		V37.runSystemDiagnostics = runSystemDiagnostics
	end)()

	-- ============================================================
	--  WebSocket Companion Attachment (Live Telemetry + Remote Control)
	-- ============================================================
	companionRef = ctx.Companion.Attach(maid, {
		version = entry.version,
		getEnabled = function()
			return g.companionEnabled ~= false
		end,
		getUrl = function()
			return g.companionUrl or "ws://127.0.0.1:8765"
		end,
		getTelemetry = function()
			local s = getGymStats()
			local zCount = if ZombieRenderer and type(ZombieRenderer.count) == "function" then ZombieRenderer.count() else 0
			return {
				gameId = entry.id,
				gameName = entry.name,
				zone = if isMissions then "MISSIONS" else "HQ",
				player = lp.DisplayName,
				username = lp.Name,
				profile = activeProfile,
				stats = {
					rebirths = s.rebirths,
					maxRebirths = s.maxRebirths,
					sessionRebirths = math.max(0, s.rebirths - startRebirths),
					strength = s.strength,
					strengthFormatted = formatNum(s.strength),
					strengthLevel = s.strengthLevel,
					rebirthAt = s.rebirthAt,
					progressPct = math.floor(math.clamp((s.strengthLevel / math.max(1, s.rebirthAt)) * 1000, 0, 1000)) / 10,
					eta = latestEtaStr,
					curlsPerSec = math.floor(getCurlsPerSec() * 100) / 100,
					skillPoints = s.skillPoints,
					credits = s.credits,
					creditsFormatted = formatNum(s.credits),
					bells = s.bells,
					operatorLevel = s.operatorLevel,
					curling = s.curling,
					zombieCount = zCount,
					rapidFireMult = if state.rapidFire then (tonumber(state.rapidFireMult) or 1.5) else 1.0,
					liveDps = math.floor((getRollingCombatMetrics()) + 0.5),
					bellsEarned = math.floor(tonumber(lp:GetAttribute("BellsEarned")) or 0),
					rushLeft = math.floor(V37.getStrengthRushStatus().activeLeft),
					implantCount = #V37.parseImplantsData().Items,
					elitePity = tonumber(V37.parseImplantsData().Pity.Elite) or 0,
				},
				toggles = {
					autoClick = state.autoClick,
					autoRebirth = state.autoRebirth,
					autoJoinMat = state.autoJoinMat,
					autoClaimFreeRush = state.autoClaimFreeRush,
					autoSpendSkills = state.autoSpendSkills,
					autoClaimRewards = state.autoClaimRewards,
					autoClaimGuildQuests = state.autoClaimGuildQuests,
					autoClaimTreeGift = state.autoClaimTreeGift,
					autoSelfRevive = state.autoSelfRevive,
					autoOpenImplantCases = state.autoOpenImplantCases,
					autoLockHighImplants = state.autoLockHighImplants,
					autoResolveImplantOffer = state.autoResolveImplantOffer,
					autoFastForward = state.autoFastForward,
					autoPickUpgrade = state.autoPickUpgrade,
					aimbotEnabled = state.aimbotEnabled,
					noRecoil = state.noRecoil,
					noShake = state.noShake,
					noSpread = state.noSpread,
					rapidFire = state.rapidFire,
					forceFullAuto = state.forceFullAuto,
					instantEquip = state.instantEquip,
					noWeaponSlow = state.noWeaponSlow,
					fastMelee = state.fastMelee,
					fastReload = state.fastReload,
					autoReload = state.autoReload,
					autoSwitchWeapon = state.autoSwitchWeapon,
					autoMelee = state.autoMelee,
					autoDodge = state.autoDodge,
					smartKiteEnabled = state.smartKiteEnabled,
					smartKiteAutoInMaster = state.smartKiteAutoInMaster,
					smartQuestLoadout = state.smartQuestLoadout,
					autoFarmMaster = state.autoFarmMaster,
					autoMissionWalk = state.autoMissionWalk,
					autoWalkSupply = state.autoWalkSupply,
					autoInteractF = state.autoInteractF,
					zombieEsp = state.zombieEsp,
					dangerEsp = state.dangerEsp,
				},
			}
		end,
		onCommand = function(action: string, data: { [string]: any })
			if action == "set_toggle" and type(data.key) == "string" and type(state[data.key]) == "boolean" then
				state[data.key] = data.value == true
				if data.key == "fastReload" or data.key == "autoFarmMaster" then
					applyFastReload(false)
				end
				if data.key == "noSpread" or data.key == "autoFarmMaster" then
					applyNoSpread(false)
				end
				if data.key == "rapidFire"
					or data.key == "forceFullAuto"
					or data.key == "instantEquip"
					or data.key == "noWeaponSlow"
					or data.key == "fastMelee" then
					applyWeaponOverdrive(false)
				end
				autoSave()
				V37.safeNotify({
					Title = "Companion Remote",
					Content = string.format("%s -> %s", data.key, if state[data.key] then "ON" else "OFF"),
					Icon = "globe",
					Duration = 2,
				})
			elseif action == "rebirth_now" then
				tryRebirth(true)
			elseif action == "claim_rush" then
				task.spawn(V37.tryClaimFreeStrengthRush, true)
			elseif action == "claim_tree" then
				task.spawn(V37.claimDailyEventTreeGift, true)
			elseif action == "equip_best_implants" then
				task.spawn(V37.autoEquipBestImplants, true)
			elseif action == "claim_all" then
				local c = claimAllRewardsAndChallenges() + claimAllEventRewards()
				V37.safeNotify({ Title = "Companion Remote", Content = "Claimed " .. tostring(c) .. " rewards!", Icon = "gift", Duration = 2.5 })
			elseif action == "join_mat" then
				task.spawn(joinGymMatNow)
			elseif action == "test_webhook" and Webhook.IsValidUrl(g.webhookUrl) then
				task.spawn(Webhook.SendTest, g.webhookUrl)
			end
		end,
	})

	-- ============================================================
	--  TAB 1: Gym & Skill (HQ)
	-- ============================================================
	local GymTab = Window:Tab({
		Title = t("tab_zday_gym"),
		Icon = "dumbbell",
	})

	local LiveGymCard = GymTab:Paragraph({
		Title = "สถานะการฝึกแบบสด (Live Gym Dashboard)",
		Desc = "กำลังโหลดข้อมูล...",
	})

	GymTab:Section({ Title = "ระบบ Gym อัตโนมัติ (HQ)" })

	GymTab:Toggle({
		Title = "Auto Click (Gym)",
		Desc = "คลิกเร่งยกน้ำหนักอัตโนมัติ (ไม่แย่งเมาส์ พับจอได้)",
		Icon = "zap",
		Value = state.autoClick,
		Callback = function(v: boolean)
			state.autoClick = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "Auto Rebirth",
		Desc = "รีเบิร์ดอัตโนมัติทันทีที่ Strength Level ถึงเป้า",
		Icon = "refresh-cw",
		Value = state.autoRebirth,
		Callback = function(v: boolean)
			state.autoRebirth = v
			autoSave()
		end,
	})

	GymTab:Slider({
		Title = "ความเร็วคลิก (Clicks / Sec)",
		Desc = "เซิร์ฟเวอร์รับสูงสุด 6/วิ — แนะนำ 7-8 เพื่อให้เต็มสปีดเสมอ",
		Value = { Min = 1, Max = 10, Default = state.clicksPerSec },
		Step = 1,
		Callback = function(v: number)
			state.clicksPerSec = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "Auto-Join เสื่อ Gym อัตโนมัติ",
		Desc = "หากอยู่ใน HQ และยังไม่ได้ขึ้นเสื่อ จะวาร์ปขึ้นเสื่อว่างให้อัตโนมัติ",
		Icon = "footprints",
		Value = state.autoJoinMat,
		Callback = function(v: boolean)
			state.autoJoinMat = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "เลือกเสื่อ Heavy Weights (+1.5x) ก่อนเสมอ (ถ้ามี Pass)",
		Desc = "หากมี Gamepass Heavy จะวาร์ปขึ้นเสื่อทอง +1.5x ให้อัตโนมัติ (ถ้าไม่มีจะใช้เสื่อปกติ)",
		Icon = "crown",
		Value = state.preferHeavyGymMat ~= false,
		Callback = function(v: boolean)
			state.preferHeavyGymMat = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "Auto รับฟรี +10x Strength Rush ทุกชั่วโมง",
		Desc = "กดรับบัฟ +10x Strength ฟรี (10 นาที) อัตโนมัติเมื่อคูลดาวน์ครบ (คูลดาวน์เซิร์ฟเวอร์ 60 นาทีหลังจบ • รอบละ 70 นาที)",
		Icon = "flame",
		Value = state.autoClaimFreeRush ~= false,
		Callback = function(v: boolean)
			state.autoClaimFreeRush = v
			V37.rushNeedsGroup = false
			autoSave()
		end,
	})

	GymTab:Dropdown({
		Title = "เงื่อนไขการกดรับ Free +10x Strength Rush (Smart Rush)",
		Desc = "แนะนำ 'เฉพาะตอนยกเวทบนเสื่อ' เพื่อไม่เสียเวลาบัฟ 10 นาทีฟรี หรือ 'วาร์ปขึ้นเสื่อ + กดรับ' เพื่อให้ฟาร์มยิมให้อัตโนมัติทุกชั่วโมง",
		Values = RUSH_MODE_CHOICES,
		Value = state.rushClaimMode or RUSH_MODE_ONLY_CURLING,
		Callback = function(v: string)
			state.rushClaimMode = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "พักการลงด่าน Auto-Farm ชั่วคราวระหว่างที่ Strength Rush ทำงาน",
		Desc = "ถ้าเปิดไว้ ตอนมีบัฟ +10x/+20x Rush จะอยู่ยกเวทใน HQ จนครบ 10 นาทีก่อนแล้วค่อยลงด่านต่อ (คุ้มค่าบัฟ 100%)",
		Icon = "shield",
		Value = state.rushPauseDeploy == true,
		Callback = function(v: boolean)
			state.rushPauseDeploy = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "แจ้งเตือนเมื่อ Rebirth สำเร็จ",
		Icon = "bell",
		Value = state.rebirthNotify,
		Callback = function(v: boolean)
			state.rebirthNotify = v
			autoSave()
		end,
	})

	GymTab:Button({
		Title = "วาร์ปขึ้นเสื่อ Gym ทันที",
		Icon = "dumbbell",
		Callback = function()
			local ok = joinGymMatNow()
			WindUI:Notify({
				Title = "Gym Teleport",
				Content = if ok then "ขึ้นเสื่อ Gym แล้ว!" else "ไม่พบเสื่อ Gym ว่าง (ต้องอยู่ในโซน HQ)",
				Icon = "dumbbell",
				Duration = 2.5,
			})
		end,
	})

	GymTab:Button({
		Title = "กดรับ Free +10x Strength Rush ตอนนี้",
		Desc = "รับบัฟ +10x Strength ฟรี 10 นาที (ฟรีทุก 60 นาที ไม่เสีย Robux)",
		Icon = "flame",
		Callback = function()
			V37.tryClaimFreeStrengthRush(true)
		end,
	})

	GymTab:Button({
		Title = "Rebirth ตอนนี้เลย",
		Icon = "sparkles",
		Callback = function()
			tryRebirth(true)
		end,
	})

	GymTab:Section({ Title = "Auto Skill Tree (56 สกิล)" })

	local presetNames = { "Gym & Farm", "Full DPS", "Survival & Tank", "Tactics & Abilities", "Auto Any Open" }
	GymTab:Dropdown({
		Title = "สายอัปสกิล (Skill Build Preset)",
		Desc = "เลือกแนวทางการใช้ Skill Points อัตโนมัติ",
		Values = presetNames,
		Value = state.skillPreset,
		Callback = function(v: string)
			state.skillPreset = v
			autoSave()
		end,
	})

	GymTab:Toggle({
		Title = "Auto อัป Skill Tree อัตโนมัติ",
		Desc = "ใช้ Skill Points อัปสกิลตาม Preset ทันทีเมื่อมีแต้มพอ",
		Icon = "git-branch",
		Value = state.autoSpendSkills,
		Callback = function(v: boolean)
			state.autoSpendSkills = v
			autoSave()
		end,
	})

	GymTab:Button({
		Title = "อัปสกิลตาม Preset 1 ขั้นตอนนี้",
		Icon = "circle-plus",
		Callback = function()
			if not spendOneSkillPoint(false) then
				WindUI:Notify({
					Title = "Skill Tree",
					Content = "แต้มไม่พอ หรือสกิลใน Preset อัปครบหมดแล้ว",
					Icon = "info",
					Duration = 2.5,
				})
			end
		end,
	})

	GymTab:Section({ Title = "วาร์ปด่วนใน HQ (HQ Teleports)" })

	local hqSpotNames = { "Gym Mats", "Skill Tree", "Christmas Tree (Daily Gift)", "Shooting Range", "Gunsmith / Store", "Missions Table", "Lobby Spawn" }
	local selectedHqSpot = hqSpotNames[1]
	GymTab:Dropdown({
		Title = "จุดหมายใน HQ",
		Values = hqSpotNames,
		Value = selectedHqSpot,
		Callback = function(v: string)
			selectedHqSpot = v
		end,
	})

	GymTab:Button({
		Title = "วาร์ปไปจุดหมายที่เลือก",
		Icon = "map-pin",
		Callback = function()
			local spots = getHqWaypoints()
			local target = spots[selectedHqSpot]
			if target and teleportToCFrame(target) then
				V37.safeNotify({ Title = "HQ Teleport", Content = "วาร์ปไปยัง " .. selectedHqSpot .. " แล้ว", Icon = "map-pin", Duration = 2 })
			else
				V37.safeNotify({ Title = "HQ Teleport", Content = "ไม่พบจุดหมาย (ต้องอยู่ใน HQ)", Icon = "info", Duration = 2.5 })
			end
		end,
	})

	GymTab:Section({ Title = "ตรวจสอบสุขภาพระบบอัตโนมัติ (System Self-Check v3.8)" })

	V37.DiagnosticsCard = GymTab:Paragraph({
		Title = "สถานะการเชื่อมต่อ Remotes, Modules & Executor",
		Desc = "กำลังตรวจสอบระบบ...",
	})

	GymTab:Button({
		Title = "รัน System Health Check ตอนนี้",
		Desc = "เช็ก Remotes 23 ตัว, Modules 15 ตัว, Weapon Bridge, Identity และ Executor API ทั้งหมด",
		Icon = "shield-check",
		Callback = function()
			V37.runSystemDiagnostics(true)
		end,
	})

	-- ============================================================
	--  TAB 2: Rewards, Crates & Codes
	-- ============================================================
	local RewardsTab = Window:Tab({
		Title = t("tab_zday_rewards"),
		Icon = "gift",
	})

	local RewardsCard = RewardsTab:Paragraph({
		Title = "สถานะรางวัล, อีเวนต์ & กล่อง Crate",
		Desc = "กำลังตรวจสอบ...",
	})

	V37.EventTrackCard = RewardsTab:Paragraph({
		Title = "Slay Bells Event Track, Mutagen Pity & Guild",
		Desc = "กำลังโหลดข้อมูลอีเวนต์และกิลด์...",
	})

	RewardsTab:Section({ Title = "รับรางวัลอัตโนมัติ (Auto Claim)" })

	RewardsTab:Toggle({
		Title = "Auto Claim รางวัล Daily & Challenges",
		Desc = "รับล็อกอินรายวัน + เควสต์ Daily/Weekly/Vault ที่เสร็จแล้วอัตโนมัติ",
		Icon = "square-check",
		Value = state.autoClaimRewards,
		Callback = function(v: boolean)
			state.autoClaimRewards = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "Auto Claim รางวัล Event Track & Quests",
		Desc = "รับของรางวัลสายอีเวนต์ + เควสต์อีเวนต์ที่ทำครบจริง + โบนัสกลุ่มอัตโนมัติ",
		Icon = "calendar",
		Value = state.autoClaimEvents,
		Callback = function(v: boolean)
			state.autoClaimEvents = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "Auto Claim เควสกิลด์ที่เสร็จแล้ว (Guild Quests)",
		Desc = "กดรับแต้ม Guild Points จากเควสกิลด์ที่ทำครบแล้วอัตโนมัติ",
		Icon = "crown",
		Value = state.autoClaimGuildQuests ~= false,
		Callback = function(v: boolean)
			state.autoClaimGuildQuests = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "Auto รับของขวัญใต้ต้นคริสต์มาสประจำวัน (HQ)",
		Desc = "รับ +50 Slay Bells & +5,000 Credits ฟรีทุกวันอัตโนมัติเมื่ออยู่ HQ (วาร์ปไปรับและดีดกลับจุดเดิมใน 0.3 วิ)",
		Icon = "gift",
		Value = state.autoClaimTreeGift ~= false,
		Callback = function(v: boolean)
			state.autoClaimTreeGift = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "Auto เก็บกล่องของขวัญอีเวนต์ (ZY_Presents)",
		Desc = "เก็บกล่องของขวัญที่ดรอปในแมพให้อัตโนมัติ",
		Icon = "package",
		Value = state.autoCollectPresents,
		Callback = function(v: boolean)
			state.autoCollectPresents = v
			autoSave()
		end,
	})

	RewardsTab:Button({
		Title = "รับของขวัญใต้ต้นคริสต์มาสตอนนี้ (+50 Bells + 5,000 Cr)",
		Icon = "gift",
		Callback = function()
			task.spawn(V37.claimDailyEventTreeGift, true)
		end,
	})

	RewardsTab:Button({
		Title = "กดรับรางวัลทั้งหมดที่พร้อมตอนนี้ (Claim All)",
		Icon = "gift",
		Callback = function()
			local c1 = claimAllRewardsAndChallenges()
			local c2 = claimAllEventRewards()
			WindUI:Notify({
				Title = "Rewards Sweep",
				Content = string.format("ส่งคำสั่งรับรางวัลแล้ว %d รายการ (Daily/Quest: %d, Event: %d)", c1 + c2, c1, c2),
				Icon = "gift",
				Duration = 3,
			})
		end,
	})

	RewardsTab:Section({ Title = "Auto-Open Crates (เลือกเปิดแยกเกรด)" })

	RewardsTab:Toggle({
		Title = "เปิดใช้งาน Auto-Open Crates",
		Desc = "เปิดเฉพาะเกรดที่ติ๊กเลือกด้านล่าง (ปลอดภัย ไม่เปิด Mythic โดยไม่ตั้งใจ)",
		Icon = "box",
		Value = state.autoOpenCrates,
		Callback = function(v: boolean)
			state.autoOpenCrates = v
			autoSave()
		end,
	})

	RewardsTab:Toggle({
		Title = "เปิด Standard Crate",
		Value = state.crateOpenStandard,
		Callback = function(v: boolean) state.crateOpenStandard = v; autoSave() end,
	})
	RewardsTab:Toggle({
		Title = "เปิด Military Crate",
		Value = state.crateOpenMilitary,
		Callback = function(v: boolean) state.crateOpenMilitary = v; autoSave() end,
	})
	RewardsTab:Toggle({
		Title = "เปิด Prototype Crate",
		Value = state.crateOpenPrototype,
		Callback = function(v: boolean) state.crateOpenPrototype = v; autoSave() end,
	})
	RewardsTab:Toggle({
		Title = "เปิด Mutagen Crate",
		Value = state.crateOpenMutagen,
		Callback = function(v: boolean) state.crateOpenMutagen = v; autoSave() end,
	})
	RewardsTab:Toggle({
		Title = "เปิด Mythic Crate (ระวัง! ใช้เมื่ออยากเปิดอัตโนมัติเท่านั้น)",
		Icon = "crown",
		Value = state.crateOpenMythic,
		Callback = function(v: boolean) state.crateOpenMythic = v; autoSave() end,
	})

	RewardsTab:Button({
		Title = "เปิดกล่องที่เลือก 1 กล่องตอนนี้",
		Icon = "sparkles",
		Callback = function()
			local n = openSelectedCratesOnce()
			WindUI:Notify({
				Title = "Crate Opener",
				Content = if n > 0 then "ส่งคำสั่งเปิดกล่องแล้ว!" else "ไม่มีกล่องในเกรดที่เลือกไว้",
				Icon = "box",
				Duration = 2.5,
			})
		end,
	})

	RewardsTab:Section({ Title = "ซื้อกล่อง Crate ด้วย Credits (ไม่ใช้ Robux)" })

	RewardsTab:Button({
		Title = "ซื้อ Mutagen Vault (20,000 Credits • ลุ้น Mythic + เก็บ Pity)",
		Icon = "crown",
		Callback = function()
			V37.buyCrateWithCredits("Mutagen")
		end,
	})

	RewardsTab:Button({
		Title = "ซื้อ Prototype Case (6,000 Credits)",
		Icon = "box",
		Callback = function()
			V37.buyCrateWithCredits("Prototype")
		end,
	})

	RewardsTab:Button({
		Title = "ซื้อ Military Crate (2,500 Credits)",
		Icon = "box",
		Callback = function()
			V37.buyCrateWithCredits("Military")
		end,
	})

	RewardsTab:Button({
		Title = "ซื้อ Standard Crate (1,000 Credits)",
		Icon = "box",
		Callback = function()
			V37.buyCrateWithCredits("Standard")
		end,
	})

	RewardsTab:Section({ Title = "ระบบใส่โค้ด (Codes)" })

	RewardsTab:Button({
		Title = "ใส่โค้ดฟรีทั้งหมดอัตโนมัติ (" .. tostring(#ACTIVE_CODES) .. " โค้ด)",
		Desc = table.concat(ACTIVE_CODES, " • "),
		Icon = "ticket",
		Callback = function()
			if not CodesRemote then
				return
			end
			task.spawn(function()
				for _, code in ipairs(ACTIVE_CODES) do
					CodesRemote:FireServer("Redeem", code)
					task.wait(0.6)
				end
				WindUI:Notify({
					Title = "Codes Redeemed",
					Content = "ส่งโค้ดทั้งหมดเรียบร้อยแล้ว (" .. table.concat(ACTIVE_CODES, ", ") .. ")",
					Icon = "ticket",
					Duration = 3.5,
				})
			end)
		end,
	})

	local customCode = ""
	RewardsTab:Input({
		Title = "ใส่โค้ดเพิ่มเติม (Custom Code)",
		Placeholder = "พิมพ์โค้ดที่นี่...",
		Callback = function(v: string)
			customCode = v or ""
		end,
	})

	RewardsTab:Button({
		Title = "ส่งโค้ดที่พิมพ์ (Redeem)",
		Icon = "send",
		Callback = function()
			local trimmed = (string.gsub(customCode, "^%s*(.-)%s*$", "%1"))
			if trimmed == "" or not CodesRemote then
				return
			end
			CodesRemote:FireServer("Redeem", trimmed)
			WindUI:Notify({ Title = "Redeem Code", Content = "ส่งโค้ด: " .. trimmed, Icon = "ticket", Duration = 2.5 })
		end,
	})

	-- ============================================================
	--  TAB 3: Implants Manager & Automation Suite (v3.7.0)
	-- ============================================================
	;(function()
		local ImplantsTab = Window:Tab({
			Title = t("tab_zday_implants"),
			Icon = "layers",
		})

		V37.ImplantsCard = ImplantsTab:Paragraph({
			Title = "สถานะ Implants, กล่อง Case & Elite Mythic Pity (Live)",
			Desc = "กำลังอ่านข้อมูล Implants...",
		})

		ImplantsTab:Section({ Title = "1. จัดชุด Implant ที่ดีที่สุดอัตโนมัติ (Smart Best Equip)" })

		ImplantsTab:Dropdown({
			Title = "สายการประเมินคะแนน (Implant Build Preset)",
			Desc = "จัดอันดับ Special (Reaper/Afterimage/Void/Phoenix/GiantKiller/Arc) + ค่าสเตตัสตามสายที่เลือก",
			Values = IMPLANT_PRESET_CHOICES,
			Value = state.implantBuildPreset or IMPLANT_PRESET_BALANCED,
			Callback = function(v: string)
				state.implantBuildPreset = v
				autoSave()
			end,
		})

		ImplantsTab:Toggle({
			Title = "สวมใส่ชุดที่ดีที่สุดให้ทุกตัวละครพร้อมกัน (Apply to ALL Operators)",
			Desc = "เปิด = ใส่ Slot 1 & 2 ให้ทุกตัวละครในคลัง | ปิด = ใส่เฉพาะตัวละครที่ถืออยู่ตอนนี้",
			Icon = "users",
			Value = state.implantApplyAllOps ~= false,
			Callback = function(v: boolean)
				state.implantApplyAllOps = v
				autoSave()
			end,
		})

		ImplantsTab:Button({
			Title = "สวมใส่ 2 Implant ที่ดีที่สุดทันที (Auto-Equip Best 2)",
			Desc = "คำนวณคะแนนทุกชิ้นในกระเป๋า (ไม่ซ้อน Special แบบ Alone) และสวมใส่ให้อัตโนมัติในคลิกเดียว",
			Icon = "sparkles",
			Callback = function()
				task.spawn(function()
					V37.autoEquipBestImplants(true)
				end)
			end,
		})

		ImplantsTab:Section({ Title = "2. เปิดกล่อง Implant Cases & ระบบล็อกกันพลาด (Auto-Lock)" })

		ImplantsTab:Toggle({
			Title = "เปิดใช้งาน Auto-Open Implant Cases",
			Desc = "เปิดกล่องเฉพาะเกรดที่ติ๊กด้านล่างอัตโนมัติ (หยุดเองเมื่อกระเป๋าใกล้เต็ม 60/60)",
			Icon = "box",
			Value = state.autoOpenImplantCases == true,
			Callback = function(v: boolean)
				state.autoOpenImplantCases = v
				autoSave()
			end,
		})

		ImplantsTab:Toggle({
			Title = "เปิด Standard Implant Case (Epic / 8% Leg)",
			Value = state.implantOpenStandard ~= false,
			Callback = function(v: boolean)
				state.implantOpenStandard = v
				autoSave()
			end,
		})

		ImplantsTab:Toggle({
			Title = "เปิด Elite Implant Case (Legendary / 5% Mythic • Pity 50)",
			Icon = "sparkles",
			Value = state.implantOpenElite == true,
			Callback = function(v: boolean)
				state.implantOpenElite = v
				autoSave()
			end,
		})

		ImplantsTab:Toggle({
			Title = "เปิด Mythic Implant Case (100% Mythic)",
			Icon = "crown",
			Value = state.implantOpenMythic == true,
			Callback = function(v: boolean)
				state.implantOpenMythic = v
				autoSave()
			end,
		})

		ImplantsTab:Button({
			Title = "เปิดกล่อง Implant Case ที่เลือก 1 กล่องตอนนี้",
			Icon = "box",
			Callback = function()
				V37.openSelectedImplantCaseOnce(true)
			end,
		})

		ImplantsTab:Toggle({
			Title = "Auto-Lock ชิ้นระดับสูงอัตโนมัติ (กันเผลอย่อยทิ้ง)",
			Desc = "ล็อกชิ้นระดับ Mythic (หรือ Legendary+Mythic) ให้อัตโนมัติทันทีที่มีในกระเป๋า",
			Icon = "shield-check",
			Value = state.autoLockHighImplants ~= false,
			Callback = function(v: boolean)
				state.autoLockHighImplants = v
				autoSave()
			end,
		})

		ImplantsTab:Dropdown({
			Title = "ระดับขั้นต่ำสำหรับ Auto-Lock",
			Values = IMPLANT_LOCK_CHOICES,
			Value = state.implantLockTierMode or IMPLANT_LOCK_MYTHIC,
			Callback = function(v: string)
				state.implantLockTierMode = v
				autoSave()
			end,
		})

		ImplantsTab:Section({ Title = "3. ย่อยชิ้นส่วนเกินเป็น Credits (Safe Auto-Scrap)" })

		ImplantsTab:Toggle({
			Title = "เปิดใช้งาน Safe Auto-Scrap อัตโนมัติ",
			Desc = "ย่อยเฉพาะชิ้นที่ไม่ได้ล็อก + ไม่ได้สวมใส่บนตัวละครใดๆ + ไม่ใช่ Mythic (ปิดไว้เป็นค่าเริ่มต้นเพื่อความปลอดภัย)",
			Icon = "trash-2",
			Value = state.autoScrapWeakImplants == true,
			Callback = function(v: boolean)
				state.autoScrapWeakImplants = v
				autoSave()
			end,
		})

		ImplantsTab:Dropdown({
			Title = "เกณฑ์การย่อย Implant (Scrap Filter)",
			Desc = "Epic Only = ย่อยเฉพาะสีม่วง (600 Cr) | +Low Legendary = ย่อยสีทองที่ไม่ติด Top 6 ด้วย (1,500 Cr)",
			Values = IMPLANT_SCRAP_CHOICES,
			Value = state.implantScrapMode or IMPLANT_SCRAP_EPIC,
			Callback = function(v: string)
				state.implantScrapMode = v
				autoSave()
			end,
		})

		ImplantsTab:Button({
			Title = "ย่อย Implant ที่เข้าเกณฑ์ตอนนี้ (Scrap Matching Now)",
			Desc = "ปลอดภัย 100%: ข้ามทุกชิ้นที่ล็อกไว้, สวมใส่อยู่, รอ Reforge หรือเป็นระดับ Mythic",
			Icon = "trash-2",
			Callback = function()
				V37.scrapWeakImplantsNow(true)
			end,
		})

		ImplantsTab:Section({ Title = "4. ซื้อกล่อง Implant Case ด้วย Credits (ไม่ใช้ Robux)" })

		ImplantsTab:Button({
			Title = "ซื้อ Elite Implant Case (30,000 Credits • การันตี Leg / Pity 50 Mythic)",
			Icon = "crown",
			Callback = function()
				V37.buyImplantCaseWithCredits("Elite")
			end,
		})

		ImplantsTab:Button({
			Title = "ซื้อ Standard Implant Case (15,000 Credits • Epic / 8% Leg)",
			Icon = "box",
			Callback = function()
				V37.buyImplantCaseWithCredits("Standard")
			end,
		})

		ImplantsTab:Section({ Title = "5. Smart Implant Reforge AI (สุ่มอัปเกรดสเตตัสอัตโนมัติ)" })

		ImplantsTab:Toggle({
			Title = "Auto-Pick ผลลัพธ์ Reforge ที่คะแนนสูงสุดอัตโนมัติ",
			Desc = "หากมีข้อเสนอ Reforge ค้างอยู่ ระบบจะเทียบคะแนน Original vs Roll 1 vs Roll 2 ตามสายที่เลือกและเก็บตัวที่ดีที่สุดทันที",
			Icon = "sparkles",
			Value = state.autoResolveImplantOffer ~= false,
			Callback = function(v: boolean)
				state.autoResolveImplantOffer = v
				autoSave()
			end,
		})

		ImplantsTab:Button({
			Title = "Smart Reforge แถวที่อ่อนที่สุด — Slot 1 (ใช้ Credits)",
			Desc = "เลือกแถวสเตตัสที่คะแนนต่ำสุดของ Implant Slot 1 แล้วสุ่ม Reforge พร้อมเลือกผลที่ดีที่สุดให้อัตโนมัติ",
			Icon = "refresh-cw",
			Callback = function()
				task.spawn(V37.smartReforgeEquippedSlot, 1)
			end,
		})

		ImplantsTab:Button({
			Title = "Smart Reforge แถวที่อ่อนที่สุด — Slot 2 (ใช้ Credits)",
			Desc = "เลือกแถวสเตตัสที่คะแนนต่ำสุดของ Implant Slot 2 แล้วสุ่ม Reforge พร้อมเลือกผลที่ดีที่สุดให้อัตโนมัติ",
			Icon = "refresh-cw",
			Callback = function()
				task.spawn(V37.smartReforgeEquippedSlot, 2)
			end,
		})

		ImplantsTab:Button({
			Title = "เลือก Offer ที่ค้างอยู่ในกระเป๋าตอนนี้ (Resolve Offers)",
			Icon = "check",
			Callback = function()
				V37.resolvePendingImplantOffers(true)
			end,
		})
	end)()

	-- ============================================================
	--  TAB 3: Combat (Missions & Shooting Range)
	-- ============================================================
	local CombatTab = Window:Tab({
		Title = t("tab_zday_combat"),
		Icon = "crosshair",
	})

	local CombatStatsCard = CombatTab:Paragraph({
		Title = "สถานะปืน & อัตราการยิงแบบสด (Live Weapon & DPS)",
		Desc = "กำลังอ่านข้อมูลปืนที่ถืออยู่...",
	})

	CombatTab:Section({ Title = "เร่งอัตราการยิง & ปรับแต่งปืนขั้นสุด (Weapon Overdrive)" })

	CombatTab:Toggle({
		Title = "เร่งอัตราการยิง ยิงรัวขึ้น (Rapid Fire / Fire Rate Boost)",
		Desc = "เร่ง RPM + ตัดดีเลย์ Burst/Pump/Bolt + ปั่น Minigun ทันที + ชาร์จไวขึ้น (คืนค่าเดิมเมื่อปิด)",
		Icon = "flame",
		Value = state.rapidFire,
		Callback = function(v: boolean)
			state.rapidFire = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ตัวคูณอัตราการยิง (Fire Rate Multiplier x)",
		Desc = "1.2x–1.8x = จุดสมดุลเซิร์ฟเวอร์รับดาเมจเต็ม DPS พุ่งสุด | 2.0x–5.0x = รัวสุดขีด (เหมาะกับปืนช้า/ลูกซอง/สไนเปอร์)",
		Value = { Min = 1.1, Max = 5.0, Default = state.rapidFireMult },
		Step = 0.1,
		Callback = function(v: number)
			state.rapidFireMult = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "บังคับยิงออโต้ทุกปืน (Force Full-Auto)",
		Desc = "เปลี่ยนปืน Semi / Burst / Pump / Bolt ทุกกระบอกให้กดค้างยิงรัวต่อเนื่องได้ทันที (เช่น RedGiant, Deagle, Sunderlance)",
		Icon = "zap",
		Value = state.forceFullAuto,
		Callback = function(v: boolean)
			state.forceFullAuto = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "สลับปืนทันทีไม่ติดดีเลย์ (Instant Weapon Swap)",
		Desc = "ลดเวลาหยิบปืน EquipTime เหลือ 0.04 วิ (เดิม 0.35–0.90 วิ) ช่วยให้สลับปืนยิงต่อได้ทันที",
		Icon = "refresh-cw",
		Value = state.instantEquip,
		Callback = function(v: boolean)
			state.instantEquip = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "วิ่งเต็มสปีดขณะถือปืนหนัก/เล็ง (No Weapon Slowdown)",
		Desc = "ยกเลิกการลดความเร็วเดินเวลาถือปืนหนักหรือเล็ง ADS (Overheart, Sunderlance, M82, LMG เดินไวพริ้ว)",
		Icon = "gauge",
		Value = state.noWeaponSlow,
		Callback = function(v: boolean)
			state.noWeaponSlow = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ฟันมีดไวขึ้น (Fast Melee)",
		Desc = "ลดคูลดาวน์มีดจาก 0.60 วิ เหลือ 0.25 วิ และเร่งรอบ Auto-Melee ผลักซอมบี้รัวขึ้น",
		Icon = "swords",
		Value = state.fastMelee,
		Callback = function(v: boolean)
			state.fastMelee = v
			applyWeaponOverdrive(false)
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "ปรับแต่งปืนและกล้อง (Weapon Mods)" })

	CombatTab:Toggle({
		Title = "ปืนนิ่ง ไม่มีแรงดีด (No Recoil)",
		Desc = "ปิดแรงดีดปืนผ่าน CameraController (คืนค่าเดิมเมื่อปิด)",
		Icon = "target",
		Value = state.noRecoil,
		Callback = function(v: boolean)
			state.noRecoil = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ปิดหน้าจอสั่น (No Camera Shake)",
		Desc = "ปิดแรงสั่นจากระเบิด, ปืน และบอส",
		Icon = "shield-check",
		Value = state.noShake,
		Callback = function(v: boolean)
			state.noShake = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "กระสุนไม่บาน เลเซอร์ 100% (No Spread)",
		Desc = "ลดค่าความบานกระสุนทุกปืน (ยิงขณะวิ่ง/กระโดด + ลูกซองกลุ่มแน่นสุด คืนค่าเดิมเมื่อปิด)",
		Icon = "crosshair",
		Value = state.noSpread,
		Callback = function(v: boolean)
			state.noSpread = v
			applyNoSpread(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ยิงอัตโนมัติเมื่อล็อกซอมบี้ (Auto-Fire)",
		Desc = "ยิงอัตโนมัติทันทีเมื่อเป้าตรงซอมบี้ (รองรับทุกระบบปืน)",
		Icon = "flame",
		Value = state.autoFire,
		Callback = function(v: boolean)
			state.autoFire = v
			if not v and WeaponController then
				WeaponController.autoFire = false
			end
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "รีโหลดอัตโนมัติเมื่อกระสุนหมด (Auto-Reload)",
		Desc = "สั่งรีโหลดทันทีที่กระสุนหมดแม็ก (ผ่าน WeaponController จริง ไม่ต้องรอดีเลย์)",
		Icon = "rotate-cw",
		Value = state.autoReload,
		Callback = function(v: boolean)
			state.autoReload = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "รีโหลดกระสุนไวขึ้น (Fast Reload)",
		Desc = "ลดเวลารีโหลดปืนทุกชนิด (แม็กกาซีน, ลูกซองทีละนัด, ปืนชาร์จ และปืนความร้อน)",
		Icon = "zap",
		Value = state.fastReload,
		Callback = function(v: boolean)
			state.fastReload = v
			applyFastReload(false)
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ความเร็วรีโหลด (Reload Speed x)",
		Desc = "1.5x–4.0x = สมูทเป็นธรรมชาติ, 5.0x–10.0x = รีโหลดไวมาก (เกือบ Instant)",
		Value = { Min = 1.5, Max = 10.0, Default = state.fastReloadSpeed },
		Step = 0.5,
		Callback = function(v: number)
			state.fastReloadSpeed = v
			applyFastReload(false)
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "สลับปืนอัตโนมัติเมื่อกระสุนหมดเกลี้ยง (Auto-Switch Weapon)",
		Desc = "เมื่อปืนหลักหมดทั้งแม็กและกระสุนสำรอง จะสลับไปปืนรองที่มีกระสุนให้อัตโนมัติ (เหมาะมากสำหรับ Stadium เวฟลึก)",
		Icon = "refresh-cw",
		Value = state.autoSwitchWeapon,
		Callback = function(v: boolean)
			state.autoSwitchWeapon = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ฟันมีดผลักซอมบี้อัตโนมัติเมื่อเข้าประชิดตัว (Auto-Melee / Knife)",
		Desc = "ฟันมีดอัตโนมัติเมื่อซอมบี้เข้าประชิดตัว (ดาเมจ + ผลักกระเด็น Shove 14)",
		Icon = "swords",
		Value = state.autoMelee,
		Callback = function(v: boolean)
			state.autoMelee = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะฟันมีดอัตโนมัติ (Auto-Melee Range studs)",
		Desc = "ระยะมีดสูงสุดของเกมคือ 7.5 studs (แนะนำ 6.0–7.0 studs)",
		Value = { Min = 4.0, Max = 7.5, Default = state.autoMeleeRange },
		Step = 0.5,
		Callback = function(v: number)
			state.autoMeleeRange = v
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "PvE Aimbot — ยิงซอมบี้ใกล้ตัวที่สุด (Zombies & Bosses)" })

	CombatTab:Toggle({
		Title = "เปิดใช้งาน PvE Aimbot",
		Desc = "ช่วยเล็งหัว/ตัวซอมบี้ผ่านระบบกล้องของเกม (แก้ Parallax ระยะประชิดแล้ว)",
		Icon = "crosshair",
		Value = state.aimbotEnabled,
		Callback = function(v: boolean)
			state.aimbotEnabled = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "โหมดการล็อก (Aim Mode)",
		Values = { "Soft Aim (Smooth)", "Instant Lock" },
		Value = state.aimbotMode,
		Callback = function(v: string)
			state.aimbotMode = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "เงื่อนไขการทำงาน (Activation)",
		Values = { "Hold Right Click (ADS)", "Hold Left Click (Shoot)", "Always On" },
		Value = state.aimbotActivation,
		Callback = function(v: string)
			state.aimbotActivation = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "จุดที่เล็ง (Target Part)",
		Values = { "Head (Headshot)", "Body (Center)" },
		Value = state.aimbotPart,
		Callback = function(v: string)
			state.aimbotPart = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "ลำดับเป้าหมาย (Priority)",
		Desc = "Closest = ยิงซอมบี้ที่ใกล้ตัวที่สุดก่อนเสมอ (แนะนำ)",
		Values = { "Closest", "Crosshair", "Boss First" },
		Value = state.aimbotPriority,
		Callback = function(v: string)
			state.aimbotPriority = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ล็อกซอมบี้ใกล้ตัวที่สุดรอบทิศ 360° (ไม่จำกัดวง FOV)",
		Desc = "เมื่อ Priority เป็น Closest จะหันไปยิงซอมบี้ที่ใกล้ตัวที่สุดทันทีแม้จะอยู่ข้างหลัง",
		Icon = "navigation",
		Value = state.aimbotClosest360,
		Callback = function(v: boolean)
			state.aimbotClosest360 = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะล็อก/ยิงสูงสุด (Max Range studs)",
		Value = { Min = 40, Max = 400, Default = state.aimbotMaxRange },
		Step = 10,
		Callback = function(v: number)
			state.aimbotMaxRange = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ความเร็วในการดึงเป้า (Smoothness)",
		Desc = "ค่าน้อย = นุ่มเนียนมาก, ค่ามาก = ดึงเข้าเป้าไวขึ้น",
		Value = { Min = 1, Max = 20, Default = state.aimbotSmooth },
		Step = 1,
		Callback = function(v: number)
			state.aimbotSmooth = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ขนาดวง FOV (px)",
		Value = { Min = 40, Max = 450, Default = state.aimbotFov },
		Step = 10,
		Callback = function(v: number)
			state.aimbotFov = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "แสดงวงกลม FOV บนหน้าจอ",
		Icon = "circle",
		Value = state.aimbotShowFov,
		Callback = function(v: boolean)
			state.aimbotShowFov = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "เช็กสิ่งกีดขวาง (Wall Check)",
		Desc = "เล็งเฉพาะซอมบี้ที่มองเห็นจริง ไม่ทะลุกำแพง",
		Icon = "eye",
		Value = state.aimbotWallCheck,
		Callback = function(v: boolean)
			state.aimbotWallCheck = v
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "ระบบหลบสกิล & เคลื่อนที่หลบหลีกอัตโนมัติ 360° (Auto-Dodge & Smart Kiting)" })

	CombatTab:Toggle({
		Title = "เดินหลบสกิลซอมบี้อัตโนมัติ (Auto-Dodge)",
		Desc = "เดินหลบพิษ Acid/Sludge, บ่อกรด, ระเบิด Shell/Blast, หิน, สกิลบอส และวิ่งเข้าโซน SAFE อัตโนมัติ",
		Icon = "shield",
		Value = state.autoDodge,
		Callback = function(v: boolean)
			state.autoDodge = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะเผื่อหลบปลอดภัย (Safety Margin studs)",
		Desc = "ระยะเดินเผื่อออกจากขอบวงสกิล/บ่อพิษ (แนะนำ 4-6 studs)",
		Value = { Min = 2, Max = 12, Default = state.autoDodgeMargin },
		Step = 1,
		Callback = function(v: number)
			state.autoDodgeMargin = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "เคลื่อนที่หลบหลีกอัตโนมัติ 360° (Smart Kiting 360°)",
		Desc = "คำนวณ 32 ทิศทางแบบเรียลไทม์: วนหลบฝูงซอมบี้/บอส + คาดการณ์ทิศทางศัตรู + หนีมุมอับ + หลบกำแพง/ขอบเหว/บ่อพิษ (เหมาะมากสำหรับ Extinction / Wave 40+)",
		Icon = "navigation",
		Value = state.smartKiteEnabled or state.autoDodgeZombies,
		Callback = function(v: boolean)
			state.smartKiteEnabled = v
			state.autoDodgeZombies = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "เปิด Smart Kiting 360° อัตโนมัติเมื่อใช้โหมด Auto-Farm",
		Desc = "ทำงานอัตโนมัติใน Auto-Daily Routine / Extinction / THE GAUNTLET Wave 30-40+ / Conquest / Raid เพื่อเพิ่มโอกาสรอดสูงสุด",
		Icon = "crown",
		Value = state.smartKiteAutoInMaster ~= false,
		Callback = function(v: boolean)
			state.smartKiteAutoInMaster = v
			autoSave()
		end,
	})

	CombatTab:Dropdown({
		Title = "รูปแบบการวนหลบ (Smart Kiting Style)",
		Desc = "Smart 360° Orbital = วนวงกลมรอบฝูง+กลับทิศหนีมุมอับ | Pure Retreat = ถอยห่างตรงๆ | Tight Objective = วนอยู่ในวงภารกิจ",
		Values = KITE_ORBIT_MODES,
		Value = state.smartKiteOrbitMode or KITE_ORBIT_SMART,
		Callback = function(v: string)
			state.smartKiteOrbitMode = v
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะรักษาระยะห่างจากฝูงซอมบี้ (Smart Kite Distance studs)",
		Desc = "ระยะปลอดภัยมาตรฐานจากซอมบี้ปกติ (Extinction / Wave 40+ แนะนำ 15–20 studs)",
		Value = { Min = 8, Max = 32, Default = state.smartKiteDistance or 16 },
		Step = 1,
		Callback = function(v: number)
			state.smartKiteDistance = v
			state.autoKiteDistance = math.clamp(v, 6, 24)
			autoSave()
		end,
	})

	CombatTab:Slider({
		Title = "ระยะเผื่อเพิ่มสำหรับบอส (Boss Extra Margin studs)",
		Desc = "บวกระยะห่างเพิ่มอัตโนมัติเมื่อเจอบอส (เช่น 16 + 8 = 24 studs จากบอส)",
		Value = { Min = 2, Max = 16, Default = state.smartKiteBossMargin or 8 },
		Step = 1,
		Callback = function(v: number)
			state.smartKiteBossMargin = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "คาดการณ์ทิศทางวิ่งของซอมบี้ (Predictive Enemy Lead)",
		Desc = "คำนวณความเร็วของซอมบี้ล่วงหน้า 0.35 วิ ไม่ให้วิ่งสวนเข้าปากซอมบี้วิ่งไวหรือ Charger",
		Icon = "zap",
		Value = state.smartKitePredictive ~= false,
		Callback = function(v: boolean)
			state.smartKitePredictive = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ระบบหลบมุมอับ, กำแพงล่องหน & ขอบเหว (Anti-Corner + Bounds Guard)",
		Desc = "สแกน 30 studs ทั้งกำแพงจริง + กำแพงล่องหนขอบแมพ (Bounds) + ดึงตัวกลับเข้ากลางลาน + ฝ่าวงล้อมออกมุมอับอัตโนมัติ",
		Icon = "shield",
		Value = state.smartKiteAntiCorner ~= false,
		Callback = function(v: boolean)
			state.smartKiteAntiCorner = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "แก้ติดมุมฉุกเฉินอัตโนมัติ (Anti-Stuck Corner Escape)",
		Desc = "ถ้าตัวละครติดขอบกำแพง/มุมแมพนานเกิน 1.3 วิ ขณะโดนซอมบี้รุม จะกระโดด+ฟันมีด และดีดตัวออกมาจุดโล่งกลางลานทันทีไม่ให้โดนรุมตาย",
		Icon = "zap",
		Value = state.smartKiteAntiStuckBlink ~= false,
		Callback = function(v: boolean)
			state.smartKiteAntiStuckBlink = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "ยอมให้กด WASD แทรกการ Kite ได้ (Yield Kite to WASD)",
		Desc = "หากกดเดินเอง ระบบ Kite จะปล่อยให้คุมเองชั่วคราว (แต่ระบบหลบสกิลบอส/พิษยังคงทำงานปกป้องอยู่)",
		Icon = "footprints",
		Value = state.smartKiteYieldWasd ~= false,
		Callback = function(v: boolean)
			state.smartKiteYieldWasd = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "แสดงแจ้งเตือน & เส้นทิศทางตอนหลบ/Kite (Dodge & Kite HUD)",
		Icon = "wind",
		Value = state.autoDodgeVisual,
		Callback = function(v: boolean)
			state.autoDodgeVisual = v
			autoSave()
		end,
	})

	CombatTab:Section({ Title = "Auto สกิล, อุปกรณ์ & ชุบตัวเองอัตโนมัติ (Missions)" })

	CombatTab:Toggle({
		Title = "Auto ใช้สกิล Q อัจฉริยะ (เล็งหากลุ่มซอมบี้/บอส + รองรับสกิลวางพื้น)",
		Icon = "sparkles",
		Value = state.autoAbilityQ,
		Callback = function(v: boolean)
			state.autoAbilityQ = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Auto ใช้ท่าไม้ตาย E อัจฉริยะเมื่อชาร์จเต็ม",
		Icon = "zap",
		Value = state.autoAbilityE,
		Callback = function(v: boolean)
			state.autoAbilityE = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Auto ใช้ Gadget อัจฉริยะ (เล็งซอมบี้ + จุดชนวน C4 + ไม่เปลือง Med/Ammo)",
		Icon = "flame",
		Value = state.autoGadget,
		Callback = function(v: boolean)
			state.autoGadget = v
			autoSave()
		end,
	})

	CombatTab:Toggle({
		Title = "Auto ชุบตัวเองเมื่อล้ม (ใช้เฉพาะ Free Revive / โทเค็นฟรี ไม่เด้ง Robux!)",
		Desc = "เมื่อล้มใน Extinction / THE GAUNTLET จะใช้สิทธิ์ FreeRevive หรือ Revive Token ในตัวชุบทันที (รับประกันไม่เสีย Robux)",
		Icon = "heart-pulse",
		Value = state.autoSelfRevive ~= false,
		Callback = function(v: boolean)
			state.autoSelfRevive = v
			autoSave()
		end,
	})

	-- ============================================================
	--  Auto-Clear All Uncompleted Missions & Difficulties Planner
	-- ============================================================
	type AutoClearTarget = {
		key: string,
		name: string,
		diff: number,
		diffName: string,
	}

	type AutoClearPlan = {
		total: number,
		cleared: number,
		remaining: number,
		allDone: boolean,
		nextTarget: AutoClearTarget?,
		mapLines: { string },
	}

	local function getCompletedMapFallback(): ({ [string]: number }, { [string]: boolean })
		-- Parse Completed / Opened directly in executor closure (avoid calling DifficultyCfg.kept(lp)
		-- which invokes Instance:GetAttribute inside a game closure and strips Plugin capability on Real!)
		local kept: { [string]: number } = {}
		local opened: { [string]: boolean } = {}
		for part in string.gmatch(tostring(lp:GetAttribute("Completed") or ""), "[^,]+") do
			local k, v = string.match(part, "^(.-)=(%d+)$")
			if k then
				kept[k] = tonumber(v) or 0
			end
		end
		for part in string.gmatch(tostring(lp:GetAttribute("Opened") or ""), "[^,]+") do
			if part ~= "" then
				opened[part] = true
			end
		end
		return kept, opened
	end

	local function getClearRotationList(): { string }
		if RotationMod and type(RotationMod.current) == "function" then
			local ok, list = pcall(RotationMod.current)
			if ok and type(list) == "table" and #list > 0 then
				return list
			end
		end
		return { "Bunker", "Oilfield", "Pass", "Lab", "Island", "Cradle" }
	end

	local function computeAutoClearPlan(): AutoClearPlan
		local rotAll = getClearRotationList()
		local kept, opened = getCompletedMapFallback()
		local maxDiff = AUTO_CLEAR_MAX_DIFF_NUM[state.autoClearMaxDiff] or 4
		local includeDaily = state.autoClearIncludeDaily ~= false
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		local hasAnyCompletion = tostring(lp:GetAttribute("Completed") or "") ~= ""

		local targetMaps: { string } = {}
		for _, mKey in ipairs(rotAll) do
			local mDef = MissionsCfg and MissionsCfg[mKey]
			local isDaily = type(mDef) == "table" and mDef.Daily == true
			if includeDaily or not isDaily then
				table.insert(targetMaps, mKey)
			end
		end

		local total = 0
		local cleared = 0
		local nextTarget: AutoClearTarget? = nil

		-- Iterate by difficulty 1 -> maxDiff so lower difficulties naturally unlock higher ones!
		for d = 1, maxDiff do
			local dDef = DifficultyCfg and DifficultyCfg.Levels and DifficultyCfg.Levels[d]
			local dName = (dDef and tostring(dDef.Name)) or ("Tier " .. tostring(d))
			local levelLocked = false
			if DifficultyCfg and type(DifficultyCfg.short) == "function" then
				local okS, needLvl = pcall(DifficultyCfg.short, d, playerLvl)
				if okS and needLvl ~= nil then
					levelLocked = true
				end
			elseif d >= 4 and playerLvl < 10 then
				levelLocked = true
			end

			for _, mKey in ipairs(targetMaps) do
				total += 1
				local mask = kept[mKey] or 0
				local isCleared = bit32.btest(mask, bit32.lshift(1, d - 1))
				if isCleared then
					cleared += 1
				elseif not nextTarget and not levelLocked then
					local mDef = MissionsCfg and MissionsCfg[mKey]
					local isDaily = type(mDef) == "table" and mDef.Daily == true
					local dailyLocked = isDaily and not hasAnyCompletion
					if not dailyLocked then
						local isUnlocked = true
						if DifficultyCfg and type(DifficultyCfg.open) == "function" then
							local okO, openRes = pcall(DifficultyCfg.open, d, kept, opened, rotAll, mKey)
							if okO then
								isUnlocked = openRes == true
							end
						elseif d > 1 then
							isUnlocked = bit32.btest(mask, bit32.lshift(1, d - 2))
						end
						if isUnlocked then
							nextTarget = {
								key = mKey,
								name = (type(mDef) == "table" and tostring(mDef.Name)) or mKey,
								diff = d,
								diffName = dName,
							}
						end
					end
				end
			end
		end

		local mapLines: { string } = {}
		for _, mKey in ipairs(targetMaps) do
			local mDef = MissionsCfg and MissionsCfg[mKey]
			local mName = (type(mDef) == "table" and tostring(mDef.Name)) or mKey
			local mask = kept[mKey] or 0
			local badges: { string } = {}
			for d = 1, maxDiff do
				local okBit = bit32.btest(mask, bit32.lshift(1, d - 1))
				local short = DIFF_SHORT_BADGE[d] or tostring(d)
				table.insert(badges, short .. (if okBit then "✓" else "·"))
			end
			table.insert(mapLines, string.format("%s: [%s]", mName, table.concat(badges, " ")))
		end

		return {
			total = total,
			cleared = cleared,
			remaining = math.max(0, total - cleared),
			allDone = (total > 0 and cleared >= total),
			nextTarget = nextTarget,
			mapLines = mapLines,
		}
	end

	local function isCurrentMissionClearedNow(): boolean
		local curM = tostring(workspace:GetAttribute("ZY_Mission") or "")
		local curD = tonumber(workspace:GetAttribute("ZY_Difficulty")) or 0
		if curM == "" or curD < 1 then
			return false
		end
		local kept = getCompletedMapFallback()
		local mask = kept[curM] or 0
		return bit32.btest(mask, bit32.lshift(1, curD - 1))
	end

	-- ============================================================
	--  v3.6 Pro Engines Namespace (Block-scoped to keep Luau locals well under 200)
	-- ============================================================
	local V36: { [string]: any } = {
		dailyRoutineDoneNotified = false,
		gauntletExitRequested = false,
		isKitingNow = false,
		DailyRoutineCard = nil :: any,
		QuestLoadoutCard = nil :: any,
		SpecialModesCard = nil :: any,
	}

	;(function()
	-- ============================================================
	--  Pure-Executor Server Day Helper (Zero Capability Stripping)
	-- ============================================================
	local function getServerDayNumber(): number
		local nowTs = workspace:GetServerTimeNow()
		if RewardsCfg and type(RewardsCfg.day) == "function" then
			local okD, dayVal = pcall(RewardsCfg.day, nowTs)
			if okD and type(dayVal) == "number" then
				return dayVal
			end
		end
		return math.floor((nowTs - 18000 + 21600) / 86400)
	end

	-- ============================================================
	--  Smart Quest Loadout Engine (HQ Auto-Swap + Auto-Restore + In-Mission Pistol)
	-- ============================================================
	type OwnedOperatorInfo = {
		key: string,
		stars: number,
		order: number,
		defaultPrimary: string,
		defaultSecondary: string,
	}

	type OwnedWeaponInfo = {
		key: string,
		displayName: string,
		weaponClass: string,
		stars: number,
		slot: number,
		dps: number,
		isAuto: boolean,
	}

	type QuestLoadoutPlan = {
		hasRequirement: boolean,
		wantPrimaryClass: string?,
		wantPistol: boolean,
		maxGunStars: number?,
		maxOpStars: number?,
		reasons: { string },
		targetClass: string?,
		targetPrimary: string?,
		targetSecondary: string?,
		missingNote: string?,
	}

	local function getOwnedOperatorsList(): { OwnedOperatorInfo }
		local list: { OwnedOperatorInfo } = {}
		if type(OperatorCfg) ~= "table" or type(OperatorCfg.Classes) ~= "table" then
			return list
		end
		local ownedSet: { [string]: boolean } = {}
		for token in string.gmatch(tostring(lp:GetAttribute("Owned") or ""), "[^,]+") do
			if token ~= "" then
				ownedSet[token] = true
			end
		end
		local orderMap: { [string]: number } = {}
		if type(OperatorCfg.ClassOrder) == "table" then
			for idx, clsKey in ipairs(OperatorCfg.ClassOrder) do
				if type(clsKey) == "string" then
					orderMap[clsKey] = idx
				end
			end
		end
		for clsKey, clsDef in pairs(OperatorCfg.Classes) do
			if type(clsKey) == "string" and type(clsDef) == "table" then
				local price = tonumber(clsDef.Price) or 0
				if price <= 0 or ownedSet[clsKey] then
					local defs = if type(clsDef.Default) == "table" then clsDef.Default else {}
					table.insert(list, {
						key = clsKey,
						stars = tonumber(clsDef.Stars) or 1,
						order = orderMap[clsKey] or 999,
						defaultPrimary = tostring(defs[1] or ""),
						defaultSecondary = tostring(defs[2] or ""),
					})
				end
			end
		end
		table.sort(list, function(a, b)
			if a.stars ~= b.stars then
				return a.stars > b.stars
			end
			return a.order < b.order
		end)
		return list
	end

	local function getOwnedWeaponsList(): { OwnedWeaponInfo }
		local list: { OwnedWeaponInfo } = {}
		if type(WeaponsCfg) ~= "table" then
			return list
		end
		local arsenalSet: { [string]: boolean } = {}
		for token in string.gmatch(tostring(lp:GetAttribute("Arsenal") or ""), "[^,]+") do
			if token ~= "" then
				arsenalSet[token] = true
			end
		end
		for wKey, wVal in pairs(WeaponsCfg) do
			if type(wKey) == "string" and type(wVal) == "table" and type(wVal.Class) == "string" and wVal.Issued ~= true then
				local price = tonumber(wVal.Price) or 0
				if price <= 0 or arsenalSet[wKey] then
					local bak = weaponOverdriveBackups[wKey]
					local baseRpm = (bak and bak.RPM) or (tonumber(wVal.RPM) or 300)
					local dmg = tonumber(wVal.Damage) or 20
					local pellets = tonumber(wVal.Pellets) or 1
					local origMode = (bak and bak.Mode) or tostring(wVal.Mode or "")
					local isAuto = origMode == "Auto"
					local dps = dmg * pellets * (baseRpm / 60) * (if isAuto then 1.15 else 1.0)
					table.insert(list, {
						key = wKey,
						displayName = tostring(wVal.DisplayName or wKey),
						weaponClass = wVal.Class,
						stars = tonumber(wVal.Stars) or 1,
						slot = if wVal.Class == "Pistol" then 2 else 1,
						dps = dps,
						isAuto = isAuto,
					})
				end
			end
		end
		table.sort(list, function(a, b)
			if a.stars ~= b.stars then
				return a.stars > b.stars
			end
			return a.dps > b.dps
		end)
		return list
	end

	local function parseLoadoutsMap(): { [string]: { string } }
		local out: { [string]: { string } } = {}
		local raw = tostring(lp:GetAttribute("Loadouts") or "")
		for entryStr in string.gmatch(raw, "[^;]+") do
			local clsKey, prim, sec = string.match(entryStr, "^(%w+)=(%w*)/(%w*)$")
			if clsKey then
				out[clsKey] = { prim or "", sec or "" }
			end
		end
		return out
	end

	local function getEquippedLoadoutForClass(className: string): (string, string)
		local picks = parseLoadoutsMap()
		local pair = picks[className]
		local clsDef = OperatorCfg and OperatorCfg.Classes and OperatorCfg.Classes[className]
		local defPair = (type(clsDef) == "table" and type(clsDef.Default) == "table") and clsDef.Default or {}
		local prim = (pair and pair[1] ~= "" and pair[1]) or tostring(defPair[1] or "")
		local sec = (pair and pair[2] ~= "" and pair[2]) or tostring(defPair[2] or "")
		return prim, sec
	end

	local function pickBestOwnedWeapon(ownedWeapons: { OwnedWeaponInfo }, slotNum: number, wantClass: string?, maxStars: number?): OwnedWeaponInfo?
		local best: OwnedWeaponInfo? = nil
		local bestScore = -1
		for _, w in ipairs(ownedWeapons) do
			if w.slot == slotNum then
				local classOk = (wantClass == nil) or (w.weaponClass == wantClass)
				local starsOk = (maxStars == nil) or (w.stars <= maxStars)
				if classOk and starsOk then
					local score = w.stars * 10000 + w.dps
					if score > bestScore then
						bestScore = score
						best = w
					end
				end
			end
		end
		return best
	end

	local function analyzeQuestLoadoutNeeds(): QuestLoadoutPlan
		local wantPrimaryClass: string? = nil
		local wantPistol = false
		local maxGunStars: number? = nil
		local maxOpStars: number? = nil
		local reasons: { string } = {}

		local raw = lp:GetAttribute("Challenges")
		if type(raw) == "string" and raw ~= "" then
			local ok, data = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if ok and type(data) == "table" then
				local chCfg = RewardsCfg and RewardsCfg.Challenges
				local buckets = if state.smartQuestIncludeWeekly ~= false
					then { "Daily", "Weekly", "Vault" }
					else { "Daily" }
				for _, bucket in ipairs(buckets) do
					local rows = data[bucket]
					local bucketCfg = chCfg and chCfg[bucket]
					local listCfg = bucketCfg and bucketCfg.List
					if type(rows) == "table" then
						for _, row in ipairs(rows) do
							if type(row) == "table" and row[3] ~= true then
								local qId = tonumber(row[1]) or 0
								local def = listCfg and listCfg[qId]
								local statName = (def and tostring(def.Stat or "")) or ""
								if statName ~= "" then
									local wCls = QUEST_WEAPON_CLASS_BY_STAT[statName]
									if wCls and not wantPrimaryClass then
										wantPrimaryClass = wCls
										table.insert(reasons, string.format("[%s] ปืน %s", string.sub(bucket, 1, 1), wCls))
									elseif statName == "KillsPistol" then
										if not wantPistol then
											wantPistol = true
											table.insert(reasons, string.format("[%s] ปืน Pistol", string.sub(bucket, 1, 1)))
										end
									elseif QUEST_GUN_MAX_STARS_BY_STAT[statName] then
										local cap = QUEST_GUN_MAX_STARS_BY_STAT[statName]
										if not maxGunStars or cap < maxGunStars then
											maxGunStars = cap
										end
										table.insert(reasons, string.format("[%s] ปืน 1-%d★", string.sub(bucket, 1, 1), cap))
									elseif QUEST_OP_MAX_STARS_BY_STAT[statName] then
										local cap = QUEST_OP_MAX_STARS_BY_STAT[statName]
										if not maxOpStars or cap < maxOpStars then
											maxOpStars = cap
										end
										table.insert(reasons, string.format("[%s] ตัวละคร 1-%d★", string.sub(bucket, 1, 1), cap))
									end
								end
							end
						end
					end
				end
			end
		end

		local hasReq = (wantPrimaryClass ~= nil) or wantPistol or (maxGunStars ~= nil) or (maxOpStars ~= nil)
		if not hasReq then
			return {
				hasRequirement = false,
				wantPrimaryClass = nil,
				wantPistol = false,
				maxGunStars = nil,
				maxOpStars = nil,
				reasons = reasons,
				targetClass = nil,
				targetPrimary = nil,
				targetSecondary = nil,
				missingNote = nil,
			}
		end

		local curClass = tostring(lp:GetAttribute("Class") or "")
		local ownedOps = getOwnedOperatorsList()
		local ownedWeapons = getOwnedWeaponsList()
		local missingParts: { string } = {}

		-- 1) Pick target Operator (Class)
		local targetClass: string? = curClass
		if maxOpStars then
			local curDef = OperatorCfg and OperatorCfg.Classes and OperatorCfg.Classes[curClass]
			local curStars = if type(curDef) == "table" then (tonumber(curDef.Stars) or 99) else 99
			if curStars > maxOpStars then
				local chosenOp: OwnedOperatorInfo? = nil
				for _, op in ipairs(ownedOps) do
					if op.stars <= maxOpStars then
						chosenOp = op
						break
					end
				end
				if chosenOp then
					targetClass = chosenOp.key
				else
					table.insert(missingParts, string.format("ไม่มีตัวละคร 1-%d★", maxOpStars))
				end
			end
		end

		local effClass = if type(targetClass) == "string" and targetClass ~= "" then targetClass else curClass
		local eqPrim, eqSec = getEquippedLoadoutForClass(effClass)

		-- 2) Pick target Primary Weapon (combines weapon class + star cap if possible!)
		local targetPrimary: string? = nil
		if wantPrimaryClass or maxGunStars then
			local curW = WeaponsCfg and WeaponsCfg[eqPrim]
			local curPrimOk = type(curW) == "table"
				and ((wantPrimaryClass == nil) or curW.Class == wantPrimaryClass)
				and ((maxGunStars == nil) or ((tonumber(curW.Stars) or 99) <= maxGunStars))
			if curPrimOk then
				targetPrimary = eqPrim
			else
				-- Try combined match first (e.g. 1-3★ Sniper), then fallback to class-only or star-only
				local bestW = pickBestOwnedWeapon(ownedWeapons, 1, wantPrimaryClass, maxGunStars)
				if not bestW and wantPrimaryClass and maxGunStars then
					bestW = pickBestOwnedWeapon(ownedWeapons, 1, wantPrimaryClass, nil)
						or pickBestOwnedWeapon(ownedWeapons, 1, nil, maxGunStars)
				end
				if bestW then
					targetPrimary = bestW.key
				else
					table.insert(missingParts, "ไม่มีปืนหลักที่ตรงเงื่อนไขในคลัง")
				end
			end
		end

		-- 3) Pick target Secondary Pistol (if KillsPistol quest active)
		local targetSecondary: string? = nil
		if wantPistol then
			local curSecW = WeaponsCfg and WeaponsCfg[eqSec]
			local curSecOk = type(curSecW) == "table"
				and curSecW.Class == "Pistol"
				and ((maxGunStars == nil) or ((tonumber(curSecW.Stars) or 99) <= maxGunStars))
			if curSecOk then
				targetSecondary = eqSec
			else
				local bestP = pickBestOwnedWeapon(ownedWeapons, 2, "Pistol", maxGunStars)
					or pickBestOwnedWeapon(ownedWeapons, 2, "Pistol", nil)
				if bestP then
					targetSecondary = bestP.key
				else
					table.insert(missingParts, "ไม่มีปืน Pistol ในคลัง")
				end
			end
		end

		return {
			hasRequirement = true,
			wantPrimaryClass = wantPrimaryClass,
			wantPistol = wantPistol,
			maxGunStars = maxGunStars,
			maxOpStars = maxOpStars,
			reasons = reasons,
			targetClass = targetClass,
			targetPrimary = targetPrimary,
			targetSecondary = targetSecondary,
			missingNote = if #missingParts > 0 then table.concat(missingParts, ", ") else nil,
		}
	end

	local function saveCurrentAsMainLoadout(notify: boolean?): boolean
		local curClass = tostring(lp:GetAttribute("Class") or "")
		if curClass == "" then
			return false
		end
		local prim, sec = getEquippedLoadoutForClass(curClass)
		state.smartQuestMainClass = curClass
		state.smartQuestMainPrimary = prim
		state.smartQuestMainSecondary = sec
		state.smartQuestSwapped = false
		autoSave()
		if notify then
			WindUI:Notify({
				Title = "Smart Quest Loadout",
				Content = string.format("บันทึกชุดหลักแล้ว: %s (%s / %s)", curClass, prim, sec),
				Icon = "check",
				Duration = 3,
			})
		end
		return true
	end

	local function canModifyLoadoutNow(): boolean
		return (not isMissions) or (workspace:GetAttribute("ZY_Refit") == true)
	end

	local lastQuestLoadoutSyncAt = 0

	local function restoreMainLoadoutAtHq(manual: boolean?): (boolean, string)
		if not canModifyLoadoutNow() then
			return false, "ต้องอยู่ที่ HQ เพื่อสลับอุปกรณ์"
		end
		local mainClass = tostring(state.smartQuestMainClass or "")
		local mainPrim = tostring(state.smartQuestMainPrimary or "")
		local mainSec = tostring(state.smartQuestMainSecondary or "")
		if mainClass == "" then
			return false, "ยังไม่ได้บันทึกชุดหลักไว้"
		end

		local changed = false
		local curClass = tostring(lp:GetAttribute("Class") or "")
		if SelectClassRemote and curClass ~= mainClass then
			SelectClassRemote:FireServer(mainClass)
			changed = true
			task.wait(0.22)
		end

		local curPrim, curSec = getEquippedLoadoutForClass(mainClass)
		if ShopRemote and mainPrim ~= "" and curPrim ~= mainPrim then
			ShopRemote:FireServer("Carry", mainClass, mainPrim)
			changed = true
			task.wait(0.18)
		end
		if ShopRemote and mainSec ~= "" and curSec ~= mainSec then
			ShopRemote:FireServer("Carry", mainClass, mainSec)
			changed = true
			task.wait(0.18)
		end

		state.smartQuestSwapped = false
		autoSave()
		local msg = string.format("คืนชุดหลักแล้ว: %s (%s / %s)", mainClass, mainPrim, mainSec)
		if manual or changed then
			WindUI:Notify({
				Title = "Smart Quest Loadout • Restored",
				Content = msg,
				Icon = "check",
				Duration = 3.5,
			})
		end
		return changed, msg
	end

	local function syncSmartQuestLoadoutAtHq(manual: boolean?): (boolean, string)
		if not canModifyLoadoutNow() then
			return false, "สลับชุดได้เมื่ออยู่ HQ เท่านั้น"
		end
		local now = os.clock()
		if not manual and (now - lastQuestLoadoutSyncAt < 3.0) then
			return false, "cooldown"
		end
		lastQuestLoadoutSyncAt = now

		local plan = analyzeQuestLoadoutNeeds()
		if not plan.hasRequirement then
			if state.smartQuestAutoRestore ~= false and state.smartQuestSwapped and tostring(state.smartQuestMainClass or "") ~= "" then
				return restoreMainLoadoutAtHq(manual)
			end
			return false, "ไม่มีเควสที่ต้องสลับปืนหรือตัวละคร"
		end

		-- Snapshot current loadout as Main Loadout once before the very first quest swap
		if not state.smartQuestSwapped or tostring(state.smartQuestMainClass or "") == "" then
			saveCurrentAsMainLoadout(false)
		end

		local changed = false
		local curClass = tostring(lp:GetAttribute("Class") or "")
		local targetClass = if type(plan.targetClass) == "string" and plan.targetClass ~= "" then plan.targetClass else curClass

		if SelectClassRemote and targetClass ~= "" and targetClass ~= curClass then
			SelectClassRemote:FireServer(targetClass)
			changed = true
			task.wait(0.25)
		end

		local curPrim, curSec = getEquippedLoadoutForClass(targetClass)
		if ShopRemote and type(plan.targetPrimary) == "string" and plan.targetPrimary ~= "" and plan.targetPrimary ~= curPrim then
			ShopRemote:FireServer("Carry", targetClass, plan.targetPrimary)
			changed = true
			task.wait(0.2)
		end
		if ShopRemote and type(plan.targetSecondary) == "string" and plan.targetSecondary ~= "" and plan.targetSecondary ~= curSec then
			ShopRemote:FireServer("Carry", targetClass, plan.targetSecondary)
			changed = true
			task.wait(0.2)
		end

		local mainClass = tostring(state.smartQuestMainClass or "")
		local mainPrim = tostring(state.smartQuestMainPrimary or "")
		local mainSec = tostring(state.smartQuestMainSecondary or "")
		local finalPrim = plan.targetPrimary or curPrim
		local finalSec = plan.targetSecondary or curSec
		local differsFromMain = (targetClass ~= mainClass) or (finalPrim ~= mainPrim) or (finalSec ~= mainSec)
		if differsFromMain and not state.smartQuestSwapped then
			state.smartQuestSwapped = true
			autoSave()
		end

		local msg = string.format(
			"ชุดเควสพร้อม: %s (%s / %s) • เงื่อนไข: %s",
			targetClass,
			finalPrim,
			finalSec,
			table.concat(plan.reasons, " + ")
		)
		if changed or manual then
			WindUI:Notify({
				Title = "Smart Quest Loadout",
				Content = msg,
				Icon = "sparkles",
				Duration = 4,
			})
		end
		return changed, msg
	end

	-- In-Mission Auto Pistol Switch (when KillsPistol quest is active & Smart Quest Loadout is ON)
	local lastQuestPistolCheck = 0
	local questPistolSwitchedActive = false
	local function checkAndSwitchQuestPistolInMission(now: number)
		if not isMissions or not state.smartQuestLoadout or state.smartQuestSwitchPistolInMission == false then
			return
		end
		if now - lastQuestPistolCheck < 1.8 then
			return
		end
		lastQuestPistolCheck = now
		if not resolveWeaponReloadBridge() or not wb.startReload or not wb.ammoTbl or not wb.eqIdx or not wb.equip or not wb.loadoutFn or not wb.loadoutIdx or type(WeaponsCfg) ~= "table" then
			return
		end
		local plan = analyzeQuestLoadoutNeeds()
		local okKey, eqKey = pcall(debug.getupvalue :: any, wb.startReload, wb.eqIdx)
		local okLoad, loadout = pcall(debug.getupvalue :: any, wb.loadoutFn, wb.loadoutIdx)
		if not okKey or type(eqKey) ~= "string" or not okLoad or type(loadout) ~= "table" then
			return
		end
		local curCfg = WeaponsCfg[eqKey]
		local curIsPistol = type(curCfg) == "table" and curCfg.Class == "Pistol"

		if plan.wantPistol then
			if not curIsPistol then
				for _, wKey in ipairs(loadout) do
					local wDef = WeaponsCfg[wKey]
					local wAmmo = wb.ammoTbl[wKey]
					local hasAmmo = type(wDef) == "table" and (wDef.Heat or wDef.Recharge or (type(wAmmo) == "table" and ((tonumber(wAmmo.mag) or 0) > 0 or (tonumber(wAmmo.reserve) or 0) > 0)))
					if type(wDef) == "table" and wDef.Class == "Pistol" and hasAmmo then
						questPistolSwitchedActive = true
						wb.lastSwitch = now
						pcall(wb.equip, wKey)
						return
					end
				end
			end
		elseif questPistolSwitchedActive and curIsPistol then
			-- Pistol quest just completed mid-mission! Switch back to Primary Slot 1!
			for _, wKey in ipairs(loadout) do
				local wDef = WeaponsCfg[wKey]
				if type(wDef) == "table" and wDef.Class ~= "Pistol" then
					questPistolSwitchedActive = false
					wb.lastSwitch = now
					pcall(wb.equip, wKey)
					return
				end
			end
		end
	end

	-- ============================================================
	--  Special Modes Engine: Conquest War & Daily Raid Planners
	-- ============================================================
	type ConquestSectorInfo = {
		index: number,
		key: string,
		name: string,
		state: string,
		invaded: boolean,
		share: number,
		myPush: number,
		vaultDone: boolean,
		fighting: number,
	}

	type ConquestStatusInfo = {
		available: boolean,
		on: boolean,
		done: boolean,
		closed: boolean,
		arcName: string,
		fighting: number,
		sectors: { ConquestSectorInfo },
		bestSector: ConquestSectorInfo?,
		effectiveDiff: number,
		unlocked: boolean,
	}

	local function getConquestStatus(): ConquestStatusInfo
		local conqFolder = ReplicatedStorage:FindFirstChild("ZY_Conquest")
		local nowSec = os.time()
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		local unlocked = tostring(lp:GetAttribute("Completed") or "") ~= ""
		local wantDiff = if state.conquestDiff == CONQUEST_DIFF_NM then 3 else 4
		local minExtLvl = (ConquestCfg and ConquestCfg.MinLevel and ConquestCfg.MinLevel[4]) or 15
		local effDiff = if wantDiff >= 4 and playerLvl < minExtLvl then 3 else wantDiff

		if not conqFolder then
			return {
				available = false,
				on = false,
				done = false,
				closed = true,
				arcName = "CONQUEST",
				fighting = 0,
				sectors = {},
				bestSector = nil,
				effectiveDiff = effDiff,
				unlocked = unlocked,
			}
		end

		local arcName = tostring(conqFolder:GetAttribute("ArcName") or conqFolder:GetAttribute("Arc") or "CONQUEST")
		local isOn = conqFolder:GetAttribute("On") == true
		local isKnown = conqFolder:GetAttribute("Known") == true
		local isDone = conqFolder:GetAttribute("Done") == true
		local endsAt = tonumber(conqFolder:GetAttribute("Ends")) or 0
		local isClosed = (endsAt > 0 and nowSec >= endsAt)
		local fighting = tonumber(conqFolder:GetAttribute("Fighting")) or 0

		local myPushMap: { [string]: { push: number, vault: boolean } } = {}
		for token in string.gmatch(tostring(lp:GetAttribute("ConquestMaps") or ""), "[^,]+") do
			local mKey, pushStr, vaultStr = string.match(token, "^([^:]+):(%d+):(%d+)$")
			if mKey then
				myPushMap[mKey] = {
					push = tonumber(pushStr) or 0,
					vault = vaultStr == "1",
				}
			end
		end

		local mapKeys: { string } = { "Millbrook", "Grainworks", "Rivercross", "Halvern" }
		if ConquestCfg and type(ConquestCfg.arc) == "function" then
			local okArc, arcData = pcall(ConquestCfg.arc, nowSec)
			if okArc and type(arcData) == "table" and type(arcData.Maps) == "table" and #arcData.Maps > 0 then
				mapKeys = arcData.Maps
			end
		end

		local missionStats = ReplicatedStorage:FindFirstChild("MissionStats")
		local sectors: { ConquestSectorInfo } = {}
		for idx, mKey in ipairs(mapKeys) do
			local stAttr = conqFolder:GetAttribute("State" .. tostring(idx))
			local stStr = if stAttr ~= nil then tostring(stAttr) else "Locked"
			local invUntil = tonumber(conqFolder:GetAttribute("Invaded" .. tostring(idx))) or 0
			local isInvaded = isKnown and invUntil > nowSec
			local share = tonumber(conqFolder:GetAttribute("Share" .. tostring(idx))) or 0
			local mDef = MissionsCfg and MissionsCfg[mKey]
			local displayName = (type(mDef) == "table" and tostring(mDef.Name)) or string.upper(mKey)
			local mp = myPushMap[mKey]
			local secFighting = (missionStats and tonumber(missionStats:GetAttribute("ConquestPlayers_" .. mKey))) or 0
			table.insert(sectors, {
				index = idx,
				key = mKey,
				name = displayName,
				state = stStr,
				invaded = isInvaded,
				share = share,
				myPush = if mp then mp.push else 0,
				vaultDone = if mp then mp.vault else false,
				fighting = secFighting,
			})
		end

		-- Pick best sector according to user preference
		local bestSector: ConquestSectorInfo? = nil
		local mode = state.conquestSectorMode or CONQUEST_SECTOR_AUTO
		if isOn and not isClosed then
			-- 1) Invaded sector always top priority
			for _, sec in ipairs(sectors) do
				if sec.invaded and sec.state ~= "Locked" then
					bestSector = sec
					break
				end
			end
			-- 2) Open sector needing Vault (push < 3)
			if not bestSector then
				for _, sec in ipairs(sectors) do
					if sec.state == "Open" and not sec.vaultDone then
						bestSector = sec
						break
					end
				end
			end
			-- 3) Any Open sector
			if not bestSector then
				for _, sec in ipairs(sectors) do
					if sec.state == "Open" then
						bestSector = sec
						break
					end
				end
			end
			-- 4) Liberated sector (only if Any Playable mode or Auto Best when all are liberated and Vault < 3)
			if not bestSector and mode ~= CONQUEST_SECTOR_OPEN then
				for _, sec in ipairs(sectors) do
					if sec.state == "Liberated" and not sec.vaultDone then
						bestSector = sec
						break
					end
				end
				if not bestSector and mode == CONQUEST_SECTOR_ANY then
					for _, sec in ipairs(sectors) do
						if sec.state == "Liberated" then
							bestSector = sec
							break
						end
					end
				end
			end
		end

		return {
			available = isOn and not isClosed and bestSector ~= nil,
			on = isOn,
			done = isDone,
			closed = isClosed,
			arcName = arcName,
			fighting = fighting,
			sectors = sectors,
			bestSector = bestSector,
			effectiveDiff = effDiff,
			unlocked = unlocked,
		}
	end

	local function joinConquestNow(manual: boolean?): boolean
		if isMissions then
			if manual then
				WindUI:Notify({ Title = "Conquest War", Content = "ตอนนี้อยู่ในด่าน Mission แล้ว (ต้องกลับ HQ ก่อนเข้าร่วม)", Icon = "info", Duration = 3 })
			end
			return false
		end
		if not ConquestRemote then
			if manual then
				WindUI:Notify({ Title = "Conquest War", Content = "ไม่พบ Remote Conquest", Icon = "triangle-alert", Duration = 3 })
			end
			return false
		end
		local st = getConquestStatus()
		if not st.unlocked then
			if manual then
				WindUI:Notify({ Title = "Conquest War", Content = "ต้องผ่านด่าน Normal อย่างน้อย 1 ด่านก่อนเพื่อปลดล็อก Conquest", Icon = "triangle-alert", Duration = 3.5 })
			end
			return false
		end
		if not st.available or not st.bestSector then
			if manual then
				WindUI:Notify({ Title = "Conquest War", Content = "ไม่มีพื้นที่ Conquest War ที่เปิดอยู่ในขณะนี้", Icon = "info", Duration = 3 })
			end
			return false
		end
		if state.smartQuestLoadout then
			pcall(syncSmartQuestLoadoutAtHq, false)
			task.wait(0.35)
		end
		Config.ArmTeleportQueue(entry.id)
		ConquestRemote:FireServer("Join", st.effectiveDiff, st.bestSector.key)
		WindUI:Notify({
			Title = "Conquest War • Deploying",
			Content = string.format(
				"กำลังเข้าร่วม %s (%s • +%d Push)",
				st.bestSector.name,
				if st.effectiveDiff == 4 then "Extinction" else "Nightmare",
				if st.effectiveDiff == 4 then 3 else 1
			),
			Icon = "swords",
			Duration = 4,
		})
		return true
	end

	type DailyRaidStatusInfo = {
		raidKey: string?,
		raidName: string,
		modes: { number },
		unlocked: boolean,
		nightmareWon: boolean,
		extinctionWon: boolean,
		extLevelLocked: boolean,
		extMinLevel: number,
		nextDiff: number?,
		playersRaiding: number,
	}

	local function getDailyRaidStatus(): DailyRaidStatusInfo
		local todayDay = getServerDayNumber()
		local raidKey: string? = nil
		if RotationMod and type(RotationMod.raid) == "function" then
			local okR, rKey = pcall(RotationMod.raid)
			if okR and type(rKey) == "string" and rKey ~= "" then
				raidKey = rKey
			end
		end
		local mDef = if raidKey and MissionsCfg then MissionsCfg[raidKey] else nil
		local raidName = if type(mDef) == "table" and mDef.Name then tostring(mDef.Name) elseif raidKey then string.upper(raidKey) else "NONE"
		local modes: { number } = if type(mDef) == "table" and type(mDef.Modes) == "table"
			then mDef.Modes
			else { 3, 4 }

		local unlocked = tostring(lp:GetAttribute("Completed") or "") ~= ""
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		local extMinLvl = 10
		if type(mDef) == "table" and type(mDef.ByLevel) == "table" and type(mDef.ByLevel[4]) == "table" and type(mDef.ByLevel[4].MinLevel) == "number" then
			extMinLvl = mDef.ByLevel[4].MinLevel
		elseif DifficultyCfg and DifficultyCfg.Levels and DifficultyCfg.Levels[4] and type(DifficultyCfg.Levels[4].MinLevel) == "number" then
			extMinLvl = DifficultyCfg.Levels[4].MinLevel
		end
		local extLevelLocked = playerLvl < extMinLvl

		local nightmareWon = lp:GetAttribute("RaidDay") == todayDay
		local extinctionWon = lp:GetAttribute("ExtRaidDay") == todayDay

		local nextDiff: number? = nil
		if raidKey and unlocked then
			local pref = state.dailyRaidTarget or DAILY_RAID_BOTH
			local hasNm = table.find(modes, 3) ~= nil
			local hasExt = table.find(modes, 4) ~= nil and not extLevelLocked
			if pref == DAILY_RAID_NM then
				if hasNm and not nightmareWon then
					nextDiff = 3
				end
			elseif pref == DAILY_RAID_EXT then
				if hasExt and not extinctionWon then
					nextDiff = 4
				end
			else
				if hasNm and not nightmareWon then
					nextDiff = 3
				elseif hasExt and not extinctionWon then
					nextDiff = 4
				end
			end
		end

		local missionStats = ReplicatedStorage:FindFirstChild("MissionStats")
		local raidingNow = (missionStats and tonumber(missionStats:GetAttribute("RaidPlayers"))) or 0

		return {
			raidKey = raidKey,
			raidName = raidName,
			modes = modes,
			unlocked = unlocked,
			nightmareWon = nightmareWon,
			extinctionWon = extinctionWon,
			extLevelLocked = extLevelLocked,
			extMinLevel = extMinLvl,
			nextDiff = nextDiff,
			playersRaiding = raidingNow,
		}
	end

	local function joinDailyRaidNow(manual: boolean?, forceDiff: number?): boolean
		if isMissions then
			if manual then
				WindUI:Notify({ Title = "Daily Raid", Content = "ตอนนี้อยู่ในด่าน Mission แล้ว (ต้องกลับ HQ ก่อนเข้าร่วม)", Icon = "info", Duration = 3 })
			end
			return false
		end
		if not RaidRemote then
			if manual then
				WindUI:Notify({ Title = "Daily Raid", Content = "ไม่พบ Remote Raid", Icon = "triangle-alert", Duration = 3 })
			end
			return false
		end
		local st = getDailyRaidStatus()
		if not st.raidKey then
			if manual then
				WindUI:Notify({ Title = "Daily Raid", Content = "ไม่พบ Daily Raid ในวันนี้", Icon = "info", Duration = 3 })
			end
			return false
		end
		if not st.unlocked then
			if manual then
				WindUI:Notify({ Title = "Daily Raid", Content = "ต้องผ่านด่าน Normal อย่างน้อย 1 ด่านก่อนเพื่อปลดล็อก Daily Raid", Icon = "triangle-alert", Duration = 3.5 })
			end
			return false
		end
		local diff = forceDiff or st.nextDiff
		if not diff then
			-- When clicked manually after daily quotas are already won, still allow farming preferred difficulty!
			if manual then
				local pref = state.dailyRaidTarget or DAILY_RAID_BOTH
				if pref == DAILY_RAID_EXT and not st.extLevelLocked then
					diff = 4
				elseif pref == DAILY_RAID_NM then
					diff = 3
				else
					diff = if not st.extLevelLocked then 4 else 3
				end
			else
				return false
			end
		end
		if diff == 4 and st.extLevelLocked then
			diff = 3
		end
		if state.smartQuestLoadout then
			pcall(syncSmartQuestLoadoutAtHq, false)
			task.wait(0.35)
		end
		Config.ArmTeleportQueue(entry.id)
		RaidRemote:FireServer("Join", diff)
		WindUI:Notify({
			Title = "Daily Raid • Deploying",
			Content = string.format("กำลังเข้าร่วม Daily Raid: %s (%s)", st.raidName, if diff == 4 then "Extinction" else "Nightmare"),
			Icon = "flame",
			Duration = 4,
		})
		return true
	end

	-- ============================================================
	--  Auto-Daily Routine Planner (Rewards → CRADLE → Extinction → GAUNTLET W30 → After)
	-- ============================================================
	type DailyRoutinePlan = {
		todayDay: number,
		nextAction: string,
		nextLabel: string,
		targetMissionKey: string?,
		targetDiff: number?,
		targetWave: number,
		allDailyDone: boolean,
		lines: { string },
	}

	local function isGauntletTargetSatisfiedNow(): boolean
		local todayDay = getServerDayNumber()
		local targetWave = math.clamp(tonumber(state.dailyGauntletTargetWave) or 30, 20, 50)
		local vaultDone = lp:GetAttribute("TrialsVault") == todayDay
		local mythicDone = lp:GetAttribute("TrialsMythic") == todayDay
		local dayBest = if lp:GetAttribute("TrialsDay") == todayDay then (tonumber(lp:GetAttribute("TrialsDayBest")) or 0) else 0
		if targetWave <= 30 then
			if (vaultDone and mythicDone) or dayBest >= targetWave then
				return true
			end
		else
			if dayBest >= targetWave then
				return true
			end
		end
		if isMissions and tostring(workspace:GetAttribute("ZY_Mission") or "") == "Stadium" then
			local curWave = tonumber(workspace:GetAttribute("ZY_Wave")) or 0
			local phase = tostring(workspace:GetAttribute("ZY_Phase") or "")
			if curWave > targetWave then
				return true
			end
			if curWave >= targetWave and (phase == "Break" or (targetWave <= 30 and vaultDone and mythicDone)) then
				return true
			end
		end
		return false
	end

	local function isDifficultyUnlockedForMap(mKey: string, diffNum: number): boolean
		local rotAll = getClearRotationList()
		local kept, opened = getCompletedMapFallback()
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		if DifficultyCfg and type(DifficultyCfg.short) == "function" then
			local okS, needLvl = pcall(DifficultyCfg.short, diffNum, playerLvl)
			if okS and needLvl ~= nil then
				return false
			end
		elseif diffNum >= 4 and playerLvl < 10 then
			return false
		end
		if DifficultyCfg and type(DifficultyCfg.open) == "function" then
			local okO, openRes = pcall(DifficultyCfg.open, diffNum, kept, opened, rotAll, mKey)
			if okO then
				return openRes == true
			end
		end
		if diffNum <= 1 then
			return true
		end
		local mask = kept[mKey] or 0
		return bit32.btest(mask, bit32.lshift(1, diffNum - 2))
	end

	local function pickDailyExtinctionMap(): string?
		local prefLabel = tostring(state.dailyExtinctionMap or "Auto Best Unlocked")
		local prefKey = DAILY_EXT_MAP_KEY[prefLabel]
		if prefKey and isDifficultyUnlockedForMap(prefKey, 4) then
			return prefKey
		end
		local rotAll = getClearRotationList()
		local kept = getCompletedMapFallback()
		-- Prefer already-cleared Extinction maps first (proven fast & smooth), then any unlocked Extinction map
		for _, mKey in ipairs(rotAll) do
			if bit32.btest(kept[mKey] or 0, 8) and isDifficultyUnlockedForMap(mKey, 4) then
				return mKey
			end
		end
		for _, mKey in ipairs(rotAll) do
			if isDifficultyUnlockedForMap(mKey, 4) then
				return mKey
			end
		end
		return nil
	end

	local function pickDailyCradleDiff(): number
		local pref = tostring(state.dailyCradleDiff or "Normal (1)")
		if pref == "Auto Highest Unlocked" then
			for d = 4, 1, -1 do
				if isDifficultyUnlockedForMap("Cradle", d) then
					return d
				end
			end
			return 1
		end
		local wantD = FARM_DIFFICULTY_NUM[pref] or 1
		for d = wantD, 1, -1 do
			if isDifficultyUnlockedForMap("Cradle", d) then
				return d
			end
		end
		return 1
	end

	local function computeDailyRoutinePlan(): DailyRoutinePlan
		local todayDay = getServerDayNumber()
		local hasAnyClear = tostring(lp:GetAttribute("Completed") or "") ~= ""
		local playerLvl = tonumber(lp:GetAttribute("Level")) or 1
		local lines: { string } = {}
		local nextAction = ""
		local nextLabel = ""
		local targetKey: string? = nil
		local targetDiff: number? = nil
		local targetWave = math.clamp(tonumber(state.dailyGauntletTargetWave) or 30, 20, 50)

		-- Step 1: Daily Login, Challenges & Event Rewards
		local dailyLoginReady = lp:GetAttribute("DailyReady") == true
		local claimableQuests = 0
		local rawCh = lp:GetAttribute("Challenges")
		if type(rawCh) == "string" and rawCh ~= "" then
			local ok, chData = pcall(function() return HttpService:JSONDecode(rawCh) end)
			if ok and type(chData) == "table" then
				for _, b in ipairs({ "Daily", "Weekly", "Vault" }) do
					local rows = chData[b]
					if type(rows) == "table" then
						for _, row in ipairs(rows) do
							if type(row) == "table" and row[3] == true and row[4] == false then
								claimableQuests += 1
							end
						end
					end
				end
			end
		end
		local hasClaimable = dailyLoginReady or claimableQuests > 0
		table.insert(lines, string.format("1. รางวัลประจำวัน & เควส: %s", if hasClaimable then "⏳ มีรางวัลพร้อมรับ!" else "✓ รับครบแล้ว"))
		if hasClaimable and nextAction == "" then
			nextAction = "CLAIM"
			nextLabel = "รับของรางวัลประจำวัน & เควสที่เสร็จแล้ว"
		end

		-- Step 2: CRADLE Daily Boss
		local cradleDone = lp:GetAttribute("BossDay") == todayDay
		if state.dailyDoCradle ~= false then
			if cradleDone then
				table.insert(lines, "2. ด่าน CRADLE (Daily Boss): ✓ ผ่านแล้ววันนี้")
			elseif not hasAnyClear then
				table.insert(lines, "2. ด่าน CRADLE (Daily Boss): 🔒 รอผ่านด่านแรกก่อน")
			else
				local cDiff = pickDailyCradleDiff()
				table.insert(lines, string.format("2. ด่าน CRADLE (Daily Boss): ⏳ รอลง (%s)", DIFF_SHORT_BADGE[cDiff] or tostring(cDiff)))
				if nextAction == "" then
					nextAction = "CRADLE"
					targetKey = "Cradle"
					targetDiff = cDiff
					nextLabel = string.format("ลงด่าน CRADLE (%s)", DIFF_SHORT_BADGE[cDiff] or "N")
				end
			end
		else
			table.insert(lines, "2. ด่าน CRADLE (Daily Boss): [ปิดไว้]")
		end

		-- Step 3: Daily Extinction Mission
		local extDone = lp:GetAttribute("ExtDay") == todayDay
		if state.dailyDoExtinction ~= false then
			if extDone then
				table.insert(lines, "3. ด่าน Extinction ประจำวัน: ✓ รับโควตาแล้ววันนี้")
			else
				local extKey = pickDailyExtinctionMap()
				if extKey then
					local mDef = MissionsCfg and MissionsCfg[extKey]
					local extName = (type(mDef) == "table" and tostring(mDef.Name)) or extKey
					table.insert(lines, string.format("3. ด่าน Extinction ประจำวัน: ⏳ รอลง %s (EX)", extName))
					if nextAction == "" then
						nextAction = "EXTINCTION"
						targetKey = extKey
						targetDiff = 4
						nextLabel = string.format("ลงด่าน Extinction ประจำวัน (%s)", extName)
					end
				else
					table.insert(lines, "3. ด่าน Extinction ประจำวัน: 🔒 ยังไม่ปลดล็อกระดับ Extinction")
				end
			end
		else
			table.insert(lines, "3. ด่าน Extinction ประจำวัน: [ปิดไว้]")
		end

		-- Step 4: THE GAUNTLET (Trials) up to Target Wave (Default 30)
		local gauntletDone = isGauntletTargetSatisfiedNow()
		local minTrialsLvl = (MissionsCfg and MissionsCfg.Stadium and tonumber(MissionsCfg.Stadium.MinLevel)) or 5
		if state.dailyDoGauntlet ~= false then
			local dayBest = if lp:GetAttribute("TrialsDay") == todayDay then (tonumber(lp:GetAttribute("TrialsDayBest")) or 0) else 0
			local vOk = lp:GetAttribute("TrialsVault") == todayDay
			local mOk = lp:GetAttribute("TrialsMythic") == todayDay
			if gauntletDone then
				table.insert(lines, string.format("4. THE GAUNTLET (Wave %d): ✓ ครบแล้ว (Best W%d • Vault %s | Mythic %s)", targetWave, dayBest, if vOk then "✓" else "·", if mOk then "✓" else "·"))
			elseif playerLvl < minTrialsLvl then
				table.insert(lines, string.format("4. THE GAUNTLET (Wave %d): 🔒 ต้อง Lv.%d+", targetWave, minTrialsLvl))
			else
				table.insert(lines, string.format("4. THE GAUNTLET (Wave %d): ⏳ วันนี้ถึง W%d/%d (Vault %s | Mythic %s)", targetWave, dayBest, targetWave, if vOk then "✓" else "·", if mOk then "✓" else "·"))
				if nextAction == "" then
					nextAction = "GAUNTLET"
					targetKey = "Stadium"
					targetDiff = 1
					nextLabel = string.format("ลง THE GAUNTLET จนถึง Wave %d", targetWave)
				end
			end
		else
			table.insert(lines, "4. THE GAUNTLET: [ปิดไว้]")
		end

		-- Step 5 (Optional): Daily Raid
		if state.dailyDoRaid == true then
			local rSt = getDailyRaidStatus()
			if rSt.nextDiff then
				table.insert(lines, string.format("5. Daily Raid (%s): ⏳ รอลง %s", rSt.raidName, if rSt.nextDiff == 4 then "Extinction" else "Nightmare"))
				if nextAction == "" then
					nextAction = "RAID"
					targetKey = rSt.raidKey
					targetDiff = rSt.nextDiff
					nextLabel = string.format("ลง Daily Raid %s (%s)", rSt.raidName, if rSt.nextDiff == 4 then "EX" else "NM")
				end
			else
				table.insert(lines, string.format("5. Daily Raid (%s): ✓ ครบโควตาวันนี้แล้ว", rSt.raidName))
			end
		end

		-- Step 6 (Optional): Conquest War Vault
		if state.dailyDoConquest == true then
			local cSt = getConquestStatus()
			if cSt.available and cSt.bestSector and not cSt.bestSector.vaultDone then
				table.insert(lines, string.format("6. Conquest War (%s): ⏳ Push %d/3", cSt.bestSector.name, cSt.bestSector.myPush))
				if nextAction == "" then
					nextAction = "CONQUEST"
					targetKey = cSt.bestSector.key
					targetDiff = cSt.effectiveDiff
					nextLabel = string.format("ช่วยดัน Conquest: %s", cSt.bestSector.name)
				end
			else
				table.insert(lines, "6. Conquest War: ✓ ครบ Vault / ไม่มีพื้นที่เปิด")
			end
		end

		local allDailyDone = (nextAction == "")
		if allDailyDone then
			local afterChoice = state.dailyAfterMode or DAILY_AFTER_CLEAR_ALL
			if afterChoice == DAILY_AFTER_GYM_AFK then
				nextAction = "AFTER_GYM"
				nextLabel = "กิจวัตรรายวันครบ! → ขึ้นเสื่อ Gym AFK (Auto Click + Rebirth)"
			elseif afterChoice == DAILY_AFTER_CONQUEST then
				nextAction = "AFTER_CONQUEST"
				nextLabel = "กิจวัตรรายวันครบ! → ช่วยดัน Conquest War"
			elseif afterChoice == DAILY_AFTER_REPEAT then
				nextAction = "AFTER_REPEAT"
				nextLabel = "กิจวัตรรายวันครบ! → ฟาร์มด่านวนซ้ำ (" .. tostring(state.farmMissionLabel) .. ")"
			elseif afterChoice == DAILY_AFTER_STOP then
				nextAction = "DONE"
				nextLabel = "🎉 กิจวัตรรายวันครบทั้งหมดแล้ว! (พักรอที่ HQ)"
			else
				nextAction = "AFTER_CLEAR"
				nextLabel = "กิจวัตรรายวันครบ! → ต่อโหมด Auto-Clear All"
			end
		end

		return {
			todayDay = todayDay,
			nextAction = nextAction,
			nextLabel = nextLabel,
			targetMissionKey = targetKey,
			targetDiff = targetDiff,
			targetWave = targetWave,
			allDailyDone = allDailyDone,
			lines = lines,
		}
	end

	local function equipBestMetaWeapons(manual: boolean?): (boolean, string)
		if not canModifyLoadoutNow() then
			local msg = "สลับชุดปืนได้เฉพาะใน HQ หรือจุด Refit เท่านั้น"
			if manual then
				V37.safeNotify({ Title = "Best Meta Loadout", Content = msg, Icon = "info", Duration = 3 })
			end
			return false, msg
		end
		if not ShopRemote then
			return false, "ไม่พบ Remote Shop"
		end
		local curClass = tostring(lp:GetAttribute("Class") or "")
		if curClass == "" then
			return false, "ไม่พบตัวละครปัจจุบัน"
		end
		local ownedWeapons = getOwnedWeaponsList()
		local bestPrim = pickBestOwnedWeapon(ownedWeapons, 1, nil, nil)
		local bestSec = pickBestOwnedWeapon(ownedWeapons, 2, "Pistol", nil)
		local curPrim, curSec = getEquippedLoadoutForClass(curClass)
		local changed = false
		if bestPrim and bestPrim.key ~= curPrim then
			ShopRemote:FireServer("Carry", curClass, bestPrim.key)
			changed = true
			task.wait(0.2)
		end
		if bestSec and bestSec.key ~= curSec then
			ShopRemote:FireServer("Carry", curClass, bestSec.key)
			changed = true
		end
		local primLabel = if bestPrim then (bestPrim.displayName .. " (" .. tostring(bestPrim.stars) .. "★)") else curPrim
		local secLabel = if bestSec then (bestSec.displayName .. " (" .. tostring(bestSec.stars) .. "★)") else curSec
		local msg = if changed
			then string.format("สวมชุดแรงสุดให้ %s แล้ว: %s / %s", curClass, primLabel, secLabel)
			else string.format("%s ถือชุดแรงสุดในคลังอยู่แล้ว: %s / %s", curClass, primLabel, secLabel)
		if manual then
			V37.safeNotify({
				Title = "Best Meta Loadout",
				Content = msg,
				Icon = if changed then "sparkles" else "check",
				Duration = 4,
			})
		end
		return changed, msg
	end

	V36.getServerDayNumber = getServerDayNumber
	V36.getEquippedLoadoutForClass = getEquippedLoadoutForClass
	V36.analyzeQuestLoadoutNeeds = analyzeQuestLoadoutNeeds
	V36.saveCurrentAsMainLoadout = saveCurrentAsMainLoadout
	V36.syncSmartQuestLoadoutAtHq = syncSmartQuestLoadoutAtHq
	V36.restoreMainLoadoutAtHq = restoreMainLoadoutAtHq
	V36.equipBestMetaWeapons = equipBestMetaWeapons
	V36.checkAndSwitchQuestPistolInMission = checkAndSwitchQuestPistolInMission
	V36.getConquestStatus = getConquestStatus
	V36.joinConquestNow = joinConquestNow
	V36.getDailyRaidStatus = getDailyRaidStatus
	V36.joinDailyRaidNow = joinDailyRaidNow
	V36.isGauntletTargetSatisfiedNow = isGauntletTargetSatisfiedNow
	V36.computeDailyRoutinePlan = computeDailyRoutinePlan
	end)()

	local lastMissionWon: boolean? = nil
	local autoClearAllDoneNotified = false

	-- ============================================================
	--  TAB 4: Auto-Farm Hub, Auto-Daily, Smart Loadout & Special Modes
	-- ============================================================
	local MissionsTab = Window:Tab({
		Title = t("tab_zday_missions"),
		Icon = "swords",
	})

	MissionsTab:Section({ Title = "1. แผงควบคุม Auto-Farm (เริ่มง่ายใน 2 ขั้นตอน)" })

	local MissionCard = MissionsTab:Paragraph({
		Title = "สถานะการทำงานแบบสด (Live Auto-Farm)",
		Desc = "กำลังตรวจสอบ...",
	})

	V36.DailyRoutineCard = MissionsTab:Paragraph({
		Title = "เช็กลิสต์ Auto-Daily Routine (กิจวัตรรายวันอัตโนมัติ)",
		Desc = "กำลังตรวจสอบโควตาประจำวัน...",
	})

	local AutoClearCard = MissionsTab:Paragraph({
		Title = "ความคืบหน้า Auto-Clear All (เคลียร์ทุกด่าน & ระดับความยาก)",
		Desc = "กำลังอ่านประวัติการผ่านด่าน...",
	})

	MissionsTab:Dropdown({
		Title = "ขั้นตอนที่ 1: เลือกโหมด Auto-Farm",
		Desc = "Auto-Daily Routine = กิจวัตรรายวันครบชุด | Auto-Clear All = ไล่เคลียร์ทุกด่าน | Conquest/Raid = โหมดพิเศษ",
		Values = FARM_MODE_CHOICES,
		Value = state.farmMode,
		Callback = function(v: string)
			state.farmMode = v
			autoClearAllDoneNotified = false
			V36.dailyRoutineDoneNotified = false
			V36.gauntletExitRequested = false
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ขั้นตอนที่ 2: เปิดใช้งาน Auto-Farm (START / STOP)",
		Desc = "เปิดปุ่มเดียวครบวงจร: เดินเข้าจุด+ขยับกระตุ้น, กด F, เก็บกล่องระยะไกล, ยิง 360°, Smart Kiting 360°, หลบสกิล, เลือกการ์ด, ขึ้นฮ. และสลับด่านเอง!",
		Icon = "crown",
		Value = state.autoFarmMaster,
		Callback = function(v: boolean)
			state.autoFarmMaster = v
			autoClearAllDoneNotified = false
			V36.dailyRoutineDoneNotified = false
			V36.gauntletExitRequested = false
			applyFastReload(false)
			applyNoSpread(false)
			autoSave()
			WindUI:Notify({
				Title = "Auto-Farm Hub",
				Content = if v
					then ("เริ่มทำงานโหมด: " .. tostring(state.farmMode))
					else "หยุดการทำงาน Auto-Farm แล้ว (กลับไปใช้สวิตช์แยก)",
				Icon = if v then "crown" else "info",
				Duration = 3,
			})
		end,
	})

	MissionsTab:Button({
		Title = "เริ่ม Auto-Daily Routine ทันที (ทำกิจวัตรรายวันครบชุด)",
		Desc = "รับของรางวัล → ลง CRADLE → ลง Extinction → ลง THE GAUNTLET ถึง Wave 30 → ต่อด้วย Auto-Clear All หรือ Gym AFK อัตโนมัติ",
		Icon = "calendar",
		Callback = function()
			task.spawn(function()
				state.farmMode = FARM_MODE_DAILY_ROUTINE
				state.autoFarmMaster = true
				V36.dailyRoutineDoneNotified = false
				V36.gauntletExitRequested = false
				applyFastReload(false)
				applyNoSpread(false)
				autoSave()
				local dPlan = V36.computeDailyRoutinePlan()
				if not isMissions then
					pcall(claimAllRewardsAndChallenges)
					pcall(claimAllEventRewards)
					if state.smartQuestLoadout then
						pcall(V36.syncSmartQuestLoadoutAtHq, false)
						task.wait(0.35)
					end
					dPlan = V36.computeDailyRoutinePlan()
					if (dPlan.nextAction == "CRADLE" or dPlan.nextAction == "EXTINCTION" or dPlan.nextAction == "GAUNTLET") and dPlan.targetMissionKey and PlayRemote then
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", dPlan.targetMissionKey, dPlan.targetDiff or 1)
					elseif dPlan.nextAction == "RAID" then
						V36.joinDailyRaidNow(false, dPlan.targetDiff)
					elseif dPlan.nextAction == "CONQUEST" or dPlan.nextAction == "AFTER_CONQUEST" then
						V36.joinConquestNow(false)
					elseif dPlan.nextAction == "AFTER_GYM" then
						task.spawn(joinGymMatNow)
					elseif dPlan.nextAction == "AFTER_CLEAR" then
						local cPlan = computeAutoClearPlan()
						if cPlan.nextTarget and PlayRemote then
							Config.ArmTeleportQueue(entry.id)
							PlayRemote:FireServer("Solo", cPlan.nextTarget.key, cPlan.nextTarget.diff)
						end
					end
				end
				V37.safeNotify({
					Title = "Auto-Daily Routine Active!",
					Content = "กำลังดำเนินการ: " .. dPlan.nextLabel,
					Icon = "calendar",
					Duration = 4,
				})
			end)
		end,
	})

	MissionsTab:Button({
		Title = "เริ่มลุย Auto-Clear All ทันที (ไปด่านที่ยังไม่ผ่านถัดไป)",
		Desc = "ตั้งโหมดเป็น Auto-Clear All + เปิด Auto-Farm และส่งเข้าด่านที่ยังไม่ผ่านทันที (ถ้าอยู่ HQ) หรือกลับ HQ เพื่อเปลี่ยนด่าน (ถ้าด่านนี้ผ่านแล้ว)",
		Icon = "play",
		Callback = function()
			task.spawn(function()
				state.farmMode = FARM_MODE_CLEAR_ALL
				state.autoFarmMaster = true
				autoClearAllDoneNotified = false
				applyFastReload(false)
				applyNoSpread(false)
				autoSave()
				local plan = computeAutoClearPlan()
				if plan.allDone then
					V37.safeNotify({ Title = "Auto-Clear All", Content = "ยินดีด้วย! คุณเคลียร์ครบทุกด่านตามระดับที่ตั้งไว้แล้ว (" .. tostring(plan.cleared) .. "/" .. tostring(plan.total) .. ")", Icon = "check", Duration = 4 })
					return
				end
				if not isMissions then
					if state.smartQuestLoadout then
						pcall(V36.syncSmartQuestLoadoutAtHq, false)
						task.wait(0.35)
					end
					if plan.nextTarget and PlayRemote then
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", plan.nextTarget.key, plan.nextTarget.diff)
						V37.safeNotify({
							Title = "Auto-Clear All • Deploying",
							Content = string.format("กำลังเข้าด่าน %s (%s) • เคลียร์แล้ว %d/%d", plan.nextTarget.name, plan.nextTarget.diffName, plan.cleared, plan.total),
							Icon = "play",
							Duration = 4,
						})
					else
						V37.safeNotify({ Title = "Auto-Clear All", Content = "ยังไม่มีด่านที่ปลดล็อกให้เข้า (เช็กเลเวลหรือการตั้งค่าระดับสูงสุด)", Icon = "triangle-alert", Duration = 3.5 })
					end
				else
					if isCurrentMissionClearedNow() and LeaveRemote then
						Config.ArmTeleportQueue(entry.id)
						LeaveRemote:FireServer()
						V37.safeNotify({
							Title = "Auto-Clear All",
							Content = "ด่านนี้ผ่านแล้ว กำลังกลับ HQ เพื่อลุยด่านที่ยังไม่ผ่านถัดไป...",
							Icon = "play",
							Duration = 3.5,
						})
					else
						V37.safeNotify({
							Title = "Auto-Clear All Active!",
							Content = "เปิด Auto-Clear All แล้ว! พอเคลียร์ด่านนี้จบจะกลับ HQ แล้วไปด่านถัดไปให้อัตโนมัติ",
							Icon = "crown",
							Duration = 3.5,
						})
					end
				end
			end)
		end,
	})

	MissionsTab:Section({ Title = "1.5 ตั้งค่า Auto-Daily Routine (กิจวัตรรายวัน)" })

	MissionsTab:Toggle({
		Title = "ลงด่าน CRADLE (Daily Boss) ประจำวัน",
		Icon = "swords",
		Value = state.dailyDoCradle ~= false,
		Callback = function(v: boolean)
			state.dailyDoCradle = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "ระดับความยากของ CRADLE ประจำวัน",
		Values = DAILY_CRADLE_DIFF_CHOICES,
		Value = state.dailyCradleDiff or "Normal (1)",
		Callback = function(v: string)
			state.dailyCradleDiff = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ลงด่าน Extinction ประจำวัน (รับกล่อง Mutagen ฟรี)",
		Icon = "flame",
		Value = state.dailyDoExtinction ~= false,
		Callback = function(v: boolean)
			state.dailyDoExtinction = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "แมพสำหรับ Extinction ประจำวัน",
		Values = DAILY_EXT_MAP_CHOICES,
		Value = state.dailyExtinctionMap or "Auto Best Unlocked",
		Callback = function(v: string)
			state.dailyExtinctionMap = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ลงโหมด THE GAUNTLET (รับ Vault + ลุ้น Mythic ประจำวัน)",
		Desc = "ลง THE GAUNTLET จนถึง Wave เป้าหมาย แล้วออกกลับ HQ เพื่อไปขั้นถัดไปอัตโนมัติ",
		Icon = "shield",
		Value = state.dailyDoGauntlet ~= false,
		Callback = function(v: boolean)
			state.dailyDoGauntlet = v
			V36.dailyRoutineDoneNotified = false
			V36.gauntletExitRequested = false
			autoSave()
		end,
	})

	MissionsTab:Slider({
		Title = "Wave เป้าหมายใน THE GAUNTLET (Daily Routine)",
		Desc = "Wave 30 = ได้กล่อง Vault Mutagen 100% + โรล Mythic 15% ประจำวันทันที",
		Value = { Min = 20, Max = 50, Default = state.dailyGauntletTargetWave or 30 },
		Step = 5,
		Callback = function(v: number)
			state.dailyGauntletTargetWave = v
			V36.gauntletExitRequested = false
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "รวมลง Daily Raid ในกิจวัตรรายวันด้วย (เสริม)",
		Desc = "ลง Daily Raid ตามเป้าหมายที่ตั้งไว้หลังจบ Gauntlet",
		Icon = "flame",
		Value = state.dailyDoRaid == true,
		Callback = function(v: boolean)
			state.dailyDoRaid = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "รวมลง Conquest War Vault ในกิจวัตรรายวันด้วย (เสริม)",
		Desc = "ช่วยดันพื้นที่เปิดของ Conquest จนครบ Vault (Push 3/3) ในกิจวัตรรายวัน",
		Icon = "swords",
		Value = state.dailyDoConquest == true,
		Callback = function(v: boolean)
			state.dailyDoConquest = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "โหมดต่อเนื่องหลังทำกิจวัตรรายวันครบทั้งหมด",
		Desc = "เมื่อทำ Daily ครบทุกขั้นตอนแล้ว จะเปลี่ยนไปทำกิจกรรมนี้ต่ออัตโนมัติ",
		Values = DAILY_AFTER_CHOICES,
		Value = state.dailyAfterMode or DAILY_AFTER_CLEAR_ALL,
		Callback = function(v: string)
			state.dailyAfterMode = v
			V36.dailyRoutineDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Section({ Title = "1.6 ระบบสลับอุปกรณ์และตัวละครตามเควส (Smart Quest Loadout)" })

	V36.QuestLoadoutCard = MissionsTab:Paragraph({
		Title = "สถานะ Smart Quest Loadout (HQ Auto-Swap & Main Restore)",
		Desc = "กำลังอ่านคลังอาวุธและตัวละคร...",
	})

	MissionsTab:Toggle({
		Title = "เปิดใช้งาน Smart Quest Loadout (สลับปืน/ตัวละครตามเควสที่ HQ)",
		Desc = "เช็กคลังอาวุธ (Rifle/SMG/Shotgun/LMG/Sniper/Pistol/1-3★) และตัวละคร (1-3★) เพื่อสลับชุดที่แรงสุดให้ตรงเควส และสลับกลับชุดหลักอัตโนมัติเมื่อทำเควสสำเร็จ",
		Icon = "sparkles",
		Value = state.smartQuestLoadout == true,
		Callback = function(v: boolean)
			state.smartQuestLoadout = v
			autoSave()
			if v and not isMissions then
				task.spawn(function()
					V36.syncSmartQuestLoadoutAtHq(true)
				end)
			end
		end,
	})

	MissionsTab:Toggle({
		Title = "รวมเควส Weekly และ Vault ด้วย (ปิด = เฉพาะ Daily)",
		Icon = "calendar",
		Value = state.smartQuestIncludeWeekly ~= false,
		Callback = function(v: boolean)
			state.smartQuestIncludeWeekly = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "สลับกลับชุดหลักอัตโนมัติเมื่อเควสเสร็จครบ (Auto-Restore Main)",
		Desc = "จำชุดหลักข้ามเซิร์ฟเวอร์ HQ ↔ Missions และคืนชุดเดิมทันทีที่กลับมา HQ หลังทำเควสครบ",
		Icon = "rotate-ccw",
		Value = state.smartQuestAutoRestore ~= false,
		Callback = function(v: boolean)
			state.smartQuestAutoRestore = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "สลับถือปืนพก (Slot 2) อัตโนมัติในด่านเมื่อมีเควส Pistol",
		Desc = "ถือปืนพกยิงอัตโนมัติจนจบเควส KillsPistol แล้วสลับกลับมาถือปืนหลักทันที",
		Icon = "crosshair",
		Value = state.smartQuestSwitchPistolInMission ~= false,
		Callback = function(v: boolean)
			state.smartQuestSwitchPistolInMission = v
			autoSave()
		end,
	})

	MissionsTab:Button({
		Title = "บันทึกชุดปัจจุบันเป็นชุดหลัก (Save Current as Main Loadout)",
		Desc = "จดจำตัวละคร + ปืนหลัก + ปืนรองปัจจุบันไว้เป็นชุดหลักสำหรับสลับกลับอัตโนมัติ",
		Icon = "square-check",
		Callback = function()
			V36.saveCurrentAsMainLoadout(true)
		end,
	})

	MissionsTab:Button({
		Title = "สลับชุดตามเควสตอนนี้ทันที (Apply Quest Loadout Now)",
		Desc = "ตรวจสอบเควสและสลับตัวละคร/ปืนที่ HQ ทันที",
		Icon = "refresh-cw",
		Callback = function()
			task.spawn(function()
				local okSwap, msg = V36.syncSmartQuestLoadoutAtHq(true)
				if not okSwap then
					WindUI:Notify({ Title = "Smart Quest Loadout", Content = msg, Icon = "info", Duration = 3 })
				end
			end)
		end,
	})

	MissionsTab:Button({
		Title = "คืนชุดหลักทันที (Restore Main Loadout Now)",
		Desc = "สลับตัวละครและปืนกลับไปเป็นชุดหลักที่บันทึกไว้",
		Icon = "rotate-ccw",
		Callback = function()
			task.spawn(function()
				local okRes, msg = V36.restoreMainLoadoutAtHq(true)
				if not okRes then
					V37.safeNotify({ Title = "Smart Quest Loadout", Content = msg, Icon = "info", Duration = 3 })
				end
			end)
		end,
	})

	MissionsTab:Button({
		Title = "จัดชุดปืนแรงสุดในคลังอัตโนมัติ (Equip Best Meta Primary & Pistol)",
		Desc = "คำนวณ DPS จากคลัง Arsenal จริงและสวมใส่ปืนหลัก + ปืนพกที่แรงสุดให้ตัวละครปัจจุบันในคลิกเดียว (HQ)",
		Icon = "crown",
		Callback = function()
			task.spawn(V36.equipBestMetaWeapons, true)
		end,
	})

	MissionsTab:Section({ Title = "1.7 โหมดพิเศษอัตโนมัติ (Conquest War & Daily Raid)" })

	V36.SpecialModesCard = MissionsTab:Paragraph({
		Title = "สถานะ Conquest War & Daily Raid (Live)",
		Desc = "กำลังโหลดข้อมูลสงครามและ Raid ประจำวัน...",
	})

	MissionsTab:Dropdown({
		Title = "เกณฑ์เลือกพื้นที่ Conquest War",
		Values = CONQUEST_SECTOR_MODES,
		Value = state.conquestSectorMode or CONQUEST_SECTOR_AUTO,
		Callback = function(v: string)
			state.conquestSectorMode = v
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "ระดับความยาก Conquest War",
		Desc = "Extinction (+3 Push, ต้อง Lv.15+) | Nightmare (+1 Push) — หากเลเวลไม่ถึงจะสลับเป็น Nightmare ให้อัตโนมัติ",
		Values = CONQUEST_DIFF_CHOICES,
		Value = state.conquestDiff or CONQUEST_DIFF_EXT,
		Callback = function(v: string)
			state.conquestDiff = v
			autoSave()
		end,
	})

	MissionsTab:Button({
		Title = "เข้าร่วม Conquest War พื้นที่เปิดทันที (Join Conquest)",
		Desc = "สแกนพื้นที่ที่เปิด/ถูกบุก (Invaded → Open) และเข้าร่วมทันที (ใช้ได้เมื่ออยู่ HQ)",
		Icon = "swords",
		Callback = function()
			task.spawn(function()
				V36.joinConquestNow(true)
			end)
		end,
	})

	MissionsTab:Dropdown({
		Title = "เป้าหมาย Daily Raid ประจำวัน",
		Values = DAILY_RAID_TARGET_CHOICES,
		Value = state.dailyRaidTarget or DAILY_RAID_BOTH,
		Callback = function(v: string)
			state.dailyRaidTarget = v
			autoSave()
		end,
	})

	MissionsTab:Button({
		Title = "เข้าร่วม Daily Raid วันนี้ทันที (Join Daily Raid)",
		Desc = "เข้าร่วม Daily Raid ประจำวันเพื่อสะสมกล่อง Mutagen & ลุ้น Mythic (ใช้ได้เมื่ออยู่ HQ)",
		Icon = "flame",
		Callback = function()
			task.spawn(function()
				V36.joinDailyRaidNow(true, nil)
			end)
		end,
	})

	MissionsTab:Section({ Title = "2. เก็บกล่องอัตโนมัติจากระยะไกล (ไม่ต้องวิ่งไปเก็บเอง)" })

	MissionsTab:Toggle({
		Title = "เก็บกล่องระยะไกลทันที (Instant Blink-Collect)",
		Desc = "วาร์ปไปแตะ/เปิดกล่องใน 0.1–0.3 วิ แล้วดีดกลับมาจุดเดิมทันที (ใช้ได้กับกล่องทอง Upgrade Cache, คริสต์มาส และ Loot แม้เกมจะตั้ง CanTouch=false)",
		Icon = "zap",
		Value = state.remoteBlinkCollect,
		Callback = function(v: boolean)
			state.remoteBlinkCollect = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เก็บกล่องทอง Upgrade Cache (ได้การ์ด 3 ใบเด้งเข้าตัวทันที)",
		Desc = "ทันทีที่กล่องทองคำหล่นลงพื้น ระบบจะเก็บและเปิดการ์ด 3 ใบให้โดยอัตโนมัติ (ทำงานคู่กับ Smart Auto-Upgrade)",
		Icon = "sparkles",
		Value = state.autoCollectCaches,
		Callback = function(v: boolean)
			state.autoCollectCaches = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เก็บกล่องกิจกรรมคริสต์มาสทั้งหมด (ZY_Presents)",
		Desc = "เก็บกล่องของขวัญคริสต์มาส Slay Bells ทุกกล่องในทุกแมพอัตโนมัติทันทีที่ตกถึงพื้น",
		Icon = "gift",
		Value = state.autoCollectPresents,
		Callback = function(v: boolean)
			state.autoCollectPresents = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เก็บกล่อง Loot Crates ทั้งหมด (ZY_Loot)",
		Desc = "เก็บกล่อง Loot ทุกเกรดที่ดรอปจากมอนสเตอร์และบอสอัตโนมัติ",
		Icon = "box",
		Value = state.autoCollectLoot,
		Callback = function(v: boolean)
			state.autoCollectLoot = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เก็บกล่องกระสุนสีเขียว (Ammo Drop) ด้วย",
		Desc = "เปิดเพิ่มหากต้องการให้เก็บกล่องเติมกระสุนสีเขียวจากระยะไกลด้วย",
		Icon = "box",
		Value = state.autoCollectAmmoDrops,
		Callback = function(v: boolean)
			state.autoCollectAmmoDrops = v
			autoSave()
		end,
	})

	MissionsTab:Section({ Title = "3. ตั้งค่าเป้าหมาย Auto-Clear All & เลือกด่านเอง" })

	MissionsTab:Dropdown({
		Title = "ระดับความยากสูงสุดสำหรับ Auto-Clear All",
		Desc = "ระบบจะไล่เคลียร์จาก Normal → Hard → Nightmare → Extinction ตามลำดับอัตโนมัติ",
		Values = AUTO_CLEAR_MAX_DIFF_CHOICES,
		Value = state.autoClearMaxDiff,
		Callback = function(v: string)
			state.autoClearMaxDiff = v
			autoClearAllDoneNotified = false
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "รวมด่านบอสประจำวัน CRADLE ใน Auto-Clear All",
		Icon = "swords",
		Value = state.autoClearIncludeDaily,
		Callback = function(v: boolean)
			state.autoClearIncludeDaily = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ถ้าแพ้ให้กด Replay ลองใหม่ทันที (Retry on Fail)",
		Desc = "ในโหมด Auto-Clear All ถ้าไม่ผ่านด่านจะกดเล่นด่านเดิมซ้ำทันที พอผ่านแล้วค่อยกลับ HQ ไปด่านถัดไป",
		Icon = "rotate-ccw",
		Value = state.autoClearRetryOnFail,
		Callback = function(v: boolean)
			state.autoClearRetryOnFail = v
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "ด่านเป้าหมาย (สำหรับโหมด Repeat / Deploy เอง)",
		Values = FARM_MISSION_CHOICES,
		Value = state.farmMissionLabel,
		Callback = function(v: string)
			state.farmMissionLabel = v
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "ระดับความยาก (สำหรับโหมด Repeat / Deploy เอง)",
		Desc = "ในโหมด Auto-Quest ถ้ามีเควส Hard/Nightmare ค้างอยู่ ระบบจะปรับเป็น Hard ให้อัตโนมัติ",
		Values = FARM_DIFFICULTY_CHOICES,
		Value = state.farmDifficultyLabel,
		Callback = function(v: string)
			state.farmDifficultyLabel = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ทำเควส Gym ใน HQ ก่อนลงด่าน (เฉพาะโหมด Auto-Quest)",
		Desc = "ถ้ามีเควส Curl/Rebirth ค้าง จะขึ้นเสื่อยิมทำให้เสร็จก่อนเข้าด่าน",
		Icon = "sparkles",
		Value = state.autoQuestHqGym,
		Callback = function(v: boolean)
			state.autoQuestHqGym = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto-Deploy เข้าด่านจาก HQ อัตโนมัติ (สำหรับโหมด Repeat / Quest)",
		Desc = "โหมด Auto-Clear All จะ Auto-Deploy ให้อัตโนมัติอยู่แล้ว ส่วนโหมด Repeat/Quest ให้เปิดปุ่มนี้หากอยากเข้าด่านเองจาก HQ",
		Icon = "play",
		Value = state.autoDeployFromHq,
		Callback = function(v: boolean)
			state.autoDeployFromHq = v
			autoSave()
		end,
	})

	MissionsTab:Button({
		Title = "ลงด่านที่เลือกทันทีแบบ Solo (Deploy Solo Now)",
		Desc = "ใช้ได้เมื่ออยู่ HQ — ส่งคำสั่งเริ่มด่านที่เลือกด้านบนทันที",
		Icon = "play",
		Callback = function()
			if isMissions then
				WindUI:Notify({ Title = "Deploy Solo", Content = "ตอนนี้อยู่ในด่าน Mission แล้วครับ", Icon = "info", Duration = 2.5 })
				return
			end
			if not PlayRemote then
				WindUI:Notify({ Title = "Deploy Solo", Content = "ไม่พบ Remote Play", Icon = "triangle-alert", Duration = 2.5 })
				return
			end
			local mKey = FARM_MISSION_KEY_BY_LABEL[state.farmMissionLabel] or "Bunker"
			local diffNum = if mKey == "Stadium" then 1 else (FARM_DIFFICULTY_NUM[state.farmDifficultyLabel] or 1)
			Config.ArmTeleportQueue(entry.id)
			PlayRemote:FireServer("Solo", mKey, diffNum)
			WindUI:Notify({
				Title = "Deploying Solo...",
				Content = string.format("กำลังเข้าด่าน %s (%s)", tostring(state.farmMissionLabel), tostring(state.farmDifficultyLabel)),
				Icon = "play",
				Duration = 3.5,
			})
		end,
	})

	MissionsTab:Section({ Title = "4. ตั้งค่าขั้นสูง (การเดิน, กด F, การ์ดอัปเกรด & ช่วยเพื่อน)" })

	MissionsTab:Toggle({
		Title = "เดินไปจุดหมายภารกิจอัตโนมัติ (Auto-Walk Objective + Nudge)",
		Desc = "เดินเข้าถึงจุดศูนย์กลางภารกิจ + ขยับกระตุ้นโซนอัตโนมัติไม่ค้าง + หลบกำแพง/เหว/บ่อกรด",
		Icon = "navigation",
		Value = state.autoMissionWalk,
		Callback = function(v: boolean)
			state.autoMissionWalk = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "เดินแวะเก็บ Supply / Cache เมื่อปิดโหมด Blink-Collect",
		Desc = "ใช้เป็นโหมดเดินไปเก็บแบบปกติหากปิด Instant Blink-Collect ด้านบน",
		Icon = "box",
		Value = state.autoWalkSupply,
		Callback = function(v: boolean)
			state.autoWalkSupply = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "กด/ค้างปุ่ม F ทำภารกิจ & ขึ้นฮ. Evac อัตโนมัติ (Auto-Interact F)",
		Desc = "วาง C4, กดคอนโซล, เปิดเบรกเกอร์ และขึ้นเฮลิคอปเตอร์ Evac อัตโนมัติ",
		Icon = "zap",
		Value = state.autoInteractF,
		Callback = function(v: boolean)
			state.autoInteractF = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "ยอมให้กด WASD แทรกได้ทันทีเมื่อต้องการคุมเอง",
		Desc = "เมื่อกดปุ่มเดินเอง ระบบเดินอัตโนมัติจะหยุดชั่วคราว และเดินต่อทันทีเมื่อปล่อยปุ่ม",
		Icon = "footprints",
		Value = state.autoWalkYieldWasd,
		Callback = function(v: boolean)
			state.autoWalkYieldWasd = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "แสดงเส้นนำทาง & สถานะภารกิจบนหน้าจอ (Nav HUD)",
		Icon = "map-pin",
		Value = state.autoWalkVisual,
		Callback = function(v: boolean)
			state.autoWalkVisual = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto เปิด Fast-Forward เวฟอัตโนมัติ",
		Desc = "เปิดเร่งความเร็วเวฟให้อัตโนมัติเมื่อปุ่ม FastForward พร้อมใช้งาน",
		Icon = "fast-forward",
		Value = state.autoFastForward,
		Callback = function(v: boolean)
			state.autoFastForward = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Smart Auto-Upgrade (เลือกการ์ดอัปเกรดอัตโนมัติ)",
		Desc = "อ่านระดับความหายากจริง (Legendary > Epic > Rare) + การ์ด DPS สูง (ใช้ได้กับการ์ด 3 ใบจากกล่องทองด้วย)",
		Icon = "layers",
		Value = state.autoPickUpgrade,
		Callback = function(v: boolean)
			state.autoPickUpgrade = v
			autoSave()
		end,
	})

	MissionsTab:Dropdown({
		Title = "รูปแบบการเลือกการ์ด (Draft Mode)",
		Values = { "Smart Best Rarity", "Slot 1", "Slot 2", "Slot 3", "Random" },
		Value = state.upgradeMode,
		Callback = function(v: string)
			state.upgradeMode = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto กด Reroll ฟรีเมื่อการ์ดระดับต่ำ (< Epic)",
		Desc = "ถ้ามีการ์ดที่ติด Reroll ฟรีและยังไม่ได้ Epic/Legendary จะสุ่มใหม่ก่อนเลือก",
		Icon = "refresh-cw",
		Value = state.autoRerollUpgrade,
		Callback = function(v: boolean)
			state.autoRerollUpgrade = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto กด Continue ช่วงพักเวฟ (Trials/Break)",
		Desc = "ส่งคำสั่ง Continue อัตโนมัติเมื่ออยู่ในช่วงพักระหว่างเวฟ",
		Icon = "play",
		Value = state.autoContinueRest,
		Callback = function(v: boolean)
			state.autoContinueRest = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto กด Replay หลังจบด่านอัตโนมัติ (สำหรับโหมด Manual/Repeat)",
		Desc = "โหวตเล่นด่านเดิมซ้ำอัตโนมัติเมื่อจบด่าน (โหมด Auto-Clear All จะสลับไปด่านถัดไปให้อัตโนมัติเมื่อผ่าน)",
		Icon = "rotate-ccw",
		Value = state.autoReplayMission,
		Callback = function(v: boolean)
			state.autoReplayMission = v
			autoSave()
		end,
	})

	MissionsTab:Toggle({
		Title = "Auto ชุบชีวิตเพื่อนที่ล้มใกล้ตัว",
		Desc = "กด ProximityPrompt ชุบเพื่อนอัตโนมัติเมื่ออยู่ระยะชุบ",
		Icon = "heart-pulse",
		Value = state.autoRevive,
		Callback = function(v: boolean)
			state.autoRevive = v
			autoSave()
		end,
	})

	MissionsTab:Section({ Title = "5. ติดตามเควส, Trials Mythic & Conquest War" })

	local QuestTrackerCard = MissionsTab:Paragraph({
		Title = "รายการเควสที่กำลังทำอยู่ (Daily / Weekly / Vault)",
		Desc = "กำลังโหลดข้อมูลเควส...",
	})

	local TrialsConquestCard = MissionsTab:Paragraph({
		Title = "Daily Trials Mythic & Conquest War (Live)",
		Desc = "กำลังโหลดสถานะ Trials & Conquest...",
	})

	-- ============================================================
	--  TAB 5: ESP & Visuals (Zombies, Bosses, Danger/Acid, Loot)
	-- ============================================================
	local EspTab = Window:Tab({
		Title = t("tab_zday_esp"),
		Icon = "eye",
	})

	EspTab:Section({ Title = "Zombie, Boss, Danger & Loot ESP" })

	EspTab:Toggle({
		Title = "Zombie ESP (กรอบ + ชื่อ + ระยะ)",
		Icon = "skull",
		Value = state.zombieEsp,
		Callback = function(v: boolean)
			state.zombieEsp = v
			autoSave()
		end,
	})

	EspTab:Toggle({
		Title = "เน้นสีทองสำหรับ Boss Zombies",
		Icon = "crown",
		Value = state.bossHighlight,
		Callback = function(v: boolean)
			state.bossHighlight = v
			autoSave()
		end,
	})

	EspTab:Toggle({
		Title = "เส้นลากหาซอมบี้ (Zombie Tracers)",
		Icon = "trending-up",
		Value = state.zombieTracers,
		Callback = function(v: boolean)
			state.zombieTracers = v
			autoSave()
		end,
	})

	EspTab:Slider({
		Title = "ระยะแสดง ESP สูงสุด (studs)",
		Value = { Min = 50, Max = 600, Default = state.espMaxDistance },
		Step = 10,
		Callback = function(v: number)
			state.espMaxDistance = v
			autoSave()
		end,
	})

	EspTab:Toggle({
		Title = "Danger & Acid Zone ESP (เตือนวงแดงบอส/บ่อกรด)",
		Desc = "แสดงป้ายเตือนตำแหน่งอันตรายจาก ZY_Telegraphs และ ZY_Acid",
		Icon = "triangle-alert",
		Value = state.dangerEsp,
		Callback = function(v: boolean)
			state.dangerEsp = v
			autoSave()
		end,
	})

	EspTab:Toggle({
		Title = "Loot & Presents ESP",
		Desc = "แสดงตำแหน่งกล่องลูทและกล่องของขวัญอีเวนต์ทะลุกำแพง",
		Icon = "package",
		Value = state.lootEsp,
		Callback = function(v: boolean)
			state.lootEsp = v
			autoSave()
		end,
	})

	UF.AppendVisualControls(ctx, EspTab, state, universalEngine, autoSave)

	-- ============================================================
	--  TAB 6 & 7: Player & Utility (Shared)
	-- ============================================================
	UF.BuildPlayerAndUtilityTabs(ctx, Window, state, universalEngine, autoSave, false)

	-- ============================================================
	--  TAB 8 & 9: Settings (Multi-Profile, Share, Webhook, WS) & Team Newsoyes
	-- ============================================================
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
			companion = companionRef,
		}
	)

	pcall(function()
		Window:SelectTab(if isMissions then 4 else 1)
	end)

	-- ============================================================
	--  RUNTIME ENGINES (Auto-Dodge + Zero-Lag Combat + ESP)
	-- ============================================================
	local fovCircle = maid:AddDrawing("Circle", {
		Color = Color3.fromRGB(0, 229, 255),
		Thickness = 1.5,
		Filled = false,
		Transparency = 0.85,
		Radius = state.aimbotFov,
		Visible = false,
	})

	local dodgeLine = maid:AddDrawing("Line", {
		Color = Color3.fromRGB(0, 229, 255),
		Thickness = 2.2,
		Transparency = 0.9,
		Visible = false,
	})

	local dodgeAlertText = maid:AddDrawing("Text", {
		Color = Color3.fromRGB(255, 206, 68),
		Size = 15,
		Center = true,
		Outline = true,
		Visible = false,
	})

	local navLine = maid:AddDrawing("Line", {
		Color = Color3.fromRGB(52, 211, 153),
		Thickness = 2.0,
		Transparency = 0.85,
		Visible = false,
	})

	local navAlertText = maid:AddDrawing("Text", {
		Color = Color3.fromRGB(52, 211, 153),
		Size = 14,
		Center = true,
		Outline = true,
		Visible = false,
	})

	local MAX_ESP_SLOTS = 45
	local zombiePool: { { box: any, text: any, tracer: any } } = {}
	local lootPool: { { text: any } } = {}
	local dangerPool: { { text: any } } = {}
	local zombieTargetsBuf: { any } = {}
	local combatTargetsBuf: { any } = {}
	local combatCandidatesBuf: { { z: any, aimPos: Vector3, score: number, inFov: boolean } } = {}
	local dodgeZombiesBuf: { any } = {}

	local wallRayParams = RaycastParams.new()
	wallRayParams.FilterType = Enum.RaycastFilterType.Exclude
	wallRayParams.CollisionGroup = "Bullets"

	local dodgeRayParams = RaycastParams.new()
	dodgeRayParams.FilterType = Enum.RaycastFilterType.Exclude
	dodgeRayParams.RespectCanCollide = true
	pcall(function()
		dodgeRayParams.CollisionGroup = "Players"
	end)

	-- Live Danger list bridge (reads Client.Danger internal list directly, with fallback hook)
	local liveDangerList: { any }? = nil
	local fallbackDangerList: { any } = {}
	if DangerMod and type(DangerMod.add) == "function" then
		if type(debug) == "table" and type(debug.getupvalue) == "function" then
			local okUp, upVal = pcall(debug.getupvalue :: any, DangerMod.add, 1)
			if okUp and type(upVal) == "table" then
				liveDangerList = upVal
			end
		end
		if not liveDangerList then
			local origDangerAdd = DangerMod.add
			local origDangerRemove = DangerMod.remove
			maid:Override(DangerMod, "add", function(...)
				local entryObj = origDangerAdd(...)
				if type(entryObj) == "table" then
					table.insert(fallbackDangerList, entryObj)
				end
				return entryObj
			end)
			if type(origDangerRemove) == "function" then
				maid:Override(DangerMod, "remove", function(entryObj: any)
					local idx = table.find(fallbackDangerList, entryObj)
					if idx then
						table.remove(fallbackDangerList, idx)
					end
					return origDangerRemove(entryObj)
				end)
			end
			liveDangerList = fallbackDangerList
		end
	end

	local function buildNonWorldFilter(cam: Camera?): { Instance }
		local filter: { Instance } = {}
		if lp.Character then
			table.insert(filter, lp.Character)
		end
		if cam then
			table.insert(filter, cam)
		end
		for _, folderName in ipairs({ "ZY_Zombies", "ZY_Effects", "ZY_Acid", "ZY_Telegraphs", "ZY_Loot", "ZY_Presents" }) do
			local f = workspace:FindFirstChild(folderName)
			if f then
				table.insert(filter, f)
			end
		end
		return filter
	end

	-- Cached non-world raycast filter (avoids per-frame table allocation & C++ RaycastParams rebuilds)
	local rayCache = {
		list = {} :: { Instance },
		char = nil :: Model?,
		cam = nil :: Camera?,
		at = 0,
		ver = 0,
	}
	local dodgeFilterVer = -1
	local wallFilterVer = -1

	local function syncRayFilter(params: RaycastParams, cam: Camera?, now: number, lastVer: number): number
		local ch = lp.Character
		if (now - rayCache.at >= 0.65) or ch ~= rayCache.char or cam ~= rayCache.cam then
			rayCache.list = buildNonWorldFilter(cam)
			rayCache.char = ch
			rayCache.cam = cam
			rayCache.at = now
			rayCache.ver += 1
		end
		if lastVer ~= rayCache.ver then
			params.FilterDescendantsInstances = rayCache.list
			return rayCache.ver
		end
		return lastVer
	end

	local function getAimWorldPos(z: any): Vector3
		if state.aimbotPart == "Head (Headshot)" then
			local head = z.body and z.body.parts and z.body.parts.Head
			if head and typeof(head.Position) == "Vector3" then
				return head.Position
			end
			local scale = (z.cfg and z.cfg.Scale) or 1
			return z.position + Vector3.new(0, 3.2 * scale, 0)
		end
		local torso = z.body and z.body.parts and (z.body.parts.UpperTorso or z.body.parts.Torso)
		if torso and typeof(torso.Position) == "Vector3" then
			return torso.Position
		end
		local scale = (z.cfg and z.cfg.Scale) or 1
		return z.position + Vector3.new(0, 2.0 * scale, 0)
	end

	local function isVisibleFromCamera(origin: Vector3, targetPos: Vector3): boolean
		if not state.aimbotWallCheck then
			return true
		end
		local delta = targetPos - origin
		local hit = workspace:Raycast(origin, delta, wallRayParams)
		if not hit then
			return true
		end
		return (hit.Position - targetPos).Magnitude < 3.5
	end

	local function isAimbotKeyActive(): boolean
		if state.aimbotActivation == "Always On" then
			return true
		elseif state.aimbotActivation == "Hold Left Click (Shoot)" then
			return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		end
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end

	-- Shared Auto-Dodge + Auto-Mission / Auto-Quest live state
	local isDodgingNow = false
	local activeDodgeDir: Vector3? = nil
	local activeDodgeReason = ""

	type MissionPromptInfo = {
		prompt: ProximityPrompt,
		pos: Vector3,
		isObjective: boolean,
		isSupply: boolean,
		isCache: boolean,
		label: string,
	}

	type MissionGoalInfo = {
		pos: Vector3,
		label: string,
		kind: string,
		stopDist: number,
		backoffDist: number?,
		targetPrompt: ProximityPrompt?,
	}

	local cachedRouteMap: Instance? = nil
	local cachedRouteNodes: { RouteNode }? = nil
	local cachedMissionPrompts: { MissionPromptInfo } = {}
	local currentMissionGoal: MissionGoalInfo? = nil
	local activeRouteWaypoint: Vector3? = nil
	local activePathWaypoints: { PathWaypoint } = {}
	local activePathIdx = 1
	local isHoldingPromptNow = false
	local holdingPromptLabel = ""
	local isBlinkCollectingNow = false
	local activeBlinkLabel = ""
	local sessionCachesOpened = 0
	local sessionPresentsCollected = 0
	local sessionLootCollected = 0
	local atObjectiveSig = ""
	local atObjectiveSince = 0
	local isWalkingToGoalNow = false
	local activeWalkDir: Vector3? = nil
	local activeNavStatus = "STANDBY"
	local lastStuckCheckPos: Vector3? = nil
	local lastStuckCheckTime = os.clock()
	local lastAutoJumpTime = 0

	local function getQuestStatusSummary(): {
		lines: { string },
		hasGymQuest: boolean,
		needsHardExtract: boolean,
		incompleteCount: number,
		claimableCount: number,
	}
		local lines: { string } = {}
		local hasGymQuest = false
		local needsHardExtract = false
		local incompleteCount = 0
		local claimableCount = 0

		local raw = lp:GetAttribute("Challenges")
		if type(raw) == "string" and raw ~= "" then
			local ok, data = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if ok and type(data) == "table" then
				local chCfg = RewardsCfg and RewardsCfg.Challenges
				for _, bucket in ipairs({ "Daily", "Weekly", "Vault" }) do
					local rows = data[bucket]
					local bucketCfg = chCfg and chCfg[bucket]
					local listCfg = bucketCfg and bucketCfg.List
					if type(rows) == "table" then
						for _, row in ipairs(rows) do
							if type(row) == "table" then
								local qId = tonumber(row[1]) or 0
								local prog = tonumber(row[2]) or 0
								local done = row[3] == true
								local claimed = row[4] == true
								local def = listCfg and listCfg[qId]
								local statName = (def and tostring(def.Stat or "")) or ""
								local goalNum = (def and tonumber(def.Goal)) or 0
								local descText = if def and type(def.Text) == "string"
									then string.format(def.Text, tostring(goalNum))
									else (bucket .. " #" .. tostring(qId))
								if done and not claimed then
									claimableCount += 1
								elseif not done then
									incompleteCount += 1
									if statName == "Curls" or statName == "Rebirths" then
										hasGymQuest = true
									elseif statName == "HardExtracts" then
										needsHardExtract = true
									end
								end
								local badge = if claimed then "[✓]" elseif done then "[CLAIM!]" else string.format("[%d/%d]", math.floor(prog), math.floor(goalNum))
								table.insert(lines, string.format("%s %s %s", if bucket == "Daily" then "[D]" elseif bucket == "Weekly" then "[W]" else "[V]", descText, badge))
							end
						end
					end
				end
			end
		end
		-- Also check Christmas Event Quests for Gym Curls quest!
		local rawEq = lp:GetAttribute("EventQuests")
		if type(rawEq) == "string" and rawEq ~= "" then
			local okEq, eqData = pcall(function()
				return HttpService:JSONDecode(rawEq)
			end)
			if okEq and type(eqData) == "table" and type(eqData.List) == "table" then
				local evCfg: any = if EventsCfg and type(EventsCfg.get) == "function" then select(2, pcall(EventsCfg.get)) else nil
				local qListCfg = type(evCfg) == "table" and type(evCfg.Quests) == "table" and evCfg.Quests.List
				for _, row in ipairs(eqData.List) do
					if type(row) == "table" and row[3] ~= true then
						local qId = tonumber(row[1]) or 0
						local prog = tonumber(row[2]) or 0
						local def = qListCfg and qListCfg[qId]
						local statName = (type(def) == "table" and tostring(def.Stat or "")) or ""
						local goalNum = (type(def) == "table" and tonumber(def.Goal)) or 0
						if goalNum > 0 and prog < goalNum and statName == "Curls" then
							hasGymQuest = true
						end
					end
				end
			end
		end
		return {
			lines = lines,
			hasGymQuest = hasGymQuest,
			needsHardExtract = needsHardExtract,
			incompleteCount = incompleteCount,
			claimableCount = claimableCount,
		}
	end

	local function getCurrentMapModel(): Instance?
		if WorldMod and type(WorldMod.map) == "function" then
			local ok, m = pcall(WorldMod.map)
			if ok and m then
				return m
			end
		end
		local mapName = workspace:GetAttribute("ZY_Map")
		if type(mapName) == "string" and mapName ~= "" then
			return workspace:FindFirstChild(mapName)
		end
		return nil
	end

	local function getMapRoute(): { RouteNode }?
		local mapModel = getCurrentMapModel()
		if mapModel == cachedRouteMap then
			return cachedRouteNodes
		end
		cachedRouteMap = mapModel
		cachedRouteNodes = nil
		if not mapModel then
			return nil
		end
		local routeFolder = mapModel:FindFirstChild("Route")
		if not routeFolder then
			return nil
		end
		local parts: { BasePart } = {}
		for _, child in ipairs(routeFolder:GetChildren()) do
			if child:IsA("BasePart") and tonumber(child.Name) then
				table.insert(parts, child)
			end
		end
		table.sort(parts, function(a, b)
			return (tonumber(a.Name) or 0) < (tonumber(b.Name) or 0)
		end)
		if #parts >= 2 then
			local nodes: { RouteNode } = {}
			local accum = 0
			for i, p in ipairs(parts) do
				if i > 1 then
					accum += (p.Position - parts[i - 1].Position).Magnitude
				end
				nodes[i] = { p = p.Position, s = accum }
			end
			cachedRouteNodes = nodes
		end
		return cachedRouteNodes
	end

	local function computeRouteLookahead(myPos: Vector3, goalPos: Vector3): Vector3
		local nodes = getMapRoute()
		if not nodes then
			return goalPos
		end
		local myS, myOff = routeProject(nodes, myPos)
		local goalS, goalOff = routeProject(nodes, goalPos)
		local deltaS = goalS - myS
		if myOff <= 48 and goalOff <= 75 and math.abs(deltaS) > 14 then
			local step = math.min(20, math.abs(deltaS))
			local nextS = myS + (if deltaS > 0 then step else -step)
			return routeSample(nodes, nextS)
		end
		return goalPos
	end

	local function isItemTakenByMe(item: Instance): boolean
		if item:GetAttribute("Opened") == true then
			return true
		end
		local taken = "," .. tostring(item:GetAttribute("Taken") or "") .. ","
		return string.find(taken, "," .. tostring(lp.UserId) .. ",", 1, true) ~= nil
	end

	local function scanMissionPrompts(): { MissionPromptInfo }
		local found: { MissionPromptInfo } = {}
		local seen: { [ProximityPrompt]: boolean } = {}
		if not isMissions then
			return found
		end

		local function collectFrom(rootInst: Instance?, isObj: boolean, isSup: boolean, isCache: boolean)
			if not rootInst then
				return
			end
			for _, desc in ipairs(rootInst:GetDescendants()) do
				if desc:IsA("ProximityPrompt") and desc.Enabled and not seen[desc] and not IGNORED_PROMPT_NAMES[desc.Name] then
					local pos = getPromptWorldPos(desc)
					if pos then
						seen[desc] = true
						local lbl = if desc.ActionText ~= "" then desc.ActionText elseif desc.ObjectText ~= "" then desc.ObjectText else desc.Name
						table.insert(found, {
							prompt = desc,
							pos = pos,
							isObjective = isObj,
							isSupply = isSup,
							isCache = isCache,
							label = lbl,
						})
					end
				end
			end
		end

		local mapModel = getCurrentMapModel()
		if mapModel then
			collectFrom(mapModel:FindFirstChild("Objectives"), true, false, false)
			collectFrom(mapModel, true, false, false)
		end
		for _, supplyModel in ipairs(getAllSupplyModels()) do
			if hasItemLanded(supplyModel) and not isItemTakenByMe(supplyModel) then
				local isCacheBox = supplyModel:GetAttribute("Cache") == true
				collectFrom(supplyModel, false, true, isCacheBox)
			end
		end
		return found
	end

	local function findActiveRaidPoint(): { pos: Vector3, radius: number, title: string }?
		local mapModel = getCurrentMapModel()
		local pts = mapModel and mapModel:FindFirstChild("Points")
		if not pts then
			return nil
		end
		local frontOrder = tonumber(workspace:GetAttribute("ZY_RaidFront"))
		if not frontOrder then
			return nil
		end
		for _, child in ipairs(pts:GetChildren()) do
			if child:IsA("BasePart") and tonumber(child:GetAttribute("Order")) == frontOrder then
				return {
					pos = child.Position,
					radius = tonumber(child:GetAttribute("Radius")) or 40,
					title = tostring(child:GetAttribute("Title") or child.Name),
				}
			end
		end
		return nil
	end

	local function resolveCurrentMissionGoal(myPos: Vector3): MissionGoalInfo?
		if not isMissions then
			return nil
		end
		if lp:GetAttribute("Extracted") == true then
			return nil
		end

		local phase = tostring(workspace:GetAttribute("ZY_Phase") or "")
		if phase == "Over" or phase == "" then
			return nil
		end

		local objText = tostring(workspace:GetAttribute("ZY_Objective") or phase)
		local objPosAttr = workspace:GetAttribute("ZY_ObjectivePos")
		local objPos: Vector3? = if typeof(objPosAttr) == "Vector3" then objPosAttr else nil
		local mapModel = getCurrentMapModel()
		local landingPart = mapModel and mapModel:FindFirstChild("LandingZone")

		-- 1) Evac / Escape / Boarding helicopter
		if phase == "Inbound" or phase == "Board" or phase == "Escape" then
			local targetPos: Vector3? = nil
			if landingPart and landingPart:IsA("BasePart") then
				targetPos = landingPart.Position
			elseif objPos then
				targetPos = objPos
			end
			if targetPos then
				return {
					pos = targetPos,
					label = if phase == "Board" then "BOARD EVAC HELI" else "RUN TO EVAC",
					kind = "EVAC",
					stopDist = 2.5,
				}
			end
		end

		-- 1.5) Fuse Phase (charge planted — keep safe defending distance from the bomb)
		if phase == "Fuse" and objPos then
			return {
				pos = objPos,
				label = "DEFEND CHARGE (SAFE DIST)",
				kind = "FUSE_BACKOFF",
				stopDist = 28,
				backoffDist = 20,
			}
		end

		-- 1.75) Golden Upgrade Cache walk priority (when remoteBlinkCollect is OFF, walk directly to golden cache even during Advance/Wave!)
		if not state.remoteBlinkCollect and (state.autoWalkSupply or state.autoCollectCaches or state.autoFarmMaster) then
			local bestCache: MissionPromptInfo? = nil
			local bestCacheDist = math.huge
			for _, pInfo in ipairs(cachedMissionPrompts) do
				if pInfo.isCache and pInfo.prompt.Parent and pInfo.prompt.Enabled then
					local d = (pInfo.pos - myPos).Magnitude
					if d <= 320 and d < bestCacheDist then
						bestCacheDist = d
						bestCache = pInfo
					end
				end
			end
			if bestCache then
				local stopR = math.clamp(bestCache.prompt.MaxActivationDistance - 2.5, 2.5, 5.5)
				return {
					pos = bestCache.pos,
					label = "CACHE: " .. bestCache.label,
					kind = "SUPPLY_DROP",
					stopDist = stopR,
					targetPrompt = bestCache.prompt,
				}
			end
		end

		-- 2) Interact F Objectives (Plant C4, Override Console, Breakers, Switches) & Tight Advance Checkpoints
		if phase == "Plant" or phase == "Override" or phase == "Advance" or phase == "Sneak" or phase == "Hive" then
			local bestPromptInfo: MissionPromptInfo? = nil
			local bestPromptDist = math.huge
			for _, pInfo in ipairs(cachedMissionPrompts) do
				if pInfo.isObjective and pInfo.prompt.Parent and pInfo.prompt.Enabled then
					local dRef = if objPos then (pInfo.pos - objPos).Magnitude else (pInfo.pos - myPos).Magnitude
					if (phase == "Plant" or phase == "Override") or dRef <= 45 then
						if dRef < bestPromptDist then
							bestPromptDist = dRef
							bestPromptInfo = pInfo
						end
					end
				end
			end
			if bestPromptInfo then
				local stopR = math.clamp(bestPromptInfo.prompt.MaxActivationDistance - 2.5, 2.5, 5.5)
				return {
					pos = bestPromptInfo.pos,
					label = "F: " .. bestPromptInfo.label,
					kind = "INTERACT_F",
					stopDist = stopR,
					targetPrompt = bestPromptInfo.prompt,
				}
			end
			if objPos then
				return {
					pos = objPos,
					label = if objText ~= "" then objText else phase,
					kind = "OBJECTIVE",
					stopDist = 2.5,
				}
			end
		end

		-- 3.5) Auto-Walk Supply Drops & Upgrade Caches (when remoteBlinkCollect is OFF or walking to Ammo Drops)
		if (state.autoWalkSupply or state.autoFarmMaster) and not state.remoteBlinkCollect then
			local maxSupplyDist = if phase == "Break" then math.huge
				elseif (phase == "Assault" or phase == "Defend" or phase == "Hold") then 75
				else 240
			local bestSupply: MissionPromptInfo? = nil
			local bestSupplyDist = math.huge
			for _, pInfo in ipairs(cachedMissionPrompts) do
				if pInfo.isSupply and pInfo.prompt.Parent and pInfo.prompt.Enabled then
					local d = (pInfo.pos - myPos).Magnitude
					if d <= maxSupplyDist and d < bestSupplyDist then
						bestSupplyDist = d
						bestSupply = pInfo
					end
				end
			end
			if bestSupply then
				local stopR = math.clamp(bestSupply.prompt.MaxActivationDistance - 2.5, 2.5, 5.5)
				return {
					pos = bestSupply.pos,
					label = "SUPPLY: " .. bestSupply.label,
					kind = "SUPPLY_DROP",
					stopDist = stopR,
					targetPrompt = bestSupply.prompt,
				}
			end
		end

		-- 4) Capture / Defend / Hold Zone (Raids, Demolition Hold, Meltdown Pens)
		if phase == "Assault" or phase == "Defend" or phase == "Hold" then
			local raidPt = findActiveRaidPoint()
			local centerPos = (raidPt and raidPt.pos) or objPos
			if centerPos then
				local zRad = (raidPt and raidPt.radius) or 20
				local holdStop = math.clamp(zRad * 0.25, 3.5, 9.0)
				return {
					pos = centerPos,
					label = if objText ~= "" then objText elseif raidPt then ("HOLD " .. raidPt.title) else "HOLD ZONE",
					kind = "HOLD_ZONE",
					stopDist = holdStop,
				}
			end
		end

		-- 5) Boss / Fight / Wave with explicit objective marker
		if objPos then
			return {
				pos = objPos,
				label = if objText ~= "" then objText else phase,
				kind = if phase == "Boss" then "BOSS" else "OBJECTIVE",
				stopDist = if phase == "Boss" then 24 else 3.0,
			}
		end

		-- 6) Wave Defense / Survival (hunt straggler zombies if far away, else stay near arena center)
		if (phase == "Wave" or phase == "Fight" or phase == "Boss") and ZombieRenderer and type(ZombieRenderer.targets) == "function" then
			local tmp: { any } = {}
			pcall(ZombieRenderer.targets, tmp)
			local nearestZPos: Vector3? = nil
			local nearestZDist = math.huge
			for _, z in ipairs(tmp) do
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local d = (z.position - myPos).Magnitude
					if d < nearestZDist then
						nearestZDist = d
						nearestZPos = z.position
					end
				end
			end
			if nearestZPos and nearestZDist > 52 then
				return {
					pos = nearestZPos,
					label = "HUNT STRAGGLER ZOMBIE",
					kind = "HUNT",
					stopDist = 28,
				}
			end
		end

		return nil
	end

	-- Background Worker A: Auto-Interact F (ProximityPrompts) + Auto-Board Evac Helicopter
	maid:Spawn(function(m)
		local lastBoardFire = 0
		local lastPromptTry = 0
		while m:IsAlive() do
			local enabledF = isMissions and (state.autoInteractF or state.autoFarmMaster)
			if not enabledF then
				isHoldingPromptNow = false
				holdingPromptLabel = ""
				task.wait(0.3)
				continue
			end

			local now = os.clock()
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local aliveNow = hrp ~= nil and hum ~= nil and hum.Health > 0
				and lp:GetAttribute("Downed") ~= true
				and lp:GetAttribute("Floored") ~= true

			if not aliveNow or not hrp then
				isHoldingPromptNow = false
				holdingPromptLabel = ""
				task.wait(0.25)
				continue
			end

			-- 1) Auto-Board Evac Helicopter when in Board phase
			if workspace:GetAttribute("ZY_Phase") == "Board" and lp:GetAttribute("Extracted") ~= true and BoardRemote and (now - lastBoardFire > 0.4) then
				local canBoardNow = MissionMod and MissionMod.boardable == true
				if not canBoardNow then
					local mapModel = getCurrentMapModel()
					local lz = mapModel and mapModel:FindFirstChild("LandingZone")
					if lz and lz:IsA("BasePart") then
						local d = (hrp.Position - lz.Position).Magnitude
						if d <= math.max(lz.Size.X, lz.Size.Z) * 0.5 + 12 then
							canBoardNow = true
						end
					end
				end
				if canBoardNow then
					lastBoardFire = now
					BoardRemote:FireServer()
				end
			end

			-- 2) Auto-Press / Auto-Hold F for mission objective & nearby supply ProximityPrompts
			if not isDodgingNow and (now - lastPromptTry > 0.2) then
				local bestTarget: MissionPromptInfo? = nil
				local bestDist = math.huge
				for _, pInfo in ipairs(cachedMissionPrompts) do
					local pr = pInfo.prompt
					if pr and pr.Parent and pr.Enabled then
						local pPos = getPromptWorldPos(pr) or pInfo.pos
						local d = (hrp.Position - pPos).Magnitude
						local reach = math.max(pr.MaxActivationDistance, 8) + 1.5
						if d <= reach then
							local priorityBias = if pInfo.isObjective then 0 else 100
							if (d + priorityBias) < bestDist then
								bestDist = d + priorityBias
								bestTarget = pInfo
							end
						end
					end
				end

				if bestTarget then
					lastPromptTry = now
					local pr = bestTarget.prompt
					if type(fireproximityprompt) == "function" then
						pcall(fireproximityprompt, pr)
					end
					if pr.HoldDuration > 0 and pr.Parent and pr.Enabled then
						task.wait(0.18)
						if m:IsAlive() and pr.Parent and pr.Enabled and not isDodgingNow then
							isHoldingPromptNow = true
							holdingPromptLabel = bestTarget.label
							pcall(function()
								pr:InputHoldBegin()
							end)
							local holdEnd = os.clock() + pr.HoldDuration + 0.35
							while m:IsAlive() and os.clock() < holdEnd do
								if not pr.Parent or not pr.Enabled or isDodgingNow or lp:GetAttribute("Downed") == true then
									break
								end
								local curHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
								local curPos = getPromptWorldPos(pr) or bestTarget.pos
								if not curHrp or (curHrp.Position - curPos).Magnitude > (pr.MaxActivationDistance + 3.5) then
									break
								end
								task.wait(0.1)
							end
							pcall(function()
								pr:InputHoldEnd()
							end)
							if pr.Parent and pr.Enabled and type(fireproximityprompt) == "function" then
								pcall(fireproximityprompt, pr)
							end
							isHoldingPromptNow = false
							holdingPromptLabel = ""
						end
					end
				end
			end

			task.wait(0.15)
		end
	end)

	-- Background Worker B: Mission Prompt Scanner + Route & Async PathfindingService Solver
	maid:Spawn(function(m)
		local lastPathCompute = 0
		local navBlockRayParams = RaycastParams.new()
		navBlockRayParams.FilterType = Enum.RaycastFilterType.Exclude
		navBlockRayParams.RespectCanCollide = true

		while m:IsAlive() do
			local needNav = isMissions and (state.autoMissionWalk or state.autoInteractF or state.autoFarmMaster)
			if not needNav then
				table.clear(cachedMissionPrompts)
				currentMissionGoal = nil
				activeRouteWaypoint = nil
				table.clear(activePathWaypoints)
				activeNavStatus = "OFF"
				task.wait(0.45)
				continue
			end

			cachedMissionPrompts = scanMissionPrompts()
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local goal = resolveCurrentMissionGoal(hrp.Position)
				currentMissionGoal = goal
				if goal and (state.autoMissionWalk or state.autoFarmMaster) then
					local routeWp = computeRouteLookahead(hrp.Position, goal.pos)
					activeRouteWaypoint = routeWp

					local now = os.clock()
					local flatGoalDist = Vector3.new(goal.pos.X - hrp.Position.X, 0, goal.pos.Z - hrp.Position.Z).Magnitude
					local vertGoalDist = math.abs(goal.pos.Y - hrp.Position.Y)
					local needToMove = flatGoalDist > goal.stopDist or vertGoalDist > 7.5
					if goal.kind == "FUSE_BACKOFF" and goal.backoffDist then
						needToMove = flatGoalDist < goal.backoffDist
					end

					if needToMove and not isHoldingPromptNow and not isBlinkCollectingNow then
						navBlockRayParams.FilterDescendantsInstances = buildNonWorldFilter(workspace.CurrentCamera)
						local chest = hrp.Position + Vector3.new(0, 0.5, 0)
						local toWp = Vector3.new(routeWp.X - hrp.Position.X, 0, routeWp.Z - hrp.Position.Z)
						local wpDist = toWp.Magnitude
						local blocked = vertGoalDist > 7.5 and flatGoalDist <= 18
						if not blocked and wpDist > 4 then
							local probeLen = math.min(wpDist - 1.5, 22)
							local hit = workspace:Raycast(chest, toWp.Unit * probeLen, navBlockRayParams)
							if hit then
								blocked = true
							end
						end

						local isStuck = false
						if lastStuckCheckPos and (now - lastStuckCheckTime) >= 0.85 then
							local moved = Vector3.new(hrp.Position.X - lastStuckCheckPos.X, 0, hrp.Position.Z - lastStuckCheckPos.Z).Magnitude
							if isWalkingToGoalNow and moved < 1.2 then
								isStuck = true
							end
							lastStuckCheckPos = hrp.Position
							lastStuckCheckTime = now
						elseif not lastStuckCheckPos then
							lastStuckCheckPos = hrp.Position
							lastStuckCheckTime = now
						end

						if (blocked or isStuck) and (now - lastPathCompute > 0.95) then
							lastPathCompute = now
							local okPath, pathObj = pcall(function()
								local p = PathfindingService:CreatePath({
									AgentRadius = 2.2,
									AgentHeight = 5.5,
									AgentCanJump = true,
									WaypointSpacing = 6,
								})
								p:ComputeAsync(hrp.Position, routeWp)
								return p
							end)
							if okPath and pathObj and pathObj.Status == Enum.PathStatus.Success then
								local wps = pathObj:GetWaypoints()
								if #wps >= 2 then
									activePathWaypoints = wps
									activePathIdx = 2
								else
									table.clear(activePathWaypoints)
								end
							else
								table.clear(activePathWaypoints)
							end
						elseif not blocked and not isStuck then
							table.clear(activePathWaypoints)
						end
					else
						table.clear(activePathWaypoints)
					end
				else
					activeRouteWaypoint = nil
					table.clear(activePathWaypoints)
				end
			else
				currentMissionGoal = nil
				activeRouteWaypoint = nil
				table.clear(activePathWaypoints)
			end

			task.wait(0.3)
		end
	end)

	-- Background Worker C: Instant Remote Blink-Collector (Golden Upgrade Cache + Christmas Presents + Loot Crates + Ammo Drops)
	maid:Spawn(function(m)
		local blinkCooldowns: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

		while m:IsAlive() do
			local masterOn = state.autoFarmMaster == true
			local wantCaches = isMissions and (state.autoCollectCaches or masterOn)
			local wantAmmo = isMissions and (state.autoCollectAmmoDrops == true)
			local wantPresents = state.autoCollectPresents or masterOn
			local wantLoot = isMissions and (state.autoCollectLoot or masterOn)
			local blinkOn = state.remoteBlinkCollect ~= false

			if not (wantCaches or wantAmmo or wantPresents or wantLoot) then
				isBlinkCollectingNow = false
				activeBlinkLabel = ""
				task.wait(0.4)
				continue
			end

			local now = os.clock()
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local safeToBlink = hrp ~= nil
				and hum ~= nil
				and hum.Health > 0
				and lp:GetAttribute("Downed") ~= true
				and lp:GetAttribute("Floored") ~= true
				and lp:GetAttribute("Extracted") ~= true
				and not isHoldingPromptNow
				and not isDodgingNow
				and not (CameraController and (CameraController.lobby or CameraController.free))

			if not safeToBlink or not hrp then
				isBlinkCollectingNow = false
				activeBlinkLabel = ""
				task.wait(0.25)
				continue
			end

			local handledOne = false

			-- Priority 1: Golden Upgrade Caches (Cache == true) & optional Green Ammo Drops
			if (wantCaches or wantAmmo) and blinkOn then
				for _, supModel in ipairs(getAllSupplyModels()) do
					if not m:IsAlive() then
						break
					end
					local isCache = supModel:GetAttribute("Cache") == true
					if ((isCache and wantCaches) or (not isCache and wantAmmo))
						and hasItemLanded(supModel)
						and not isItemTakenByMe(supModel)
						and (now - (blinkCooldowns[supModel] or 0) >= 3.0) then
						local pr = supModel:FindFirstChildWhichIsA("ProximityPrompt", true)
						if pr and pr.Parent and pr.Enabled then
							blinkCooldowns[supModel] = now
							local pPos = getPromptWorldPos(pr) or getItemWorldPos(supModel)

							-- Step A: Try direct remote fireproximityprompt first (0ms if server permits)
							if type(fireproximityprompt) == "function" then
								pcall(fireproximityprompt, pr)
								task.wait(0.12)
							end

							-- Step B: If still unopened/untaken, Blink-Open and snap right back!
							if m:IsAlive() and supModel.Parent and pr.Parent and pr.Enabled and not isItemTakenByMe(supModel) and pPos and hrp.Parent then
								local origCf = hrp.CFrame
								isBlinkCollectingNow = true
								activeBlinkLabel = if isCache then "UPGRADE CACHE" else "AMMO DROP"
								local grabCf = CFrame.new(pPos + Vector3.new(0, 2.8, 0))
								pcall(function()
									hrp.AssemblyLinearVelocity = Vector3.zero
									hrp.CFrame = grabCf
								end)
								task.wait(0.05)
								if type(fireproximityprompt) == "function" then
									pcall(fireproximityprompt, pr)
								end
								local holdDur = pr.HoldDuration
								if holdDur > 0 and m:IsAlive() and pr.Parent and pr.Enabled and not isItemTakenByMe(supModel) then
									pcall(function()
										pr:InputHoldBegin()
									end)
									local deadline = os.clock() + holdDur + 0.55
									while m:IsAlive() and os.clock() < deadline do
										if not supModel.Parent or not pr.Parent or not pr.Enabled or isItemTakenByMe(supModel) or lp:GetAttribute("Downed") == true then
											break
										end
										pcall(function()
											hrp.AssemblyLinearVelocity = Vector3.zero
											hrp.CFrame = grabCf
										end)
										task.wait(0.05)
									end
									pcall(function()
										pr:InputHoldEnd()
									end)
									if type(fireproximityprompt) == "function" and pr.Parent and pr.Enabled then
										pcall(fireproximityprompt, pr)
									end
								else
									local deadline = os.clock() + 0.35
									while m:IsAlive() and os.clock() < deadline do
										if not supModel.Parent or not pr.Parent or not pr.Enabled or isItemTakenByMe(supModel) or lp:GetAttribute("Downed") == true then
											break
										end
										pcall(function()
											hrp.AssemblyLinearVelocity = Vector3.zero
											hrp.CFrame = grabCf
										end)
										if type(fireproximityprompt) == "function" then
											pcall(fireproximityprompt, pr)
										end
										task.wait(0.06)
									end
								end
								if hrp.Parent then
									pcall(function()
										hrp.AssemblyLinearVelocity = Vector3.zero
										hrp.CFrame = origCf
									end)
								end
								isBlinkCollectingNow = false
								activeBlinkLabel = ""
							end

							if isCache and (not supModel.Parent or isItemTakenByMe(supModel) or not pr.Enabled) then
								sessionCachesOpened += 1
							end
							handledOne = true
							break
						end
					end
				end
			end

			-- Priority 2: Christmas Event Presents (ZY_Presents) & Loot Crates (ZY_Loot)
			-- NOTE: Both folders have CanTouch=false and no ProximityPrompt; server validates player HRP position distance!
			if not handledOne and (wantPresents or wantLoot) then
				local targets: { { item: Instance, isPresent: boolean, pos: Vector3 } } = {}
				if wantPresents then
					local presFolder = workspace:FindFirstChild("ZY_Presents")
					if presFolder then
						for _, item in ipairs(presFolder:GetChildren()) do
							if hasItemLanded(item) and not isItemTakenByMe(item) and (now - (blinkCooldowns[item] or 0) >= 2.5) then
								local pos = getItemWorldPos(item)
								if pos then
									table.insert(targets, { item = item, isPresent = true, pos = pos })
								end
							end
						end
					end
				end
				if wantLoot then
					local lootFolder = workspace:FindFirstChild("ZY_Loot")
					if lootFolder then
						for _, item in ipairs(lootFolder:GetChildren()) do
							if hasItemLanded(item) and not isItemTakenByMe(item) and (now - (blinkCooldowns[item] or 0) >= 2.5) then
								local pos = getItemWorldPos(item)
								if pos then
									table.insert(targets, { item = item, isPresent = false, pos = pos })
								end
							end
						end
					end
				end

				if #targets > 0 and hrp.Parent then
					if blinkOn then
						local origCf = hrp.CFrame
						isBlinkCollectingNow = true
						for _, tInfo in ipairs(targets) do
							if not m:IsAlive() or not hrp.Parent or lp:GetAttribute("Downed") == true then
								break
							end
							local item = tInfo.item
							blinkCooldowns[item] = os.clock()
							activeBlinkLabel = if tInfo.isPresent then "XMAS PRESENT" else "LOOT CRATE"
							local grabCf = CFrame.new(tInfo.pos + Vector3.new(0, 2.2, 0))
							local bp: BasePart? = if item:IsA("BasePart") then item else item:FindFirstChildWhichIsA("BasePart", true)
							local deadline = os.clock() + 0.45
							while m:IsAlive() and hrp.Parent and os.clock() < deadline do
								if not item.Parent or isItemTakenByMe(item) or lp:GetAttribute("Downed") == true then
									break
								end
								pcall(function()
									hrp.AssemblyLinearVelocity = Vector3.zero
									hrp.CFrame = grabCf
								end)
								if bp and type(firetouchinterest) == "function" then
									pcall(function()
										firetouchinterest(hrp, bp, 0)
										firetouchinterest(hrp, bp, 1)
									end)
								end
								task.wait(0.05)
							end
							if not item.Parent or isItemTakenByMe(item) then
								if tInfo.isPresent then
									sessionPresentsCollected += 1
								else
									sessionLootCollected += 1
								end
							end
						end
						if hrp.Parent then
							pcall(function()
								hrp.AssemblyLinearVelocity = Vector3.zero
								hrp.CFrame = origCf
							end)
						end
						isBlinkCollectingNow = false
						activeBlinkLabel = ""
					elseif type(firetouchinterest) == "function" then
						-- Fallback when remoteBlinkCollect is OFF
						for _, tInfo in ipairs(targets) do
							local bp: BasePart? = if tInfo.item:IsA("BasePart") then tInfo.item else tInfo.item:FindFirstChildWhichIsA("BasePart", true)
							if bp then
								pcall(function()
									firetouchinterest(hrp, bp, 0)
									firetouchinterest(hrp, bp, 1)
								end)
							end
						end
					end
				end
			end

			task.wait(0.35)
		end
	end)

	-- ============================================================
	--  ENGINE A: Unified Movement Controller (Priority Input + 5 = 105)
	--  Priority 1: Auto-Dodge Critical Skills / Boss SAFE Zones
	--  Priority 1.5: Smart Kiting 360° v2 (Hidden Bounds OBB + 30-Stud Anti-Corner + Arena Anchor + Stuck Breakout)
	--  Priority 2: Hold still while completing F ProximityPrompt hold or Blink-Collect
	--  Priority 3: Auto-Walk to Mission Objective (Route + Pathfinding + 16-Dir Hazard-Safe + Bounds-Aware)
	-- ============================================================
	;(function()
	type HiddenBoundObb = {
		invCF: CFrame,
		halfX: number,
		halfY: number,
		halfZ: number,
		pos: Vector3,
		rad: number,
	}

	local kitePrevZombiePos: { [any]: { pos: Vector3, t: number } } = setmetatable({}, { __mode = "k" }) :: any
	local kiteOrbitSign = 1
	local kiteLastOrbitFlip = 0
	local kiteSmoothedDir: Vector3? = nil
	local kiteClearanceBuf: { number } = table.create(32, 30)
	local kiteAvgOpenBuf: { number } = table.create(32, 30)
	local kiteStepNearBuf: { Vector3 } = table.create(32, Vector3.zero)
	local kiteStepMidBuf: { Vector3 } = table.create(32, Vector3.zero)
	local kiteFloorPenaltyBuf: { number } = table.create(32, 0)

	-- Hidden Bounds (CanCollide=true, CanQuery=false) OBB cache + Arena Center Anchor cache (zero game mutation!)
	local cachedBoundsMap: Instance? = nil
	local cachedBoundsList: { HiddenBoundObb } = {}
	local cachedArenaCenter: Vector3? = nil
	local lastBoundsScanAt = 0

	-- Real-time Anti-Stuck & Corner Breakout state for Engine A
	local kiteStuckRefPos: Vector3? = nil
	local kiteStuckRefAt = 0
	local kiteStuckTicks = 0
	local kiteBreakoutUntil = 0
	local kiteBreakoutDir: Vector3? = nil
	local lastUnstickBlinkAt = 0
	local lastKiteJumpAt = 0

	local function refreshMapBoundsAndAnchor(now: number)
		local mapModel = getCurrentMapModel()
		if mapModel == cachedBoundsMap and (now - lastBoundsScanAt < 8.0) then
			return
		end
		cachedBoundsMap = mapModel
		lastBoundsScanAt = now
		table.clear(cachedBoundsList)
		cachedArenaCenter = nil
		if not mapModel then
			return
		end

		-- Cache all CanCollide=true, CanQuery=false parts (map perimeter Bounds, Fill, Lid, Cap!)
		for _, desc in ipairs(mapModel:GetDescendants()) do
			if desc:IsA("BasePart") and desc.CanCollide and not desc.CanQuery then
				local sz = desc.Size
				table.insert(cachedBoundsList, {
					invCF = desc.CFrame:Inverse(),
					halfX = sz.X * 0.5,
					halfY = sz.Y * 0.5,
					halfZ = sz.Z * 0.5,
					pos = desc.Position,
					rad = sz.Magnitude * 0.5 + 2.0,
				})
			end
		end

		-- Compute natural open Arena Center from PlayerSpawns centroid -> LandingZone -> Route midpoint
		local spawnsFolder = mapModel:FindFirstChild("PlayerSpawns")
		if spawnsFolder then
			local sum = Vector3.zero
			local cnt = 0
			for _, p in ipairs(spawnsFolder:GetChildren()) do
				if p:IsA("BasePart") then
					sum += p.Position
					cnt += 1
				end
			end
			if cnt > 0 then
				cachedArenaCenter = sum / cnt
			end
		end
		if not cachedArenaCenter then
			local lz = mapModel:FindFirstChild("LandingZone")
			if lz and lz:IsA("BasePart") then
				cachedArenaCenter = lz.Position
			else
				local nodes = getMapRoute()
				if nodes and #nodes > 0 then
					cachedArenaCenter = nodes[math.max(1, math.floor(#nodes * 0.5))].p
				end
			end
		end
	end

	-- Exact 3D Slab Ray-vs-OBB test against invisible CanQuery=false map Bounds & Fill boxes
	local function raycastHiddenBounds(origin: Vector3, dir: Vector3, maxDist: number): number
		local best = maxDist
		for _, obb in ipairs(cachedBoundsList) do
			local dx = obb.pos.X - origin.X
			local dy = obb.pos.Y - origin.Y
			local dz = obb.pos.Z - origin.Z
			local reach = best + obb.rad
			if (dx * dx + dy * dy + dz * dz) <= (reach * reach) then
				local lo = obb.invCF:PointToObjectSpace(origin)
				local ld = obb.invCF:VectorToObjectSpace(dir)
				local tMin = 0
				local tMax = best
				local hit = true

				if math.abs(ld.X) < 1e-6 then
					if lo.X < -obb.halfX or lo.X > obb.halfX then
						hit = false
					end
				else
					local inv = 1 / ld.X
					local t1 = (-obb.halfX - lo.X) * inv
					local t2 = (obb.halfX - lo.X) * inv
					if t1 > t2 then
						t1, t2 = t2, t1
					end
					if t1 > tMin then
						tMin = t1
					end
					if t2 < tMax then
						tMax = t2
					end
					if tMin > tMax then
						hit = false
					end
				end

				if hit then
					if math.abs(ld.Y) < 1e-6 then
						if lo.Y < -obb.halfY or lo.Y > obb.halfY then
							hit = false
						end
					else
						local inv = 1 / ld.Y
						local t1 = (-obb.halfY - lo.Y) * inv
						local t2 = (obb.halfY - lo.Y) * inv
						if t1 > t2 then
							t1, t2 = t2, t1
						end
						if t1 > tMin then
							tMin = t1
						end
						if t2 < tMax then
							tMax = t2
						end
						if tMin > tMax then
							hit = false
						end
					end
				end

				if hit then
					if math.abs(ld.Z) < 1e-6 then
						if lo.Z < -obb.halfZ or lo.Z > obb.halfZ then
							hit = false
						end
					else
						local inv = 1 / ld.Z
						local t1 = (-obb.halfZ - lo.Z) * inv
						local t2 = (obb.halfZ - lo.Z) * inv
						if t1 > t2 then
							t1, t2 = t2, t1
						end
						if t1 > tMin then
							tMin = t1
						end
						if t2 < tMax then
							tMax = t2
						end
						if tMin > tMax then
							hit = false
						end
					end
				end

				if hit and tMax > 0 then
					if tMin == 0 then
						-- Origin slightly overlaps OBB: only block if moving deeper inside, allow walking out!
						local nx = lo.X + ld.X * 0.25
						local nz = lo.Z + ld.Z * 0.25
						if (nx * nx + nz * nz) < (lo.X * lo.X + lo.Z * lo.Z) then
							best = 0
						end
					elseif tMin < best then
						best = tMin
					end
				end
			end
		end
		return best
	end

	local function measureDirClearance(chestOrigin: Vector3, shinOrigin: Vector3, dir: Vector3, maxRange: number): number
		local chestHit = workspace:Raycast(chestOrigin, dir * maxRange, dodgeRayParams)
		local shinRange = math.min(maxRange, 10)
		local shinHit = workspace:Raycast(shinOrigin, dir * shinRange, dodgeRayParams)
		local clearChest = if chestHit then math.max(0, chestHit.Distance - 1.6) else maxRange
		local clearShin = if shinHit then math.max(0, shinHit.Distance - 1.3) else maxRange
		local boundDist = raycastHiddenBounds(chestOrigin, dir, maxRange)
		local clearBound = if boundDist < maxRange then math.max(0, boundDist - 1.6) else maxRange
		return math.min(clearChest, clearShin, clearBound)
	end

	maid:BindRenderStep("NewsoyesAutoDodge", Enum.RenderPriority.Input.Value + 5, function(dt: number)
		local wantDodge = state.autoDodge or state.autoFarmMaster
		local wantSmartKite = isMissions and (
			state.smartKiteEnabled == true
			or state.autoDodgeZombies == true
			or (state.autoFarmMaster == true and state.smartKiteAutoInMaster ~= false)
		)
		local wantWalk = isMissions and (state.autoMissionWalk or state.autoFarmMaster)

		if (not wantDodge and not wantSmartKite and not wantWalk and not isHoldingPromptNow) or state.flyEnabled then
			isDodgingNow = false
			V36.isKitingNow = false
			activeDodgeDir = nil
			activeDodgeReason = ""
			kiteSmoothedDir = nil
			kiteStuckRefPos = nil
			kiteStuckTicks = 0
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end
		if CameraController and (CameraController.lobby or CameraController.free) then
			isDodgingNow = false
			V36.isKitingNow = false
			activeDodgeDir = nil
			activeDodgeReason = ""
			kiteSmoothedDir = nil
			kiteStuckRefPos = nil
			kiteStuckTicks = 0
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end
		if lp:GetAttribute("Downed") == true or lp:GetAttribute("Floored") == true then
			isDodgingNow = false
			V36.isKitingNow = false
			activeDodgeDir = nil
			activeDodgeReason = ""
			kiteSmoothedDir = nil
			kiteStuckRefPos = nil
			kiteStuckTicks = 0
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end

		local ch = lp.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			isDodgingNow = false
			V36.isKitingNow = false
			activeDodgeDir = nil
			activeDodgeReason = ""
			kiteSmoothedDir = nil
			kiteStuckRefPos = nil
			kiteStuckTicks = 0
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end

		local now = os.clock()
		refreshMapBoundsAndAnchor(now)
		local footPos = hrp.Position - Vector3.new(0, 2.5, 0)
		local chestPos = hrp.Position + Vector3.new(0, 0.5, 0)
		local shinPos = footPos + Vector3.new(0, 1.35, 0)
		local margin = math.clamp(tonumber(state.autoDodgeMargin) or 5, 2, 12)
		local hysteresis = if isDodgingNow then 1.8 else 0

		-- 1) Check for boss SAFE zones first (Telegraph.field arena-wide blasts — highest priority!)
		if wantDodge then
			local safeZones = findActiveSafeZones()
			if #safeZones > 0 then
				local nearestSafe: { pos: Vector3, radius: number }? = nil
				local nearestDist = math.huge
				for _, sz in ipairs(safeZones) do
					local d = Vector3.new(footPos.X - sz.pos.X, 0, footPos.Z - sz.pos.Z).Magnitude
					if d < nearestDist then
						nearestDist = d
						nearestSafe = sz
					end
				end
				if nearestSafe and nearestDist > math.max(1.5, nearestSafe.radius - 2.0) then
					dodgeFilterVer = syncRayFilter(dodgeRayParams, workspace.CurrentCamera, now, dodgeFilterVer)
					local toSafe = Vector3.new(nearestSafe.pos.X - footPos.X, 0, nearestSafe.pos.Z - footPos.Z)
					local wantDir = if toSafe.Magnitude > 0.05 then toSafe.Unit else Vector3.new(1, 0, 0)
					local bestDir = wantDir
					local bestCost = math.huge
					for _, dir in ipairs(DODGE_DIRS) do
						local clearance = measureDirClearance(chestPos, shinPos, dir, 14)
						local cost = (1 - dir:Dot(wantDir)) * 80
						if clearance < 2.2 then
							cost += 5000
						elseif clearance < 6 then
							cost += (6 - clearance) * 35
						end
						local stepPt = footPos + dir * math.min(5.0, clearance)
						local fHit = workspace:Raycast(stepPt + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), dodgeRayParams)
						if not fHit or (fHit.Position.Y < footPos.Y - 6.5) then
							cost += 3500
						end
						if activeDodgeDir then
							cost -= dir:Dot(activeDodgeDir) * 14
						end
						if cost < bestCost then
							bestCost = cost
							bestDir = dir
						end
					end
					isDodgingNow = true
					V36.isKitingNow = false
					activeDodgeDir = bestDir
					activeDodgeReason = "SAFE ZONE"
					kiteSmoothedDir = bestDir
					isWalkingToGoalNow = false
					activeWalkDir = nil
					hum:Move(bestDir, false)
					return
				end
			end
		end

		-- 2) Collect active AoE / Acid / Telegraph threats from Client.Danger + workspace.ZY_Acid
		type HazardItem = {
			pos: Vector3,
			radius: number,
			weight: number,
			curDist: number,
			kind: string,
		}
		local hazards: { HazardItem } = {}
		local inAoeThreat = false
		local primaryKind = ""
		local highestUrgency = -1

		if liveDangerList then
			for i = #liveDangerList, 1, -1 do
				local d = liveDangerList[i]
				if type(d) == "table" then
					local endsAt = d.ends
					if type(endsAt) == "number" and endsAt <= now then
						if liveDangerList == fallbackDangerList then
							table.remove(fallbackDangerList, i)
						end
					elseif typeof(d.position) == "Vector3" then
						local rad = if type(d.radius) == "number" and d.radius > 0 then d.radius else 6
						local dy = math.abs(d.position.Y - footPos.Y)
						if dy <= math.max(12, rad + 6) then
							local flatDist = Vector3.new(footPos.X - d.position.X, 0, footPos.Z - d.position.Z).Magnitude
							if flatDist <= rad + margin + 22 then
								local kindStr = tostring(d.kind or "Danger")
								local weight = DANGER_URGENCY[kindStr] or 3.8
								if type(d.due) == "number" then
									local rem = d.due - now
									if rem > 0 and rem < 2.5 then
										weight += 3.0 / math.max(0.25, rem)
									end
								end
								table.insert(hazards, {
									pos = d.position,
									radius = rad,
									weight = weight,
									curDist = flatDist,
									kind = kindStr,
								})
								if wantDodge and flatDist < (rad + margin + hysteresis) then
									inAoeThreat = true
									local urg = weight + math.max(0, rad - flatDist)
									if urg > highestUrgency then
										highestUrgency = urg
										primaryKind = string.upper(kindStr)
									end
								end
							end
						end
					end
				end
			end
		end

		-- Also include persistent workspace.ZY_Acid pools if not already covered by Danger list
		local acidFolder = workspace:FindFirstChild("ZY_Acid")
		if acidFolder then
			for _, pool in ipairs(acidFolder:GetChildren()) do
				local pPos = getItemWorldPos(pool)
				if pPos and math.abs(pPos.Y - footPos.Y) <= 10 then
					local flatDist = Vector3.new(footPos.X - pPos.X, 0, footPos.Z - pPos.Z).Magnitude
					local poolRad = 6.5
					if pool:IsA("BasePart") then
						poolRad = math.max(pool.Size.X, pool.Size.Z) * 0.5 + 1.0
					end
					if flatDist <= poolRad + margin + 16 then
						table.insert(hazards, {
							pos = pPos,
							radius = poolRad,
							weight = 4.2,
							curDist = flatDist,
							kind = "Acid",
						})
						if wantDodge and flatDist < (poolRad + margin * 0.85 + hysteresis) then
							inAoeThreat = true
							if highestUrgency < 4.2 then
								highestUrgency = 4.2
								primaryKind = "ACID POOL"
							end
						end
					end
				end
			end
		end

		-- 3) Gather nearby zombies & compute Threat-Weighted Predictive Kiting Targets
		type KiteThreat = {
			pos: Vector3,
			predPos: Vector3,
			reqDist: number,
			weight: number,
			curDist: number,
			isBoss: boolean,
		}
		local kiteThreats: { KiteThreat } = {}
		local zCount = 0
		local inKiteThreat = false
		local hasBossThreat = false
		local centroidSum = Vector3.zero
		local centroidWeight = 0

		local curGoalForKite = currentMissionGoal
		local kiteUserYielding = (not inAoeThreat) and (state.smartKiteYieldWasd ~= false) and isUserHoldingWasd()
		local baseKiteDist = math.clamp(tonumber(state.smartKiteDistance) or tonumber(state.autoKiteDistance) or 16, 8, 32)
		local bossExtra = math.clamp(tonumber(state.smartKiteBossMargin) or 8, 2, 16)

		-- Context-aware kiting radius: keep Evac / Hold-F responsive while full 360° kite dominates waves/bosses!
		local effKiteDist = baseKiteDist
		if curGoalForKite then
			if curGoalForKite.kind == "EVAC" then
				effKiteDist = math.min(baseKiteDist, 8.5)
			elseif isHoldingPromptNow then
				effKiteDist = 6.5
			elseif curGoalForKite.kind == "HOLD_ZONE" and (state.smartKiteOrbitMode or KITE_ORBIT_SMART) == KITE_ORBIT_TIGHT then
				effKiteDist = math.min(baseKiteDist, 14)
			end
		elseif isHoldingPromptNow then
			effKiteDist = 6.5
		end

		if (inAoeThreat or (wantSmartKite and not kiteUserYielding)) and ZombieRenderer and type(ZombieRenderer.targets) == "function" then
			pcall(ZombieRenderer.targets, dodgeZombiesBuf)
			zCount = #dodgeZombiesBuf
		end

		local usePredictive = state.smartKitePredictive ~= false
		local scanRadius = effKiteDist + bossExtra + 14
		if zCount > 0 then
			for i = 1, zCount do
				local z = dodgeZombiesBuf[i]
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local dy = math.abs(z.position.Y - footPos.Y)
					if dy <= 11 then
						local flatDist = Vector3.new(footPos.X - z.position.X, 0, footPos.Z - z.position.Z).Magnitude
						if flatDist <= scanRadius then
							local prevRec = kitePrevZombiePos[z]
							local vel = Vector3.zero
							if prevRec then
								local dtZ = now - prevRec.t
								if dtZ >= 0.01 and dtZ <= 0.35 then
									local rawV = Vector3.new(z.position.X - prevRec.pos.X, 0, z.position.Z - prevRec.pos.Z) / dtZ
									local spd = rawV.Magnitude
									if spd > 0.5 and spd < 50 then
										vel = rawV
									end
								end
								prevRec.pos = z.position
								prevRec.t = now
							else
								kitePrevZombiePos[z] = { pos = z.position, t = now }
							end

							local cfg = z.cfg
							local isBoss = type(cfg) == "table" and cfg.Boss == true
							local isSpecial = type(cfg) == "table" and (
								cfg.Special == true
								or cfg.Elite == true
								or (type(cfg.Scale) == "number" and cfg.Scale >= 1.25)
								or (type(cfg.Speed) == "number" and cfg.Speed >= 18)
							)
							local reqR = if isBoss
								then (effKiteDist + bossExtra)
								elseif isSpecial then (effKiteDist + 3.5)
								else effKiteDist
							local wVal = if isBoss then 4.6 elseif isSpecial then 2.8 else 1.9
							local predPos = if usePredictive then (z.position + vel * 0.35) else z.position
							local predDist = Vector3.new(footPos.X - predPos.X, 0, footPos.Z - predPos.Z).Magnitude
							local closestD = math.min(flatDist, predDist)

							table.insert(kiteThreats, {
								pos = z.position,
								predPos = predPos,
								reqDist = reqR,
								weight = wVal,
								curDist = closestD,
								isBoss = isBoss,
							})

							if wantSmartKite and not kiteUserYielding and closestD < (reqR + hysteresis) then
								inKiteThreat = true
								if isBoss then
									hasBossThreat = true
								end
								local cw = wVal / math.max(3.0, closestD)
								centroidSum += Vector3.new(predPos.X, 0, predPos.Z) * cw
								centroidWeight += cw
							end
						end
					end
				end
			end
		end

		-- PRIORITY 1 + 1.5 EXECUTION: 32-Direction 360° Smart Kiting v2 (Hidden Bounds + Anti-Corner + Arena Anchor + Unstick)
		if (wantDodge and inAoeThreat) or (wantSmartKite and inKiteThreat and not isBlinkCollectingNow) then
			dodgeFilterVer = syncRayFilter(dodgeRayParams, workspace.CurrentCamera, now, dodgeFilterVer)

			-- Step A: Full 360° 30-stud clearance scan (Real Walls + Low Obstacles + Hidden CanQuery=false Bounds + Cliffs!)
			local blockedSectors = 0
			local minClearance360 = 30
			for idx = 1, 32 do
				local dir = KITE_DIRS_32[idx]
				local clearance = measureDirClearance(chestPos, shinPos, dir, 30)
				kiteClearanceBuf[idx] = clearance
				if clearance < minClearance360 then
					minClearance360 = clearance
				end

				local stepNear = footPos + dir * math.min(5.0, clearance)
				local stepMid = footPos + dir * math.min(11.0, clearance)
				kiteStepNearBuf[idx] = stepNear
				kiteStepMidBuf[idx] = stepMid

				local fPen = 0
				local floor1 = workspace:Raycast(stepNear + Vector3.new(0, 3.2, 0), Vector3.new(0, -14, 0), dodgeRayParams)
				if not floor1 then
					fPen += 6200
				elseif floor1.Position.Y < (footPos.Y - 6.5) then
					fPen += 4600
				elseif floor1.Material == Enum.Material.Water then
					fPen += 1100
				else
					local floor2 = workspace:Raycast(stepMid + Vector3.new(0, 3.2, 0), Vector3.new(0, -16, 0), dodgeRayParams)
					if not floor2 then
						fPen += 2200
					elseif floor2.Position.Y < (footPos.Y - 7.5) then
						fPen += 1800
					end
				end
				kiteFloorPenaltyBuf[idx] = fPen
				if clearance < 9.0 or fPen >= 3500 then
					blockedSectors += 1
				end
			end

			-- Step A2: Wide ±45° Openness Ring (spots 90° map corners & dead-end alcoves from 25+ studs away!)
			local widestIdx = 1
			local widestOpen = -1
			for idx = 1, 32 do
				local openSum = 0
				for off = -4, 4 do
					local nIdx = ((idx - 1 + off) % 32) + 1
					local nClr = if kiteFloorPenaltyBuf[nIdx] >= 3500 then 0 else kiteClearanceBuf[nIdx]
					-- Weight center rays slightly higher than edges of the ±45° cone
					local w = if math.abs(off) <= 1 then 1.3 else 0.85
					openSum += nClr * w
				end
				local avgOpen = openSum / 9.0
				kiteAvgOpenBuf[idx] = avgOpen
				if avgOpen > widestOpen and kiteFloorPenaltyBuf[idx] < 3500 and kiteClearanceBuf[idx] >= 6.0 then
					widestOpen = avgOpen
					widestIdx = idx
				end
			end

			local cornerTrapRatio = blockedSectors / 32 -- >= 0.42 means against wall or inside corner!
			local nearWallOrCorner = (cornerTrapRatio >= 0.38) or (minClearance360 < 7.5)
			local isCornered = cornerTrapRatio >= 0.48

			-- Determine Arena Center Anchor (active objective or PlayerSpawns center)
			local anchorPos: Vector3? = if curGoalForKite then curGoalForKite.pos else cachedArenaCenter
			local toAnchorUnit: Vector3? = nil
			local anchorDist = 0
			if anchorPos then
				local flatA = Vector3.new(anchorPos.X - footPos.X, 0, anchorPos.Z - footPos.Z)
				anchorDist = flatA.Magnitude
				if anchorDist > 3.0 then
					toAnchorUnit = flatA / anchorDist
				end
			end

			-- Step A3: Real-Time Anti-Stuck Detector while Dodging/Kiting (catches corner/prop snags in 0.45s!)
			if not kiteStuckRefPos then
				kiteStuckRefPos = footPos
				kiteStuckRefAt = now
				kiteStuckTicks = 0
			elseif (now - kiteStuckRefAt) >= 0.45 then
				local movedFlat = Vector3.new(footPos.X - kiteStuckRefPos.X, 0, footPos.Z - kiteStuckRefPos.Z).Magnitude
				kiteStuckRefPos = footPos
				kiteStuckRefAt = now
				if movedFlat < 2.3 then
					kiteStuckTicks += 1
					-- Immediate Auto-Jump over curbs/crates/props when stuck!
					if (now - lastKiteJumpAt > 0.7) and hum.FloorMaterial ~= Enum.Material.Air then
						lastKiteJumpAt = now
						hum.Jump = true
					end
					-- Shove nearby zombies with Knife to blast open a corner exit!
					if wb.slash and (now - wb.lastMelee > 0.4) then
						for _, kt in ipairs(kiteThreats) do
							if kt.curDist <= 7.5 then
								wb.lastMelee = now
								pcall(wb.slash)
								break
							end
						end
					end
					-- Activate Corner Breakout mode (locks onto widest open lane toward center for 1.6s!)
					kiteBreakoutUntil = now + 1.6
					kiteBreakoutDir = KITE_DIRS_32[widestIdx]

					-- Hard Deadlock Failsafe: stuck >= 1.35s straight while pinned & threatened -> safe unstick step to open ground!
					if kiteStuckTicks >= 3 and state.smartKiteAntiStuckBlink ~= false and (now - lastUnstickBlinkAt >= 4.5) then
						local bestSpot: Vector3? = nil
						local bestSpotScore = -math.huge
						for idx = 1, 32 do
							local dir = KITE_DIRS_32[idx]
							local clr = kiteClearanceBuf[idx]
							if clr >= 14 and kiteFloorPenaltyBuf[idx] < 3000 then
								for _, tryDist in ipairs({ 24, 18, 13 }) do
									if clr >= tryDist + 1.5 then
										local cand = footPos + dir * tryDist
										local fl = workspace:Raycast(cand + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), dodgeRayParams)
										if fl and fl.Material ~= Enum.Material.Water and math.abs(fl.Position.Y - footPos.Y) <= 5.5 then
											local inHaz = false
											for _, h in ipairs(hazards) do
												if Vector3.new(cand.X - h.pos.X, 0, cand.Z - h.pos.Z).Magnitude < (h.radius + margin) then
													inHaz = true
													break
												end
											end
											if not inHaz then
												local minZ = 999
												for _, kt in ipairs(kiteThreats) do
													local zd = Vector3.new(cand.X - kt.pos.X, 0, cand.Z - kt.pos.Z).Magnitude
													if zd < minZ then
														minZ = zd
													end
												end
												local sc = math.min(minZ, 30) * 8 + kiteAvgOpenBuf[idx] * 4
												if toAnchorUnit then
													sc += dir:Dot(toAnchorUnit) * 45
												end
												if sc > bestSpotScore then
													bestSpotScore = sc
													bestSpot = Vector3.new(cand.X, fl.Position.Y + 3.1, cand.Z)
												end
											end
										end
									end
								end
							end
						end
						if bestSpot and hrp.Parent then
							lastUnstickBlinkAt = now
							kiteStuckTicks = 0
							kiteBreakoutUntil = now + 1.2
							local lookFlat = hrp.CFrame.LookVector
							pcall(function()
								hrp.AssemblyLinearVelocity = Vector3.zero
								hrp.CFrame = CFrame.lookAt(bestSpot, bestSpot + Vector3.new(lookFlat.X, 0, lookFlat.Z))
							end)
							isDodgingNow = true
							V36.isKitingNow = true
							activeDodgeReason = "UNSTICK ESCAPE!"
							return
						end
					end
				else
					kiteStuckTicks = 0
				end
			end

			local inBreakout = now < kiteBreakoutUntil

			-- Step B: Compute Inward-Biased Orbital Direction (NEVER curves into map perimeter or corners!)
			local orbitTargetDir: Vector3? = nil
			local kiteStyle = state.smartKiteOrbitMode or KITE_ORBIT_SMART
			local useAntiCorner = state.smartKiteAntiCorner ~= false
			if inBreakout and kiteBreakoutDir then
				-- Breakout: strongly commit to the widest open direction + arena center!
				local bVec = kiteBreakoutDir
				if toAnchorUnit then
					local comb = bVec * 0.65 + toAnchorUnit * 0.35
					if comb.Magnitude > 0.05 then
						bVec = comb.Unit
					end
				end
				orbitTargetDir = bVec
			elseif centroidWeight > 0 then
				local centroid = centroidSum / centroidWeight
				local away = Vector3.new(footPos.X - centroid.X, 0, footPos.Z - centroid.Z)
				local awayUnit = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
				if kiteStyle == KITE_ORBIT_RETREAT then
					orbitTargetDir = awayUnit
				else
					local tanCW = Vector3.new(-awayUnit.Z, 0, awayUnit.X)
					local tanCCW = -tanCW

					-- Pick orbit direction (CW vs CCW) that has MORE 30-stud open space AND curves toward Arena Center!
					if useAntiCorner and (now - kiteLastOrbitFlip >= 1.5) then
						local cwScore = 0
						local ccwScore = 0
						local cwCnt = 0
						local ccwCnt = 0
						for idx = 1, 32 do
							local dVec = KITE_DIRS_32[idx]
							local openVal = if kiteFloorPenaltyBuf[idx] >= 3500 then 0 else kiteAvgOpenBuf[idx]
							if dVec:Dot(tanCW) > 0.65 then
								cwScore += openVal
								cwCnt += 1
							elseif dVec:Dot(tanCCW) > 0.65 then
								ccwScore += openVal
								ccwCnt += 1
							end
						end
						local avgCW = if cwCnt > 0 then (cwScore / cwCnt) else 15
						local avgCCW = if ccwCnt > 0 then (ccwScore / ccwCnt) else 15
						if toAnchorUnit then
							avgCW += tanCW:Dot(toAnchorUnit) * 6.5
							avgCCW += tanCCW:Dot(toAnchorUnit) * 6.5
						end
						local curScore = if kiteOrbitSign >= 0 then avgCW else avgCCW
						local altScore = if kiteOrbitSign >= 0 then avgCCW else avgCW
						if curScore < 13.5 and altScore > (curScore + 4.5) then
							kiteOrbitSign = -kiteOrbitSign
							kiteLastOrbitFlip = now
						end
					end

					local chosenTan = if kiteOrbitSign >= 0 then tanCW else tanCCW
					-- Near walls/corners: shift away from pure outward retreat and steer tangentially + inward!
					local awayW = if nearWallOrCorner then 0.25 else 0.55
					local tanW = if nearWallOrCorner then 0.90 else 0.85
					local blend = awayUnit * awayW + chosenTan * tanW
					if toAnchorUnit and (nearWallOrCorner or anchorDist > 42) then
						local centerPull = if isCornered then 0.85 elseif nearWallOrCorner then 0.50 else 0.30
						blend += toAnchorUnit * centerPull
					end
					orbitTargetDir = if blend.Magnitude > 0.05 then blend.Unit else chosenTan
				end
			end

			-- Step C: Evaluate all 32 directions with Anti-Corner + Dynamic Corner-Breakout Cost Function
			local bestDir = KITE_DIRS_32[widestIdx]
			local bestCost = math.huge
			-- When trapped in a corner or breaking out, relax zombie-proximity penalty on WIDE OPEN exit lanes
			-- so the character slices cleanly around the thinnest zombie flank instead of freezing in a corner!
			local enemyScaleOnOpen = if inBreakout then 0.32 elseif isCornered then 0.45 elseif nearWallOrCorner then 0.72 else 1.0

			for idx = 1, 32 do
				local dir = KITE_DIRS_32[idx]
				local clearance = kiteClearanceBuf[idx]
				local avgOpen = kiteAvgOpenBuf[idx]
				local stepNear = kiteStepNearBuf[idx]
				local stepMid = kiteStepMidBuf[idx]
				local cost = kiteFloorPenaltyBuf[idx]

				-- 1) Hard Wall & Hidden-Bounds Clearance Penalty (30-stud early warning!)
				if clearance < 3.0 then
					cost += 9500
				elseif clearance < 10.0 then
					cost += (10.0 - clearance) * 95
				elseif clearance < 20.0 then
					cost += (20.0 - clearance) * 18
				end

				-- 2) Wide ±45° Anti-Corner Open-Space Score (heavily penalizes corners & dead-end pockets!)
				if useAntiCorner then
					if avgOpen < 10.0 then
						cost += (10.0 - avgOpen) * 120 + 450
					elseif avgOpen < 20.0 then
						cost += (20.0 - avgOpen) * 32
					else
						cost -= (avgOpen - 20.0) * 8
					end
				end

				-- 3) AoE Danger / Acid / Bomb Avoidance (always full weight — NEVER step into lethal AoE!)
				for _, h in ipairs(hazards) do
					local d1 = Vector3.new(stepNear.X - h.pos.X, 0, stepNear.Z - h.pos.Z).Magnitude
					local d2 = Vector3.new(stepMid.X - h.pos.X, 0, stepMid.Z - h.pos.Z).Magnitude
					local needR = h.radius + margin
					if d1 < needR then
						cost += h.weight * ((needR - d1) * 26 + 45)
					end
					if d2 < needR then
						cost += h.weight * ((needR - d2) * 18 + 22)
					end
					cost -= h.weight * ((d2 - h.curDist) * 12)
				end

				-- 4) Threat-Weighted Enemy & Predictive Position Repulsion (dynamically relaxed on wide-open corner exits!)
				local eScale = if avgOpen >= 14.0 then enemyScaleOnOpen else 1.0
				for _, kt in ipairs(kiteThreats) do
					local d1 = Vector3.new(stepNear.X - kt.predPos.X, 0, stepNear.Z - kt.predPos.Z).Magnitude
					local d2 = Vector3.new(stepMid.X - kt.predPos.X, 0, stepMid.Z - kt.predPos.Z).Magnitude
					local dNow1 = Vector3.new(stepNear.X - kt.pos.X, 0, stepNear.Z - kt.pos.Z).Magnitude
					local minD1 = math.min(d1, dNow1)
					local wEff = kt.weight * eScale
					if minD1 < kt.reqDist then
						cost += wEff * ((kt.reqDist - minD1) * 15 + 20)
					end
					if d2 < kt.reqDist then
						cost += wEff * ((kt.reqDist - d2) * 10 + 10)
					end
					cost -= wEff * ((d2 - kt.curDist) * 7.5)
				end

				-- 5) Orbital / Breakout Tangent Guidance
				if orbitTargetDir and not inAoeThreat then
					cost += (1 - dir:Dot(orbitTargetDir)) * (if inBreakout then 68 else 42)
				end

				-- 6) Arena-Center Anchor & Objective Tether (keeps you looping inside open arena instead of drifting to corners!)
				if not inAoeThreat then
					if curGoalForKite and curGoalForKite.kind == "EVAC" then
						local toObj = Vector3.new(curGoalForKite.pos.X - footPos.X, 0, curGoalForKite.pos.Z - footPos.Z)
						if toObj.Magnitude > 4 then
							cost += (1 - dir:Dot(toObj.Unit)) * 60
						end
					elseif curGoalForKite and curGoalForKite.kind == "HOLD_ZONE" then
						local toObj = Vector3.new(curGoalForKite.pos.X - footPos.X, 0, curGoalForKite.pos.Z - footPos.Z)
						local objD = toObj.Magnitude
						local tetherR = if kiteStyle == KITE_ORBIT_TIGHT then 18 else 28
						if objD > tetherR then
							cost += (1 - dir:Dot(toObj.Unit)) * math.min(110, (objD - tetherR) * 6.0)
						end
					elseif toAnchorUnit and (isCornered or nearWallOrCorner or anchorDist > 42) then
						local pullStrength = if inBreakout or isCornered then 85 elseif nearWallOrCorner then 48 else math.min(55, (anchorDist - 42) * 1.6)
						cost += (1 - dir:Dot(toAnchorUnit)) * pullStrength
					end
				end

				-- 7) Smooth Directional Continuity (weaker when breaking out of a corner so it pivots cleanly!)
				local refDir = kiteSmoothedDir or activeDodgeDir
				if refDir and not inBreakout then
					cost -= dir:Dot(refDir) * (if isCornered then 10 else 24)
				end

				if cost < bestCost then
					bestCost = cost
					bestDir = dir
				end
			end

			-- Smoothly blend direction vector (snappier when escaping a corner or AoE!)
			local moveDir = bestDir
			if kiteSmoothedDir and not inAoeThreat and not inBreakout then
				local blendAlpha = math.clamp((dt or 0.016) * (if nearWallOrCorner then 20 else 14), 0.25, 0.80)
				local lerped = kiteSmoothedDir:Lerp(bestDir, blendAlpha)
				if lerped.Magnitude > 0.05 then
					moveDir = lerped.Unit
				end
			end
			kiteSmoothedDir = moveDir

			-- Auto-jump over low shin-level obstacles while kiting too!
			if (now - lastKiteJumpAt > 0.85) and hum.FloorMaterial ~= Enum.Material.Air then
				local shinBlock = workspace:Raycast(footPos + Vector3.new(0, 1.0, 0), moveDir * 3.6, dodgeRayParams)
				if shinBlock then
					local headClear = workspace:Raycast(footPos + Vector3.new(0, 4.3, 0), moveDir * 4.5, dodgeRayParams)
					if not headClear then
						lastKiteJumpAt = now
						hum.Jump = true
					end
				end
			end

			isDodgingNow = true
			V36.isKitingNow = not inAoeThreat
			activeDodgeDir = moveDir
			if inAoeThreat then
				activeDodgeReason = if primaryKind ~= "" then primaryKind else "HAZARD"
			elseif inBreakout then
				activeDodgeReason = "CORNER BREAKOUT!"
			else
				activeDodgeReason = string.format(
					"KITE 360° (%s • %d)",
					if hasBossThreat then "BOSS" elseif isCornered then "ESCAPE" elseif kiteOrbitSign >= 0 then "CW" else "CCW",
					#kiteThreats
				)
			end
			isWalkingToGoalNow = false
			activeWalkDir = nil
			hum:Move(moveDir, false)
			return
		end

		isDodgingNow = false
		V36.isKitingNow = false
		activeDodgeDir = nil
		activeDodgeReason = ""
		kiteSmoothedDir = nil
		kiteStuckRefPos = nil
		kiteStuckTicks = 0

		-- PRIORITY 2 EXECUTION: Stand still while completing a Hold-F ProximityPrompt or Blink-Collecting
		if isBlinkCollectingNow then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			activeNavStatus = "BLINK COLLECT: " .. (if activeBlinkLabel ~= "" then activeBlinkLabel else "BOX")
			return
		end
		if isHoldingPromptNow then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			activeNavStatus = "HOLDING [F]: " .. (if holdingPromptLabel ~= "" then holdingPromptLabel else "OBJECTIVE")
			if not isUserHoldingWasd() then
				hum:Move(Vector3.zero, false)
			end
			return
		end

		-- PRIORITY 3 EXECUTION: Auto-Walk to Mission Objective (Hybrid Route + Pathfinding + 16-Dir Hazard-Safe)
		local goal = currentMissionGoal
		if not wantWalk or not goal then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			atObjectiveSig = ""
			activeNavStatus = if lp:GetAttribute("Extracted") == true then "EXTRACTED!" elseif wantWalk then "READY / AT ZONE" else "OFF"
			return
		end

		if state.autoWalkYieldWasd ~= false and isUserHoldingWasd() then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			activeNavStatus = "MANUAL WASD"
			return
		end

		local flatToGoal = Vector3.new(goal.pos.X - footPos.X, 0, goal.pos.Z - footPos.Z)
		local goalFlatDist = flatToGoal.Magnitude
		local goalVertDist = math.abs(goal.pos.Y - footPos.Y)

		local wantDir: Vector3? = nil
		local shouldJump = false

		if goal.kind == "FUSE_BACKOFF" and goal.backoffDist then
			atObjectiveSig = ""
			if goalFlatDist < goal.backoffDist then
				wantDir = if goalFlatDist > 0.1 then (-flatToGoal.Unit) else Vector3.new(1, 0, 0)
				activeNavStatus = string.format("BACKOFF C4 [%dm]", math.floor(goalFlatDist))
			else
				isWalkingToGoalNow = false
				activeWalkDir = nil
				activeNavStatus = "DEFENDING CHARGE"
				return
			end
		elseif goalFlatDist <= goal.stopDist and goalVertDist <= 7.0 then
			-- Smart Arrival Nudge: if game hasn't advanced an arrival/zone objective after 0.85s,
			-- gently step across the exact objective center so server trigger zones always fire!
			local needsTriggerNudge = (goal.kind == "OBJECTIVE" or goal.kind == "EVAC" or goal.kind == "HOLD_ZONE")
			if needsTriggerNudge then
				local sig = string.format("%s|%.0f,%.0f,%.0f", goal.kind, goal.pos.X, goal.pos.Y, goal.pos.Z)
				if atObjectiveSig ~= sig then
					atObjectiveSig = sig
					atObjectiveSince = now
				end
				if (now - atObjectiveSince) >= 0.85 then
					local stepAng = math.floor((now - atObjectiveSince) / 0.65) * 1.5707963
					local nudgePos = if goalFlatDist > 1.2
						then goal.pos
						else (goal.pos + Vector3.new(math.cos(stepAng) * 2.4, 0, math.sin(stepAng) * 2.4))
					local toNudge = Vector3.new(nudgePos.X - footPos.X, 0, nudgePos.Z - footPos.Z)
					if toNudge.Magnitude > 0.15 then
						wantDir = toNudge.Unit
						activeNavStatus = "NUDGE TRIGGER: " .. goal.label
					else
						isWalkingToGoalNow = false
						activeWalkDir = nil
						activeNavStatus = "AT OBJECTIVE: " .. goal.label
						return
					end
				else
					isWalkingToGoalNow = false
					activeWalkDir = nil
					activeNavStatus = "AT OBJECTIVE: " .. goal.label
					hum:Move(Vector3.zero, false)
					return
				end
			else
				atObjectiveSig = ""
				isWalkingToGoalNow = false
				activeWalkDir = nil
				activeNavStatus = "AT OBJECTIVE: " .. goal.label
				hum:Move(Vector3.zero, false)
				return
			end
		else
			atObjectiveSig = ""
			-- Choose active steer target: Pathfinding waypoint -> Route lookahead -> Direct goal
			local steerTarget = activeRouteWaypoint or goal.pos
			if #activePathWaypoints >= activePathIdx then
				while activePathIdx <= #activePathWaypoints do
					local wp = activePathWaypoints[activePathIdx]
					local wpFlat = Vector3.new(wp.Position.X - footPos.X, 0, wp.Position.Z - footPos.Z).Magnitude
					if wpFlat < 4.5 and activePathIdx < #activePathWaypoints then
						activePathIdx += 1
					else
						steerTarget = wp.Position
						if wp.Action == Enum.PathWaypointAction.Jump then
							shouldJump = true
						end
						break
					end
				end
			end

			local toSteer = Vector3.new(steerTarget.X - footPos.X, 0, steerTarget.Z - footPos.Z)
			if toSteer.Magnitude > 0.1 then
				wantDir = toSteer.Unit
			end
			activeNavStatus = string.format("%s [%dm]", goal.label, math.floor(goalFlatDist))
		end

		if not wantDir then
			isWalkingToGoalNow = false
			activeWalkDir = nil
			return
		end

		dodgeFilterVer = syncRayFilter(dodgeRayParams, workspace.CurrentCamera, now, dodgeFilterVer)
		local bestWalkDir = wantDir
		local bestWalkCost = math.huge

		for _, dir in ipairs(DODGE_DIRS) do
			local clearance = measureDirClearance(chestPos, shinPos, dir, 12)
			local cost = (1 - dir:Dot(wantDir)) * 95

			if clearance < 2.2 then
				cost += 5500
			elseif clearance < 6.5 then
				cost += (6.5 - clearance) * 45
			end

			local stepPt = footPos + dir * math.min(5.0, clearance)
			local wfHit = workspace:Raycast(stepPt + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), dodgeRayParams)
			if not wfHit or (wfHit.Position.Y < footPos.Y - 6.5) then
				cost += 4000
			end

			-- Walk AROUND active acid pools / blasts instead of stepping into them
			for _, h in ipairs(hazards) do
				if h.kind ~= "Zombie" then
					local dh = Vector3.new(stepPt.X - h.pos.X, 0, stepPt.Z - h.pos.Z).Magnitude
					local avoidR = h.radius + margin * 0.75
					if dh < avoidR then
						cost += h.weight * ((avoidR - dh) * 16 + 35)
					end
				end
			end

			if activeWalkDir then
				cost -= dir:Dot(activeWalkDir) * 14
			end

			if cost < bestWalkCost then
				bestWalkCost = cost
				bestWalkDir = dir
			end
		end

		-- Auto-Jump over low obstacles / stairs / curbs when blocked at shin height or path asks for jump
		if not shouldJump and (now - lastAutoJumpTime > 0.9) then
			local shinHit = workspace:Raycast(footPos + Vector3.new(0, 1.0, 0), bestWalkDir * 3.8, dodgeRayParams)
			if shinHit then
				local headHit = workspace:Raycast(footPos + Vector3.new(0, 4.2, 0), bestWalkDir * 4.5, dodgeRayParams)
				if not headHit then
					shouldJump = true
				end
			end
		end

		if shouldJump and (now - lastAutoJumpTime > 0.65) and hum.FloorMaterial ~= Enum.Material.Air then
			lastAutoJumpTime = now
			hum.Jump = true
		end

		isWalkingToGoalNow = true
		activeWalkDir = bestWalkDir
		hum:Move(bestWalkDir, false)
	end)
	end)()

	-- ============================================================
	--  ENGINE B: Zero-Lag Combat (Closest 360° Aimbot + Auto-Fire + Instant Auto-Reload)
	--  Runs at Camera priority (200) — right BEFORE ZY_Frame (201)
	-- ============================================================
	local aimbotAutoFiring = false

	maid:BindRenderStep("NewsoyesZDayCombat", Enum.RenderPriority.Camera.Value, function(dt: number)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end

		local now = os.clock()
		local canCombat = CameraController ~= nil
			and not CameraController.lobby
			and not CameraController.free
			and not CameraController.picking
			and WeaponController ~= nil
			and not WeaponController.blocked
			and not (lp:GetAttribute("Downed") == true)
			and not (lp:GetAttribute("Floored") == true)

		local effAimbot = state.aimbotEnabled or state.autoFarmMaster
		local effAutoFire = state.autoFire or state.autoFarmMaster
		local effAutoReload = state.autoReload or state.autoFarmMaster

		if canCombat and effAutoReload then
			checkAndTriggerAutoReload(now)
		end
		if canCombat and (state.autoSwitchWeapon or state.autoFarmMaster) then
			checkAndAutoSwitchWeapon(now)
		end
		if canCombat and state.smartQuestLoadout then
			V36.checkAndSwitchQuestPistolInMission(now)
		end

		local zombiesCount = 0
		local needTargets = effAimbot or effAutoFire or state.autoMelee or state.autoFarmMaster
		if needTargets and canCombat and ZombieRenderer and type(ZombieRenderer.targets) == "function" then
			pcall(ZombieRenderer.targets, combatTargetsBuf)
			zombiesCount = #combatTargetsBuf
		else
			table.clear(combatTargetsBuf)
		end

		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local myPos = if myHrp then myHrp.Position else cam.CFrame.Position
		local aimOrigin = (CameraController and CameraController.aimCFrame and CameraController.aimCFrame.Position) or cam.CFrame.Position

		if canCombat and zombiesCount > 0 and (state.autoMelee or state.autoFarmMaster) then
			checkAndTriggerAutoMelee(now, myPos, combatTargetsBuf, zombiesCount)
		end

		local bestTarget: any = nil
		local bestTargetPos: Vector3? = nil
		local bestTargetInFov = false

		local maxRange = math.clamp(tonumber(state.aimbotMaxRange) or 250, 40, 600)
		local aimKeyActive = effAimbot and (state.autoFarmMaster or isAimbotKeyActive())
		local effPriority = if state.autoFarmMaster then "Closest" else state.aimbotPriority
		local use360Closest = (effPriority == "Closest") and (state.autoFarmMaster or state.aimbotClosest360 ~= false) and aimKeyActive

		if (effAimbot or effAutoFire) and canCombat and zombiesCount > 0 then
			table.clear(combatCandidatesBuf)
			for i = 1, zombiesCount do
				local z = combatTargetsBuf[i]
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local playerDist = (z.position - myPos).Magnitude
					if playerDist <= maxRange then
						local aimPos = getAimWorldPos(z)
						local scr, onScreen = cam:WorldToViewportPoint(aimPos)
						local screenDist = if onScreen and scr.Z > 0
							then (Vector2.new(scr.X, scr.Y) - center).Magnitude
							else math.huge
						local inFov = onScreen and scr.Z > 0 and screenDist <= state.aimbotFov

						if use360Closest or inFov then
							local score: number
							if effPriority == "Closest" then
								score = playerDist
							elseif effPriority == "Boss First" then
								local isBoss = z.cfg and z.cfg.Boss == true
								score = (if isBoss then 0 else 10000) + playerDist
							else
								score = screenDist
							end
							table.insert(combatCandidatesBuf, {
								z = z,
								aimPos = aimPos,
								score = score,
								inFov = inFov,
							})
						end
					end
				end
			end

			local candCount = #combatCandidatesBuf
			if candCount > 1 then
				table.sort(combatCandidatesBuf, function(a, b)
					return a.score < b.score
				end)
			end
			if candCount > 0 then
				if state.aimbotWallCheck then
					wallFilterVer = syncRayFilter(wallRayParams, cam, now, wallFilterVer)
				end
				local maxChecks = math.min(candCount, 24)
				for ci = 1, maxChecks do
					local cand = combatCandidatesBuf[ci]
					if isVisibleFromCamera(aimOrigin, cand.aimPos) then
						bestTarget = cand.z
						bestTargetPos = cand.aimPos
						bestTargetInFov = cand.inFov
						break
					end
				end
			end
		end

		local lockedThisFrame = false
		local aimedEnoughToFire = false

		if aimKeyActive and bestTarget and bestTargetPos and canCombat and CameraController then
			lockedThisFrame = true
			local targetName = (bestTarget.cfg and bestTarget.cfg.Name) or "Zombie"
			local lockDist = math.floor((bestTarget.position - myPos).Magnitude)
			overlay.SetAimbotLock(true, string.format("%s [%dm]", targetName, lockDist))

			local toFromEye = bestTargetPos - aimOrigin
			local toFromCam = bestTargetPos - cam.CFrame.Position
			local useCamParallax = (CameraController.third or 0) > 0.05
				and toFromCam.Magnitude > 4.0
				and toFromEye.Magnitude > 0.1
				and toFromEye.Unit:Dot(cam.CFrame.LookVector) > 0.35

			local rawVec = if useCamParallax then toFromCam else toFromEye
			local dir = if rawVec.Magnitude > 0.05 then rawVec.Unit else cam.CFrame.LookVector
			local targetYaw = math.atan2(-dir.X, -dir.Z)
			local targetPitch = math.asin(math.clamp(dir.Y, -0.985, 0.985))

			if state.aimbotMode == "Instant Lock" then
				pcall(CameraController.face, dir, targetPitch)
				aimedEnoughToFire = true
			else
				local ok, curYaw, curPitch = pcall(CameraController.angles)
				if ok and type(curYaw) == "number" and type(curPitch) == "number" then
					local alpha = math.clamp(dt * (state.aimbotSmooth * 2.4), 0.05, 1)
					local newYaw = lerpAngle(curYaw, targetYaw, alpha)
					local newPitch = curPitch + (targetPitch - curPitch) * alpha
					local newDir = Vector3.new(
						-math.sin(newYaw) * math.cos(newPitch),
						math.sin(newPitch),
						-math.cos(newYaw) * math.cos(newPitch)
					)
					pcall(CameraController.face, newDir, newPitch)
					aimedEnoughToFire = newDir:Dot(dir) >= 0.965
				else
					pcall(CameraController.face, dir, targetPitch)
					aimedEnoughToFire = true
				end
			end
		end

		if not lockedThisFrame then
			overlay.SetAimbotLock(false)
		end

		if effAutoFire and WeaponController then
			local shouldFire = canCombat and bestTarget ~= nil and (
				(lockedThisFrame and aimedEnoughToFire)
				or (not lockedThisFrame and bestTargetInFov)
			)
			if shouldFire then
				WeaponController.autoFire = true
				aimbotAutoFiring = true
			elseif aimbotAutoFiring then
				WeaponController.autoFire = false
				aimbotAutoFiring = false
			end
		elseif aimbotAutoFiring and WeaponController then
			WeaponController.autoFire = false
			aimbotAutoFiring = false
		end
	end)

	-- ============================================================
	--  ENGINE C: ESP & Visual Overlays (RenderStepped — after ZY_Frame)
	-- ============================================================
	maid:Connect(RunService.RenderStepped, function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end

		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
		local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local myPos = if myHrp then myHrp.Position else cam.CFrame.Position
		local now = os.clock()

		if fovCircle then
			local effAimVis = state.aimbotEnabled or state.autoFarmMaster
			local effPrioVis = if state.autoFarmMaster then "Closest" else state.aimbotPriority
			local hideFor360 = effAimVis and effPrioVis == "Closest" and (state.autoFarmMaster or state.aimbotClosest360 ~= false)
			fovCircle.Position = center
			fovCircle.Radius = state.aimbotFov
			fovCircle.Visible = state.aimbotShowFov and (effAimVis or state.autoFire) and not hideFor360
		end

		-- Dodge / Smart Kiting 360° HUD & Auto-Mission Navigation visual indicator
		local showDodgeHud = (state.autoDodge or state.smartKiteEnabled or state.autoDodgeZombies or state.autoFarmMaster) and state.autoDodgeVisual and isDodgingNow and activeDodgeDir and myHrp
		if showDodgeHud and myHrp and activeDodgeDir then
			local from3d = myHrp.Position - Vector3.new(0, 2.2, 0)
			local to3d = from3d + activeDodgeDir * 9
			local p1, on1 = cam:WorldToViewportPoint(from3d)
			local p2, on2 = cam:WorldToViewportPoint(to3d)
			if dodgeLine then
				if on1 and on2 and p1.Z > 0 and p2.Z > 0 then
					dodgeLine.From = Vector2.new(p1.X, p1.Y)
					dodgeLine.To = Vector2.new(p2.X, p2.Y)
					dodgeLine.Color = if activeDodgeReason == "SAFE ZONE"
						then Color3.fromRGB(52, 211, 153)
						elseif V36.isKitingNow then Color3.fromRGB(56, 189, 248)
						else Color3.fromRGB(255, 165, 50)
					dodgeLine.Visible = true
				else
					dodgeLine.Visible = false
				end
			end
			if dodgeAlertText then
				dodgeAlertText.Text = if V36.isKitingNow
					then ("🌀 SMART " .. (if activeDodgeReason ~= "" then activeDodgeReason else "KITE 360°"))
					else ("⚡ AUTO-DODGE: " .. (if activeDodgeReason ~= "" then activeDodgeReason else "EVADING"))
				dodgeAlertText.Color = if activeDodgeReason == "SAFE ZONE"
					then Color3.fromRGB(52, 211, 153)
					elseif V36.isKitingNow then Color3.fromRGB(56, 189, 248)
					else Color3.fromRGB(255, 206, 68)
				dodgeAlertText.Position = Vector2.new(center.X, vp.Y * 0.72)
				dodgeAlertText.Visible = true
			end
		else
			if dodgeLine then dodgeLine.Visible = false end
			if dodgeAlertText then dodgeAlertText.Visible = false end
		end

		local showNavHud = isMissions and state.autoWalkVisual and (state.autoMissionWalk or state.autoFarmMaster or isHoldingPromptNow) and not showDodgeHud and myHrp
		if showNavHud and myHrp and (isHoldingPromptNow or (isWalkingToGoalNow and activeWalkDir)) then
			if navLine then
				local targetWp3d = activeRouteWaypoint or (currentMissionGoal and currentMissionGoal.pos)
				if isWalkingToGoalNow and activeWalkDir and targetWp3d then
					local from3d = myHrp.Position - Vector3.new(0, 2.0, 0)
					local to3d = from3d + activeWalkDir * 9
					local p1, on1 = cam:WorldToViewportPoint(from3d)
					local p2, on2 = cam:WorldToViewportPoint(to3d)
					if on1 and on2 and p1.Z > 0 and p2.Z > 0 then
						navLine.From = Vector2.new(p1.X, p1.Y)
						navLine.To = Vector2.new(p2.X, p2.Y)
						navLine.Visible = true
					else
						navLine.Visible = false
					end
				else
					navLine.Visible = false
				end
			end
			if navAlertText then
				navAlertText.Text = if isHoldingPromptNow
					then ("⚡ " .. activeNavStatus)
					else ("🧭 AUTO-MISSION: " .. activeNavStatus)
				navAlertText.Color = if isHoldingPromptNow then Color3.fromRGB(255, 206, 68) else Color3.fromRGB(52, 211, 153)
				navAlertText.Position = Vector2.new(center.X, vp.Y * 0.76)
				navAlertText.Visible = true
			end
		else
			if navLine then navLine.Visible = false end
			if navAlertText then navAlertText.Visible = false end
		end

		-- 1) Zombie ESP
		local zombiesCount = 0
		if state.zombieEsp and ZombieRenderer and type(ZombieRenderer.targets) == "function" then
			pcall(ZombieRenderer.targets, zombieTargetsBuf)
			zombiesCount = #zombieTargetsBuf
		else
			table.clear(zombieTargetsBuf)
		end

		local usedZ = 0
		if state.zombieEsp and zombiesCount > 0 then
			for i = 1, zombiesCount do
				if usedZ >= MAX_ESP_SLOTS then
					break
				end
				local z = zombieTargetsBuf[i]
				if z and not z.thrall and typeof(z.position) == "Vector3" then
					local dist = (z.position - myPos).Magnitude
					if dist <= state.espMaxDistance then
						local scale = (z.cfg and z.cfg.Scale) or 1
						local mid3d = z.position + Vector3.new(0, 2.2 * scale, 0)
						local scr, onScreen = cam:WorldToViewportPoint(mid3d)
						if onScreen and scr.Z > 0 then
							usedZ += 1
							local slot = zombiePool[usedZ]
							if not slot then
								slot = {
									box = maid:AddDrawing("Square", { Thickness = 1.5, Filled = false, Transparency = 1, Visible = false }),
									text = maid:AddDrawing("Text", { Size = 13, Center = true, Outline = true, Visible = false }),
									tracer = maid:AddDrawing("Line", { Thickness = 1.2, Transparency = 0.75, Visible = false }),
								}
								zombiePool[usedZ] = slot
							end

							local topP = cam:WorldToViewportPoint(z.position + Vector3.new(0, 4.2 * scale, 0))
							local botP = cam:WorldToViewportPoint(z.position)
							local h = math.clamp(math.abs(botP.Y - topP.Y), 14, 240)
							local w = h * 0.58
							local isBoss = z.cfg and z.cfg.Boss == true
							local col = if isBoss and state.bossHighlight
								then Color3.fromRGB(255, 206, 68)
								else Color3.fromRGB(255, 76, 76)

							if slot.box then
								slot.box.Color = col
								slot.box.Thickness = if isBoss then 2.4 else 1.5
								slot.box.Size = Vector2.new(w, h)
								slot.box.Position = Vector2.new(scr.X - w / 2, scr.Y - h / 2)
								slot.box.Visible = true
							end
							if slot.text then
								slot.text.Color = col
								local nameStr = (z.cfg and z.cfg.Name) or "Zombie"
								local prefix = if isBoss then "[BOSS] " else ""
								slot.text.Text = string.format("%s%s [%dm]", prefix, nameStr, math.floor(dist))
								slot.text.Position = Vector2.new(scr.X, scr.Y - h / 2 - 15)
								slot.text.Visible = true
							end
							if slot.tracer then
								if state.zombieTracers then
									slot.tracer.Color = col
									slot.tracer.From = Vector2.new(vp.X * 0.5, vp.Y)
									slot.tracer.To = Vector2.new(scr.X, scr.Y + h / 2)
									slot.tracer.Visible = true
								else
									slot.tracer.Visible = false
								end
							end
						end
					end
				end
			end
		end
		for i = usedZ + 1, #zombiePool do
			local slot = zombiePool[i]
			if slot.box then slot.box.Visible = false end
			if slot.text then slot.text.Visible = false end
			if slot.tracer then slot.tracer.Visible = false end
		end

		-- 2) Danger & Acid Zone ESP (Live Client.Danger + Workspace Fallback)
		local usedD = 0
		if state.dangerEsp then
			if liveDangerList and #liveDangerList > 0 then
				for _, entryD in ipairs(liveDangerList) do
					if usedD >= 24 then
						break
					end
					if type(entryD) == "table" and typeof(entryD.position) == "Vector3" and (not entryD.ends or entryD.ends > now) then
						local dist = (entryD.position - myPos).Magnitude
						if dist <= 180 then
							local scr, onScreen = cam:WorldToViewportPoint(entryD.position + Vector3.new(0, 1.8, 0))
							if onScreen and scr.Z > 0 then
								usedD += 1
								local dSlot = dangerPool[usedD]
								if not dSlot then
									dSlot = {
										text = maid:AddDrawing("Text", { Size = 14, Center = true, Outline = true, Visible = false }),
									}
									dangerPool[usedD] = dSlot
								end
								if dSlot.text then
									local kindStr = tostring(entryD.kind or "DANGER")
									local col = DANGER_COLORS[kindStr] or Color3.fromRGB(255, 64, 48)
									local timerStr = if type(entryD.due) == "number" and entryD.due > now
										then string.format(" %.1fs", entryD.due - now)
										else ""
									dSlot.text.Color = col
									dSlot.text.Text = string.format("[%s%s] [%dm]", string.upper(kindStr), timerStr, math.floor(dist))
									dSlot.text.Position = Vector2.new(scr.X, scr.Y)
									dSlot.text.Visible = true
								end
							end
						end
					end
				end
			else
				local hazardFolders = {
					{ folder = workspace:FindFirstChild("ZY_Telegraphs"), tag = "[! DANGER !]", col = Color3.fromRGB(255, 64, 48) },
					{ folder = workspace:FindFirstChild("ZY_Acid"), tag = "[ACID POOL]", col = Color3.fromRGB(110, 255, 110) },
				}
				for _, hf in ipairs(hazardFolders) do
					if hf.folder then
						for _, child in ipairs(hf.folder:GetChildren()) do
							if usedD >= 24 then
								break
							end
							local pos3d: Vector3? = nil
							if child:IsA("BasePart") then
								pos3d = child.Position
							elseif child:IsA("Model") then
								pos3d = child:GetPivot().Position
							end
							if pos3d then
								local d = (pos3d - myPos).Magnitude
								if d <= 180 then
									local scr, onScreen = cam:WorldToViewportPoint(pos3d + Vector3.new(0, 1.8, 0))
									if onScreen and scr.Z > 0 then
										usedD += 1
										local dSlot = dangerPool[usedD]
										if not dSlot then
											dSlot = {
												text = maid:AddDrawing("Text", { Size = 14, Center = true, Outline = true, Visible = false }),
											}
											dangerPool[usedD] = dSlot
										end
										if dSlot.text then
											dSlot.text.Color = hf.col
											dSlot.text.Text = string.format("%s [%dm]", hf.tag, math.floor(d))
											dSlot.text.Position = Vector2.new(scr.X, scr.Y)
											dSlot.text.Visible = true
										end
									end
								end
							end
						end
					end
				end
			end
		end
		for i = usedD + 1, #dangerPool do
			if dangerPool[i].text then
				dangerPool[i].text.Visible = false
			end
		end

		-- 3) Loot & Presents ESP
		local usedL = 0
		if state.lootEsp then
			local uid = tostring(lp.UserId)
			local containers = {
				{ folder = workspace:FindFirstChild("ZY_Loot"), tag = "[LOOT]", col = Color3.fromRGB(168, 85, 247) },
				{ folder = workspace:FindFirstChild("ZY_Presents"), tag = "[PRESENT]", col = Color3.fromRGB(52, 211, 153) },
			}
			for _, info in ipairs(containers) do
				if info.folder then
					for _, child in ipairs(info.folder:GetChildren()) do
						if usedL >= 25 then
							break
						end
						local takenStr = "," .. tostring(child:GetAttribute("Taken") or "") .. ","
						if not string.find(takenStr, "," .. uid .. ",", 1, true) then
							local pos3d: Vector3? = nil
							if child:IsA("Model") then
								pos3d = child:GetPivot().Position
							elseif child:IsA("BasePart") then
								pos3d = child.Position
							end
							if pos3d then
								local scr, onScreen = cam:WorldToViewportPoint(pos3d + Vector3.new(0, 1.5, 0))
								if onScreen and scr.Z > 0 then
									usedL += 1
									local lSlot = lootPool[usedL]
									if not lSlot then
										lSlot = {
											text = maid:AddDrawing("Text", { Size = 14, Center = true, Outline = true, Visible = false }),
										}
										lootPool[usedL] = lSlot
									end
									if lSlot.text then
										lSlot.text.Color = info.col
										lSlot.text.Text = string.format("%s %s [%dm]", info.tag, child.Name, math.floor((pos3d - myPos).Magnitude))
										lSlot.text.Position = Vector2.new(scr.X, scr.Y)
										lSlot.text.Visible = true
									end
								end
							end
						end
					end
				end
			end
		end
		for i = usedL + 1, #lootPool do
			if lootPool[i].text then
				lootPool[i].text.Visible = false
			end
		end
	end)

	maid:Add(function()
		if WeaponController and aimbotAutoFiring then
			pcall(function()
				WeaponController.autoFire = false
			end)
		end
	end)

	-- ============================================================
	--  Game Remote Listeners (Curls, Draft, MissionResult, Loot)
	-- ============================================================
	if GymRemote then
		maid:Connect(GymRemote.OnClientEvent, function(action: any)
			if action == "Curl" then
				table.insert(curlTimestamps, os.clock())
			end
		end)
	end

	if UpgradeDraftRemote then
		maid:Connect(UpgradeDraftRemote.OnClientEvent, function(draftId: any, choices: any)
			if draftId == nil then
				latestDraftId = nil
				latestDraftChoices = nil
				return
			end
			if type(choices) == "table" then
				latestDraftId = draftId
				latestDraftChoices = choices
				if state.autoPickUpgrade or state.autoFarmMaster then
					task.delay(0.55, function()
						if maid:IsAlive() and (state.autoPickUpgrade or state.autoFarmMaster) and latestDraftId == draftId then
							executeSmartUpgradePick()
						end
					end)
				end
			end
		end)
	end

	if MissionResultRemote then
		maid:Connect(MissionResultRemote.OnClientEvent, function(a1: any)
			local won = type(a1) == "table" and a1.Won == true
			lastMissionWon = won
			local summary = "จบด่าน Mission แล้ว! (Player: " .. lp.DisplayName .. ")"
			if type(a1) == "table" and a1.Won ~= nil then
				summary = if won then "Victory! ผ่านด่านสำเร็จ" else "Mission Ended (Defeat/Evac)"
			end
			if companionRef then
				companionRef.SendEvent("mission", summary)
			end
			if g.webhookEnabled and g.webhookMission and Webhook.IsValidUrl(g.webhookUrl) then
				Webhook.SendMissionSummary(g.webhookUrl, summary)
			end
			local masterOnNow = state.autoFarmMaster == true
			local curMode = state.farmMode
			if masterOnNow and (curMode == FARM_MODE_DAILY_ROUTINE or curMode == FARM_MODE_CLEAR_ALL or curMode == FARM_MODE_CONQUEST or curMode == FARM_MODE_DAILY_RAID) then
				task.delay(2.8, function()
					if not maid:IsAlive() or not state.autoFarmMaster then
						return
					end
					if curMode == FARM_MODE_DAILY_ROUTINE then
						local curM = tostring(workspace:GetAttribute("ZY_Mission") or "")
						local stepDone = won
							or (curM == "Stadium" and V36.isGauntletTargetSatisfiedNow())
							or (curM ~= "Stadium" and isCurrentMissionClearedNow())
						if stepDone then
							if LeaveRemote then
								Config.ArmTeleportQueue(entry.id)
								LeaveRemote:FireServer()
							end
						elseif state.autoClearRetryOnFail ~= false and ReplayRemote then
							ReplayRemote:FireServer()
						elseif LeaveRemote then
							Config.ArmTeleportQueue(entry.id)
							LeaveRemote:FireServer()
						end
					elseif curMode == FARM_MODE_CONQUEST or curMode == FARM_MODE_DAILY_RAID then
						if won then
							if LeaveRemote then
								Config.ArmTeleportQueue(entry.id)
								LeaveRemote:FireServer()
							end
						elseif state.autoClearRetryOnFail ~= false and ReplayRemote then
							ReplayRemote:FireServer()
						elseif LeaveRemote then
							Config.ArmTeleportQueue(entry.id)
							LeaveRemote:FireServer()
						end
					elseif curMode == FARM_MODE_CLEAR_ALL then
						if won or isCurrentMissionClearedNow() then
							local plan = computeAutoClearPlan()
							if plan.allDone then
								WindUI:Notify({ Title = "Auto-Clear All เสร็จสมบูรณ์!", Content = string.format("เคลียร์ครบทุกด่านแล้ว (%d/%d)!", plan.cleared, plan.total), Icon = "check", Duration = 6 })
								if g.webhookEnabled and g.webhookMission and Webhook.IsValidUrl(g.webhookUrl) then
									Webhook.SendMissionSummary(g.webhookUrl, string.format("🎉 Auto-Clear All เคลียร์ครบทุกด่านแล้ว (%d/%d)!", plan.cleared, plan.total))
								end
								if LeaveRemote then
									Config.ArmTeleportQueue(entry.id)
									LeaveRemote:FireServer()
								end
							elseif LeaveRemote then
								Config.ArmTeleportQueue(entry.id)
								LeaveRemote:FireServer()
							end
						elseif state.autoClearRetryOnFail ~= false and ReplayRemote then
							ReplayRemote:FireServer()
						elseif LeaveRemote then
							Config.ArmTeleportQueue(entry.id)
							LeaveRemote:FireServer()
						end
					end
				end)
			elseif (state.autoReplayMission or masterOnNow) and ReplayRemote then
				task.delay(2.5, function()
					if maid:IsAlive() and (state.autoReplayMission or state.autoFarmMaster) then
						ReplayRemote:FireServer()
					end
				end)
			end
		end)
	end

	if LootRemote then
		maid:Connect(LootRemote.OnClientEvent, function(a1: any, a2: any)
			-- Verified against Client.Store (Opened -> result table) & Client.Loot (Found -> crate kind string)
			if a1 == "Opened" and type(a2) == "table" then
				local tier = tonumber(a2.Tier) or 1
				if tier >= 4 then
					local tierName = (LootCfg and LootCfg.Tiers and tostring(LootCfg.Tiers[tier])) or (if tier >= 5 then "MYTHIC" else "LEGENDARY")
					local kindStr = tostring(a2.Kind or "Item")
					local rawName = tostring(a2.Name or "")
					local dispName = rawName
					if kindStr == "Weapon" and WeaponsCfg and type(WeaponsCfg[rawName]) == "table" then
						dispName = tostring(WeaponsCfg[rawName].DisplayName or rawName)
					end
					if dispName == "" then
						dispName = tierName
					end
					local statusTag = if a2.New == true then "NEW!" elseif type(a2.Refund) == "number" then ("DUPLICATE +" .. formatNum(a2.Refund) .. " Cr") else "PULL"
					local crateName = tostring(a2.Crate or "Crate")
					local detail = string.format("[%s] %s (%s • %s) จาก %s Crate!", tierName, dispName, kindStr, statusTag, crateName)
					V37.safeNotify({
						Title = if tier >= 5 then "👑 MYTHIC CRATE PULL!" else "✨ LEGENDARY PULL!",
						Content = detail,
						Icon = if tier >= 5 then "crown" else "sparkles",
						Duration = if tier >= 5 then 6 else 4,
					})
					if companionRef then
						companionRef.SendEvent("loot", detail)
					end
					if g.webhookEnabled and g.webhookLoot and Webhook.IsValidUrl(g.webhookUrl) then
						Webhook.SendLootAlert(g.webhookUrl, tierName .. " Pull (" .. crateName .. ")", detail)
					end
				end
			elseif a1 == "Found" and type(a2) == "string" then
				local cDef = LootCfg and LootCfg.Crates and LootCfg.Crates[a2]
				local cTier = (type(cDef) == "table" and tonumber(cDef.Tier)) or 0
				if cTier >= 4 or string.find(string.lower(a2), "mythic", 1, true) or string.find(string.lower(a2), "mutagen", 1, true) then
					local detail = "เก็บกล่องระดับสูงในด่าน: " .. (if type(cDef) == "table" and cDef.Name then tostring(cDef.Name) else a2)
					if companionRef then
						companionRef.SendEvent("loot", detail)
					end
					if g.webhookEnabled and g.webhookLoot and Webhook.IsValidUrl(g.webhookUrl) then
						Webhook.SendLootAlert(g.webhookUrl, "High-Tier Crate Found!", detail)
					end
				end
			end
		end)
	end

	if V37.ImplantsRemote then
		maid:Connect(V37.ImplantsRemote.OnClientEvent, function(kind: any, caseKind: any, item: any)
			if kind == "Opened" and type(item) == "table" then
				local tier = tonumber(item.Tier) or 3
				if tier >= 5 then
					local desc = string.format(
						"เปิดกล่อง %s ได้ MYTHIC IMPLANT: %s!",
						tostring(caseKind or "Case"),
						V37.formatImplantShort(item)
					)
					V37.safeNotify({
						Title = "🧬 MYTHIC IMPLANT PULL!",
						Content = desc,
						Icon = "crown",
						Duration = 6,
					})
					if companionRef then
						companionRef.SendEvent("implant", desc)
					end
					if g.webhookEnabled and g.webhookLoot and Webhook.IsValidUrl(g.webhookUrl) then
						Webhook.SendImplantAlert(g.webhookUrl, "MYTHIC IMPLANT PULLED!", desc)
					end
				end
			end
		end)
	end

	if V37.RobuxRemote then
		maid:Connect(V37.RobuxRemote.OnClientEvent, function(kind: any, status: any)
			if kind ~= "Rush" then
				return
			end
			if status == "On" then
				V37.rushNeedsGroup = false
				V37.rushBackoffUntil = 0
				V37.rushBurstStartRebirths = tonumber(lp:GetAttribute("Rebirths")) or 0
				V37.rushWasActive = true
				local rSt = V37.getStrengthRushStatus()
				local msg = string.format(
					"ยืนยันจากเซิร์ฟเวอร์: +10x Strength Rush เปิดแล้ว 10 นาที! (ตัวคูณรวม %dx)",
					math.floor(rSt.baseBoostMult + 10)
				)
				V37.safeNotify({
					Title = "⚡ Strength Rush +10x ACTIVE!",
					Content = msg,
					Icon = "flame",
					Duration = 5,
				})
				if companionRef then
					companionRef.SendEvent("rush", msg)
				end
			elseif status == "Wait" then
				V37.rushBackoffUntil = os.clock() + 15.0
			elseif status == "Group" then
				V37.rushNeedsGroup = true
				V37.safeNotify({
					Title = "Strength Rush — ต้องเข้ากลุ่มเกม",
					Content = "กรุณาเข้ากลุ่ม Roblox (ID: 15813754) เพื่อรับ Free +10x Strength Rush ฟรีทุกชั่วโมง",
					Icon = "triangle-alert",
					Duration = 4.5,
				})
			end
		end)
	end

	maid:Connect(lp:GetAttributeChangedSignal("StrengthLevel"), function()
		tryRebirth(false)
	end)
	maid:Connect(lp:GetAttributeChangedSignal("RebirthAt"), function()
		tryRebirth(false)
	end)

	-- ============================================================
	--  Loop 1: Gym Auto-Click + Auto-Rebirth
	-- ============================================================
	maid:Spawn(function(m)
		while m:IsAlive() do
			local didRebirth = tryRebirth(false)
			local rushActiveNow = (not isMissions) and V37.getStrengthRushStatus().activeLeft > 0
			if not didRebirth and (state.autoClick or state.autoFarmMaster or rushActiveNow) and GymRemote and isCurling() then
				local s = getGymStats()
				if not s.canRebirth then
					GymRemote:FireServer("Click")
				end
			end
			local effCps = math.clamp(state.clicksPerSec or 8, 1, 10)
			if rushActiveNow and effCps < 7 then
				effCps = 7
			end
			task.wait(1 / effCps)
		end
	end)

	-- ============================================================
	--  Loop 2: Automation Worker (HQ + Missions + Crates + Hourly Webhook)
	-- ============================================================
	maid:Spawn(function(m)
		local lastRewardSweep = 0
		local lastCrateOpen = 0
		local lastUpgradePick = 0
		local lastAbilityCast = 0
		local lastContinueSent = 0
		local lastHqDeployAttempt = 0
		local lastReplayFallback = 0
		local overPhaseEnteredAt: number? = nil
		local lastHourlyReport = os.clock()

		while m:IsAlive() do
			local now = os.clock()
			local masterOn = state.autoFarmMaster == true

			-- Hourly Discord Summary Report
			if g.webhookEnabled and g.webhookHourly and Webhook.IsValidUrl(g.webhookUrl) and (now - lastHourlyReport >= 3600) then
				lastHourlyReport = now
				local s = getGymStats()
				Webhook.SendHourlySummary(g.webhookUrl, {
					gameName = entry.name,
					rebirths = s.rebirths,
					sessionRebirths = math.max(0, s.rebirths - startRebirths),
					strengthLevel = s.strengthLevel,
					rebirthAt = s.rebirthAt,
					credits = formatNum(s.credits),
					bells = formatNum(s.bells),
					uptimeStr = formatDuration(now - sessionStartClock),
				})
			end

			-- Standalone HQ Smart Quest Loadout Sync & Auto-Restore (works even without Auto-Farm Master!)
			if not isMissions and state.smartQuestLoadout then
				pcall(V36.syncSmartQuestLoadoutAtHq, false)
			end

			-- HQ Orchestrator: Auto-Daily Routine / Auto-Clear All / Conquest / Daily Raid / Auto-Quest / Repeat
			local rushHoldActive = (not isMissions) and (state.rushPauseDeploy == true) and (V37.getStrengthRushStatus().activeLeft > 0)
			if rushHoldActive and not isCurling() then
				pcall(joinGymMatNow)
			end
			if masterOn and not isMissions and not rushHoldActive then
				local qSummary = getQuestStatusSummary()
				if qSummary.claimableCount > 0 then
					pcall(claimAllRewardsAndChallenges)
				end

				local function prepareLoadoutBeforeDeploy()
					if state.smartQuestLoadout then
						local okSync, didChange = pcall(V36.syncSmartQuestLoadoutAtHq, false)
						if okSync and didChange == true then
							task.wait(0.45)
						end
					end
				end

				if state.farmMode == FARM_MODE_DAILY_ROUTINE then
					local dPlan = V36.computeDailyRoutinePlan()
					if dPlan.nextAction == "CLAIM" then
						pcall(claimAllRewardsAndChallenges)
						pcall(claimAllEventRewards)
					elseif (dPlan.nextAction == "CRADLE" or dPlan.nextAction == "EXTINCTION" or dPlan.nextAction == "GAUNTLET") and dPlan.targetMissionKey and PlayRemote and (now - lastHqDeployAttempt > 10.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", dPlan.targetMissionKey, dPlan.targetDiff or 1)
						WindUI:Notify({
							Title = "Auto-Daily Routine • Deploying",
							Content = dPlan.nextLabel,
							Icon = "calendar",
							Duration = 4,
						})
					elseif dPlan.nextAction == "RAID" and (now - lastHqDeployAttempt > 10.0) then
						lastHqDeployAttempt = now
						V36.joinDailyRaidNow(false, dPlan.targetDiff)
					elseif (dPlan.nextAction == "CONQUEST" or dPlan.nextAction == "AFTER_CONQUEST") and (now - lastHqDeployAttempt > 10.0) then
						lastHqDeployAttempt = now
						V36.joinConquestNow(false)
					elseif dPlan.nextAction == "AFTER_GYM" then
						if not V36.dailyRoutineDoneNotified then
							V36.dailyRoutineDoneNotified = true
							WindUI:Notify({ Title = "Auto-Daily Routine ครบแล้ว!", Content = "กำลังสลับเข้าโหมด Gym AFK (Auto Click + Auto Rebirth)", Icon = "check", Duration = 5 })
						end
						if not isCurling() then
							pcall(joinGymMatNow)
						end
					elseif dPlan.nextAction == "AFTER_CLEAR" then
						local plan = computeAutoClearPlan()
						if plan.allDone then
							if not V36.dailyRoutineDoneNotified then
								V36.dailyRoutineDoneNotified = true
								WindUI:Notify({ Title = "Auto-Daily + Auto-Clear ครบหมดแล้ว!", Content = "เคลียร์ครบทุกด่านแล้ว — พักรอหรือขึ้นเสื่อยิมอัตโนมัติ", Icon = "check", Duration = 6 })
							end
						elseif plan.nextTarget and PlayRemote and (now - lastHqDeployAttempt > 10.0) then
							lastHqDeployAttempt = now
							prepareLoadoutBeforeDeploy()
							Config.ArmTeleportQueue(entry.id)
							PlayRemote:FireServer("Solo", plan.nextTarget.key, plan.nextTarget.diff)
						end
					elseif dPlan.nextAction == "AFTER_REPEAT" and PlayRemote and (now - lastHqDeployAttempt > 12.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						local mKey = FARM_MISSION_KEY_BY_LABEL[state.farmMissionLabel] or "Bunker"
						local diffNum = if mKey == "Stadium" then 1 else (FARM_DIFFICULTY_NUM[state.farmDifficultyLabel] or 1)
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", mKey, diffNum)
					elseif dPlan.nextAction == "DONE" then
						if not V36.dailyRoutineDoneNotified then
							V36.dailyRoutineDoneNotified = true
							WindUI:Notify({ Title = "Auto-Daily Routine เสร็จสมบูรณ์!", Content = "ทำกิจกรรมรายวันครบทุกขั้นตอนเรียบร้อยแล้ว!", Icon = "check", Duration = 6 })
							if g.webhookEnabled and g.webhookMission and Webhook.IsValidUrl(g.webhookUrl) then
								Webhook.SendMissionSummary(g.webhookUrl, "🎉 Auto-Daily Routine ทำกิจกรรมรายวันครบทุกขั้นตอนแล้ว!")
							end
						end
					end
				elseif state.farmMode == FARM_MODE_CONQUEST then
					if now - lastHqDeployAttempt > 10.0 then
						lastHqDeployAttempt = now
						if not V36.joinConquestNow(false) and not autoClearAllDoneNotified then
							autoClearAllDoneNotified = true
							WindUI:Notify({ Title = "Conquest War", Content = "ขณะนี้ไม่มีพื้นที่ Conquest War ที่เปิดให้เข้าร่วม", Icon = "info", Duration = 4 })
						end
					end
				elseif state.farmMode == FARM_MODE_DAILY_RAID then
					if now - lastHqDeployAttempt > 10.0 then
						local rSt = V36.getDailyRaidStatus()
						if rSt.nextDiff then
							lastHqDeployAttempt = now
							V36.joinDailyRaidNow(false, rSt.nextDiff)
						elseif not autoClearAllDoneNotified then
							autoClearAllDoneNotified = true
							WindUI:Notify({ Title = "Daily Raid ครบโควตาแล้ว!", Content = "ชนะ Daily Raid ตามเป้าหมายของวันนี้ครบแล้ว", Icon = "check", Duration = 5 })
						end
					end
				elseif state.farmMode == FARM_MODE_CLEAR_ALL then
					local plan = computeAutoClearPlan()
					if plan.allDone then
						if not autoClearAllDoneNotified then
							autoClearAllDoneNotified = true
							WindUI:Notify({
								Title = "Auto-Clear All ครบแล้ว!",
								Content = string.format("เคลียร์ครบทุกด่านทุกระดับแล้ว (%d/%d)!", plan.cleared, plan.total),
								Icon = "check",
								Duration = 6,
							})
						end
					elseif plan.nextTarget and PlayRemote and (now - lastHqDeployAttempt > 10.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", plan.nextTarget.key, plan.nextTarget.diff)
						WindUI:Notify({
							Title = "Auto-Clear All • กำลังส่งลงด่าน",
							Content = string.format("%s (%s) • ผ่านแล้ว %d/%d", plan.nextTarget.name, plan.nextTarget.diffName, plan.cleared, plan.total),
							Icon = "play",
							Duration = 4,
						})
					end
				elseif state.farmMode == FARM_MODE_QUEST then
					if state.autoQuestHqGym ~= false and qSummary.hasGymQuest then
						if not isCurling() then
							pcall(joinGymMatNow)
						end
					elseif state.autoDeployFromHq and PlayRemote and (now - lastHqDeployAttempt > 12.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						local mKey = FARM_MISSION_KEY_BY_LABEL[state.farmMissionLabel] or "Bunker"
						local diffNum = if mKey == "Stadium" then 1 else (FARM_DIFFICULTY_NUM[state.farmDifficultyLabel] or 1)
						if qSummary.needsHardExtract and mKey ~= "Stadium" and diffNum < 2 then
							diffNum = 2
						end
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", mKey, diffNum)
					end
				else
					-- Repeat Mission mode
					if state.autoDeployFromHq and PlayRemote and (now - lastHqDeployAttempt > 12.0) then
						lastHqDeployAttempt = now
						prepareLoadoutBeforeDeploy()
						local mKey = FARM_MISSION_KEY_BY_LABEL[state.farmMissionLabel] or "Bunker"
						local diffNum = if mKey == "Stadium" then 1 else (FARM_DIFFICULTY_NUM[state.farmDifficultyLabel] or 1)
						Config.ArmTeleportQueue(entry.id)
						PlayRemote:FireServer("Solo", mKey, diffNum)
					end
				end
			end

			-- In-Mission Auto-Exit THE GAUNTLET when Auto-Daily Routine hits Target Wave (e.g. Wave 30!)
			if isMissions
				and masterOn
				and state.farmMode == FARM_MODE_DAILY_ROUTINE
				and tostring(workspace:GetAttribute("ZY_Mission") or "") == "Stadium"
				and not V36.gauntletExitRequested
				and V36.isGauntletTargetSatisfiedNow() then
				V36.gauntletExitRequested = true
				local tgtW = math.clamp(tonumber(state.dailyGauntletTargetWave) or 30, 20, 50)
				WindUI:Notify({
					Title = "Auto-Daily Routine • THE GAUNTLET",
					Content = string.format("ถึงเป้า Wave %d ครบโควตารายวันแล้ว! กำลังกลับ HQ ไปขั้นถัดไป...", tgtW),
					Icon = "check",
					Duration = 4,
				})
				task.delay(1.8, function()
					if maid:IsAlive() and state.autoFarmMaster and state.farmMode == FARM_MODE_DAILY_ROUTINE and LeaveRemote then
						Config.ArmTeleportQueue(entry.id)
						LeaveRemote:FireServer()
					end
				end)
			end

			-- Auto-Join Gym Mat (HQ only), Auto-Claim Free +10x Strength Rush & Daily Christmas Tree Gift
			if not isMissions then
				if state.autoClaimTreeGift ~= false and lp:GetAttribute("EventGift") ~= true then
					pcall(V37.claimDailyEventTreeGift, false)
				end
				if state.autoJoinMat and not isCurling() then
					pcall(joinGymMatNow)
				end
				if state.autoClaimFreeRush ~= false then
					pcall(V37.tryClaimFreeStrengthRush, false)
				end
			end

			-- Implants Automation Worker (Auto-Resolve Offers -> Auto-Lock -> Auto-Scrap -> Auto-Open Cases every 2.2s)
			if now - V37.lastImplantTick >= 2.2 then
				V37.lastImplantTick = now
				if state.autoResolveImplantOffer ~= false and not V37.reforgeBusy then
					pcall(V37.resolvePendingImplantOffers, false)
				end
				if state.autoLockHighImplants ~= false then
					pcall(V37.autoLockHighTierImplantsOnce)
				end
				if state.autoScrapWeakImplants == true then
					pcall(V37.scrapWeakImplantsNow, false)
				end
				if state.autoOpenImplantCases == true then
					pcall(V37.openSelectedImplantCaseOnce, false)
				end
			end

			-- Safe Auto Self-Revive (FreeRevive / Owned Revive Token ONLY — never opens Robux!)
			if isMissions then
				pcall(V37.checkAutoSelfRevive, now)
			end

			-- Auto Spend Skill Points
			if state.autoSpendSkills and (now - lastSkillSpend > 0.65) then
				if spendOneSkillPoint(true) then
					lastSkillSpend = now
				end
			end

			-- Auto Claim Rewards & Events (every 6s)
			if (state.autoClaimRewards or state.autoClaimEvents or masterOn) and (now - lastRewardSweep > 6) then
				lastRewardSweep = now
				if state.autoClaimRewards or masterOn then
					pcall(claimAllRewardsAndChallenges)
				end
				if state.autoClaimEvents or masterOn then
					pcall(claimAllEventRewards)
				end
			end

			-- Auto-Open Crates (every 1.8s when enabled)
			if state.autoOpenCrates and (now - lastCrateOpen > 1.8) then
				lastCrateOpen = now
				pcall(openSelectedCratesOnce)
			end

			-- Auto Fast-Forward (Missions)
			if (state.autoFastForward or masterOn) and FastForwardRemote then
				if workspace:GetAttribute("ZY_FastForward") == false then
					FastForwardRemote:FireServer()
				end
			end

			-- Auto Continue during Break phase (Missions/Trials)
			if (state.autoContinueRest or masterOn) and ContinueRemote and isMissions and (now - lastContinueSent > 2.5) then
				if workspace:GetAttribute("ZY_Phase") == "Break" then
					lastContinueSent = now
					ContinueRemote:FireServer()
				end
			end

			-- Fallback End-of-Mission handler when ZY_Phase == "Over"
			if isMissions and workspace:GetAttribute("ZY_Phase") == "Over" then
				if not overPhaseEnteredAt then
					overPhaseEnteredAt = now
				end
				if (now - overPhaseEnteredAt >= 3.2) and (now - lastReplayFallback >= 5.0) then
					local curMode = state.farmMode
					if masterOn and (curMode == FARM_MODE_DAILY_ROUTINE or curMode == FARM_MODE_CLEAR_ALL or curMode == FARM_MODE_CONQUEST or curMode == FARM_MODE_DAILY_RAID) then
						lastReplayFallback = now
						local curM = tostring(workspace:GetAttribute("ZY_Mission") or "")
						local shouldLeave = lastMissionWon == true
							or (curMode == FARM_MODE_CLEAR_ALL and isCurrentMissionClearedNow())
							or (curMode == FARM_MODE_DAILY_ROUTINE and curM == "Stadium" and V36.isGauntletTargetSatisfiedNow())
						if shouldLeave then
							if LeaveRemote then
								Config.ArmTeleportQueue(entry.id)
								LeaveRemote:FireServer()
							end
						elseif state.autoClearRetryOnFail ~= false and ReplayRemote then
							ReplayRemote:FireServer()
						elseif LeaveRemote then
							Config.ArmTeleportQueue(entry.id)
							LeaveRemote:FireServer()
						end
					elseif (state.autoReplayMission or masterOn) and ReplayRemote then
						lastReplayFallback = now
						ReplayRemote:FireServer()
					end
				end
			else
				overPhaseEnteredAt = nil
				lastMissionWon = nil
			end

			-- Fallback Smart Auto-Upgrade Poll (in case draft was already open before toggle)
			if (state.autoPickUpgrade or masterOn) and UpgradesMod and type(UpgradesMod.isOpen) == "function" and (now - lastUpgradePick > 1.0) then
				local ok, open = pcall(UpgradesMod.isOpen)
				if ok and open then
					lastUpgradePick = now
					executeSmartUpgradePick()
				end
			end

			-- Auto Reload, Auto-Switch Weapon & In-Mission Quest Pistol Switch (background fallback)
			if state.autoReload or masterOn then
				checkAndTriggerAutoReload(now)
			end
			if state.autoSwitchWeapon or masterOn then
				checkAndAutoSwitchWeapon(now)
			end
			if state.smartQuestLoadout then
				V36.checkAndSwitchQuestPistolInMission(now)
			end

			-- Auto Abilities (Q / E) & Gadget (v3.7 Smart Targeted + Ground Aim + C4 Detonate)
			lastAbilityCast = V37.runSmartAbilitiesAndGadgets(now, lastAbilityCast)

			-- Auto Revive nearby downed teammate
			if (state.autoRevive or masterOn) and isMissions and type(fireproximityprompt) == "function" then
				local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= lp and plr:GetAttribute("Downed") == true and plr.Character then
							local prompt = plr.Character:FindFirstChildWhichIsA("ProximityPrompt", true)
							local tHrp = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
							if prompt and prompt.Enabled and tHrp and (tHrp.Position - hrp.Position).Magnitude <= (prompt.MaxActivationDistance + 2) then
								pcall(fireproximityprompt, prompt)
							end
						end
					end
				end
			end

			task.wait(0.35)
		end
	end)

	-- ============================================================
	--  Loop 3: Live UI Dashboard + Mini-HUD Watermark Updater (0.5s)
	-- ============================================================
	maid:Spawn(function(m)
		local ensureUiIdentity = V37.ensureUiIdentity
		local lastDiagRefresh = -99
		while m:IsAlive() do
			if not Window or Window.Destroyed then
				break
			end
			ensureUiIdentity()

			local s = getGymStats()
			local now = os.clock()
			local dtSample = now - lastStrengthSample.t
			if dtSample >= 2.0 then
				local delta = s.strength - lastStrengthSample.v
				if delta >= 0 then
					strengthPerSec = delta / dtSample
				else
					strengthPerSec = 0
				end
				lastStrengthSample = { t = now, v = s.strength }
			end

			local etaStr = "--"
			if s.targetStrength > s.strength and strengthPerSec > 1 then
				etaStr = formatDuration((s.targetStrength - s.strength) / strengthPerSec)
			elseif s.canRebirth then
				etaStr = "Ready!"
			end
			latestEtaStr = etaStr

			local pct = math.clamp((s.strengthLevel / math.max(1, s.rebirthAt)) * 100, 0, 100)
			local gained = math.max(0, s.rebirths - startRebirths)
			local cps = getCurlsPerSec()
			local zCount = if ZombieRenderer and type(ZombieRenderer.count) == "function" then ZombieRenderer.count() else 0

			-- Update Mini-HUD Watermark live subtitle (with Daily Trials Mythic indicator in Stadium)
			local targetMythicWave = if LootCfg and type(LootCfg.TrialsMythicWave) == "number" then LootCfg.TrialsMythicWave else 30
			local mythicChance = if LootCfg and type(LootCfg.TrialsMythicChance) == "number" then LootCfg.TrialsMythicChance else 15
			local todayDay: number? = nil
			if RewardsCfg and type(RewardsCfg.day) == "function" then
				local okDay, dVal = pcall(RewardsCfg.day, workspace:GetServerTimeNow())
				if okDay and type(dVal) == "number" then
					todayDay = dVal
				end
			end
			local trialsMythicDone = todayDay ~= nil and lp:GetAttribute("TrialsMythic") == todayDay
			local curMissionKey = tostring(workspace:GetAttribute("ZY_Mission") or "")
			local curWaveNum = tonumber(workspace:GetAttribute("ZY_Wave")) or 0

			local rushStLoop = V37.getStrengthRushStatus()
			if rushStLoop.activeLeft > 0 then
				if not V37.rushWasActive then
					V37.rushWasActive = true
					V37.rushBurstStartRebirths = s.rebirths
				end
			elseif V37.rushWasActive then
				V37.rushWasActive = false
				local burstReb = math.max(0, s.rebirths - (V37.rushBurstStartRebirths or s.rebirths))
				V37.rushBurstStartRebirths = nil
				if not isMissions then
					WindUI:Notify({
						Title = "Strength Rush จบแล้ว!",
						Content = string.format("รอบ Rush 10 นาทีนี้ได้ +%d Rebirths! (รับฟรีรอบถัดไปใน ~60 นาที)", burstReb),
						Icon = "sparkles",
						Duration = 5,
					})
				end
			end

			if isMissions then
				if curMissionKey == "Stadium" then
					local mythicShort = if trialsMythicDone then "Mythic ✓" else string.format("Mythic %d/%d", curWaveNum, targetMythicWave)
					overlay.SetSubtitle(string.format("TRIALS  •  Wave %d (%s)  •  Zombies: %d", curWaveNum, mythicShort, zCount))
				else
					overlay.SetSubtitle(string.format("MISSIONS  •  Zombies: %d  •  Wave %s", zCount, tostring(workspace:GetAttribute("ZY_Wave") or "-")))
				end
			elseif rushStLoop.activeLeft > 0 then
				overlay.SetSubtitle(string.format("⚡ RUSH +%dx (%s)  •  Reb %d/%d  •  ETA %s", rushStLoop.addMult, formatDuration(rushStLoop.activeLeft), s.rebirths, s.maxRebirths, etaStr))
			else
				overlay.SetSubtitle(string.format("Rebirth %d/%d  •  Lv %d/%d  •  ETA %s", s.rebirths, s.maxRebirths, s.strengthLevel, s.rebirthAt, etaStr))
			end

			-- Update topbar live status tag
			ensureUiIdentity()
			if isMissions then
				pcall(function()
					StatusTag:SetTitle("ZOMBIES: " .. tostring(zCount))
					StatusTag:SetColor(if zCount > 0 then Color3.fromHex("#F97316") else Color3.fromHex("#22C55E"))
				end)
			elseif rushStLoop.activeLeft > 0 then
				pcall(function()
					StatusTag:SetTitle(string.format("RUSH +%dx %s", rushStLoop.addMult, formatDuration(rushStLoop.activeLeft)))
					StatusTag:SetColor(Color3.fromHex("#F97316"))
				end)
			elseif not state.autoClick and not state.autoRebirth then
				pcall(function()
					StatusTag:SetTitle("PAUSED")
					StatusTag:SetColor(Color3.fromHex("#EF4444"))
				end)
			elseif s.curling then
				pcall(function()
					StatusTag:SetTitle("ACTIVE")
					StatusTag:SetColor(Color3.fromHex("#22C55E"))
				end)
			else
				pcall(function()
					StatusTag:SetTitle("STANDBY")
					StatusTag:SetColor(Color3.fromHex("#F59E0B"))
				end)
			end

			pcall(function()
				local rushSt = rushStLoop
				local rushLabel = if rushSt.activeLeft > 0
					then string.format("⚡ ACTIVE +%dx (เหลือ %s • รวม %dx!)", rushSt.addMult, formatDuration(rushSt.activeLeft), math.floor(rushSt.totalMult))
					elseif rushSt.canClaimFree then string.format("🟢 FREE +10x พร้อมกดรับ! (จะเพิ่ม %dx → %dx)", math.floor(rushSt.baseBoostMult), math.floor(rushSt.baseBoostMult + 10))
					elseif rushSt.inGroup then string.format("คูลดาวน์ %s (ตัวคูณปัจจุบัน %dx)", formatDuration(rushSt.freeIn), math.floor(rushSt.baseBoostMult))
					else "เข้ากลุ่มเกม 15813754 เพื่อรับฟรี +10x"
				local heavyTag = if lp:GetAttribute("PassHeavy") == true then " • Heavy 1.5x ✓" else ""
				local wkLabel = V37.getWeekendStatusText()
				ensureUiIdentity()
				LiveGymCard:SetDesc(string.format(
					"Rebirths: %d / %d  (+%d รอบในเซสชันนี้)\nStrength Level: %d / %d  (%.1f%%  •  ETA: %s)\nStrength: %s  |  Skill Points: %d  |  Credits: %s\nสถานะยิม: %s%s  |  ความเร็ว: %.2f รอบ/วิ\nStrength Rush: %s\nDouble Weekend: %s",
					s.rebirths,
					s.maxRebirths,
					gained,
					s.strengthLevel,
					s.rebirthAt,
					pct,
					etaStr,
					formatNum(s.strength),
					s.skillPoints,
					formatNum(s.credits),
					if s.curling then "กำลังยกน้ำหนัก" else "ไม่ได้อยู่บนเสื่อ",
					heavyTag,
					cps,
					rushLabel,
					wkLabel
				))
			end)

			if now - lastDiagRefresh >= 5.0 then
				lastDiagRefresh = now
				pcall(V37.runSystemDiagnostics, false)
			end

			local dailyReady = lp:GetAttribute("DailyReady") == true
			local presFolderNow = workspace:FindFirstChild("ZY_Presents")
			local presentsCount = if presFolderNow then #presFolderNow:GetChildren() else 0
			local c = s.crates
			pcall(function()
				ensureUiIdentity()
				RewardsCard:SetDesc(string.format(
					"Credits: %s  |  Bells: %s  |  Daily: %s\nCrates: Std %d • Mil %d • Proto %d • Mut %d • Mythic %d\nPresents ในแมพ: %d  |  Class: %s (Lv.%d)",
					formatNum(s.credits),
					formatNum(s.bells),
					if dailyReady then "พร้อมรับ!" else "รับแล้ว",
					c.Standard,
					c.Military,
					c.Prototype,
					c.Mutagen,
					c.Mythic,
					presentsCount,
					tostring(lp:GetAttribute("Class") or "-"),
					s.operatorLevel
				))
			end)

			pcall(function()
				if V37.EventTrackCard then
					local evText = V37.getEventTrackAndPitySummary()
					ensureUiIdentity()
					V37.EventTrackCard:SetDesc(evText)
				end
			end)

			pcall(function()
				if V37.ImplantsCard then
					local impText = V37.getImplantsDashboardText()
					ensureUiIdentity()
					V37.ImplantsCard:SetDesc(impText)
				end
			end)

			local dodgeStr = if not (state.autoDodge or state.smartKiteEnabled or state.autoDodgeZombies or state.autoFarmMaster)
				then "OFF"
				elseif isDodgingNow then (if V36.isKitingNow then activeDodgeReason else ("DODGING (" .. (if activeDodgeReason ~= "" then activeDodgeReason else "ACTIVE") .. ")"))
				elseif (state.smartKiteEnabled or state.autoDodgeZombies or (state.autoFarmMaster and state.smartKiteAutoInMaster ~= false)) then "SMART KITE 360° READY"
				else "READY"
			local reloadStr = if (state.fastReload or state.autoFarmMaster)
				then string.format("%.1fx", tonumber(state.fastReloadSpeed) or 3.0)
				else "1.0x"
			local rapidStr = if state.rapidFire
				then string.format("%.1fx", tonumber(state.rapidFireMult) or 1.5)
				else "1.0x"
			local liveDps, liveHitsPerSec = getRollingCombatMetrics()

			-- Live Weapon & DPS Telemetry Card (Tab 3: Combat)
			pcall(function()
				ensureUiIdentity()
				local curW = if WeaponController and type(WeaponController.weapon) == "function" then WeaponController.weapon() else nil
				local wName = if type(curW) == "table" then tostring(curW.DisplayName or curW.Model or "-") else "ยังไม่ถือปืน (HQ)"
				local wMode = if type(curW) == "table" then tostring(curW.Mode or "-") else "-"
				local curRpm = if type(curW) == "table" and type(curW.RPM) == "number" then curW.RPM else 0
				local baseRpm = curRpm
				if type(curW) == "table" then
					for _, bak in pairs(weaponOverdriveBackups) do
						if bak.tbl == curW then
							baseRpm = bak.RPM
							break
						end
					end
				end
				local frAttr = tonumber(lp:GetAttribute("FireRateMul")) or 1.0
				local effRpm = curRpm * frAttr
				local shotsPerSec = effRpm / 60
				local activeMods: { string } = {}
				if state.rapidFire then table.insert(activeMods, "Rapid " .. rapidStr) end
				if state.forceFullAuto then table.insert(activeMods, "Full-Auto") end
				if state.instantEquip then table.insert(activeMods, "InstSwap") end
				if state.noWeaponSlow then table.insert(activeMods, "NoSlow") end
				if state.fastMelee then table.insert(activeMods, "FastMelee") end
				if state.noSpread or state.autoFarmMaster then table.insert(activeMods, "NoSpread") end
				if state.fastReload or state.autoFarmMaster then table.insert(activeMods, "Reload " .. reloadStr) end
				CombatStatsCard:SetDesc(string.format(
					"ปืนปัจจุบัน: %s [%s]  |  RPM: %d → %d (%.1f นัด/วิ • Buff %.2fx)\nLive DPS (3วิ): %s/วิ  |  Server Hits: %.1f/วิ  |  Kills: %d (HS %d)\nOverdrive: %s",
					wName,
					wMode,
					math.floor(baseRpm + 0.5),
					math.floor(effRpm + 0.5),
					shotsPerSec,
					frAttr,
					formatNum(math.floor(liveDps + 0.5)),
					liveHitsPerSec,
					sessionConfirmedKills,
					sessionConfirmedHeadshots,
					if #activeMods > 0 then table.concat(activeMods, " • ") else "OFF (ค่าเดิมเกม)"
				))
			end)

			local objStr = tostring(workspace:GetAttribute("ZY_Objective") or "-")
			local modeShort = if not state.autoFarmMaster
				then "OFF (Manual)"
				elseif state.farmMode == FARM_MODE_DAILY_ROUTINE then "ON • Auto-Daily Routine"
				elseif state.farmMode == FARM_MODE_CLEAR_ALL then "ON • Auto-Clear All"
				elseif state.farmMode == FARM_MODE_CONQUEST then "ON • Conquest War"
				elseif state.farmMode == FARM_MODE_DAILY_RAID then "ON • Daily Raid"
				elseif state.farmMode == FARM_MODE_QUEST then "ON • Auto-Quest"
				else "ON • Repeat Mission"
			local okMc, errMc = pcall(function()
				ensureUiIdentity()
				MissionCard:SetDesc(string.format(
					"โหมด Auto-Farm: %s  |  โซน: %s\nPhase: %s  |  ภารกิจ: %s\nนำทาง/กด F: %s  |  Dodge/Kite: %s\nเก็บอัตโนมัติแล้ว: Cache %d • คริสต์มาส %d • Loot %d  |  ซอมบี้: %d  |  RPM: %s • Reload: %s",
					modeShort,
					if isMissions then "MISSIONS" else "HQ / LOBBY",
					tostring(workspace:GetAttribute("ZY_Phase") or "-"),
					objStr,
					activeNavStatus,
					dodgeStr,
					sessionCachesOpened,
					sessionPresentsCollected,
					sessionLootCollected,
					zCount,
					rapidStr,
					reloadStr
				))
			end)
			if not okMc then
				warn("[Newsoyes Loop3 MissionCard]", errMc)
			end

			-- Live Auto-Daily Routine Card
			local okDr, errDr = pcall(function()
				local dPlan = V36.computeDailyRoutinePlan()
				ensureUiIdentity()
				V36.DailyRoutineCard:SetDesc(table.concat(dPlan.lines, "\n") .. "\n▶ ถัดไป: " .. dPlan.nextLabel)
			end)
			if not okDr then
				warn("[Newsoyes Loop3 DailyRoutineCard]", errDr)
			end

			-- Live Smart Quest Loadout Card
			local okQl, errQl = pcall(function()
				local curClass = tostring(lp:GetAttribute("Class") or "-")
				local curPrim, curSec = V36.getEquippedLoadoutForClass(curClass)
				local qPlan = V36.analyzeQuestLoadoutNeeds()
				local mainText = if tostring(state.smartQuestMainClass or "") ~= ""
					then string.format("%s (%s / %s)", tostring(state.smartQuestMainClass), tostring(state.smartQuestMainPrimary), tostring(state.smartQuestMainSecondary))
					else "ยังไม่บันทึก (จะจำอัตโนมัติก่อนสลับครั้งแรก)"
				local statusLine = if not state.smartQuestLoadout
					then "สถานะ: OFF (ปิดอยู่)"
					elseif qPlan.hasRequirement then ("เงื่อนไขเควส: " .. table.concat(qPlan.reasons, " + "))
					elseif state.smartQuestSwapped then "เงื่อนไขเควส: เสร็จครบแล้ว! (รอคืนชุดหลักเมื่ออยู่ HQ)"
					else "เงื่อนไขเควส: ไม่มีเควสอาวุธ/ตัวละครที่ค้าง"
				local planLine = if qPlan.hasRequirement
					then string.format(
						"ชุดแนะนำตามเควส: %s (%s / %s)%s",
						tostring(qPlan.targetClass or curClass),
						tostring(qPlan.targetPrimary or curPrim),
						tostring(qPlan.targetSecondary or curSec),
						if qPlan.missingNote then ("  [!] " .. qPlan.missingNote) else ""
					)
					else "ชุดที่ใช้อยู่ตอนนี้: ปกติ (ชุดหลัก)"
				ensureUiIdentity()
				V36.QuestLoadoutCard:SetDesc(string.format(
					"ปัจจุบัน: %s (%s / %s)%s\nชุดหลักที่จำไว้: %s\n%s\n%s",
					curClass,
					curPrim,
					curSec,
					if state.smartQuestSwapped then "  [QUEST SWAP]" else "",
					mainText,
					statusLine,
					planLine
				))
			end)
			if not okQl then
				warn("[Newsoyes Loop3 QuestLoadoutCard]", errQl)
			end

			-- Live Special Modes Card (Conquest War & Daily Raid)
			local okSm, errSm = pcall(function()
				local cSt = V36.getConquestStatus()
				local rSt = V36.getDailyRaidStatus()
				local secParts: { string } = {}
				for _, sec in ipairs(cSt.sectors) do
					local tag = if sec.invaded then "INVADED!" elseif sec.state == "Open" then string.format("OPEN %d%%", math.floor(sec.share * 100 + 0.5)) elseif sec.state == "Liberated" then "✓" else "LOCK"
					table.insert(secParts, string.format("%s [%s • P%d/3]", sec.name, tag, sec.myPush))
				end
				local conqBest = if cSt.bestSector then string.format("%s (%s)", cSt.bestSector.name, if cSt.effectiveDiff == 4 then "EX +3" else "NM +1") else "ไม่มีพื้นที่เปิด"
				local raidNext = if rSt.nextDiff then (if rSt.nextDiff == 4 then "รอลง Extinction" else "รอลง Nightmare") else "ครบโควตาวันนี้แล้ว ✓"
				ensureUiIdentity()
				V36.SpecialModesCard:SetDesc(string.format(
					"Conquest War (%s • กำลังรบ %d): เป้าหมาย → %s\nพื้นที่: %s\nDaily Raid วันนี้: %s (%d กำลังรบ) | NM: %s • EX: %s → %s",
					cSt.arcName,
					cSt.fighting,
					conqBest,
					if #secParts > 0 then table.concat(secParts, " | ") else "-",
					rSt.raidName,
					rSt.playersRaiding,
					if rSt.nightmareWon then "✓" else "·",
					if rSt.extinctionWon then "✓" elseif rSt.extLevelLocked then ("🔒Lv" .. tostring(rSt.extMinLevel)) else "·",
					raidNext
				))
			end)
			if not okSm then
				warn("[Newsoyes Loop3 SpecialModesCard]", errSm)
			end

			local okAc, errAc = pcall(function()
				local plan = computeAutoClearPlan()
				ensureUiIdentity()
				local nextLine = if plan.allDone
					then "🎉 เคลียร์ครบทุกด่านตามเป้าหมายแล้ว!"
					elseif plan.nextTarget then string.format("เป้าหมายถัดไป: %s (%s)", plan.nextTarget.name, plan.nextTarget.diffName)
					else "เป้าหมายถัดไป: รอปลดล็อกเลเวล/ด่าน"
				local header = string.format("ความคืบหน้า: %d / %d ด่าน (เหลือ %d)  |  %s", plan.cleared, plan.total, plan.remaining, nextLine)
				if #plan.mapLines > 0 then
					AutoClearCard:SetDesc(header .. "\n" .. table.concat(plan.mapLines, "\n"))
				else
					AutoClearCard:SetDesc(header)
				end
			end)
			if not okAc then
				warn("[Newsoyes Loop3 AutoClearCard]", errAc)
			end

			local okQt, errQt = pcall(function()
				local qSummary = getQuestStatusSummary()
				ensureUiIdentity()
				if #qSummary.lines > 0 then
					QuestTrackerCard:SetDesc(table.concat(qSummary.lines, "\n"))
				else
					QuestTrackerCard:SetDesc("ไม่พบข้อมูลเควส หรือรับรางวัลครบหมดแล้ว")
				end
			end)
			if not okQt then
				warn("[Newsoyes Loop3 QuestTrackerCard]", errQt)
			end

			-- Daily Trials Mythic & Conquest War Live Tracker
			local okTc, errTc = pcall(function()
				local mythicLine = if trialsMythicDone
					then "Daily Trials Mythic: ✓ รับโควตาของวันนี้ครบแล้ว!"
					elseif curMissionKey == "Stadium" then string.format("Daily Trials Mythic: ยังไม่รับวันนี้ (Wave %d / %d • โอกาส %d%%)", curWaveNum, targetMythicWave, mythicChance)
					else string.format("Daily Trials Mythic: ยังไม่รับวันนี้ (ลง THE GAUNTLET ถึง Wave %d • โอกาส %d%%)", targetMythicWave, mythicChance)

				local conqLine = "Conquest War: ไม่พบข้อมูลสงครามขณะนี้"
				local conqFolder = ReplicatedStorage:FindFirstChild("ZY_Conquest")
				if conqFolder then
					local arcName = tostring(conqFolder:GetAttribute("ArcName") or conqFolder:GetAttribute("Arc") or "CONQUEST")
					local fighting = tonumber(conqFolder:GetAttribute("Fighting")) or 0
					local isOn = conqFolder:GetAttribute("On") == true
					local isDone = conqFolder:GetAttribute("Done") == true
					local mapNames: { string } = {}
					if ConquestCfg and type(ConquestCfg.arc) == "function" then
						local okArc, arcData = pcall(ConquestCfg.arc, os.time())
						if okArc and type(arcData) == "table" and type(arcData.Maps) == "table" then
							mapNames = arcData.Maps
						end
					end
					local sectorParts: { string } = {}
					local totalSectors = math.max(#mapNames, 4)
					for idx = 1, totalSectors do
						local st = conqFolder:GetAttribute("State" .. tostring(idx))
						if st ~= nil then
							local mName = mapNames[idx] or ("Sector " .. tostring(idx))
							local share = tonumber(conqFolder:GetAttribute("Share" .. tostring(idx))) or 0
							local stStr = tostring(st)
							if stStr == "Open" then
								table.insert(sectorParts, string.format("%s: OPEN (%d%%)", mName, math.floor(share * 100 + 0.5)))
							elseif stStr == "Liberated" then
								table.insert(sectorParts, mName .. ": ✓")
							else
								table.insert(sectorParts, mName .. ": " .. stStr)
							end
						end
					end
					local headerState = if isDone then "DONE" elseif isOn then string.format("LIVE • กำลังรบ %d", fighting) else "PAUSED"
					conqLine = string.format("Conquest: %s (%s)", arcName, headerState)
					if #sectorParts > 0 then
						conqLine = conqLine .. "\n" .. table.concat(sectorParts, "  |  ")
					end
				end
				ensureUiIdentity()
				TrialsConquestCard:SetDesc(mythicLine .. "\n" .. conqLine)
			end)
			if not okTc then
				warn("[Newsoyes Loop3 TrialsConquestCard]", errTc)
			end

			task.wait(0.5)
		end
	end)

	Config.ArmTeleportQueue(entry.id)

	V37.safeNotify({
		Title = "Newsoyes Hub v" .. tostring(if ctx.Themes and ctx.Themes.VERSION then ctx.Themes.VERSION else "3.8.0") .. "  •  Operation Z-Day",
		Content = string.format("โหลดโปรไฟล์ '%s' สำเร็จ! (%s)", activeProfile, if isMissions then "Missions Mode" else "HQ Mode"),
		Icon = "crown",
		Duration = 4,
	})
end

return OperationZDay

end

-- >>> MODULE: games/spin_and_hide
__NEWSOYES_MODULES['games/spin_and_hide'] = function()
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

end

-- >>> MODULE: games/survival_games
__NEWSOYES_MODULES['games/survival_games'] = function()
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

end

-- >>> MODULE: games/universal
__NEWSOYES_MODULES['games/universal'] = function()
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

end

-- >>> MODULE: games/voxel_wars
__NEWSOYES_MODULES['games/voxel_wars'] = function()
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

end

-- >>> ENTRY: loader.luau
-- ============================================================
--  Newsoyes Hub v2.0 | Pro Multi-Game Loader
--  Team: Newsoyes
--  Entry point for both Bundled Single-File (dist/NewsoyesHub.luau)
--  and Modular Local / Remote GitHub Loading
-- ============================================================

-- (Optional) เมื่อคุณอัปโหลดโปรเจกต์ขึ้น GitHub ในอนาคต ให้วางลิงก์ Raw ที่นี่
-- เช่น "https://raw.githubusercontent.com/<user>/<repo>/main"
local REMOTE_BASE_URL = ""

local env = getfenv()
local liveState = rawget(env, "STATE") or (env :: any).STATE
local genv = getgenv()

if not game:IsLoaded() then
	pcall(function()
		game.Loaded:Wait()
	end)
end

local function ensureIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, 8)
	end
end
ensureIdentity()

-- Double-boot / race protection (prevents overlapping initializations on rapid reload or teleport)
local myBootSeq = (tonumber(genv.__NewsoyesBootSeq) or 0) + 1
genv.__NewsoyesBootSeq = myBootSeq

-- ล้างสคริปต์เก่าทุกเวอร์ชันก่อนเริ่มใหม่ (ป้องกันหน้าต่างและลูปซ้อนกัน)
for _, key in ipairs({ "__ZDayGymAutoCleanup", "__NewsoyesHubCleanup", "__NewsoyesMasterShutdown" }) do
	if type(genv[key]) == "function" then
		pcall(genv[key])
		genv[key] = nil
	end
end

local WINDUI_GUI_NAMES: { [string]: boolean } = {
	["WindUI"] = true,
	["WindUI/Notifications"] = true,
	["WindUI/Dropdowns"] = true,
	["WindUI/Tooltips"] = true,
}

local function destroyWindUIInstance(ui: any)
	if type(ui) ~= "table" then
		return
	end
	for _, field in ipairs({ "ScreenGui", "NotificationGui", "DropdownGui", "TooltipGui" }) do
		local gui = ui[field]
		if typeof(gui) == "Instance" and gui.Parent ~= nil then
			pcall(function()
				gui:Destroy()
			end)
		end
	end
end

local function purgeOrphanWindUIs()
	local roots: { Instance } = {}
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and typeof(hui) == "Instance" then
			table.insert(roots, hui)
		end
	end
	local okCore, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if okCore and typeof(coreGui) == "Instance" then
		table.insert(roots, coreGui)
	end
	for _, root in ipairs(roots) do
		local okChildren, children = pcall(function()
			return root:GetChildren()
		end)
		if okChildren and type(children) == "table" then
			for _, child in ipairs(children) do
				if child:IsA("ScreenGui") and (WINDUI_GUI_NAMES[child.Name] or child:GetAttribute("NewsoyesHubOwned") == true) then
					pcall(function()
						child:Destroy()
					end)
				end
			end
		end
	end
end

purgeOrphanWindUIs()

-- ระบบ Module Loader (รองรับทั้ง Bundled ใน dist/NewsoyesHub.luau, ไฟล์แยกในเครื่อง, และ GitHub HttpGet)
local bundledModules: { [string]: () -> any }? = rawget(env, "__NEWSOYES_MODULES")
local moduleCache: { [string]: any } = {}

local function requireModule(name: string): any
	if moduleCache[name] ~= nil then
		return moduleCache[name]
	end

	-- 1) Bundled single-file modules (เร็วสุด — อยู่ในไฟล์ dist/NewsoyesHub.luau แล้ว)
	if type(bundledModules) == "table" and type(bundledModules[name]) == "function" then
		local res = bundledModules[name]()
		moduleCache[name] = res
		return res
	end

	-- 2) Local executor workspace files (NewsoyesHub/src/<name>.luau)
	local localPath = "NewsoyesHub/src/" .. name .. ".luau"
	if type(isfile) == "function" and type(readfile) == "function" and isfile(localPath) then
		local src = readfile(localPath)
		local fn, err = loadstring(src, "@" .. name)
		if not fn then
			error("[Newsoyes Loader] Compile error in " .. name .. ": " .. tostring(err))
		end
		local res = fn()
		moduleCache[name] = res
		return res
	end

	-- 3) Remote GitHub fallback (ถ้าตั้งค่า REMOTE_BASE_URL ไว้)
	if REMOTE_BASE_URL ~= "" then
		local url = REMOTE_BASE_URL .. "/" .. name .. ".luau"
		local src = game:HttpGet(url)
		local fn, err = loadstring(src, "@" .. name)
		if not fn then
			error("[Newsoyes Loader] Remote compile error in " .. name .. ": " .. tostring(err))
		end
		local res = fn()
		moduleCache[name] = res
		return res
	end

	error("[Newsoyes Loader] Module not found: " .. name .. " (กรุณารันผ่าน dist/NewsoyesHub.luau หรือรัน python build.py ก่อน)")
end

-- โหลด Core Modules
local Maid = requireModule("core/maid")
local I18n = requireModule("core/i18n")
local Config = requireModule("core/config")
local Registry = requireModule("core/registry")
local Themes = requireModule("core/themes")
local HudOverlay = requireModule("core/hud_overlay")
local Webhook = requireModule("core/webhook")
local Companion = requireModule("core/companion")
local UniversalFeatures = requireModule("core/universal_features")
local Launcher = requireModule("core/launcher")

if type(Webhook) == "table" and type(Themes) == "table" and type(Themes.VERSION) == "string" then
	Webhook.Version = Themes.VERSION
end

local activeWindUI: any = nil

-- แคชซอร์สโค้ด WindUI ไว้ครั้งเดียว แล้วสร้างอินสแตนซ์ใหม่ทุกครั้งที่เปิดหน้าต่าง (ล้างของเก่าก่อนเสมอไม่ให้ซ้อนใน gethui)
local function createFreshWindUI(): any
	ensureIdentity()
	if activeWindUI ~= nil then
		destroyWindUIInstance(activeWindUI)
		activeWindUI = nil
	end
	local src = genv.__NewsoyesWindUISource
	if type(src) ~= "string" or #src < 1000 then
		local windUrl = "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
		local okHttp, fetched = pcall(function()
			return game:HttpGet(windUrl)
		end)
		if not okHttp or type(fetched) ~= "string" or #fetched < 1000 then
			task.wait(0.6)
			fetched = game:HttpGet(windUrl)
		end
		src = fetched
		genv.__NewsoyesWindUISource = src
	end
	local fn, err = loadstring(src, "@WindUI")
	if not fn then
		error("[Newsoyes Loader] Failed to compile WindUI: " .. tostring(err))
	end
	local ui = fn()
	if type(ui) == "table" then
		for _, field in ipairs({ "ScreenGui", "NotificationGui", "DropdownGui", "TooltipGui" }) do
			local gui = ui[field]
			if typeof(gui) == "Instance" then
				pcall(function()
					gui:SetAttribute("NewsoyesHubOwned", true)
				end)
			end
		end
	end
	Themes.RegisterAll(ui)
	activeWindUI = ui
	return ui
end

local globalCfg = Config.LoadGlobal()
I18n.SetLanguage(globalCfg.language or "TH")

-- จัดการเซสชันที่กำลังเปิดอยู่ (Launcher หรือ Game Hub)
local activeWindow: any = nil
local activeMaid: any = nil
local isShuttingDown = false
local teleportGuardConn: RBXScriptConnection? = nil

local function clearActiveSession(destroyWindUI: boolean?)
	ensureIdentity()
	if activeMaid then
		local m = activeMaid
		activeMaid = nil
		pcall(function()
			m:Destroy()
		end)
	end
	if activeWindow then
		local w = activeWindow
		activeWindow = nil
		if not w.Destroyed and type(w.Destroy) == "function" then
			pcall(function()
				w:Destroy()
			end)
		end
	end
	if destroyWindUI == true and activeWindUI ~= nil then
		local oldUi = activeWindUI
		activeWindUI = nil
		destroyWindUIInstance(oldUi)
	end
end

local function shutdownAll()
	if isShuttingDown then
		return
	end
	isShuttingDown = true
	if teleportGuardConn then
		pcall(function()
			if teleportGuardConn and teleportGuardConn.Connected then
				teleportGuardConn:Disconnect()
			end
		end)
		teleportGuardConn = nil
	end
	ensureIdentity()
	clearActiveSession(true)
	print("[Newsoyes Hub] ปิดการทำงานทั้งหมดเรียบร้อยแล้ว")
end

-- Anti-Crash Teleport Shield: tear down Drawings, RenderSteps, Highlights & Hooks BEFORE Roblox destroys the DataModel!
pcall(function()
	local lp = game:GetService("Players").LocalPlayer
	if lp and lp.OnTeleport then
		teleportGuardConn = lp.OnTeleport:Connect(function(tpState: Enum.TeleportState)
			if tpState == Enum.TeleportState.Started or tpState == Enum.TeleportState.InProgress then
				shutdownAll()
			end
		end)
	end
end)

genv.__NewsoyesMasterShutdown = shutdownAll
if type(liveState) == "table" and type(liveState.onCleanup) == "function" then
	liveState.onCleanup(shutdownAll)
end

-- สร้าง Context กลางสำหรับส่งให้ Launcher และทุกโมดูลเกม (1..100+ เกม)
local ctx: { [string]: any } = {}
genv.__NewsoyesCtx = ctx
ctx.WindUI = nil
ctx.Maid = Maid
ctx.I18n = I18n
ctx.Config = Config
ctx.Registry = Registry
ctx.Themes = Themes
ctx.HudOverlay = HudOverlay
ctx.Webhook = Webhook
ctx.Companion = Companion
ctx.UniversalFeatures = UniversalFeatures
ctx.LiveState = liveState
ctx.RequireModule = requireModule

ctx.ClearActiveSession = function()
	clearActiveSession(false)
end
ctx.ShutdownAll = shutdownAll
ctx.SetActiveWindow = function(win: any)
	activeWindow = win
end
ctx.SetActiveMaid = function(m: any)
	activeMaid = m
end

function ctx.OpenLauncher()
	if isShuttingDown then
		return
	end
	clearActiveSession(true)
	ctx.WindUI = createFreshWindUI()
	ctx.GameEntry = nil
	ctx.RequestedProfile = nil
	Launcher.Open(ctx)
end

function ctx.LaunchGame(gameId: string, requestedProfile: string?)
	if isShuttingDown then
		return
	end
	local entry = Registry.GetById(gameId)
	if not entry then
		warn("[Newsoyes Hub] ไม่พบโมดูลเกม:", tostring(gameId))
		if ctx.WindUI then
			ctx.WindUI:Notify({
				Title = "Newsoyes Hub",
				Content = "ไม่พบโมดูลเกม: " .. tostring(gameId),
				Icon = "triangle-alert",
				Duration = 3,
			})
		end
		return
	end

	clearActiveSession(true)
	ctx.WindUI = createFreshWindUI()
	ctx.GameEntry = entry
	ctx.RequestedProfile = requestedProfile

	local ok, modOrErr = pcall(requireModule, entry.module)
	if not ok or type(modOrErr) ~= "table" or type(modOrErr.Init) ~= "function" then
		warn("[Newsoyes Hub] โหลดเกมไม่สำเร็จ:", modOrErr)
		if ctx.WindUI then
			ctx.WindUI:Notify({
				Title = "Load Error",
				Content = "โหลด " .. entry.name .. " ไม่สำเร็จ: " .. tostring(modOrErr),
				Icon = "triangle-alert",
				Duration = 4,
			})
		end
		Launcher.Open(ctx)
		return
	end

	local initOk, initErr = pcall(modOrErr.Init, ctx)
	if not initOk then
		warn("[Newsoyes Hub] Init error in " .. entry.id .. ":", initErr)
		if ctx.WindUI then
			ctx.WindUI:Notify({
				Title = "Init Error",
				Content = tostring(initErr),
				Icon = "triangle-alert",
				Duration = 4,
			})
		end
	end
end

-- ตัดสินใจตอนเริ่มรัน:
-- 1) ถ้าเพิ่งวาร์ปข้ามแมพ (HQ <-> Missions) และมีเกมค้างจาก Teleport Queue -> เข้าเกมนั้นทันที
-- 2) ถ้าตรวจเจอเกมปัจจุบันและผู้ใช้ตั้ง Auto-Load ไว้ -> เข้าเกมนั้นทันที
-- 3) นอกนั้นเปิดหน้า Game Launcher (ไฮไลต์เกมปัจจุบันด้านบนสุด + ค้นหาได้)
-- ถ้ามีอินสแตนซ์ใหม่กว่าเริ่มรันแซงขึ้นมาแล้ว ให้หยุดทันทีเพื่อไม่ให้เปิดซ้อน
if genv.__NewsoyesBootSeq ~= myBootSeq then
	shutdownAll()
	return
end

local forcedGameId = genv.__NewsoyesForceGameId
genv.__NewsoyesForceGameId = nil

if type(forcedGameId) == "string" and Registry.GetById(forcedGameId) then
	ctx.LaunchGame(forcedGameId)
else
	local detected = Registry.DetectCurrentGame()
	if detected and globalCfg.autoLoadGames and globalCfg.autoLoadGames[detected.id] == true then
		ctx.LaunchGame(detected.id)
	else
		ctx.OpenLauncher()
	end
end

print("[Newsoyes Hub v" .. tostring(Themes.VERSION or "3.11.0") .. "] โหลดสำเร็จโดย Team Newsoyes!")

