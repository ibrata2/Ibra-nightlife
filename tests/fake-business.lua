-- Integration tests for independently simulated gameplay. No live game claims.
local now=0; local hour=21;local pos={x=0,y=0,z=0};local saved={balance=1000000,venues={},earned=0,spent=0,visits=0,cap=3,voices=true};local scene='free';local swimming=false;local spawned={};local notices={};local timer;local events={};local unload;local pages={};local markers={};local markerCount=0;local rejectMarker=1;local logs={};local drinks,dances,browse,inspect,swims,drives,entered=0,0,0,0,0,0,0;local cars={};local objects={};local blockedSite=false;local raisedTest=false;local zeroDimensions=false;local ray=nil;local emitted={};local staffSpawned=0;local frames;local entryAnimations=0;local conversations=0;local checkedCars={}
local function copy(x)if type(x)~='table'then return x end;local r={};for k,v in pairs(x)do r[k]=copy(v)end;return r end
local function page(name)local p={items={}};function p:clear()self.items={}end;function p:info()end;function p:action(s,f)self.items[s]=f end;function p:toggle(s,b,f)self.items[s]=f end;function p:choice(s,o,i,f)self.items[s]=f end;function p:link()end;pages[name]=p;return p end
vh={page=page,store={get=function(k,d)return copy(saved or d)end,set=function(k,v)saved=copy(v)end},
 native=function(n,p,...)
 local a={...}
 if n=='PLAYER::IS_PLAYER_ONLINE'then return false end
 if n=='PLAYER::PLAYER_PED_ID'then return 'player'end
 if n=='ENTITY::DOES_ENTITY_EXIST'then return type(p)~='table'or not p.deleted end
 if n=='ENTITY::IS_ENTITY_DEAD'then return false end
 if n=='ENTITY::GET_ENTITY_COORDS'then return type(p)=='table'and p.where and copy(p.where)or copy(pos)end
 if n=='ENTITY::IS_ENTITY_IN_WATER'then return p=='player'and swimming or type(p)=='table'and (p.wet==true or p.where and p.where.z<0)or false end
 if n=='PED::IS_PED_SWIMMING'then return swimming end
 if n=='ENTITY::GET_ENTITY_HEADING'then return 0 end
 if n=='CLOCK::GET_CLOCK_HOURS'then return hour end
 if n=='TASK::TASK_WANDER_SWIM'then swims=swims+1;return end
 if n=='TASK::TASK_START_SCENARIO_IN_PLACE_HASH'then p.scenario=a[1];if a[1]==0x68AA60CB or a[1]==0xF65E45FB or a[1]==0x0B063999 then drinks=drinks+1 elseif a[1]==0x7785B0CE or a[1]==0x6BDDE801 or a[1]==0x2D4B22B4 then dances=dances+1 elseif a[1]==0xD09D982D or a[1]==0x7D7D1A98 or a[1]==0x254CE80A then browse=browse+1 elseif a[1]==0xA1784D18 or a[1]==0x1B0344F7 then inspect=inspect+1 end;return end
 if n=='PED::IS_PED_USING_SCENARIO_HASH'then return p.scenario==a[1]end
 if n=='TASK::CLEAR_PED_TASKS'then p.scenario=nil;return end
 if n=='TASK::TASK_TURN_PED_TO_FACE_ENTITY'then return end
 if n=='TASK::TASK_WANDER_AND_CONVERSE_WITH_PED'then conversations=conversations+1;return end
 if n=='MISC::IS_POSITION_OCCUPIED'then return blockedSite end
 if n=='MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD'then a[1].f=raisedTest and (p.x>90 and .35 or 0)or p.z-12;a[2].v={x=0,y=0,z=raisedTest and .8 or 1};return true end
 if n=='OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY'then return true end
 if n=='MISC::GET_MODEL_DIMENSIONS'then
  if zeroDimensions then a[1].v={x=0,y=0,z=0};a[2].v={x=0,y=0,z=0};return end
  local w,d,h=.8,.8,1.4
  if raisedTest and (p=='prop_am_platform_01a'or p:find('aph1b_floor'))then w,d,h=4,4,.2
  elseif raisedTest and (p:find('stairs')or p:find('step_platform'))then w,d,h=1,1.5,.75
  elseif raisedTest and p:find('ramp')then w,d,h=1.5,2.5,.9
  elseif p:find('floor')then h=.15 end
  a[1].v={x=-w,y=-d,z=0};a[2].v={x=w,y=d,z=h};return end
 if n=='SHAPETEST::START_SHAPE_TEST_LOS_PROBE'then ray={from=p,to=a[1]};return 1 end
 if n=='SHAPETEST::GET_SHAPE_TEST_RESULT'then
  local best,dist2
  for _,o in ipairs(objects)do if not o.deleted and o.owner=='IBRA NIGHTLIFE site kit'then local dx,dy=o.where.x-ray.from.x,o.where.y-ray.from.y;local z=dx*dx+dy*dy;if not dist2 or z<dist2 then best=o;dist2=z end end end
  if not best then a[1].f=0;return 2 end
  local h=best.where.z+.2
  if best.name:find('stairs')or best.name:find('step_platform')then
   local hd=best.heading or 0;local along=(ray.from.x-best.where.x)*math.sin(hd)+(ray.from.y-best.where.y)*math.cos(hd)
   h=best.where.z+.75*math.max(0,math.min(1,.5+along/3))
  end
  a[1].f=1;a[2].v={x=ray.from.x,y=ray.from.y,z=h};a[4].e=best;return 2
 end
 if n=='VEHICLE::GET_CLOSEST_VEHICLE'then for _,c in ipairs(cars)do if not c.deleted and c.where then local dx,dy,dz=c.where.x-p.x,c.where.y-p.y,c.where.z-p.z;if dx*dx+dy*dy+dz*dz<a[1]*a[1]then return c end end end;return nil end
 if n=='ENTITY::FREEZE_ENTITY_POSITION'then p.frozen=a[1];return end
 if n=='ENTITY::SET_ENTITY_HEADING'then p.heading=a[1];return end
 if n=='VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER'then return end
 if n=='ENTITY::SET_ENTITY_COORDS'then p.where=copy(a[1]);return end
 if n=='TASK::TASK_ENTER_VEHICLE'then p.car=a[1];a[1].driver=p;entryAnimations=entryAnimations+1;return end
 if n=='VEHICLE::GET_PED_IN_VEHICLE_SEAT'then return p.driver end
 if n=='PED::SET_PED_INTO_VEHICLE'then p.car=a[1];a[1].driver=p;entered=entered+1;return end
 if n=='PED::GET_VEHICLE_PED_IS_USING'then return p.car end
 if n=='TASK::TASK_LEAVE_ANY_VEHICLE'then if p.car then p.car.driver=nil end;p.car=nil;return end
 if n=='PED::IS_PED_IN_ANY_VEHICLE'then return p.car~=nil end
 error('unknown native '..n)
 end,
 flow_state=function()return{busy=scene~='free',ticking=scene=='free'}end,
 notify=function(x)notices[#notices+1]=x end,log=function(x)logs[#logs+1]=x end,game_time=function()return now end,
 every=function(ms,fn)assert(ms==4000);timer=fn end,on=function(n,f)events[n]=f end,on_unload=function(f)unload=f end,after=function(_,f)f()end,
 on_frame=function(f)frames=f end,ticks=function()return now end,emit=function(name,v)emitted[#emitted+1]={name=name,value=v};return true end,
 marker_add=function(q)if rejectMarker>0 then rejectMarker=rejectMarker-1;return nil end;markerCount=markerCount+1;markers[markerCount]={pos=copy(q)};return markerCount end,
 marker_remove=function(i)markers[i]=nil;return true end,text_label=function()return true end,marker_name=function(i,n)markers[i].label=n;return true end,marker_colour=function(i,c)markers[i].colour=c;return true end,marker_scale=function()return true end,
 audio={play_at=function()return 1 end,playing=function()return false end,stop=function()return true end},
 native_id=function()return 1 end,wait=function()end,buffer=function(n)return{f=0,v={x=0,y=0,z=0},f32=function(self)return self.f end,i32=function(self)return self.f end,entity=function(self)return self.e end,vector=function(self)return self.v end}end,model_hash=function(n)return n end,
 find_model=function(n)return n,(n:match('^prop_')or n:match('^mint_')or n:match('^prefab_'))and'object'or'vehicle'end,
 spawn_vehicle=function(n,q,h)
 for _,c in ipairs(cars)do if not c.deleted then local dx,dy,dz=c.where.x-q.x,c.where.y-q.y,c.where.z-q.z;assert(dx*dx+dy*dy+dz*dz>=6.1*6.1,'no stacked vehicles')end end
 local c={name=n,where=copy(q)};cars[#cars+1]=c;return c end,
 spawn_object=function(n,q)local c={name=n,where=copy(q)};objects[#objects+1]=c;return c end,
 entities_owned=function(name)local r={};for _,list in ipairs({cars,objects})do for _,c in ipairs(list)do if not c.deleted and c.owner==name then r[#r+1]=c end end end;return r end,
 entity_owner=function(c,o)if o then c.owner=o;return true end;return c.owner end,
 delete_entity=function(c)c.deleted=true;return true end}
package.preload.npc=function()return{spawn=function(m,at)
 local w={model=m,ped={wet=at.z<0,where=copy(at)},aliveFlag=true,where=copy(at)};if m:match('^s_')then staffSpawned=staffSpawned+1 end
 spawned[#spawned+1]=w
 function w:alive()return self.aliveFlag end;function w:pos()return self.ped.where or self.where end
 function w:remove()self.aliveFlag=false;return true end
 function w:go(p,opts)self.where=copy(p);self.ped.where=copy(p);if self.on_arrive then self.on_arrive(self)end;return true end
 function w:leave()self.aliveFlag=false;return true end
 return w end}end
package.preload.nav=function()return {road=function(p)return{pos=copy(p),heading=0}end,walk=function(p,at,opts)p.where=copy(at);return {state=function()return 'arrived'end,stop=function()end}end,drive=function(p,c,at,opts)drives=drives+1;c.where=copy(at);p.where=copy(at);return {state=function()return 'arrived'end,stop=function()end}end}end
local function run()dofile('scripts/ibra-nightlife/main.lua')end
local function press(n,l,...)assert(pages[n],n);local f=pages[n].items[l];assert(f,l);f(...)end
local function tick(n)for i=1,n do now=now+4000;timer()end end
local function alive()local n=0;for _,w in ipairs(spawned)do if w.aliveFlag then n=n+1 end end;return n end
local disco='Disco / الديسكو';local club='Nightclub / الملهى';local bar='Bar / البار';local beach='Private beach / الشاطئ';local dealer='Car dealership / معرض السيارات';local market='Market / الماركت';local hotel='Hotel / الفندق'
local indoor={[club]=true,[bar]=true,[disco]=true,[hotel]=true}
local function setup(n,x)if indoor[n]then press(n,'New empty site / بناء مشروع على أرض فارغة',false)end;pos={x=x,y=0,z=0};press(n,'Set entrance here / حدد المدخل');pos={x=x+10,y=0,z=0};press(n,'Set customer area here / حدد مكان الزبائن');press(n,'Buy / شراء');press(n,'Open / فتح المشروع',true)end
run()
press('IBRA SPORTS / ساحات إبرا','IBRA Racing / حلبة السباق');assert(emitted[#emitted].name=='ibra:racing:open')
press('IBRA SPORTS / ساحات إبرا','IBRA Parkour / ساحة الباركور');assert(emitted[#emitted].name=='ibra:parkour:open')
press('IBRA SPORTS / ساحات إبرا','IBRA Car Football / كرة السيارات');assert(emitted[#emitted].name=='ibra:carball:open')
press('IBRA SPORTS / ساحات إبرا','بناء حلبة سباق تلقائياً');assert(emitted[#emitted].name=='ibra:racing:auto')
press('IBRA SPORTS / ساحات إبرا','بناء ساحة باركور تلقائياً');assert(emitted[#emitted].name=='ibra:parkour:auto')
press('IBRA SPORTS / ساحات إبرا','بناء ملعب كرة السيارات تلقائياً');assert(emitted[#emitted].name=='ibra:carball:auto')
pos={x=0,y=0,z=0};press(club,'Set entrance here / حدد المدخل');pos={x=10,y=0,z=0};press(club,'Set customer area here / حدد مكان الزبائن');blockedSite=true;press(club,'Buy / شراء');assert(not saved.venues.club.owned,'blocked plot rejected');blockedSite=false;press(club,'Buy / شراء');assert(not saved.venues.club.owned,'new indoor site never purchases a gazebo');press(club,'New empty site / بناء مشروع على أرض فارغة',false);press(club,'Buy / شراء');assert(saved.venues.club.owned,'explicit existing location is still available');press(club,'Open / فتح المشروع',true);setup(bar,20);pos={x=10,y=0,z=0};tick(18);assert(alive()>5,'adaptive initial crowd exceeds previous fixed limit');assert(saved.visits>5 and drinks>0 and dances>0,'venue scenarios and admissions');local clubMarkers=0;for _,m in pairs(markers)do if m.label=='IBRA_NIGHTLIFE_CLUB'then clubMarkers=clubMarkers+1;assert(m.colour=='purple')end end;assert(clubMarkers==1,'marker retry/one marker')
local old=saved.visits;events['ibra:arena:active']('ibra:arena:active',{id='racing'});assert(alive()==staffSpawned or alive()<6);tick(5);assert(saved.visits==old,'admissions pause during sports');events['ibra:arena:ended']('ibra:arena:ended',{id='racing'});tick(120);assert(saved.visits>old+5,'admissions continue after previous guests depart')
-- independent overnight hours, closing only one property must not terminate the other.
press(club,'Opening hour / ساعة الفتح',9);press(club,'Closing hour / ساعة الإغلاق',17);assert(saved.venues.club.open==8 and saved.venues.club.close==16)
local visits=saved.venues.club.visits;tick(40);assert(saved.venues.club.visits==visits and saved.venues.bar.visits>0)
press(club,'Open / فتح المشروع',false);press(bar,'Open / فتح المشروع',false)
setup(disco,80);pos={x=90,y=0,z=0};tick(45);assert(saved.venues.disco.visits>0);press(disco,'Open / فتح المشروع',false)
setup(beach,120);pos={x=132,y=0,z=-1};swimming=true;press(beach,'Set water point (swim) / حدد نقطة السباحة');swimming=false
press(beach,'Opening hour / ساعة الفتح',1);press(beach,'Closing hour / ساعة الإغلاق',1);pos={x=130,y=0,z=0};tick(60);assert(swims>0 and saved.venues.beach.visits>0);pos={x=154,y=0,z=-1};swimming=true;press(beach,'Set jet ski location (in water) / حدد موقع الجتسكي داخل الماء');swimming=false;pos={x=130,y=0,z=0};press(beach,'Prepare rental jet ski / تجهيز جتسكي للإيجار');local rented=false;for _,c in ipairs(cars)do if c.name=='seashark' and c.owner=='IBRA NIGHTLIFE rental'and not c.deleted then rented=true end end;assert(rented,'actual Seashark rental in designated water');press(beach,'Open / فتح المشروع',false)
setup(dealer,200);press(dealer,'Opening hour / ساعة الفتح',1);press(dealer,'Closing hour / ساعة الإغلاق',1)
pos={x=211,y=5,z=0};press(dealer,'Save display parking / حدد مكان عرض السيارة')
pos={x=210,y=0,z=0};tick(270);assert(drives>0 and entered>0 and #cars>0 and inspect>0,'real vehicle arrival and inspecting task');assert(saved.venues.dealer.sold>0 and saved.venues.dealer.bought>0,'sales and trade-ins');assert(#objects>0 and staffSpawned>0,'physical furniture and employees');local built=0;for _,line in ipairs(logs)do if line:find('IBRA site built piece',1,true)then built=built+1 end end;assert(built>0,'structured site kit placed');assert(entryAnimations>0,'actual entry animation issued');local inspected,exact=0,0;for _,line in ipairs(logs)do if line:find('IBRA showroom inspected',1,true) then inspected=inspected+1 end;if line:find('same display vehicle',1,true) then exact=exact+1 end end;assert(inspected>=2 and exact==saved.venues.dealer.sold,'two or more inspections before exact displayed car sale');local handed,received=0,0;for _,line in ipairs(logs)do if line:find('employee handed selected car',1,true)then handed=handed+1 end;if line:find('intake receipt:',1,true)then received=received+1 end end;assert(handed>=exact and received==saved.venues.dealer.bought,'employee handover and intake receipt');assert(type(saved.venues.dealer.inventory)=='table' and #saved.venues.dealer.receipts>0,'per-asset receipts persist');press(dealer,'Open / فتح المشروع',false)
setup(market,400);pos={x=410,y=0,z=0};tick(70);assert(browse>0 and saved.venues.market.sold>0 and saved.venues.market.goods<50,'market sales');local g=saved.venues.market.goods;press(market,'Buy 50 products / اشتر 50 قطعة');assert(saved.venues.market.goods==g+50);press(market,'Open / فتح المشروع',false)
setup(hotel,600);pos={x=613,y=0,z=0};press(hotel,'Set room entrance / حدد مدخل الغرف');pos={x=610,y=0,z=0};tick(55);assert(saved.venues.hotel.bookings>0,'room bookings');assert(saved.venues.hotel.room.x==613)
local balance=saved.balance;scene='mission';events.mission_started();assert(alive()==0);tick(10);assert(saved.balance==balance);scene='free';events.mission_ended();tick(6);assert(alive()>0)
unload();assert(alive()==0 and next(markers)==nil);for _,c in ipairs(cars)do assert(c.deleted,'only own cars cleaned')end;for _,o in ipairs(objects)do assert(o.deleted,'furniture cleanup')end
run();assert(saved.balance>=0);assert(saved.venues.dealer.sold>0 and saved.venues.hotel.bookings>0 and saved.venues.club.open==8)
-- Selling is deliberate: lock location until ownership is sold, full single refund, no history loss.
pos={x=999,y=0,z=0};local oldEntry=saved.venues.club.entry.x;local oldVisits=saved.venues.club.visits
press(club,'Set entrance here / حدد المدخل');assert(saved.venues.club.entry.x==oldEntry,'owned venue location locked')
local oldBalance=saved.balance
press(club,'Sell business / بيع المشروع ($180000)');assert(saved.venues.club.owned and saved.balance==oldBalance,'confirmation required')
now=now+16000;press(club,'Sell business / بيع المشروع ($180000)');assert(saved.venues.club.owned,'confirmation expired')
press(club,'Sell business / بيع المشروع ($180000)')
assert(not saved.venues.club.owned and not saved.venues.club.entry and not saved.venues.club.spot and saved.balance==oldBalance+180000 and saved.venues.club.visits==oldVisits and saved.venues.club.sales==1,'sell, clear location, full refund and preserve visits')
for _,m in pairs(markers)do assert(m.label~='IBRA_NIGHTLIFE_CLUB','old venue marker removed')end
setup(club,900);assert(saved.venues.club.owned and saved.venues.club.entry.x==900 and saved.balance==oldBalance,'repurchase at new address')
-- Raised platform planning over sloped terrain; business remains gated before path verification.
raisedTest=true;pos={x=75,y=-10,z=0}
press(disco,'Elevated site / منصة مرتفعة فوق العائق',true)
press(disco,'Space size / حجم المساحة',1)
press(disco,'Clearance above highest point / ارتفاع فوق أعلى نقطة',2)
press(disco,'Survey and prepare site / فحص وتجهيز أرض المشروع')
assert(saved.venues.disco.raisedPlan and not saved.venues.disco.siteReady,'raised site plans but is not yet verified')
press(disco,'Open / فتح المشروع',true);tick(16)
local deckProof=0;for _,l in ipairs(logs)do if l:find('raised deck collision: disco',1,true)then deckProof=deckProof+1 end end
assert(deckProof>0,'real collision API checked on raised tile in simulation')
-- A failed access check leaves the business closed to guests; no claim of movement based on a plan.
if saved.venues.disco.siteReady then local saw=false;for _,l in ipairs(logs)do if l:find('elevated platform and access verified: disco',1,true)then saw=true end end;assert(saw,'ready requires full proof')end
raisedTest=false
for _,l in ipairs(logs)do assert(not l:find('exception') and not l:find('tick stopped') and not l:find('skipped'),l)end
print('PASS: seven venue types; >5 guests; continuous visits; independent hours; activity tasks; cars arrive and leave; stock sales and trade-ins; market restocking; hotel reservations; mission cleanup and persistence')

-- Open-air construction still works; indoor buildings never charge for fake shells.
unload();saved={balance=1000000,venues={},earned=0,spent=0,visits=0};run()
local easy='اشتر وابن هنا تلقائياً | Auto build'
local repair='بناء تلقائي للمشروع الحالي | Auto repair'
local list={{beach,'beach',90000},{dealer,'dealer',160000},{market,'market',55000}}
for _,v in ipairs({{club,'club'},{bar,'bar'},{disco,'disco'},{hotel,'hotel'}})do
 pos={x=1000,y=0,z=0};local before=saved.balance
 press(v[1],easy);assert(not saved.venues[v[2]] or not saved.venues[v[2]].owned,'enclosed site is not falsely purchased')
 assert(saved.balance==before,'no false building charge')
end
pos={x=1000,y=0,z=0};blockedSite=true;press(beach,easy);assert(not saved.venues.beach and saved.balance==1000000,'blocked attempt never pays or saves')
blockedSite=false;swimming=true;press(beach,easy);assert(saved.balance==1000000,'wet site rejected')
swimming=false
for i,v in ipairs(list)do
 pos={x=i*1000,y=0,z=0};local before=saved.balance
 press(v[1],easy);local x=saved.venues[v[2]]
 assert(x and x.owned and x.enabled and x.siteReady and x.entry and x.exit and x.office,'open-air auto build '..v[2])
 assert(saved.balance==before-v[3],'single charge '..v[2])
end
assert(saved.venues.dealer.intake and saved.venues.dealer.handoff and saved.venues.dealer.testDrive,'automatic dealer layout')
local before=saved.balance;local old=copy(saved.venues.beach.spot);pos={x=99999,y=0,z=0};press(beach,repair)
assert(saved.balance==before and saved.venues.beach.spot.x==old.x,'owned location unchanged, no second purchase')
print('PASS: no new enclosed property built or charged from an open-air prop.')

unload();saved={balance=1000000,venues={},earned=0,spent=0,visits=0};zeroDimensions=true;run()
for _,n in ipairs({club,bar,disco,hotel})do press(n,easy);assert(saved.balance==1000000,'no fallback to gazebo when dimensions absent')end
for i,v in ipairs(list)do
 pos={x=i*1000,y=0,z=0};local before=saved.balance
 press(v[1],easy);local x=saved.venues[v[2]]
 assert(x and x.owned and x.enabled and x.simpleGround,'zero dimensions open-air fallback '..v[2])
 assert(saved.balance==before-v[3],'one charge after landed anchor')
end
local anchors=0;for _,l in ipairs(logs)do if l:find('IBRA LIVE BUILD anchor landed:',1,true)then anchors=anchors+1 end end;assert(anchors==3,'only outdoor sites can create fallback anchors')
print('PASS: zero dimensions cannot create fake enclosed building.')
