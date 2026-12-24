local now=0;local at={x=0,y=0,z=0};local currentPed=1;local free=true;local inCar=false;local online=false;local markers={};local nextid=0;local saved={};local events={};local pages={};local issued={};local pending={};local timer,unload;local notices={};local rival,goal;local navState='going';local removeCount=0;local props={};local block=false;local liveLog=false
local function copy(x)if type(x)~='table'then return x end local c={} for k,v in pairs(x)do c[k]=copy(v)end return c end
local function page(n)local p={items={},infoLines={}};pages[n]=p
 function p:clear()self.items={};self.infoLines={}end
 function p:action(l,f)self.items[l]=f end
 function p:toggle(l,b,f)self.items[l]=f end
 function p:choice(l,a,b,f)self.items[l]=f end
 function p:link(l,o)self.items[l]=o end
 function p:info(s)self.infoLines[#self.infoLines+1]=s end
 function p:open()self.opened=true end
 return p
end
vh={page=page,game_time=function()return now end,
 store={get=function(k,d)return copy(saved[k] or d)end,set=function(k,v)saved[k]=copy(v)end},
 native=function(n,...)
  local a={...}
  if n=='ENTITY::GET_ENTITY_HEADING'then return 0 end
  if n=='MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD'then a[2].f=a[1].z-12;a[3].v={x=0,y=0,z=1};return true end
  if n=='MISC::IS_POSITION_OCCUPIED'then return block end
  if n=='OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY'then return true end
  if n=='ENTITY::SET_ENTITY_HEADING'or n=='ENTITY::FREEZE_ENTITY_POSITION'then return end
  if n=='PLAYER::PLAYER_PED_ID'then return currentPed end
  if n=='PLAYER::IS_PLAYER_ONLINE'then return online end
  if n=='ENTITY::DOES_ENTITY_EXIST'then return true end
  if n=='ENTITY::IS_ENTITY_DEAD'or n=='ENTITY::IS_ENTITY_IN_WATER'then return false end
  if n=='PED::IS_PED_IN_ANY_VEHICLE'then return inCar end
  if n=='ENTITY::GET_ENTITY_COORDS'then return type(a[1])=='table'and copy(a[1].at)or copy(at)end
  error('Unexpected native: '..n)
 end,
 buffer=function()return {f=0,v={x=0,y=0,z=0},f32=function(self)return self.f end,vector=function(self)return self.v end}end,
 find_model=function(n)return n,'object'end,
 spawn_object=function(n,q)local o={model=n,at=copy(q)};props[#props+1]=o;return o end,
 entity_owner=function(o,tag)if tag then o.tag=tag;return true end;return o.tag end,
 delete_entity=function(o)o.deleted=true;return true end,
 flow_state=function()return {busy=not free,ticking=free} end,
 marker_add=function(p,s)nextid=nextid+1;markers[nextid]=copy(p);return nextid end,
 marker_remove=function(i)markers[i]=nil end,
 marker_colour=function()end,
 every=function(ms,f)assert(ms==150);timer=f end,
 after=function(ms,f)pending[#pending+1]=f end,
 on=function(n,f)events[n]=f end,
 emit=function(n,v)issued[#issued+1]={n,copy(v)}end,
 on_unload=function(f)unload=f end,
 notify=function(s)notices[#notices+1]=s end,
 log=function(s)if s:find('IBRA PARKOUR LIVE:',1,true)then liveLog=true else error(s)end end
}
package.preload.npc=function()return {spawn=function(model,pos,opts)
 rival={ped=12,position=copy(pos)}
 function rival:alive()return true end
 function rival:pos()return copy(self.position)end
 function rival:remove()removeCount=removeCount+1 end
 return rival
end}end
package.preload.nav=function()return {pavement=function(p,r)return copy(p)end,walk=function(p,q,opts)
 assert(opts.run and p==12);goal=copy(q);navState='going'
 return {state=function()return navState end,stop=function()navState='stopped'end}
end}end
local R='IBRA PARKOUR | باركور إبرا';local E='Track editor | تصميم المسار'
local function press(p,s,...)local f=pages[p].items[s];assert(type(f)=='function',s);return f(...)end
local function pos(x,z)at={x=x,y=0,z=z or 0}end
local function frame(ms)now=now+(ms or 1000);timer()end
local function savePoint(x,z)pos(x,z);press(E,'Add current player position / أضف موقع اللاعب الحالي')end
local function start()press(R,'Start / ابدأ')end
local function slot()return saved.parkour_v1.tracks[1]end
local function mode(i)press(R,'Mode / النمط',i)end
local function go(x,z)pos(x,z);frame()end
local function countMarkers()local n=0;for _ in pairs(markers)do n=n+1 end;return n end
dofile('scripts/ibra-parkour/main.lua')
events['ibra:parkour:open']();assert(pages[R].opened)
savePoint(0);savePoint(1);assert(#slot().points==1);savePoint(10);savePoint(20)
assert(#slot().points==3)
pos(0);online=true;start();assert(countMarkers()==0);online=false
start();assert(issued[#issued][1]=='ibra:arena:active');frame();go(20);assert(#slot().results.sprint==0)
-- A missed checkpoint is not credited. Return and finish in order.
go(10);go(20);assert(#slot().results.sprint==1 and slot().results.sprint[1]==3000);assert(countMarkers()==0 and issued[#issued][1]=='ibra:arena:ended')
-- Circuit must cross finish and return to start twice.
mode(2);pos(0);start();frame();go(10);go(20);go(10);go(0);go(10);go(20);assert(#slot().results.circuit==0);go(10);go(0);assert(#slot().results.circuit==1)
-- Skills route requires a real altitude change.
mode(3);pos(0);start();assert(countMarkers()==0)
press(E,'Undo last point / حذف آخر نقطة');savePoint(20,4);pos(0);start();frame();go(10);go(20,0);assert(#slot().results.skills==0);go(20,4);assert(#slot().results.skills==1)
-- Vehicle and other arenas cancel without saving bogus results.
mode(1);pos(0);start();frame();inCar=true;frame();inCar=false;assert(countMarkers()==0)
start();frame();events['ibra:arena:active'](nil,{id='other'});assert(countMarkers()==0)
start();frame();go(2000);assert(countMarkers()==0)
-- NPC must really arrive, not just report arrived.
pos(0);press(R,'Optional NPC rival (sprint/circuit) / منافس اختياري',true);start();pending[#pending]();frame();assert(rival)
navState='arrived';frame();assert(removeCount==1)
frame();go(10);go(20,4);assert(#slot().results.sprint==1)
-- A rival that actually reaches every checkpoint competes fairly.
pos(0);start();pending[#pending]();rival.position=copy(goal);navState='arrived';frame();frame()
rival.position=copy(goal);navState='arrived';go(10);rival.position=copy(goal);navState='arrived';frame();go(20,4)
assert(#slot().results.sprint==2);assert(removeCount==2);assert(countMarkers()==0)
-- State reload through real entrypoint retains bests.
dofile('scripts/ibra-parkour/main.lua');assert(#slot().results.sprint==2);events['ibra:parkour:open']();assert(pages[R].opened)
pos(0);start();unload();assert(countMarkers()==0)
print('IBRA PARKOUR mock: checkpoints, 3D altitude, circuit, rival failures/arrivals, cancel, reload pass')

-- Real course auto-build is transactional; old route and times are retained.
dofile('scripts/ibra-parkour/main.lua')
pos(100);block=true;press(R,'بناء ساحة باركور تلقائياً هنا | Auto build');pending[#pending]();assert(#saved.parkour_v1.tracks[2].points==0)
block=false;events['ibra:parkour:auto']();assert(pages[R].opened);pending[#pending]();local a=saved.parkour_v1.tracks[2];assert(#a.points==4 and #a.props==3 and liveLog);assert(#slot().results.sprint==2,'old route retained')
local n=0;for _,o in ipairs(props)do if not o.deleted then n=n+1 end end;assert(n==3,'three physically spawned obstacle entities')
unload();for _,o in ipairs(props)do assert(o.deleted,'own props cleaned')end
print('PASS: one-button parkour construction, three grounded props, existing track preserved.')
