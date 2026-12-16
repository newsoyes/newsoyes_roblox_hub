-- ============================================================
--  Newsoyes Hub | 1-Line GitHub Cloud Auto-Updater Loader
--  Team: Newsoyes
--  วิธีใช้เมื่อคุณอัปโหลดโฟลเดอร์นี้ขึ้น GitHub:
--    1. แก้ GITHUB_REPO เป็น "<ชื่อบัญชี>/<ชื่อรีโป>" เช่น "newsoyes/newsoyes-hub"
--    2. แจกคำสั่งเดียวนี้ให้ทีมใช้ได้ตลอดชีพ:
--       loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/cloud_loader.luau"))()
--    3. ทุกครั้งที่คุณเพิ่มเกมที่ 2..100+ แล้วรัน python build.py + git push
--       ผู้ใช้ทุกคนจะได้เวอร์ชันใหม่ + แจ้งเตือน Changelog ทันทีโดยไม่ต้องแก้สคริปต์!
-- ============================================================

local GITHUB_REPO = "newsoyes/newsoyes_roblox_hub"
local GITHUB_BRANCH = "main"

local HttpService = game:GetService("HttpService")
local BASE_URL = string.format("https://raw.githubusercontent.com/%s/%s", GITHUB_REPO, GITHUB_BRANCH)
local MANIFEST_URL = BASE_URL .. "/manifest.json"
local BUNDLE_URL = BASE_URL .. "/dist/NewsoyesHub.luau"
local CACHE_VERSION_FILE = "NewsoyesHub/last_seen_version.txt"

if GITHUB_REPO == "YOUR_GITHUB_USER/YOUR_REPO_NAME" then
	warn("[Newsoyes Cloud] กรุณาแก้ค่า GITHUB_REPO ใน cloud_loader.luau ก่อนใช้งานแบบออนไลน์ (ตอนนี้สามารถรัน dist/NewsoyesHub.luau ในเครื่องได้ทันที)")
	return
end

-- 1) ดึง manifest.json เพื่อตรวจสอบเวอร์ชันล่าสุดและจำนวนเกมทั้งหมด
local okManifest, rawManifest = pcall(function()
	return game:HttpGet(MANIFEST_URL)
end)

local latestVersion = "unknown"
local gamesCount = 0
if okManifest and type(rawManifest) == "string" then
	local decOk, manifest = pcall(function()
		return HttpService:JSONDecode(rawManifest)
	end)
	if decOk and type(manifest) == "table" then
		latestVersion = tostring(manifest.version or "unknown")
		if type(manifest.games) == "table" then
			gamesCount = #manifest.games
		end
		-- เช็กว่าเพิ่งอัปเดตเวอร์ชันใหม่หรือไม่
		if type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function" then
			local prev = if isfile(CACHE_VERSION_FILE) then readfile(CACHE_VERSION_FILE) else ""
			if prev ~= latestVersion then
				pcall(writefile, CACHE_VERSION_FILE, latestVersion)
				print(string.format("[Newsoyes Cloud] อัปเดตเป็นเวอร์ชัน v%s (%d เกม) แล้ว!", latestVersion, gamesCount))
			end
		end
	end
end

-- 2) โหลดและรัน dist/NewsoyesHub.luau เวอร์ชันล่าสุด + แคชไว้สำหรับ queue_on_teleport
local okBundle, bundleSrc = pcall(function()
	return game:HttpGet(BUNDLE_URL)
end)

if not okBundle or type(bundleSrc) ~= "string" or #bundleSrc < 100 then
	error("[Newsoyes Cloud] ไม่สามารถดาวน์โหลด NewsoyesHub.luau ได้: " .. tostring(bundleSrc))
end

if type(writefile) == "function" then
	pcall(function()
		if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("NewsoyesHub") then
			makefolder("NewsoyesHub")
		end
		writefile("NewsoyesHub/autoload_bundle.luau", bundleSrc)
	end)
end

local fn, compileErr = loadstring(bundleSrc, "@NewsoyesHub_Cloud")
if not fn then
	error("[Newsoyes Cloud] Compile error: " .. tostring(compileErr))
end
fn()
