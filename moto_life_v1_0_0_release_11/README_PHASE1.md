# MOTO LIFE – Philippines Motorcycle Simulator (Phase 1)

## What Is Included in Phase 1
- **Godot 4.3 Mobile Project** (`project.godot`, `export_presets.cfg`) configured for Android (`arm64-v8a`, ETC2/ASTC VRAM compression, `sensor_landscape`).
- **Original Scooter Prototype (`Manila Motors Kalye 125`)** (`scenes/vehicles/kalye_125.tscn`, `scripts/physics/procedural_scooter_mesh.gd`, `resources/bike_specs/kalye_125_spec.tres`).
- **Motorcycle-Specific `RigidBody3D` Physics** (`scripts/physics/motorcycle_controller.gd`):
  - Dual raycast front fork & rear shock suspension with compression/rebound damping.
  - Countersteering, dynamic lean angles, and beginner/advanced assist modes.
  - Separate front & rear brakes, tire longitudinal/lateral traction limits, and CVT automatic variator simulation.
  - Wheelies (rear drive torque + rider weight shift), airborne stabilization, and crash recovery.
- **Dual Camera Rig** (`scripts/camera/motorcycle_camera.gd`): Third-person chase camera with speed FOV + First-person helmet/cockpit camera.
- **Procedural 4-Stroke Engine Audio** (`scripts/audio/engine_audio_synth.gd`).
- **Philippine Test Road Loop** (`scenes/world/test_road.tscn`, `scripts/world/test_road_generator.gd`) with 0m / 201m / 402m / 805m markers and suspension test bumps.
- **Mobile Touchscreen HUD & Settings** (`scenes/ui/mobile_hud.tscn`, `scripts/ui/mobile_hud.gd`) supporting touch buttons, accelerometer tilt steering, and `LOW` / `MEDIUM` / `HIGH` graphics presets.

## Opening & Testing in Godot 4.3+
1. Open **Godot Engine 4.3** (or newer 4.x) and click **Import** -> select `/godot_project/project.godot`.
2. Press **F5** (Play) to test on Desktop:
   - `W` / `Up Arrow`: Throttle
   - `S` / `Down Arrow`: Front Brake
   - `Space`: Rear Brake
   - `A` / `D` or `Left` / `Right`: Steer & Lean
   - `Shift`: Lean Back (Wheelie / Air Pitch)
   - `C`: Switch Camera (3rd Person / 1st Person)
   - `R`: Reset Bike Upright
3. **Testing on Android**:
   - In Godot: **Editor -> Editor Settings -> Export -> Android**, set your Android SDK path and Debug Keystore.
   - Ensure **Android Build Template** / Export Templates for Godot 4.3 are installed (**Project -> Install Android Build Template** or standard export templates).
   - Connect an Android phone with **USB Debugging** enabled and click the **Android One-Click Deploy** icon in the top-right toolbar, or export `build/moto_life_phase1.apk` via **Project -> Export**.
