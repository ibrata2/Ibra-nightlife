# IBRA NIGHTLIFE — Leonida Business 🌴
**إبراهيم الخزرجي | [IBRA PROGRAM](https://ibraprogram.netlify.app/)**

مود مستقل للعب الفردي Story Mode. تمتلك وتدير مشاريع ترفيهية في الأماكن الموجودة فعلاً بخريطة Leonida: ملهى ليلي، بار، ديسكو، وشاطئ خاص. يجلب المشروع زبائن NPC افتراضيين ويدخلهم إلى موقع النشاط، يسددون أجور الدخول بعد وصولهم، وتسمع منهم مقاطع صوتية عراقية أصلية للمود بصوتين اصطناعيين موزعة مكانياً.

## الإصدار الحالي: 0.1.1-alpha (نسخة تجريبية)
- أربعة أنواع مشاريع، موقع دخول ونشاط تحددهما من داخل اللعبة، ملكية وحجز رصيد تجاري مستقل، سعر دخول، ساعات عمل، إحصاء زيارات وإيراد وحفظ تلقائي منفصل.
- خيارات ملابس مستقلة لكل مشروع: تلقائي، عادي، رسمي، سهر، سباحة، وطبيعي بالغين فقط (موديلات طبيعية أصلية اختيارية؛ لم يُختبر ظهورها داخل اللعبة). تغيير الزي يحذف الزبائن الذين أنشأهم المود فقط ويأتي بزبائن جدد.
- حركة زبائن بالـNPC، رقص تجريبي بالملهى والديسكو، نقطة اختيارية للسباحة بالشاطئ، أصوات عراقية مؤلفة للمود (10 مقاطع صوتية، صوت رجل وامرأة). الصوت مكاني، ليس دبلجة كل شخصيات القصة أو تزامناً مع حركة الشفتين.
- حد أقصى افتراضي 3 زبائن نشطين (1–5 من الإعدادات)، تنظيف الشخصيات التابعة للمود عند الابتعاد أو إغلاقه أو بدء مهمة. مناسب للتجربة الأولية على 4GB VRAM وليس وعداً بمعدل فريمات.
- لا يغير إعدادات العرض والتحكم أو الشيدرات أو ملفات الحفظ الأصلية، ولا يحتوي ملفات اللعبة أو مشغلاً أو أي ملفات RockStar.

**حالة التحقق:** اجتاز اختبار Lua 5.4 بمحاكاة واجهة ViceHook وإيرادات وشراء واحتفاظ بالحالة وحركة زبائن وسباحة وصوت. جميع 10 MP3 فُك ترميزها بنجاح. لم يُختبر في اللعبة الحقيقية بعد؛ يجب اختبار الوصول للمواقع والرقص والسباحة والأصوات مع كل مشغل. المشروع التجاري يستخدم حسابه المستقل، وليس رصيد القصة. لا يحوّل أي مكان إلى مبنى جديد فعلياً ولا يمنح ملكية من نظام القصة؛ نحدد مساحة موجودة، ثم نسجل ملكيتها في المود. الأثاث الخاص وإنشاء مبانٍ جديدة وربط الأموال مع القصة خطوات مستقبلية تتطلب اختباراً.

## مواقع المشاريع على الخريطة
- بمجرد تحديد المدخل أو منطقة الزبائن يحاول المود إنشاء علامة مميزة على الخريطة والميني ماب، حتى قبل شراء المشروع. يعيد المحاولة تلقائياً أثناء التجوال الحر إذا لم تكن الخريطة جاهزة. أسماء الخريطة: IBRA Nightclub (بنفسجي)، IBRA Bar (برتقالي)، IBRA Disco (وردي)، IBRA Beach (أزرق فاتح) — الأسماء اللاتينية لتبقى مقروءة بخط اللعبة الأصلي.
- زر Show on map / على الخريطة يعيد إظهار العلامة ويعرض المسافة؛ إحداثيات الموقع موجودة في قائمة المشروع. إشعار عربي عند دخول نطاق 35 متراً، ولا يتكرر حتى تبتعد أكثر من 65 متراً وتعود. لا يظهر إشعار متكرر أثناء البقاء بالمكان.
- التحديث يحفظ ملكيتك ومواقعك ورصيدك الموجود في store.json. اختبارات العلامات والإشعار بمحاكي Lua نجحت؛ ظهورها على الخريطة في Darner يحتاج اختباراً داخل اللعبة.

## التوافق والتنصيب
المود يستهدف واجهة [ViceHook 0.31.0](https://github.com/0x000NULL/vicehook/releases/tag/v0.31.0)، لا يستعمل عناوين ذاكرة ثابتة أو تبعيات خاصة بمشغل واحد. تحتاج `ViceHook.dll` **و** `ViceMenu.asi` في مجلد mods الصحيح للمشغل. لا تضف نسخاً مكررة من الـhook أو تخلط مشغلات. استعمل نسخة لعبة تمتلكها قانوناً، بنية Xbox Series 1.0.2.1 التي وثقها SDK. هذا مشروع غير رسمي لا علاقة له بـ Rockstar أو Take-Two.

| المشغل | الاستهداف | اختبار داخل اللعبة |
|---|---|---|
| Darner / VIctory family | ViceHook native mods | لم يُختبر بعد |
| VODKA / LarpCity / Larp More Better | ViceHook وفق دليل المشغل | لم يُختبر بعد |
| بقية المشغلات | فقط إذا تدعم نسخة ViceHook/Lua API المطلوبة | غير مؤكد |

1. اغلق اللعبة، خذ نسخة احتياطية من حفظك الأصلي. لا تمسح الكاش.
2. نزّل المود فقط. افحص الحزمة. راجع [دليل ViceHook الرسمي](https://github.com/0x000NULL/vicehook) لتحديد mods في مشغلك، لا تغير المشغل.
3. انسخ `scripts/ibra-nightlife/` إلى `mods/scripts/` بجانب `ViceMenu.asi`. للمساعدة، `Install.ps1 -ModsFolder "<مسار mods للمشغل>"`؛ لا يحمّل أو يعدل المشغل ولا يستبدل إعدادته. احتفظ بـ `store.json` عند تحديث المود.
4. شغّل Story Mode وافتح ViceMenu ثم Lua mods ثم IBRA NIGHTLIFE. لا تستخدمه في اللعب الجماعي.
5. داخل مساحة مفتوحة موجودة، قف بالمكان الذي تريد أن يدخل منه الزبون واضغط Set entrance here. تحرك 2–35 متر على أرض يابسة إلى منطقة الزبائن واضغط Set customer area here. اشتر المشروع لتسجيل الملكية، ثم افتحه. للسباحة، إن رغبت، سجل نقطة قريبة وأنت تسبح (خلال 20 متر من منطقة الشاطئ). اختبر موقعاً واحداً أولاً، والسباحة قد لا تعمل في بعض مناطق الخريطة.
6. افتح Settings لتحديد ساعات العمل أو عمل 24 ساعة، أصوات الزبائن، والحد الأقصى. عند تحديث المود لا تحذف store.json. لإيقافه، Close all venues ثم أوقف المود من القائمة.

## English
Independent ViceHook Lua alpha for single-player venue management. Set entrance and activity coordinates in-game; buy and open four kinds of businesses; virtual visitors travel, pay admission, and play spatial Arabic dialogue. The mod keeps its own business ledger; no title saves, cache, key mappings, or runner files are modified directly. Verified only through an offline mock test. Real-game testing and cross-runner validation are outstanding. No Rockstar files or proprietary game assets are included.

## Developer verification
`tests/fake-game.lua` is the Lua 5.4 fake-game integration test; run `lua5.4 tests/fake-game.lua` from repo root (or `python tests/run.py` on Linux with liblua5.4). Refer to official [Lua API](https://github.com/0x000NULL/vicehook/blob/main/docs/lua-api.md). Audio: original Iraqi Arabic lines, synthetic narration with the ar-IQ Bassel/Rana voices; no original game audio included. Offline testing does not establish live-runner compatibility.
