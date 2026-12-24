-- IBRA RACING: independent, story-mode only. No game-save writes, teleporting, or game assets.
local nav=require('nav')
local modes={'Sprint / سباق خطي','Circuit / حلبة (لفتان)','Slalom / تعرج'}
local modeNames={'Sprint','Circuit','Slalom'}
local MAX_CP=12
local MAX_LEG=240
local MAX_TOTAL=1200
local MAX_RACERS=2
local OWNER='IBRA RACING entities'
local state={mode=1,npcs=1,tracks={},scores={}}
local function num(v,default,lo,hi)
 if type(v)~='number' or v~=v or v==math.huge or v==-math.huge then return default end
 return math.max(lo,math.min(hi,math.floor(v)))
end
local function vec(v)
 if type(v)~='table' then return nil end
 for _,k in ipairs({'x','y','z'}) do
  if type(v[k])~='number' or v[k]~=v[k] or math.abs(v[k])>100000 then return nil end
 end
 return {x=v.x,y=v.y,z=v.z}
end
local function dist(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function track()
 return state.tracks[state.mode]
end
local raw=vh.store.get('racing_v1',{})
if type(raw)~='table' then raw={} end
state.mode=num(raw.mode,1,1,3);state.npcs=num(raw.npcs,1,1,MAX_RACERS)
for i=1,3 do
 local t=type(raw.tracks)=='table' and raw.tracks[i] or {}
 if type(t)~='table' then t={} end
 local x={start=vec(t.start),finish=vec(t.finish),cp={},revision=num(t.revision,1,1,100000000)}
 if type(t.cp)=='table' then for j=1,MAX_CP do local p=vec(t.cp[j]);if not p then break end;x.cp[#x.cp+1]=p end end
 state.tracks[i]=x
end
if type(raw.scores)=='table' then
 for i=1,math.min(#raw.scores,30) do
  local z=raw.scores[i]
  if type(z)=='table' and type(z.ms)=='number' and z.ms>0 and z.ms<=600000 and type(z.name)=='string' then
   state.scores[#state.scores+1]={name=z.name:sub(1,24),mode=num(z.mode,1,1,3),revision=num(z.revision,1,1,100000000),ms=math.floor(z.ms),opponents=num(z.opponents,1,1,MAX_RACERS)}
  end
 end
end
local root=vh.page('IBRA RACING | سباقات إبرا')
local edit=vh.page('Route / تحديد مسار السباق')
local board=vh.page('Leaderboard / أفضل الأوقات')
local result=vh.page('Race results / نتيجة السباق')
local race=nil
local marker=nil
local lastResult={}
local refresh,stop,saveRaceRows
local function note(s) pcall(vh.notify,s) end
local function call(name,...)
 local ok,x=pcall(vh.native,name,...);if ok then return x end
 return nil
end
local function validEntity(e)
 return e and call('ENTITY::DOES_ENTITY_EXIST',e)==true and call('ENTITY::IS_ENTITY_DEAD',e)==false
end
local function free()
 if call('PLAYER::IS_PLAYER_ONLINE')~=false then return false end
 local p=call('PLAYER::PLAYER_PED_ID')
 local f=vh.flow_state()
 return validEntity(p) and f and f.busy~=true and f.ticking~=false
end
local function position(e) return vec(call('ENTITY::GET_ENTITY_COORDS',e,true)) end
local function driverCar(p)
 local c=call('PED::GET_VEHICLE_PED_IS_USING',p,false)
 if validEntity(c) and call('VEHICLE::GET_PED_IN_VEHICLE_SEAT',c,-1)==p then return c end
end
local function save()
 local ok,e=pcall(vh.store.set,'racing_v1',state)
 if not ok then note('Save failed / تعذر حفظ السباق');vh.log('IBRA Racing store failed: '..tostring(e));return false end
 return true
end
local function emit(n)
 if vh.emit then pcall(vh.emit,n,{id='racing'}) end
end
local function clearMarker()
 if marker then pcall(vh.marker_remove,marker);marker=nil end
 if vh.text_label_clear then pcall(vh.text_label_clear,'IBRA_RACING_NEXT') end
end
local function setMarker(p,name)
 clearMarker()
 if not p then return end
 local ok,m=pcall(vh.marker_add,p,'objective')
 if ok and m then
  marker=m
  if vh.text_label and pcall(vh.text_label,'IBRA_RACING_NEXT',name) then pcall(vh.marker_name,m,'IBRA_RACING_NEXT') end
  pcall(vh.marker_colour,m,'gold')
 end
end
local function route(t,mode)
 if not t.start or not t.finish or #t.cp<1 then return nil,'Define start, checkpoints and finish / حدد البداية والنقاط والنهاية' end
 if mode==3 and #t.cp<3 then return nil,'Slalom needs 3+ checkpoints / التعرج يحتاج ثلاث نقاط على الأقل' end
 if mode==2 and dist(t.start,t.finish)>15 then return nil,'Circuit finish must be near start (15 m) / نهاية الحلبة قرب البداية' end
 local legs={};for _,p in ipairs(t.cp) do legs[#legs+1]=p end;legs[#legs+1]=t.finish
 local d=0;local prev=t.start
 for _,p in ipairs(legs) do
  local len=dist(prev,p)
  if len<15 or len>MAX_LEG then return nil,'Each leg: 15–240 m / المسافة بين النقاط 15 إلى 240 متر' end
  d=d+len;prev=p
 end
 if d>MAX_TOTAL then return nil,'Track is too long / المسار طويل جداً' end
 if mode==2 then local one=#legs;for i=1,one do legs[#legs+1]=legs[i] end end
 return legs
end
local function mutate(fn)
 if race then return note('Cancel race first / ألغ السباق أولاً') end
 local t=track();local old={start=t.start,finish=t.finish,cp={},revision=t.revision}
 for _,p in ipairs(t.cp) do old.cp[#old.cp+1]=p end
 if fn(t)==false then return end
 t.revision=t.revision+1
 if not save() then state.tracks[state.mode]=old end
 clearMarker();refresh()
end
local function capture(kind)
 if race or not free() then return note('Free roam only / تجوال حر فقط') end
 local p=position(call('PLAYER::PLAYER_PED_ID'))
 if not p then return note('Location unavailable / الموقع غير متاح') end
 mutate(function(t)
  if kind=='cp' then
   if #t.cp>=MAX_CP then note('12 checkpoints maximum / الحد 12 نقطة');return false end
   if dist(t.cp[#t.cp] or t.start,p)<15 then note('Checkpoint too close / النقطة قريبة جداً');return false end
   t.cp[#t.cp+1]=p
  else t[kind]=p end
 end)
 if kind=='start' then setMarker(track().start,'IBRA race start')
 elseif kind=='finish' then setMarker(track().finish,'IBRA race finish')
 else setMarker(track().cp[#track().cp],'IBRA race checkpoint') end
end
local function owned(e)
 if not e or not vh.entity_owner then return false end
 local ok,v=pcall(vh.entity_owner,e);return ok and v==OWNER
end
local function markOwned(e)
 if not e or not vh.entity_owner then return false end
 local ok,v=pcall(vh.entity_owner,e,OWNER);return ok and v==true
end
local function deleteOwned(e)
 if owned(e) then pcall(vh.delete_entity,e) end
end
local function cleanup(r)
 if r.timer then pcall(vh.cancel,r.timer);r.timer=nil end
 for _,a in ipairs(r.npcs) do
  if a.trip then pcall(function()a.trip:stop()end);a.trip=nil end
  deleteOwned(a.ped)
  local p=call('PLAYER::PLAYER_PED_ID')
  if call('PED::GET_VEHICLE_PED_IS_USING',p,false)==a.car then
   if owned(a.car) then pcall(vh.entity_owner,a.car,'') end
  else deleteOwned(a.car) end
 end
 if r.hud then pcall(function()r.hud:remove()end) end
 clearMarker()
end
local function showResults(r,why)
 lastResult={}
 for _,a in ipairs(r.npcs) do
  lastResult[#lastResult+1]={name=a.name,status=a.status,ms=a.ms,npc=true}
 end
 lastResult[#lastResult+1]={name='Player / اللاعب',status=r.player.status,ms=r.player.ms}
 table.sort(lastResult,function(a,b)
  if a.ms and b.ms then return a.ms<b.ms end
  if a.ms then return true end
  if b.ms then return false end
  return a.name<b.name
 end)
 lastResult.reason=why
end
stop=function(why,quiet)
 local r=race
 if not r then return end
 race=nil
 if r.player.status=='going' then r.player.status='DNF' end
 for _,a in ipairs(r.npcs) do if a.status=='going' or a.status=='grid' then a.status='DNF' end end
 showResults(r,why);if r.player.ms and saveRaceRows then saveRaceRows(r) end;cleanup(r);emit('ibra:arena:ended');refresh()
 if not quiet then note(why) end
end
local function addScore(r,name,ms)
 if type(ms)~='number' or ms<1 or ms>600000 then return end
 state.scores[#state.scores+1]={name=name,mode=r.mode,revision=r.revision,ms=math.floor(ms),opponents=r.startedNpcs or 1}
 if #state.scores>30 then table.remove(state.scores,1) end
end
local function markResult(r,ms)
 if not r.player.ms or r.saved then return end
 r.saved=true;addScore(r,'Player',ms);save()
end
saveRaceRows=function(r)
 -- Player's genuine finish was already recorded. Store each genuine AI completion, never DNF.
 for _,a in ipairs(r.npcs)do if a.ms and a.status=='Finished' and not a.saved then a.saved=true;addScore(r,a.name,a.ms)end end
 save()
end
local function segmentDistance(p,a,b)
 if not a or not b then return dist(p,b) end
 local x,y,z=b.x-a.x,b.y-a.y,b.z-a.z
 local denom=x*x+y*y+z*z
 if denom<0.0001 then return dist(p,b) end
 local k=math.max(0,math.min(1,((p.x-a.x)*x+(p.y-a.y)*y+(p.z-a.z)*z)/denom))
 return dist(p,{x=a.x+k*x,y=a.y+k*y,z=a.z+k*z})
end
local function radius(mode) return mode==3 and 6 or 10 end
local function markNext(r)
 local point=r.legs[r.player.index]
 if point then setMarker(point,'IBRA Racing '..r.player.index..'/'..#r.legs)
 else clearMarker() end
end
local function npcTrip(r,a)
 if race~=r or a.status~='going' then return end
 if a.index>#r.legs then a.ms=math.max(1,vh.game_time()-r.startTime);a.status='Finished';a.trip=nil;return end
 local point=r.legs[a.index]
 local opts={radius=radius(r.mode)-1,height=4,speed=r.mode==3 and 9 or 20,retries=1,stuck_ms=12000,timeout_ms=45000,offroad=r.mode==3,
  on_end=function(trip,status,why)
   if race~=r or a.status~='going' then return end
   a.trip=nil
   if status=='arrived' and dist(position(a.car),point)<=radius(r.mode)+2 then
    a.index=a.index+1
    vh.after(0,function()if race==r then npcTrip(r,a) end end)
   else a.status='DNF';vh.log(a.name..' race leg '..a.index..' ended '..tostring(why or status)) end
  end}
 local ok,t,why=pcall(nav.drive,a.ped,a.car,point,opts)
 if not ok or not t then a.status='DNF';vh.log(a.name..' drive unavailable '..tostring(why or t)) else a.trip=t end
end
local function updateHud(r,now)
 if r.hud and now-(r.lastHud or 0)>=500 then
  r.lastHud=now
  local t=r.startTime and math.max(0,(now-r.startTime)/1000) or 0
  pcall(function()r.hud:set(('IBRA RACING | %.1f s | %d/%d'):format(t,math.min(r.player.index-1,#r.legs),#r.legs))end)
 end
end
local function tick(r)
 if race~=r then return end
 if not free() then return stop('Race cancelled: not free roam / ألغي السباق لخروجك من التجوال') end
 local p=call('PLAYER::PLAYER_PED_ID')
 if p~=r.ped or (r.player.status=='going' and driverCar(p)~=r.car) then return stop('Race cancelled: left driver seat / غادرت مقعد السائق') end
 local now=vh.game_time()
 if r.phase=='grid' then
  if r.ready~=true then return end
  if now<r.countAt+3000 then
   if dist(position(r.car),r.origin)>14 then return stop('False start / بداية مبكرة') end
   return
  end
  r.phase='running';r.startTime=now;r.player.last=position(r.car)
  local count=0
  for _,a in ipairs(r.npcs) do
   if validEntity(a.ped) and validEntity(a.car) and call('VEHICLE::GET_PED_IN_VEHICLE_SEAT',a.car,-1)==a.ped then
    a.status='going';count=count+1;npcTrip(r,a)
   else a.status='DNF' end
  end
  if count==0 then return stop('No NPC driver could start / تعذر تشغيل المتسابقين') end
  r.startedNpcs=count
  note('GO! / انطلق!');markNext(r)
 end
 updateHud(r,now)
 if now-r.startTime>600000 then return stop('Time limit / انتهت مهلة السباق') end
 if r.player.status=='going' then
  local at=position(r.car)
  if not at then return stop('Vehicle lost / فقدت السيارة') end
  if r.player.last and dist(at,r.player.last)>100 then return stop('Race cancelled: teleport detected / ألغي السباق بسبب انتقال مفاجئ') end
  local target=r.legs[r.player.index]
  if target and segmentDistance(target,r.player.last,at)<=radius(r.mode) then
   r.player.index=r.player.index+1
   if r.player.index>#r.legs then
    r.player.ms=math.max(1,now-r.startTime);r.player.status='Finished';markResult(r,r.player.ms);r.finishedAt=now
    note(('Player finish: %.2f s / وصلت للنهاية'):format(r.player.ms/1000));clearMarker()
   else
    note(('Checkpoint %d/%d / نقطة السباق'):format(r.player.index-1,#r.legs));markNext(r)
   end
  end
  r.player.last=at
 end
 local moving=false
 for _,a in ipairs(r.npcs) do if a.status=='going' then moving=true end end
 if r.player.ms and (not moving or now-r.finishedAt>30000) then
  stop('Race finished / انتهى السباق')
 end
end
local function spawnGrid(r)
 if race~=r then return end
 local carKey=vh.find_model('banshee') or vh.find_model('comet') or vh.find_model('sultan')
 local pedKey=vh.find_model('a_m_y_aa_tourist_casual_mixed_mid_00')
 if not carKey or not pedKey then return stop('Racer models unavailable / نماذج المتسابقين غير متاحة') end
 local first=r.legs[1];local sx,sy=first.x-r.origin.x,first.y-r.origin.y
 local len=math.sqrt(sx*sx+sy*sy)
 if len<1 then return stop('Invalid start direction / اتجاه البداية غير صالح') end
 sx,sy=sx/len,sy/len
 local slots={}
 for i=1,r.requested do
  if race~=r then return end
  local side=i==1 and 1 or -1
  -- Behind and to the side of the start; refuse any projected slot that overlaps another entrant.
  local desired={x=r.origin.x-sx*9-sy*side*5,y=r.origin.y-sy*9+sx*side*5,z=r.origin.z}
  local ok,road=pcall(nav.road,desired,6)
  if ok and type(road)=='table' and vec(road.pos) and type(road.heading)=='number' and dist(road.pos,r.origin)>=7 and dist(road.pos,desired)<=7 then
   local overlap=false
   for _,slot in ipairs(slots) do if dist(slot,road.pos)<7 then overlap=true end end
   if not overlap and dist(position(r.car),road.pos)>=7 then
    local car=vh.spawn_vehicle(carKey,road.pos,road.heading)
    if car then
     if race~=r then pcall(vh.delete_entity,car);return end
     if not markOwned(car) then pcall(vh.delete_entity,car)
     else
      local a={car=car,name='NPC '..i,index=1,status='grid'}
      r.npcs[#r.npcs+1]=a;slots[#slots+1]=road.pos
      local ped=vh.spawn_ped(pedKey,{x=road.pos.x+2,y=road.pos.y,z=road.pos.z},road.heading)
      if race~=r then if ped then pcall(vh.delete_entity,ped) end;return end
      if ped and markOwned(ped) then
       a.ped=ped;call('PED::SET_PED_INTO_VEHICLE',ped,car,-1)
      else
       if ped then pcall(vh.delete_entity,ped) end
       deleteOwned(car);a.status='DNF'
      end
     end
    end
   end
  end
  if i<r.requested then vh.wait(250) end
 end
 if race~=r then return end
 local successful=0
 for _,a in ipairs(r.npcs) do
  if a.status=='grid' and a.ped then successful=successful+1 end
 end
 if successful==0 then return stop('No safe starting slot / لا يوجد مكان آمن لبدء السباق') end
 r.ready=true;r.countAt=vh.game_time()
 note('Ready: 3 seconds / استعد: ثلاث ثوان')
end
local function start()
 if race then return note('Race already active / سباق جارٍ') end
 if not free() then return note('Free roam offline only / تجوال حر دون اتصال فقط') end
 local p=call('PLAYER::PLAYER_PED_ID');local car=driverCar(p)
 if not car then return note('Enter driver seat first / اجلس خلف المقود أولاً') end
 local t=track();local legs,why=route(t,state.mode)
 if not legs then return note(why) end
 local at=position(car)
 if dist(at,t.start)>12 then setMarker(t.start,'IBRA race start');return note('Drive to start marker / قد إلى علامة البداية') end
 if not vh.entity_owner then return note('ViceHook 0.31 required / الإصدار 0.31 مطلوب') end
 local r={mode=state.mode,revision=t.revision,ped=p,car=car,origin=t.start,legs=legs,requested=state.npcs,npcs={},player={index=1,status='going'},phase='grid'}
 race=r;emit('ibra:arena:active')
 local ok,hud=pcall(require,'hudkit')
 if ok and hud and hud.label then local good,piece=pcall(hud.label,'IBRA RACING',{at='top center'});if good then r.hud=piece end end
 r.timer=vh.every(100,function()
  if race~=r then return end
  local ok,e=pcall(tick,r);if not ok then vh.log('IBRA Racing tick: '..tostring(e));stop('Race stopped due to error / توقف بسبب خطأ') end
 end)
 vh.after(0,function()
  if race~=r then return end
  local ok,e=pcall(spawnGrid,r);if not ok then vh.log('IBRA Racing grid: '..tostring(e));stop('Grid unavailable / تعذر تجهيز السباق') end
 end)
 refresh()
end
refresh=function()
 root:clear();edit:clear();board:clear();result:clear()
 root:info('Story mode only / فردي فقط')
 root:choice('Mode / نمط السباق',modes,state.mode,function(i)
  if race then return refresh() end
  local old=state.mode;state.mode=num(i,1,1,3);if not save() then state.mode=old end;clearMarker();refresh()
 end)
 root:choice('NPC opponents / المنافسون',{'1 (low VRAM / خفيف)','2 (max / الحد)'},state.npcs,function(i)
  if race then return refresh() end
  local old=state.npcs;state.npcs=num(i,1,1,MAX_RACERS);if not save() then state.npcs=old end;refresh()
 end)
 root:link('Route editor / تحديد المسار',edit)
 root:link('Leaderboard / أفضل الأوقات',board)
 root:link('Last results / النتيجة الأخيرة',result)
 root:action('Join race / دخول السباق',start)
 root:action('Cancel race / إلغاء السباق',function()stop('Race cancelled / ألغي السباق')end)
 local t=track();local legs=route(t,state.mode)
 edit:info(('Start %s | CP %d | Finish %s'):format(t.start and '✓' or '—',#t.cp,t.finish and '✓' or '—'))
 edit:info('15–240 m per leg | 12 checkpoints max')
 edit:action('Set start here / حدد البداية هنا',function()capture('start')end)
 edit:action('Add checkpoint here / أضف نقطة هنا',function()capture('cp')end)
 edit:action('Set finish here / حدد النهاية هنا',function()capture('finish')end)
 edit:action('Undo last checkpoint / احذف آخر نقطة',function()mutate(function(x)if #x.cp==0 then return false end;table.remove(x.cp)end)end)
 edit:action('Reset route / إعادة ضبط المسار',function()
  mutate(function(x)x.start=nil;x.finish=nil;x.cp={}end)
 end)
 edit:action('Show start marker / اعرض علامة البداية',function()if t.start and not race then setMarker(t.start,'IBRA race start')end end)
 edit:info(legs and ('Ready: '..#legs..' gates / جاهز') or 'Incomplete route / مسار غير مكتمل')
 local selected={}
 for _,z in ipairs(state.scores) do if z.mode==state.mode and z.revision==t.revision then selected[#selected+1]=z end end
 table.sort(selected,function(a,b)return a.ms<b.ms end)
 board:info(modes[state.mode]..' | Track '..t.revision)
 board:info('Current track only / المسار الحالي')
 for i=1,math.min(10,#selected) do local z=selected[i];board:info(('%d. %s | %.2f s | %d NPC'):format(i,z.name,z.ms/1000,z.opponents)) end
 if #selected==0 then board:info('No completed times / لا توجد نتائج مكتملة') end
 result:info(lastResult.reason or 'No race yet / لم تبدأ سباقاً')
 for i,z in ipairs(lastResult) do result:info(('%d. %s: %s'):format(i,z.name,z.ms and ('%.2f s'):format(z.ms/1000) or z.status)) end
end
vh.on('ibra:racing:open',function()root:open()end)
vh.on('ibra:arena:active',function(_,v)if type(v)=='table' and v.id~='racing' then stop('Another activity started / بدأ نشاط آخر',true)end end)
vh.on('mission_started',function()stop('Story mission started / بدأت مهمة القصة',true)end)
vh.on('player_died',function()stop('Player died / توفي اللاعب',true)end)
vh.on_unload(function()
 local r=race;race=nil
 if r then cleanup(r);emit('ibra:arena:ended')else clearMarker()end
end)
refresh()
vh.log('IBRA Racing loaded; story only, menu and open-event ready')
