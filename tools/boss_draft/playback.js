/* Reader for the one-buffer B3D written by rig.py. Absolute mesh-space vertices,
   parent-local keys and per-bone weights come from the embedded binary. */
function readB3D(bytes) {
  const d = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const int = o => d.getInt32(o, true), flt = o => d.getFloat32(o, true);
  const str = (o, e) => new TextDecoder().decode(bytes.subarray(o, e));
  const floats = (o, count) => Array.from({length: count}, (_, i) => flt(o + 4*i));
  const bones = [], vertices = [], triangles = [];
  let frames, fps, texture;
  function chunks(o, end, parent) {
    while (o < end) {
      const tag = str(o, o+4), start = o+8, stop = start+int(o+4);
      if (stop < start || stop > end) throw Error("Invalid B3D chunk length");
      if (tag === "BB3D") chunks(start+4, stop, -1);
      if (tag === "NODE") {
        const zero = bytes.indexOf(0, start);
        const index = bones.length;
        bones.push({name:str(start,zero), parent, bind:floats(zero+1,10), keys:[]});
        chunks(zero+41, stop, index);
      }
      if (tag === "TEXS") texture = str(start, bytes.indexOf(0,start));
      if (tag === "ANIM") { frames=int(start+4); fps=flt(start+8); }
      if (tag === "MESH") chunks(start+4, stop, parent);
      if (tag === "VRTS") {
        if (int(start)!==1 || int(start+4)!==1 || int(start+8)!==2) throw Error("Unexpected vertex layout");
        for (let p=start+12; p<stop; p+=32) {
          vertices.push({xyz:floats(p,3),uv:floats(p+24,2),weights:[]});
        }
      }
      if (tag === "TRIS") for (let p=start+4;p<stop;p+=12) triangles.push([int(p),int(p+4),int(p+8)]);
      if (tag === "BONE") {
        for (let p=start;p<stop;p+=8) vertices[int(p)].weights.push([parent,flt(p+4)]);
      }
      if (tag === "KEYS") {
        if (int(start)!==7) throw Error("Unexpected key format");
        for (let p=start+4;p<stop;p+=44) bones[parent].keys[int(p)-1] = floats(p+4,10);
      }
      o=stop;
    }
  }
  chunks(0,bytes.length,-1);
  // All bind rotations in this model are identity. Cache each influence's
  // bind-local position once. Keep the weight for the actual animated blend.
  for (const b of bones) {
    if (b.bind.slice(3).join()!=="1,1,1,1,0,0,0") throw Error("Unsupported non-translational bind pose");
    b.origin=b.bind.slice(0,3).map((v,i)=>v+(b.parent<0 ? 0 : bones[b.parent].origin[i]));
  }
  for (const v of vertices) {
    v.local=v.weights.map(([j,w])=>[j,w,v.xyz.map((p,i)=>p-bones[j].origin[i])]);
  }
  return {bones,vertices,triangles,frames,fps,texture};
}

// Row-major 3 x 4 affine transforms. B3D's stored quaternion is transposed
// relative to the usual active rotation matrix.
function keyMatrix(k) {
  const [tx,ty,tz,sx,sy,sz,w,x,y,z]=k;
  return [(1-2*(y*y+z*z))*sx,2*(x*y+z*w)*sy,2*(x*z-y*w)*sz,tx,
          2*(x*y-z*w)*sx,(1-2*(x*x+z*z))*sy,2*(y*z+x*w)*sz,ty,
          2*(x*z+y*w)*sx,2*(y*z-x*w)*sy,(1-2*(x*x+y*y))*sz,tz];
}
function compose(a,b) {
  const out=[];
  for(let i=0;i<12;i+=4) {
    for(let j=0;j<4;j++) out[i+j]=a[i]*b[j]+a[i+1]*b[4+j]+a[i+2]*b[8+j]+(j===3?a[i+3]:0);
  }
  return out;
}
function posedVertices(model, frame) {
  const matrices=[];
  for(const b of model.bones) {
    const local=keyMatrix(b.keys[frame] || b.bind);
    matrices.push(b.parent<0 ? local : compose(matrices[b.parent],local));
  }
  return model.vertices.map(v=>{
    const out=[0,0,0];
    for(const [bone,w,[x,y,z]] of v.local) {
      const m=matrices[bone];
      for(let i=0;i<3;i++) {
        const j=i*4;
        out[i]+=w*(x*m[j]+y*m[j+1]+z*m[j+2]+m[j+3]);
      }
    }
    return out;
  });
}

function playProof(bytes, atlas, clips) {
  const model=readB3D(bytes);
  const canvas=document.querySelector("#motion"), ctx=canvas.getContext("2d");
  const sampler=document.createElement("canvas");
  sampler.width=atlas.width; sampler.height=atlas.height;
  const pixels=sampler.getContext("2d");
  pixels.drawImage(atlas,0,0);
  const texture=pixels.getImageData(0,0,atlas.width,atlas.height).data;
  const width=canvas.width, height=canvas.height;
  const frameImage=ctx.createImageData(width,height);
  const depth=new Float32Array(width*height);
  const slider=document.querySelector("#scrub"), clipSelect=document.querySelector("#clip");
  const play=document.querySelector("#play");
  const sequence=[clips.Curl[0],clips.Dazed[1]];
  const range=()=>clipSelect.value==="Sequence"?sequence:clips[clipSelect.value];
  let frame=sequence[0], running=!matchMedia("(prefers-reduced-motion: reduce)").matches;
  let onscreen=false, handle=0, previous=0;
  function draw() {
    const posed=posedVertices(model,frame);
    const yaw=1.19, pitch=.12, zoom=6.5;
    const progress=Math.max(0,Math.min(1,(frame-clips.Roll[0])/(clips.Roll[1]-clips.Roll[0])));
    const sequenceView=clipSelect.value==="Sequence";
    let origin=sequenceView ? width*.79-progress*(2*Math.PI*9.85*zoom*Math.sin(yaw)) : width*.50;
    const wall=width*.79-2*Math.PI*9.85*zoom*Math.sin(yaw)-65;
    if(sequenceView && frame>=clips.Dazed[0]) {
      // Recoil while unfolding: the newly exposed snout still meets the wall.
      let left=Infinity;
      for(const [x,,z] of posed) left=Math.min(left,(x*Math.cos(yaw)-z*Math.sin(yaw))*zoom);
      origin=Math.max(origin,wall-left);
    }
    const projected=posed.map(([x,y,z])=>{
      const d=z*Math.cos(yaw)+x*Math.sin(yaw);
      return [origin+(x*Math.cos(yaw)-z*Math.sin(yaw))*zoom,
              height*.84-(y*Math.cos(pitch)-d*Math.sin(pitch))*zoom,d*Math.cos(pitch)+y*Math.sin(pitch)];
    });
    const buffer=frameImage.data;
    buffer.fill(0);
    depth.fill(-Infinity);
    for (const [i,j,k] of model.triangles) {
      const [a,b,c]=[projected[i],projected[j],projected[k]];
      const bx=b[0]-a[0], by=b[1]-a[1], cx=c[0]-a[0], cy=c[1]-a[1];
      const area=bx*cy-by*cx;
      if(area>=-.0001) continue;
      const [uv0,uv1,uv2]=[i,j,k].map(n=>model.vertices[n].uv);
      const ba=posed[j].map((v,l)=>v-posed[i][l]), ca=posed[k].map((v,l)=>v-posed[i][l]);
      const n=[ba[1]*ca[2]-ba[2]*ca[1],ba[2]*ca[0]-ba[0]*ca[2],ba[0]*ca[1]-ba[1]*ca[0]];
      const sun=Math.max(0,(-.48*n[0]+.83*n[1]+.63*n[2])/(1.15*Math.hypot(...n)));
      const light=.66+.47*sun;
      const xmax=Math.min(width-1,Math.ceil(Math.max(a[0],b[0],c[0])));
      const ymax=Math.min(height-1,Math.ceil(Math.max(a[1],b[1],c[1])));
      const xmin=Math.max(0,Math.floor(Math.min(a[0],b[0],c[0])));
      const ymin=Math.max(0,Math.floor(Math.min(a[1],b[1],c[1])));
      for(let y=ymin;y<=ymax;y++) for(let x=xmin;x<=xmax;x++) {
        const dx=x+.5-a[0], dy=y+.5-a[1];
        const u=(dx*cy-dy*cx)/area, v=(bx*dy-by*dx)/area;
        if(u<0 || v<0 || u+v>1) continue;
        const z=a[2]+u*(b[2]-a[2])+v*(c[2]-a[2]), index=y*width+x;
        if(z<=depth[index]) continue;
        depth[index]=z;
        const tx=Math.floor(atlas.width*(uv0[0]+u*(uv1[0]-uv0[0])+v*(uv2[0]-uv0[0])));
        const ty=Math.floor(atlas.height*(uv0[1]+u*(uv1[1]-uv0[1])+v*(uv2[1]-uv0[1])));
        const source=4*(ty*atlas.width+tx), dest=4*index;
        for(let q=0;q<3;q++) buffer[dest+q]=texture[source+q]*light;
        buffer[dest+3]=255;
      }
    }
    ctx.putImageData(frameImage,0,0);
    ctx.save();
    ctx.globalCompositeOperation="destination-over";
    const floor=Math.round(height*.84)+4;
    ctx.fillStyle="#444841";
    ctx.fillRect(0,floor,width,2);
    for(let x=26;x<width;x+=65) ctx.fillRect(x,floor,1,10);
    if(sequenceView) {
      ctx.fillStyle="#62665a";
      ctx.fillRect(wall-22,floor-83,22,83);
      ctx.fillStyle="#868673";
      ctx.fillRect(wall-3,floor-83,3,83);
    }
    ctx.restore();
    slider.value=frame;
    const name=Object.keys(clips).find(k=>frame>=clips[k][0] && frame<=clips[k][1]);
    document.querySelector("#frame").textContent=name+" · "+(frame-clips[name][0]+1)+" / "+(clips[name][1]-clips[name][0]+1);
  }
  function tick(now) {
    handle=0;
    if(!running || !onscreen || document.hidden) return;
    const steps=Math.floor((now-previous)*model.fps/1000);
    if(steps>0) {
      const [a,b]=range();
      frame=a+(frame-a+steps)%(b-a+1);
      previous+=steps*1000/model.fps;
      draw();
    }
    handle=requestAnimationFrame(tick);
  }
  function update() {
    cancelAnimationFrame(handle);
    previous=performance.now();
    play.textContent=running?"Pause":"Play";
    if(running && onscreen && !document.hidden) handle=requestAnimationFrame(tick);
  }
  function select() {
    const [a,b]=range();
    frame=a; slider.min=a; slider.max=b;
    draw(); update();
  }
  clipSelect.onchange=select;
  slider.oninput=()=>{frame=Number(slider.value);running=false;draw();update();};
  play.onclick=()=>{running=!running;update();};
  document.addEventListener("visibilitychange",update);
  new IntersectionObserver(([entry])=>{onscreen=entry.isIntersecting;update();}).observe(canvas);
  select();
}
