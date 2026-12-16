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
