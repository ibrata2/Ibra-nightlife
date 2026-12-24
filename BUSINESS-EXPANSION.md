# IBRA Nightlife – Leonida Business Expansion (0.2 review)
إبراهيم الخزرجي / Ibrahim Al-Khazraji · IBRA PROGRAM

**New in this review branch**
- Seven businesses: nightclub, bar, disco, beach, car showroom, market, hotel.
- Each owned business has an opening and closing hour. Identical hours mean 24 hours, with optional global 24-hour override. Nearby open businesses receive guests concurrently. Admission/visit totals have no designed session cap. Physical population starts at six and adapts to measured FPS; performance and busy modes change the budget, rather than forcibly spawning unlimited peds on a 4 GB GPU.
- Guests use venue-specific, documented game scenario hashes: standing drinks, dancing, browsing shelves, inspecting, waiting, swimming. Scenarios are checked before counting a visit/charge. Longer stays and walking away replace the original abrupt removal. Failed navigation exits safely. Multiple positions spread people around the marked area.
- Showroom: designate up to 12 parking coordinates (at least 5 m apart); available stock models resolve in the installed game's catalog. Cars spawn only at assigned display positions, only nearby; other visitors arrive as drivers through the documented navigation API. Sellers who arrive driving may sell their car to the business; stock changes and the business pays. Buyers purchase stock and can leave in a purchased-model vehicle if safe road spawning and navigation work. A refused or unavailable vehicle/navigation does not masquerade as a successful arrival. Prices are business simulation values.
- Market: customers browse and buy products, inventory decreases, 50-unit restock for $250.
- Hotel: public social activity, private room bookings, configurable room rate and optional player-selected room entrance. Guests can walk there, then check out. No intimate animations or locations fabricated.
- Existing store uses the same business_v1 key. Old venue ownership, balances, markers, visits, dress settings and admission fees migrate; new fields default without overwriting old data.
- All money remains within the independent mod ledger, **not the actual story-wallet**. The wallet bridge is separate and has not been live-tested.

**Verification:** Lua 5.4 stand-in covers marker restoration, seven venue types, more than five visible guests, repeated admissions beyond the initial cohort, independent hours, scenario confirmation, simulated driving and sales/trade-ins, market stock, hotel bookings, cleanup, save retention; trainer tests remain. The test is not proof of full visuals/behavior on Darner. The installation must be tried on a backed-up save, with current custom live main.lua changes merged, without disturbing other mods, current controls, cached shaders or existing store.json. Do not overwrite the working mod currently running.
 
Public API references: ViceHook 0.31.0 [Lua API](https://github.com/0x000NULL/vicehook/blob/v0.31.0/docs/lua-api.md), [documented scenarios](https://github.com/0x000NULL/vicehook/blob/v0.31.0/menu/scenariolist.h).
