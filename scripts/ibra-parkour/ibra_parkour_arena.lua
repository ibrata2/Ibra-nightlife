-- Real world-object arena. All dimensions are measured from actual collision;
-- if collision is unavailable the operation is rolled back, never simulated.
local M={}
local TAG='IBRA Parkour course'
local FLOOR={'mint_nm33_aph1b_floor_01a','mint_nm33_aph1b_floor_02a','mint_nm33_aph1b_floor_03a','mint_nm33_aph1b_floor_04a','prop_am_platform_01a'}
local WALL={'prop_am_fencetech_raceway_01_4m','prop_am_fencetech_raceway_01_3m','prop_am_fencetech_raceway_01_2m','prop_am_fencetech_raceway_01_1m'}
local OBSTACLE={'prop_am_step_platform_01a','prop_am_trailer_stairs_01a'}
local function call(n,...)local ok,v=pcall(vh.native,n,...);if ok then return v end end
local function p(x,y,z)return{x=x,y=y,z=z}end
local function vec(a)return type(a)=='table'and type(a.x)=='number'and type(a.y)=='number'and type(a.z)=='number'and a.x==a.x and a.y==a.y and a.z==a.z end
local function d(a,b)return ((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)^.5 end
local function remove(o)if o and vh.entity_owner(o)==TAG then pcall(vh.delete_entity,o)end end
local function ground(q)
 local z,n=vh.buffer(64),vh.buffer(64)
 if call('MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD',p(q.x,q.y,q.z+12),z,n)~=true then return nil end
 local h,no=z:f32(0),n:vector(0)
 if type(h)~='number'or not vec(no)or no.z<.95 or math.abs(h-q.z)>1 then return nil end
 return h
end
local function ray(a,b,ignore)
 local h,pos,n,e=vh.buffer(64),vh.buffer(64),vh.buffer(64),vh.buffer(64)
 local id=call('SHAPETEST::START_SHAPE_TEST_LOS_PROBE',a,b,17,ignore,7)
 if type(id)~='number'or id==0 then return nil end
 for _=1,8 do
  local st=call('SHAPETEST::GET_SHAPE_TEST_RESULT',id,h,pos,n,e,true)
  if st==2 then
   local q=pos:vector(0)
   if h:i32(0)~=0 and vec(q)then return e:entity(0),q end
   return nil
  elseif st~=1 then return nil end
  vh.wait(0)
 end
end
local function spawn(name,q,heading,placed)
 local key,kind=vh.find_model(name);if not key or kind~='object'then return nil end
 local o=vh.spawn_object(key,q);if not o then return nil end
 if vh.entity_owner(o,TAG)~=true then pcall(vh.delete_entity,o);return nil end
 call('ENTITY::SET_ENTITY_HEADING',o,heading)
 if placed and call('OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY',o,true,false)~=true then remove(o);return nil end
 call('ENTITY::FREEZE_ENTITY_POSITION',o,true);vh.wait(0)
 local at=call('ENTITY::GET_ENTITY_COORDS',o,true)
 if not vec(at)or d(at,q)>2 or call('ENTITY::IS_ENTITY_IN_WATER',o)~=false then remove(o);return nil end
 return o,at
end
local function top(o,q,ped)
 local e,at=ray(p(q.x,q.y,q.z+6),p(q.x,q.y,q.z-2),ped)
 if e==o and at then return at.z end
end
-- Determine continuous collision span along an axis with vertical or side probes.
-- Step is only sampling resolution, never an assumed asset dimension.
local function span(test)
 if not test(0)then return nil end
 local bounds={}
 for i,sign in ipairs({-1,1})do
  local edge=0
  for j=1,40 do
   if not test(j*.25*sign)then break end
   edge=j*.25*sign
   if j==40 then return nil end -- no open edge within bounded probe
  end
  bounds[i]=edge
 end
 if bounds[2]-bounds[1]<.5 then return nil end
 return bounds[1],bounds[2]
end
local function measureFloor(o,a,ped)
 local base=top(o,a,ped);if not base then return nil end
 local function hit(x,y)local z=top(o,p(a.x+x,a.y+y,a.z),ped);return z and math.abs(z-base)<=.15 end
 local lx,hx=span(function(x)return hit(x,0)end);local ly,hy=span(function(y)return hit(0,y)end)
 if not lx or not ly then return nil end
 for _,x in ipairs({lx,0,hx})do for _,y in ipairs({ly,0,hy})do if not hit(x,y)then return nil end end end
 return {lx=lx,hx=hx,ly=ly,hy=hy,top=base-a.z}
end
local function measureWall(o,a,ped)
 for _,axis in ipairs({'x','y'})do
  local function hit(t,z)
   local x,y=a.x,a.y
   if axis=='x'then x=x+t;return ray(p(x,y-3,z),p(x,y+3,z),ped)==o end
   y=y+t;return ray(p(x-3,y,z),p(x+3,y,z),ped)==o
  end
  local low,high=span(function(t)return hit(t,a.z+1)end)
  if low and high and high-low>=1.5 and hit(low,a.z+.25)and hit(high,a.z+.25)and hit(0,a.z+1.6)then
   return {axis=axis,low=low,high=high}
  end
 end
end
function M.build(anchor,ped)
 if not vh.wait or not vh.buffer or not vh.native_id or not vh.native_id('SHAPETEST::START_SHAPE_TEST_LOS_PROBE')or not vh.native_id('SHAPETEST::GET_SHAPE_TEST_RESULT')then return nil,'collision API unavailable / فحص التصادم غير متاح'end
 local owned={}
 local function rollback(reason)for i=#owned,1,-1 do remove(owned[i])end;return nil,reason end
 local function add(name,q,h,placed)local o,a=spawn(name,q,h,placed);if o then owned[#owned+1]=o end;return o,a end
 local function discard(o)remove(o);for i,v in ipairs(owned)do if v==o then table.remove(owned,i);break end end end
 local function run()
  local base=ground(anchor);if not base then return nil,'flat dry terrain required / تحتاج أرضاً مستوية'end
  local trial=p(anchor.x,anchor.y,base+.1)
  local function clear(q,r)return call('MISC::IS_POSITION_OCCUPIED',p(q.x,q.y,q.z+1.5),r,false,true,true,false,false,ped,false)==false end
  if not clear(trial,3)then return nil,'site occupied / موقع مشغول'end
  local fm,fd
  for _,name in ipairs(FLOOR)do
   local o,a=add(name,trial,0,true)
   if o then local m=measureFloor(o,a,ped);discard(o);if m and m.hx-m.lx>=3.5 and m.hy-m.ly>=4 then fm,fd=name,m;break end end
  end
  if not fm then return nil,'no continuous physical floor / لم يتم التحقق من أرضية صلبة'end
  local wm,wd
  for _,name in ipairs(WALL)do
   local o,a=add(name,trial,0,true)
   if o then local m=measureWall(o,a,ped);discard(o);if m then wm,wd=name,m;break end end
  end
  if not wm then return nil,'no continuous physical fence / لم يتم التحقق من الجدران'end
  local fw,fl=fd.hx-fd.lx,fd.hy-fd.ly
  local width,length=fw*2,fl*3
  if width<7 or length<12 or width>24 or length>45 then return nil,'floor geometry outside course budget / حجم الأرضية غير مناسب'end
  local seg=wd.high-wd.low
  local nW,nL=math.ceil(width/seg),math.ceil(length/seg)
  if 6+2*nW+2*nL+4>48 then return nil,'too many physical pieces / عدد القطع يفوق الحد'end
  -- Entire footprint must be near-level and unoccupied before laying any tiles.
  local x0,y0=anchor.x-width/2,anchor.y-length/2
  for ix=0,math.ceil(width/2)do for iy=0,math.ceil(length/2)do
   local q=p(x0+width*ix/math.ceil(width/2),y0+length*iy/math.ceil(length/2),base)
   local g=ground(q)
   if not g or math.abs(g-base)>.20 or not clear(q,.6)then return nil,'site unsuitable or occupied / الأرض غير مناسبة'end
  end end
  local floors={}
  local level
  for i=0,1 do for j=0,2 do
   local q=p(x0+i*fw-fd.lx,y0+j*fl-fd.ly,base+.1)
   local o,a=add(fm,q,0,true);if not o then return nil,'floor placement failed / فشل تثبيت الأرضية'end
   local z=top(o,a,ped)
   if not z or (level and math.abs(z-level)>.15) then return nil,'floor not level / الأرضية غير مستوية'end
   level=level or z;floors[o]=true
  end end
  -- Validate actual collisions throughout each floor and across all tile seams.
  for ix=0,math.ceil(width)do for iy=0,math.ceil(length)do
   local x=x0+.1+(width-.2)*ix/math.ceil(width);local y=y0+.1+(length-.2)*iy/math.ceil(length)
   local e,q=ray(p(x,y,level+3),p(x,y,level-1),ped)
   if not floors[e]or not q or math.abs(q.z-level)>.20 then return nil,'floor gap or wrong collision / توجد فجوة بالأرضية'end
  end end
  local walls={}
  local function wallLine(horizontal,fixed,start,size,count,gate)
   local stride=size/count
   if gate then count=count-1 end
   for i=0,count-1 do
    local center=start+(i+.5)*stride
    local modelCenter=(wd.low+wd.high)/2
    local h=horizontal==(wd.axis=='x') and 0 or math.pi/2
    local sign=(h==0 or wd.axis=='y') and 1 or -1
    local x,y
    if horizontal then x=center-modelCenter*sign;y=fixed else x=fixed;y=center-modelCenter*sign end
    local o=add(wm,p(x,y,base+.1),h,true)
    if not o then return false end
    walls[o]=true
   end
   -- At every half metre, test physical barrier through both low and torso height.
   local covered=gate and count*stride or size
   for i=0,math.ceil(covered/.5)do
    local c=start+.1+(covered-.2)*i/math.ceil(covered/.5)
    for _,z in ipairs({level+.35,level+1.1})do
     local e
     if horizontal then e=ray(p(c,fixed-2,z),p(c,fixed+2,z),ped)else e=ray(p(fixed-2,c,z),p(fixed+2,c,z),ped)end
     if not walls[e]then return false end
    end
   end
   return true
  end
  -- Three complete sides and a fourth with controlled pedestrian entrance.
  if not wallLine(true,y0,x0,width,nW,true)or not wallLine(true,y0+length,x0,width,nW,false)or not wallLine(false,x0,y0,length,nL,false)or not wallLine(false,x0+width,y0,length,nL,false)then return nil,'wall collision gap / فشل التحقق من اتصال الجدران'end
  local gateX=x0+width-(width/nW)/2
  local blocked=ray(p(gateX,y0-1,level+.9),p(gateX,y0+1,level+.9),ped)
  if blocked and walls[blocked]then return nil,'entrance blocked / المدخل مغلق'end
  local points={p(gateX,y0+1.3,level+.9)};local surfaces={}
  -- Four spaced real obstacle surfaces inside enclosure. Only measured top
  -- surfaces qualify; player must physically cross each one.
  for i=1,4 do
   local x=x0+width*(i%2==1 and .27 or .73)
   local y=y0+length*(i/5)
   local name=OBSTACLE[i%2+1]
   local o,a=add(name,p(x,y,level+.12),0,true)
   if not o then return nil,'obstacle unavailable / تعذر وضع العقبة'end
   local z=top(o,a,ped)
   if not z or z-level<.25 or z-level>2.5 then return nil,'obstacle top not verified / سطح العقبة غير مثبت'end
   points[#points+1]=p(a.x,a.y,z+.9);surfaces[#points]=o
  end
  points[#points+1]=p(x0+width*.22,y0+length-1.5,level+.9)
  for i=2,#points do if d(points[i-1],points[i])<5 then return nil,'checkpoint separation insufficient / المسار ضيق'end end
  return {entities=owned,points=points,surfaces=surfaces,anchor=anchor,floor=fm,wall=wm,width=width,length=length}
 end
 local ok,a,b=pcall(run)
 if not ok then return rollback('collision/placement exception / خطأ التثبيت: '..tostring(a))end
 if not a then return rollback(b)end
 return a
end
function M.onSurface(o,at,ped)
 if not o or not vec(at)then return false end
 local e,q=ray(p(at.x,at.y,at.z+.15),p(at.x,at.y,at.z-2),ped)
 return e==o and q and at.z-q.z>=.10 and at.z-q.z<=1.55
end
return M
