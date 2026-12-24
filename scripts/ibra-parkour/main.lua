-- Original checkpoint activity. No title saves, player movement, money, or game geometry is modified.
local root = vh.page('IBRA PARKOUR | باركور إبرا')
local edit = vh.page('Track editor | تصميم المسار')
local scores = vh.page('Local leaderboard | لوحة النتائج المحلية')
local loadedNav, nav = pcall(require, 'nav')
local loadedNPC, npc = pcall(require, 'npc')
local loadedArena, arena = pcall(require,'ibra_parkour_arena')
local MAX_POINTS, MAX_TRACKS, RADIUS, HEIGHT = 20, 5, 2.0, 1.5
local modes = {'Timed sprint / سباق زمني','Circuit (2 laps) / جولتان','Skills route / مسار مهارات'}
local keys = {'sprint','circuit','skills'}
local saved = vh.store.get('parkour_v1',{})
local data = {tracks={},slot=1,mode=1,rival=false}
local function number(v,low,high)
 return type(v)=='number' and v==v and v>=low and v<=high and v or nil
end
local function point(v)
 if type(v)~='table' then return nil end
 local x,y,z=number(v.x,-100000,100000),number(v.y,-100000,100000),number(v.z,-100000,100000)
 if x and y and z then return {x=x,y=y,z=z} end
end
local function distance(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function near(a,b)
 return a and b and math.abs(a.z-b.z)<=HEIGHT and ((a.x-b.x)^2+(a.y-b.y)^2)<=RADIUS^2
end
local function cleanResults(r)
 local a={}
 if type(r)=='table' then
  for i=1,math.min(#r,10) do
   if number(r[i],1,900000) then a[#a+1]=r[i] end
  end
 end
 table.sort(a);return a
end
if type(saved)=='table' then
 data.slot=math.floor(number(saved.slot,1,MAX_TRACKS)or 1)
 data.mode=math.floor(number(saved.mode,1,3)or 1)
 data.rival=saved.rival==true
end
for i=1,MAX_TRACKS do
 local src=type(saved)=='table'and type(saved.tracks)=='table'and saved.tracks[i] or nil
 src=type(src)=='table'and src or {}
 local t={name=type(src.name)=='string' and src.name:sub(1,40)or ('Track '..i),points={},results={},props={}}
 if type(src.points)=='table' then
  for j=1,math.min(#src.points,MAX_POINTS)do
   local p=point(src.points[j]);if not p or (j>1 and distance(t.points[j-1],p)<5)then break end
   t.points[#t.points+1]=p
  end
 end
 if type(src.props)=='table'then for j=1,math.min(#src.props,8)do local a=src.props[j];local q=type(a)=='table'and point(a.at);if q and type(a.model)=='string'and (a.model=='prop_am_step_platform_01a'or a.model=='prop_am_trailer_stairs_01a'or a.model=='prop_am_roadcone_01a')then t.props[#t.props+1]={at=q,model=a.model,heading=number(a.heading,-10,10)or 0}end end end
 if type(src.arena)=='table' and point(src.arena.anchor) then t.arena={anchor=point(src.arena.anchor)} end
 for _,k in ipairs(keys)do t.results[k]=cleanResults(type(src.results)=='table'and src.results[k])end
 data.tracks[i]=t
end
local function notify(s)if vh.notify then pcall(vh.notify,s) end end
local function save()
 local ok,err=pcall(vh.store.set,'parkour_v1',data)
 if not ok then notify('Could not save / لم يتم الحفظ');if vh.log then vh.log('IBRA PARKOUR: '..tostring(err))end end
 return ok
end
local function native(n,...)
 local ok,v=pcall(vh.native,n,...); if ok then return v end
end
local function player()
 local p=native('PLAYER::PLAYER_PED_ID')
 if not p or native('PLAYER::IS_PLAYER_ONLINE')~=false or native('ENTITY::DOES_ENTITY_EXIST',p)~=true or native('ENTITY::IS_ENTITY_DEAD',p)~=false then return end
 local f=vh.flow_state()
 if type(f)~='table' or f.busy~=false or f.ticking~=true then return end
 if native('PED::IS_PED_IN_ANY_VEHICLE',p,false,false,false)~=false or native('ENTITY::IS_ENTITY_IN_WATER',p)~=false then return end
 local at=point(native('ENTITY::GET_ENTITY_COORDS',p,true))
 if at then return p,at end
end
local function secs(ms)return ('%.2fs'):format(ms/1000)end
local function emit(name)if vh.emit then pcall(vh.emit,name,{id='parkour'})end end
local function track()return data.tracks[data.slot]end
local function routes(t,mode)
 local a={};for i=2,#t.points do a[#a+1]=t.points[i]end
 if mode==2 then
  a[#a+1]=t.points[1]
  for i=2,#t.points do a[#a+1]=t.points[i]end
  a[#a+1]=t.points[1]
 end
 return a
end
local state,marker,refresh
local liveProps={};local liveArenaSlot;local liveSurfaces={};local autoTag='IBRA Parkour course';local autoBusy=false
local function clearProps()
 for _,o in ipairs(liveProps)do if vh.entity_owner and vh.entity_owner(o)==autoTag then pcall(vh.delete_entity,o)end end;liveProps={};liveArenaSlot=nil;liveSurfaces={}
end
local function ground(q)
 if not vh.buffer then return nil end
 local z,n=vh.buffer(64),vh.buffer(64)
 if native('MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD',{x=q.x,y=q.y,z=q.z+12},z,n)~=true then return nil end
 local h,normal=z:f32(0),n:vector(0)
 if type(h)~='number'or math.abs(h-q.z)>8 or not normal or normal.z<.45 then return nil end
 return {x=q.x,y=q.y,z=h}
end
local function installProp(a,p)
 local q=ground(a.at);if not q then return nil end
 if native('MISC::IS_POSITION_OCCUPIED',{x=q.x,y=q.y,z=q.z+1.5},1.4,false,true,true,false,false,p,false)~=false then return nil end
 local key,kind=vh.find_model(a.model);if not key or kind~='object'then return nil end
 local o=vh.spawn_object(key,{x=q.x,y=q.y,z=q.z+.15});if not o then return nil end
 if vh.entity_owner(o,autoTag)~=true then pcall(vh.delete_entity,o);return nil end
 native('ENTITY::SET_ENTITY_HEADING',o,a.heading)
 local landed=native('OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY',o,true,false)
 native('ENTITY::FREEZE_ENTITY_POSITION',o,true)
 local at=point(native('ENTITY::GET_ENTITY_COORDS',o,true))
 if landed~=true or not at or distance(at,q)>2 or native('ENTITY::IS_ENTITY_IN_WATER',o)~=false then pcall(vh.delete_entity,o);return nil end
 return o
end
local function restoreCourse()
 local t=track()
 if t.arena then
  if liveArenaSlot==data.slot and #liveProps>0 then
   local ok=true;for _,o in ipairs(liveProps)do if native('ENTITY::DOES_ENTITY_EXIST',o)~=true then ok=false end end
   if ok then return true end
  end
  local p,at=player();if not loadedArena or not p or distance(at,t.arena.anchor)>70 then return false end
  clearProps()
  local result,why=arena.build(t.arena.anchor,p)
  if not result then notify(why);return false end
  liveProps=result.entities
  if #result.points~=#t.points then clearProps();return false end
  for i,q in ipairs(result.points)do if distance(q,t.points[i])>.75 then clearProps();return false end end
  liveArenaSlot=data.slot;liveSurfaces=result.surfaces;return true
 end
 if not t.props or #t.props==0 then return true end
 if #liveProps==#t.props then
  local all=true;for _,o in ipairs(liveProps)do if native('ENTITY::DOES_ENTITY_EXIST',o)~=true then all=false end end
  if all then return true end
 end
 local p,at=player();if not p or distance(at,t.points[1])>85 then return false end
 clearProps()
 for _,a in ipairs(t.props)do local o=installProp(a,p);if not o then clearProps();return false end;liveProps[#liveProps+1]=o end
 return true
end
local function autoBuild()
 if autoBusy or state then return notify('أوقف الجولة أولاً')end
 local p,at=player();if not p then return notify('وقف بأرض يابسة وعلى رجليك')end
 if not loadedArena then return notify('وحدة بناء الساحة غير متاحة')end
 local slot=data.slot;if #data.tracks[slot].points>0 then slot=nil;for i,t in ipairs(data.tracks)do if #t.points==0 then slot=i;break end end end
 if not slot then return notify('كل المسارات محفوظة؛ اختار خانة فارغة حتى ما نمسح نتائجك')end
 autoBusy=true
 local headings={native('ENTITY::GET_ENTITY_HEADING',p)or 0}
 local h=headings[1]
 local anchor={x=at.x+math.sin(h)*25,y=at.y+math.cos(h)*25,z=at.z}
 notify('جاري فحص أرضية وجدران وعقبات فعلية؛ لا تتحرك')
 local result,why=arena.build(anchor,p)
 autoBusy=false
 if not result then return notify(why or 'تعذر التحقق من الساحة')end
 clearProps();liveProps=result.entities
 local oldSlot=data.slot;local old=data.tracks[slot];data.slot=slot;data.mode=1;data.tracks[slot]={name='IBRA Enclosed Parkour '..slot,points=result.points,props={},arena={anchor=anchor},results={sprint={},circuit={},skills={}}}
 if not save()then clearProps();data.tracks[slot]=old;data.slot=oldSlot;return notify('ما تم حفظ الساحة')end
 liveArenaSlot=slot;liveSurfaces=result.surfaces
 refresh();notify('Physical floor, walls, 4 obstacles verified / تم فحص الأرضية والجدران و4 عقبات')
 if vh.log then vh.log('IBRA PARKOUR LIVE: enclosure collision verified pieces='..#result.entities)end
end

local function unmark()if marker then pcall(vh.marker_remove,marker);marker=nil end end
local function mark(p)
 unmark()
 if p and vh.marker_add then
  local ok,m=pcall(vh.marker_add,p,'objective')
  if ok and m and m~=0 then marker=m;if vh.marker_colour then pcall(vh.marker_colour,m,'yellow')end end
 end
end
local function cleanRival(s)
 if s.trip then pcall(function()s.trip:stop()end);s.trip=nil end
 if s.rival then pcall(function()s.rival:remove()end);s.rival=nil end
end
local function stop(msg)
 local s=state; state=nil
 unmark()
 if s then cleanRival(s);emit('ibra:arena:ended')end
 if msg then notify(msg)end
 if refresh then refresh()end
end
local function tripTo(s,q)
 if not s.rival or not s.rival:alive()then return false end
 local ok,t=pcall(nav.walk,s.rival.ped,q,{radius=RADIUS,height=HEIGHT,run=true,timeout_ms=60000,retries=1,stuck_ms=8000})
 if not ok or not t then return false end
 s.trip=t;return true
end
local function rivalFailure(s)
 cleanRival(s);s.rivalWaiting=false;s.rivalStatus='Rival unable to complete / المنافس لم يكمل'
 notify(s.rivalStatus)
end
local function createRival(s)
 if not loadedNav or not loadedNPC or not nav.pavement then return rivalFailure(s)end
 local a=s.t.points[1];local b=s.t.points[2]
 local span=distance(a,b)
 local offset={x=a.x-(b.y-a.y)*4/span,y=a.y+(b.x-a.x)*4/span,z=a.z}
 local ok,q=pcall(nav.pavement,offset,2.5);q=ok and point(q) or nil
 if not q or distance(a,q)<3 or distance(a,q)>7 or math.abs(q.z-a.z)>HEIGHT then return rivalFailure(s)end
 local created,who=pcall(npc.spawn,'a_m_y_aa_genpop_casual_mixed_mid_00',q,{side='neutral',name='IBRA Parkour Rival'})
 if state~=s then if created and who then pcall(function()who:remove()end)end;return end
 if not created or not who then return rivalFailure(s)end
 s.rival=who
 if not near(point(who:pos()),q)or not tripTo(s,a) then return rivalFailure(s)end
 s.rivalIndex=0;s.rivalStatus='Rival approaching start / المنافس يتجه للبداية'
end
local function start()
 if autoBusy then return notify('انتظر انتهاء البناء / Construction in progress')end
 if state then return notify('Stop the current run first / أوقف الجولة الحالية أولاً')end
 local p,a=player();local t=track()
 if not p then return notify('Free roam on foot only / تجوال حر على الأقدام فقط')end
 if #t.points<3 then return notify('Add start, checkpoint and finish / حدد البداية ونقطة عبور والنهاية')end
 if (t.arena or (t.props and #t.props>0)) and not restoreCourse()then return notify('ما ظهرت العقبات المحفوظة؛ اقترب من الساحة وجرب')end
 if distance(a,t.points[1])>100 then return notify('Approach the track first / اقترب من المسار أولاً') end
 if data.mode==3 then
  local elevated=false
  for i=2,#t.points do if math.abs(t.points[i].z-t.points[i-1].z)>=2 then elevated=true end end
  if not elevated then return notify('Skills needs an elevation change of 2m or more / المهارات تتطلب اختلاف ارتفاع مترين على الأقل')end
 end
 local s={t=t,mode=data.mode,path=routes(t,data.mode),index=1,player=p,phase='ready',last=a,lastTime=vh.game_time(),armed=vh.game_time(),rivalStatus='Solo / فردي'}
 state=s;emit('ibra:arena:active');mark(t.points[1])
 notify('Walk to the start marker / توجه إلى علامة البداية')
 if data.rival and data.mode~=3 and not t.arena then
  s.rivalWaiting=true;s.rivalStatus='Preparing optional rival / تجهيز المنافس الاختياري'
  vh.after(0,function()if state==s then local ok=pcall(createRival,s);if not ok and state==s then rivalFailure(s)end end end)
 end
 refresh()
end
local function finish(s,now)
 local elapsed=math.max(1,now-s.started)
 local r=s.t.results[keys[s.mode]]
 local best=not r[1]or elapsed<r[1]
 r[#r+1]=elapsed;table.sort(r);while #r>10 do table.remove(r)end
 local persisted=save()
 local result='Finished / انتهى: '..secs(elapsed)..(best and ' • PB / رقم شخصي' or '')
 if not persisted then result=result..' • Not saved / غير محفوظ'end
 if s.rivalFinished then result=result..' • Rival / المنافس '..secs(s.rivalFinished)..(elapsed<=s.rivalFinished and ' • You win / فزت' or ' • Rival wins / المنافس فاز')
 elseif s.rival and s.rivalStarted then result=result..' • You finish first / وصلت أولاً'end
 stop(result)
end
local function tickRival(s,now)
 if not s.rival or not s.trip then return end
 if not s.rival:alive()then return rivalFailure(s)end
 local st=s.trip:state()
 if st=='going'then return end
 local q=s.rivalIndex==0 and s.t.points[1]or s.path[s.rivalIndex]
 if st~='arrived'or not near(point(s.rival:pos()),q)then return rivalFailure(s)end
 s.trip=nil
 if s.rivalIndex==0 then s.rivalWaiting=false;s.rivalReady=true;s.rivalStatus='Rival ready / المنافس جاهز';refresh();return end
 s.rivalIndex=s.rivalIndex+1
 if s.rivalIndex>#s.path then
  s.rivalFinished=math.max(1,now-s.rivalStarted);s.rivalStatus='Rival finished / المنافس أكمل '..secs(s.rivalFinished)
  notify(s.rivalStatus);cleanRival(s);return
 end
 if not tripTo(s,s.path[s.rivalIndex])then rivalFailure(s)end
end
local function checkpointReached(s,a,p)
 local q=s.path[s.index]
 if not near(a,q)then return false end
 if s.t.arena then
  for i,pt in ipairs(s.t.points)do
   if pt==q and liveSurfaces[i]then
    return math.abs(a.z-q.z)<=.6 and ((a.x-q.x)^2+(a.y-q.y)^2)<=1.2^2
      and arena.onSurface(liveSurfaces[i],a,p)
   end
  end
 end
 return true
end
local function tick()
 local s=state;if not s then return end
 local p,a=player()
 if p~=s.player or not a then return stop('Run cancelled / ألغيت الجولة: not free roam on foot / ليس تجوالاً حراً على الأقدام')end
 local now=vh.game_time()
 local dt=now-s.lastTime
 if dt<0 or distance(a,s.last)>math.max(9,dt*0.020+3) then return stop('Unexpected position jump / انتقال غير طبيعي: الجولة ألغيت')end
 s.last=a;s.lastTime=now
 if now-s.armed>900000 then return stop('Time limit / انتهت المهلة')end
 if s.phase=='ready'and not s.rivalWaiting and near(a,s.t.points[1])then
  s.phase='running';s.started=now;mark(s.path[1]);notify('Go! / انطلق!')
  if s.rivalReady then s.rivalStarted=now;s.rivalIndex=1;s.rivalStatus='Rival running / المنافس يركض';if not tripTo(s,s.path[1])then rivalFailure(s)end end
  refresh()
 elseif s.phase=='running'and checkpointReached(s,a,p)then
  s.index=s.index+1
  if s.index>#s.path then return finish(s,now)end
  mark(s.path[s.index]);notify(('Checkpoint / نقطة %d/%d'):format(s.index-1,#s.path));refresh()
 end
 if state==s then tickRival(s,now)end
end
local function capture()
 if state then return notify('Stop the run before editing / أوقف الجولة قبل التعديل')end
 local t=track();if t.arena or (t.props and #t.props>0) then return notify('اختر مسار فارغ للتعديل اليدوي؛ الساحة التلقائية محفوظة')end;local _,a=player()
 if not a then return notify('Stand on a dry route on foot / قف على طريق يابس مشياً')end
 if #t.points>=MAX_POINTS then return notify('Maximum 20 points / الحد 20 نقطة')end
 if #t.points>0 and distance(a,t.points[#t.points])<5 then return notify('Keep points at least 5m apart / اترك 5 أمتار بين النقاط')end
 if #t.points>0 and distance(a,t.points[#t.points])>100 then return notify('Keep each leg within 100m / كل مقطع بحد أقصى 100م')end
 if #t.points>0 and distance(a,t.points[1])>150 then return notify('Keep the route local (150m) / المسار ضمن 150م')end
 t.points[#t.points+1]=a
 for _,k in ipairs(keys)do t.results[k]={}end
 save();refresh()
end
local function requestAutoBuild()
 vh.after(0,function()local ok,err=pcall(autoBuild);if not ok then autoBusy=false;notify('ما تم التركيب؛ جرب مكان مفتوح');if vh.log then vh.log('IBRA PARKOUR construction error: '..tostring(err))end end end)
end
refresh=function()
 local t=track()
 root:clear();edit:clear();scores:clear()
 root:info(t.name..' • '..#t.points..' points / نقاط')
 local choices={};for i,x in ipairs(data.tracks)do choices[i]=x.name end
 if not state then
  root:action('بناء ساحة باركور تلقائياً هنا | Auto build',requestAutoBuild)
  root:choice('Select track / اختر المسار',choices,data.slot,function(i)if not autoBusy then clearProps();data.slot=i;save();refresh()end end)
  if t.arena or (t.props and #t.props>0) then root:action('إظهار العقبات | Restore course',function()vh.after(0,function()if restoreCourse()then notify('العقبات جاهزة')else notify('اقترب من الساحة أو اختار موقع ثاني')end end)end)end
  root:choice('Mode / النمط',modes,data.mode,function(i)data.mode=i;save();refresh()end)
  if not t.arena then root:toggle('Optional NPC rival (sprint/circuit) / منافس اختياري',data.rival,function(on)data.rival=on;save()end) else root:info('Physical obstacle route is solo / مسار العقبات فردي') end
  root:action('Start / ابدأ',function()if t.arena or #t.props>0 then vh.after(0,start)else start()end end)
  root:link('Track editor / تصميم المسار',edit)
 else
  root:info(state.phase=='ready'and 'Awaiting start / بانتظار البداية'or ('Checkpoint / نقطة %d/%d'):format(state.index,#state.path))
  root:info(state.rivalStatus)
  root:action('Cancel run / إلغاء الجولة',function()stop('Cancelled / ألغيت')end)
 end
 root:link('Results / النتائج',scores)
 edit:info('Walk the real route: first=start, last=finish / امشِ المسار الحقيقي: أول نقطة بداية وآخر نقطة نهاية')
 edit:info('3–20 points; 5–100m per leg / 3–20 نقطة؛ 5–100 متر لكل مقطع')
 edit:info('Skills: choose a real elevated route / المهارات: اختر مساراً حقيقياً متعدد الارتفاعات')
 edit:action('Rename track / اسم المسار',function()
  if not state and vh.ask_text then vh.ask_text('Track name / اسم المسار',t.name,function(name)if not state and type(name)=='string'and #name>0 then t.name=name:sub(1,40);save();refresh()end end)end
 end)
 edit:action('Add current player position / أضف موقع اللاعب الحالي',capture)
 edit:action('Undo last point / حذف آخر نقطة',function()
  if not state and #t.points>0 and #t.props==0 and not t.arena then table.remove(t.points);for _,k in ipairs(keys)do t.results[k]={}end;save();refresh()end
 end)
 for i,q in ipairs(t.points)do
  edit:info(('%02d %s %.1f, %.1f, %.1f'):format(i,i==1 and 'START / بداية' or i==#t.points and 'FINISH / نهاية' or 'CP / نقطة',q.x,q.y,q.z))
 end
 for i,k in ipairs(keys)do
  scores:info(modes[i])
  if #t.results[k]==0 then scores:info('No times / لا توجد نتائج')else
   for j,ms in ipairs(t.results[k])do scores:info(('#%d %s%s'):format(j,secs(ms),j==1 and ' PB / الأفضل'or ''))end
  end
 end
end
refresh()
vh.on('ibra:parkour:open',function()refresh();root:open()end)
vh.on('ibra:parkour:auto',function()refresh();root:open();requestAutoBuild()end)
vh.on('ibra:arena:active',function(_,v)if type(v)=='table'and v.id~='parkour'and state then stop('Another activity started / بدأ نشاط آخر')end end)
vh.every(150,function()
 if state then local ok,err=pcall(tick);if not ok then if vh.log then vh.log('IBRA PARKOUR: '..tostring(err))end;stop('Run cancelled / ألغيت الجولة')end end
end)
vh.on_unload(function()stop();clearProps()end)
