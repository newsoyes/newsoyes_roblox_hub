# 👑 Newsoyes Hub v3.11.0 (Flagship Edition) — Team Newsoyes

แพลตฟอร์มรวมสคริปต์ Roblox แบบ Modular ที่รวม **7 โมดูลเกมไว้ในไฟล์เดียว** พร้อมระบบ **Smart-SHA 1-Line Cloud Loader** (อัปเดตทันทีไม่ติดแคช 5 นาที), **Game Selector Launcher**, **3 ธีมเฉพาะทีม**, **Mini-HUD**, **Multi-Profile JSON Config**, และ **Local WebSocket Companion**

### เกมที่รองรับ (7 โมดูล)
1. **Dropzone Battle Royale** (`KOBALT` / `Deathmatch` / `Lobby`) — AC-Safe Vehicle Driver Lock + Ballistics Lead + Smart Weapon/Attach/Crate Auto-Loot + No-Sway/Full-Auto + 360° Threat/Hit HUD + Zone/Vehicle 2D Radar + 1-Click Presets & Snow-Contrast Palettes
2. **Operation Z-Day** — HQ Gym + Free Rush + Implants Reforge Suite + Xmas Tree Daily + Meta Loadout + Auto-Daily + 360° Kiting & Combat
3. **Voxel Wars** — Aim Lock + Bullet Drop + No-Recoil + Auto-Fire/ADS/Reload + Auto-Walk Bot + Auto Lobby Team + Players/Bots ESP + Radar
4. **FBI Raid Defense** — Priority Player Lock + Aim Lock (NPC/Zombie/Juggernaut/Krampus/Drone) + Gun Overdrive + Auto-Heal/Claim/Bot + ESP/Radar
5. **Survival Games** — Aim Lock + Kill Aura + Auto-Eat + Auto-Loot Chests/Pickups + Auto-Forage + Loot/Hunt Bot + ESP + 2D Radar
6. **Spin and Hide** — Role-Aware Hard Sticky Aim Lock + Auto-Assassinate/Melee + Auto-Dodge Shooter + Floor Gun ESP + 8-Corner Role ESP/Radar + Auto Rewards
7. **Universal Hub** — Movement, ESP, Visuals, Anti-AFK & Server Tools (ใช้ได้ทุกแมพ)

---

## รันแบบสั้น 1 บรรทัด (ได้เวอร์ชันล่าสุดทันที!)

### วิธีที่ 1: Short Cloud Loader ผ่าน GitHub (แนะนำ — รันได้จากทุกเครื่อง, อัปเดต 0 วินาทีหลัง push!)
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/newsoyes/newsoyes_roblox_hub/main/l.lua"))()
```
*(เช็ก commit SHA ล่าสุดอัตโนมัติ ไม่ติดแคช 5 นาทีของ GitHub Raw + แคชลงเครื่องเปิดไวทันทีเมื่อไม่มีอัปเดตใหม่ + มี fallback ออฟไลน์)*

*(ลิงก์เดิม `cloud_loader.luau` ก็อัปเกรดเป็น Smart SHA แล้วเช่นกัน)*
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/newsoyes/newsoyes_roblox_hub/main/cloud_loader.luau"))()
```

### วิธีที่ 2: ผ่าน Local Server (`dashboard/server.py`) — ทดสอบในเครื่องก่อน push
1. เปิดเซิร์ฟเวอร์ในเครื่อง:
   ```powershell
   python dashboard/server.py
   ```
2. รันใน Executor:
   ```lua
   loadstring(game:HttpGet("http://127.0.0.1:8765/loader"))()
   ```

### วิธีที่ 3: อ่านไฟล์ Local ตรงๆ (ไม่ต้องใช้เน็ต)
```lua
loadstring(readfile("NewsoyesHub/autoload_bundle.luau"))()
```

---

## โครงสร้างโปรเจกต์

- `l.lua` — ตัวรันสั้น 1 บรรทัด Smart-SHA Cloud Loader (อัปเดตทันที + แคชในเครื่อง)
- `cloud_loader.luau` — ตัวโหลด GitHub Cloud (ซิงก์ระบบเดียวกับ `l.lua`)
- `build.py` — บิลด์ `core/*` + `games/*` + `loader.luau` เป็น [dist/NewsoyesHub.luau](dist/NewsoyesHub.luau) + `manifest.json` และซิงก์เข้า Real
- `new_game.py` — CLI สร้างเกมใหม่ใน `games/` + ลงทะเบียนใน `core/registry.luau`
- `core/` — ระบบหลัก (Maid, I18n, Config, Registry, Themes, HudOverlay, Webhook, Companion, UniversalFeatures, Launcher)
- `games/` — โมดูลเฉพาะแต่ละเกม (`dropzone_br.luau`, `operation_zday.luau`, `voxel_wars.luau`, `fbi_raid_defense.luau`, `survival_games.luau`, `spin_and_hide.luau`, `universal.luau`)
- `dashboard/` — เซิร์ฟเวอร์ Python (`server.py`) สำหรับ Web Companion UI + Real-time `/loader`
- `legacy/` — สคริปต์รุ่นเก่าที่แยกเก็บไว้
- [ARCHITECTURE.md](ARCHITECTURE.md) — เอกสารสถาปัตยกรรม, Lifecycle, และ Quirks ของเกม/Executor

---

## คำสั่งใช้งานเร็ว

- **บิลด์ไฟล์เดียว & อัปเดต `manifest.json` + ซิงก์เข้า Real:**
  ```powershell
  python build.py
  ```
- **เพิ่มเกมใหม่ใน 1 คำสั่ง:**
  ```powershell
  python new_game.py <game_id> "<Game Name>" <universeId> <placeId> "<Category>"
  ```
- **เปิด Web Companion Dashboard + Real-Time `/loader`:**
  ```powershell
  python dashboard/server.py
  ```
  เปิดหน้า Dashboard ได้ที่ `http://localhost:8765`
