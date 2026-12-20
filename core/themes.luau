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
