-- Original enclosure planning. Fit geometry to physically measured collision span
-- so the final panel never piles on the previous panel to fill a tiny remainder.
local M={MAX=64}
local function cover(span,n)return span+(n-1)*(span-.18)end
local function closestPanels(span,desired,min,max)
 local best,err
 for n=1,32 do
  local a=cover(span,n)
  if a>=min and a<=max and (not err or math.abs(a-desired)<err)then best,err=n,math.abs(a-desired)end
 end
 return best and cover(span,best)or nil
end
function M.fit(nominal,span)
 if type(span)~='number' or span<3 or span>7 then return nil,'unsupported verified wall span' end
 local targetL,targetW,targetGoal=table.unpack(nominal)
 local goal=closestPanels(span,targetGoal,4,12)
 if not goal then return nil,'goal cannot fit whole measured panels' end
 local side=closestPanels(span,(targetW-goal)/2,5,28)
 local depth=closestPanels(span,8,5,13)
 if not side or not depth then return nil,'width or goal bay cannot fit panels' end
 local width=goal+side*2
 local best,err
 for n=1,32 do
  local length=cover(span,n)
  if length>=24 and length<=120 and math.abs(length-targetL)<=span+2 then
   for m=1,32 do
    local gate=length-2*cover(span,m)
    if gate>=5 and gate<=12 then
     local e=math.abs(length-targetL)+.5*math.abs(gate-7)
     if not err or e<err then best,err={length=length,width=width,goal=goal,depth=depth,gate=gate},e end
    end
   end
  end
 end
 if best then return best end;return nil,'no entrance fit for measured panels'
end
function M.paths(f,depth,gate)
 local l,r=f.xmin,f.xmax;local b,t=f.ymin,f.ymax
 local half=f.goalWidth/2;local cx=(l+r)/2
 return {
  {l,b,r,b},
  {l,t,cx-gate/2,t},{cx+gate/2,t,r,t},
  {l,b,l,-half},{l,half,l,t},
  {r,b,r,-half},{r,half,r,t},
  {l,-half,l-depth,-half},{l,half,l-depth,half},{l-depth,-half,l-depth,half},
  {r,-half,r+depth,-half},{r,half,r+depth,half},{r+depth,-half,r+depth,half}
 }
end
function M.plan(f,span,depth,gate)
 if type(span)~='number' or span<3 or span>7 or type(depth)~='number' or depth<5 or depth>13 or type(gate)~='number' or gate<5 or gate>12 then return nil,'invalid verified enclosure dimensions' end
 local out={}
 for _,path in ipairs(M.paths(f,depth,gate))do
  local x,y,x2,y2=table.unpack(path)
  local len=math.sqrt((x2-x)^2+(y2-y)^2)
  local dx,dy=(x2-x)/len,(y2-y)/len
  local count=math.max(1,math.floor((len-span)/(span-.18)+1.5))
  if math.abs(len-cover(span,count))>.08 then return nil,'boundary not fitted to whole collision-proven spans' end
  for i=1,count do
   local d=span/2+(i-1)*(span-.18)
   out[#out+1]={x=x+dx*d,y=y+dy*d,dx=dx,dy=dy}
   if #out>M.MAX then return nil,'actual wall count exceeds 64' end
  end
 end
 return out
end
return M
