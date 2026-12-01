# MOTO LIFE – 3D Asset & PBR Texture Integration Manifest (Stage 1)

This directory is reserved for imported `.glb` / `.gltf` 3D assets, PBR texture maps (`.png` / `.webp`), and audio streams so `ModularBikeBuilder`, `RiderRig`, and environment builders can swap procedural geometry for real authored 3D models without altering physics or customization logic.

## Current Asset Audit (Stage 1 Inspection)
- **Imported `.glb` / `.gltf` 3D Models**: `0` currently in project.
- **External PBR Texture Sets** (Albedo / Normal / Roughness / Metallic): `0` currently in project (currently using runtime `FastNoiseLite` `NoiseTexture2D` maps in `scripts/graphics/procedural_pbr.gd`).
- **2D Icons**: `res://icon.svg` only.
- **Skeletal Rigged Rider**: None imported (`scripts/physics/rider_rig.gd` currently uses procedural capsule/loft IK).

## Expected Asset Folders & Naming Conventions (For Stages 2–5)

### 1. Motorcycles (`res://assets/models/motorcycles/`)
**Easiest Drop-In (Single Folder with 5 `.glb` Names):**
- Place each bike `.glb` directly in `res://assets/models/motorcycles/` using its bike ID:
  - `kalye_125.glb`, `aero_155.glb`, `bullets_150.glb`, `mx_250.glb`, `gp_150.glb`
  - (Also supports `res://assets/models/motorcycles/<bike_id>/bike.glb` or `res://assets/models/motorcycles/default_bike.glb` as a global fallback.)
- Name steering/wheel sub-nodes `FrontFork` (or `Steering`), `FrontWheel`, and `RearWheel` in Blender so steering and wheel spin bind automatically; meshes containing `paint`/`fairing`/`tank`, `accent`/`stripe`, or `rim` in their name automatically inherit your garage paint colors.

**Or Modular Split-Part `.glb` Slots (Optional):**
- `chassis_frame.glb` (frame, swingarm, engine block, radiator)
- `front_fork.glb` (triple clamps, fork tubes, handlebars, controls, mirrors, front fender)
- `wheel_front.glb` / `wheel_rear.glb` (rim, tire, brake disc, sprocket)
- `body_front.glb`, `body_side.glb`, `body_tail.glb`, `seat.glb`
- `exhaust_<style>.glb` (`stock`, `open_pipe`, `megaphone`, `titanium_gp`)
- Required bike IDs: `kalye_125`, `aero_155`, `bullets_150`, `mx_250`, `gp_150`

### 2. Articulated Rider (`res://assets/models/rider/rider_racersuit.glb`)
- Standard `Skeleton3D` humanoid bone hierarchy (`Hips`, `Spine`, `Chest`, `Neck`, `Head`, `LeftUpperArm`, `LeftLowerArm`, `LeftHand`, `RightUpperArm`, `RightLowerArm`, `RightHand`, `LeftUpperLeg`, `LeftLowerLeg`, `LeftFoot`, `RightUpperLeg`, `RightLowerLeg`, `RightFoot`)
- Separate swappable `Helmet_Sport`, `Helmet_MX`, `Goggles`, `Visor` mesh attachments
- Animation clips (or `AnimationTree` / procedural bone pose target): `idle_sit`, `tuck_accel`, `brake_brace`, `lean_left`, `lean_right`, `mx_stand`

### 3. Track & Environment Props (`res://assets/models/environment/`)
- `gp_pit_building.glb`, `gp_grandstand.glb`, `gp_gantry_arch.glb`, `gp_advertising_board.glb`, `gp_tire_barrier.glb`
- `drag_christmas_tree.glb`, `drag_floodlight.glb`
- `mx_arch.glb`, `tropical_tree_lod0.glb`, `tropical_tree_lod1.glb`

### 4. PBR Textures (`res://assets/textures/`)
- `asphalt_albedo.png`, `asphalt_normal.png`, `asphalt_roughness.png`
- `dirt_albedo.png`, `dirt_normal.png`
- `curb_albedo.png`, `carbon_normal.png`, `tire_tread_normal.png`
- Max recommended Android texture size: `1024x1024` (world) / `512x512` (props) with VRAM ETC2/ASTC compression enabled.
