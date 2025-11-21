**Repo Overview**
- **Type:** World of Warcraft AddOn placed at `Interface/AddOns/MyEverythingAddon`.
- **Primary files:** `MyEverythingAddon.lua`, `Soundpaths.lua`, `MyEverythingAddon.toc`, `embeds.xml`, and the `Libs/` folder containing vendored libraries (e.g. `LibStub`, `LibSharedMedia`).

**Big Picture / Architecture**
- **Single-addon layout:** This repo is a classic in-place WoW addon—no build system. Lua files are loaded by the game client according to the `.toc` file.
- **Libs embedding:** Third-party libs are vendored under `Libs/` and used via `LibStub("LibSharedMedia-3.0")` and `LibStub("LibStub")` patterns. Treat `Libs/` as external code you should not refactor heavily.
- **Event-driven UI code:** UI logic uses `CreateFrame` and frame event handlers. Example: `Soundpaths.lua` creates an event frame and registers `UNIT_AURA` to update per-unit buff bars.

**Developer workflows (how to test/run changes)**
- **No build:** Edit files in place inside the addon folder (this workspace already points to the in-game path). Save changes and reload the WoW UI to pick them up.
- **Reload UI:** In-game use `/reload` or log out/in. Enable errors for fast feedback with `/console scriptErrors 1`.
- **Debugging:** Insert `print()` or `DEFAULT_CHAT_FRAME:AddMessage()` calls; use `DevTools` or in-game debug addons. There are no unit tests that run outside the game.

**Project-specific patterns & gotchas**
- **Library usage:** Use `LibStub` to fetch embedded libs. Example in `Soundpaths.lua`: `local LSM = LibStub("LibSharedMedia-3.0")` then `LSM:Register("sound", "name", [[Interface\\wowAudio\\...]] )`.
- **Event handlers are local:** Many handlers (e.g. `ScalePartyBuffs`) are declared `local` and bound via `f:SetScript("OnEvent", function(...) ScalePartyBuffs(...) end)`. They rely on Blizzard global frame names like `CompactPartyFrameMember1`.
- **Frame templates:** When creating frames, the code uses templates such as `BackdropTemplate` (ensure target client supports it). Example: `CreateFrame("Frame", nil, container, "BackdropTemplate")`.
- **State stored by unit keys:** The code stores per-unit state in tables like `donk.bars[unit]` and `donk.containers[unit]`. Use the same map-by-unit approach when adding features.
- **Unused variables:** There are small leftovers like `local SCALE = 1.5` in `Soundpaths.lua` that's currently unused—don't rely on it unless you wire it in.

**Integration points & external dependencies**
- **In-game APIs:** Code calls Blizzard APIs: `CreateFrame`, `GetTime`, `_G[...]`, `Unit` strings (e.g., "party1"). Assume the addon runs inside the WoW runtime.
- **Vendored libs:** `Libs/LibSharedMedia-3.0`, `Libs/LibGetFrame-1.0`, and `Libs/LibStub` are present. Use `LibStub("Name")` to access them; do not add package managers.

**When modifying code, follow these conventions**
- **Keep files idiomatic Lua for WoW:** short, imperative functions, avoid adding unrelated dependencies, and keep changes minimal and localized.
- **Respect library boundaries:** don't refactor vendored libraries unless fixing a critical bug. If you must change them, document why.
- **In-place testing:** After edits, reload the UI and exercise the specific event (e.g., give a party buff to trigger `UNIT_AURA`).

**Examples & places to look**
- `Soundpaths.lua` — sound registration, event-driven buff bar creation, per-unit `donk` tables, use of `LibSharedMedia`.
- `MyEverythingAddon.toc` / `embeds.xml` — determines file load order and embedded resources.
- `Libs/` — vendored library implementations and small test files (e.g. `LibStub/tests/*`) useful as local examples.

**What not to guess**
- Do not assume any CI/build step or automated tests — the only reliable validation is in-game behavior.
- Do not remove or deeply refactor vendored libraries without user approval.

If anything is unclear or you want examples for a specific change (UI tweak, new sound, or event handler), tell me which file or behavior to target and I will update these instructions accordingly.
