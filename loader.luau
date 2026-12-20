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
