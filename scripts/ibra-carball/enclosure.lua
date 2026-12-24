-- Original physical pitch perimeter planning. No native asset dimensions are assumed.
local M={MAX=64}
function M.paths(f)
 local l,r=f.xmin,f.xmax;local b,t=f.ymin,f.ymax
 local half=f.goalWidth/2;local depth=8;local gate=7;local cx=(l+r)/2
 return {
  {l,b,r,b},                     -- south touchline
  {l,t,cx-gate/2,t},{cx+gate/2,t,r,t}, -- north touchline; vehicle entrance
  {l,b,l,-half},{l,half,l,t},   -- blue end line, open goal mouth
  {r,b,r,-half},{r,half,r,t},   -- red end line, open goal mouth
  {l,-half,l-depth,-half},{l,half,l-depth,half},{l-depth,-half,l-depth,half},
  {r,-half,r+depth,-half},{r,half,r+depth,half},{r+depth,-half,r+depth,half}
 }
end
function M.plan(f,span)
 if type(span)~='number' or span<3 or span>7 then return nil,'unsupported verified wall span' end
 local out={}
 for _,path in ipairs(M.paths(f))do
  local x,y,x2,y2=table.unpack(path)
  local len=math.sqrt((x2-x)^2+(y2-y)^2)
  if len<span then return nil,'wall longer than boundary segment' end
  local dx,dy=(x2-x)/len,(y2-y)/len
  local count=math.max(1,math.ceil((len-span)/(span-.18))+1)
  local step=count==1 and 0 or (len-span)/(count-1)
  for i=1,count do
   local d=count==1 and len/2 or span/2+(i-1)*step
   out[#out+1]={x=x+dx*d,y=y+dy*d,dx=dx,dy=dy}
   if #out>M.MAX then return nil,'actual wall count exceeds 64' end
  end
 end
 return out
end
return M
