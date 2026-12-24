-- Offline stand-in for the documented ViceHook 0.31 API. Run from repo root.
local script='scripts/ibra-racing/main.lua'
local function cp(t)if type(t)~='table'then return t end;local o={};for k,v in pairs(t)do o[k]=cp(v)end;return o end
local function point(x,y,z)return{x=x,y=y or 0,z=z or 0}end
local now,seq=0,10
local entities={[1]={pos=point(0)},[2]={pos=point(0),driver=1},[99]={pos=point(0),owner='Other mod'}}
local playerCar,online,busy=2,false,false
local pages,events,timers,marks,notices,drives,emits={}, {}, {}, {}, {}, {}, {}
local saved={}
local spawnCars,spawnPeds=0,0
local blocked=false;local badLanding=false;local noRoad=false;local checkingIgnore=false;local coneCount=0
local function nextid()repeat seq=seq+1 until not entities[seq];return seq end
local function page(title)
 local p={title=title,rows={}}
 function p:clear()self.rows={}end
 function p:action(name,fn)self.rows[name]={fn=fn}end
 function p:choice(name,options,i,fn)self.rows[name]={fn=fn,choice=i}end
 function p:info(name)self.rows[name]={info=true}end
 function p:link(name,other)self.rows[name]={page=other}end
 function p:open()self.opened=true end
 pages[title]=p;return p
end
vh={
 page=page,notify=function(s)notices[#notices+1]=s end,log=function()end,
 native=function(n,...)
  local a,b,c=...
  if n=='PLAYER::IS_PLAYER_ONLINE'then return online end
  if n=='PLAYER::PLAYER_PED_ID'then return 1 end
  if n=='ENTITY::DOES_ENTITY_EXIST'then return entities[a]~=nil end
  if n=='ENTITY::IS_ENTITY_DEAD'then return false end
  if n=='ENTITY::IS_ENTITY_IN_WATER'then return false end
  if n=='ENTITY::GET_ENTITY_HEADING'then return 0 end
  if n=='MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD'then b.height=0;c.normal={z=1};return true end
  if n=='MISC::IS_POSITION_OCCUPIED'then return blocked or (checkingIgnore and b==2.2 and select(8,...)~=2) end
  if n=='OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY'then if badLanding then return false end;entities[a].pos.z=0;return true end
  if n=='ENTITY::FREEZE_ENTITY_POSITION'then return end
  if n=='ENTITY::GET_ENTITY_COORDS'then return cp(entities[a]and entities[a].pos)end
  if n=='PED::GET_VEHICLE_PED_IS_USING'then return a==1 and playerCar or nil end
  if n=='VEHICLE::GET_PED_IN_VEHICLE_SEAT'then return entities[a]and entities[a].driver end
  if n=='PED::SET_PED_INTO_VEHICLE'then assert(c==-1);entities[b].driver=a;return end
  error('Unexpected native '..n)
 end,
 flow_state=function()return{busy=busy,ticking=not busy}end,
 game_time=function()return now end,
 store={get=function(k,d)return cp(saved[k]or d)end,set=function(k,v)saved[k]=cp(v)end},
 marker_add=function(p,style)assert(style=='objective');local i=nextid();marks[i]=cp(p);return i end,
 marker_remove=function(i)marks[i]=nil end,marker_name=function()end,marker_colour=function()end,
 text_label=function()return true end,text_label_clear=function()end,
 buffer=function()return{f32=function(self)return self.height end,vector=function(self)return self.normal end}end,
 find_model=function(n)return n,n:match('^prop_am_')and'object'or nil end,
 spawn_object=function(k,p)local id=nextid();entities[id]={pos=cp(p),type=k};coneCount=coneCount+1;return id end,
 spawn_vehicle=function(k,p,h)local id=nextid();entities[id]={pos=cp(p),type='car'};spawnCars=spawnCars+1;return id end,
 spawn_ped=function(k,p,h)local id=nextid();entities[id]={pos=cp(p),type='ped'};spawnPeds=spawnPeds+1;return id end,
 entity_owner=function(e,o)if not entities[e]then return nil end;if o~=nil then entities[e].owner=o;return true end;return entities[e].owner end,
 delete_entity=function(e)assert(e~=1 and e~=2 and e~=99,'deleted foreign entity');entities[e]=nil end,
 every=function(ms,fn)local i=nextid();timers[i]={period=ms,at=now+ms,fn=fn};return i end,
 after=function(ms,fn)local i=nextid();timers[i]={at=now+ms,fn=fn};return i end,
 cancel=function(i)timers[i]=nil end,wait=function()end,
 emit=function(n,v)emits[#emits+1]={n=n,v=cp(v)}end,
 on=function(n,fn)events[n]=fn end,on_unload=function(fn)events.unload=fn end,
}
package.preload.nav=function()
 return{
 road=function(p,max)assert(max==6);if noRoad then return nil end;return{pos=cp(p),heading=0}end,
 drive=function(p,c,target,opts)
  assert(entities[p]and entities[c]and entities[c].driver==p)
  local trip={ped=p,car=c,target=cp(target),opts=opts}
  function trip:stop()self.stopped=true end
  drives[#drives+1]=trip;return trip
 end}
end
package.preload.hudkit=function()return{label=function()return{set=function()end,remove=function()end}end}end
local function advance(dt)
 now=now+dt
 local todo={};for i,t in pairs(timers)do if t.at<=now then todo[#todo+1]=i end end
 table.sort(todo)
 for _,i in ipairs(todo)do local t=timers[i];if t then if t.period then t.at=now+t.period else timers[i]=nil end;t.fn()end end
end
local function move(x,y,z)entities[1].pos=point(x,y,z);entities[2].pos=point(x,y,z)end
local function row(p,prefix)
 local r
 for k,v in pairs(pages[p].rows)do if k:sub(1,#prefix)==prefix then assert(not r,'ambiguous '..prefix);r=v end end
 assert(r,'missing '..prefix);return r
end
local R='IBRA RACING | سباقات إبرا'
local E='Route / تحديد مسار السباق'
local B='Leaderboard / أفضل الأوقات'
local function act(pageName,prefix,...)row(pageName,prefix).fn(...)end
local function event(n,v)assert(events[n],n);events[n](n,v)end
local function complete(trip,status,pointOverride)
 assert(trip and trip.opts and not trip.stopped)
 if status=='arrived'then entities[trip.car].pos=pointOverride or cp(trip.target)end
 trip.opts.on_end(trip,status,status=='arrived'and nil or 'stuck');advance(1)
end
local function countOwned()
 local n=0;for i,e in pairs(entities)do if e.owner=='IBRA RACING entities'then n=n+1 end end;return n
end
dofile(script)
event('ibra:racing:open');assert(pages[R].opened)
-- Define a genuine route by visiting its points.
move(0);act(E,'Set start')
move(60);act(E,'Add checkpoint')
move(120);act(E,'Set finish')
assert(#saved.racing_v1.tracks[1].cp==1)
-- Too far, incorrect seat and online mode do not spawn or fake payment.
act(R,'Join race');advance(10);assert(spawnCars==0)
move(0);playerCar=nil;act(R,'Join race');advance(10);assert(spawnCars==0)
playerCar=2;online=true;act(R,'Join race');advance(10);assert(spawnCars==0);online=false
act(R,'Join race');advance(10);assert(spawnCars==1 and spawnPeds==1 and countOwned()==2)
assert(emits[#emits].n=='ibra:arena:active')
advance(3000);assert(#drives==1 and drives[1].opts.offroad==false and drives[1].opts.timeout_ms==45000)
-- NPC moves to checkpoint; next task is the finish, not a synthetic time.
complete(drives[1],'arrived');assert(#drives==2 and drives[2].target.x==120)
move(60);advance(1000);assert(#saved.racing_v1.scores==0)
move(120);advance(1000);assert(#saved.racing_v1.scores==1 and saved.racing_v1.scores[1].name=='Player')
complete(drives[2],'arrived');advance(200);assert(#saved.racing_v1.scores==2)
assert(countOwned()==0 and entities[99] and next(marks)==nil)
assert(emits[#emits].n=='ibra:arena:ended')
-- Stand-in reload reads persisted route and timed leaderboard.
pages={};events={};timers={};dofile(script);assert(saved.racing_v1.tracks[1].finish.x==120)
assert(row(B,'1. ' ).info==true)
-- Circuit finish must be near start, then route runs twice.
act(R,'Mode',2)
move(0);act(E,'Set start');move(60);act(E,'Add checkpoint');move(60,60);act(E,'Set finish')
move(0);local before=spawnCars;act(R,'Join race');advance(10);assert(spawnCars==before)
move(0);act(E,'Set finish');move(0);act(R,'Join race');advance(10);advance(3000)
local first=#drives;assert(drives[first].target.x==60)
complete(drives[first],'arrived');assert(drives[first+1].target.x==0)
complete(drives[first+1],'arrived');assert(drives[first+2].target.x==60)
complete(drives[first+2],'arrived');assert(drives[first+3].target.x==0)
event('ibra:arena:active',{id='boxing'});assert(countOwned()==0)
-- Slalom requires three gates and honors offroad options; two rivals maximum.
act(R,'Mode',3);act(R,'NPC opponents',2)
move(0);act(E,'Set start');move(30,10);act(E,'Add checkpoint');move(60);act(E,'Set finish')
move(0);before=spawnCars;act(R,'Join race');advance(10);assert(spawnCars==before)
move(50,-10);act(E,'Add checkpoint');move(80,10);act(E,'Add checkpoint');move(120);act(E,'Set finish');move(0)
act(R,'Join race');advance(10);assert(spawnCars-before<=2 and countOwned()<=4);advance(3000)
assert(drives[#drives].opts.offroad==true and drives[#drives].opts.radius==5)
-- Failure should not silently fabricate an arrival.
complete(drives[#drives],'gave_up')
event('mission_started');assert(countOwned()==0 and entities[99])
-- Player enters grid but leaves seat before GO, safely aborts.
move(0);act(R,'Join race');advance(10);playerCar=nil;advance(100);assert(countOwned()==0);playerCar=2
-- Reload must remove only owned entities and not mutate the game save.
move(0);act(R,'Join race');advance(10);event('unload');assert(countOwned()==0 and entities[1]and entities[2]and entities[99])
print('PASS: routing/menu/persistence, sprint/circuit/slalom, actual nav.drive entrypoint, ownership cleanup, shared-arena/mission/offline guards and timed leaderboard')

-- Hub action builds each mode's own arena and preserves manual routes.
pages={};events={};timers={};dofile(script)
local old=cp(saved.racing_v1.tracks)
local oldScores=#saved.racing_v1.scores
local function autoCount()local n=0;for _,e in pairs(entities)do if e.owner=='IBRA Racing arena'then n=n+1 end end;return n end
for mode=1,3 do
 act(R,'Mode',mode);move(0,0);event('ibra:racing:auto');advance(10)
 local area=saved.racing_v1.autoTracks[mode][1]
 assert(area and area.auto and #area.cones==0 and #area.raceway>=7 and #area.raceway<=20 and autoCount()==#area.raceway,'mode '..mode..': raceway not installed')
 local walls,markers=0,0
 for _,q in ipairs(area.raceway)do
  if q.wall then assert(q.model=='prop_am_fencetech_raceway_01_4m'or q.model=='prop_am_racing_barrier_01a');walls=walls+1
  else assert(q.model=='prop_am_racing_marker_01a'or q.model=='prop_am_racing_drag_light_01a');markers=markers+1 end
 end
 assert(walls>=6 and markers>=1 and not area.offroad)
 assert(#area.cp>=(mode==3 and 3 or 1))
 assert(saved.racing_v1.tracks[mode].revision==old[mode].revision and #saved.racing_v1.scores==oldScores)
 if mode==2 then assert(area.start.x==area.finish.x and area.start.y==area.finish.y)end
end
act(R,'Mode',1);move(100,100);blocked=true;event('ibra:racing:auto');advance(10)
assert(#saved.racing_v1.autoTracks[1]==1 and autoCount()==0)
blocked=false;noRoad=true;event('ibra:racing:auto');advance(10)
assert(#saved.racing_v1.autoTracks[1]==1 and autoCount()==0)
noRoad=false;badLanding=true;event('ibra:racing:auto');advance(10)
assert(#saved.racing_v1.autoTracks[1]==1 and autoCount()==0)
badLanding=false;event('ibra:racing:auto');advance(10);assert(#saved.racing_v1.autoTracks[1]==2)
event('unload');assert(autoCount()==0 and entities[99])
pages={};events={};timers={};dofile(script)
assert(row(R,'بناء حلبة').fn and row(R,'الحلبات المحفوظة').choice==3)
local newest=saved.racing_v1.autoTracks[1][2];move(newest.start.x,newest.start.y);checkingIgnore=true
act(R,'إظهار الحلبة');advance(10);assert(autoCount()==#newest.raceway,'own driver car must not block restore')
checkingIgnore=false;event('unload')
-- Old cone arena survives the new version and its original restore action still works.
local original=cp(saved.racing_v1.autoTracks[1][1])
original.raceway=nil;original.cones={point(4,8),point(4,38),point(4,68),point(4,98)};original.revision=50000003
saved.racing_v1.autoTracks[1][3]=original;saved.racing_v1.autoSelected[1]=3
pages={};events={};timers={};dofile(script);move(0,0)
act(R,'إظهار الحلبة');advance(10);assert(autoCount()==4)
event('unload');assert(autoCount()==0)
print('PASS: hub automatic real road-only raceway sections and signs, no-road and failed-placement rollback, legacy cone restore, independent saves and reload')
