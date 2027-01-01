// Rebuild the runtime lower-body skin without overwriting Striker.blend or striker.json.
// Run node tools/lower_body.mjs from the repository root. Coordinates are in metres.
import { writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const N = 32, half = N/2;
const ring = fn => Array.from({length:N}, (_,j) => fn(j,2*Math.PI*j/N));
const round = v => Math.round(v*1e6)/1e6;
const diff = (a,b) => a.map((v,k)=>v-b[k]);
const cross = (a,b) => a.map((_,k)=>a[(k+1)%3]*b[(k+2)%3]-a[(k+2)%3]*b[(k+1)%3]);
const norm = v => v.map(x=>x/Math.hypot(...v));
const out = {};
// Bone order: pelvis, torso, left and right trouser legs, then thigh/shin pairs.
function surface(name) {
  const pos=[], normal=[], edges=new Map();
  const data=out[name]={v:[],n:[],i:[],bones:[],weights:[],trim:[]};
  function vertex(p,weights,trim=0) {
    const index=pos.length;
    pos.push(p);
    normal.push([0,0,0]);
    const pairs=Object.entries(weights);
    assert(pairs.length<=4 && Math.abs(pairs.reduce((s,[,w])=>s+w,0)-1)<1e-6);
    for(let i=0;i<4;i++){
      data.bones.push(Number(pairs[i]?.[0]??0));
      data.weights.push(pairs[i]?.[1]??0);
    }
    data.trim.push(trim);
    return index;
  }
  function triangle(a,b,c) {
    const n=cross(diff(pos[b],pos[a]),diff(pos[c],pos[a]));
    assert(Math.hypot(...n)>1e-8);
    for(const i of [a,b,c]) for(let k=0;k<3;k++) normal[i][k]+=n[k];
    for(const [u,v] of [[a,b],[b,c],[c,a]]){
      const key=[Math.min(u,v),Math.max(u,v)].join('/');
      if(edges.has(key)) assert.equal(edges.get(key),v-u,'seam winding');
      edges.set(key,edges.has(key)?0:u-v);
    }
    data.i.push(a,c,b); // Godot front faces are clockwise.
  }
  function join(a,b) {
    for(let j=0;j<N;j++){
      const k=(j+1)%N;
      triangle(a[j],a[k],b[j]);
      triangle(a[k],b[k],b[j]);
    }
  }
  function finish(boundaries) {
    assert.equal([...edges.values()].filter(Boolean).length,boundaries*N);
    data.v=pos.flat().map(round);
    data.n=normal.flatMap(norm).map(round);
    assert(data.n.every(Number.isFinite));
    console.log(name,pos.length,'vertices',data.i.length/3,'triangles',boundaries,'open garment or limb boundaries');
  }
  return {vertex,join,finish};
}
const cloth=surface('shorts');
let waist;
// One continuous waistband. The top follows the abdomen, fading into the pelvis at the seat.
for(const [y,x,z,torso,trim] of [
  [.122,.167,.118,1,0],[.117,.169,.120,1,0],[.097,.171,.122,.94,0],
  [.094,.172,.123,.91,.7],[.088,.173,.124,.84,.7],[.085,.173,.124,.80,0],
  [.053,.180,.134,.43,0],[.023,.191,.144,.16,0],[.002,.196,.146,0,0]
]){
  const row=ring((j,a)=>cloth.vertex([x*Math.cos(a),y,z*Math.sin(a)],{0:1-torso,1:torso},trim));
  if(waist) cloth.join(waist,row);
  waist=row;
}
// Share the actual crotch vertices between left and right. No caps at any joint.
const seam=[waist[8]];
for(let j=1;j<half;j++){
  const t=j*Math.PI/half;
  seam.push(cloth.vertex([0,.002-.096*Math.sin(t),.146*Math.cos(t)],{0:.56,2:.22,3:.22}));
}
seam.push(waist[24]);
const skin=surface('legs');
for(let side=0;side<2;side++){
  const s=2*side-1, cuff=2+side, thigh=4+2*side, shin=thigh+1;
  let row=ring(j=>side===1 ? (j<=8||j>=24?waist[j]:seam[j-8])
                            : (j>=8&&j<=24?waist[j]:seam[(40-j)%N]));
  for(const [length,x,z,weight,trim] of [
    [.099,.099,.115,.76,0],[.131,.100,.112,.95,0],[.167,.098,.107,1,0],
    [.171,.098,.107,1,.65],[.178,.098,.107,1,.65],[.181,.097,.106,1,0],
    [.180,.094,.103,1,0],[.174,.084,.093,1,0]
  ]){
    const next=ring((j,a)=>cloth.vertex([.098*s+x*Math.cos(a),-length,z*Math.sin(a)],
      {0:1-weight,[cuff]:weight},trim));
    cloth.join(row,next);
    row=next;
  }
  // Distances in mm from the hip. The common hinge is at 442 mm.
  // Last column transfers load gradually from thigh to shin.
  const stations = [
    [148,83,89,0,0],[180,88,96,0,0],[211,92,99,-1,0],
    [248,89,94,-2,0],[282,84,86,-2,0],[320,77,79,-3,0],
    [352,70,72,-4,.01],[383,61,64,-4,.06],[401,56,60,-4,.14],
    [421,56,58,-5,.29],[442,55,56,-6,.50],[459,53,54,-5,.72],
    [479,49,52,-2,.91],[500,51,55,4,1],[532,58,62,11,1],
    [565,63,69,16,1],[593,62,67,16,1],[622,57,62,14,1],
    [660,48,54,10,1],[706,39,45,6,1],[754,32,39,3,1],
    [790,30,36,1,1],[811,34,37,0,1],[834,32,39,0,1],[866,24,29,0,1]
  ];
  let previous;
  for(let i=0;i<stations.length-1;i++){
    const a=stations[i], b=stations[i+1];
    const steps=Math.ceil((b[0]-a[0])/11);
    for(let k=0;k<steps+Number(i===stations.length-2);k++){
      const t=k/steps;
      const [h,x,z,back,w]=a.map((p,j)=>p+(b[j]-p)*t);
      const g=(v,m,r)=>Math.exp(-(((v-m)/r)**2));
      const next=ring((j,angle)=>{
        const c=Math.cos(angle), f=-Math.sin(angle), outer=s*c;
        // Outer quad peaks high, inner teardrop lower. Avoid expanding the cuff.
        const lateral=g(outer,.78,.43)*g(h,274,64);
        const medial=g(outer,-.68,.37)*g(h,352,40);
        const quad=(9*lateral+10*medial)*Math.max(0,f+.38)
          +8*g(outer,.09,.38)*g(h,282,76)*Math.max(f,0);
        const patella=10*g(h,433,24)*g(outer,0,.55)*Math.max(f,0);
        const tibia=4*g(h,594,111)*g(outer,-.18,.24)*Math.max(f,0);
        // Paired calf heads and narrow Achilles tendon.
        const calf=(8*g(h,584,58)*g(outer,-.53,.39)
          +6*g(h,553,53)*g(outer,.56,.4))*Math.max(-f,0);
        const r=quad+patella+tibia+calf+5*g(h,764,47)*Math.max(-f,0)**9;
        return skin.vertex([.098*s+(x+r)*c/1000,-h/1000,(back-(z+r)*f)/1000],
          {[thigh]:1-w,[shin]:w});
      });
      if(previous) skin.join(previous,next);
      previous=next;
    }
  }
}
cloth.finish(3);
skin.finish(4);
writeFileSync('lower_body.json',JSON.stringify(out)+'\n');
