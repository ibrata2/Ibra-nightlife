-- IBRA NIGHTLIFE - story-mode only; tested against an offline stand-in, not the live game.
-- Uses public ViceHook 0.31.0 Lua API. Never replaces game files or writes game saves.
local npc = require('npc')
local Wallet = require('ibra_wallet')
local venues = {
 {id='club',name='Nightclub / الملهى',mapName='IBRA Nightclub',ar='الملهى الليلي',colour='purple',cost=180000,ticket=75,open=19,close=5},
 {id='bar',name='Bar / البار',mapName='IBRA Bar',ar='البار',colour='orange',cost=65000,ticket=28,open=12,close=3},
 {id='disco',name='Disco / الديسكو',mapName='IBRA Disco',ar='الديسكو',colour='pink',cost=140000,ticket=55,open=20,close=5},
 {id='beach',name='Private beach / الشاطئ',mapName='IBRA Beach',ar='الشاطئ الخاص',colour='light_blue',cost=90000,ticket=35,open=8,close=20},
}
local byid={}; for _,v in ipairs(venues) do byid[v.id]=v end
local raw=vh.store.get('business_v1',{})
local state={balance=500000,venues={},earned=0,spent=0,visits=0,allDay=false,voices=true,cap=3}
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
 for _,k in ipairs({'balance','earned','spent','visits'}) do state[k]=number(raw[k],state[k],0,1000000000) end
 state.allDay=raw.allDay==true; state.voices=raw.voices~=false; state.cap=number(raw.cap,3,1,5)
end
for _,v in ipairs(venues) do
 local r=type(raw)=='table' and type(raw.venues)=='table' and raw.venues[v.id] or nil
 if type(r)~='table' then r={} end
 state.venues[v.id]={owned=r.owned==true,enabled=r.enabled==true,entry=vec(r.entry),spot=vec(r.spot),water=vec(r.water),ticket=number(r.ticket,v.ticket,0,500),dress=number(r.dress,1,1,6),income=number(r.income,0,0,1000000000),visits=number(r.visits,0,0,1000000000)}
end
local savedWallet;if type(raw)=='table' then savedWallet=raw.wallet end
state.wallet=Wallet.restore(savedWallet)
local function save() local ok,err=pcall(vh.store.set,'business_v1',state); if not ok then vh.log('IBRA storage error: '..tostring(err)); return false end; return true end
local function notify(s) pcall(vh.notify,s) end
local function call(n,...) local ok,v=pcall(vh.native,n,...); if ok then return v end; vh.log('IBRA native skipped: '..n); return nil end
local function me() return call('PLAYER::PLAYER_PED_ID') end
local function position(ped) return ped and vec(call('ENTITY::GET_ENTITY_COORDS',ped,true)) or nil end
local function safe()
 local p=me(); if not p or call('ENTITY::DOES_ENTITY_EXIST',p)~=true or call('ENTITY::IS_ENTITY_DEAD',p)~=false then return false end
 local flow=vh.flow_state(); if not flow or flow.busy==true or flow.ticking==false then return false end
 return true
end
local function activeHours(v)
 if state.allDay then return true end
 local h=call('CLOCK::GET_CLOCK_HOURS'); if type(h)~='number' then return false end
 if v.open<v.close then return h>=v.open and h<v.close end
 return h>=v.open or h<v.close
end
local guests,marks,nearBy={}, {}, {}; local busy=false; local suspended=false; local closing=false; local audioId; local lastSound=-100000
local function sound(file,at)
 if not state.voices or not vh.audio or not at or vh.game_time()-lastSound<6000 then return end
 if audioId and vh.audio.playing(audioId) then return end
 local ok,id=pcall(vh.audio.play_at,'voice/'..file..'.mp3',at,12,{volume=.7})
 if ok and id then audioId=id; lastSound=vh.game_time() end
end
local function clean()
 for _,g in ipairs(guests) do pcall(function() g.who:remove() end) end; guests={}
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
local pages={}; for _,v in ipairs(venues) do pages[v.id]=vh.page(v.name) end
local settings=vh.page('Settings / الإعدادات')
local refresh
local wallet=Wallet.new(vh,state,save,{clock=vh.game_time,safe=safe,notify=notify,refresh=function() if refresh then refresh() end end})
local function action(fn) return function(...) local ok,err=pcall(fn,...); if not ok then vh.log('IBRA action: '..tostring(err)); notify('IBRA: action failed; check log') end end end
local function capture(v,key)
 if not safe() then return notify('Free roam only / التجوال الحر فقط') end
 local p=me(); local pos=position(p); if not pos then return notify('No player location') end
 if key=='water' then if call('PED::IS_PED_SWIMMING',p)~=true then return notify('حدد نقطة وأنت تسبح / swim first') end
 else if call('ENTITY::IS_ENTITY_IN_WATER',p)~=false then return notify('اختر أرض يابسة / use dry ground') end end
 local s=state.venues[v.id]
 if key=='spot' and s.entry and (dist(pos,s.entry)<2 or dist(pos,s.entry)>35) then return notify('النشاط على بعد 2–35 متر من المدخل') end
 if key=='entry' and s.spot and (dist(pos,s.spot)<2 or dist(pos,s.spot)>35) then return notify('المدخل على بعد 2–35 متر من النشاط') end
 if key=='water' and (not s.spot or dist(pos,s.spot)>20) then return notify('نقطة سباحة ضمن 20 متر من الشاطئ') end
 clean(); s[key]=pos; nearBy[v.id]=nil; save(); local visible=marker(v,true); refresh(); notify('تم حفظ موقع '..v.ar..(visible and (' — '..v.mapName..' على الخريطة') or ' — العلامة بانتظار تحميل الخريطة'))
end
local function ready(s) return s.entry and s.spot and dist(s.entry,s.spot)>=2 and dist(s.entry,s.spot)<=35 end
local function buy(v,openAfter)
 local s=state.venues[v.id]; if s.owned then return end
 if not ready(s) then return notify('حدد المدخل ومكان النشاط أولاً') end
 if wallet:linked() then if not wallet:buy(v.id,v.cost,openAfter) then notify('IBRA Wallet: '..wallet:status()) end;return end
 if state.balance<v.cost then return notify('رصيد المشروع غير كافي') end
 state.balance=state.balance-v.cost;state.spent=state.spent+v.cost;s.owned=true;s.enabled=openAfter==true; save();marker(v);refresh();notify('Purchased / تم الشراء من حساب المود')
end
local function setOpen(v,on)
 local s=state.venues[v.id]; if on and (not s.owned or not ready(s)) then notify('Buy and configure first'); refresh();return end
 s.enabled=on; if not on then clean() end;save();refresh();notify(on and 'Open / مفتوح خلال الدوام' or 'Closed / مغلق')
end
refresh=function()
 root:clear(); if not wallet:linked() then root:info('Business account / رصيد المشروع: $'..state.balance) end;root:info('Revenue $'..state.earned..' | Guests '..state.visits)
 if wallet:linked() then
  root:info('Game wallet / فلوس اللعبة: '..wallet:status());root:info('Legacy balance / رصيد تاريخي غير محوّل: $'..state.balance)
  root:info('Linked receipts $'..state.wallet.linkedEarned..' | Linked purchases $'..state.wallet.linkedSpent)
 else root:info('Independent account / الحساب منفصل عن فلوس القصة') end
 for _,v in ipairs(venues) do root:link(v.name..(state.venues[v.id].owned and ' [Owned]' or ''),pages[v.id]) end
 root:link('Settings / الإعدادات',settings)
 root:action('Refresh / تحديث',action(refresh))
 root:action('Close all venues / إغلاق الكل',action(function() for _,s in pairs(state.venues) do s.enabled=false end; clean();save();refresh() end))
 for _,v in ipairs(venues) do
  local s=state.venues[v.id]; local page=pages[v.id];page:clear();page:info('Price: $'..v.cost..' | Hours '..v.open..':00–'..v.close..':00')
  page:info('Owned: '..(s.owned and 'Yes' or 'No')..' | Revenue: $'..s.income..' | Visits '..s.visits)
  page:info('Entrance '..(s.entry and 'saved' or 'not set')..' | Venue '..(s.spot and 'saved' or 'not set'))
  page:action('Set entrance here / حدد المدخل',action(function() capture(v,'entry') end))
  page:action('Set customer area here / حدد مكان الزبائن',action(function() capture(v,'spot') end))
  if v.id=='beach' then page:action('Set water point (swim) / حدد نقطة السباحة',action(function() capture(v,'water') end)) end
  page:action('Buy / شراء',action(function() buy(v) end))
  page:action('Buy and open / شراء وفتح',action(function() buy(v,true) end))
  page:toggle('Open / فتح المشروع',s.enabled,action(function(on) setOpen(v,on) end))
  page:choice('Admission / سعر الدخول',{'Free','$25','$50','$75','$100','$150'},({[0]=1,[25]=2,[50]=3,[75]=4,[100]=5,[150]=6})[s.ticket] or 3,action(function(i) s.ticket=({0,25,50,75,100,150})[i] or v.ticket;save();refresh() end))
  page:choice('Dress code / ملابس الزبائن',{'Auto','Casual / عادي','Formal / رسمي','Nightlife / سهر','Swimwear / مايوه','Naturist / بالغين فقط'},s.dress,action(function(i) s.dress=number(i,1,1,6);clean();save();refresh() end))
  local point=s.spot or s.entry; if point then page:info(string.format('الموقع / Location: %.0f, %.0f, %.0f',point.x,point.y,point.z)) end
  page:action('Show on map / على الخريطة',action(function() showMarker(v) end))
 end
 settings:clear();settings:toggle('Open all hours / يعمل 24 ساعة',state.allDay,action(function(on) state.allDay=on;save();refresh() end))
 settings:toggle('Iraqi voices / الأصوات العراقية',state.voices,action(function(on) state.voices=on;if not on and audioId then pcall(vh.audio.stop,audioId);audioId=nil end;save();refresh() end))
 settings:choice('Max guests / الحد الأقصى للزبائن',{'1','2','3','4','5'},state.cap,action(function(i) state.cap=i;clean();save();refresh() end))
 settings:info('Default: 3 NPCs; suitable for testing on 4 GB VRAM')
 settings:info('Wallet mode / الحساب: '..wallet:status())
 settings:action('Link future payments to game wallet / اربط المدفوعات القادمة بفلوس اللعبة',action(function() wallet:enable();refresh() end))
 settings:action('Check game wallet / فحص رصيد اللعبة',action(function() wallet:probe();refresh() end))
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
 -- Existing middle-aged adult naturist models from ViceHook's catalog; opt-in only.
 [6]={'a_m_m_aa_nudist_nude_mixed_mid_00','a_f_m_aa_nudist_nude_mixed_mid_00'},
}
local serial=0
local danceDict='ambient@scenarios@lean@bar@front@dance@rock@med@female_a@average@base'
local function addGuest(v,s)
 if busy or closing or #guests>=state.cap then return end;busy=true
 local ok,err=pcall(function()
  local swimmer=v.id=='beach' and s.water and (#guests%3==2) and dist(s.water,s.spot)<=20
  local at=swimmer and s.water or s.entry
  serial=serial+1; local ix=serial%2+1; local pool=dressModels[s.dress] or models[swimmer and 'swim' or v.id]; local model=pool[ix]; if swimmer and s.dress~=6 then model=models.swim[ix] end; local female=model:sub(3,3)=='f'; local voice=((v.id=='beach' or v.id=='disco') and (female and 1 or 2)) or (female and 2 or 1); local who,why=npc.spawn(model,at,{side='neutral',name='IBRA Guest'})
  if not who then vh.log('IBRA spawn failed: '..tostring(why));return end
  if closing or suspended or not safe() or not s.enabled then who:remove();return end
  local g={who=who,id=v.id,born=vh.game_time(),arrived=nil,swimmer=swimmer,paid=false,voice=voice,female=female};guests[#guests+1]=g
  if swimmer then
   if call('ENTITY::IS_ENTITY_IN_WATER',who.ped)==true then call('TASK::TASK_WANDER_SWIM',who.ped,8.0);g.arrived=vh.game_time();sound(v.id..g.voice,at)
   else who:remove();table.remove(guests);return end
  else
   who.on_arrive=function(w) if closing or suspended then return end;g.arrived=vh.game_time();sound(v.id..g.voice,w:pos());if v.id=='disco' or v.id=='club' then g.dance=true end end
   who.on_give_up=function() g.failed=true end
   local accepted=who:go(s.spot,{radius=2.0,height=2.0,timeout_ms=25000}); if not accepted then g.failed=true end
  end
 end);busy=false;if not ok then vh.log('IBRA guest error: '..tostring(err)) end
end
local function tick()
 if closing or suspended or not safe() then clean();return end
 wallet:tick()
 local pos=position(me());if not pos then clean();return end
 mapTick(pos)
 local pick,pickState,best=nil,nil,65
 for _,v in ipairs(venues) do local s=state.venues[v.id];if s.owned and s.enabled and ready(s) and activeHours(v) then local d=dist(pos,s.spot);if d<best then pick,pickState,best=v,s,d end end end
 local now=vh.game_time();for i=#guests,1,-1 do
  local g=guests[i];local s=state.venues[g.id];local v=byid[g.id]
  if not pick or g.id~=pick.id or not g.who:alive() or g.failed or now-g.born>90000 then
   pcall(function()g.who:remove()end);table.remove(guests,i)
  else
   if not g.arrived and not g.swimmer and dist(g.who:pos(),s.spot)<2.5 then g.arrived=now;g.dance=(g.id=='club' or g.id=='disco');sound(v.id..g.voice,g.who:pos()) end
   if g.dance and vh.anim then local ok,why=vh.anim.play(g.who.ped,danceDict,'base',{loop=true});if ok or why~='loading' then g.dance=false end end
   if g.arrived and not g.paid and now-g.arrived>=10000 then
    if wallet:linked() then
     -- A queued payment is marked for this customer once, even before its result.
     -- If bridge is absent/busy, do not credit the historical account as fallback.
     g.paid=(s.ticket==0 and wallet:freeVisit(v.id)) or (s.ticket>0 and wallet:earn(v.id,s.ticket)) or false
    else
     g.paid=true;state.balance=state.balance+s.ticket;state.earned=state.earned+s.ticket;s.income=s.income+s.ticket;s.visits=s.visits+1;state.visits=state.visits+1;save()
     notify('إبرا: +$'..s.ticket..' من زبون '..v.ar)
    end
   end
   if g.arrived and now-g.arrived>45000 then sound('bye'..(g.female and 2 or 1),g.who:pos());g.who:remove();table.remove(guests,i) end
  end
 end
 if pick and #guests<state.cap then addGuest(pick,pickState) end
end
vh.every(7000,function() local ok,err=pcall(tick);if not ok then vh.log('IBRA tick stopped: '..tostring(err));clean();suspended=true end end)
vh.on('mission_started',function() suspended=true;clean() end)
vh.on('mission_ended',function() suspended=false end)
vh.on('player_died',function() clean() end)
vh.on_unload(function() closing=true;clean();for _,m in pairs(marks) do pcall(vh.marker_remove,m.id) end;save() end)
vh.after(0,function() for _,v in ipairs(venues) do marker(v) end end)
vh.log('IBRA Nightlife loaded; use ViceMenu > Lua mods')
