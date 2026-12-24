-- IBRA CAR FOOTBALL / كرة القدم بالسيارات. Original story/free-roam activity.
-- Uses only supported ViceHook APIs and a shipped game's catalogued prop.
-- A real car/ball collision calibration is mandatory before any scoring.
local G=require('geometry')
local nav=require('nav')
local dd=require('debugdraw')
local BALL_NAME='prop_am_football_01a'
local BALL_KEY=0xFB0A92EFEEE70262 -- ViceHook v0.31.0 menu/nativepictures.h
local CAR='banshee'
local DRIVER='a_m_y_aa_genpop_casual_mixed_mid_00'
local PREFIX='IBRA CAR FOOTBALL | كرة القدم بالسيارات'
local ROOT=vh.page(PREFIX)
local SET=vh.page('Car Football settings / إعدادات')
local raw=vh.store.get('ibra_carball_v1',{})
if type(raw)~='table' then raw={} end
local function choice(n,opts,default)
 for _,v in ipairs(opts)do if n==v then return n end end;return default
end
local cfg={capture={},goalWidth=choice(raw.goalWidth,{4,6,8,10,12},6),
 length=choice(raw.length,{60,120,180,300},120),rounds=choice(raw.rounds,{1,3,5},3),
 ai=choice(raw.ai,{0,1,2},0),team=choice(raw.team,{'blue','red'},'blue'),lines=raw.lines~=false,auto=raw.auto==true}
if type(raw.capture)=='table' then for _,k in ipairs({'blue','red','corner1','corner2'})do cfg.capture[k]=G.vec(raw.capture[k]) end end
if type(raw.previousCapture)=='table' then cfg.previousCapture={};for _,k in ipairs({'blue','red','corner1','corner2'})do cfg.previousCapture[k]=G.vec(raw.previousCapture[k])end end
local function notice(s)pcall(vh.notify,s)end
local function log(s)pcall(vh.log,'IBRA Car Football: '..s)end
local function save()local ok,err=pcall(vh.store.set,'ibra_carball_v1',cfg);if not ok then notice('Storage failure / تعذر الحفظ');log(tostring(err));return false end;return true end
local function native(n,...)
 local ok,v=pcall(vh.native,n,...);if not ok then return nil,false end;return v,true
end
local function nbool(n,...)local v,ok=native(n,...);if not ok or type(v)~='boolean' then return nil end;return v end
local function alive(e)return e and nbool('ENTITY::DOES_ENTITY_EXIST',e)==true end
local function pos(e)if not alive(e) then return nil end;return G.vec(native('ENTITY::GET_ENTITY_COORDS',e,true)) end
local function me()return native('PLAYER::PLAYER_PED_ID')end
local function currentVehicle()
 local p=me();if not alive(p)then return nil end
 local car=native('PED::GET_VEHICLE_PED_IS_USING',p,false)
 if not alive(car)then return nil end
 return car
end
local function driverCar()
 local car=currentVehicle();if car and native('VEHICLE::GET_PED_IN_VEHICLE_SEAT',car,-1)==me()then return car end
end
local function free()
 local p=me();if not alive(p)or nbool('ENTITY::IS_ENTITY_DEAD',p)~=false or nbool('ENTITY::IS_ENTITY_IN_WATER',p)~=false then return false end
 local ok,f=pcall(vh.flow_state);return ok and type(f)=='table' and f.busy~=true and f.ticking~=false
end
local function clock()return vh.game_time()end
local function ticks()return vh.ticks()end
local function emit(name,v) if type(vh.emit)=='function' then local ok,r=pcall(vh.emit,name,v);return ok and r==true end;return false end
local function field()return G.field(cfg.capture,cfg.goalWidth)end
local session=nil; local seq=0;local owned={};local marks={};local playerCar=nil
local preview=false;local lastReport='Not started / لم تبدأ'
local refresh
local function own(e,kind)if e then owned[#owned+1]={entity=e,kind=kind}end;return e end
local function forget(e)for i=#owned,1,-1 do if owned[i].entity==e then table.remove(owned,i)end end end
local function safeDelete(e,kind)
 if not alive(e)then return true end
 if kind=='vehicle' then
  -- Never delete a vehicle the player is sitting in; never delete non-owned cars.
  if currentVehicle()==e then notice('Car left with you / السيارة بقيت معك');return false end
  local occupant=native('VEHICLE::GET_PED_IN_VEHICLE_SEAT',e,-1)
  if alive(occupant) then
   local ours=false;for _,o in ipairs(owned)do if o.entity==occupant and o.kind=='ped'then ours=true end end
   if not ours then log('owned vehicle retained: external driver');return false end
  end
 end
 local ok,r=pcall(vh.delete_entity,e);if not ok or r~=true then log('owned entity deletion failed');return false end;return true
end
local function unmark()
 for _,m in ipairs(marks) do pcall(vh.marker_remove,m)end;marks={}
end
local function mark(f)
 unmark()
 if type(vh.marker_add)~='function'then return end
 for _,v in ipairs({{f.a,'light_blue','IBRA_CARBALL_BLUE','IBRA BLUE GOAL'},{f.b,'red','IBRA_CARBALL_RED','IBRA RED GOAL'}})do
  local ok,m=pcall(vh.marker_add,v[1],'objective')
  if ok and type(m)=='number'and m~=0 then
   marks[#marks+1]=m
   if vh.text_label and vh.marker_name then if pcall(vh.text_label,v[3],v[4])then pcall(vh.marker_name,m,v[3])end end
   if vh.marker_colour then pcall(vh.marker_colour,m,v[2])end
  end
 end
end
local function stopTrips(s) if not s then return end;for _,a in ipairs(s.ai or {})do if a.trip then pcall(function()a.trip:stop()end);a.trip=nil end end end
local function clearOwned()
 -- Remove owned NPC drivers first so no occupied AI cars are deleted with an ambient driver.
 local retained=0
 for _,kind in ipairs({'ped','object','vehicle'})do
  for _,o in ipairs(owned)do if o.kind==kind and not safeDelete(o.entity,kind)then retained=retained+1 end end
 end
 owned={};playerCar=nil;return retained
end
local function stop(reason,unloading)
 seq=seq+1; local old=session;session=nil;stopTrips(old);local retained=clearOwned();unmark();preview=false;pcall(dd.show,false)
 if old and old.claimed then if not emit('ibra:arena:ended',{id='carball'})then log('arena-ended event not delivered')end end
 lastReport=reason or 'Stopped / توقفت';if retained>0 then lastReport=lastReport..' | Retained '..retained..' / بقيت كيانات' end
 if not unloading then notice(lastReport);if refresh then refresh() end end
end
local function token(s)return session==s and seq==s.token end
local function guarded(fn)return function(...) local ok,e=pcall(fn,...);if not ok then log(tostring(e));stop('Activity error; stopped / خطأ وتوقف النشاط')end end end
local function later(fn)vh.after(0,guarded(fn))end

-- Physical lightweight automatic pitch. Goal mouths consist of two grounded,
-- owned cones each; full-height goal outlines remain visible as overlays.
local arenaTag='IBRA carball arena'
local arenaProps={};local buildBusy=false
local function removeArena(list)
 for _,e in ipairs(list)do
  if alive(e) and vh.entity_owner and vh.entity_owner(e)==arenaTag then pcall(vh.delete_entity,e)end
 end
end
local function clearArena()removeArena(arenaProps);arenaProps={}end
local function ground(q,p,checkSpace)
 if not vh.buffer then return nil end
 local z,n,w=vh.buffer(64),vh.buffer(64),vh.buffer(64)
 if native('MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD',{x=q.x,y=q.y,z=q.z+12},z,n)~=true then return nil end
 local h,normal=z:f32(0),n:vector(0)
 if type(h)~='number' or math.abs(h-q.z)>8 or not normal or normal.z<.86 then return nil end
 local water=native('WATER::GET_WATER_HEIGHT_NO_WAVES',{x=q.x,y=q.y,z=h+4},w)
 if water==nil or (water==true and w:f32(0)>=h-.15) then return nil end
 local at={x=q.x,y=q.y,z=h}
 if checkSpace and native('MISC::IS_POSITION_OCCUPIED',{x=q.x,y=q.y,z=h+1.5},2.0,false,true,true,false,false,p,false)~=false then return nil end
 return at
end
local function arenaRecords(f)
 local out={}
 for _,x in ipairs({0,f.L})do
  for _,side in ipairs({-1,1})do
   out[#out+1]=G.world(f,x,side*f.goalWidth/2,0)
  end
 end
 for _,x in ipairs({f.xmin,f.xmax})do
  for _,y in ipairs({f.ymin,f.ymax})do out[#out+1]=G.world(f,x,y,0)end
 end
 return out
end
local function installArena(f,p)
 if not vh.entity_owner or not vh.spawn_object or not vh.model_key then return nil end
 local key,kind=vh.find_model('prop_am_roadcone_01a')
 if not key or kind~='object'then return nil end
 local created={}
 local ok,result=pcall(function()
  for _,q in ipairs(arenaRecords(f))do
   local at=ground(q,p,true);if not at then return false end
   if G.hdist(pos(p),at)<2.5 then return false end
   local e=vh.spawn_object(key,{x=at.x,y=at.y,z=at.z+.15})
   if not e then return false end
   if vh.entity_owner(e,arenaTag)~=true then pcall(vh.delete_entity,e);return false end
   created[#created+1]=e
   if vh.model_key(e)~=key or native('OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY',e,true,false)~=true then return false end
   local _,frozen=native('ENTITY::FREEZE_ENTITY_POSITION',e,true)
   if not frozen or not alive(e) or nbool('ENTITY::IS_ENTITY_IN_WATER',e)~=false or G.dist(pos(e),at)>2 then return false end
  end
  return true
 end)
 if not ok or not result then removeArena(created);return nil end
 return created
end
local function arenaReady()
 if #arenaProps~=8 then return false end
 for _,e in ipairs(arenaProps)do if not alive(e) or vh.entity_owner(e)~=arenaTag then return false end end
 return true
end
local function restoreArena()
 if session or not cfg.auto then return notice('لا يوجد ملعب تلقائي قابل للاستعادة / No saved auto field')end
 if arenaReady()then return notice('الملعب موجود / Arena already built')end
 local f=field();local p=me()
 if not f or not free() or currentVehicle() or not G.inBounds(f,pos(p) or {x=0,y=0,z=-10000},10) then return notice('ارجع إلى الملعب وانزل من السيارة / Return on foot')end
 clearArena()
 local spawned=installArena(f,p)
 if not spawned then return notice('المكان مشغول، تعذر إعادة القطع / Arena restore failed')end
 arenaProps=spawned;mark(f);preview=true;pcall(dd.show,true);refresh()
 notice('تمت استعادة الملعب و8 قطع حقيقية / Arena restored')
end
local function autoBuild()
 if session or not free()or currentVehicle()then return notice('قف على أرض يابسة مفتوحة وعلى قدميك / Stand in an open area on foot')end
 if cfg.auto and arenaReady()then return notice('ملعبك موجود. اختر إزالة القطع قبل بناء ملعب جديد / Remove existing arena pieces first')end
 local p=me();local at=pos(p);if not at then return end
 clearArena()
 local heading=native('ENTITY::GET_ENTITY_HEADING',p)or 0
 local selected,spawned
 -- Try shorter and longer footprints, eight orientations. Never flatten or
 -- delete ambient assets. Verify dry ground under the corners, goals and grid.
 for _,length in ipairs({30,40,24})do
  local width=math.max(18,cfg.goalWidth+6)
  for i=0,7 do
   local h=heading+i*math.pi/4
   local function point(x,y)
    return {x=at.x+math.sin(h)*(x+6)+math.cos(h)*y,y=at.y+math.cos(h)*(x+6)-math.sin(h)*y,z=at.z}
   end
   local c={blue=ground(point(0,0),p,true),red=ground(point(length,0),p,true),
    corner1=ground(point(0,-width/2),p,true),corner2=ground(point(length,width/2),p,true)}
   local f=G.field(c,cfg.goalWidth)
   if f then
    local clean=true
    for _,x in ipairs({0,length/4,length/2,length*3/4,length})do
     for _,y in ipairs({-width/2,0,width/2})do
      local q=ground(point(x,y),p,true)
      if not q or math.abs(q.z-f.a.z)>1.5 then clean=false;break end
     end
     if not clean then break end
    end
    if clean then spawned=installArena(f,p);if spawned then selected=c;break end end
   end
  end
  if spawned then break end
 end
 if not spawned then return notice('ما لكينا مساحة يابسة فارغة تكفي الملعب؛ جرب ساحة مفتوحة / No clear dry pitch found')end
 local priorCapture,priorAuto,priorBackup=cfg.capture,cfg.auto,cfg.previousCapture
 cfg.capture=selected;cfg.auto=true;cfg.previousCapture=priorAuto and priorBackup or priorCapture
 if not save()then
  removeArena(spawned);cfg.capture=priorCapture;cfg.auto=priorAuto;cfg.previousCapture=priorBackup;return
 end
 arenaProps=spawned;local f=field();mark(f);preview=true;pcall(dd.show,true)
 lastReport='تم بناء ملعب تلقائي: 8 قطع حقيقية / Auto arena built: 8 props'
 log('LIVE AUTO BUILD: eight owned grounded cone posts placed');notice(lastReport);refresh()
end
local function buildAction(fn)
 if buildBusy or session then return notice('أوقف المباراة أولاً / Stop the match first')end
 buildBusy=true
 vh.after(0,function()
  local ok,err=pcall(fn);buildBusy=false
  if not ok then log('Auto build error: '..tostring(err));notice('فشل البناء، لم يتم تغيير الحفظ / Auto build failed')end
 end)
end
local function restorePrevious()
 if session or buildBusy or not cfg.previousCapture then return end
 local old,oldAuto,oldPrev=cfg.capture,cfg.auto,cfg.previousCapture
 cfg.capture=oldPrev;cfg.auto=false;cfg.previousCapture=nil
 if not save()then cfg.capture=old;cfg.auto=oldAuto;cfg.previousCapture=oldPrev;return end
 clearArena();unmark();preview=false;pcall(dd.show,false);refresh()
 notice('تم استرجاع تحديد الملعب السابق / Previous field restored')
end

local function capture(k)
 if session or buildBusy then return notice('Stop match first / أوقف المباراة أولاً')end
 if cfg.auto then return notice('استرجع الملعب السابق قبل التحديد اليدوي / Restore manual field first')end
 if not free()or currentVehicle()then return notice('Stand on dry ground on foot / قف على أرض يابسة')end
 local p=pos(me());if not p then return end
 local old=cfg.capture[k];cfg.capture[k]=p
 if not save()then cfg.capture[k]=old;return end
 lastReport='Location captured / تم حفظ الموقع';notice(lastReport)
 local f=field();if f then mark(f);preview=true;pcall(dd.show,true)end;refresh()
end
local function setting(k,v)
 if buildBusy or (cfg.auto and k=='goalWidth') then notice('احذف القطع واسترجع الملعب السابق لتغيير عرض المرمى / Restore previous field to change goal width');refresh();return end
 if session then notice('Stop match first / أوقف المباراة أولاً');refresh();return end
 local old=cfg[k];cfg[k]=v;if not save()then cfg[k]=old end;refresh()
end
local function model(name)
 local ok,key=pcall(vh.find_model,name);if ok and type(key)=='number'and key~=0 then return key end
end
local function ballModel()
 local key=model(BALL_NAME)
 if key and key~=BALL_KEY then return nil end
 return BALL_KEY -- exact documented key, runtime model readback is mandatory
end
local function applyPhysics(ball)
 for _,args in ipairs({
  {'ENTITY::SET_ENTITY_DYNAMIC',ball,true},
  {'ENTITY::SET_ENTITY_HAS_GRAVITY',ball,true},
  {'ENTITY::SET_ENTITY_COLLISION',ball,true,true,false},
  {'PHYSICS::ACTIVATE_PHYSICS',ball}
 })do local _,ok=native(table.unpack(args));if not ok then return false end end
 return true
end
local function kickoff(s,calibrate)
 if not token(s)then return end
 if s.ball then if not safeDelete(s.ball,'object')then return stop('Could not reset own ball / تعذر إعادة الكرة') end;forget(s.ball);s.ball=nil end
 stopTrips(s)
 local key=ballModel()
 if not key or not vh.spawn_object or not vh.model_key then return stop('Verified football model unavailable / مجسم الكرة غير متاح')end
 local center=G.world(s.f,s.f.L/2,0,1.0)
 if nbool('ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION',center)~=true then return stop('Field collision not loaded / الأرض غير محملة')end
 local ball=vh.spawn_object(key,center)
 if not token(s)then if ball then safeDelete(ball,'object')end;return end
 if not ball then return stop('Game refused football model / تعذر إنشاء الكرة')end
 s.ball=own(ball,'object')
 local ok,actual=pcall(vh.model_key,ball)
 if not ok or actual~=key or not applyPhysics(ball)then return stop('Physics API/model check failed / فشل فحص الفيزياء')end
 s.prev=nil;s.prevWall=nil;s.cachedBall=nil;s.spawnAt=ticks();s.stage=calibrate and 'calibrate' or 'kickoff'
 s.initial=pos(ball);s.fell=false;s.touched=false;s.touchAt=nil;s.contactPos=nil;s.settle=0;s.lastQuiet=nil
 if not s.initial then return stop('Ball position unreadable / موقع الكرة غير مقروء')end
end
local spawningPlayer=false
local function spawnPlayer(f)
 if spawningPlayer then return end
 if session then return notice('Stop match first / أوقف المباراة')end
 if not free()or currentVehicle()then return notice('Exit your car first / انزل من السيارة')end
 if playerCar and alive(playerCar)then return notice('Your practice car already exists / سيارتك موجودة')end
 local p=pos(me());if not p or not G.inBounds(f,p,5)then return notice('Stand inside field / قف داخل الملعب')end
 local q=G.project(f,p)
 local target=G.world(f,math.max(6,math.min(f.L-6,q.x+6)),math.max(f.ymin+3,math.min(f.ymax-3,q.y)),0.4)
 if G.hdist(p,target)<3 or nbool('ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION',target)~=true then return notice('Choose a clear spot / اختر مكاناً خالياً')end
 local key=model(CAR);if not key then return notice('Car model unavailable / السيارة غير متاحة')end
 local version=seq;spawningPlayer=true;local ok,car=pcall(vh.spawn_vehicle,key,target,math.atan(f.uy,f.ux));spawningPlayer=false;if not ok then return notice('Practice car spawn unavailable')end
 if seq~=version or session then if car then safeDelete(car,'vehicle')end;return end
 if not car then return notice('Game refused practice car / تعذر إنشاء السيارة')end
 playerCar=own(car,'vehicle');notice('Enter the practice car / اركب السيارة التدريبية')
end
local function spawnAI(s)
 local carKey,pedKey=model(CAR),model(DRIVER)
 if s.aiCount>0 and (not carKey or not pedKey or type(nav.drive)~='function')then return stop('AI car or driver not supported / فريق الذكاء غير متاح')end
 local teams=s.aiCount==2 and {'blue','red'}or s.aiCount==1 and {cfg.team=='blue'and'red'or'blue'}or{}
 for i,team in ipairs(teams)do
  local x=team=='blue'and s.f.L*0.23 or s.f.L*0.77
  local y=math.min(s.f.ymax-3,math.max(s.f.ymin+3,team=='blue'and-3 or 3))
  local p=G.world(s.f,x,y,0.4)
  if nbool('ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION',p)~=true then return stop('AI ground unavailable / أرض الفريق غير محملة')end
  local car=vh.spawn_vehicle(carKey,p,math.atan(s.f.uy,s.f.ux)+(team=='red'and math.pi or 0))
  if not token(s)then if car then safeDelete(car,'vehicle')end;return end
  if not car then return stop('AI vehicle spawn refused / فشل إنشاء سيارة الفريق')end
  own(car,'vehicle')
  local ped=vh.spawn_ped(pedKey,G.world(s.f,x,y+1,0.5),0)
  if not token(s)then if ped then safeDelete(ped,'ped')end;return end
  if not ped then return stop('AI driver spawn refused / فشل إنشاء السائق')end
  own(ped,'ped')
  local _,ok=native('PED::SET_PED_INTO_VEHICLE',ped,car,-1)
  if not ok then return stop('AI driver could not enter / تعذر دخول السائق')end
  s.ai[#s.ai+1]={car=car,ped=ped,team=team,last=-100000,target=nil,seatDeadline=ticks()+2000}
 end
 if token(s)then kickoff(s,false)end
end
local function start()
 if buildBusy then return notice('البناء جاري / Building')end
 if cfg.auto and not arenaReady() then return notice('استعد قطع الملعب أولاً / Restore arena first')end
 if session then return notice('Match already active / المباراة قائمة')end
 if not free()then return notice('Free roam only / التجوال الحر فقط')end
 local f,why=field();if not f then return notice('Field incomplete / الملعب غير جاهز: '..why)end
 local p=pos(me());if not p or not G.inBounds(f,p,8)then return notice('Go to configured field / اذهب للملعب')end
 if not driverCar()then return notice('Drive a car first / اركب سيارة وقدها')end
 seq=seq+1
 local s={token=seq,f=f,claimed=false,stage='starting',ai={},aiCount=cfg.ai,round=1,rounds=cfg.rounds,length=cfg.length,
 blue=0,red=0,totalBlue=0,totalRed=0,wBlue=0,wRed=0,team=cfg.team,endAt=nil,lastAI=-100000}
 session=s;preview=true;pcall(dd.show,true);mark(f);s.claimed=emit('ibra:arena:active',{id='carball'});if not s.claimed then return stop('Arena bus unavailable / تنسيق الأنشطة غير متاح')end
 notice('Hit the ball gently to verify real physics / المس الكرة بالسيارة لفحص الفيزياء')
 later(function()kickoff(s,true)end);refresh()
end
local function aiTick(s,p)
 if ticks()-s.lastAI<1800 then return end;s.lastAI=ticks()
 local ball=G.project(s.f,p)
 for _,a in ipairs(s.ai)do
  if not alive(a.car)or not alive(a.ped)then return stop('An AI entity disappeared / اختفت سيارة الفريق')end
  if native('VEHICLE::GET_PED_IN_VEHICLE_SEAT',a.car,-1)~=a.ped then
   if ticks()>a.seatDeadline then return stop('AI driver not seated / السائق لم يركب')end
  else
   local c=pos(a.car);if not c then return stop('AI vehicle position unavailable')end
   local q=G.project(s.f,c);local dir=a.team=='blue'and 1 or-1
   local lined=(ball.x-q.x)*dir>1 and math.abs(ball.y-q.y)<3
   local x=ball.x+(lined and dir*3 or-dir*4)
   local target=G.world(s.f,math.max(2,math.min(s.f.L-2,x)),math.max(s.f.ymin+2,math.min(s.f.ymax-2,ball.y)),0)
   if ticks()-a.last>=4000 or not a.target or G.dist(a.target,target)>2.5 then
    if a.trip then pcall(function()a.trip:stop()end)end
    local ok,trip,why=pcall(nav.drive,a.ped,a.car,target,{offroad=true,speed=8,radius=2,timeout_ms=7000,marker=false})
    if not ok or not trip then log('nav.drive refused: '..tostring(why));return stop('AI navigation unsupported / قيادة الفريق غير متاحة')end
    a.trip=trip;a.target=target;a.last=ticks()
   end
  end
 end
end
local function nextRound(s)
 if s.blue>s.red then s.wBlue=s.wBlue+1 elseif s.red>s.blue then s.wRed=s.wRed+1 end
 local summary=string.format('BLUE %d–%d RED | rounds %d–%d',s.totalBlue,s.totalRed,s.wBlue,s.wRed)
 if s.round>=s.rounds then return stop('Final / النتيجة: '..summary)end
 s.round=s.round+1;s.blue=0;s.red=0;s.endAt=nil
 notice('Next round / الجولة التالية: '..s.round);s.stage='building';s.resetAt=nil;stopTrips(s);later(function()kickoff(s,false)end)
end
local function tally(s,team)
 if team=='blue'then s.blue=s.blue+1;s.totalBlue=s.totalBlue+1 else s.red=s.red+1;s.totalRed=s.totalRed+1 end
 notice('GOAL / هدف: '..(team=='blue'and'BLUE / أزرق'or'RED / أحمر'))
 s.stage='reset';s.prev=nil;stopTrips(s);s.resetAt=ticks()+1800;refresh()
end
local function tick()
 local s=session;if not s then return end
 if not free()then return stop('Free roam ended / انتهى التجوال الحر')end
 local p=pos(me());if not p or not G.inBounds(s.f,p,20)then return stop('Player left field / غادرت الملعب')end
 if s.stage=='starting'or s.stage=='building'then return end
 if s.endAt and clock()>=s.endAt then return nextRound(s)end
 if s.stage=='reset'then if not s.resetAt or ticks()>=s.resetAt then s.resetAt=nil;s.stage='building';later(function()kickoff(s,false)end)end;return end
 local ball=s.ball
 if not alive(ball)then return stop('Ball deleted by game / الكرة اختفت')end
 local b=pos(ball);local speed=native('ENTITY::GET_ENTITY_SPEED',ball)
 local static=nbool('ENTITY::IS_ENTITY_STATIC',ball)
 local coll=nbool('ENTITY::HAS_ENTITY_COLLIDED_WITH_ANYTHING',ball)
 local loaded=nbool('ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY',ball)
 if not b or type(speed)~='number'or static==nil or coll==nil or loaded==nil then return stop('Physics readback unsupported / فحص الفيزياء غير مدعوم')end
 if ticks()-s.spawnAt>6000 and not loaded then return stop('Ball collision never loaded / تصادم الكرة لم يتحمل')end
 if s.stage=='calibrate'or s.stage=='kickoff'then
  if s.initial.z-b.z>=0.15 then s.fell=true end
  if s.lastQuiet and G.dist(s.lastQuiet,b)<0.1 and speed<0.6 then s.settle=s.settle+1 else s.settle=0 end
  s.lastQuiet=b
    if s.stage=='calibrate'then
   local car=driverCar();local cp=car and pos(car)
   local touch=car and nbool('ENTITY::IS_ENTITY_TOUCHING_ENTITY',ball,car)
   if car and touch==nil then return stop('Car-ball contact API unavailable / فحص ملامسة السيارة غير مدعوم')end
   if car and cp and touch==true and G.dist(cp,b)<4 then
    if not s.touched then s.contactPos=b;s.touchAt=ticks()end;s.touched=true
   end
   if s.touched and ticks()-s.touchAt<=5000 and G.hdist(s.contactPos,b)>=0.35 and loaded and not static and speed>0.1 then
    s.stage='building';s.physicsVerified=true;notice('Physical car-ball movement verified / تم فحص حركة الكرة الحقيقية')
    later(function()spawnAI(s)end);return
   elseif s.touchAt and ticks()-s.touchAt>5000 then s.touched=false;s.touchAt=nil;s.contactPos=nil end
   if ticks()-s.spawnAt>45000 then return stop('No verified car collision; no score / لم يثبت التصادم، لا نقاط')end
  elseif s.physicsVerified and loaded and s.settle>=2 and G.hdist(b,G.world(s.f,s.f.L/2,0,0))<1.2 and G.project(s.f,b).z>=-0.2 and G.project(s.f,b).z<=2 then
   s.stage='playing';s.prev=b;s.prevWall=ticks()
   if not s.endAt then s.endAt=clock()+s.length*1000 end
   notice('Kickoff / ابدأ المباراة');refresh()
  elseif ticks()-s.spawnAt>10000 then return stop('Ball did not settle for kickoff / الكرة غير جاهزة')end
  if not G.inBounds(s.f,b,3)then return stop('Calibration ball left field / الكرة خارج الملعب أثناء الفحص')end
  return
 end
 if s.stage~='playing'or not s.physicsVerified then return end
 s.cachedBall=b;local now=ticks();local prior=s.prev;local dt=s.prevWall and now-s.prevWall or 0
 s.prev=b;s.prevWall=now
 if prior and loaded and not static and speed>=0.1 and G.continuous(prior,b,dt,speed)then
  local team=G.cross(s.f,prior,b)
  if team then return tally(s,team)end
 end
 if not G.inBounds(s.f,b,0.8)then
  notice('Out of play / خارج الملعب');s.stage='reset';s.resetAt=now+1200;stopTrips(s);return
 end
 aiTick(s,b)
end
local function fieldDraw(f)
 local c={G.world(f,f.xmin,f.ymin,0.1),G.world(f,f.xmax,f.ymin,0.1),G.world(f,f.xmax,f.ymax,0.1),G.world(f,f.xmin,f.ymax,0.1)}
 for i=1,4 do dd.line(c[i],c[i%4+1],0xF1F1F1C0,0.0015)end
 dd.line(G.world(f,f.L/2,f.ymin,0.1),G.world(f,f.L/2,f.ymax,0.1),0xC9A227C0,0.001)
 for _,g in ipairs({{x=0,col=0x239CF5FF,label='BLUE'},{x=f.L,col=0xF54B55FF,label='RED'}})do
  local h=f.goalWidth/2
  local a,b=G.world(f,g.x,-h,0.1),G.world(f,g.x,h,0.1)
  local topA,topB=G.world(f,g.x,-h,2.8),G.world(f,g.x,h,2.8)
  dd.line(a,b,g.col,0.003);dd.line(a,topA,g.col,0.003);dd.line(b,topB,g.col,0.003);dd.line(topA,topB,g.col,0.003)
  dd.text(G.world(f,g.x,0,3.4),g.label,g.col,0.02)
 end
end
local drawFault=false
vh.on_frame(function()
 if drawFault then return end
 local ok,e=pcall(function()
  local s=session;local f=s and s.f or (preview and field())
  if not f then return end
  if cfg.lines then fieldDraw(f)end
  if s then
   if s.ball then local b=s.cachedBall or s.lastQuiet;if b then dd.sphere(b,0.55,0xF5D672FF);dd.text({x=b.x,y=b.y,z=b.z+0.8},'BALL',0xF5D672FF,0.016)end end
   if vh.draw then
    local remain=s.endAt and math.max(0,math.ceil((s.endAt-clock())/1000))or s.length
    vh.draw.rect(0.32,0.03,0.36,0.09,0x151820D9)
    vh.draw.text(string.format('BLUE %d : %d RED | R%d/%d | %02d:%02d',s.blue,s.red,s.round,s.rounds,remain//60,remain%60),0.5,0.047,0.025,0xFFFFFFFF,1)
    vh.draw.text(s.stage=='calibrate'and'PHYSICS TEST / فحص الفيزياء'or s.stage:upper(),0.5,0.082,0.016,0xE8C85AFF,1)
   end
  end
 end)
 if not ok then drawFault=true;log('overlay unavailable: '..tostring(e))end
end)
local function index(v,values)for i,k in ipairs(values)do if k==v then return i end end;return 1 end
refresh=function()
 ROOT:clear();SET:clear()
 local f,why=field()
 ROOT:action('ابنِ ملعب سيارات هنا | Auto build',function()buildAction(autoBuild)end)
 if cfg.auto then
  ROOT:action('استعادة قطع الملعب | Restore arena',function()buildAction(restoreArena)end)
  ROOT:action('إزالة قطع الملعب | Remove arena pieces',function()if not session and not buildBusy then clearArena();unmark();preview=false;pcall(dd.show,false);refresh()end end)
  if cfg.previousCapture then ROOT:action('استرجاع الملعب السابق | Restore previous field',restorePrevious)end
 end
 ROOT:info(f and string.format('Field / الملعب: %.0f m x %.0f m',f.L,f.ymax-f.ymin)or ('Not ready / غير جاهز: '..why))
 ROOT:info(session and ('Round '..session.round..' | '..session.stage)or lastReport)
 ROOT:link('Field and rules / إعداد الملعب والقواعد',SET)
 ROOT:action('Preview field / عرض الملعب',guarded(function()
  local q=field();if not q then return notice('Capture all positions / حدد جميع المواقع')end
  preview=not preview;pcall(dd.show,preview);if preview then mark(q)else unmark()end;refresh()
 end))
 ROOT:action('Spawn practice car / إنشاء سيارة تدريب',guarded(function()local q=field();if q then later(function()spawnPlayer(q)end)else notice('Configure field first')end end))
 ROOT:action('Enter practice car / ركوب سيارة التدريب',guarded(function()
  if not free()or currentVehicle()or not alive(playerCar)or G.dist(pos(me()),pos(playerCar))>8 then return notice('Stand near practice car on foot / قف قرب السيارة')end
  local driver=native('VEHICLE::GET_PED_IN_VEHICLE_SEAT',playerCar,-1)
  if alive(driver)then return notice('Driver seat occupied / المقعد مشغول')end
  local _,ok=native('PED::SET_PED_INTO_VEHICLE',me(),playerCar,-1);if not ok then notice('Enter manually / اركب يدويًا')end
 end))
 ROOT:action('Start match / بدء مباراة',guarded(start));ROOT:action('Stop and clean / إيقاف وتنظيف',guarded(function()stop('Stopped / توقفت')end))
 for _,k in ipairs({{'blue','Blue goal / مرمى الأزرق'},{'red','Red goal / مرمى الأحمر'},{'corner1','Field corner one / زاوية الملعب الأولى'},{'corner2','Opposite corner / الزاوية المقابلة'}})do
  SET:info(k[2]..(cfg.capture[k[1]]and' [saved / محفوظ]'or' [unset / غير محدد]'))
  SET:action('Capture '..k[2],guarded(function()capture(k[1])end))
 end
 for _,r in ipairs({
  {'goalWidth','Goal width / عرض المرمى',{4,6,8,10,12},{'4m','6m','8m','10m','12m'}},
  {'length','Round length / زمن الجولة',{60,120,180,300},{'1m','2m','3m','5m'}},
  {'rounds','Rounds / الجولات',{1,3,5},{'1','3','5'}},
  {'team','Your team / فريقك',{'blue','red'},{'BLUE / أزرق','RED / أحمر'}},
  {'ai','NPC drivers / سائقو الذكاء',{0,1,2},{'Solo / فردي','1v1: one rival / واحد ضد واحد','2v1: 2 NPCs / اثنان ضد واحد'}}
 })do SET:choice(r[2],r[4],index(cfg[r[1]],r[3]),guarded(function(i)if r[3][i]~=nil then setting(r[1],r[3][i])end end))end
 SET:info('Choose a flat empty field; set opposing goals. / اختر أرضاً مستوية وخالية')
 SET:toggle('Field lines / خطوط الملعب',cfg.lines,guarded(function(on)cfg.lines=on==true;save();refresh()end))
 SET:info('2v2 unavailable: requires 3 NPCs. Maximum 2 NPCs; live performance unverified.')
 SET:info('2 ضد 2 غير متاح؛ الحد سائقان آليان. الأداء غير مجرب. 0 للأجهزة الضعيفة')
end
refresh()
vh.every(125,guarded(tick))
vh.on('ibra:carball:open',guarded(function()refresh();ROOT:open()end))
vh.on('ibra:carball:auto',function()refresh();ROOT:open();buildAction(autoBuild)end)
vh.on('ibra:arena:active',guarded(function(_,v)if type(v)=='table'and v.id~='carball'and (session or playerCar) then stop('Other arena started / بدأ نشاط آخر')end end))
vh.on('mission_started',function()if session or playerCar then stop('Mission started / بدأت مهمة')end end)
vh.on('player_died',function()if session or playerCar then stop('Player died / اللاعب مات')end end)
vh.on_unload(function()clearArena();if session or playerCar or #marks>0 then stop('Car Football unloaded / إيقاف المود',true)end end)
vh.log('IBRA CAR FOOTBALL auto build loaded; physical calibration required')
