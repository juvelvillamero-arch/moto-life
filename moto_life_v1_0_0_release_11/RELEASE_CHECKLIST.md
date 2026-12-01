# MOTO LIFE — Phase 10 Release & Multiplayer Checklist

## 1. ENet LAN & Cloud Multiplayer Without Publishing First
You do **NOT** need to finish or publish to Google Play before testing LAN or online multiplayer:
- **ENet LAN (Same Wi-Fi / Hotspot)**:
  1. Open `/godot_project/` directly in **Godot 4.3+** (PC or the official **Godot Engine 4** Android app).
  2. Host device clicks **Online MP -> Host ENet Room** (UDP port `7777`). The host IP(s) shown in the dialog (e.g., `192.168.1.42`) are your device's LAN IPv4 addresses.
  3. Joining device opens **Online MP**, enters the host's local Wi-Fi IPv4 address, and taps **Join ENet IP**.
- **Cloud Relay WebSocket (`/ws/multiplayer`)**:
  - Tap **Use Cloud WSS** inside **Online MP** in Godot to connect Godot Desktop/Android directly to the live Web Portal relay (`wss://.../ws/multiplayer`).
- **APK Export Permissions**:
  - `export_presets.cfg` has `permissions/internet=true` and `permissions/access_network_state=true` enabled so exported release APKs support both ENet LAN and Cloud Relay.

## 2. Phase 10 Low-Spec Android Profiling Summary
- **LOD & Visibility Culling**:
  - Distant roadside trees, lamp poles, tire barriers, floodlights, grandstands, and road dashes use Godot 4 `visibility_range_end` (`95m–240m`) hardware culling.
  - Micro-detail meshes (`CoverBolt*`, `DiscVent*`, `PaddockSpool*`, `Blinker*`) disable `cast_shadow` (`SHADOW_CASTING_SETTING_OFF`) and cull cleanly at short range.
- **Object Pooling (`ObjectPool` autoload)**:
  - Pre-allocated `MultiMeshInstance3D` skidmark ring buffer (`72` LOW / `180` MEDIUM-HIGH slots) updates in-place with zero `Node` creation/destruction during races.
  - Particle bursts (`BikeFX`) scale emitter counts by `GameSettings.GraphicsPreset` and disable heavy GPU bursts on `LOW`.
- **Texture Compression & VRAM Audit (`ProceduralPBR`)**:
  - `textures/vram_compression/import_etc2_astc=true` enabled in `project.godot`.
  - All procedural `NoiseTexture2D` normal/roughness maps and `ImageTexture` track/facade maps are capped at `64x64–256x256` with mipmaps and cached globally in `ProceduralPBR._cache`.
  - Tire `ArrayMesh` geometry is cached across vehicles so AI & player bikes share mesh buffers in VRAM.

## 3. Signed Release APK / Play Store Build Steps
1. Generate a private release keystore locally (never commit `.jks` or passwords to git):
   ```bash
   keytool -genkey -v -keystore moto_life_release.jks -alias motolife -keyalg RSA -keysize 2048 -validity 10000
   ```
2. In Godot **Project -> Export -> Android**:
   - **Export Path**: `build/moto_life_v1_0_0_release.apk` (or switch `gradle_build/export_format=1` with **Use Gradle Build** enabled for Google Play `.aab`).
   - **Keystore -> Release**: point to `moto_life_release.jks`, enter alias `motolife` and your keystore password inside the local Godot Editor Export UI only.
   - Ensure **Export With Debug** is **unchecked** when exporting the final signed release APK.
3. Verify `firestore.rules` and `security_spec.md` before distributing to external players.
