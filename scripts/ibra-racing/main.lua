-- IBRA RACING: independent, story-mode only. No game-save writes, teleporting, or game assets.
local nav=require('nav')
local modes={'Sprint / سباق خطي','Circuit / حلبة (لفتان)','Slalom / تعرج'}
local modeNames={'Sprint','Circuit','Slalom'}
local MAX_CP=12
local MAX_LEG=240
local MAX_TOTAL=1200
local MAX_RACERS=2
local OWNER='IBRA RACING entities'
local WALL_MODEL='prop_am_fencetech_raceway_01_4m'
local BARRIER_MODEL='prop_am_racing_barrier_01a'
local MARKER_MODEL='prop_am_racing_marker_01a'
local LIGHT_MODEL='prop_am_racing_drag_light_01a'
local racewayModels={[WALL_MODEL]=true,[BARRIER_MODEL]=true,[MARKER_MODEL]=true,[LIGHT_MODEL]=true}
local state={mode=1,npcs=1,tracks={},scores={},autoTracks={},autoSelected={}}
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
 return state.autoTracks[state.mode][state.autoSelected[state.mode]] or state.tracks[state.mode]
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
 state.autoTracks[i]={}
 local group=type(raw.autoTracks)=='table' and raw.autoTracks[i] or {}
 if type(group)=='table' then
  for j=1,math.min(#group,5) do
   local a=group[j]
   if type(a)=='table' and vec(a.start) and vec(a.finish) then
    local c={start=vec(a.start),finish=vec(a.finish),cp={},cones={},raceway={},revision=num(a.revision,50000000+j,50000000,100000000),offroad=a.offroad==true,auto=true}
    if type(a.cp)=='table' then for k=1,math.min(#a.cp,MAX_CP) do local q=vec(a.cp[k]);if not q then break end;c.cp[#c.cp+1]=q end end
    if type(a.cones)=='table' then for k=1,math.min(#a.cones,8) do local q=vec(a.cones[k]);if not q then break end;c.cones[#c.cones+1]=q end end
    if type(a.raceway)=='table' then for k=1,math.min(#a.raceway,20) do
     local q=a.raceway[k];local at=type(q)=='table' and vec(q.at)
     if not at or not racewayModels[q.model] or type(q.heading)~='number' or q.heading~=q.heading or math.abs(q.heading)>8 then break end
     c.raceway[#c.raceway+1]={at=at,model=q.model,heading=q.heading,wall=q.wall==true}
    end end
    if #c.cp>0 and (#c.cones>=2 or #c.raceway>=4) then state.autoTracks[i][#state.autoTracks[i]+1]=c end
   end
  end
 end
 state.autoSelected[i]=num(type(raw.autoSelected)=='table' and raw.autoSelected[i],0,0,#state.autoTracks[i])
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
 local t=track();if t.auto then return note('اختار المسار اليدوي لتعديله؛ الحلبة التلقائية محفوظة') end;local old={start=t.start,finish=t.finish,cp={},revision=t.revision}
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
-- Automatic raceway uses existing verified road nodes and physical race-specific objects. It does not create asphalt or paint terrain.
local courseTag='IBRA Racing arena';local courseProps={};local courseTrack=nil;local building=false
local pending={}
local function removeCourse(list)
 for _,o in ipairs(list or {}) do if vh.entity_owner and vh.entity_owner(o)==courseTag then pcall(vh.delete_entity,o)end end
end
local function clearCourse()removeCourse(courseProps);courseProps={};courseTrack=nil end
local function ground(q,p,clear)
 if not vh.buffer then return nil end
 local z,n=vh.buffer(64),vh.buffer(64)
 if call('MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD',{x=q.x,y=q.y,z=q.z+12},z,n)~=true then return nil end
 local h,normal=z:f32(0),n:vector(0)
 if type(h)~='number'or h~=h or math.abs(h-q.z)>5 or not normal or normal.z<.65 then return nil end
 local point={x=q.x,y=q.y,z=h}
 if clear and call('MISC::IS_POSITION_OCCUPIED',{x=q.x,y=q.y,z=h+1.35},clear,false,true,true,false,false,p,false)~=false then return nil end
 return point
end
local function roadGround(q,p)
 local ok,road=pcall(nav.road,q,6)
 if not ok or type(road)~='table' or not vec(road.pos) or dist(q,road.pos)>6 then return nil end
 return ground(road.pos,p,1.8)
end
local function actualDimensions(o)
 local hash=call('ENTITY::GET_ENTITY_MODEL',o)
 if type(hash)~='number'or hash==0 or not vh.buffer then return nil end
 local lo,hi=vh.buffer(64),vh.buffer(64)
 call('MISC::GET_MODEL_DIMENSIONS',hash,lo,hi)
 local a,b=vec(lo:vector(0)),vec(hi:vector(0))
 if not a or not b then return nil end
 local x,y,z=b.x-a.x,b.y-a.y,b.z-a.z
 if x<=0 or y<=0 or z<=0 or x>30 or y>30 or z>12 then return nil end
 return{x=x,y=y,z=z}
end
local function rayCollision(o,at,h,p)
 if not vh.native_id or not vh.native_id('SHAPETEST::START_SHAPE_TEST_LOS_PROBE')or not vh.native_id('SHAPETEST::GET_SHAPE_TEST_RESULT')then return false end
 local hit,impact,normal,found=vh.buffer(64),vh.buffer(64),vh.buffer(64),vh.buffer(64)
 local ax,ay=math.cos(h)*2, -math.sin(h)*2
 local id=call('SHAPETEST::START_SHAPE_TEST_LOS_PROBE',{x=at.x-ax,y=at.y-ay,z=at.z+.7},{x=at.x+ax,y=at.y+ay,z=at.z+.7},17,p,7)
 if type(id)~='number'or id==0 then return false end
 for _=1,8 do
  local status=call('SHAPETEST::GET_SHAPE_TEST_RESULT',id,hit,impact,normal,found,true)
  if status==2 then return hit:i32(0)~=0 and found:entity(0)==o end
  if status~=1 then return false end
  vh.wait(0)
 end
 return false
end
local function placeRacePiece(model,q,h,p,wall)
 local a=ground(q,p,wall and 1.6 or 1);if not a then return nil end
 local key,kind=vh.find_model(model);if not key or kind~='object'then return nil end
 local o=vh.spawn_object(key,{x=a.x,y=a.y,z=a.z+.15});if not o then return nil end
 if vh.entity_owner(o,courseTag)~=true then pcall(vh.delete_entity,o);return nil end
 call('ENTITY::SET_ENTITY_HEADING',o,h)
 local landed=call('OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY',o,true,false)
 call('ENTITY::FREEZE_ENTITY_POSITION',o,true)
 local at=position(o)
 if landed~=true or not validEntity(o) or not at or dist(at,a)>2 or call('ENTITY::IS_ENTITY_IN_WATER',o)~=false then pcall(vh.delete_entity,o);return nil end
 local measured,dim=pcall(actualDimensions,o);if not measured then dim=nil end
 -- Unknown dimensions are never substituted. A huge measured asset isn't suitable at this spacing.
 if dim and (math.max(dim.x,dim.y)>6 or dim.z>4.5)then pcall(vh.delete_entity,o);return nil end
 local ok,collision=pcall(rayCollision,o,at,h,p);collision=wall and ok and collision==true
 return o,{at=a,model=model,heading=h,wall=wall==true},collision
end
local function coneAt(q,p)
 return placeRacePiece('prop_am_roadcone_01a',q,0,p,false)
end
local function clearRacewayLine(pts,p)
 p=driverCar(p) or p -- Ignore the player's own parked car when restoring at the start.
 for i=2,#pts do
  local a,b=pts[i-1],pts[i];local n=math.ceil(dist(a,b)/8)
  for j=0,n do
   local f=j/n;local q={x=a.x+(b.x-a.x)*f,y=a.y+(b.y-a.y)*f,z=a.z+(b.z-a.z)*f}
   if not ground(q,p,2.2)then return false end
  end
 end
 return true
end
local function installCourse(t,p)
 local entries=t.raceway or {};local count=#entries>0 and #entries or #t.cones
 if courseTrack==t and #courseProps==count then
  local ok=true;for _,o in ipairs(courseProps)do if not validEntity(o) then ok=false end end
  if ok then return true end
 end
 clearCourse()
 if #entries>0 then
  for _,a in ipairs(entries)do
   local o=placeRacePiece(a.model,a.at,a.heading,p,a.wall)
   if not o then clearCourse();return false end;courseProps[#courseProps+1]=o
  end
  local pts={t.start};for _,q in ipairs(t.cp)do pts[#pts+1]=q end;pts[#pts+1]=t.finish
  if not clearRacewayLine(pts,p)then clearCourse();return false end
 else
  for _,q in ipairs(t.cones)do local o=coneAt(q,p);if not o then clearCourse();return false end;courseProps[#courseProps+1]=o end
 end
 courseTrack=t;return true
end
local function raceway(pts,p,here)
 local props,records={},{};pending=props
 local collisions,wallCount=0,0
 local function add(model,q,h,wall)
  if dist(here,q)<4 then return false end
  for _,x in ipairs(records)do if dist(x.at,q)<5.5 then return nil,'near another piece' end end
  local o,r,hit=placeRacePiece(model,q,h,p,wall)
  if not o and wall then o,r,hit=placeRacePiece(BARRIER_MODEL,q,h,p,true)end
  if not o then return false end
  props[#props+1]=o;records[#records+1]=r
  if wall then wallCount=wallCount+1;if hit then collisions=collisions+1 end end
  return true
 end
 -- At two stations per segment, build separated paired raceway wall sections, not a fake painted overlay.
 -- Eight metres clear of the centreline allows conservative spacing when actual dimensions are unavailable.
 for i=2,#pts do
  local a,b=pts[i-1],pts[i];local dx,dy=b.x-a.x,b.y-a.y;local len=math.sqrt(dx*dx+dy*dy)
  if len<15 then return nil end;local h=math.atan(dx,dy);local nx,ny=dy/len,-dx/len
  for _,fraction in ipairs({.24,.76})do
   local x,y,z=a.x+dx*fraction,a.y+dy*fraction,a.z+(b.z-a.z)*fraction
   for _,sign in ipairs({1,-1})do
    local q={x=x+nx*sign*8,y=y+ny*sign*8,z=z}
    local ok,why=add(WALL_MODEL,q,h,true)
    if not ok and why~='near another piece'then return nil end
    vh.wait(30)
   end
  end
 end
 -- Physical start/end racing lights and marker boards, installed outside the driving lane.
 for _,i in ipairs({1,#pts})do
  if i==1 or dist(pts[1],pts[i])>15 then
   local a=pts[i];local b=i==1 and pts[2]or pts[i-1];local dx,dy=b.x-a.x,b.y-a.y;local len=math.sqrt(dx*dx+dy*dy);local h=math.atan(dx,dy)
   local model=i==1 and LIGHT_MODEL or MARKER_MODEL
   local ok=add(model,{x=a.x+dy*12/len,y=a.y-dx*12/len,z=a.z},h,false)
   if not ok then ok=add(model,{x=a.x-dy*12/len,y=a.y+dx*12/len,z=a.z},h,false)end
   if not ok then return nil end
  end
 end
 -- Verify the road centreline remains clear after spawning. A large unseen piece cannot be left in the route.
 if not clearRacewayLine(pts,p)then return nil end
 if wallCount<math.max(6,(#pts-1)*2)then return nil end
 return props,records,wallCount,collisions
end
local function autoBuild()
 if race then return note('ألغ السباق الحالي أولاً')end
 if not free() then return note('البناء متاح بالتجوال الحر فقط')end
 local p=call('PLAYER::PLAYER_PED_ID');local here=position(p)
 if not here or call('ENTITY::IS_ENTITY_IN_WATER',p)~=false then return note('اختار أرض يابسة ومفتوحة')end
 if not vh.find_model or not vh.spawn_object or not vh.entity_owner or not vh.buffer then return note('المشغل لا يدعم بناء الحلبة')end
 local mode=state.mode;local group=state.autoTracks[mode];if #group>=5 then return note('عندك خمس حلبات محفوظة؛ اختار واحدة من القائمة')end
 local heading=call('ENTITY::GET_ENTITY_HEADING',p)or 0
 local patterns=mode==1 and {{0,0},{30,0},{60,0},{90,0}} or mode==2 and {{0,0},{35,0},{35,28},{0,28},{0,0}} or {{0,0},{20,8},{40,-8},{60,8},{80,0}}
 for _,scale in ipairs({1,.8})do
  for _,delta in ipairs({0,math.pi/2,-math.pi/2,math.pi})do
   for _,offroad in ipairs({false})do
    if not free() then return note('توقف البناء بسبب تغير وضع اللعب')end
    vh.wait(30)
    local h=heading+delta;local pts={};local fwd,side={x=math.sin(h),y=math.cos(h)},{x=math.cos(h),y=-math.sin(h)}
    for _,v in ipairs(patterns)do
     local q={x=here.x+fwd.x*(v[1]*scale+8)+side.x*v[2]*scale,y=here.y+fwd.y*(v[1]*scale+8)+side.y*v[2]*scale,z=here.z}
     local a=offroad and ground(q,p,1.8) or (not offroad and roadGround(q,p))
     if not a then break end
     pts[#pts+1]=a
    end
    if #pts==#patterns then
     local t={start=pts[1],finish=pts[#pts],cp={},cones={},raceway={},auto=true,offroad=false,revision=50000000+#group+1}
     for i=2,#pts-1 do t.cp[#t.cp+1]=pts[i]end
     local valid=route(t,mode)~=nil
     if valid then for i=2,#pts do
      local a,b=pts[i-1],pts[i];local count=math.ceil(dist(a,b)/10)
      for j=1,count-1 do
       local k=j/count;local q={x=a.x+(b.x-a.x)*k,y=a.y+(b.y-a.y)*k,z=a.z+(b.z-a.z)*k}
       local sampled=offroad and ground(q,p,1.8) or (not offroad and roadGround(q,p))
       if not sampled or math.abs(sampled.z-q.z)>3 then valid=false;break end
      end
      if not valid then break end
     end end
     if valid then
      local props,records,walls,hits=raceway(pts,p,here)
      if props and #props>=4 and state.mode==mode and free() then
       t.raceway=records
       local previous=state.autoSelected[mode];group[#group+1]=t;state.autoSelected[mode]=#group
       if not save() then group[#group]=nil;state.autoSelected[mode]=previous;removeCourse(props);pending={};return note('فشل حفظ الحلبة')end
       clearCourse();courseProps=props;courseTrack=t;pending={};setMarker(t.start,'IBRA race start');refresh()
       vh.log('IBRA RACING LIVE: existing-road raceway '..modeNames[mode]..' walls='..walls..' collision rays='..hits..' physical props='..#props)
       return note('تم تركيب حواجز وعلامات سباق على طريق موجود؛ توجّه للبداية. لم نُنشئ أسفلت جديد')
      end
      removeCourse(pending);pending={}
     end
    end
   end
  end
 end
 note('ما لكينا طريقاً عريضاً وخالياً لتركيب الحواجز؛ جرب مدرجاً أو طريقاً واسعاً')
end
local function requestAuto()
 if building or race then return note('انتظر أو ألغ السباق الجاري')end
 building=true
 vh.after(0,function()
  local ok,err=pcall(autoBuild);building=false
  if not ok then removeCourse(pending);pending={};vh.log('IBRA RACING auto error: '..tostring(err));note('تعذر بناء الحلبة')end
 end)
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
 local opts={radius=radius(r.mode)-1,height=4,speed=r.mode==3 and 9 or 20,retries=1,stuck_ms=12000,timeout_ms=45000,offroad=r.offroad==true or r.mode==3,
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
  if r.offroad then
   local q=ground(desired,r.ped,2.4)
   if q then ok=true;road={pos=q,heading=math.atan(sx,sy)} end
  end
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
 if race or building then return note('Race already active / سباق جارٍ أو بناء') end
 if not free() then return note('Free roam offline only / تجوال حر دون اتصال فقط') end
 local p=call('PLAYER::PLAYER_PED_ID');local car=driverCar(p)
 if not car then return note('Enter driver seat first / اجلس خلف المقود أولاً') end
 local t=track();local legs,why=route(t,state.mode)
 if not legs then return note(why) end
 local at=position(car)
 if dist(at,t.start)>12 then setMarker(t.start,'IBRA race start');return note('Drive to start marker / قد إلى علامة البداية') end
 if not vh.entity_owner then return note('ViceHook 0.31 required / الإصدار 0.31 مطلوب') end
 if t.auto and not installCourse(t,p) then return note('الحلبة المحفوظة لم تظهر؛ اقترب وجرب إعادة إظهارها') end
 local r={mode=state.mode,offroad=t.offroad==true,revision=t.revision,ped=p,car=car,origin=t.start,legs=legs,requested=state.npcs,npcs={},player={index=1,status='going'},phase='grid'}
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
 root:action('بناء حلبة سباق تلقائياً هنا | Auto build',requestAuto)
 root:info('حواجز وعلامات فعلية على طريق موجود؛ لا يصب أسفلت جديد')
 root:info('Story mode only / فردي فقط')
 local choices={'المسار اليدوي المحفوظ'}
 for i,t in ipairs(state.autoTracks[state.mode])do choices[#choices+1]='حلبة تلقائية '..i..' | '..(#(t.raceway or {})>0 and (#t.raceway..' قطع حلبة') or (#t.cones..' أقماع قديمة')) end
 if #choices>1 then
  root:choice('الحلبات المحفوظة | Saved arenas',choices,state.autoSelected[state.mode]+1,function(i)
   if race or building then return refresh()end
   local old=state.autoSelected[state.mode];state.autoSelected[state.mode]=num(i,1,1,#choices)-1
   if not save()then state.autoSelected[state.mode]=old end;clearCourse();clearMarker();refresh()
  end)
  if track().auto then root:action('إظهار الحلبة المحفوظة | Restore arena',function()
   if race or building then return end
   local t=track();local p=call('PLAYER::PLAYER_PED_ID')
   if not free()or dist(position(p),t.start)>110 then return note('اقترب من الحلبة أولاً')end
   vh.after(0,function()if installCourse(t,p)then setMarker(t.start,'IBRA race start');note('تم إظهار الحلبة')else note('تعذر تركيب الحلبة هنا')end end)
  end)end
 end
 root:choice('Mode / نمط السباق',modes,state.mode,function(i)
  if race or building then return refresh() end
  clearCourse();local old=state.mode;state.mode=num(i,1,1,3);if not save() then state.mode=old end;clearMarker();refresh()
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
vh.on('ibra:racing:open',function()refresh();root:open()end)
vh.on('ibra:racing:auto',function()refresh();root:open();requestAuto()end)
vh.on('ibra:arena:active',function(_,v)if type(v)=='table' and v.id~='racing' then stop('Another activity started / بدأ نشاط آخر',true)end end)
vh.on('mission_started',function()stop('Story mission started / بدأت مهمة القصة',true)end)
vh.on('player_died',function()stop('Player died / توفي اللاعب',true)end)
vh.on_unload(function()
 local r=race;race=nil
 if r then cleanup(r);emit('ibra:arena:ended')else clearMarker()end
 clearCourse();removeCourse(pending);pending={}
end)
refresh()
vh.log('IBRA Racing loaded; story only, menu and open-event ready')
