# IBRA PARKOUR | باركور إبرا
إبراهيم الخزرجي • https://ibraprogram.netlify.app/

Standalone original ViceHook 0.31.0 Lua activity; needs ViceLua and ViceMenu. Install this folder at `<active loader mods directory>/scripts/ibra-parkour/` (same level as `ibra-nightlife` and `ibra-trainer`). Do not change the runner, game controls, shader cache or title save. Use an authorized game installation. Open **F4 → Lua mods → IBRA PARKOUR** (or publish the event `ibra:parkour:open` from Nightlife).

- اختر من خمسة مسارات محفوظة، وغيّر الاسم. من محرر المسار امشِ إلى موقع البداية وأضفه، ثم امشِ لنقاط العبور وصولاً للنهاية وأضفها بالترتيب (3–20 نقاط). آخر نقطة هي النهاية. استخدم أماكن حقيقية يمكن الوصول إليها على الأقدام. اختر حذف آخر نقطة لإصلاح المسار؛ تعديل هندسة المسار يمسح نتائجه القديمة.
- النمط الزمني: السباق من البداية إلى النهاية عبر جميع النقاط بالترتيب. الجولتان: تعود للبداية ثم تعبر المسار مرة ثانية وتعود للبداية مرة أخرى. المهارات: مسار فعلي متعدد الارتفاعات (فرق ارتفاع 2م على الأقل)؛ استخدم الأسطح والسلالم والعوائق الموجودة التي يستطيع اللاعب عبورها فعلياً.
- اضغط ابدأ وتوجه إلى علامة البداية. تتغير علامة الخريطة تلقائياً لكل نقطة. يمكن إلغاء الجولة من القائمة. لا تُحتسب النقطة إلا عندما يصل اللاعب إليها على قدميه وضمن ارتفاعها؛ المركبة/الماء/المهمات/الانتقال غير الطبيعي تلغي الجولة.
- المنافس اختياري في السباق والجولتين فقط. إذا وجد SDK نقطة آمنة قريبة، ينشئ NPC واحداً ويستخدم ملاحة اللعبة الفعلية مع الركض. لا يبدأ السباق قبل استعداد المنافس أو انسحابه. عند تعذر الوصول، تُكمل منفرداً؛ لا يُختلق أي فوز أو حركة.
- لوحة نتائج محلية تعرض أفضل 10 أزمنة منفصلة لكل مسار ونمط، والرقم الشخصي. الحفظ مستقل ولا يعدل ملفات الحفظ أو الحساب في اللعبة. الحد 15 دقيقة للجولة.
- لا توجد أصول أو نماذج لعبة مضمنة؛ لا تُزرع عوائق أو ممرات اصطناعية لأن تصادمها لم يُتحقق منه داخل اللعبة. استهلاك منخفض: علامة واحدة ومنافس واحد كحد أقصى، تحديث كل 150 مللي ثانية أثناء النشاط فقط.

## English
Five persistent player-defined courses; stand on dry land and capture the start, 1–18 intermediate checkpoints and finish. Race modes are point-to-point, two circuits returning to the start, and an elevation-change skills route using existing physical terrain (not scripted jumps). Start on the map marker; reach every checkpoint on foot and at its recorded elevation. Driving, swimming, death, story flow, or a large unexpected position change cancels the run. The optional NPC rival uses SDK `nav.walk(...,{run=true})` after a nearby pavement position has been resolved, and must actually reach the start and every checkpoint. It can withdraw if navigation fails; no fabricated outcomes. Best 10 local times, per track and mode; track edits reset its scores. No global leaderboard. No files are written to any game save or control/cache folder; store data is scoped to this mod.

## Verified scope
`lua5.4 tests/fake-parkour.lua` exercises the real entrypoint and event, checkpoint order and height, circuit laps, illegal movement, blocked/false rival arrival, valid rival, arena coordination and reload/persistence. Mock CI verifies logic and produces an installable script ZIP. It does **not** verify live ViceHook runner compatibility, terrain/prop collision, visual Arabic glyph rendering or NPC navigation on a real map. No new prop or jump asset is added because its collision could not be live-verified. No game files are included.
