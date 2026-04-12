HOW TO ADD CUSTOM 3D MODELS
============================

1. Open Roblox Studio
2. Build or import your 3D model (FBX/OBJ → MeshPart, or build with Parts)
3. Group everything into a Model, set PrimaryPart to the main part
4. Right-click the Model in Explorer → "Save to File"
5. Save as .rbxm file into THIS folder (assets/models/)
6. Name the file exactly matching the equipment id:

   counter.rbxm
   cash_register.rbxm
   small_table_1.rbxm
   stove.rbxm
   fridge.rbxm
   sink.rbxm
   small_table_2.rbxm
   sandwich_station.rbxm
   salad_bar.rbxm
   oven.rbxm
   grill.rbxm
   fryer.rbxm
   table_set_1.rbxm
   drinks_machine.rbxm
   prep_station.rbxm
   freezer.rbxm
   dishwasher.rbxm
   booth_seats.rbxm
   neon_sign.rbxm
   jukebox.rbxm
   fountain.rbxm
   vip_area.rbxm
   aquarium.rbxm
   chandelier.rbxm
   second_floor.rbxm
   rooftop_dining.rbxm
   drive_through.rbxm

7. Rojo will sync them to ReplicatedStorage.Models automatically
8. ModelBuilder checks for custom models FIRST — if found, uses them
   instead of the procedural Part-based builder.

TIPS:
- Make sure PrimaryPart is set on your Model before exporting
- Keep models roughly 4-8 studs in each dimension for best fit
- Anchor all parts
- The label (BillboardGui) is added automatically on top
