# IBRA RACING | سباقات إبرا

Story mode only. ViceHook / ViceMenu 0.31.0 or newer. This independent Lua activity uses existing locally available vehicles and NPC models; no game data, saves, or assets are included or replaced. It is **not a multiplayer racing service**.

## Inside the game

Open ViceMenu using its configured key → Lua mods → IBRA RACING, or choose Racing from a linked IBRA menu. Select Sprint, Circuit (two laps) or Slalom. Enter the Route editor:

1. Visit a quiet clear road or track, choose Set start here.
2. Drive around and add individual checkpoint positions. Leave 15–240 metres between consecutive gates. Slalom needs at least three checkpoints. Maximum 12 checkpoints and 1200 m per lap.
3. Set the finish; for a circuit, place the finish within 15 m of the start. Return to the start marker and enter the driver's seat of your own vehicle.
4. Join race, close the menu, wait for the three-second countdown. Follow the gold checkpoint marker in order. NPC opponents launch their actual vehicle navigation using ViceHook's documented nav.drive and may get stuck or fail; a failed opponent is recorded DNF rather than an invented result.
5. View Last results or Leaderboard. The latter retains completed times for the current mode and course revision, including actual NPC finishes. Race clock is game time, not wall clock. Editing the course starts a new revision. Cancel at any time.

The Road mode targets nearby roads with navigation; Slalom sends AI to the exact saved position, so define accessible paths. Player checkpoint radius is 10 m for Sprint/Circuit, 6 m for Slalom. NPC arrival is verified against its real car position; circuit repeats the route twice.

For 4 GB VRAM: one opponent by default, two maximum (four spawned entities total), no persistent traffic or custom assets, no large background entity scans. Only the next checkpoint is marked. Nearby start slots may be refused; choose a wider quiet road. Shared IBRA events let other IBRA activities pause their own heavy entities during the race. Only mod-owned NPCs, vehicles and markers are cleaned up. No changes to resolution, input bindings, shaders, currency or game saves. Dropping out of story free roam, leaving the car, teleporting, mission start, death, reload or starting another IBRA activity cancels this race.

## الطريقة بالعربي
افتح قائمة ViceMenu ثم حزم Lua واختر سباقات إبرا. اختر النمط وحدد البداية ونقاط المرور والنهاية بأماكن فعلية على الطريق. العودة للبداية ثم اضغط دخول السباق وأغلق القائمة وانتظر الانطلاق. تابع العلامة الذهبية. يمكن اختيار منافس واحد خفيف أو منافسين اثنين كحد أقصى. تعرض النتائج الأوقات الحقيقية فقط؛ المنافس الذي يتعطل يسجل DNF. أفضل الأوقات محفوظة في ملف المود مستقلاً عن حفظ اللعبة.

## Review status
Offline stand-in can be run with Lua 5.4:
```sh
lua5.4 tests/ibra-racing/test_racing.lua
```
The test invokes the real mod entrypoint and menu actions using documented ViceHook API stubs. It does not prove real-world road pathing, native spawning or a live Darner race; those require visual testing on the player's build. API: https://github.com/0x000NULL/vicehook/blob/v0.31.0/docs/lua-api.md
