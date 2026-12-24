-- Original oriented field geometry; no assets or game data.
local G={}
function G.vec(p)
 if type(p)~='table' then return nil end
 for _,k in ipairs({'x','y','z'}) do if type(p[k])~='number' or p[k]~=p[k] or math.abs(p[k])>100000 then return nil end end
 return {x=p.x,y=p.y,z=p.z}
end
function G.dist(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
function G.hdist(a,b)
 if not a or not b then return math.huge end
 return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end
function G.field(c,goalWidth)
 if type(c)~='table' then return nil,'missing field' end
 local a,b,c1,c2=G.vec(c.blue),G.vec(c.red),G.vec(c.corner1),G.vec(c.corner2)
 if not a or not b or not c1 or not c2 then return nil,'capture two goals and opposite corners' end
 local len=G.hdist(a,b)
 if len<24 or len>120 then return nil,'goal centres must be 24-120 m apart' end
 local ux,uy=(b.x-a.x)/len,(b.y-a.y)/len
 local vx,vy=-uy,ux
 local function proj(p)return (p.x-a.x)*ux+(p.y-a.y)*uy,(p.x-a.x)*vx+(p.y-a.y)*vy end
 local x1,y1=proj(c1);local x2,y2=proj(c2)
 local xmin,xmax=math.min(x1,x2),math.max(x1,x2)
 local ymin,ymax=math.min(y1,y2),math.max(y1,y2)
 local span=ymax-ymin
 if span<14 or span>65 or ymin> -5 or ymax<5 then return nil,'corners must enclose both sides; width 14-65 m' end
 if xmin>4 or xmin< -8 or xmax<len-4 or xmax>len+8 then return nil,'opposite corners must lie near goal ends' end
 local zmin=math.min(a.z,b.z,c1.z,c2.z);local zmax=math.max(a.z,b.z,c1.z,c2.z)
 if zmax-zmin>2.2 then return nil,'choose flat dry ground (height spread <= 2.2 m)' end
 if type(goalWidth)~='number' or goalWidth<4 or goalWidth>12 or goalWidth/2>math.min(-ymin,ymax)-1 then return nil,'goal opening too wide for field' end
 return {a=a,b=b,L=len,ux=ux,uy=uy,vx=vx,vy=vy,xmin=xmin,xmax=xmax,ymin=ymin,ymax=ymax,goalWidth=goalWidth}
end
function G.project(f,p)
 local dx,dy=p.x-f.a.x,p.y-f.a.y
 local x=dx*f.ux+dy*f.uy;local y=dx*f.vx+dy*f.vy
 local z=f.a.z+(f.b.z-f.a.z)*math.max(0,math.min(1,x/f.L))
 return {x=x,y=y,z=p.z-z}
end
function G.world(f,x,y,z)
 return {x=f.a.x+f.ux*x+f.vx*y,y=f.a.y+f.uy*x+f.vy*y,
 z=f.a.z+(f.b.z-f.a.z)*math.max(0,math.min(1,x/f.L))+(z or 0)}
end
function G.inBounds(f,p,margin)
 margin=margin or 0
 local q=G.project(f,p)
 return q.x>=f.xmin-margin and q.x<=f.xmax+margin and q.y>=f.ymin-margin and q.y<=f.ymax+margin and q.z>=-2 and q.z<=7
end
-- A goal is only an outward segment crossing from the play side, through the mouth
-- and low enough to be in the goal. Blue attacks Red's line, Red attacks Blue's.
function G.cross(f,prior,current)
 local a,b=G.project(f,prior),G.project(f,current)
 local plane,team
 if a.x>=0 and a.x<=f.L and b.x<0 then plane=0;team='red'
 elseif a.x>=0 and a.x<=f.L and b.x>f.L then plane=f.L;team='blue'
 else return nil end
 local t=(plane-a.x)/(b.x-a.x)
 if t<0 or t>1 then return nil end
 local y=a.y+(b.y-a.y)*t;local z=a.z+(b.z-a.z)*t
 if math.abs(y)>f.goalWidth/2 or z< -0.35 or z>2.8 then return nil end
 return team
end
function G.continuous(prior,current,dt,speed)
 if type(dt)~='number' or dt<=0 or dt>600 or type(speed)~='number' or speed~=speed or speed<0 or speed>100 then return false end
 local delta=G.dist(prior,current)
 -- Reject a discontinuous sample or an implausible relocation. No inferred goal across a missing sample.
 return delta<=math.min(50*dt/1000+2,speed*dt/1000+2.5)
end
return G
