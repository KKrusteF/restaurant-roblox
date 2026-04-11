RESTAURANT TYCOON - Setup Guide
================================

PROJECT STRUCTURE
-----------------
RestaurantTycoon/
├── default.project.json          <- Rojo project config
├── src/
│   ├── server/                   <- ServerScriptService
│   │   ├── Main.server.lua       <- Server entry point (Script)
│   │   ├── DataStoreHandler.lua  <- Save/load system (ModuleScript)
│   │   ├── TycoonManager.lua     <- Core tycoon logic (ModuleScript)
│   │   └── IncomeGenerator.lua   <- Income system (ModuleScript)
│   ├── client/                   <- StarterPlayerScripts
│   │   ├── ClientMain.client.lua <- Client entry point (LocalScript)
│   │   └── MainHUD.lua           <- GUI module (ModuleScript)
│   └── shared/                   <- ReplicatedStorage > Modules
│       ├── TycoonConfig.lua      <- Game configuration (ModuleScript)
│       └── DataTemplate.lua      <- Default player data (ModuleScript)


METHOD 1: Rojo (Recommended)
-----------------------------
1. Install Rojo: https://rojo.space
2. Install the Rojo plugin in Roblox Studio
3. Open a terminal in this folder
4. Run: rojo serve
5. In Roblox Studio, click Connect in the Rojo plugin
6. Press Play to test

METHOD 2: Manual Setup in Roblox Studio
-----------------------------------------
1. Open Roblox Studio, create a new Baseplate place
2. DELETE the default Baseplate part from Workspace

3. In ReplicatedStorage:
   - Create a Folder named "Modules"
   - Inside Modules, create ModuleScript "TycoonConfig"
     → Paste content from src/shared/TycoonConfig.lua
   - Inside Modules, create ModuleScript "DataTemplate"
     → Paste content from src/shared/DataTemplate.lua

4. In ServerScriptService:
   - Create a Folder named "Server"
   - Inside Server, create Script "Main"
     → Paste content from src/server/Main.server.lua
   - Inside Server, create ModuleScript "DataStoreHandler"
     → Paste content from src/server/DataStoreHandler.lua
   - Inside Server, create ModuleScript "TycoonManager"
     → Paste content from src/server/TycoonManager.lua
   - Inside Server, create ModuleScript "IncomeGenerator"
     → Paste content from src/server/IncomeGenerator.lua

5. In StarterPlayer > StarterPlayerScripts:
   - Create a Folder named "Client"
   - Inside Client, create LocalScript "ClientMain"
     → Paste content from src/client/ClientMain.client.lua
   - Inside Client, create ModuleScript "MainHUD"
     → Paste content from src/client/MainHUD.lua

6. Enable API Services:
   Game Settings > Security > Enable Studio Access to API Services
   (Required for DataStore testing in Studio)

7. Press Play to test!


HOW IT WORKS
------------
1. Players spawn in the lobby
2. Walk to a green glowing sphere to claim a restaurant plot
3. Step on colored purchase buttons to buy equipment:
   - Green = Tier 1 (Basic Kitchen, $0 - $2K)
   - Blue = Tier 2 (Expanded, $3K - $15K)
   - Purple = Tier 3 (Decorations, $20K - $100K)
   - Gold = Tier 4 (Expansion, $150K+)
4. Equipment generates income every 5 seconds automatically
5. Buy all 25 items → Click REBIRTH button for permanent multiplier
6. Data saves automatically every 60 seconds


CUSTOMIZATION
-------------
- Equipment stats/prices: Edit TycoonConfig.lua
- Starting money: Edit DataTemplate.lua (money field)
- Plot count: Change MAX_PLOTS in TycoonConfig.lua (default: 8)
- Income speed: Change INCOME_TICK in TycoonConfig.lua (default: 5 sec)
- Replace placeholder parts with real models from the Toolbox
  by editing createEquipmentModel() in TycoonManager.lua


SECURITY FEATURES
-----------------
- All money/purchase logic runs server-side
- Remote events have rate limiting (0.5s purchase, 2s rebirth)
- Input validation on all RemoteEvent handlers
- DataStore retry logic (3 attempts) with player kick on failure


NEXT STEPS (Phase 3-4)
-----------------------
[ ] NPC customers with waypoint walking
[ ] Gamepasses (VIP 2x money, Auto-Collect)
[ ] Daily login rewards (framework ready in TycoonConfig)
[ ] Promo codes system (framework ready in DataTemplate)
[ ] Sound effects and particles
[ ] Mobile GUI scaling optimization
[ ] Leaderboard GUI
