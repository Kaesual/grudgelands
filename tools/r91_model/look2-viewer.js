'use strict';
// Scan-convert the decoded, skinned B3D triangles. All panels share the camera,
// lighting and integer playback frame. The viewer needs only a 2D canvas.
const $ = id => document.getElementById(id);
const study = JSON.parse($('data').textContent);
const W = $('before').width, H = $('before').height;
function unpack(value, Type) {
  return new Type(Uint8Array.from(atob(value), c => c.charCodeAt(0)).buffer);
}
function mesh(blob) {
  const bones=unpack(blob.bones,Uint8Array);
  return {pts:unpack(blob.points,Float32Array), normals:unpack(blob.normals,Float32Array), uv:unpack(blob.uv,Float32Array),
    tris:unpack(blob.tris,Uint16Array), bones,
    shade:new Float32Array(bones.length*3), screen:new Float32Array(bones.length*3)};
}
function texture(blob) {
  return {rgb:unpack(blob.rgb,Uint8Array), w:blob.w, h:blob.h};
}
function stage(canvas) {
  const ctx = canvas.getContext('2d');
  return {ctx, image:ctx.createImageData(W,H), z:new Float32Array(W*H)};
}
const panels = [stage($('before')),stage($('second')),stage($('after'))];
const hero = mesh(study.figure);
const identity = Float32Array.of(1,0,0,0, 0,1,0,0, 0,0,1,0);
let model, playerSkin, timer;
function camera() {
  const c = model.camera, full = $('focus').value === 'Full length';
  const wing = $('focus').value === 'Wing detail', face = $('focus').value === 'Face';
  const plumb = $('clip').value === 'plumb_drop';
  const y = full ? (plumb ? .2 : c.height) : (wing ? 4.0 : face ? c.face : c.chest);
  const a = study.angles[$('angle').value]*Math.PI/180, d = Number($('distance').value);
  const pitch = wing ? 0 : Math.asin((1.47-y)/d);
  const ca=Math.cos(a), sa=Math.sin(a), ce=Math.cos(pitch), se=Math.sin(pitch);
  const offset = full && c.figure ? .46 : 0;
  return {d,ca,sa,ce,se, x:(wing?-.90:0)-offset*ca, y, z:(wing?-1.12:face ? .28 : 0)+offset*sa,
    focal:H*.5/Math.tan((full?46:face?15:29)*Math.PI/360), figure:full?c.figure:0};
}
function project(m, matrices, at, cam, lateral, light) {
  const {pts,bones,normals,shade,screen} = m;
  for (let v=0; v<bones.length; v++) {
    const k=3*v, j=at+12*bones[v], x=pts[k], y=pts[k+1], z=pts[k+2];
    const px=matrices[j]*x+matrices[j+1]*y+matrices[j+2]*z+matrices[j+3] -cam.ca*lateral-cam.x;
    const py=matrices[j+4]*x+matrices[j+5]*y+matrices[j+6]*z+matrices[j+7]-cam.y;
    const pz=matrices[j+8]*x+matrices[j+9]*y+matrices[j+10]*z+matrices[j+11]+cam.sa*lateral-cam.z;
    // Camera space. Z points towards the eye.
    const across=-px*cam.ca+pz*cam.sa, forward=px*cam.sa+pz*cam.ca;
    const inv=1/(cam.d-py*cam.se-forward*cam.ce);
    screen[k]=W*.5+cam.focal*across*inv;
    screen[k+1]=H*.5-cam.focal*(py*cam.ce-forward*cam.se)*inv;
    screen[k+2]=inv;
    const nx=normals[k],ny=normals[k+1],nz=normals[k+2];
    const wx=matrices[j]*nx+matrices[j+1]*ny+matrices[j+2]*nz;
    const wy=matrices[j+4]*nx+matrices[j+5]*ny+matrices[j+6]*nz;
    const wz=matrices[j+8]*nx+matrices[j+9]*ny+matrices[j+10]*nz;
    const upright=wx*cam.sa+wz*cam.ca, norm=1/Math.hypot(wx,wy,wz);
    const sx=(-wx*cam.ca+wz*cam.sa)*norm, sy=(wy*cam.ce-upright*cam.se)*norm;
    const sz=(wy*cam.se+upright*cam.ce)*norm, fill=Math.max(0,sz);
    if (light==='Dark') {
      const rim=.23+.095*fill+.09*Math.pow(1-fill,3);
      shade[k]=rim; shade[k+1]=rim*.90; shade[k+2]=rim*.97;
    } else if (light==='Lava') {
      const under=Math.max(0,-.31*sx-.84*sy+.44*sz);
      shade[k]=.37+under; shade[k+1]=.28+.57*under; shade[k+2]=.29+.31*under;
    } else {
      const key=Math.max(0,-.50*sx+.66*sy+.55*sz), ambient=.45+.075*fill;
      shade[k]=ambient+.57*key; shade[k+1]=ambient*.94+.48*key; shade[k+2]=ambient*.88+.35*key;
    }
  }
}
function drawMesh(panel,m,tex) {
  const {shade,screen,uv,tris} = m, pixels = panel.image.data;
  for (let t=0; t<tris.length; t+=3) {
    const vi=tris[t], vj=tris[t+1], vk=tris[t+2], i=3*vi, j=3*vj, k=3*vk;
    const x0=screen[i], y0=screen[i+1], dx1=screen[j]-x0, dy1=screen[j+1]-y0;
    const dx2=screen[k]-x0, dy2=screen[k+1]-y0, area=dx1*dy2-dy1*dx2;
    const z0=screen[i+2], z1=screen[j+2], z2=screen[k+2];
    // Our camera basis reflects X, while pixel Y points down.
    if (area<.001 || Math.min(z0,z1,z2)<=0) continue;
    const xMin=Math.max(0,Math.floor(Math.min(x0,screen[j],screen[k])));
    const xMax=Math.min(W-1,Math.ceil(Math.max(x0,screen[j],screen[k])));
    const yMin=Math.max(0,Math.floor(Math.min(y0,screen[j+1],screen[k+1])));
    const yMax=Math.min(H-1,Math.ceil(Math.max(y0,screen[j+1],screen[k+1])));
    if (xMax<xMin || yMax<yMin) continue;
    const u0=uv[vi*2]*z0, u1=uv[vj*2]*z1, u2=uv[vk*2]*z2;
    const v0=uv[vi*2+1]*z0, v1=uv[vj*2+1]*z1, v2=uv[vk*2+1]*z2;
    for (let y=yMin; y<=yMax; y++) {
      const dy=y+.5-y0;
      for (let x=xMin; x<=xMax; x++) {
        const dx=x+.5-x0;
        const w1=(dx*dy2-dy*dx2)/area, w2=(dx1*dy-dy1*dx)/area, w0=1-w1-w2;
        if (w0<0 || w1<0 || w2<0) continue;
        const z=w0*z0+w1*z1+w2*z2, p=y*W+x;
        if (z<=panel.z[p]) continue;
        panel.z[p]=z;
        const tx=Math.floor((w0*u0+w1*u1+w2*u2)*tex.w/z);
        const ty=Math.floor((w0*v0+w1*v1+w2*v2)*tex.h/z);
        const src=(ty*tex.w+tx)*3, dst=p*4;
        const r=w0*shade[i]+w1*shade[j]+w2*shade[k];
        const g=w0*shade[i+1]+w1*shade[j+1]+w2*shade[k+1];
        const b=w0*shade[i+2]+w1*shade[j+2]+w2*shade[k+2];
        pixels[dst]=tex.rgb[src]*r; pixels[dst+1]=tex.rgb[src+1]*g;
        pixels[dst+2]=tex.rgb[src+2]*b; pixels[dst+3]=255;
      }
    }
  }
}
function draw() {
  const frame=Number($('frame').value), cam=camera(), light=$('light').value;
  $('stage').dataset.light=light;
  $('frameText').value=frame+' / '+$('frame').max;
  $('distanceText').value=cam.d.toFixed(1);
  const visible=model.meshes.length===2 ? [panels[0],panels[2]] : panels;
  for (const [i,p] of visible.entries()) {
    const earlier=i<visible.length-1, paid=$('clip').value==='paid';
    const tex=paid ? (earlier ? model.oldLit : model.lit) : (earlier ? model.oldSkin : model.skin);
    const m=model.meshes[i];
    p.image.data.fill(0); p.z.fill(0);
    const at=frame*12*model.bones;
    project(m,model.matrices,at,cam,0,light);
    drawMesh(p,m,tex);
    if (cam.figure) {
      project(hero,identity,0,cam,cam.figure,light);
      drawMesh(p,hero,playerSkin);
    }
    p.ctx.putImageData(p.image,0,0);
  }
}
function options(select, values) {
  select.replaceChildren(...values.map(v=>new Option(v.replaceAll('_',' '),v)));
}
function stop() { clearInterval(timer); timer=null; $('play').textContent='Play'; }
function selectClip() {
  stop();
  const c=model.clips[$('clip').value];
  $('frame').min=c.start; $('frame').max=c.end; $('frame').value=c.beat;
  if ($('focus').value==='Full length') {
    $('distance').value=$('clip').value==='plumb_drop' ? 10 : model.camera.distance;
  }
  draw();
}
function choose(index) {
  stop();
  model=study.cast[index];
  $('title').textContent=model.name;
  [...$('models').children].forEach((b,i)=>b.setAttribute('aria-pressed',String(i===index)));
  const boss=Boolean(model.camera.figure);
  $('stage').classList.toggle('pair',boss);
  $('second').parentElement.hidden=boss;
  $('middleHeading').hidden=boss;
  const labels=boss ? ['Step 4','','Step 5'] : ['First cast','Step 1','Step 2'];
  ['first','middle','current'].forEach((id,i)=>{
    $(id+'Caption').textContent=labels[i];
    $(id+'Heading').textContent=labels[i];
  });
  options($('angle'),Object.keys(study.angles).filter(a=>boss || a!=='Rear three-quarter'));
  $('angle').value=boss?'Back':'Front'; $('light').value='Torch'; $('focus').value=boss?'Full length':'Face';
  $('focus').querySelector('[value="Face"]').hidden=boss;
  $('focus').querySelector('[value="Wing detail"]').hidden=!boss;
  $('distance').value=boss?model.camera.distance:3;
  $('notes').replaceChildren(...model.notes.map(text=>{
    const li=document.createElement('li'); li.textContent=text; return li;
  }));
  $('counts').replaceChildren(...['Vertices','Triangles','Bones'].map((name,i)=>{
    const row=document.createElement('tr');
    for (const [j,text] of [name,...model.counts.map(c=>c[i].toLocaleString('en-US'))].entries()) {
      const cell=document.createElement(j?'td':'th'); cell.textContent=text; row.append(cell);
    }
    return row;
  }));
  $('source').textContent='Studio render · Full-length views at player eye height (1.47 nodes)'+(boss?' · Scale figure 1.68 nodes':'');
  const photos=[...model.shots, ...model.archive];
  $('photos').hidden=!photos.length;
  if (photos.length) {
    options($('shot'), photos.map((s,i)=>(i<model.shots.length?'Current':'Earlier')+' · '+s.label));
    $('shot').onchange=()=>{
      const i=$('shot').selectedIndex;
      $('photoCaption').textContent=photos[i].caption;
      $('pair').src=photos[i].src;
    };
    $('shot').onchange();
  }
  options($('clip'),Object.keys(model.clips));
  selectClip();
}
function init() {
  playerSkin=texture(study.figureSkin);
  for (const [i,row] of study.cast.entries()) {
    row.meshes=row.surfaces.map(mesh);
    row.matrices=unpack(row.poses,Float32Array);
    row.skin=texture(row.skin);
    if (row.oldSkin) row.oldSkin=texture(row.oldSkin);
    if (row.lit) {
      row.lit=texture(row.lit);
      row.oldLit=texture(row.oldLit);
    }
    const b=document.createElement('button');
    b.type='button'; b.textContent=row.name; b.onclick=()=>choose(i);
    $('models').append(b);
  }
  $('focus').onchange=()=>{
    $('distance').value=$('focus').value==='Full length' ? model.camera.distance : 3;
    draw();
  };
  $('clip').onchange=selectClip;
  for (const id of ['angle','light','distance']) $(id).oninput=draw;
  $('frame').oninput=()=>{stop(); draw();};
  $('play').onclick=()=>{
    if (timer) { stop(); return; }
    const c=model.clips[$('clip').value], started=performance.now();
    const first=c.loop && Number($('frame').value)<c.end ? Number($('frame').value) : c.start;
    $('play').textContent='Pause';
    const tick=()=>{
      const f=first+Math.floor((performance.now()-started)/50);
      $('frame').value=c.loop ? c.start+(f-c.start)%(c.end-c.start+1) : Math.min(f,c.end);
      draw();
      if (!c.loop && f>=c.end) stop();
    };
    timer=setInterval(tick,50); tick();
  };
  choose(study.cast.length-1);
}
init();
