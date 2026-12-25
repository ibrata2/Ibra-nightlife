import fs from "node:fs";
import assert from "node:assert/strict";
function validate(a){
 const {capsuleRadius:r,capsuleHeight:h,maxStep:step,grid:g}=a.navigation;
 const support=p=>/^(foundation|entry_step|dance_floor|dj_stage|dj_stair_)/.test(p.n);
 const contains=(p,x,y)=>Math.abs(x-p.x)<=p.dx/2+.0001&&Math.abs(y-p.y)<=p.dy/2+.0001;
 const height=(x,y)=>Math.max(0,...a.staticParts.filter(p=>support(p)&&contains(p,x,y)).map(p=>p.z+p.dz/2));
 const hasObstacle=(parts,x,y,z)=>parts.some(p=>p.z+p.dz/2>z+step+.0001&&p.z-p.dz/2<z+h-.0001&&Math.abs(x-p.x)<p.dx/2+r&&Math.abs(y-p.y)<p.dy/2+r);
 const openParts=[...a.staticParts,...a.doors.flatMap(d=>d.leaves.map(l=>l.openBox))];
 const free=(x,y,z)=>!hasObstacle(openParts,x,y,z);
 const minx=-a.width/2-1.5,miny=-a.depth/2-1.5,nx=Math.round((a.width+3)/g)+1,ny=Math.round((a.depth+3)/g)+1;
 const grid=(x,y)=>[Math.round((x-minx)/g),Math.round((y-miny)/g)],world=(i,j)=>[minx+i*g,miny+j*g];
 const start=grid(0,-a.depth/2-1),seen=new Set([start.join(",")]),q=[start];
 for(let n=0;n<q.length;n++){let [i,j]=q[n], [x,y]=world(i,j),z=height(x,y);for(const [di,dj] of [[1,0],[-1,0],[0,1],[0,-1]]){let i2=i+di,j2=j+dj,k=`${i2},${j2}`;if(i2<0||j2<0||i2>=nx||j2>=ny||seen.has(k))continue;const [px,py]=world(i2,j2),pz=height(px,py);if(Math.abs(pz-z)<=step+.0001&&free(px,py,pz)){seen.add(k);q.push([i2,j2])}}}
 const near=(x,y,maxDistance,heightTarget=null)=>q.some(([i,j])=>{const [px,py]=world(i,j);return Math.hypot(px-x,py-y)<=maxDistance&&(heightTarget===null||Math.abs(height(px,py)-heightTarget)<.02)});
 const doors=a.doors.map(d=>{const [x,y]=d.center,z=height(x,y);return {id:d.id,openPass:free(x,y,z)&&near(x,y,.4),closedBlocks:hasObstacle(d.leaves.map(l=>l.closedBox),x,y,z)}});
 const rooms=a.rooms.map(r=>r.name==="DJ stage"?{name:r.name,reachable:near(1.75,r.y-.5,.45,.68)}:{name:r.name||r.id,reachable:near(r.x,r.y,1.5)});
 const shell=a.staticParts.some(p=>p.n==="foundation")&&a.staticParts.some(p=>p.n==="roof")&&a.staticParts.some(p=>p.n==="left")&&a.staticParts.some(p=>p.n==="right")&&a.staticParts.some(p=>p.n.startsWith("front"))&&a.staticParts.some(p=>p.n.startsWith("back"));
 return {name:a.title,shell,doors,rooms,reachableGridCells:q.length,passed:shell&&doors.every(d=>d.openPass&&d.closedBlocks)&&rooms.every(r=>r.reachable)};
}
for (const name of ["bar","disco","nightclub","hotel"]){
 const scene=JSON.parse(fs.readFileSync(new URL("./"+name+".scene.json",import.meta.url),"utf8"));
 for(const p of scene.staticParts){assert([p.x,p.y,p.z,p.dx,p.dy,p.dz].every(Number.isFinite));assert(p.dx>0&&p.dy>0&&p.dz>0);}
 const result=validate(scene);assert(result.passed,JSON.stringify(result));console.log(JSON.stringify(result));
 for(const pose of ["open","closed"]){const obj=fs.readFileSync(new URL("./"+name+"-"+pose+".obj",import.meta.url),"utf8");const expected=scene.staticParts.length+scene.doors.reduce((sum,d)=>sum+d.leaves.length,0);assert.equal(obj.match(/^o /gm).length,expected);assert.equal(obj.match(/^v /gm).length,expected*8);assert.equal(obj.match(/^f /gm).length,expected*12);}
}
console.log("PASS: four enclosed building shells, all door states and room/stage paths; both OBJ views match scene counts.");
