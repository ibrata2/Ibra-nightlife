-- Offline Lua 5.4 test; deliberately not a claim of live-game compatibility.
local now=0; local pos={x=0,y=0,z=0}; local saved; local scene='free'; local swimming=false; local spawned={};local notices={};local timer;local events={};local unload;local pages={};local markerCount=0;local activeMarkers={};local markerLabels={};local refused=1;local played={};local logs={};local moves=0;local swims=0
local function copy(x) if type(x)~='table' then return x end;local r={};for k,v in pairs(x)do r[k]=copy(v)end;return r end
local function page(name) local p={name=name,items={}};function p:clear()self.items={}end;function p:info(s)end;function p:action(s,f)self.items[s]=f end;function p:toggle(s,b,f)self.items[s]=f end;function p:choice(s,o,i,f)self.items[s]=f end;function p:link(s,t)end;pages[name]=p;return p end
vh={page=page,store={get=function(k,d)return copy(saved or d)end,set=function(k,v)saved=copy(v)end},native=function(n,p)
 if n=='PLAYER::PLAYER_PED_ID' then return 'player' end
 if n=='ENTITY::GET_ENTITY_COORDS' then return copy(pos) end
 if n=='ENTITY::DOES_ENTITY_EXIST' then return true end
 if n=='ENTITY::IS_ENTITY_DEAD' then return false end
 if n=='ENTITY::IS_ENTITY_IN_WATER' then return p=='player' and swimming or (type(p)=='table' and p.wet==true) end
 if n=='PED::IS_PED_SWIMMING' then return swimming end
 if n=='CLOCK::GET_CLOCK_HOURS' then return 21 end
 if n=='TASK::TASK_WANDER_SWIM' then swims=swims+1;return end
 error('native unknown: '..n)
end,flow_state=function()return {busy=scene~='free',ticking=scene=='free'}end,notify=function(s)notices[#notices+1]=s end,log=function(s)logs[#logs+1]=s end,game_time=function()return now end,every=function(ms,fn)assert(ms==7000);timer=fn end,on=function(name,fn)events[name]=fn end,on_unload=function(fn)unload=fn end,after=function(ms,fn)fn()end,marker_add=function(point,style)if refused>0 then refused=refused-1;return nil end;markerCount=markerCount+1;activeMarkers[markerCount]={point=copy(point),style=style};return markerCount end,marker_remove=function(id)activeMarkers[id]=nil;return true end,text_label=function(k,v)markerLabels[k]=v;return true end,marker_name=function(id,k)activeMarkers[id].label=markerLabels[k];return true end,marker_colour=function(id,k)activeMarkers[id].colour=k;return true end,marker_scale=function(id,k)activeMarkers[id].scale=k;return true end,audio={play_at=function(f,p,r,o)played[#played+1]=f;return #played end,playing=function()return false end,stop=function()return true end},anim={play=function()return true end}}
package.preload.npc=function()return{spawn=function(m,at,opts)
 local w={model=m,ped={wet=at.z<0},aliveFlag=true,where=copy(at)};spawned[#spawned+1]=w
 function w:alive()return self.aliveFlag end;function w:pos()return self.where end;function w:remove()self.aliveFlag=false;return true end
 function w:go(p,o)self.where=copy(p);moves=moves+1;if self.on_arrive then self.on_arrive(self) end;return true end
 return w end}end
package.preload.ibra_wallet=function()return assert(loadfile('scripts/ibra-nightlife/ibra_wallet.lua'))()end
local function run()assert(loadfile('scripts/ibra-nightlife/main.lua'))()end
local function press(p,label,...)assert(pages[p],p);local fn=pages[p].items[label];assert(fn,label);fn(...)end
local club='Nightclub / الملهى';local beach='Private beach / الشاطئ';local cfg='Settings / الإعدادات'
local function tick(n)for _=1,n do now=now+7000;timer() end end
local function alive()local n=0;for _,w in ipairs(spawned)do if w.aliveFlag then n=n+1 end end;return n end
run();press(club,'Buy / شراء');assert(not saved or saved.balance==500000)
pos={x=0,y=0,z=0};press(club,'Set entrance here / حدد المدخل');assert(next(activeMarkers)==nil,'refusal must not be reported as success');tick(1);assert(activeMarkers[1].label=='IBRA Nightclub','retry creates marker before purchase');assert(activeMarkers[1].colour=='purple');local first=markerCount;tick(2);assert(markerCount==first,'no duplicate map marker');pos={x=10,y=0,z=0};press(club,'Set customer area here / حدد مكان الزبائن');press(club,'Buy / شراء');assert(saved.balance==320000 and saved.venues.club.owned)
press(club,'Open / فتح المشروع',true);assert(saved.venues.club.enabled)
press(club,'Admission / سعر الدخول',4);assert(saved.venues.club.ticket==75);press(club,'Dress code / ملابس الزبائن',3);assert(saved.venues.club.dress==3)
tick(4);assert(alive()<=3 and alive()>0 and moves>0);assert(saved.earned>0 and saved.balance>320000 and #played>0);assert(spawned[1].model:find("formal"))
local before=saved.earned;scene='mission';events['mission_started']();assert(alive()==0);tick(4);assert(saved.earned==before)
scene='free';events['mission_ended']();tick(2);assert(alive()>0)
press(club,'Open / فتح المشروع',false);assert(alive()==0 and not saved.venues.club.enabled)
local function arrivalCount()local n=0;for _,notice in ipairs(notices)do if notice:find('وصلت إلى الملهى الليلي',1,true)then n=n+1 end end;return n end
local prior=arrivalCount();pos={x=100,y=0,z=0};tick(1);pos={x=10,y=0,z=0};tick(1);assert(arrivalCount()==prior+1,'arrival notification');tick(3);assert(arrivalCount()==prior+1,'no arrival spam');press(club,'Show on map / على الخريطة');local found=0;for _,m in pairs(activeMarkers)do if m.label=='IBRA Nightclub' then found=found+1 end end;assert(found==1,'show map keeps one marker')
-- Beach configured on dry ground and an optional swimming point.
pos={x=50,y=0,z=0};press(beach,'Set entrance here / حدد المدخل');pos={x=60,y=0,z=0};press(beach,'Set customer area here / حدد مكان الزبائن');pos={x=62,y=0,z=-1};swimming=true;press(beach,'Set water point (swim) / حدد نقطة السباحة');swimming=false;pos={x=60,y=0,z=0};press(beach,'Buy / شراء');press(beach,'Open / فتح المشروع',true);press(cfg,'Open all hours / يعمل 24 ساعة',true);tick(4);assert(swims>0 and alive()<=3)
press(cfg,'Iraqi voices / الأصوات العراقية',false);assert(saved.voices==false);press(cfg,'Max guests / الحد الأقصى للزبائن',1);assert(saved.cap==1 and alive()==0)
local balance=saved.balance;unload();assert(alive()==0 and next(activeMarkers)==nil,'remove markers on unload');run();assert(saved.balance==balance and saved.venues.beach.owned);local labels={};for _,m in pairs(activeMarkers)do labels[m.label]=m.colour end;assert(labels['IBRA Nightclub']=='purple' and labels['IBRA Beach']=='light_blue','restored labelled markers')
for _,s in ipairs(logs) do assert(not s:find('error') and not s:find('failed') and not s:find('skipped'),s) end
print('PASS: 4 venue pages, location validation, purchase, admissions, timer, NPC cap, voice, swim, mission pause, cleanup, marker failure/retry, unique labels, arrival notifications and persistence (offline fake game)')
