-- IBRA NIGHTLIFE - story-mode only; tested against an offline stand-in, not the live game.
-- Uses public ViceHook 0.31.0 Lua API. Never replaces game files or writes game saves.
local npc = require('npc')
local nav = require('nav')
local venues = {
 {id='club',name='Nightclub / الملهى',mapName='IBRA Nightclub',ar='الملهى الليلي',colour='purple',cost=180000,ticket=75,open=19,close=5},
 {id='bar',name='Bar / البار',mapName='IBRA Bar',ar='البار',colour='orange',cost=65000,ticket=28,open=12,close=3},
 {id='disco',name='Disco / الديسكو',mapName='IBRA Disco',ar='الديسكو',colour='pink',cost=140000,ticket=55,open=20,close=5},
 {id='beach',name='Private beach / الشاطئ',mapName='IBRA Beach',ar='الشاطئ الخاص',colour='light_blue',cost=90000,ticket=35,open=8,close=20},
 {id='dealer',name='Car dealership / معرض السيارات',mapName='IBRA Auto',ar='معرض السيارات',colour='gold',cost=160000,ticket=0,open=8,close=19},
 {id='market',name='Market / الماركت',mapName='IBRA Market',ar='الماركت',colour='green',cost=55000,ticket=0,open=7,close=23},
 {id='hotel',name='Hotel / الفندق',mapName='IBRA Hotel',ar='الفندق',colour='white',cost=125000,ticket=120,open=0,close=0},
}
local byid={}; for _,v in ipairs(venues) do byid[v.id]=v end
local raw=vh.store.get('business_v1',{})
local state={balance=500000,venues={},earned=0,spent=0,visits=0,allDay=false,voices=true,crowdMode=1,refunds=0}
local function number(v,default,lo,hi)
 if type(v)~='number' or v~=v then return default end
 return math.max(lo,math.min(hi,math.floor(v)))
end
local function vec(v)
 if type(v)~='table' then return nil end
 for _,k in ipairs({'x','y','z'}) do if type(v[k])~='number' or v[k]~=v[k] or math.abs(v[k])>100000 then return nil end end
 return {x=v.x,y=v.y,z=v.z}
end
local function dist(a,b) if not a or not b then return math.huge end; return ((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)^0.5 end
if type(raw)=='table' then
 for _,k in ipairs({'balance','earned','spent','visits','refunds'}) do state[k]=number(raw[k],state[k],0,1000000000) end
 state.allDay=raw.allDay==true; state.voices=raw.voices~=false; state.crowdMode=number(raw.crowdMode,1,1,3)
end
for _,v in ipairs(venues) do
 local r=type(raw)=='table' and type(raw.venues)=='table' and raw.venues[v.id] or nil
 if type(r)~='table' then r={} end
 local stock={}
 if type(r.stock)=='table' then for k,n in pairs(r.stock) do if type(k)=='string' and #k<=40 then stock[k]=number(n,0,0,100000) end end end
 if v.id=='dealer' and r.stock==nil then stock={banshee=2,comet=2,sultan=2,buffalo=2} end
 local inventory={};local assetSeq=number(r.assetSeq,0,0,1000000000)
 if v.id=='dealer' then
  local counts={}
  if type(r.inventory)=='table' then for id,z in pairs(r.inventory)do
   if type(id)=='string' and type(z)=='table' and type(z.model)=='string' and #z.model<=40 and (counts[z.model]or 0)<(stock[z.model]or 0)then
    inventory[id]={id=id,model=z.model,plate=type(z.plate)=='string' and z.plate:sub(1,8)or nil,parts=type(z.parts)=='table' and z.parts or {},owner='IBRA',cost=number(z.cost,3500,0,1000000)}
    counts[z.model]=(counts[z.model]or 0)+1
   end
  end end
  for model,n in pairs(stock)do for i=(counts[model]or 0)+1,math.min(n,1000)do assetSeq=assetSeq+1;local id='IBRA-'..assetSeq;inventory[id]={id=id,model=model,owner='IBRA',cost=3500,parts={}}end end
 end
 local seats={};if type(r.seats)=='table' then for i=1,8 do local z=r.seats[tostring(i)];if type(z)=='table' and vec(z.pos) then seats[tostring(i)]={pos=vec(z.pos),heading=tonumber(z.heading)or 0} end end end
 local slotList={};if type(r.parking)=='table' then for i=1,12 do local x=r.parking[tostring(i)];if type(x)=='table' and vec(x.pos) then slotList[tostring(i)]={pos=vec(x.pos),heading=tonumber(x.heading) or 0} end end end
 state.venues[v.id]={owned=r.owned==true,enabled=r.enabled==true,entry=vec(r.entry),spot=vec(r.spot),water=vec(r.water),room=vec(r.room),exit=vec(r.exit),office=vec(r.office),lotEnd=vec(r.lotEnd),furnish=r.furnish~=false,staffEnabled=r.staffEnabled~=false,layoutSize=number(r.layoutSize,2,1,3),simpleGround=r.simpleGround==true,siteMode=r.siteMode==true or (r.siteMode==nil and not r.owned and r.entry==nil),raised=r.raised==true,pendingBuild=r.pendingBuild==true and r.raised==true,raiseClearance=number(r.raiseClearance,1,1,5),raisedPlan=type(r.raisedPlan)=='table'and r.raisedPlan or nil,highest=vec(r.highest),siteBaseZ=type(r.siteBaseZ)=='number'and r.siteBaseZ or nil,siteReady=r.siteReady==true and r.raised~=true,siteGround=type(r.siteGround)=='number'and r.siteGround or nil,siteCorner=vec(r.siteCorner),testDrive=vec(r.testDrive),rental=vec(r.rental),intake=vec(r.intake),handoff=vec(r.handoff),inventory=inventory,assetSeq=assetSeq,receipts=type(r.receipts)=='table' and r.receipts or {},ticket=number(r.ticket,v.ticket,0,500),dress=number(r.dress,1,1,6),income=number(r.income,0,0,1000000000),visits=number(r.visits,0,0,1000000000),
  open=number(r.open,v.open,0,23),close=number(r.close,v.close,0,23),stock=stock,parking=slotList,seats=seats,sold=number(r.sold,0,0,1000000000),bought=number(r.bought,0,0,1000000000),bookings=number(r.bookings,0,0,1000000000),sales=number(r.sales,0,0,1000000000),refunds=number(r.refunds,0,0,1000000000),goods=number(r.goods,50,0,100000),expenses=number(r.expenses,0,0,1000000000),roomRate=number(r.roomRate,120,25,500)}
end
local function save() local ok,err=pcall(vh.store.set,'business_v1',state); if not ok then vh.log('IBRA storage error: '..tostring(err)); return false end; return true end
local function notify(s) pcall(vh.notify,s) end
local function call(n,...) local ok,v=pcall(vh.native,n,...); if ok then return v end; vh.log('IBRA native skipped: '..n); return nil end
local function me() return call('PLAYER::PLAYER_PED_ID') end
local function position(ped) return ped and vec(call('ENTITY::GET_ENTITY_COORDS',ped,true)) or nil end
local function safe()
 if call('PLAYER::IS_PLAYER_ONLINE')~=false then return false end
 local p=me(); if not p or call('ENTITY::DOES_ENTITY_EXIST',p)~=true or call('ENTITY::IS_ENTITY_DEAD',p)~=false then return false end
 local flow=vh.flow_state(); if not flow or flow.busy==true or flow.ticking==false then return false end
 return true
end
local function activeHours(v)
 if state.allDay then return true end
 local s=state.venues[v.id];local h=call('CLOCK::GET_CLOCK_HOURS'); if type(h)~='number' then return false end
 if s.open==s.close then return true end
 if s.open<s.close then return h>=s.open and h<s.close end
 return h>=s.open or h<s.close
end
local guests,marks,nearBy={}, {}, {};local displays={};local furniture={};local structures={};local raisedRuntime={};local siteMarkers={};local rentalVehicles={};local staff={};local reservedSlots={};local inTransit={};local autoSeats={};local reservedSpawn={};local serial=0;local fps=0;local frames=0;local sample;local ceiling=6;local lastAdapt=0;local busy=false; local suspended=false; local closing=false; local audioId; local lastSound=-100000
local function sound(file,at)
 if not file or not state.voices or not vh.audio or not at or vh.game_time()-lastSound<6000 then return end
 if audioId and vh.audio.playing(audioId) then return end
 local ok,id=pcall(vh.audio.play_at,'voice/'..file..'.mp3',at,12,{volume=.7})
 if ok and id then audioId=id; lastSound=vh.game_time() end
end
local tag='IBRA NIGHTLIFE vehicles';local furnishingTag='IBRA NIGHTLIFE furnish';local structureTag='IBRA NIGHTLIFE site kit';local rentalTag='IBRA NIGHTLIFE rental'
local function removeCar(car)
 if car and vh.entity_owner and vh.entity_owner(car)==tag then pcall(vh.delete_entity,car) end
end
local function removeFurnishing(o)
 if o and vh.entity_owner and vh.entity_owner(o)==furnishingTag then pcall(vh.delete_entity,o)end
end
local function clearSite(id)
 for k,r in pairs(raisedRuntime)do if not id or k==id then
  if r.trip then pcall(function()r.trip:stop()end)end
  if r.who then pcall(function()r.who:remove()end)end
  if r.vehicle then removeCar(r.vehicle)end
  for _,o in pairs(r.pieces or {})do if vh.entity_owner and vh.entity_owner(o)==structureTag then pcall(vh.delete_entity,o)end end
  local v=state.venues[k];if v and v.raised then v.siteReady=false;if v.siteBaseZ and v.spot then v.spot.z=v.siteBaseZ end end
  raisedRuntime[k]=nil
 end end
 for k,o in pairs(structures)do if not id or o.id==id then if vh.entity_owner and vh.entity_owner(o.entity)==structureTag then pcall(vh.delete_entity,o.entity)end;structures[k]=nil end end
 for k,m in pairs(siteMarkers)do if not id or m.id==id then pcall(vh.marker_remove,m.marker);siteMarkers[k]=nil end end
 for k,c in pairs(rentalVehicles)do if not id or k==id then if vh.entity_owner and vh.entity_owner(c)==rentalTag then pcall(vh.delete_entity,c)end;rentalVehicles[k]=nil end end
end
local function cleanLayout(id)
 clearSite(id)
 for k,o in pairs(furniture)do if not id or o.id==id then removeFurnishing(o.entity);furniture[k]=nil end end
 for k,w in pairs(staff)do if not id or w.id==id then
  local j=w.job;if j then if j.trip then pcall(function()j.trip:stop()end)end;if j.slot then reservedSlots[j.slot]=nil;displays[j.slot]=nil end;if j.asset then inTransit[j.asset.id]=nil end;if j.g then j.g.failed=true end;removeCar(j.car)end
  pcall(function()w.who:remove()end);staff[k]=nil
 end end
 if id then autoSeats[id]=nil else autoSeats={} end
end
local function retire(g)
 for _,r in pairs(staff)do if r.talking==g then r.talking=nil end end
 if g.selectedRecord and g.selectedRecord.reserved==g then g.selectedRecord.reserved=nil;call('ENTITY::FREEZE_ENTITY_POSITION',g.selectedRecord.entity,true)end
 if g.seat then g.seat=nil end
 if g.trip then pcall(function() g.trip:stop()end) end
 if g.who then pcall(function()g.who:remove()end)end
 removeCar(g.car);removeCar(g.purchasedCar)
end
local function clean(id)
 for i=#guests,1,-1 do local g=guests[i];if not id or g.id==id then retire(g);table.remove(guests,i)end end
 if not id or id=='dealer' then for k,c in pairs(displays) do removeCar(c.entity);displays[k]=nil end end
 cleanLayout(id)
 if audioId then pcall(vh.audio.stop,audioId); audioId=nil end
end
-- Map/minimap markers are game-owned IDs. Never report success until add returns an ID.
-- Distinct marker colours and Latin map labels remain readable even with the stock game's non-Arabic font.
local function marker(v,force)
 local s=state.venues[v.id]; local point=s.spot or s.entry; local existing=marks[v.id]
 if not point then return false end
 if not safe() then return false end
 if existing then
  if not force and dist(point,existing.point)<0.01 then return true end
  pcall(vh.marker_remove,existing.id); marks[v.id]=nil
 end
 local ok,id=pcall(vh.marker_add,point,'objective')
 if not ok or type(id)~='number' or id==0 then return false end
 marks[v.id]={id=id,point=point}
 local label='IBRA_NIGHTLIFE_'..v.id:upper()
 if vh.text_label and vh.marker_name then
  local labelOk,created=pcall(vh.text_label,label,v.mapName)
  if labelOk and created then pcall(vh.marker_name,id,label) end
 end
 if vh.marker_colour then pcall(vh.marker_colour,id,v.colour) end
 if vh.marker_scale then pcall(vh.marker_scale,id,1.1) end
 local details=''
 if vh.marker_info then local infoOk,info=pcall(vh.marker_info,id); if infoOk and type(info)=='table' then details=' category='..tostring(info.category)..' style='..tostring(info.style) end end
 vh.log('IBRA map marker created: '..v.mapName..' ('..id..')'..details)
 return true
end
local function showMarker(v)
 local s=state.venues[v.id];local point=s.spot or s.entry
 if not point then return notify('حدد موقع '..v.ar..' أولاً') end
 if not marker(v,true) then return notify('تعذر إنشاء علامة '..v.ar..' حالياً، ستتكرر المحاولة عند التجوال الحر') end
 local at=position(me());local d=at and math.floor(dist(at,point))
 notify(v.ar..' — علامة '..v.mapName..' بالخريطة'..(d and (' | المسافة '..d..' متر') or ''))
end
local function mapTick(pos)
 for _,v in ipairs(venues) do
  local s=state.venues[v.id];local point=s.spot or s.entry
  if point then
   marker(v,false) -- retry when the world was not ready at capture or reload
   local d=dist(pos,point)
   if d<=35 and not nearBy[v.id] then
    nearBy[v.id]=true
    notify('وصلت إلى '..v.ar..(s.owned and (s.enabled and ' — مشروعك مفتوح' or ' — مشروعك مغلق') or ' — موقعك المحفوظ'))
   elseif d>65 then nearBy[v.id]=nil end
  end
 end
end
local root=vh.page('IBRA NIGHTLIFE | مشاريع إبرا')
if vh.on then vh.on('ibra:nightlife:open',function()root:open()end)end
local pages={}; for _,v in ipairs(venues) do pages[v.id]=vh.page(v.name) end
local settings=vh.page('Settings / الإعدادات')
local arenaPage=vh.page('IBRA SPORTS / ساحات إبرا')
local activeArena=nil
local parkingSlot=1;local seatingSlot=1
local clockChoices={};for h=0,23 do clockChoices[#clockChoices+1]=string.format('%02d:00',h) end
local parkChoices={};for i=1,12 do parkChoices[i]=tostring(i)end
local seatChoices={};for i=1,8 do seatChoices[i]=tostring(i)end
local refresh;local validateSite;local validateRaised;local rentJetSki;local quickBuild
local function action(fn) return function(...) local ok,err=pcall(fn,...); if not ok then vh.log('IBRA action: '..tostring(err)); notify('صار خلل بالتنفيذ؛ جرب مرة ثانية') end end end
local function capture(v,key)
 if not safe() then return notify('Free roam only / التجوال الحر فقط') end
 local p=me(); local pos=position(p); if not pos then return notify('No player location') end
 if key=='water' then if call('PED::IS_PED_SWIMMING',p)~=true then return notify('حدد نقطة وأنت تسبح / swim first') end
 else if call('ENTITY::IS_ENTITY_IN_WATER',p)~=false then return notify('اختر أرض يابسة / use dry ground') end end
 local s=state.venues[v.id]
 if s.owned and (key=='entry' or key=='spot') then return notify('بع المشروع أولاً لتغيير موقعه / Sell the business before relocating') end
 if key=='spot' and s.entry and (dist(pos,s.entry)<2 or dist(pos,s.entry)>35) then return notify('النشاط على بعد 2–35 متر من المدخل') end
 if key=='entry' and s.spot and (dist(pos,s.spot)<2 or dist(pos,s.spot)>35) then return notify('المدخل على بعد 2–35 متر من النشاط') end
 if key=='water' and (not s.spot or dist(pos,s.spot)>20) then return notify('نقطة سباحة ضمن 20 متر من الشاطئ') end
 clean(v.id); s[key]=pos;if key=='entry'or key=='spot'then s.siteReady=false;s.siteGround=nil;s.raisedPlan=nil;s.siteBaseZ=nil end;nearBy[v.id]=nil; save(); local visible=marker(v,true); refresh(); notify('تم حفظ موقع '..v.ar..(visible and (' — '..v.mapName..' على الخريطة') or ' — العلامة بانتظار تحميل الخريطة'))
end
local function ready(s) return s.entry and s.spot and dist(s.entry,s.spot)>=2 and dist(s.entry,s.spot)<=35 end
local function needsBuilding(v) return v.id=='club' or v.id=='disco' or v.id=='bar' or v.id=='hotel' end
local function buildingUnavailable(v)
 vh.log('IBRA enclosed construction unavailable: '..v.id..'; no building collision/navigation verified')
 notify('البناء المغلق غير جاهز: يحتاج جدران وسقف وأبواب حقيقية. ما انخصم أي مبلغ.')
end
local function buy(v)
 local s=state.venues[v.id]; if s.owned then return end
 if needsBuilding(v) and s.siteMode then return buildingUnavailable(v)end
 if not ready(s) then return notify('حدد المدخل ومكان النشاط أولاً') end
 if s.siteMode and not s.siteReady and not (s.raised and s.raisedPlan) then if not validateSite or not validateSite(v,s)then return end end
 if state.balance<v.cost then return notify('رصيد المشروع غير كافي') end
 state.balance=state.balance-v.cost;state.spent=state.spent+v.cost;s.owned=true;s.enabled=false; save();marker(v);refresh();notify('Purchased / تم الشراء من حساب المود')
end
local salePending={}
local function sell(v)
 local s=state.venues[v.id]
 if not s.owned then salePending[v.id]=nil;return notify('المشروع غير مملوك / Not owned') end
 if not safe() then return notify('البيع متاح بالتجوال الحر فقط / Free roam only') end
 local t=(vh.ticks and vh.ticks()) or vh.game_time()
 if not salePending[v.id] or t>salePending[v.id] then
  salePending[v.id]=t+15000;notify('اضغط بيع مرة ثانية خلال 15 ثانية لتأكيد استرجاع $'..v.cost);return
 end
 salePending[v.id]=nil
 local before={};for k,val in pairs(s)do before[k]=val end
 local previousBalance,previousRefunds=state.balance,state.refunds
 s.owned=false;s.enabled=false;s.entry=nil;s.spot=nil;s.water=nil;s.room=nil;s.exit=nil;s.office=nil;s.lotEnd=nil;s.intake=nil;s.handoff=nil;s.parking={};s.seats={};s.siteMode=true;s.siteReady=false;s.siteGround=nil;s.raisedPlan=nil;s.siteBaseZ=nil;s.highest=nil;s.siteCorner=nil;s.testDrive=nil;s.rental=nil
 s.sales=s.sales+1;s.refunds=s.refunds+v.cost
 state.balance=state.balance+v.cost;state.refunds=state.refunds+v.cost
 if not save() then
  for k in pairs(s)do s[k]=nil end;for k,val in pairs(before)do s[k]=val end
  state.balance=previousBalance;state.refunds=previousRefunds;return notify('تعذر حفظ البيع؛ لم يتم بيع المشروع')
 end
 clean(v.id)
 local m=marks[v.id];if m then pcall(vh.marker_remove,m.id);marks[v.id]=nil end
 nearBy[v.id]=nil;refresh()
 notify('تم بيع '..v.ar..' واسترجاع $'..v.cost..' — حدد الموقع الجديد ثم اشترِ المشروع')
 vh.log('IBRA venue sold: '..v.id..' refund='..v.cost)
end
local function setOpen(v,on)
 local s=state.venues[v.id]; if on and (not s.owned or not ready(s)) then notify('Buy and configure first'); refresh();return end
 if on and s.siteMode and not s.siteReady and not (s.raised and s.raisedPlan) and (not validateSite or not validateSite(v,s))then refresh();return end
 s.enabled=on; if not on then clean(v.id) end;save();refresh();notify(on and 'Open / مفتوح خلال الدوام' or 'Closed / مغلق')
end
refresh=function()
 root:clear(); root:info('Business account / رصيد المشروع: $'..state.balance);root:info('Revenue $'..state.earned..' | Guests '..state.visits)
 root:info('Independent account / الحساب منفصل عن فلوس القصة')
 for _,v in ipairs(venues) do root:link(v.name..(state.venues[v.id].owned and ' [Owned]' or ''),pages[v.id]) end
 root:link('IBRA SPORTS / ساحات إبرا',arenaPage)
 root:link('Settings / الإعدادات',settings)
 arenaPage:clear()
 arenaPage:info('ألعاب مستقلة | Independent arenas')
 arenaPage:action('بناء حلبة سباق تلقائياً',action(function()vh.emit('ibra:racing:auto',{})end))
 arenaPage:action('بناء ساحة باركور تلقائياً',action(function()vh.emit('ibra:parkour:auto',{})end))
 arenaPage:action('بناء ملعب كرة السيارات تلقائياً',action(function()vh.emit('ibra:carball:auto',{})end))
 arenaPage:action('IBRA Racing / حلبة السباق',action(function()vh.emit('ibra:racing:open',{})end))
 arenaPage:action('IBRA Parkour / ساحة الباركور',action(function()vh.emit('ibra:parkour:open',{})end))
 arenaPage:action('IBRA Car Football / كرة السيارات',action(function()vh.emit('ibra:carball:open',{})end))
 arenaPage:action('Stop arenas and resume businesses / إيقاف الساحات واستئناف الأعمال',action(function()activeArena=nil;vh.emit('ibra:arena:active',{id='none'});notify('استؤنف عمل المشاريع')end))
 root:action('Refresh / تحديث',action(refresh))
 root:action('Close all venues / إغلاق الكل',action(function() for _,s in pairs(state.venues) do s.enabled=false end; clean();save();refresh() end))
 for _,v in ipairs(venues) do
  local s=state.venues[v.id]; local page=pages[v.id];page:clear();page:info('Price: $'..v.cost..' | Hours '..s.open..':00–'..s.close..':00'..(s.open==s.close and ' (24h)' or ''))
  page:info('Owned: '..(s.owned and 'Yes' or 'No')..' | Revenue: $'..s.income..' | Visits '..s.visits)
  page:info('قف بوسط الأرض اليابسة')
  if needsBuilding(v) then
   page:info('البناء المغلق غير متاح حالياً؛ الموقع القديم ليس بناية مكتملة.')
   page:info('الموقع الموجود خيار مستقل ولا ينشئ بناية جديدة.')
  end
  if s.pendingBuild then
   page:info('انتظر فحص المنصة؛ ابتعد شوي عن مركزها')
   page:action('إلغاء البناء | Cancel',action(function()clean(v.id);s.pendingBuild=false;s.siteReady=false;s.raisedPlan=nil;save();refresh();notify('ألغي الفحص؛ ما انخصم مبلغ جديد')end))
  else
  page:action(s.owned and 'بناء تلقائي للمشروع الحالي | Auto repair' or 'اشتر وابن هنا تلقائياً | Auto build',action(function()if quickBuild then vh.after(0,action(function()quickBuild(v)end))end end))
  page:info('الباقي تعديل يدوي اختياري')
  page:info('Entrance '..(s.entry and 'saved' or 'not set')..' | Venue '..(s.spot and 'saved' or 'not set'))
  page:action('Set entrance here / حدد المدخل',action(function() capture(v,'entry') end))
  page:action('Set customer area here / حدد مكان الزبائن',action(function() capture(v,'spot') end))
  if v.id=='beach' then
   page:action('Set water point (swim) / حدد نقطة السباحة',action(function() capture(v,'water') end))
   page:action('Set jet ski location (in water) / حدد موقع الجتسكي داخل الماء',action(function()
    if not safe()or not s.spot or call('PED::IS_PED_SWIMMING',me())~=true then return notify('حدد نقطة وأنت تسبح')end;local q=position(me());if q and dist(q,s.spot)<45 then s.rental=q;save();refresh();notify('تم حفظ موقع الجتسكي')end
   end))
   page:action('Prepare rental jet ski / تجهيز جتسكي للإيجار',action(function()if rentJetSki then vh.after(0,function()rentJetSki(v,s)end)end end))
  end
  page:toggle('New empty site / بناء مشروع على أرض فارغة',s.siteMode,action(function(on)clean(v.id);s.siteMode=on;if not on then s.raised=false end;s.siteReady=false;s.siteGround=nil;s.raisedPlan=nil;save();refresh()end))
  page:toggle('Elevated site / منصة مرتفعة فوق العائق',s.raised,action(function(on)
   if s.enabled then return notify('أغلق المشروع قبل تغيير طريقة البناء')end
   clean(v.id);s.raised=on;s.siteMode=true;s.siteReady=false;s.siteGround=nil;s.raisedPlan=nil;save();refresh()
  end))
  page:choice('Clearance above highest point / ارتفاع فوق أعلى نقطة',{'0.25 m','0.5 m','0.75 m','1 m','1.5 m'},s.raiseClearance,action(function(i)if s.enabled then return notify('أغلق المشروع أولاً')end;s.raiseClearance=number(i,1,1,5);s.raisedPlan=nil;s.siteReady=false;clean(v.id);save();refresh()end))
  page:action('Mark highest obstacle / حدد أعلى نقطة للعائق',action(function()
   if not safe()or not s.spot or s.enabled then return notify('حدد أعلى نقطة داخل الأرض قبل فتح المشروع')end
   local q=position(me());if q and dist(q,s.spot)<45 and call('ENTITY::IS_ENTITY_IN_WATER',me())==false then s.highest=q;s.raisedPlan=nil;s.siteReady=false;save();refresh();notify('تم حفظ ارتفاع العائق')end
  end))
  if s.raised then page:info(s.siteReady and 'Platform collision and travel confirmed / تم فحص المنصة والممرات' or (s.raisedPlan and 'Platform planned; testing collision / المخطط جاهز والفحص مستمر' or 'Survey raised site / افحص الأرض المرتفعة')) end
  page:info(s.siteMode and (s.siteReady and 'Site checked / تم فحص الأرض' or 'Site not checked / لم تُفحص الأرض')or 'Existing location / الموقع الحالي')
  page:action('Set site outer corner / حدد طرف الأرض',action(function()
   if not safe()or not s.spot then return end;local q=position(me());if q and dist(q,s.spot)>=8 and dist(q,s.spot)<=35 and call('ENTITY::IS_ENTITY_IN_WATER',me())==false then s.siteCorner=q;s.siteReady=false;s.siteGround=nil;s.raisedPlan=nil;clean(v.id);save();refresh();notify('تم تحديد الطرف؛ افحص الأرض')end
  end))
  page:action('Survey and prepare site / فحص وتجهيز أرض المشروع',action(function()if not safe()then return end;if not s.entry or not s.spot then return notify('حدد المدخل ثم مركز الأرض')end;s.siteMode=true;clean(v.id);if validateSite(v,s)then refresh();notify(s.raised and 'تم تخطيط المنصة والرمبات؛ افتح المشروع لتجهيزها واختبار التصادم والمسارات' or 'الموقع صالح مبدئياً؛ تُبنى القطع الخفيفة عند فتح المشروع')else refresh()end end))
  page:action('Set exit here / حدد مخرج الزبائن',action(function()
   if not safe() or not s.spot then return notify('حدد النشاط أولاً')end;local q=position(me())
   if not q or dist(q,s.spot)>45 or dist(q,s.entry)<5 or call('ENTITY::IS_ENTITY_IN_WATER',me())~=false then return notify('اختر مخرجاً يابساً يبعد 5 أمتار عن المدخل')end
   s.exit=q;save();refresh();notify('تم حفظ المخرج')
  end))
  page:action('Set office here / حدد مكان المكتب والاستقبال',action(function()
   if not safe() or not s.spot then return notify('حدد النشاط أولاً')end;local q=position(me());if not q or dist(q,s.spot)>30 or call('ENTITY::IS_ENTITY_IN_WATER',me())~=false then return notify('اختر أرضاً يابسة قريبة من المشروع')end
   cleanLayout(v.id);s.office=q;save();refresh();notify('تم حفظ مكان المكتب')
  end))
  page:toggle('Automatic furniture / تأثيث تلقائي',s.furnish,action(function(on)s.furnish=on;cleanLayout(v.id);save();refresh()end))
  page:action('Rebuild layout / إعادة ترتيب المكان',action(function()clean(v.id);refresh();notify('سيُعاد ترتيب المشروع تدريجياً دون تغيير ملكيته أو رصيده')end))
  page:toggle('Employees / الموظفون',s.staffEnabled,action(function(on)s.staffEnabled=on;cleanLayout(v.id);save();refresh()end))
  page:choice('Space size / حجم المساحة',{'Compact / صغيرة','Normal / متوسطة','Wide / واسعة'},s.layoutSize,action(function(i)s.layoutSize=number(i,2,1,3);s.siteReady=false;s.siteGround=nil;s.raisedPlan=nil;clean(v.id);save();refresh()end))
  page:choice('Opening hour / ساعة الفتح',clockChoices,s.open+1,action(function(i)s.open=number(i-1,s.open,0,23);save();refresh()end))
  page:choice('Closing hour / ساعة الإغلاق',clockChoices,s.close+1,action(function(i)s.close=number(i-1,s.close,0,23);save();refresh()end))
  if v.id=='bar' or v.id=='club' or v.id=='disco' then
   page:choice('Seat slot / خانة الجلوس',seatChoices,seatingSlot,action(function(i)seatingSlot=number(i,1,1,8)end))
   page:action('Save existing chair or barstool / حدد مكان كرسي موجود',action(function()
    if not safe()then return end;local q=position(me());if not q or not s.spot or dist(q,s.spot)>20 then return notify('اختر كرسي موجود قريباً من مكان الزبائن')end
    for k,a in pairs(s.seats)do if k~=tostring(seatingSlot) and dist(q,a.pos)<1.4 then return notify('هذا المكان محفوظ أصلاً')end end
    s.seats[tostring(seatingSlot)]={pos=q,heading=call('ENTITY::GET_ENTITY_HEADING',me())or 0};save();refresh();notify('تم حفظ مكان الجلوس')
   end))
  end
  if v.id=='dealer' then
   page:info('Sold / مباعة: '..s.sold..' | Bought / مشتراة: '..s.bought)
   local assets=0;for _ in pairs(s.inventory)do assets=assets+1 end;page:info('ملك IBRA / Inventory: '..assets..' | 168 catalog models / موديلات')
   page:action('Set test-drive track / حدد مكان تجربة القيادة',action(function()if not safe()or not s.spot then return end;local q=position(me());if q and dist(q,s.spot)>8 and dist(q,s.spot)<60 and call('ENTITY::IS_ENTITY_IN_WATER',me())==false then s.testDrive=q;save();refresh();notify('تم تحديد مكان تجربة القيادة')end end))
   page:action('Set trade-in point / حدد مكان استلام السيارات',action(function()if not safe()or not s.spot then return end;local q=position(me());if q and dist(q,s.spot)<45 and call('ENTITY::IS_ENTITY_IN_WATER',me())==false then s.intake=q;save();refresh();notify('تم حفظ مكان الاستلام')end end))
   page:action('Set vehicle handover point / حدد مكان تسليم السيارات',action(function()if not safe()or not s.spot then return end;local q=position(me());if q and dist(q,s.spot)<45 and dist(q,s.intake or s.entry)>6 and call('ENTITY::IS_ENTITY_IN_WATER',me())==false then s.handoff=q;save();refresh();notify('تم حفظ مكان التسليم')else notify('حدد موقع تسليم يبعد 6 أمتار عن الاستلام')end end))
   page:info('صفوف عرض وممر مركزي / Organised parking rows and central lane')
   page:action('Set end of display row / حدد نهاية صف السيارات',action(function()if not safe()or not s.spot then return end;local q=position(me());if not q or dist(q,s.spot)>45 or dist(q,s.spot)<6 or call('ENTITY::IS_ENTITY_IN_WATER',me())~=false then return notify('حدد نهاية صف خالية قريبة من المعرض')end;s.lotEnd=q;clean(v.id);save();refresh();notify('تم تحديد نهاية الصف')end))
   for _,k in ipairs({'banshee','comet','sultan','buffalo'})do page:info(k..' : '..(s.stock[k] or 0))end
   page:choice('Showroom space / خانة سيارة',parkChoices,parkingSlot,action(function(i)parkingSlot=number(i,1,1,12)end))
   page:action('Save display parking / حدد مكان عرض السيارة',action(function()
    if not safe() then return end;local q=position(me());if not q or not s.spot or dist(q,s.spot)>45 then return notify('حدد مكان عرض قريباً من المعرض') end
    if call('ENTITY::IS_ENTITY_IN_WATER',me())~=false then return notify('اختر مكاناً يابساً') end
    for k,u in pairs(s.parking)do if k~=tostring(parkingSlot) and dist(q,u.pos)<6 then return notify('اترك 6 أمتار على الأقل بين السيارات')end end
    removeCar(displays[tostring(parkingSlot)] and displays[tostring(parkingSlot)].entity);displays[tostring(parkingSlot)]=nil;s.parking[tostring(parkingSlot)]={pos=q,heading=call('ENTITY::GET_ENTITY_HEADING',me()) or 0};save();refresh();notify('تم حفظ خانة عرض السيارة')
   end))
  elseif v.id=='market' then
   page:info('Stock / البضاعة: '..s.goods..' | Sold / المبيعات: '..s.sold)
   page:action('Buy 50 products / اشتر 50 قطعة',action(function()if not s.owned then return notify('اشتر المشروع أولاً')end;if state.balance<250 then return notify('رصيد غير كافي')end;state.balance=state.balance-250;state.spent=state.spent+250;s.expenses=s.expenses+250;s.goods=math.min(100000,s.goods+50);save();refresh()end))
  elseif v.id=='hotel' then
   page:info('Bookings / الحجوزات: '..s.bookings)
   page:action('Set room entrance / حدد مدخل الغرف',action(function()if not safe()then return end;local q=position(me());if not q or not s.spot or dist(q,s.spot)>35 or call('ENTITY::IS_ENTITY_IN_WATER',me())~=false then return notify('حدد مدخل غرف قريباً على أرض يابسة')end;s.room=q;save();refresh()end))
   page:choice('Room price / سعر حجز الغرفة',{'$50','$80','$120','$150','$200','$300'},({[50]=1,[80]=2,[120]=3,[150]=4,[200]=5,[300]=6})[s.roomRate] or 3,action(function(i)s.roomRate=({50,80,120,150,200,300})[i] or 120;save();refresh()end))
  end
  page:action('Buy / شراء',action(function() buy(v) end))
  if s.owned then page:action('Sell business / بيع المشروع ($'..v.cost..')',action(function() sell(v) end)) end
  page:action('Buy and open / شراء وفتح',action(function() buy(v); if s.owned then setOpen(v,true) end end))
  page:action('Go to nearby venue / الانتقال للمكان القريب',action(function()
   if not safe() then return notify('Free roam only / التجوال الحر فقط') end
   local ped=me();local target=s.spot or s.entry;local d=dist(position(ped),target)
   if not target then return notify('Set location first / حدد الموقع أولاً') end
   if d>120 then return notify('Approach the map marker first / اقترب من علامة الخريطة أولاً') end
   if call('PED::GET_VEHICLE_PED_IS_USING',ped,false) then return notify('Get out of vehicle first / انزل من السيارة أولاً') end
   call('ENTITY::SET_ENTITY_COORDS',ped,target,false,false,false,false,-1.0)
   vh.log('IBRA manual visit: '..v.id..' distance='..tostring(dist(position(ped),target)))
  end))
  page:toggle('Open / فتح المشروع',s.enabled,action(function(on) setOpen(v,on) end))
  if v.id~='dealer' and v.id~='market' and v.id~='hotel' then page:choice('Admission / سعر الدخول',{'Free','$25','$50','$75','$100','$150'},({[0]=1,[25]=2,[50]=3,[75]=4,[100]=5,[150]=6})[s.ticket] or 3,action(function(i) s.ticket=({0,25,50,75,100,150})[i] or v.ticket;save();refresh() end)) end
  page:choice('Dress code / ملابس الزبائن',{'Auto','Casual / عادي','Formal / رسمي','Nightlife / سهر','Swimwear / مايوه','Naturist / بالغين فقط'},s.dress,action(function(i) s.dress=number(i,1,1,6);clean(v.id);save();refresh() end))
  local point=s.spot or s.entry; if point then page:info(string.format('الموقع / Location: %.0f, %.0f, %.0f',point.x,point.y,point.z)) end
  page:action('Show on map / على الخريطة',action(function() showMarker(v) end))
  end
 end
 settings:clear();settings:toggle('Open all hours / يعمل 24 ساعة',state.allDay,action(function(on) state.allDay=on;save();refresh() end))
 settings:toggle('Iraqi voices / الأصوات العراقية',state.voices,action(function(on) state.voices=on;if not on and audioId then pcall(vh.audio.stop,audioId);audioId=nil end;save();refresh() end))
 settings:choice('Crowd load / كثافة الزبائن',{'Adaptive / تلقائي','Performance / خفيف','Busy / مزدحم'},state.crowdMode,action(function(i)state.crowdMode=number(i,1,1,3);save();refresh()end))
 settings:info('Continuous admissions / الزيارات مستمرة بلا حد إجمالي')
 settings:info('Visible crowd grows and shrinks with performance / العدد المرئي حسب الأداء')
end
refresh()
local models={
 club={'a_m_y_aa_nightlife_casual_mixed_mid_00','a_f_y_aa_nightlife_casual_mixed_mid_00'},
 bar={'a_m_y_aa_genpop_casual_mixed_mid_00','a_f_y_aa_genpop_casual_mixed_mid_00'},
 disco={'a_f_y_aa_localnightlife_casual_mixed_mid_00','a_m_y_aa_raver_nightlife_mixed_mid_00'},
 beach={'a_f_y_aa_touristgeneral_mixed_mixed_mid_00','a_m_y_aa_tourist_casual_mixed_mid_00'},
 swim={'a_f_y_aa_touristhipster_swim_mixed_mid_00','a_m_y_aa_touristhipster_swim_mixed_mid_00'},
}
local dressModels={
 [2]={'a_m_y_aa_genpop_casual_mixed_mid_00','a_f_y_aa_genpop_casual_mixed_mid_00'},
 [3]={'a_m_m_aa_corporate_formal_mixed_high_00','a_f_m_aa_corporate_formal_mixed_high_00'},
 [4]={'a_m_y_aa_localnightlife_casual_mixed_mid_00','a_f_y_aa_localnightlife_casual_mixed_mid_00'},
 [5]={'a_m_y_aa_touristhipster_swim_mixed_mid_00','a_f_y_aa_touristhipster_swim_mixed_mid_00'},
 [6]={'a_m_m_aa_nudist_nude_mixed_mid_00','a_f_m_aa_nudist_nude_mixed_mid_00'},
}
-- Public SDK scenario IDs: ViceHook v0.31.0 menu/scenariolist.h.
-- No new game assets; use existing scenery and model names resolved at runtime.
local scenarios={
 club={0x6BDDE801,0x68AA60CB,0x2D4B22B4,0x0B063999,0xA399EA23,0xA98783F1},
 bar={0x68AA60CB,0xF65E45FB,0x0B063999,0x2D4B22B4,0xA399EA23,0xCC094284},
 disco={0x7785B0CE,0xB99AA242,0xA9227024,0x68AA60CB,0x0B063999},
 beach={0xB8843E57,0xE2BCA31D,0x0567F8BF,0xCC094284,0xADC6AB66,0x6F76B60F,0x74A70E3A,0xA399EA23,0x68AA60CB},
 dealer={0xA1784D18,0x1B0344F7,0xA98783F1},
 market={0xD09D982D,0x7D7D1A98,0x254CE80A},
 hotel={0xC6315488,0xA98783F1,0xFED8352F}
}
local general=models.bar
models.dealer=general;models.market=general;models.hotel=general
local oldVoices={club=true,bar=true,disco=true,beach=true}
local cars={'banshee','comet','sultan','buffalo','dominator','gauntlet','baller','fugitive','devanity','impaler6','manana','parkland','sentinelclassic2','stanier55','sungrazer','woodland','akane','blista2','vigero3','zion2','arcturus','cypher','dominator7','drafter','fr36','futo','penumbra','penumbraff','vectre','hermes','hustler','slamvan','raiden','schutzen','emerus','thrax','zorrusso','jubilee','paragon','windsor2','buccaneer','chino','deviant','dominator9','dominatorclassic','gauntlet4','gauntlet5','phoenix','ruiner','stallion','transgressor','tulip','tulip2','vamos','bandito','bfinjection4','bison4','dominatorbuggy','marshall','mesa','outlaw','swamp','wastelander','bison','bison1800','bison3800','bison900','bobcatxl','caracara4x4','contender','crawler','declasse500','ganado','kamacho','montagnepu','picador','rancher','rebel','reclaimer','reclaimerclassic','riata','riataclassic','sandkingxt','walton','yosemite','yosemite1500','animus','asterope2','bogan','buffalo6','chavosxs','emperor','feroci','greta','grouse','impaler5','intruder','lowline','meritlx','pmp700','primo','schafter3','schafters','stanier','stanierg2','sugoi','tailgater2','vstr','willard','carbonizzare','comet7','cometretro','coquette','coquette4','elegy','growler','italirsx','jugular','neon','cheetah2','coquette2','infernus2','lasso','mambagt','wymankitcar','furia','tempesta','vitello','aleutian','allander','astron','baller2','baller8','cavalcade3','dorado','dubsta','granger','granger3600lx','gresleyxt','hellion','landstalker2','montagne','montagnexl','reblagts','toros','xls','benson','biff','guardiantx2','hauler','mb210','mule','packer','phantom3','rubble','tiptruck','towtruck','boxville','burrito','journey','minivan','moocher','rumpo','shifter','speedo','spritz','taco','trotter','vivanite','voyager','youga2','yougaxl'}
local modelCache={}
local function availableCar(name)
 if modelCache[name]~=nil then return modelCache[name]or nil end
 if not vh.find_model then return nil end
 local ok,key,kind=pcall(vh.find_model,name);if ok and key and kind=='vehicle'then modelCache[name]=key;return key end;modelCache[name]=false
end
local function resolveCar(index)
 for i=0,#cars-1 do local name=cars[(index+i-1)%#cars+1];local model=availableCar(name);if model then return name,model end end
end
local function unit(s)
 local dx,dy=s.spot.x-s.entry.x,s.spot.y-s.entry.y
 local mag=math.sqrt(dx*dx+dy*dy)
 if mag<0.01 then return 0,1 end;return dx/mag,dy/mag
end
local function shift(q,dx,dy,side,forward)
 return {x=q.x+dx*forward-dy*side,y=q.y+dy*forward+dx*side,z=q.z}
end
local function exitPoint(s)
 if s.exit then return s.exit end
 local dx,dy=unit(s);return shift(s.spot,dx,dy,0,12)
end
local function departurePoint(s)
 local dx,dy=unit(s);return shift(exitPoint(s),dx,dy,8,55)
end
local function entitySpacing(pos,distance,exclude)
 for _,name in ipairs({tag,furnishingTag,rentalTag})do
  if vh.entities_owned then
   local ok,list=pcall(vh.entities_owned,name)
   if ok and type(list)=='table'then for _,e in ipairs(list)do
    if e~=exclude and call('ENTITY::DOES_ENTITY_EXIST',e)==true then local q=position(e);if q and dist(q,pos)<distance then return false end end
   end end
  end
 end
 return true
end
local function clearGround(pos,r)
 -- Test just above the surface, not the pavement itself. Refuse if the host cannot answer.
 local probe={x=pos.x,y=pos.y,z=pos.z+1.35}
 return call('MISC::IS_POSITION_OCCUPIED',probe,r,false,true,true,false,false,nil,false)==false
end
local function siteShape(v,s)
 local dx,dy=unit(s);local sizes=v.id=='dealer'and {{11,15},{15,19},{20,24}}or v.id=='beach'and {{10,12},{14,16},{19,22}}or {{8,9},{11,13},{15,18}}
 local profile=sizes[s.layoutSize]or sizes[2];local w,d=profile[1],profile[2]
 if s.raised and s.raisedPlan and type(s.raisedPlan.w)=='number'and type(s.raisedPlan.d)=='number'then return {dx=dx,dy=dy,w=s.raisedPlan.w,d=s.raisedPlan.d,heading=math.atan(dx,dy)}end
 if s.siteCorner then
  local cx,cy=s.siteCorner.x-s.spot.x,s.siteCorner.y-s.spot.y
  w=math.max(8,math.min(24,math.abs(-dy*cx+dx*cy)));d=math.max(8,math.min(28,math.abs(dx*cx+dy*cy)))
 end
 return {dx=dx,dy=dy,w=w,d=d,heading=math.atan(dx,dy)}
end
local function groundSample(q,allowSlope)
 if not vh.buffer then return nil end
 local ok,z,n=pcall(function()return vh.buffer(64),vh.buffer(64)end);if not ok then return nil end
 local hit=call('MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD',{x=q.x,y=q.y,z=q.z+12},z,n)
 if hit~=true then return nil end
 local zok,h=pcall(function()return z:f32(0)end)
 local nok,normal=pcall(function()return n:vector(0)end)
 if not zok or type(h)~='number'or h~=h or math.abs(h-q.z)>(allowSlope and 12 or 5) or not nok or type(normal)~='table'or type(normal.z)~='number'or normal.z<(allowSlope and .2 or .9) then return nil end
 return h
end
validateSite=function(v,s,quiet)
 local function fail(reason)s.siteReady=false;if not quiet then notify(reason)end;return false,reason end
 if not safe()or not ready(s)then return fail('وقف باللعب الحر وحدد أرض يابسة')end
 if s.raised then if validateRaised then return validateRaised(v,s,quiet)end;return fail('فحص المنصة مو متاح')end
 local shape=siteShape(v,s);local minZ,maxZ=math.huge,-math.huge
 local points={{0,0},{-shape.w+1,-shape.d+1},{shape.w-1,-shape.d+1},{-shape.w+1,shape.d-1},{shape.w-1,shape.d-1},{0,shape.d-1},{0,-shape.d+1}}
 for _,a in ipairs(points)do
  local q=shift(s.spot,shape.dx,shape.dy,a[1],a[2]);local h=groundSample(q)
  if not h then return fail('الأرض مائلة أو ما تنقاس. تحرك شوي لأرض مستوية')end
  minZ=math.min(minZ,h);maxZ=math.max(maxZ,h)
  local probe={x=q.x,y=q.y,z=h+1.5}
  if call('MISC::IS_POSITION_OCCUPIED',probe,.75,true,true,true,true,true,me(),false)~=false then return fail('اكو عائق بالمكان. تحرك شوي وجرب')end
 end
 if maxZ-minZ>1.15 then return fail('فرق ارتفاع الأرض كبير. جرب منصة أو مكان أقل ميل')end
 s.siteGround=(minZ+maxZ)*.5;s.siteReady=true
 local function point(side,forward)local q=shift(s.spot,shape.dx,shape.dy,side,forward);q.z=s.siteGround;return q end
 if not s.exit then s.exit=point(0,shape.d-2)end
 if not s.office then s.office=point(-shape.w*.55,-shape.d*.28)end
 if v.id=='dealer' then
  if not s.intake then s.intake=point(-shape.w*.65,-shape.d+3)end
  if not s.handoff then s.handoff=point(shape.w*.65,shape.d-4)end
  if not s.testDrive then s.testDrive=point(0,shape.d-4)end
 end
 if not quiet then save()end;vh.log('IBRA site survey approved: '..v.id..' flatness='..string.format('%.2f',maxZ-minZ)..' width='..shape.w*2 ..' depth='..shape.d*2)
 return true
end
local function trySpawnCar(model,pos,heading,checkParking,asset)
 if not model or not vh.spawn_vehicle or not vh.entity_owner then return nil end
 local here=position(me());if not here or dist(here,pos)<4 or not entitySpacing(pos,6.2)then return nil end
 local close=call('VEHICLE::GET_CLOSEST_VEHICLE',pos,5.8,0,0)
 if close and call('ENTITY::DOES_ENTITY_EXIST',close)==true then return nil end
 if checkParking and not clearGround(pos,1.25)then return nil end
 local ok,c=pcall(vh.spawn_vehicle,model,pos,heading)
 if ok and c then
  if vh.entity_owner(c,tag)~=true then pcall(vh.delete_entity,c);return nil end
  if asset and asset.plate and vh.vehicle_plate_set then pcall(vh.vehicle_plate_set,c,asset.plate)end
  if vh.wait then vh.wait(0)end
  local landed=position(c)
  if not landed or dist(landed,pos)>2.0 or not entitySpacing(landed,6.2,c)then
   -- Some hosts snap freshly spawned cars to the same road node. Put this own car on its assigned space,
   -- then check the returned coordinates before retaining it.
   call('ENTITY::SET_ENTITY_COORDS',c,pos,false,false,false,false,-1.0)
   call('ENTITY::SET_ENTITY_HEADING',c,heading)
   if vh.wait then vh.wait(0)end
   landed=position(c)
  end
  if not landed or dist(landed,pos)>2.0 or not entitySpacing(landed,6.2,c)then
   vh.log('IBRA rejected overlapping spawn');removeCar(c);return nil
  end
  if asset and vh.add_part then for i,k in ipairs(asset.parts or {})do if i>64 then break end;pcall(vh.add_part,c,k)end end
  return c
 end
end
local function displayLocations(s)
 local locations={};local count=0;local base
 for i=1,12 do local k=tostring(i);local p=s.parking[k];if p then locations[k]=p;count=count+1;base=base or p end end
 local dx,dy=unit(s);local heading=base and base.heading or math.atan(dx,dy)
 local function accept(slot,q,h)
  if dist(q,s.entry)<5.5 or dist(q,exitPoint(s))<5.5 or dist(q,s.spot)>44 then return end
  for _,p in pairs(locations)do if dist(q,p.pos)<6.5 then return end end
  locations[slot]={pos=q,heading=h,auto=true}
 end
 -- Central lane follows the entrance to the venue. Two neat rows flank the lane.
 local length=s.layoutSize==1 and 2 or s.layoutSize==3 and 4 or 3
 for row=1,2 do
  for i=1,length do
   local lateral=(row==1 and -1 or 1)*8
   local forward=(i-(length+1)/2)*8
   local q=shift(s.spot,dx,dy,lateral,forward)
   accept('row'..row..'_'..i,q,heading)
  end
 end
 if s.lotEnd and base then
  local vx,vy=s.lotEnd.x-base.pos.x,s.lotEnd.y-base.pos.y;local mag=math.sqrt(vx*vx+vy*vy)
  if mag>=7 then for i=1,math.min(6,math.floor(mag/7))do accept('marked'..i,{x=base.pos.x+vx*i*7/mag,y=base.pos.y+vy*i*7/mag,z=base.pos.z+(s.lotEnd.z-base.pos.z)*i*7/mag},base.heading)end end
 end
 return locations
end
local function stockAsset(s,name)
 local shown={};for _,r in pairs(displays)do if r.asset then shown[r.asset.id]=true end end
 for id,a in pairs(s.inventory)do if a.model==name and not shown[id]and not inTransit[id]then return a end end
end
local function showStock(s,locations)
 local inventory={}
 for _,k in ipairs(cars)do if (s.stock[k] or 0)>0 and availableCar(k) then inventory[#inventory+1]=k end end
 if #inventory==0 then return end
 local slots={};for k in pairs(locations)do slots[#slots+1]=k end;table.sort(slots);local count=0;for _ in pairs(displays)do count=count+1 end;local max=s.layoutSize==1 and 4 or s.layoutSize==3 and 8 or 6;if count>=max then return end
 local displayed={};for _,c in pairs(displays)do displayed[c.name]=(displayed[c.name]or 0)+1 end
 for i,slot in ipairs(slots)do
  local loc=locations[slot]
  if not displays[slot] and not reservedSlots[slot] then
   local name
   for j=0,#inventory-1 do local candidate=inventory[(i+j-1)%#inventory+1];if (displayed[candidate]or 0)<(s.stock[candidate]or 0) and stockAsset(s,candidate)then name=candidate;break end end
   if name then
    local asset=stockAsset(s,name);local c=asset and trySpawnCar(availableCar(name),loc.pos,loc.heading,loc.auto==true,asset)
    if c then call('ENTITY::FREEZE_ENTITY_POSITION',c,true);displays[slot]={entity=c,name=name,slot=slot,pos=loc.pos,heading=loc.heading,asset=asset};vh.log('IBRA showroom display: '..slot..' '..name);return end
   end
  end
 end
end
local function clearDisplay(slot)
 local record=displays[slot];if record then if record.reserved then record.reserved.failed=true end;removeCar(record.entity);displays[slot]=nil end
end
local function syncDisplay(s)
 local positions=displayLocations(s);local counts={}
 for slot,r in pairs(displays)do
  if call('ENTITY::DOES_ENTITY_EXIST',r.entity)~=true then if r.reserved then r.reserved.failed=true end;displays[slot]=nil
  elseif not positions[slot] then clearDisplay(slot)
  else counts[r.name]=(counts[r.name]or 0)+1;if counts[r.name]>(s.stock[r.name]or 0) and not r.reserved then clearDisplay(slot) end end
 end
 showStock(s,positions)
end
-- Furniture and staff: SDK catalog names resolved in-game; never replace map assets.
local decorationCatalog={
 dealer={{'desk','prop_am_desk_office_01a',-4,2},{'chair','prop_am_chair_office_01a',-4,0},{'table','prop_am_table_coffee_modshop_01a',-3,4}},
 market={{'counter','prop_am_counter_retail_06a',-4,2},{'shelf','mint_shelf_grocery_central_01a',4,2},{'fridge','prop_am_chiller_drinks_01a',4,-2}},
 bar={{'counter','mint_bar_wood_01a',-4,2},{'stool1','prop_am_chair_stool_01a',-2.2,1.4,true},{'stool2','prop_am_chair_stool_01a',-2.2,3.2,true},{'table','prop_am_table_coffee_01a',3,3}},
 club={{'desk','mint_reception_desk_03a',-4,2},{'counter','mint_bar_01a',4,2},{'stool1','prop_am_chair_stool_02a',2.2,2,true},{'table','prop_am_table_coffee_02a',-3,-3}},
 disco={{'desk','prop_am_desk_office_01a',-4,2},{'counter','mint_bar_01a',4,2},{'stool1','prop_am_chair_stool_03a',2.2,2,true},{'table','prop_am_table_coffee_02a',-3,-3}},
 beach={{'desk','prop_am_table_dining_01a',-4,2},{'deck1','prop_am_chair_deck_01a',4,1},{'deck2','prop_am_chair_deck_01a',4,3},{'ball','prop_am_beachball_01a',3,-4}},
 hotel={{'desk','mint_reception_desk_01a',-4,2},{'chair','prop_am_chair_office_02a',-4,0},{'table','prop_am_table_coffee_01a',3,3},{'lounge','prop_am_chair_arm_01a',3,1}}
}
local employeeCatalog={
 dealer={'s_m_x_aa_shopkeepercarsales_00','s_f_x_aa_shopkeepercarsales_00'},
 market={'s_f_x_aa_shopkeeperbodega_00','s_m_x_aa_shopkeeperbodega_00'},
 bar={'s_m_x_aa_bartenderdive_00','s_f_x_aa_bartenderdive_00'},
 club={'s_f_x_aa_barstaffcasual_00','s_m_x_aa_bouncerlow_00'},
 disco={'s_f_x_aa_barhipsterstaff_00','s_m_x_aa_bouncerlow_00'},
 beach={'s_f_x_aa_restaurantstaffbeachclub_00','s_f_x_aa_djbeach_mixed_mixed_mid_00'},
 hotel={'s_f_x_aa_hotelstafffrontdeskmid_00','s_f_x_aa_hotelstaffcasual_00'}
}
local function officePosition(s)
 if s.office then return s.office end
 local dx,dy=unit(s);return shift(s.spot,dx,dy,-4,2)
end
local propRetry={}
local function furnishingPosition(s,a)
 local dx,dy=unit(s);local scale=s.layoutSize==1 and .85 or s.layoutSize==3 and 1.35 or 1
 if a[1]=='desk' or a[1]=='counter' and (s.office~=nil) then return officePosition(s)end
 return shift(s.spot,dx,dy,a[3]*scale,a[4]*scale)
end
local function placeFurniture(v,s,a,now)
 local key=v.id..':'..a[1]
 if furniture[key] and call('ENTITY::DOES_ENTITY_EXIST',furniture[key].entity)==true then return false end
 if propRetry[key] and now-propRetry[key]<20000 then return false end
 propRetry[key]=now
 if not vh.find_model or not vh.spawn_object or not vh.entity_owner then return false end
 local model,kind=vh.find_model(a[2]);if not model or kind~='object' then return false end
 local q=furnishingPosition(s,a);local here=position(me())
 if not here or dist(here,q)<2.2 or dist(q,s.entry)<2.2 or dist(q,exitPoint(s))<2.2 or not entitySpacing(q,1.25)then return false end
 -- An explicitly chosen office is a user-designated installation point; auto objects require free space.
 if not (s.office and (a[1]=='desk' or a[1]=='counter')) and not clearGround(q,.5) then vh.log('IBRA layout space occupied: '..v.id..' '..a[1]);return false end
 local ok,o=pcall(vh.spawn_object,model,q)
 if not ok or not o then return false end
 if vh.entity_owner(o,furnishingTag)~=true then pcall(vh.delete_entity,o);return false end
 local dx,dy=unit(s);local heading=math.atan(dx,dy)
 local landed=position(o)
 if not landed or dist(landed,q)>1.0 then call('ENTITY::SET_ENTITY_COORDS',o,q,false,false,false,false,-1.0);if vh.wait then vh.wait(0)end;landed=position(o)end
 if not landed or dist(landed,q)>1.0 or not entitySpacing(landed,1.25,o) then removeFurnishing(o);return false end
 call('ENTITY::SET_ENTITY_HEADING',o,heading)
 call('ENTITY::FREEZE_ENTITY_POSITION',o,true)
 furniture[key]={id=v.id,entity=o,pos=q}
 if a[5] then autoSeats[v.id]=autoSeats[v.id]or {};autoSeats[v.id][key]={pos=q,heading=heading,entity=o}end
 vh.log('IBRA layout placed: '..v.id..' '..a[1]..' '..a[2]);return true
end
local function placeEmployee(v,s,i,now)
 local key=v.id..':employee'..i;local r=staff[key]
 if r and r.who:alive()then
  if r.job or r.talking then return false end
  if now-r.last>=16000 then
   r.last=now;local nearest;local best=6
   for _,g in ipairs(guests)do if g.id==v.id and g.who:alive() then local d=dist(r.who:pos(),g.who:pos());if d<best then nearest=g;best=d end end end
   if nearest then call('TASK::TASK_TURN_PED_TO_FACE_ENTITY',r.who.ped,nearest.who.ped,3000,0.0,0.0,0.0)
   else call('TASK::TASK_START_SCENARIO_IN_PLACE_HASH',r.who.ped,0x2380A8BF,-1,true,0,call('ENTITY::GET_ENTITY_HEADING',r.who.ped)or 0,false)end
  end
  return false
 end
 if propRetry[key] and now-propRetry[key]<20000 then return false end
 propRetry[key]=now
 local m=employeeCatalog[v.id][i];if not m then return false end
 local dx,dy=unit(s);local q=shift(officePosition(s),dx,dy,i==1 and -1.5 or 2.4,-1.2)
 local here=position(me());if not here or dist(here,q)<2 or not entitySpacing(q,1.2)then return false end
 local who=npc.spawn(m,q,{side='neutral',name='IBRA Staff'})
 if not who then return false end
 staff[key]={id=v.id,who=who,last=now-16000};vh.log('IBRA employee spawned: '..v.id..' '..m);return true
end
-- A lightweight construction kit built from catalog objects only. Never deletes world geometry or changes terrain.
local siteCatalog={
 dealer={{'office_shell','mint_prefab_cabin_01a',-.68,-.55},{'showroom_cover','prefab_am_canopy_01',.52,-.50},{'intake_cone','prop_am_roadcone_01a',-.66,-.85},{'delivery_cone','prop_am_roadcone_01b',.66,.72},{'track_cone1','prop_am_roadcone_02a',-.20,.62},{'track_cone2','prop_am_roadcone_02b',.20,.62}},
 club={{'reception','prop_am_gazebo_07a',-.58,-.53},{'main_cover','prefab_am_canopy_02',.45,.35},{'dance_surface','mint_nm33_aph1b_floor_01a',0,.15,true},{'speaker1','prop_am_speaker_stage_01a',-.38,.42},{'speaker2','prop_am_speaker_stage_01a',.38,.42}},
 disco={{'reception','prop_am_gazebo_11a',-.58,-.53},{'dance_cover','prefab_am_canopy_03',.43,.3},{'dance_surface','mint_nm33_aph1b_floor_02a',0,.15,true},{'speaker1','prop_am_speaker_stage_02a',-.38,.43},{'speaker2','prop_am_speaker_stage_02a',.38,.43}},
 bar={{'bar_cover','prop_am_gazebo_01a',-.48,.18},{'service_kiosk','prop_am_kiosk_fastfood_service_01a',.60,-.45},{'table_shade','prop_am_table_parasol_01a',.48,.38}},
 market={{'market_cover','prefab_am_canopy_02',-.45,.15},{'stock_cabin','mint_prefab_cabin_02a',.58,.53},{'checkout_kiosk','prop_am_kiosk_fastfood_service_01a',-.5,-.63}},
 hotel={{'lobby_cover','prop_am_gazebo_10a',-.46,-.48},{'cabin1','mint_prefab_cabin_02a',-.55,.55},{'cabin2','mint_prefab_cabin_03a',.55,.55}},
 beach={{'beach_shade','prop_am_gazebo_02a',-.53,-.42},{'drink_kiosk','prop_am_kiosk_fastfood_service_01a',.56,-.55},{'parasol1','prop_am_parasol_01a',-.48,.35},{'parasol2','prop_am_parasol_02a',.48,.35},{'towel1','prop_am_towel_beach_01a',-.32,.66,true},{'towel2','prop_am_towel_beach_02a',.32,.66,true},{'life_ring','prop_am_lifering_01a',-.75,.65},{'rental_sign','prop_am_sign_aframe_jetski_01a',.73,.69},{'cooler','prop_am_ice_cooler_01a',.65,-.30}}
}
local dimensionCache={}
local function dimensions(name)
 if dimensionCache[name]~=nil then return dimensionCache[name]or nil end
 if not vh.model_hash or not vh.buffer then dimensionCache[name]=false;return nil end
 local ok,lo,hi=pcall(function()return vh.buffer(64),vh.buffer(64)end);if not ok then return nil end
 call('MISC::GET_MODEL_DIMENSIONS',vh.model_hash(name),lo,hi)
 local ok1,a=pcall(function()return lo:vector(0)end);local ok2,b=pcall(function()return hi:vector(0)end)
 if not ok1 or not ok2 or not vec(a)or not vec(b)then dimensionCache[name]=false;return nil end
 local w,d,h=b.x-a.x,b.y-a.y,b.z-a.z
 if w<=0 or d<=0 or h<0 or w>30 or d>30 or h>12 then dimensionCache[name]=false;return nil end
 local value={w=w,d=d,h=h,base=a.z,top=b.z,cx=(a.x+b.x)*.5,cy=(a.y+b.y)*.5};dimensionCache[name]=value;return value
end
-- Elevated sites: use real collision geometry from the public SDK. Never alter terrain.
local deckModels={'prop_am_platform_01a','prop_am_scaffold_platform_01b','mint_nm33_aph1b_floor_01a','mint_nm33_aph1b_floor_02a','mint_nm33_aph1b_floor_03a','mint_nm33_aph1b_floor_04a','mint_nm33_aph1b_floor_05a','mint_nm33_aph1b_floor_06a','mint_nm33_aph1b_floor_07a'}
local rampModels={'prop_am_racing_ramp_3x5_10deg_01a','prop_am_racing_ramp_3x5_20deg_01a','prop_am_racing_ramp_papa_3x5_10deg_01a','prop_am_racing_ramp_papa_3x5_20deg_01a','prop_am_ramp_boat_01a'}
local stairModels={'prop_am_trailer_stairs_01a','prop_am_trailer_stairs_01b','prop_am_trailer_stairs_01c','prop_am_trailer_stairs_02a','prop_am_steps_airport_01a','prop_am_step_platform_01a'}
local function accessCandidate(s,shape,top,side,sign,kind)
 local list=kind=='ramp'and rampModels or stairModels
 local best,err
 for _,model in ipairs(list)do
  local dim=dimensions(model)
  if dim and dim.h>.18 and dim.h<2.8 then
   local len=math.max(dim.w,dim.d);local width=math.min(dim.w,dim.d)
   if len>=1.3 and len<12 and width>=(kind=='ramp'and 2.6 or .75)then
    local out=shape.d+len
    local bottom=shift(s.spot,shape.dx,shape.dy,side,sign*out);bottom.z=s.siteBaseZ or s.spot.z
    local ground=groundSample(bottom,true)
    if ground then
     local diff=math.abs(ground+dim.h-top)
     if top>ground+.12 and diff<=.32 and (not err or diff<err)then
      local center=shift(s.spot,shape.dx,shape.dy,side,sign*(shape.d+len*.5))
      center.z=ground-dim.base
      local heading=shape.heading+(sign==1 and math.pi or 0)+(dim.w>dim.d and math.pi*.5 or 0)
      local upper=shift(s.spot,shape.dx,shape.dy,side,sign*(shape.d+.15));upper.z=top
      bottom.z=ground
      best={kind=kind,model=model,dim=dim,pos=center,heading=heading,lower=bottom,upper=upper,targetZ=top,sign=sign,side=side}
      err=diff
     end
    end
   end
  end
 end
 return best
end
validateRaised=function(v,s,quiet)
 local function fail(reason)s.siteReady=false;if not quiet then notify(reason)end;return false,reason end
 if not vh.native_id or not vh.native_id('SHAPETEST::START_SHAPE_TEST_LOS_PROBE')or not vh.native_id('SHAPETEST::GET_SHAPE_TEST_RESULT') then return fail('المشغل ما يدعم فحص المنصات؛ اختار أرض مستوية')end
 local oldPlan=s.raisedPlan;s.raisedPlan=nil
 local shape=siteShape(v,s);s.raisedPlan=oldPlan
 local base=s.siteBaseZ or s.spot.z;s.siteBaseZ=base
 local best
 for _,model in ipairs(deckModels)do
  local d=dimensions(model)
  if d and d.w>=2.5 and d.d>=2.5 and d.h<=.85 and d.h>.01 then
   local nx=math.floor(shape.w*2/d.w);local ny=math.floor(shape.d*2/d.d);local count=nx*ny
   if nx>=1 and ny>=1 and count<=20 and nx*d.w>=shape.w*1.55 and ny*d.d>=shape.d*1.55 then
    local q={model=model,dim=d,nx=nx,ny=ny,w=nx*d.w*.5,d=ny*d.d*.5,count=count}
    if not best or q.count<best.count then best=q end
   end
  end
 end
 if not best then return fail('ماكو قطع منصة مناسبة لهذا الحجم؛ جرب أرض ثانية')end
 if v.id=='dealer' and (best.w<11 or best.d<12)then return fail('المعرض يحتاج مساحة أكبر للسيارات')end
 shape.w,shape.d=best.w,best.d
 local highest=-math.huge
 for _,p in ipairs({{0,0},{-shape.w,-shape.d},{shape.w,-shape.d},{-shape.w,shape.d},{shape.w,shape.d},{0,-shape.d},{0,shape.d}})do
  local q=shift(s.spot,shape.dx,shape.dy,p[1],p[2]);q.z=base
  local h=groundSample(q,true);if not h then return fail('ما قدرنا نقيس ارتفاع الأرض؛ ابتعد عن الماي أو الحافة')end;highest=math.max(highest,h)
 end
 if s.highest then highest=math.max(highest,s.highest.z)end
 local lift=({.25,.5,.75,1,1.5})[s.raiseClearance]or .25;local desired=highest+lift
 local plan
 -- Choose a level that can meet both real ramp/stair heights, rather than floating an arbitrary ramp.
 for _,delta in ipairs({0,.1,-.1,.2,-.2,.3,-.3})do
  local top=desired+delta
  if top>=highest+.12 and top-base<4 then
   local access={}
   if v.id=='dealer' then
    access[1]=accessCandidate(s,shape,top,0,-1,'ramp')
    access[2]=accessCandidate(s,shape,top,0,1,'ramp')
    if access[1]and access[2]then
     access[3]=accessCandidate(s,shape,top,-shape.w*.62,-1,'stairs')
     access[4]=accessCandidate(s,shape,top,shape.w*.62,1,'stairs')
    end
   else
    access[1]=accessCandidate(s,shape,top,-shape.w*.35,-1,'stairs')
    access[2]=accessCandidate(s,shape,top,shape.w*.35,1,'stairs')
   end
   if access[1]and access[2]and (v.id~='dealer'or access[3]and access[4])then
    plan={top=top,w=shape.w,d=shape.d,dx=shape.dx,dy=shape.dy,heading=shape.heading,model=best.model,dim=best.dim,nx=best.nx,ny=best.ny,access=access}
    break
   end
  end
 end
 if not plan then return fail('الدرج أو الرمبة ما يوصل للمنصة؛ جرب أرض أقل ارتفاع')end
 s.raisedPlan=plan;s.siteGround=plan.top;s.siteReady=false
 if not quiet then save()end;vh.log('IBRA elevated plan: '..v.id..' deck height='..string.format('%.2f',plan.top)..' tiles='..(plan.nx*plan.ny))
 return true
end
-- Darner can return zero model dimensions even after a prop is streamed.
-- Use the game's actual placement result, not guessed dimensions, for individual dry-ground pieces.
local function footprint(name)
 if name:find('cabin',1,true)or name:find('canopy',1,true)or name:find('gazebo',1,true)then return 4 end
 if name:find('floor',1,true)then return 3 end
 if name:find('kiosk',1,true)then return 2.7 end
 if name:find('parasol',1,true)then return 2 end
 return 1.3
end
local function groundedProp(name,q,heading,radius)
 local key,kind=vh.find_model(name);if not key or kind~='object'then return nil end
 local z=groundSample(q,true);if not z then return nil end
 q={x=q.x,y=q.y,z=z+.15}
 local here=position(me());if not here or dist(here,q)<math.max(3,radius+1.5)then return nil end
 if not clearGround(q,math.min(2,radius))or not entitySpacing(q,math.min(4,radius+1))then return nil end
 for _,a in pairs(structures)do if dist(a.pos,q)<a.radius+radius+.3 then return nil end end
 local ok,o=pcall(vh.spawn_object,key,q);if not ok or not o then return nil end
 if vh.entity_owner(o,structureTag)~=true then pcall(vh.delete_entity,o);return nil end
 call('ENTITY::SET_ENTITY_HEADING',o,heading)
 local landed=call('OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY',o,true,false)
 call('ENTITY::FREEZE_ENTITY_POSITION',o,true)
 local a=position(o)
 if landed~=true or not a or dist(a,q)>2.0 or call('ENTITY::IS_ENTITY_IN_WATER',o)~=false then pcall(vh.delete_entity,o);return nil end
 return o,a
end
local function quickGround(v,s,center)
 local first=siteCatalog[v.id]and siteCatalog[v.id][1];if not first then return false,'نوع البناء مو متوفر' end
 local z=groundSample(center,true);if not z then return false,'ما قدرنا نقيس أرض صلبة بهالمكان' end
 center=vec(center);center.z=z
 local size=v.id=='dealer'and 2 or 1
 local span=v.id=='dealer'and 22 or 12
 local here=position(me());local heading=call('ENTITY::GET_ENTITY_HEADING',me())or 0
 local directions={{math.sin(heading),math.cos(heading)},{0,1},{1,0},{0,-1},{-1,0}}
 local t,anchor,anchorPos,anchorName,radius
 for _,d in ipairs(directions)do
  local dx,dy=d[1],d[2]
  local entry=shift(center,dx,dy,0,-span);local ez=groundSample(entry,true)
  if ez then
   entry.z=ez
   if clearGround(entry,v.id=='dealer'and 2 or .9)then
    local c={};for k,value in pairs(s)do c[k]=value end
    c.spot=vec(center);c.entry=entry;c.layoutSize=size;c.siteCorner=nil;c.highest=nil;c.siteBaseZ=nil;c.siteGround=z;c.raisedPlan=nil;c.siteReady=true;c.siteMode=true;c.simpleGround=true;c.raised=false;c.pendingBuild=false
    c.lotEnd=nil;c.exit=shift(center,dx,dy,0,span-2);c.office=shift(center,dx,dy,-5,-2)
    for _,p in ipairs({c.exit,c.office})do p.z=groundSample(p,true)or z end
    if v.id=='dealer'then c.intake=shift(center,dx,dy,-8,-9);c.handoff=shift(center,dx,dy,8,9);c.testDrive=shift(center,dx,dy,0,12);for _,p in ipairs({c.intake,c.handoff,c.testDrive})do p.z=groundSample(p,true)or z end end
    if v.id=='hotel'and not c.room then c.room=shift(center,dx,dy,4,3);c.room.z=groundSample(c.room,true)or z end
    for _,name in ipairs({first[2],'prop_am_gazebo_02a'})do
     radius=footprint(name)
     -- Try the configured anchor and nearby clear positions without moving the player.
     local sh=siteShape(v,c)
     for _,offset in ipairs({{sh.w*first[3],sh.d*first[4]},{-7,3},{7,3},{0,9}})do
      local p=shift(center,dx,dy,offset[1],offset[2])
      if dist(p,c.entry)>radius+2 and dist(p,c.exit)>radius+2 then
       anchor,anchorPos=groundedProp(name,p,math.atan(dx,dy),radius)
       if anchor then t=c;anchorName=name;break end
      end
     end
     if anchor then break end
    end
   end
  end
  if anchor then break end
 end
 if not anchor then return false,'ما لكينا مكان خالي للقطعة الأولى؛ ابتعد عن السيارات والجدران وجرب' end
 local balance,spent=state.balance,state.spent
 if not t.owned then state.balance=balance-v.cost;state.spent=spent+v.cost;t.owned=true end
 t.enabled=true
 clean(v.id);state.venues[v.id]=t
 if not save()then state.venues[v.id]=s;state.balance=balance;state.spent=spent;pcall(vh.delete_entity,anchor);return false,'ما تم حفظ المشروع' end
 structures[v.id..':'..first[1]]={id=v.id,entity=anchor,pos=anchorPos,radius=radius,floor=false}
 nearBy[v.id]=nil;marker(v,true);refresh()
 vh.log('IBRA LIVE BUILD anchor landed: '..v.id..' '..anchorName)
 notify('ظهرت أول قطعة من '..v.ar..' فعلياً؛ باقي التجهيز ينضاف تدريجياً')
 return true
end

-- Automatic candidate selection; no purchase before selecting a valid plan.
quickBuild=function(v)
 if needsBuilding(v) then return buildingUnavailable(v)end
 local s=state.venues[v.id]
 if not safe()then return notify('البناء بالتجوال الحر، مو أثناء المهمة')end
 local here=position(me())
 if not here or call('ENTITY::IS_ENTITY_IN_WATER',me())~=false then return notify('اطلع من الماي ووقف بمكان يابس')end
 if s.pendingBuild then return notify('انتظر فحص البناء أو الغه')end
 if s.owned and s.enabled and s.siteReady then return notify('مشروعك جاهز ومفتوح، ما نغيره')end
 if not s.owned and state.balance<v.cost then return notify('رصيدك ما يكفي، تحتاج $'..v.cost)end
 local center=s.owned and vec(s.spot)or vec(here)
 if not center then return notify('ماكو موقع محفوظ')end
 if s.owned and dist(here,center)>45 then return notify('اقترب من مشروعك الحالي؛ تغييره يحتاج البيع')end
 local first=siteCatalog[v.id]and siteCatalog[v.id][1]
 if first and not dimensions(first[2])then local ok,why=quickGround(v,s,center);if not ok then notify('ما انخصم مبلغ. '..why)end;return end
 local function draft(size,dx,dy,raised)
  local t={};for k,z in pairs(s)do t[k]=z end
  t.spot=vec(center);t.siteCorner=nil;t.highest=nil;t.siteBaseZ=nil;t.siteGround=nil;t.raisedPlan=nil;t.siteReady=false;t.siteMode=true;t.raised=raised;t.pendingBuild=false;t.layoutSize=size
  t.raiseClearance=2;t.exit=nil;t.office=nil;t.intake=nil;t.handoff=nil;t.testDrive=nil;t.lotEnd=nil
  if not s.owned then t.water=nil;t.rental=nil;t.room=nil;t.seats={};t.parking={}end
  local span=v.id=='dealer'and ({18,22,27})[size]or v.id=='beach'and ({14,18,24})[size]or ({11,15,20})[size]
  t.entry={x=center.x-dx*span,y=center.y-dy*span,z=center.z}
  local g=groundSample(t.entry,true);if not g then return nil end;t.entry.z=g
  if not clearGround(t.entry,v.id=='dealer'and 2 or 1)then return nil end
  return t
 end
 local chosen,reason=nil,'المدخل مسدود أو الأرض ما تنقاس'
 local dirs={{0,1},{1,0},{0,-1},{-1,0}}
 local sizes={s.layoutSize};for _,n in ipairs({2,1})do if n~=s.layoutSize then sizes[#sizes+1]=n end end
 for _,size in ipairs(sizes)do
  for _,d in ipairs(dirs)do
   local t=draft(size,d[1],d[2],false)
   if t then local ok,msg=validateSite(v,t,true);if ok then chosen=t;break end;reason=msg or reason end
  end
  if chosen then break end
 end
 if not chosen then
  for _,d in ipairs(dirs)do
   local t=draft(1,d[1],d[2],true)
   if t then local ok,msg=validateSite(v,t,true);if ok then chosen=t;break end;reason=msg or reason end
  end
 end
 if not chosen then vh.log('IBRA quick build rejected: '..v.id..' '..reason);return notify('ما انخصم مبلغ. '..reason..'؛ تحرك كم متر وجرب نفس الزر')end
 if v.id=='hotel'and not chosen.room then local sh=siteShape(v,chosen);chosen.room=shift(chosen.spot,sh.dx,sh.dy,0,sh.d*.4);chosen.room.z=chosen.siteGround end
 local balance,spent=state.balance,state.spent
 if chosen.raised then chosen.pendingBuild=true;chosen.enabled=false
 else
  if not chosen.owned then state.balance=state.balance-v.cost;state.spent=state.spent+v.cost;chosen.owned=true end
  chosen.enabled=true
 end
 clean(v.id);state.venues[v.id]=chosen
 if not save()then state.venues[v.id]=s;state.balance=balance;state.spent=spent;return notify('ما تم الحفظ؛ ما انخصم مبلغ')end
 nearBy[v.id]=nil;marker(v,true);refresh()
 if chosen.pendingBuild then notify('الأرض تحتاج منصة. ابتعد 8 أمتار حتى نفحص الدرج والرمبة. ما ننقص فلوس قبل نجاح الفحص')
 else notify('تم تجهيز موقع '..v.ar..'؛ ابتعد 5 أمتار حتى تظهر القطع. يفتح حسب الدوام');vh.log('IBRA quick build ready: '..v.id..' size='..chosen.layoutSize)end
end
local function raySurface(q,entity)
 if not vh.buffer or not vh.wait then return nil end
 local hit=vh.buffer(64);local impact=vh.buffer(64);local normal=vh.buffer(64);local found=vh.buffer(64)
 local id=call('SHAPETEST::START_SHAPE_TEST_LOS_PROBE',{x=q.x,y=q.y,z=q.z+1.5},{x=q.x,y=q.y,z=q.z-1.5},17,me(),7)
 if type(id)~='number'or id==0 then return nil end
 for i=1,8 do
  local status=call('SHAPETEST::GET_SHAPE_TEST_RESULT',id,hit,impact,normal,found,true)
  if status==2 then
   local yes,ent,point=hit:i32(0),found:entity(0),impact:vector(0)
   if yes~=0 and ent==entity and vec(point)then return point.z end
   return nil
  elseif status~=1 then return nil end
  vh.wait(0)
 end
 return nil
end
local function spawnRaisedPiece(name,origin,heading)
 if not vh.find_model or not vh.spawn_object then return nil end
 local key,kind=vh.find_model(name);if not key or kind~='object'then return nil end
 local here=position(me());if not here or dist(here,origin)<1.8 then return nil end
 local o=vh.spawn_object(key,origin);if not o then return nil end
 if vh.entity_owner(o,structureTag)~=true then pcall(vh.delete_entity,o);return nil end
 call('ENTITY::SET_ENTITY_HEADING',o,heading)
 call('ENTITY::FREEZE_ENTITY_POSITION',o,true)
 if vh.wait then vh.wait(0)end
 local p=position(o)
 if not p or dist(p,origin)>1.3 then call('ENTITY::SET_ENTITY_COORDS',o,origin,false,false,false,false,-1.0);if vh.wait then vh.wait(0)end;p=position(o)end
 if not p or dist(p,origin)>1.3 then pcall(vh.delete_entity,o);return nil end
 return o
end
local function stopRaised(v,s,r,reason,keep)
 if r.trip then pcall(function()r.trip:stop()end)end
 if r.who then pcall(function()r.who:remove()end);r.who=nil end
 if r.vehicle then removeCar(r.vehicle);r.vehicle=nil end
 if not keep then for _,o in pairs(r.pieces)do if vh.entity_owner(o)==structureTag then pcall(vh.delete_entity,o)end end;r.pieces={}end
 r.failed=true;s.siteReady=false
 local pending=s.pendingBuild;s.pendingBuild=false;if pending then s.enabled=false;save();refresh()end
 vh.log('IBRA elevated check failed: '..v.id..' '..reason);notify(pending and ('ما تم البناء وما انخصم مبلغ جديد. '..reason..'؛ جرب مكان ثاني') or ('المنصة ما نجحت: '..reason..'؛ الزبائن ما يدخلون حتى ينحل الصعود'))
end
local function finishRaised(v,s,r)
 local p=s.raisedPlan
 s.spot.z=p.top;s.siteGround=p.top;s.siteReady=true
 local function point(side,forward)local q=shift(s.spot,p.dx,p.dy,side,forward);q.z=p.top;return q end
 s.office=point(-p.w*.50,-p.d*.25)
 if v.id=='dealer'then s.intake=point(-p.w*.6,-p.d+3);s.handoff=point(p.w*.6,p.d-3);s.testDrive=point(0,p.d-4);s.exit=p.access[2].lower
 else s.exit=p.access[2].lower end
 local pending=s.pendingBuild
 if pending then
  if not s.owned and state.balance<v.cost then return stopRaised(v,s,r,'رصيدك صار غير كافي',false)end
  local balance,spent,owned=state.balance,state.spent,s.owned
  if not s.owned then state.balance=state.balance-v.cost;state.spent=state.spent+v.cost;s.owned=true end
  s.pendingBuild=false;s.enabled=true
  if not save()then state.balance=balance;state.spent=spent;s.owned=owned;s.pendingBuild=true;s.enabled=false;return stopRaised(v,s,r,'ما قدرنا نحفظ المشروع',false)end
  refresh();notify('تم بناء المنصة وفتح المشروع بنجاح')
 end
 r.complete=true;save();vh.log('IBRA elevated platform and access verified: '..v.id);if not pending then notify('تم تأكيد تصادم المنصة ومسار الصعود للمشروع')end
end
local function raisedTick(v,s,now)
 local p=s.raisedPlan;if not p or type(p)~='table'or type(p.access)~='table'or type(p.nx)~='number'or type(p.ny)~='number'or p.nx*p.ny>20 then return end
 local r=raisedRuntime[v.id]
 if not r then r={pieces={},index=1,access=1,phase='deck',at=now};raisedRuntime[v.id]=r end
 if r.failed or r.complete then return end
 if r.phase=='deck'then
  local i=r.index
  if i>p.nx*p.ny then r.phase='access';return end
  local x=(i-1)%p.nx;local y=math.floor((i-1)/p.nx)
  local center=shift(s.spot,p.dx,p.dy,(x-(p.nx-1)*.5)*p.dim.w,(y-(p.ny-1)*.5)*p.dim.d);center.z=p.top
  local origin=shift(center,p.dx,p.dy,-p.dim.cx,-p.dim.cy);origin.z=p.top-p.dim.top
  local here=position(me());if here and dist(here,origin)<2.2 then return end
  local o=spawnRaisedPiece(p.model,origin,p.heading)
  if not o then return stopRaised(v,s,r,'تعذر تركيب قطعة الأرضية',false)end
  r.pieces['deck'..i]=o
  local z=raySurface(center,o)
  if not z or math.abs(z-p.top)>.28 then return stopRaised(v,s,r,'سطح الأرضية غير قابل لتأكيد التصادم',false)end
  r.index=i+1;vh.log('IBRA raised deck collision: '..v.id..' tile='..i)
 elseif r.phase=='access'then
  local a=p.access[r.access]
  if not a then r.phase='pedtest';r.at=now;return end
  local here=position(me());if here and dist(here,a.pos)<2.2 then return end
  local o=spawnRaisedPiece(a.model,a.pos,a.heading)
  if not o then return stopRaised(v,s,r,'تعذر تركيب ممر الصعود',false)end
  r.pieces['access'..r.access]=o
  local function verify()
   local lo={x=a.lower.x+(a.upper.x-a.lower.x)*.12,y=a.lower.y+(a.upper.y-a.lower.y)*.12,z=a.lower.z+.15}
   local hi={x=a.lower.x+(a.upper.x-a.lower.x)*.88,y=a.lower.y+(a.upper.y-a.lower.y)*.88,z=a.targetZ}
   local z1,z2=raySurface(lo,o),raySurface(hi,o)
   return z1 and z2 and math.abs(z1-a.lower.z)<.55 and math.abs(z2-a.targetZ)<.5 and z2>z1
  end
  if not verify()then call('ENTITY::SET_ENTITY_HEADING',o,a.heading+math.pi);if vh.wait then vh.wait(0)end;if not verify()then return stopRaised(v,s,r,'الممر لا يتطابق مع الأرض والمنصة',false)end end
  vh.log('IBRA raised access collision: '..v.id..' '..a.kind);r.access=r.access+1
 elseif r.phase=='pedtest'then
  local a=v.id=='dealer'and p.access[3]or p.access[1]
  if not r.who then
   local here=position(me());if here and dist(here,a.lower)<3 then return end
   r.who=npc.spawn('a_m_y_aa_genpop_casual_mixed_mid_00',a.lower,{side='neutral',name='IBRA Access Test'})
   if not r.who then return stopRaised(v,s,r,'تعذر اختبار مسار المشاة',true)end
   local q=shift(s.spot,p.dx,p.dy,0,0);q.z=p.top
   r.progress=nil;r.at=now
   r.trip=nav.walk(r.who.ped,q,{radius=2,height=.6,timeout_ms=45000})
   if not r.trip then return stopRaised(v,s,r,'الملاحة لا تدعم الدرج الجديد',true)end
  else
   local st=r.trip:state()
   if st=='arrived'then
    local at=r.who:pos();if not at or math.abs(at.z-p.top)>.75 then return stopRaised(v,s,r,'المشاة لم يصلوا إلى سطح المنصة',true)end
    r.who:remove();r.who=nil;r.trip=nil
    if v.id=='dealer'then r.phase='cartest';r.at=now else finishRaised(v,s,r)end
   elseif st~='going'or now-r.at>55000 then return stopRaised(v,s,r,'الملاحة لا تدعم صعود الدرج',true)end
  end
 elseif r.phase=='cartest'then
  if not r.vehicle then
   local a=p.access[1];local here=position(me());if here and dist(here,a.lower)<5 then return end
   local key=availableCar('banshee');if not key then return stopRaised(v,s,r,'سيارة اختبار غير متاحة',true)end
   r.vehicle=trySpawnCar(key,a.lower,a.heading,false)
   if not r.vehicle then return end
   r.who=npc.spawn('s_m_x_aa_shopkeepercarsales_00',a.lower,{side='neutral',name='IBRA Ramp Test'})
   if not r.who then return stopRaised(v,s,r,'تعذر اختبار السائق',true)end
   call('PED::SET_PED_INTO_VEHICLE',r.who.ped,r.vehicle,-1)
   local target=shift(s.spot,p.dx,p.dy,0,0);target.z=p.top
   r.trip=nav.drive(r.who.ped,r.vehicle,target,{offroad=true,radius=2.5,height=.85,speed=5,timeout_ms=50000});r.at=now
   if not r.trip then return stopRaised(v,s,r,'مسار قيادة الرمبة غير مدعوم',true)end
  else
   local st=r.trip:state()
   if st=='arrived'then
    local at=position(r.vehicle);if not at or math.abs(at.z-p.top)>1.0 then return stopRaised(v,s,r,'السيارة لم تصل فعلياً إلى المنصة',true)end
    r.who:remove();r.who=nil;removeCar(r.vehicle);r.vehicle=nil;r.trip=nil;finishRaised(v,s,r)
   elseif st~='going'or now-r.at>60000 then return stopRaised(v,s,r,'لم يجتز السائق الرمبة',true)end
  end
 end
end
local siteRetry={}
local function placeStructure(v,s,a,now)
 local k=v.id..':'..a[1]
 if structures[k]and call('ENTITY::DOES_ENTITY_EXIST',structures[k].entity)==true then return false end
 if siteRetry[k]and now-siteRetry[k]<35000 then return false end;siteRetry[k]=now
 if not vh.find_model or not vh.spawn_object or not vh.entity_owner then return false end
 local key,kind=vh.find_model(a[2]);if not key or kind~='object'then return false end
 local dim=dimensions(a[2]);if not dim then
  if s.raised then return false end
  local sh=siteShape(v,s);local radius=footprint(a[2]);local q=shift(s.spot,sh.dx,sh.dy,sh.w*a[3],sh.d*a[4]);if dist(q,s.entry)<radius+2 or dist(q,exitPoint(s))<radius+2 then return false end
  local o,p=groundedProp(a[2],q,sh.heading,radius)
  if not o then return false end
  structures[k]={id=v.id,entity=o,pos=p,radius=radius,floor=a[5]==true};vh.log('IBRA site built piece: '..v.id..' '..a[1]..' '..a[2]..' (grounded)');return true
 end
 if a[5] and dim.h>.4 then return false end
 local shape=siteShape(v,s);local side,forward=shape.w*a[3],shape.d*a[4]
 local radius=math.max(dim.w,dim.d)*.5
 if math.abs(side)+radius>shape.w or math.abs(forward)+radius>shape.d then vh.log('IBRA structure does not fit: '..a[2]);return false end
 local q=shift(s.spot,shape.dx,shape.dy,side,forward)
 local h=s.raised and s.siteReady and s.siteGround or groundSample(q);if not h or math.abs(h-s.siteGround)>1.15 then return false end
 q.z=h-dim.base;local here=position(me())
 if not here or dist(q,here)<math.max(3,radius+1.5)or dist(q,s.entry)<radius+2.5 or dist(q,exitPoint(s))<radius+2.5 or not entitySpacing(q,math.min(4,radius+1.4))then return false end
 if not clearGround({x=q.x,y=q.y,z=h},math.min(1.5,radius)) then return false end
 for _,r in pairs(structures)do if r.id==v.id and dist(r.pos,q)<r.radius+radius+.3 and not a[5] and not r.floor then return false end end
 local ok,o=pcall(vh.spawn_object,key,q)
 if not ok or not o then return false end
 if vh.entity_owner(o,structureTag)~=true then pcall(vh.delete_entity,o);return false end
 call('ENTITY::SET_ENTITY_HEADING',o,shape.heading);call('ENTITY::FREEZE_ENTITY_POSITION',o,true)
 if vh.wait then vh.wait(0)end
 local p=position(o);if not p or dist(p,q)>1.5 then
  call('ENTITY::SET_ENTITY_COORDS',o,q,false,false,false,false,-1.0);if vh.wait then vh.wait(0)end;p=position(o)
 end
 if not p or dist(p,q)>1.5 then pcall(vh.delete_entity,o);return false end
 structures[k]={id=v.id,entity=o,pos=p,radius=radius,floor=a[5]==true}
 vh.log('IBRA site built piece: '..v.id..' '..a[1]..' '..a[2])
 return true
end
local function specialMarker(v,name,q)
 if not q or not safe()then return end
 local k=v.id..':'..name;local existing=siteMarkers[k]
 if existing and dist(existing.pos,q)<.05 then return end
 if existing then pcall(vh.marker_remove,existing.marker)end
 local ok,id=pcall(vh.marker_add,q,'objective');if not ok or type(id)~='number'or id==0 then return end
 local label='IBRA_SITE_'..v.id:upper()..'_'..name:upper():gsub(' ','_')
 if vh.text_label and vh.marker_name then if vh.text_label(label,'IBRA '..name)then pcall(vh.marker_name,id,label)end end
 if vh.marker_colour then pcall(vh.marker_colour,id,'light_blue')end
 siteMarkers[k]={id=v.id,marker=id,pos=q}
end
rentJetSki=function(v,s)
 if not safe()or not s.owned or not s.enabled then return notify('افتح الشاطئ أولاً')end
 local q=s.rental or s.water;local here=position(me())
 if not q or not here or dist(here,q)>60 then return notify('حدد نقطة الجتسكي داخل الماء واقترب منها')end
 local old=rentalVehicles[v.id];if old and call('ENTITY::DOES_ENTITY_EXIST',old)==true then return notify('الجتسكي موجود في نقطة الإيجار')end
 if dist(here,q)<3 or not entitySpacing(q,5)then return notify('ابتعد قليلاً عن نقطة إنزال الجتسكي')end
 local key,kind=vh.find_model('seashark');if not key or kind~='vehicle'then return notify('موديل Seashark غير متاح')end
 local ok,c=pcall(vh.spawn_vehicle,key,q,0);if not ok or not c then return notify('تعذر تجهيز الجتسكي')end
 if vh.entity_owner(c,rentalTag)~=true or call('ENTITY::IS_ENTITY_IN_WATER',c)~=true then pcall(vh.delete_entity,c);return notify('لم يؤكد المحرك وجود الجتسكي في الماء')end
 rentalVehicles[v.id]=c;specialMarker(v,'Jet Ski Rental',q);vh.log('IBRA beach rental Seashark confirmed in water');notify('الجتسكي جاهز للإيجار عند النقطة')
end
local function layoutTick(nearby,enabled,now,openNow)
 for k,r in pairs(furniture)do if not enabled[r.id]then removeFurnishing(r.entity);furniture[k]=nil;autoSeats[r.id]=nil end end
 for k,r in pairs(structures)do if not enabled[r.id]then if vh.entity_owner(r.entity)==structureTag then pcall(vh.delete_entity,r.entity)end;structures[k]=nil end end
 for k,m in pairs(siteMarkers)do if not enabled[m.id]then pcall(vh.marker_remove,m.marker);siteMarkers[k]=nil end end
 for k,r in pairs(staff)do if not openNow[r.id]then pcall(function()r.who:remove()end);staff[k]=nil end end
 for _,q in ipairs(nearby)do
  local v,s=q.v,q.s
  if v.id=='dealer' then specialMarker(v,'Test Drive',s.testDrive);specialMarker(v,'Trade In',s.intake);specialMarker(v,'Handover',s.handoff)end
  if v.id=='beach'and (s.rental or s.water)then specialMarker(v,'Jet Ski Rental',s.rental or s.water)end
  if s.siteMode and s.siteReady then for _,a in ipairs(siteCatalog[v.id]or {})do if placeStructure(v,s,a,now)then return end end end
  if s.staffEnabled and openNow[v.id] then
   for i=1,(fps>=28 and 2 or 1)do if placeEmployee(v,s,i,now)then return end end
  end
  if s.furnish then for _,a in ipairs(decorationCatalog[v.id]or {})do if placeFurniture(v,s,a,now)then return end end end
 end
end
local function voice(v,g,at) if oldVoices[v.id]then sound(v.id..g.voice,at)end end
local function crowdBudget()
 if state.crowdMode==2 then return math.min(ceiling,8) end
 if state.crowdMode==3 then return math.min(ceiling+4,28) end
 return ceiling
end
-- Unlimited lifetime admissions. Physical population is a changing budget, not a fixed count.
if vh.on_frame and vh.ticks then
 vh.on_frame(function()
  local t=vh.ticks()
  if not sample then sample=t end;frames=frames+1
  if t-sample>=2000 then
   fps=frames*1000/math.max(1,t-sample);sample=t;frames=0
   if t-lastAdapt>=8000 then
    if fps>=29 then ceiling=math.min(24,ceiling+2)
    elseif fps<18 then ceiling=math.max(4,ceiling-2)
    elseif fps<23 then ceiling=math.max(4,ceiling-1) end
    lastAdapt=t
   end
  end
 end)
end
local function around(s,index)
 -- Different points, not everyone standing on exactly the same spot.
 local a=(index*2.3999632297)%(2*math.pi);local r=1.4+(index%4)*1.0
 local p={x=s.spot.x+math.cos(a)*r,y=s.spot.y+math.sin(a)*r,z=s.spot.z}
 -- User has marked the activity area; small radius keeps people inside it.
 return p
end
local function walkInto(g,v,s)
 g.phase='walk';g.target=around(s,g.serial)
 if v.id=='dealer' and g.role=='seller' then local dx,dy=unit(s);g.target=shift(officePosition(s),dx,dy,1.6,0)end
 local function arrive(w)
  if closing or suspended or g.phase~='walk' then return end
  g.phase='activity';g.arrived=vh.game_time();g.activityAt=0;voice(v,g,w:pos())
 end
 g.who.on_arrive=arrive
 g.who.on_give_up=function()g.failed=true end
 if not g.who:go(g.target,{radius=1.5,height=2,timeout_ms=35000}) then g.failed=true end
end
local function createGuest(v,s)
 if busy or closing or #guests>=crowdBudget() then return end
 busy=true
 local g
 local ok,err=pcall(function()
  serial=serial+1
  local swimmer=v.id=='beach' and s.water and serial%3==0 and dist(s.water,s.spot)<=20
  local at=swimmer and s.water or s.entry
  local ix=serial%2+1;local pool=dressModels[s.dress] or models[swimmer and 'swim' or v.id]
  local model=pool[ix];if swimmer and s.dress~=6 then model=models.swim[ix]end
  local female=model:sub(3,3)=='f';local voiceId=((v.id=='beach'or v.id=='disco')and(female and 1 or 2))or(female and 2 or 1)
  g={id=v.id,serial=serial,born=vh.game_time(),swimmer=swimmer,paid=false,voice=voiceId,female=female,role=serial%2==0 and 'buyer' or 'seller',phase='spawn'}
  -- Some customers arrive in their actual spawned cars, then leave it at the road and walk.
  local road
  if v.id=='dealer' and nav.road and serial%4~=0 then
   local dx,dy=unit(s);local far=shift(s.entry,dx,dy,(serial%3-1)*12,-35-(serial%4)*8);road=nav.road(far,35)
   if road and road.pos and dist(road.pos,s.entry)>14 then
    local name,key=resolveCar(serial);g.model=name
    g.car=trySpawnCar(key,road.pos,road.heading,true)
    if g.car then at=road.pos end
   end
  end
  local who,why=npc.spawn(model,at,{side='neutral',name='IBRA Guest'})
  if not who then removeCar(g.car);vh.log('IBRA spawn refused: '..tostring(why));return end
  g.who=who
  if closing or suspended or not safe() or not s.enabled or not activeHours(v) then retire(g);return end
  guests[#guests+1]=g
  if swimmer then
   if call('ENTITY::IS_ENTITY_IN_WATER',who.ped)==true then
    call('TASK::TASK_WANDER_SWIM',who.ped,8.0);g.arrived=vh.game_time();g.phase='activity';g.engaged=true;voice(v,g,at)
   else g.failed=true end
  elseif g.car then
   call('PED::SET_PED_INTO_VEHICLE',who.ped,g.car,-1)
   if call('PED::GET_VEHICLE_PED_IS_USING',who.ped,false)==g.car then
    g.trip=nav.drive(who.ped,g.car,s.intake or s.entry,{radius=6,speed=9,timeout_ms=40000})
    if g.trip then g.phase='drive';return end
   end
   -- Refusal: no pretend vehicle arrival; retire this visit and retry later.
   g.failed=true
  else walkInto(g,v,s)end
 end)
 busy=false
 if not ok then if g and g.who then g.failed=true elseif g then removeCar(g.car)end;vh.log('IBRA guest exception: '..tostring(err))end
end
local function startActivity(g,v,s,now)
 if g.swimmer then return end
 if g.activityAt and now-g.activityAt<12000 then return end
 g.activityAt=now
 local list=scenarios[v.id];local hash=list[(g.serial+(g.activityRound or 0)-1)%#list+1]
 if (v.id=='club' or v.id=='disco') and g.female and (g.activityRound or 0)%3==0 then hash=0xA9227024 end
 if g.seat then hash=(v.id=='bar' and 0x016476CC or 0xCECC546E)end
 -- Confirm using scenario later. Keep only our guest's tasks.
 local heading=(g.seat and g.seat.heading)or call('ENTITY::GET_ENTITY_HEADING',g.who.ped)or 0
 call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false)
 call('TASK::TASK_START_SCENARIO_IN_PLACE_HASH',g.who.ped,hash,-1,true,0,heading,false)
 g.scenario=hash;g.scenarioStarted=now;g.verifiedScenario=nil

end
local function charge(g,v,s)
 if g.paid or not g.engaged then return end
 local income=0;local expense=0
 if v.id=='dealer' then return -- showroom and intake use employee transactions
 elseif v.id=='market' then if s.goods>0 then s.goods=s.goods-1;s.sold=s.sold+1;income=18 end
 elseif v.id=='hotel' then s.bookings=s.bookings+1;income=s.roomRate
 else income=s.ticket end
 g.paid=true;state.balance=state.balance+income-expense;state.earned=state.earned+income;state.spent=state.spent+expense;s.income=s.income+income;s.expenses=s.expenses+expense;s.visits=s.visits+1;state.visits=state.visits+1
 save()
 if v.id=='hotel' and s.room then
  g.phase='roomwalk';g.who.on_arrive=function()g.phase='roomstay';g.roomAt=vh.game_time()end;g.who.on_give_up=function()g.phase='roomstay';g.roomAt=vh.game_time()end
  if not g.who:go(s.room,{radius=2,height=2,timeout_ms=25000})then g.phase='roomstay';g.roomAt=vh.game_time()end
 end
 if income>0 then notify('إبرا: +$'..income..' من '..v.ar) elseif expense>0 then notify('إبرا: شراء سيارة -$'..expense)end
end
local function startExit(g,s)
 if g.phase=='exit' or g.phase=='buyerdrive' then return end
 if g.selectedRecord and g.selectedRecord.reserved==g then g.selectedRecord.reserved=nil;call('ENTITY::FREEZE_ENTITY_POSITION',g.selectedRecord.entity,true)end
 g.phase='exit';g.exitAt=vh.game_time()
 g.who.on_arrive=function()g.done=true end
 g.who.on_give_up=function()g.done=true end
 if g.swimmer then g.who:leave()
 else call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false);if not g.who:go(exitPoint(s),{radius=2,height=2,timeout_ms=40000})then g.done=true end end
end
local function roamActivity(g,v,s,now)
 g.activityRound=(g.activityRound or 0)+1;g.phase='activity_walk';g.seat=nil
 local target=around(s,g.serial+g.activityRound*13)
 if (v.id=='club' or v.id=='bar' or v.id=='disco') and g.activityRound%3==1 then
  local allSeats={};for _,seat in pairs(s.seats)do allSeats[#allSeats+1]=seat end;for _,seat in pairs(autoSeats[v.id]or {})do allSeats[#allSeats+1]=seat end
  for _,seat in ipairs(allSeats)do
   local used=false;for _,other in ipairs(guests)do if other~=g and other.seat==seat then used=true;break end end
   if not used then g.seat=seat;target=seat.pos;break end
  end
 end
 if not g.seat and dist(g.who:pos(),target)<2.0 then target=around(s,g.serial+g.activityRound*13+2)end
 call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false)
 g.who.on_arrive=function()g.phase='activity';g.activityAt=0;g.scenario=nil;g.scenarioStarted=nil;g.verifiedScenario=nil end
 g.who.on_give_up=function()g.phase='activity';g.activityAt=0;g.scenario=nil;g.scenarioStarted=nil;g.seat=nil end
 if not g.who:go(target,{radius=g.seat and 0.7 or 1.2,height=2,timeout_ms=20000,run=v.id=='beach' and g.serial%3==0})then g.phase='activity';g.activityAt=0;g.seat=nil end
end
local function socialize(g,v,now)
 if g.swimmer or g.seat or v.id=='dealer' or v.id=='market' or (g.socialAt and now-g.socialAt<60000) then return false end
 for _,other in ipairs(guests)do
  if other~=g and other.id==g.id and other.phase=='activity' and not other.swimmer and not other.seat and (not other.socialAt or now-other.socialAt>=60000) and dist(g.who:pos(),other.who:pos())<6 then
   g.socialAt=now;other.socialAt=now;g.phase='social';other.phase='social';g.socialUntil=now+14000;other.socialUntil=now+14000
   call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false);call('TASK::CLEAR_PED_TASKS',other.who.ped,true,false)
   call('TASK::TASK_WANDER_AND_CONVERSE_WITH_PED',g.who.ped,other.who.ped,true,true)
   call('TASK::TASK_TURN_PED_TO_FACE_ENTITY',other.who.ped,g.who.ped,3500,0.0,0.0,0.0)
   voice(v,g,g.who:pos());vh.log('IBRA conversation task: '..v.id);return true
  end
 end
 return false
end
local function carRecordLive(r,s)
 return r and displays[r.slot]==r and r.asset and s.inventory[r.asset.id]~=nil and (s.stock[r.name]or 0)>0 and call('ENTITY::DOES_ENTITY_EXIST',r.entity)==true
end
local function inspectNext(g,s,now)
 local records={}
 for _,r in pairs(displays)do if carRecordLive(r,s) and (not r.reserved or r.reserved==g)then records[#records+1]=r end end
 table.sort(records,function(a,b)return a.slot<b.slot end)
 if #records==0 then if now-g.arrived>45000 then startExit(g,s)end;return end
 g.checked=g.checked or {};g.inspections=g.inspections or 0
 local r
 for _,x in ipairs(records)do if not g.checked[x.slot] then r=x;break end end
 r=r or records[(g.inspections%#records)+1]
 local side=(g.inspections%2==0 and 1 or -1)*2.6
 local q={x=r.pos.x+math.cos(r.heading)*side,y=r.pos.y+math.sin(r.heading)*side,z=r.pos.z}
 if nav.pavement then local pav=nav.pavement(q,2);if pav and dist(pav,q)<2 then q=pav end end
 g.inspectRecord=r;g.phase='showroom_walk';g.inspectAt=now
 call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false)
 g.who.on_arrive=function()
  if not carRecordLive(r,s) then g.phase='activity';return end
  g.phase='showroom_face';g.inspectAt=vh.game_time()
  vh.log('IBRA showroom walked to '..r.slot..' '..r.name)
 end
 g.who.on_give_up=function()g.phase='activity';g.inspectRecord=nil end
 if not g.who:go(q,{radius=1.4,height=2,timeout_ms=25000})then g.phase='activity';g.inspectRecord=nil end
end
local function chooseDisplay(g,s,now)
 local options={};for _,r in pairs(g.checked or {})do if carRecordLive(r,s) and not r.reserved then options[#options+1]=r end end
 table.sort(options,function(a,b)return a.slot<b.slot end)
 if #options==0 then g.checked={};g.inspections=0;g.phase='activity';return end
 local r=options[(g.serial%#options)+1]
 r.reserved=g;g.selectedRecord=r;g.phase='showroom_office';g.inspectAt=now
 vh.log('IBRA showroom selected '..r.slot..' '..r.name)
 local dx,dy=unit(s);local q=shift(officePosition(s),dx,dy,1.8,0)
 call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false)
 g.who.on_arrive=function()g.phase='showroom_negotiate';g.dealAt=nil end
 g.who.on_give_up=function()r.reserved=nil;g.selectedRecord=nil;g.phase='activity'end
 if not g.who:go(q,{radius=1.5,height=2,timeout_ms=25000})then r.reserved=nil;g.selectedRecord=nil;g.phase='activity'end
end
local function finishPurchase(g,s,now)
 local r=g.selectedRecord
 if not carRecordLive(r,s) or r.reserved~=g then g.failed=true;return end
 if call('VEHICLE::GET_PED_IN_VEHICLE_SEAT',r.entity,-1)~=g.who.ped then
  if now-g.inspectAt>24000 then r.reserved=nil;call('ENTITY::FREEZE_ENTITY_POSITION',r.entity,true);g.selectedRecord=nil;startExit(g,s)end
  return
 end
 local dest=departurePoint(s)
 local trip=nav.drive(g.who.ped,r.entity,dest,{radius=8,speed=9,timeout_ms=45000})
 if not trip then r.reserved=nil;call('ENTITY::FREEZE_ENTITY_POSITION',r.entity,true);g.selectedRecord=nil;call('TASK::TASK_LEAVE_ANY_VEHICLE',g.who.ped,0,0);g.failed=true;return end
 -- The customer is in the EXACT selected display vehicle and driving task accepted.
 local asset=r.asset;local oldBalance,oldEarned,oldIncome,oldSold,oldStock,oldVisits,oldTotal=state.balance,state.earned,s.income,s.sold,s.stock[r.name],s.visits,state.visits
 state.balance=state.balance+6500;state.earned=state.earned+6500;s.income=s.income+6500;s.stock[r.name]=s.stock[r.name]-1;s.sold=s.sold+1;s.visits=s.visits+1;state.visits=state.visits+1;s.inventory[asset.id]=nil
 local receipt={id=asset.id,model=asset.model,plate=asset.plate,kind='sale',amount=6500,owner='customer'};s.receipts[#s.receipts+1]=receipt
 if not save() then
  state.balance=oldBalance;state.earned=oldEarned;s.income=oldIncome;s.sold=oldSold;s.stock[r.name]=oldStock;s.visits=oldVisits;state.visits=oldTotal;s.inventory[asset.id]=asset;s.receipts[#s.receipts]=nil
  trip:stop();r.reserved=nil;g.selectedRecord=nil;g.failed=true;return
 end
 if #s.receipts>200 then table.remove(s.receipts,1)end
 displays[r.slot]=nil;r.reserved=nil;g.selectedRecord=nil;g.purchasedCar=r.entity;g.trip=trip;g.paid=true;g.phase='buyerdrive';g.exitAt=now
 vh.log('IBRA showroom purchase confirmed: '..r.name..' same display vehicle; driving away; receipt '..asset.id)
 call('VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER',r.entity,false)
 notify('إبرا: +$6500 مبيعات سيارة '..r.name..' | إيصال '..asset.id)
end
-- Staff-mediated trade desk and physical handover. Receipts/ownership belong to the mod ledger.
local function deskStaff(g)
 for _,r in pairs(staff)do if r.id=='dealer' and r.who:alive() and not r.job and (not r.talking or r.talking==g)then r.talking=g;return r end end
end
local function returnStaff(r,s,now)
 r.job=nil;r.talking=nil;r.last=now
 local dx,dy=unit(s);local q=shift(officePosition(s),dx,dy,-1.5,-1.2)
 r.who.on_arrive=nil;r.who.on_give_up=nil
 pcall(function()r.who:go(q,{radius=1.5,height=2,timeout_ms=30000})end)
end
local function failJob(r,s,now)
 local j=r.job;if not j then return end
 if j.trip then pcall(function()j.trip:stop()end)end
 if j.slot then reservedSlots[j.slot]=nil end
 if j.asset then inTransit[j.asset.id]=nil end
 if j.kind=='delivery' then
  local d=j.record;if d then displays[d.slot]=nil;d.reserved=nil end
  if j.g then j.g.selectedRecord=nil;j.g.failed=true end
 end
 call('TASK::TASK_LEAVE_ANY_VEHICLE',r.who.ped,0,0)
 removeCar(j.car)
 vh.log('IBRA employee transfer unavailable; inventory retained: '..j.kind)
 returnStaff(r,s,now)
end
local function assignVehicle(r,j,now)
 local q=position(j.car)
 if not q or not r.who:alive()then return false end
 r.job=j;r.talking=nil;j.phase='walk';j.at=now
 r.who.on_arrive=function()if r.job==j then j.phase='enter';j.at=vh.game_time();j.issued=false end end
 r.who.on_give_up=function()if r.job==j then j.phase='failed'end end
 call('TASK::CLEAR_PED_TASKS',r.who.ped,true,false)
 if not r.who:go(q,{radius=2.2,height=2,timeout_ms=35000})then j.phase='failed'end
 return true
end
local function vacantSlot(s)
 local loc=displayLocations(s);local names={};for k in pairs(loc)do names[#names+1]=k end;table.sort(names)
 for _,k in ipairs(names)do local p=loc[k];if not displays[k]and not reservedSlots[k]and entitySpacing(p.pos,6.2)and (not p.auto or clearGround(p.pos,1.25))then return k,p end end
end
local function recordIntake(g,s,now)
 if not g.arrivedByCar or not g.car or not g.model or call('ENTITY::DOES_ENTITY_EXIST',g.car)~=true then startExit(g,s);return end
 if state.balance<3500 then startExit(g,s);return end
 local slot,loc=vacantSlot(s)
 if not slot then for _,r in pairs(staff)do if r.talking==g then r.talking=nil end end;g.dealAt=nil;if now-g.arrived>120000 then startExit(g,s)end;return end
 local r=deskStaff(g);if not r then if now-g.arrived>100000 then startExit(g,s)end;return end
 if dist(g.who:pos(),r.who:pos())>6 then
  if now-g.arrived>100000 then r.talking=nil;startExit(g,s)end;return
 end
 if not g.dealAt then
  g.dealAt=now;call('TASK::TASK_TURN_PED_TO_FACE_ENTITY',g.who.ped,r.who.ped,2500,0.0,0.0,0.0)
  call('TASK::TASK_TURN_PED_TO_FACE_ENTITY',r.who.ped,g.who.ped,2500,0.0,0.0,0.0)
  notify('زبون يتفاوض مع موظف إبرا لبيع '..g.model);vh.log('IBRA intake negotiation: '..g.model);return
 end
 if now-g.dealAt<8000 then return end
 if displays[slot]or reservedSlots[slot]then r.talking=nil;g.dealAt=nil;return end
 local oldSeq=s.assetSeq;local id='IBRA-'..(s.assetSeq+1);s.assetSeq=s.assetSeq+1
 local asset={id=id,model=g.model,owner='IBRA',cost=3500,parts={}}
 if vh.vehicle_plate then local ok,plate=pcall(vh.vehicle_plate,g.car);if ok and type(plate)=='string'then asset.plate=plate end end
 if vh.vehicle_parts then local ok,parts=pcall(vh.vehicle_parts,g.car);if ok and type(parts)=='table'then for i,k in ipairs(parts)do if i>64 then break end;if type(k)=='number'then asset.parts[#asset.parts+1]=k end end end end
 local receipt={id=id,model=asset.model,plate=asset.plate,kind='purchase',amount=3500,owner='IBRA'}
 local oldBalance,oldSpent,oldExpenses,oldBought,oldVisits,oldTotal,oldStock=state.balance,state.spent,s.expenses,s.bought,s.visits,state.visits,s.stock[asset.model]or 0
 state.balance=state.balance-3500;state.spent=state.spent+3500;s.expenses=s.expenses+3500;s.bought=s.bought+1;s.visits=s.visits+1;state.visits=state.visits+1;s.stock[asset.model]=oldStock+1;s.inventory[id]=asset;s.receipts[#s.receipts+1]=receipt
 if not save()then
  state.balance=oldBalance;state.spent=oldSpent;s.expenses=oldExpenses;s.bought=oldBought;s.visits=oldVisits;state.visits=oldTotal;s.stock[asset.model]=oldStock;s.inventory[id]=nil;s.assetSeq=oldSeq;s.receipts[#s.receipts]=nil;r.talking=nil;g.failed=true;return
 end
 if #s.receipts>200 then table.remove(s.receipts,1)end
 local c=g.car;g.car=nil;g.paid=true;inTransit[id]=true;reservedSlots[slot]=true
 -- The game's ownership flag, if implemented, is a best-effort request; receipt is the durable mod ownership.
 call('VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER',c,true)
 notify('استلم الموظف السيارة '..asset.model..' وسجل الملكية باسم IBRA: '..id..' | دفع $3500')
 vh.log('IBRA intake receipt: '..id..' '..asset.model..' exact customer vehicle')
 if not assignVehicle(r,{kind='intake',car=c,asset=asset,slot=slot,loc=loc,target=loc.pos},now)then reservedSlots[slot]=nil;inTransit[id]=nil;removeCar(c);r.talking=nil end
 startExit(g,s)
end
local function negotiateBuyer(g,s,now)
 local r=g.selectedRecord;if not carRecordLive(r,s)or r.reserved~=g then g.failed=true;return end
 local employee=deskStaff(g)
 if not employee or dist(g.who:pos(),employee.who:pos())>6 then if now-g.inspectAt>60000 then startExit(g,s)end;return end
 if not g.dealAt then
  g.dealAt=now;g.employee=employee
  call('TASK::TASK_TURN_PED_TO_FACE_ENTITY',g.who.ped,employee.who.ped,2500,0.0,0.0,0.0)
  call('TASK::TASK_TURN_PED_TO_FACE_ENTITY',employee.who.ped,g.who.ped,2500,0.0,0.0,0.0)
  notify('الموظف يتفاوض مع مشتري '..r.name..' | السعر $6500');vh.log('IBRA sale negotiation: '..r.asset.id);return
 end
 if now-g.dealAt>=8000 then
  g.phase='showroom_pay';g.inspectAt=now
  call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false)
  call('TASK::TASK_START_SCENARIO_IN_PLACE_HASH',g.who.ped,0xFED8352F,-1,true,0,call('ENTITY::GET_ENTITY_HEADING',g.who.ped)or 0,false)
 end
end
local function deliverBuyer(g,s,now)
 local r=g.selectedRecord;local employee=g.employee
 if not carRecordLive(r,s)or r.reserved~=g or not employee or not employee.who:alive()or employee.job then g.failed=true;return end
 local target=s.handoff or exitPoint(s);local dx,dy=unit(s)
 if not entitySpacing(target,5.5,r.entity)and not s.handoff then
  for _,side in ipairs({7,-7,12,-12})do local q=shift(exitPoint(s),dx,dy,side,5);if entitySpacing(q,5.5,r.entity)then target=q;break end end
 end
 local waiting=shift(target,dx,dy,3.2,0)
 if not entitySpacing(target,5.5,r.entity)then if now-g.inspectAt>30000 then startExit(g,s)end;return end
 g.phase='showroom_wait_delivery';g.inspectAt=now
 g.who.on_arrive=nil;g.who.on_give_up=nil
 call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false)
 g.who:go(waiting,{radius=1.8,height=2,timeout_ms=35000})
 if not assignVehicle(employee,{kind='delivery',car=r.entity,record=r,asset=r.asset,slot=r.slot,target=target,g=g},now)then g.failed=true;employee.talking=nil end
end
local function employeeJobs(s,now)
 for _,r in pairs(staff)do if r.id=='dealer' and r.job then
  local j=r.job
  if not r.who:alive()or call('ENTITY::DOES_ENTITY_EXIST',j.car)~=true or (j.kind=='delivery' and (not j.g or j.g.failed or j.g.done))then failJob(r,s,now)
  elseif j.phase=='failed' or now-j.at>65000 then failJob(r,s,now)
  elseif j.phase=='enter' then
   if not j.issued then call('ENTITY::FREEZE_ENTITY_POSITION',j.car,false);call('TASK::TASK_ENTER_VEHICLE',r.who.ped,j.car,20000,-1,1.0,1);j.issued=true end
   if call('VEHICLE::GET_PED_IN_VEHICLE_SEAT',j.car,-1)==r.who.ped then
    local trip=nav.drive(r.who.ped,j.car,j.target,{offroad=true,radius=3.5,speed=5,timeout_ms=50000})
    if trip then j.trip=trip;j.phase='drive';j.at=now;vh.log('IBRA employee driving '..j.kind..' '..j.asset.id)else failJob(r,s,now)end
   elseif now-j.at>24000 then failJob(r,s,now)end
  elseif j.phase=='drive' then
   local n=j.trip:state()
   if n=='arrived' then call('TASK::TASK_LEAVE_ANY_VEHICLE',r.who.ped,0,0);j.phase='leave';j.at=now
   elseif n~='going'then failJob(r,s,now)end
  elseif j.phase=='leave' then
   if call('PED::IS_PED_IN_ANY_VEHICLE',r.who.ped,false,false,false)==false then
    local actual=position(j.car)
    if not actual or dist(actual,j.target)>6 then failJob(r,s,now)
    elseif j.kind=='intake' then
     if not entitySpacing(actual,6.2,j.car)then failJob(r,s,now);return end
     call('ENTITY::SET_ENTITY_HEADING',j.car,j.loc.heading);call('ENTITY::FREEZE_ENTITY_POSITION',j.car,true)
     displays[j.slot]={entity=j.car,name=j.asset.model,slot=j.slot,pos=actual,heading=j.loc.heading,asset=j.asset}
     inTransit[j.asset.id]=nil;reservedSlots[j.slot]=nil;vh.log('IBRA employee parked seller vehicle: '..j.asset.id);returnStaff(r,s,now)
    else
     local g=j.g;local rec=j.record;rec.pos=actual
     g.phase='showroom_handoff_walk';g.inspectAt=now
     g.who.on_arrive=function()g.phase='showroom_handoff'end
     g.who.on_give_up=function()g.failed=true end
     local dx,dy=unit(s);local q=shift(actual,dx,dy,2.6,0)
     if not g.who:go(q,{radius=1.7,height=2,timeout_ms=25000})then g.failed=true end
     vh.log('IBRA employee handed selected car to buyer: '..j.asset.id);returnStaff(r,s,now)
    end
   elseif now-j.at>18000 then failJob(r,s,now)end
  end
 end end
end
local function tick()
 if activeArena then return end
 if closing or suspended or not safe() then clean();return end
 local pos=position(me());if not pos then clean();return end
 mapTick(pos)
 for _,v in ipairs(venues)do
  local s=state.venues[v.id];local r=raisedRuntime[v.id]
  if s.raised and (s.pendingBuild or (s.owned and s.enabled)) and s.raisedPlan and s.spot and dist(pos,s.spot)<65 then raisedTick(v,s,vh.game_time())
  elseif r then clearSite(v.id)end
 end
 local nearby,physical,physicalEnabled={},{},{}
 for _,v in ipairs(venues)do
  local s=state.venues[v.id]
  if s.owned and s.enabled and ready(s) and (not s.siteMode or s.siteReady) then local d=dist(pos,s.spot);if d<85 then local q={v=v,s=s,d=d};physical[#physical+1]=q;physicalEnabled[v.id]=true;if activeHours(v)then nearby[#nearby+1]=q end end end
 end
 table.sort(physical,function(a,b)return a.d<b.d end)
 table.sort(nearby,function(a,b)return a.d<b.d end)
 local enabled={};for _,r in ipairs(nearby)do enabled[r.v.id]=true end
 local now=vh.game_time();local counts={}
 for i=#guests,1,-1 do
  local g=guests[i];local s=state.venues[g.id];local v=byid[g.id]
  if not g.who:alive() or g.failed or g.done or now-g.born>300000 or dist(pos,s.spot)>130 then retire(g);table.remove(guests,i)
  else
   if not enabled[g.id] and g.phase~='buyerdrive' then startExit(g,s)
   elseif g.phase=='buyerdrive' then local tripState=g.trip and g.trip:state();if tripState~='going' or now-g.exitAt>65000 then vh.log('IBRA showroom departure: '..tostring(tripState));g.done=true end
   elseif g.phase=='showroom_walk' then if now-g.inspectAt>30000 then g.phase='activity' end
   elseif g.phase=='showroom_face' then
    local r=g.inspectRecord;if not carRecordLive(r,s) then g.phase='activity' else
     call('TASK::TASK_TURN_PED_TO_FACE_ENTITY',g.who.ped,r.entity,2500,0.0,0.0,0.0)
     g.phase='showroom_inspect';g.inspectAt=now;g.inspectStarted=false;g.inspectVerified=false
    end
   elseif g.phase=='showroom_inspect' then
    local r=g.inspectRecord
    if not carRecordLive(r,s) then g.phase='activity'
    elseif not g.inspectStarted then
     call('TASK::TASK_START_SCENARIO_IN_PLACE_HASH',g.who.ped,0xA1784D18,-1,true,0,call('ENTITY::GET_ENTITY_HEADING',g.who.ped)or 0,false)
     g.inspectStarted=true;g.inspectAt=now
    else
     if call('PED::IS_PED_USING_SCENARIO_HASH',g.who.ped,0xA1784D18)==true then g.inspectVerified=true end
     if now-g.inspectAt>=10000 then
      if g.inspectVerified then
       g.inspections=(g.inspections or 0)+1;g.checked[r.slot]=r
       vh.log('IBRA showroom inspected '..r.slot..' '..r.name..' count='..g.inspections)
      end
      if (g.inspections or 0)>=(2+g.serial%2) then chooseDisplay(g,s,now) else inspectNext(g,s,now)end
     end
    end
   elseif g.phase=='showroom_office' then if now-g.inspectAt>35000 then startExit(g,s)end
   elseif g.phase=='showroom_negotiate' then negotiateBuyer(g,s,now)
   elseif g.phase=='showroom_pay' then
    if now-g.inspectAt>=8000 then
     if call('PED::IS_PED_USING_SCENARIO_HASH',g.who.ped,0xFED8352F)==true then vh.log('IBRA showroom payment animation confirmed')end
     deliverBuyer(g,s,now)
    end
   elseif g.phase=='showroom_wait_delivery' then if now-g.inspectAt>120000 then g.failed=true end
   elseif g.phase=='showroom_handoff_walk' then if now-g.inspectAt>35000 then g.failed=true end
   elseif g.phase=='showroom_handoff' then
    local r=g.selectedRecord;if not carRecordLive(r,s)then g.failed=true else
     call('TASK::CLEAR_PED_TASKS',g.who.ped,true,false);call('TASK::TASK_ENTER_VEHICLE',g.who.ped,r.entity,20000,-1,1.0,1);g.phase='showroom_enter';g.inspectAt=now
    end
   elseif g.phase=='showroom_enter' then finishPurchase(g,s,now)
   elseif not enabled[g.id] then startExit(g,s)
   elseif g.phase=='drive' then
    local stateName=g.trip:state()
    if stateName=='arrived'then
     g.trip=nil;call('TASK::TASK_LEAVE_ANY_VEHICLE',g.who.ped,0,0);g.phase='disembark';g.disembarkAt=now
    elseif stateName~='going'then g.failed=true end
   elseif g.phase=='disembark' then
    if call('PED::IS_PED_IN_ANY_VEHICLE',g.who.ped,false,false,false)==false then g.arrivedByCar=true;walkInto(g,v,s)
    elseif now-g.disembarkAt>18000 then g.failed=true end
   elseif g.phase=='walk' then
    if dist(g.who:pos(),g.target)<2.5 then g.phase='activity';g.arrived=now;g.activityAt=0;voice(v,g,g.who:pos())end
   elseif g.phase=='social' then
    if now>=g.socialUntil then g.phase='activity';g.activityAt=0;g.scenario=nil;g.scenarioStarted=nil end
   elseif g.phase=='activity' then
    if v.id=='dealer' and g.role=='buyer' then inspectNext(g,s,now)
    elseif v.id=='dealer' and g.role=='seller' then recordIntake(g,s,now)
    else
     if g.scenario and call('PED::IS_PED_USING_SCENARIO_HASH',g.who.ped,g.scenario)==true then
      g.engaged=true;if g.verifiedScenario~=g.scenario then g.verifiedScenario=g.scenario;vh.log('IBRA interaction confirmed: '..v.id..' scenario='..tostring(g.scenario))end
     end
     if not g.swimmer and g.scenarioStarted and now-g.scenarioStarted>=22000 then
      if not socialize(g,v,now)then roamActivity(g,v,s,now)end
     elseif not g.scenario then startActivity(g,v,s,now)end
     if g.phase=='activity' and now-g.arrived>=10000 then charge(g,v,s)end
     if now-g.arrived>=(v.id=='hotel' and 150000 or v.id=='dealer' and 90000 or 120000)+(g.serial%4)*15000 then startExit(g,s)end
    end
   elseif g.phase=='roomstay' and now-g.roomAt>90000 then startExit(g,s)
   elseif g.phase=='exit' and now-g.exitAt>45000 then g.done=true end
   counts[g.id]=(counts[g.id] or 0)+1
  end
 end
 if enabled.dealer then employeeJobs(state.venues.dealer,now);syncDisplay(state.venues.dealer)else for slot in pairs(displays)do clearDisplay(slot)end end
 layoutTick(physical,physicalEnabled,now,enabled)
 if #guests<crowdBudget() and #nearby>0 then
  -- Balance concurrent nearby venues rather than selecting a single closest one.
  table.sort(nearby,function(a,b)local ca,cb=counts[a.v.id]or 0,counts[b.v.id]or 0;if ca~=cb then return ca<cb end;return a.d<b.d end)
  createGuest(nearby[1].v,nearby[1].s)
 end
end
vh.every(4000,function()local ok,err=pcall(tick);if not ok then vh.log('IBRA tick stopped: '..tostring(err));clean();suspended=true end end)
vh.on('ibra:arena:active',function(_,event)
 if type(event)~='table' then return end
 local id=event.id
 if id=='none'then activeArena=nil;return end
 if id~='racing'and id~='parkour'and id~='carball'then return end
 if activeArena==id then return end
 activeArena=id
 -- Keep the venue geometry and ownership intact; pause business admissions while a sports match runs.
 for i=#guests,1,-1 do retire(guests[i]);table.remove(guests,i)end
 vh.log('IBRA businesses paused admissions for '..id)
end)
vh.on('ibra:arena:ended',function(_,event)if type(event)=='table'and event.id==activeArena then activeArena=nil;vh.log('IBRA businesses resumed admissions')end end)
vh.on('mission_started',function()activeArena=nil;suspended=true;clean()end)
vh.on('mission_ended',function()suspended=false end)
vh.on('player_died',function()clean()end)
vh.on_unload(function()closing=true;clean();for _,m in pairs(marks)do pcall(vh.marker_remove,m.id)end;save()end)
vh.after(0,function()
 -- Clear only this mod's own stale entities from a previous reload; player vehicles protected by SDK.
 if vh.entities_owned then for _,name in ipairs({tag,furnishingTag,structureTag,rentalTag})do local ok,list=pcall(vh.entities_owned,name);if ok and type(list)=='table'then for _,e in ipairs(list)do if vh.entity_owner(e)==name then pcall(vh.delete_entity,e)end end end end end
 for _,v in ipairs(venues)do marker(v)end
end)
vh.log('IBRA Business 0.4.2 loaded (live grounded construction); use ViceMenu > Lua mods')
