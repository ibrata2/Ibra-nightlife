# IBRA CAR FOOTBALL / كرة القدم بالسيارات
Original independent activity for offline story/free roam. Requires ViceHook 0.31.0 and ViceMenu Lua API 2. Review build; no live compatibility or GPU benchmark yet.

## طريقة الاستخدام / Setup
1. Choose a **flat, empty, dry** space away from traffic; use only your own game. Open IBRA CAR FOOTBALL from Lua mods, or the business expansion's Games menu via `ibra:carball:open`.
2. Walk to the centre of the Blue goal and select Capture Blue goal; walk to the opposing Red goal centre and capture it. Distance 24–120 m.
3. Capture two opposite field corners, near the opposing short ends, on opposite sides of the goal axis. The actual rectangle is calculated from your four positions; width 14–65 m with both sides enclosed, and floor height spread <=2.2 m. Preview the field. Goal mouth width 4/6/8/10/12 m.
4. Choose team, round time (1/2/3/5 minutes), rounds (1/3/5), and NPC drivers: Solo (0, recommended), experimental 1v1 (1 opposing NPC) or 2v1 practice (2 NPCs, one on each team). **2v2 is unavailable**; it requires three NPC drivers and no live performance validation exists. Optional field lines are reversible.
5. Drive your own vehicle or spawn/enter one practice car at a clear field location. Start match, then slowly nudge the small physical football with the car. The calibration must observe game-native car/ball contact and real >=0.35 m horizontal travel. If it fails in 45 seconds, the activity stops without scoring. Do not treat normal football size as a giant custom arena ball.
6. Once calibrated, kick off. Blue scores at Red's goal and vice versa. The 3D goal outlines and boundary are original debug overlays, **not physical nets/walls or a new game building**. Physical ball position must cross from inside through the selected goal mouth at a valid height; missed/out-of-bounds balls restart from centre. Round clock advances during play/reset. Round and total goals and round wins are separate.
7. Stop and clean stops only this activity. Owned helper vehicles/drivers/ball and markers are removed where safe; a practice car occupied by the player or an unrelated driver is intentionally retained and explicitly reported. Ambient game entities, original vehicle, camera, controls, shaders, saves, and story cash are not changed by this mod.

## Verified API, limitations and failure behavior
The shipped game's named model `prop_am_football_01a` is the official ViceHook v0.31.0 native-picture catalog entry with model key `0xFB0A92EFEEE70262`; runtime readback must match via `vh.model_key`. The mod uses only this catalog reference, no extracted game assets or game-file edits:
- https://github.com/0x000NULL/vicehook/blob/v0.31.0/menu/nativepictures.h
- https://github.com/0x000NULL/vicehook/blob/v0.31.0/docs/lua-api.md
- https://github.com/0x000NULL/vicehook/blob/v0.31.0/tools/natives.lua

Physics support is not assumed: dynamic/collision/gravity/activation natives are called only on the spawned own football; actual motion and contact are read from the game. No ball force/velocity injection, simulated scores, fake physical contacts, or imported art. If the game refuses the model, cannot read physics, collision is not loaded, calibration never passes or navigation fails, the mod stops. Exact continuity checks decline implausible coordinate jumps and long missing samples; scoring is disabled until calibration, during kickoff/reset and after leaving free roam.

Optional NPCs are a low-speed experimental driving aid using documented `nav.drive` with offroad positions derived from the real ball. Maximum two own NPC cars at once, no traffic spawning/deletion. The AI is not proven to steer a football successfully. **Offline mocks are not live physical validation.** First test solo on a backed-up story session, then opt in to 1v1 and measure performance. If it cannot physically move the small football, the conservative failure is expected, not a completed match.

Only persistent data: the four field positions and rule/display settings in this mod's `vh.store`; no game save or ledger edits. Session scores reset on stop/reload. Business expansion event integration: listens `ibra:carball:open`, emits `ibra:arena:active` with `{id='carball'}` on start and `ibra:arena:ended` on own stop, stops only its own activity when another arena becomes active. If the arena event cannot be sent, no match starts.
