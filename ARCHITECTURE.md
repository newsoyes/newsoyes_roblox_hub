# Newsoyes Hub — Architecture & Developer / AI Reference

เอกสารนี้อธิบายสถาปัตยกรรมทั้งหมดของโปรเจกต์ `C:\Users\newsoyes\Desktop\sctip_roblox` เพื่อให้ทีมงานและ AI ในเซสชันถัดไปเข้าใจโครงสร้าง ระบบบิลด์ Lifecycle และข้อควรระวัง (quirks) ของเกมและ Executor ทันทีโดยไม่ต้องรื้อค้นใหม่ทั้งหมด

---

## 1. โครงสร้างโฟลเดอร์ (Directory Layout)

```text
sctip_roblox/
├── build.py                # Bundler: รวม core/* + games/* + loader.luau -> dist/NewsoyesHub.luau + manifest.json + ซิงก์เข้า Real
├── new_game.py             # CLI สร้างโมดูลเกมใหม่ใน games/ และลงทะเบียนใน core/registry.luau
├── loader.luau             # Entrypoint หลัก (Lifecycle, Double-boot guard, WindUI loader, ctx, LaunchGame)
├── l.lua                   # ตัวรันสั้น 1 บรรทัด Smart-SHA Cloud Loader (ไม่ติดแคช CDN 5 นาที)
├── cloud_loader.luau       # ตัวโหลด GitHub Cloud Auto-Updater (ระบบ Smart-SHA เดียวกับ l.lua)
├── manifest.json           # ข้อมูลเวอร์ชัน + รายชื่อเกมที่ build.py สร้างให้อัตโนมัติ
├── README.md               # คู่มือใช้งานเร็ว (Quick Start)
├── ARCHITECTURE.md         # เอกสารสถาปัตยกรรมฉบับสมบูรณ์ (ไฟล์นี้)
├── core/                   # โมดูลระบบกลางของ Hub (โหลดตามลำดับ CORE_ORDER ใน build.py)
│   ├── maid.luau               # จัดการ Connections, RenderSteps, Drawings, Overrides, Tasks (ไม่มี :GiveTask!)
│   ├── i18n.luau               # ระบบแปลภาษา TH / EN
│   ├── config.luau             # Multi-Profile JSON Config (NewsoyesHub/configs/<game>/<profile>.json) + Share Codes + Teleport Queue
│   ├── registry.luau           # ทะเบียนเกมทั้งหมด (DetectCurrentGame จาก game.GameId / game.PlaceId + Search)
│   ├── themes.luau             # 3 ธีมเฉพาะทีม + VERSION + CHANGELOG
│   ├── hud_overlay.luau        # Mini-HUD Watermark มุมจอ + Crosshair (ใช้ฟอนต์อังกฤษล้วนใน subtitle!)
│   ├── webhook.luau            # Discord Webhook Embeds
│   ├── companion.luau          # WebSocket Client เชื่อมกับ dashboard/server.py
│   ├── universal_features.luau # Movement, Visuals, Server, Config/Profiles, Switch Game, Unload
│   └── launcher.luau           # หน้าเลือกเกม (Detected Card + Quick Launch Buttons + Search/Dropdown)
├── games/                  # โมดูลเฉพาะแต่ละเกม (ต้อง return { Init = function(ctx) ... end })
│   ├── dropzone_br.luau        # Dropzone Battle Royale (Universe 10769850944: Lobby/KOBALT/Deathmatch)
│   ├── operation_zday.luau     # Operation Z-Day (Universe 10774046818)
│   ├── voxel_wars.luau         # Voxel Wars (Universe 10773416193, Place 78884249003161)
│   ├── fbi_raid_defense.luau   # FBI Raid Defense (Universe 10777898685)
│   ├── survival_games.luau     # Survival Games (Universe 10777148863)
│   ├── spin_and_hide.luau      # Spin and Hide (Universe 10775439496)
│   └── universal.luau          # Universal Hub (Fallback สำหรับทุกแมพ)
├── dashboard/              # Local Companion + Real-time HTTP Server
│   ├── server.py               # Pure Python asyncio HTTP + WebSocket (Port 8765) + /loader + /manifest.json
│   └── index.html              # Web Companion UI
├── dist/
│   └── NewsoyesHub.luau        # ไฟล์ Bundle เดียวพร้อมรัน (ห้ามแก้ตรงนี้ ให้แก้ core/ หรือ games/ แล้วรัน python build.py)
└── legacy/                 # สคริปต์รุ่นเก่าที่แยกเก็บไว้ (ไม่ถูกรวมใน build.py)
```

---

## 2. ระบบ Build & Auto-Sync (`build.py`)

เมื่อรัน `python build.py`:
1. อ่านไฟล์ใน `CORE_ORDER` (`core/maid` ... `core/launcher`) และทุกไฟล์ใน `games/*.luau`
2. แปลง `export type ` -> `type ` (เพราะถูกรวมเป็นฟังก์ชันใน `__NEWSOYES_MODULES`)
3. ครอบแต่ละไฟล์ด้วย `__NEWSOYES_MODULES['<key>'] = function() ... end` แล้วต่อท้ายด้วย `loader.luau`
4. เขียนผลลัพธ์ลง `dist/NewsoyesHub.luau` และสร้าง `manifest.json` จาก `core/registry.luau`
5. **Auto-Sync เข้า Real Executor:** หากพบ `%LOCALAPPDATA%\Real`:
   - คัดลอกไปยัง `%LOCALAPPDATA%\Real\workspace\NewsoyesHub\autoload_bundle.luau`
   - คัดลอกไปยัง `%LOCALAPPDATA%\Real\scripts\MCP\NewsoyesHub.luau`
6. **Guard Checks ใน `build.py`:**
   - ห้ามมี `export type` หลงเหลือในไฟล์รวม
   - ห้ามมี `workspace.ZY_*` แบบ direct index ในโค้ด (ป้องกันเกม Operation Z-Day)

> **กฎเหล็ก:** แก้เฉพาะไฟล์ใน `core/`, `games/`, `loader.luau` เท่านั้น แล้วรัน `python build.py` เสมอ ห้ามแก้ `dist/NewsoyesHub.luau` โดยตรง

---

## 3. Boot Flow & Lifecycle (`loader.luau`)

1. **Double-boot protection:** เพิ่มค่า `getgenv().__NewsoyesBootSeq` และเรียก cleanup ของอินสแตนซ์เก่า (`__NewsoyesMasterShutdown`, `purgeOrphanWindUIs()`) เพื่อไม่ให้ GUI/Loop ซ้อนกัน
2. **Module Loader (`requireModule`):** โหลดตามลำดับ:
   - `__NEWSOYES_MODULES` (ใน bundle) -> `NewsoyesHub/src/<name>.luau` (ใน workspace) -> `REMOTE_BASE_URL`
3. **WindUI Fresh Instance (`createFreshWindUI`):** WindUI จะพังหากเรียก `Window:Destroy()` แล้วใช้ table เดิมซ้ำ จึงแคชซอร์สโค้ดไว้ที่ `getgenv().__NewsoyesWindUISource` แล้ว `loadstring()` ใหม่ทุกครั้งที่เปิดหน้าต่าง
4. **การเลือกเปิดหน้าต่างตอนเริ่ม:**
   - ถ้ามี `getgenv().__NewsoyesForceGameId` (จาก Teleport Queue) -> เปิดเกมนั้นทันที
   - ถ้า `Registry.DetectCurrentGame()` เจอเกมที่ผู้ใช้เปิด `autoLoadGames[id] = true` -> เปิดเกมนั้นทันที
   - นอกนั้น -> เปิดหน้า **Launcher** (`core/launcher.luau`) ให้ผู้ใช้เลือกเกมจากปุ่ม Quick Launch หรือ Search/Dropdown

---

## 4. Real-Time 1-Line Loader

### A) Local Real-Time Loader (`dashboard/server.py`)
`dashboard/server.py` (พอร์ต `8765`) ให้บริการ endpoint แบบ `Cache-Control: no-store`:
- `GET /loader` (หรือ `/NewsoyesHub.luau`) -> ส่งไฟล์ `dist/NewsoyesHub.luau` ล่าสุดทันที
- `GET /manifest.json` -> ส่ง `manifest.json`
- คำสั่งรัน 1 บรรทัด (ได้เวอร์ชันใหม่ทันทีหลังรัน `python build.py`):
  ```lua
  loadstring(game:HttpGet("http://127.0.0.1:8765/loader"))()
  ```
- หรืออ่านจากไฟล์ local โดยตรง:
  ```lua
  loadstring(readfile("NewsoyesHub/autoload_bundle.luau"))()
  ```

### B) GitHub Short Cloud Loader (`l.lua` & `cloud_loader.luau`)
ตั้งค่าชี้ไปที่ `newsoyes/newsoyes_roblox_hub` ใช้ระบบ **Smart SHA Cache-Buster** (เช็ก commit SHA ล่าสุดผ่าน GitHub Git Ref API แล้วดึง `dist/NewsoyesHub.luau` ตาม SHA นั้นทันที ไม่ติดแคช 5 นาที พร้อมแคชลงเครื่อง):
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/newsoyes/newsoyes_roblox_hub/main/l.lua"))()
```

---

## 5. ข้อควรระวังสำคัญของ Executor & เกม (Critical Quirks)

### Real Executor Quirks
- **`setthreadidentity(8)` capability quirk:** การเรียกฟังก์ชันของ ModuleScript ในเกมที่ไปเรียก Instance method จาก executor coroutine อาจทำให้สิทธิ์ Plugin หาย (ทั้งที่ `getthreadidentity()` ยังคืน 8) จนเขียน `gethui()` / `CoreGui` ไม่ได้ — ให้เรียก `setthreadidentity(8)` หลังเรียก module เกมทุกครั้ง และห่อ UI update ด้วย `pcall`
- **`Maid` API (`core/maid.luau`):** ใช้ `maid:Connect(signal, fn)`, `maid:BindRenderStep(name, priority, fn)`, `maid:Add(fn)`, `maid:AddDrawing(type, props)`, `maid:Spawn(fn)` — **ไม่มี** `maid:GiveTask`
- **WindUI Lucide Icons:** ห้ามใส่ชื่อไอคอนที่ไม่มีใน Lucide เวอร์ชันใหม่ของ WindUI เพราะ `Toggle` จะ crash (`attempt to index nil with number`)
- **Mini-HUD (`core/hud_overlay.luau`):** ฟอนต์ไม่รองรับอักษรไทย (จะขึ้นเป็น ``) ดังนั้น `overlay.SetSubtitle(...)` ต้องเป็นภาษาอังกฤษล้วน
- **Real `build-script-index`:** การสั่ง decompile ทั้งเกมพร้อมกันอาจทำให้ Luau VM ของเกมค้างได้ ให้ใช้ `get-script-content` เฉพาะสคริปต์ที่ต้องการ หรือ `get-data-by-code` แบบเจาะจง

### Voxel Wars (`games/voxel_wars.luau`) Ground Truth
- **Universe / Place:** `universeId = 10773416193`, `placeId = 78884249003161`
- **Lobby & Pick Team:**
  - คนอยู่ Lobby มี `LocalPlayer.Team == nil` หรือ `Neutral == true`
  - วงเลือกทีมจริง: `Workspace.SkyLobby.RingBlues` และ `Workspace.SkyLobby.RingReds`
  - Remote เลือกทีมจริง: `ReplicatedStorage.Game.Remotes.PickTeam:FireServer("Blues" | "Reds")` (`MatchEvent` ส่ง `"teamRefused"` เมื่อทีมเต็ม)
- **Bots (`Workspace.BotRigs` & `ReplicatedStorage.Bots.Roster`):**
  - `BotRig.Humanoid.Health` บน client **ค้างที่ `100` ตลอด** (แม้บอทตายแล้ว) ต้องเช็ค `rig:GetAttribute("Alive") ~= false` และ `Roster["B" .. BotId]:GetAttribute("Downed") ~= true`
  - `BotRig.HumanoidRootPart.CanQuery == false`! ห้ามเล็ง `HumanoidRootPart` ของบอท ให้ใช้ `Head`, `UpperTorso`, หรือ `LowerTorso` (`CanQuery == true`)
- **Spawn Shield & FFA:**
  - `Protected` attribute (`== true`) หรือ `ForceField` = อมตะช่วงเกิด
  - `ReplicatedStorage.Game:GetAttribute("GunGame") == true` = โหมด FFA (ทุกคนเป็นศัตรู)
- **Background Safe Input:**
  - ห้ามใช้ `mouse1press` / `mouse2press` / `keypress` เป็นค่าเริ่มต้นเพราะทำให้จอ Roblox กระพริบเวลาผู้ใช้สลับไปทำงานอื่น ให้ใช้ `TouchControls.actionsOf(tool)` (`startFire`, `stopFire`, `setAim`, `reload`) และ `Movement.autoSprint` แทน
- **Vehicles / Tanks:**
  - ตรวจจับคนขับรถจาก `Humanoid.Sit == true`, `Humanoid.SeatPart ~= nil` และระยะใกล้ `Workspace.VehicleHulls` (ที่ `Culled ~= true`)
  - ปืนปกติยิงรถถังไม่เข้า ให้บอทใช้ `RocketLauncher` (`Loaded == true`) หรือหลบรถถัง
- **Movement (`ReplicatedStorage.Voxel.Movement`):**
  - `VoxelMovement` เขียน `Humanoid.WalkSpeed` ที่ `RenderPriority.Input + 1` จึงต้องเขียน `WalkSpeed` ทับที่ `Camera + 10` หากต้องการ Speed Boost
- **Honeypot Remotes (ห้ามยิงเด็ดขาด!):**
  - `Voxel.Remotes`: `applydamage`, `hitplayer`, `setwalkspeed`, `teleportplayer`, `togglegod`, `refillammo`, `spawncar`, `espupdate`, `aimassisttarget`, `playerpositions`, `getenemydata`
  - `Game.Remotes`: `grantscrap`, `adminpanel`, `addxp`, `setplayerlevel`, `unlockall`, `redeemcode`, `CheatFlag`

### Dropzone Battle Royale (`games/dropzone_br.luau`) Ground Truth
- **Universe / Places:** `universeId = 10769850944`, `Lobby = 97410220632721`, `KOBALT = 116409709288055`, `Deathmatch = 120106997279538`
- **Entities (`Workspace.Live`):** ทั้งคนและบอทอยู่ใน `Workspace.Live` แยกด้วย `IsBot`, `TeamId`, `Eliminated`, `Knocked`, `Deploy`, `HelmetLevel`, `VestLevel`, `Equipped`
- **Camera & Ballistics:** `CameraClientService.setViewAngles(yawDeg, pitchDeg)` ใช้หน่วยองศาตรงกับ `atan2(-look.X, -look.Z)` และ `asin(look.Y)`; `WeaponClientService.fireOne()` ยกวิถีตาม `WeaponStats.zeroAngle(stats, zeroing)` อัตโนมัติ (Gravity = `27.25`, `MetersPerStud = 0.36`) จึงต้องหักล้าง `zeroAngle` ออกเมื่อคำนวณเผื่อกระสุนตก
- **Safe Recoil/Spread/Input:** คุมแรงดีดผ่าน `maid:Override` บน `CameraClientService.addRecoil/kick/shake` + `VehicleClientService.addRecoil`, คุมความบานผ่าน `WeaponStats.spreadOf`, ยิงอัตโนมัติผ่าน `InputClientService.trigger("Fire", "Begin"|"End")`
- **Honeypot Remotes (ห้ามยิงเด็ดขาด!):**
  - `ReplicatedStorage.Shared.AdminTools` (`Utilities.Net.Remotes`): `AdminCommand`, `GiveItem`, `AddCurrency`, `SetPlayerStat`, `DevSpawnVehicle`, `KillPlayer`, `GetAdminKey`
