# 👑 Newsoyes Hub v3.8.0 (Flagship Edition) — Team Newsoyes

แพลตฟอร์มรวมสคริปต์ Roblox แบบ Modular ที่รวม **Operation Z-Day**, **Voxel Wars**, และ **Universal Hub** ไว้ในไฟล์เดียว พร้อมหน้า **Game Selector Launcher**, **3 ธีมเฉพาะทีม**, **Mini-HUD**, **Multi-Profile JSON Config**, **Local WebSocket Companion + Real-Time 1-Line `/loader`**, และ **Cloud Auto-Updater**

---

## รันแบบสั้น 1 บรรทัด (Real-Time อัปเดตทันที)

### วิธีที่ 1: Cloud Auto-Updater ผ่าน GitHub (รันได้จากทุกเครื่อง!)
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/newsoyes/newsoyes_roblox_hub/main/cloud_loader.luau"))()
```
*(หรือโหลดตัว Bundle ตรงๆ)*
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/newsoyes/newsoyes_roblox_hub/main/dist/NewsoyesHub.luau"))()
```

### วิธีที่ 2: ผ่าน Local Server (`dashboard/server.py`) — อัปเดตเรียลไทม์ในเครื่องทันทีหลังบิลด์!
1. เปิดเซิร์ฟเวอร์ทิ้งไว้ในเครื่อง:
   ```powershell
   python dashboard/server.py
   ```
2. รันคำสั่งนี้ใน Executor (ได้เวอร์ชันใหม่ทุกครั้งทันทีหลังรัน `python build.py`):
   ```lua
   loadstring(game:HttpGet("http://127.0.0.1:8765/loader"))()
   ```

### วิธีที่ 3: อ่านไฟล์ Local ตรงๆ (ไม่ต้องเปิด Server / ไม่ต้องใช้เน็ต)
```lua
loadstring(readfile("NewsoyesHub/autoload_bundle.luau"))()
```

### วิธีที่ 3: รันไฟล์ Bundle เต็มตรงๆ
รันไฟล์ [dist/NewsoyesHub.luau](dist/NewsoyesHub.luau) (ถูกซิงก์เข้า `Real/scripts/MCP/NewsoyesHub.luau` อัตโนมัติทุกครั้งที่บิลด์)

---

## โครงสร้างโปรเจกต์

- `build.py` — บิลด์ `core/*` + `games/*` + `loader.luau` เป็น [dist/NewsoyesHub.luau](dist/NewsoyesHub.luau) + `manifest.json` และซิงก์เข้า Real
- `new_game.py` — CLI สร้างเกมใหม่ใน `games/` + ลงทะเบียนใน `core/registry.luau`
- `core/` — ระบบหลัก (Maid, Config, Registry, Launcher, Themes, HudOverlay, Companion, UniversalFeatures)
- `games/` — สคริปต์เฉพาะเกม (`operation_zday.luau`, `voxel_wars.luau`, `universal.luau`)
- `dashboard/` — เซิร์ฟเวอร์ Python (`server.py`) สำหรับ Web Companion UI + Real-time `/loader`
- `legacy/` — สคริปต์รุ่นเก่าที่แยกเก็บไว้
- [ARCHITECTURE.md](ARCHITECTURE.md) — **เอกสารอธิบายสถาปัตยกรรม, Lifecycle, และ Quirks ของเกม/Executor สำหรับนักพัฒนาและ AI**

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
