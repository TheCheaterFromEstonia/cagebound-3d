// Offline geometry sanity check. Reconstruct the authored trajectories against
// stationary hurt zones at typical spacing. This does not execute the Godot scene.
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const read = file=>readFileSync(file,'utf8');
const fighter=read('fighter.gd'), arena=read('arena.gd');
const rows=Array.from(fighter.split('const MOVES = [')[1].split('const LABELS')[0].matchAll(/\[([.\d,]+)\]/g),m=>m[1].split(',').map(Number));
const names=JSON.parse(fighter.match(/const LABELS = (.*)/)[1]);
const radii=fighter.match(/const HURT_RADII = \[(.*?)\]/)[1].split(',').map(Number);
assert.equal(rows.length,7);
for(const a of [names,arena.match(/var strength=\[(.*?)\]/)[1].split(','),arena.match(/var kind=\[(.*?)\]/)[1].split(','),read('opponent.gd').match(/var weights := \[(.*?)\]/)[1].split(',')])assert.equal(a.length,rows.length);
assert(rows[2][0]>rows[5][0] && rows[3][0]>rows[2][0]);
assert(rows[6][1]>rows[5][1] && rows[6][2]>rows[5][2]);
const add=(a,b)=>a.map((n,i)=>n+b[i]),mul=(a,n)=>a.map(x=>x*n),sub=(a,b)=>add(a,mul(b,-1));
const dot=(a,b)=>a.reduce((s,n,i)=>s+n*b[i],0), len=a=>Math.hypot(...a), unit=a=>mul(a,1/len(a));
const mix=(a,b,t)=>add(a,mul(sub(b,a),t)), clamp=(x,l=0,h=1)=>Math.max(l,Math.min(x,h));
const {sin,cos,sqrt}=Math;
const rx=([x,y,z],a)=>[x,y*cos(a)-z*sin(a),z*cos(a)+y*sin(a)];
const ry=([x,y,z],a)=>[x*cos(a)+z*sin(a),y,z*cos(a)-x*sin(a)];
const rz=([x,y,z],a)=>[x*cos(a)-y*sin(a),x*sin(a)+y*cos(a),z];
const smooth=(a,b,x)=>{const t=clamp((x-a)/(b-a));return t*t*(3-2*t)};
function solve(root,goal,pole,l,r) {
  const axis=unit(sub(goal,root)),d=clamp(len(sub(goal,root)),sqrt(l*l+r*r+2*l*r*cos(145*Math.PI/180)),l+r-.002);
  const along=(l*l-r*r+d*d)/(2*d), bend=unit(sub(pole,mul(axis,dot(pole,axis))));
  const joint=add(root,add(mul(axis,along),mul(bend,sqrt(l*l-along*along))));
  const end=add(root,mul(axis,d));
  return {joint,end,dir:unit(sub(end,joint)),flex:Math.acos(dot(unit(sub(joint,root)),unit(sub(end,joint))))*180/Math.PI};
}
function sample(id,u,distance,low){
  const high=id===6,hook=id<4,rear=id!==2,s=rear?1:-1;
  const w=(a,b,c,d)=>smooth(a,b,u)*(1-smooth(c,d,u));
  const drive=w(.08,.95,1.03,1.96),load=w(0,.27,.27,.75),ch=w(.08,.64,1.27,2.13);
  const yaw=-.32+s*(drive*(hook?(rear?.97:.47):1.63)-load*.2);
  const level=low?drive:0;
  const center=[0,.819-level*.110,.002-drive*(hook?.172:.14)+.038*load];
  if(!hook){
    center[0]-=.143*ch;center[1]+=(high?.078:.045)*ch;center[2]-=.182*ch;
    const hip=add(center,ry(rz([.098,0,0],high?.28*ch:0),yaw));
    const turn=w(high?.52:.46,1.09,1.12,1.76),angle=1.47-1.75*turn;
    const radius=.43+((high?.556:.825)-.43)*w(.54,.97,1.11,1.57);
    const height=-.30+((high?.642:.26)+.30)*w(high?.25:.32,high?.79:.90,1.16,1.73);
    const leg=solve(hip,mix([.174,.044,.208],add(hip,[sin(angle)*radius,height,-cos(angle)*radius]),ch),
      mix([sin(.53),0,-cos(.53)],[-cos(angle),.62,-sin(angle)],ch),.442,.410);
    return {points:[mix(leg.end,leg.joint,.42),mix(leg.end,leg.joint,.19),leg.end,add(leg.end,mul(leg.dir,.078))],flex:leg.flex};
  }
  for(const sign of [-1,1]){
    const plant=[.174*sign,.044+(sign>0?(rear?.056:.026)*drive:0),sign>0?.208:-.218-.069*drive];
    const [x,,z]=sub(add(center,ry([sign*.098,0,0],yaw)),plant);
    center[1]=Math.min(center[1],plant[1]+sqrt(.829**2-x*x-z*z));
  }
  const twist=-.38+s*(w(.15,1.07,1.09,1.93)*(rear?1.57:.79)-load*.25);
  const chest=p=>add(add(center,[0,.045,0]),ry(rx(p,-.15-.16*level-.09*drive),twist));
  const shoulder=chest([.194*s,.488,0]),start=add(chest([0,.627,-.012]),[.145*s,rear?-.098:-.136,rear?-.213:-.331]);
  const sweep=smooth(.32,1.18,u),theta=1.02-1.44*sweep,radius=clamp(distance-.66,.302,.408);
  const goal=add(shoulder,[s*sin(theta)*radius,0,-cos(theta)*radius]);
  goal[1]=(low?1.216:1.636)-.065-.068*(1-sweep);
  const arm=solve(shoulder,mix(start,goal,w(.04,.65,1.06,1.85)),mix([.285*s,-1,.18],[s,low?-.15:.14,.03],w(.12,.75,1.05,1.77)),.315,.269);
  return {points:[add(arm.end,mul(arm.dir,.102))],flex:arm.flex};
}
function trial(id,d,low,hz){
  const facing=p=>add([0,.864,-d],ry(ry(rx(p,-.15),-.38),Math.PI));
  const zones=[add(facing([0,.627,-.012]),ry(rx([0,.101,-.017],-.14),Math.PI-.38*.18)),facing([0,.39,-.012]),facing([0,.218,-.018])];
  let prev=sample(id,0,d,low).points;
  for(let tick=1;tick<=1.13*rows[id][3]*hz;tick++){
    const u=tick/(rows[id][3]*hz),{points,flex}=sample(id,u,d,low);
    let first=Infinity,hit=null;
    for(const [i,p] of points.entries()){
      const travel=sub(p,prev[i]),speed=len(travel)*hz;
      if(u<.49||speed<.48)continue;
      for(const [z,zone] of zones.entries()){
        const a=sub(prev[i],zone),reach=radii[z]+(id<4?.074:.06);
        const b=dot(a,travel),c=dot(a,a)-reach**2,q=dot(travel,travel),disc=b*b-q*c;
        const t=c<=0?0:disc>=0?(-b-sqrt(disc))/q:Infinity;
        if(t>=0&&t<=1&&t<first){first=t;hit={z,flex:Math.round(flex),tick,i,speed}}
      }
    }
    if(hit)return hit;
    prev=points;
  }
}
let errors=0;
for(const hz of [60,120])for(const [id,low] of [[2,false],[3,false],[2,true],[3,true],[5,false],[6,false]]){
  const tests=[.79,.9,1,1.05,1.15,1.25,1.65].map(d=>{
    const hit=trial(id,d,low,hz);
    const expected=low||id===5?'body':'head';
    if((id<4?d<=1.05:d>=1&&d<=1.15)&&(!hit||(hit.z===0)!==(expected==='head')))errors++;
    if(d===1.65&&hit)errors++;
    return d+'='+(hit?['H','C','B'][hit.z]+'/'+hit.flex:'-')
  });
  console.log(hz,names[id],low?'low':'',tests.join(' '));
}
assert.equal(errors,0,'Unexpected zone or range in offline reference poses');
