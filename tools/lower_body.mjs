// Rebuild the runtime lower-body skin without overwriting Striker.blend or striker.json.
// Run node tools/lower_body.mjs from the repository root. Coordinates are in metres.
import { readFileSync, writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const source = JSON.parse(readFileSync('striker.json','utf8'));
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
  // Loft through a common knee ring. Model the patella in front and the calf to the rear.
  const profile=(id,index)=>[source[id].v[N*index][0],-source[id].v[N*index+8][2]];
  let previous;
  for(const [length,x,z,back,w] of [
    [.148,.083,.089,0,0],[.187,...profile('thigh',3),0,0],
    [.247,...profile('thigh',4),-.002,0],[.350,...profile('thigh',5),-.002,0],
    [.396,.056,.061,-.004,.08],[.425,.055,.060,-.006,.30],
    [.442,.054,.060,-.006,.50],[.462,.052,.056,-.004,.75],
    [.483,.051,.054,.001,.95],[.510,.055,.061,.008,1],
    [.564,.060,.068,.013,1],[.599,.059,.067,.013,1],
    [.663,...profile('calf',5),.008,1],[.758,...profile('calf',6),.002,1],
    [.840,...profile('calf',7),0,1],[.866,...profile('calf',8),0,1]
  ]){
    const next=ring((j,a)=>skin.vertex([.098*s+x*Math.cos(a),-length,back+z*Math.sin(a)],
      {[thigh]:1-w,[shin]:w}));
    if(previous) skin.join(previous,next);
    previous=next;
  }
}
cloth.finish(3);
skin.finish(4);
writeFileSync('lower_body.json',JSON.stringify(out)+'\n');
