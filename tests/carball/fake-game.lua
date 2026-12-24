-- Offline Lua5.4 simulation: exact coordinates supplied by fake game; no live proof.
local root='scripts/ibra-carball/'
package.path=root..'?.lua;'..package.path
local G=require('geometry')
local f=assert(G.field({blue={x=0,y=0,z=0},red={x=40,y=0,z=0},corner1={x=0,y=-10,z=0},corner2={x=40,y=10,z=0}},6))
assert(G.cross(f,{x=39,y=0,z=1},{x=41,y=0,z=1})=='blue')
assert(G.cross(f,{x=1,y=0,z=1},{x=-1,y=0,z=1})=='red')
assert(not G.cross(f,{x=39,y=5,z=1},{x=41,y=5,z=1}))
assert(not G.cross(f,{x=39,y=0,z=4},{x=41,y=0,z=4}))
assert(not G.cross(f,{x=41,y=0,z=1},{x=42,y=0,z=1}))
assert(not G.continuous({x=0,y=0,z=0},{x=100,y=0,z=0},125,12))
assert(not G.continuous({x=0,y=0,z=0},{x=2,y=0,z=0},2000,12))
assert(not G.field({blue={x=0,y=0,z=0},red={x=5,y=0,z=0},corner1={x=0,y=-10,z=0},corner2={x=40,y=10,z=0}},6))
local rotated=assert(G.field({blue={x=5,y=5,z=0},red={x=5,y=45,z=0},corner1={x=15,y=5,z=0},corner2={x=-5,y=45,z=0}},6))
assert(G.cross(rotated,{x=5,y=44,z=1},{x=5,y=46,z=1})=='blue')

local now=0;local pages={};local events={};local later={};local timer,frame,unload;local notices={};local emits={};local store={}
local blocked=false;local wet=false;local rayFails=false;local wallLength=7;local rayResults={};local rayId=0;local failPropAt=nil;local propCount=0;local deleted={};local spawned={};local navCalls={};local nextId=0;local physics=true;local free=true;local badBall=false
local player={alive=true,kind='ped',p={x=20,y=0,z=0}}
local existingCar={alive=true,kind='vehicle',p={x=20,y=0,z=0},driver=player,model=99};local playerVehicle=nil
local function cp(v)if type(v)~='table'then return v end;local o={};for k,w in pairs(v)do o[k]=cp(w)end;return o end
local function make(kind,key,p)
 nextId=nextId+1;local e={id=nextId,kind=kind,model=key,p=cp(p),alive=true,speed=0,static=false,collision=true,touch=false};spawned[#spawned+1]=e;return e
end
local function page(n)local p={items={},opened=false};function p:clear()self.items={}end;function p:info()end;function p:link()end;function p:action(k,fn)self.items[k]=fn end;function p:choice(k,o,i,fn)self.items[k]=fn end;function p:toggle(k,b,fn)self.items[k]=fn end;function p:open()self.opened=true end;pages[n]=p;return p end
local key=0xFB0A92EFEEE70262
vh={
 page=page,store={get=function(k,d)return cp(store[k]or d)end,set=function(k,v)store[k]=cp(v)end},
 notify=function(s)notices[#notices+1]=s end,log=function(s)if s:find('Enclosure build rejected',1,true)or s:find('Auto build error',1,true)then print(s)end end,flow_state=function()return {busy=not free,ticking=free}end,
 game_time=function()return now end,ticks=function()return now end,after=function(_,fn)later[#later+1]=fn end,
 every=function(ms,fn)assert(ms==125);timer=fn end,on=function(k,fn)events[k]=fn end,on_frame=function(fn)frame=fn end,
 on_unload=function(fn)unload=fn end,emit=function(k,v)emits[#emits+1]={k,v.id};return true end,
 wait=function()end,
 buffer=function()local b={};function b:f32()return self.height or 0 end;function b:vector()return self.v or {x=0,y=0,z=1}end;function b:i32()return self.hit or 0 end;function b:entity()return self.e end;return b end,
 entity_owner=function(e,tag)if tag then e.tag=tag;return true end;return e.tag end,
 find_model=function(n)if n=='prop_am_fence_wire_tennis_01a'then return 98,'object' elseif n=='prop_am_football_01a'then return key,'object'elseif n=='banshee'then return 99,'vehicle'elseif n:find('genpop')then return 100,'ped'end end,
 model_key=function(e)return e.model end,spawn_object=function(k,p)if k==98 then propCount=propCount+1;if failPropAt and propCount>=failPropAt then return nil end end;if badBall then return nil end;return make('object',k,p)end,
 spawn_vehicle=function(k,p)return make('vehicle',k,p)end,spawn_ped=function(k,p)return make('ped',k,p)end,
 delete_entity=function(e)assert(e~=player and e~=existingCar);e.alive=false;deleted[#deleted+1]=e;return true end,
 marker_add=function()nextId=nextId+1;return nextId end,marker_remove=function()return true end,
 text_label=function()return true end,marker_name=function()return true end,marker_colour=function()return true end,
 draw={rect=function()end,text=function()end},
 native=function(n,e,a,...)
  if n=='ENTITY::GET_ENTITY_HEADING'then return 0 end
  if n=='ENTITY::SET_ENTITY_HEADING'then e.heading=a;return end
  if n=='ENTITY::GET_ENTITY_MODEL'then return e.model end
  -- Zero-dimension Darner fallback: real rays are required, not model bounds.
  if n=='MISC::GET_MODEL_DIMENSIONS'then local hi=(...);a.v={x=0,y=0,z=0};hi.v={x=0,y=0,z=0};return end
  if n=='ENTITY::GET_ENTITY_COLLISION_DISABLED'then return false end
  if n=='SHAPETEST::START_SHAPE_TEST_LOS_PROBE'then
   rayId=rayId+1;local best,closest,point=nil,math.huge,nil
   if not rayFails then
    for _,o in ipairs(spawned)do
     if o.alive and o.model==98 and o.heading and e.z>.2 and e.z<2.6 then
      local ux,uy=math.sin(o.heading),math.cos(o.heading);local vx,vy=-uy,ux
      local u0=(e.x-o.p.x)*ux+(e.y-o.p.y)*uy;local v0=(e.x-o.p.x)*vx+(e.y-o.p.y)*vy
      local u1=(a.x-o.p.x)*ux+(a.y-o.p.y)*uy;local v1=(a.x-o.p.x)*vx+(a.y-o.p.y)*vy
      if math.abs(v1-v0)>.01 then
       local tt=-v0/(v1-v0)
       if tt>=0 and tt<=1 and math.abs(u0+(u1-u0)*tt)<=wallLength/2 and tt<closest then
        closest=tt;best=o;point={x=e.x+(a.x-e.x)*tt,y=e.y+(a.y-e.y)*tt,z=e.z}
       end
      end
     end
    end
   end
   rayResults[rayId]={entity=best,point=point};return rayId
  end
  if n=='SHAPETEST::GET_SHAPE_TEST_RESULT'then
   local impact,normal,found=...;local r=rayResults[e];assert(r);a.hit=r.entity and 1 or 0;impact.v=r.point;found.e=r.entity;return 2
  end
  if n=='MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD'then a.height=0;return true end
  if n=='WATER::GET_WATER_HEIGHT_NO_WAVES'then a.height=1;return wet end
  if n=='MISC::IS_POSITION_OCCUPIED'then return blocked end
  if n=='OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY'then return true end
  if n=='ENTITY::FREEZE_ENTITY_POSITION'then return end
  if n=='PLAYER::PLAYER_PED_ID'then return player end
  if n=='PED::GET_VEHICLE_PED_IS_USING'then return playerVehicle end
  if n=='VEHICLE::GET_PED_IN_VEHICLE_SEAT'then return e.driver end
  if n=='PED::SET_PED_INTO_VEHICLE'then a.driver=e;if e==player then playerVehicle=a end;return end
  if n=='ENTITY::DOES_ENTITY_EXIST'then return e and e.alive==true or false end
  if n=='ENTITY::IS_ENTITY_DEAD'or n=='ENTITY::IS_ENTITY_IN_WATER'then return false end
  if n=='ENTITY::GET_ENTITY_COORDS'then return cp(e.p)end
  if n=='ENTITY::GET_ENTITY_SPEED'then if not physics then error('unsupported')end;return e.speed end
  if n=='ENTITY::IS_ENTITY_STATIC'then return e.static end
  if n=='ENTITY::HAS_ENTITY_COLLIDED_WITH_ANYTHING'then return e.collision end
  if n=='ENTITY::IS_ENTITY_TOUCHING_ENTITY'then return e.touch==true end
  if n=='ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY'or n=='ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION'then return true end
  if n=='ENTITY::SET_ENTITY_DYNAMIC'or n=='ENTITY::SET_ENTITY_HAS_GRAVITY'or n=='ENTITY::SET_ENTITY_COLLISION'or n=='PHYSICS::ACTIVATE_PHYSICS'then return end
  error('unexpected native '..n)
 end
}
package.preload.debugdraw=function()return{show=function()end,line=function()end,sphere=function()end,text=function()end}end
package.preload.nav=function()return{drive=function(p,c,target,opts)assert(c.driver==p and opts.offroad==true and opts.speed<=8);navCalls[#navCalls+1]=cp(target);return{stop=function()return true end}end}end
assert(loadfile(root..'main.lua'))()
local P='IBRA CAR FOOTBALL | كرة القدم بالسيارات';local S='Car Football settings / إعدادات'
local function press(p,k,...)local fn=pages[p].items[k];assert(fn,k);fn(...)end
local function advance(ms)
 now=now+ms;local list=later;later={};for _,fn in ipairs(list)do fn()end;timer();frame()
end
local function ball()for i=#spawned,1,-1 do if spawned[i].alive and spawned[i].kind=='object'then return spawned[i]end end end
local function place(e,x,y,z,speed,touch)e.p={x=x,y=y,z=z};e.speed=speed or 0;e.touch=touch or false end
local function goalCount()local n=0;for _,s in ipairs(notices)do if s:find('GOAL / هدف',1,true)then n=n+1 end end;return n end
local function numOwned(kind)local n=0;for _,e in ipairs(spawned)do if e.alive and e.kind==kind then n=n+1 end end;return n end
events['ibra:carball:open']();assert(pages[P].opened)
press(P,'Start match / بدء مباراة');assert(not ball())
player.p={x=0,y=0,z=0};press(S,'Capture Blue goal / مرمى الأزرق')
player.p={x=40,y=0,z=0};press(S,'Capture Red goal / مرمى الأحمر')
player.p={x=0,y=-10,z=0};press(S,'Capture Field corner one / زاوية الملعب الأولى')
player.p={x=40,y=10,z=0};press(S,'Capture Opposite corner / الزاوية المقابلة')
assert(store.ibra_carball_v1.capture.red.x==40)
press(S,'Round length / زمن الجولة',1);press(S,'Rounds / الجولات',1)
player.p={x=20,y=0,z=0};playerVehicle=existingCar
press(P,'Start match / بدء مباراة');advance(125);local b=assert(ball())
assert(emits[#emits][1]=='ibra:arena:active'and emits[#emits][2]=='carball')
-- Ball movement without touching player vehicle must not pass calibration or score.
place(b,20,0,0.1,0,false);advance(125)
place(b,22,0,0.1,4,false);advance(125);assert(goalCount()==0)
-- Actual collision sample followed by movement: verifies calibration.
place(b,20,0,0.1,1,true);advance(125)
place(b,20.6,0,0.1,3,false);advance(125)
advance(125);local first=assert(ball());assert(first~=b and not b.alive)
place(first,20,0,0.1,0,false);advance(125);advance(125);advance(125);advance(125)
-- No goal by teleport or high crossing; then a real outward crossing.
place(first,39,0,0.1,6,false);advance(125) -- discontinuous within field: no score
place(first,40.4,0,0.1,10,false);advance(125);assert(goalCount()==1)
advance(125);assert(goalCount()==1) -- no repeat while outside
advance(2000);advance(125);local b2=assert(ball());assert(b2~=first)
place(b2,20,0,0.1,0,false);advance(125);advance(125);advance(125);advance(125)
place(b2,39,7,0.1,5,false);advance(125);place(b2,41,7,0.1,9,false);advance(125);assert(goalCount()==1)
events['ibra:arena:active'](nil,{id='basketball'})
assert(not ball() and existingCar.alive and emits[#emits][1]=='ibra:arena:ended')
-- AI is optional and at most two. No score after unsupported collision API.
press(S,'NPC drivers / سائقو الذكاء',3)
press(P,'Start match / بدء مباراة');advance(125);b=assert(ball())
place(b,20,0,0.1,1,true);advance(125);place(b,20.5,0,0.1,3,false);advance(125)
advance(125);assert(numOwned('ped')==2 and numOwned('vehicle')==2)
b=assert(ball());place(b,20,0,0.1,0,false);advance(125);advance(125);advance(125);advance(125);advance(1900);assert(#navCalls>0)
physics=false;advance(125);assert(not ball()and numOwned('ped')==0 and numOwned('vehicle')==0 and existingCar.alive)
physics=true;badBall=true;press(P,'Start match / بدء مباراة');advance(125);assert(not ball());badBall=false
-- No-contact timeout must never score.
press(S,'NPC drivers / سائقو الذكاء',1);press(P,'Start match / بدء مباراة');advance(125);b=assert(ball());place(b,20,0,0.1,0,false);advance(46000);assert(not ball()and goalCount()==1)
-- Safe shutdown in mission or reload only deletes mod-owned entities.
press(P,'Start match / بدء مباراة');advance(125);assert(ball());events['mission_started']();assert(not ball()and existingCar.alive)
press(P,'Start match / بدء مباراة');advance(125);assert(ball());unload();assert(not ball()and existingCar.alive)
print('PASS: actual segment crossing, no synthetic/duplicate/outside/high goals; collision calibration, AI cap/nav, missing physics/model fail-closed, stored field, shared arena, mission/reload ownership cleanup')
-- Time selection and actual round final from timer; no score on discontinuous crossing.
press(S,'Round length / زمن الجولة',1);press(S,'Rounds / الجولات',1)
press(P,'Start match / بدء مباراة');advance(125);b=assert(ball());place(b,20,0,0.1,1,true);advance(125);place(b,20.6,0,0.1,3,false);advance(125);advance(125);b=assert(ball())
place(b,20,0,0.1,0,false);advance(125);advance(125);advance(125);advance(125)
place(b,41,0,0.1,1,false);advance(125);assert(goalCount()==1,'teleport crossing must not score')
advance(2000);advance(125);b=assert(ball());place(b,20,0,0.1,0,false);advance(125);advance(125);advance(125);advance(125)
advance(61000);assert(not ball());local final=false;for _,n in ipairs(notices)do if n:find('Final / النتيجة',1,true)then final=true end end;assert(final,'time limit must end final round')
print('PASS: timed final and teleport crossing refused')

-- Physical enclosure: true entry button, event bridge, no fake success.
assert(loadfile(root..'main.lua'))()
playerVehicle=nil;player.p={x=100,y=100,z=0}
local build='ابنِ حلبة كرة سيارات كبيرة | Build enclosed arena'
local old=cp(store.ibra_carball_v1.capture)
local function fenceCount()local n=0;for _,e in ipairs(spawned)do if e.model==98 and e.alive then n=n+1 end end;return n end
blocked=true;press(P,build);advance(125);assert(fenceCount()==0 and store.ibra_carball_v1.capture.red.x==old.red.x)
blocked=false;wet=true;press(P,build);advance(125);assert(fenceCount()==0 and not store.ibra_carball_v1.auto)
wet=false;rayFails=true;press(P,build);advance(125);assert(fenceCount()==0 and not store.ibra_carball_v1.auto,'no ray collision means no build')
rayFails=false;failPropAt=propCount+3;press(P,build);advance(125);assert(fenceCount()==0 and not store.ibra_carball_v1.auto,'partial build must roll back')
failPropAt=nil;events['ibra:carball:auto']();advance(125);assert(pages[P].opened and fenceCount()>16 and fenceCount()<=64 and store.ibra_carball_v1.enclosure)
assert(store.ibra_carball_v1.previousCapture.red.x==old.red.x,'previous capture retained')
local newField=assert(G.field(store.ibra_carball_v1.capture,store.ibra_carball_v1.goalWidth));assert(math.abs(newField.L-44)<=9 and math.abs(newField.ymax-newField.ymin-24)<=9)
local count=fenceCount()
local A=require('enclosure')
local spec=assert(store.ibra_carball_v1.enclosureSpec);local planned=assert(A.plan(newField,spec.span,spec.depth,spec.gate));assert(#planned==count)
-- Verify two physical goal pockets, intentional entrance, no obstacle on the goal mouths.
for _,o in ipairs(spawned)do if o.model==98 and o.alive then
 local q=G.project(newField,o.p)
 assert(not (q.x>1 and q.x<newField.L-1 and math.abs(q.y)<newField.goalWidth/2),'no interior blockage')
 assert(not (math.abs(q.x)<.1 and math.abs(q.y)<newField.goalWidth/2),'open blue goal mouth')
 assert(not (math.abs(q.x-newField.L)<.1 and math.abs(q.y)<newField.goalWidth/2),'open red goal mouth')
end end
press(P,'إزالة قطع الملعب | Remove arena pieces');assert(fenceCount()==0)
press(P,'استعادة قطع الملعب | Restore arena');advance(125);assert(fenceCount()==count)
unload();assert(fenceCount()==0 and existingCar.alive)
assert(loadfile(root..'main.lua'))()
assert(store.ibra_carball_v1.auto);press(P,'استعادة قطع الملعب | Restore arena');advance(125);assert(fenceCount()==count)
press(P,'استرجاع الملعب السابق | Restore previous field');assert(fenceCount()==0 and not store.ibra_carball_v1.auto and store.ibra_carball_v1.capture.red.x==old.red.x and store.ibra_carball_v1.goalWidth==6)
press(P,'حجم الحلبة | Arena size',3);press(P,build);advance(125);assert(fenceCount()>count and fenceCount()<=64)
local xl=assert(G.field(store.ibra_carball_v1.capture,store.ibra_carball_v1.goalWidth));assert(math.abs(xl.L-80)<=9);local small=assert(A.fit({80,44,12},3.2));local tiny={xmin=0,xmax=small.length,ymin=-small.width/2,ymax=small.width/2,goalWidth=small.goal};assert(not A.plan(tiny,3.2,small.depth,small.gate),'reject XL when collision span requires too many panels')
unload();assert(fenceCount()==0)
print('PASS: dry/open-ground verified enclosure and two goal pockets/gate, actual target collision rays despite zero dimensions, partial rollback, 44m and 80m size/cap, restoration and saved previous field.')
