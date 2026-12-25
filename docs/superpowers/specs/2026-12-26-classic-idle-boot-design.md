# Classic 16-bit Idle & Boot Screens Design

- **Intent**: Unify the full MephistoOS `classic` lifecycle (`Boot → SDDM → Desktop → Idle → Lock`) around the Pixelorama 16-bit cozy night CRT desk scene (`desk_scene.png`, `cat_*.png`, `steam_*.png`, `crt_glare.png`).
- **Scope**: Active automatically when `classic` theme is active (`!Theme.hell && !Theme.relic && !Theme.mephisto && !Serp.on`). Other themes remain untouched.
- **Approaches considered**:
  - **Approach A (picked)**: Reuse the Pixelorama CRT desk scene with distinct screen states & cat reactions for `ClassicIdle` (sleep mode + anti-burn-in drift + live clock/now-playing) and `ClassicBoot` (CRT power-on flash + stepped BIOS POST + cat waking `sleep → alert → happy`). Zero new sprite bloat, 100% visual continuity.
  - **Approach B**: Draw completely separate Pixelorama scenes for Idle and Boot. Rejected for now in favor of faster delivery and cohesive world-building.
- **Components**:
  - `shell/modules/idle/ClassicIdle.qml` wired into `IdleScreen.qml`.
  - `shell/modules/y2k/ClassicBoot.qml` wired into `BootScreen.qml`.
- **Performance**: All timers/animations gated on `visible` and `!Motion.still`, unloaded when inactive.
