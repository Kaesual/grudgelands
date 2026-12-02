'use strict';
const cast = JSON.parse(document.getElementById('data').textContent);
const el = id => document.getElementById(id);
let creature = cast[0];
let selected = 0;

function button(label, action) {
  const b = document.createElement('button');
  b.type = 'button';
  b.textContent = label;
  b.addEventListener('click', action);
  return b;
}
function label(text) {
  return text.replaceAll('_', ' ').replace(/^./, s => s.toUpperCase());
}
function show() {
  const light = el('lighting').value;
  const angle = el('angle').value;
  const mask = el('silhouette').checked;
  const pose = creature.clips[selected];
  const draftLight = light === 'lava' ? 'lava' : 'neutral';
  el('name').textContent = creature.name;
  el('family').textContent = creature.kind;
  el('budget').textContent = creature.verts.toLocaleString('en-US') + ' vertices · ' +
    creature.tris.toLocaleString('en-US') + ' triangles · ' + creature.bones + ' bones · ' + creature.texture_size + ' × ' + creature.texture_size;
  el('picked').src = creature.picked[angle][draftLight];
  el('picked').alt = 'Picked ' + creature.name + ' beside the scale figure';
  el('picked').closest('figure').classList.toggle('lava', draftLight === 'lava');
  el('posed').src = pose.views[angle][light];
  el('posed').alt = creature.name + ', ' + label(pose.name) + ', ' + angle + ' view';
  el('original-light').textContent = draftLight === 'lava' ? 'Lava' : 'Neutral';
  el('key-name').textContent = label(pose.name);
  el('frame').textContent = 'Frame ' + pose.still + ' · ' + pose.first + '–' + pose.last;
  el('cue').textContent = pose.cue;
  el('changes').textContent = creature.note;
  el('beside').textContent = creature.name;
  el('lineup').src = creature.family[light];
  el('lineup').alt = 'Lacquer Suturemaw, Wickling and '+creature.name+' at the same scale';
  el('family-stage').className = 'stage '+light;
  el('distance-label').textContent = 'At ' + creature.distance + ' nodes';
  el('stage').className = 'stage ' + light + (mask ? ' mask' : '') + (el('distance').checked ? ' far' : '');
  const distanceScale = 360 / (Math.tan(Math.PI/5) * creature.distance);
  el('stage').style.setProperty('--encounter-width', (400 * distanceScale / creature.scale) + 'px');
  for (const [i,b] of [...el('cast').children].entries())
    b.setAttribute('aria-pressed', cast[i] === creature);
  for (const [i,b] of [...el('poses').children].entries()) {
    b.setAttribute('aria-pressed', i === selected);
    b.querySelector('.thumb').className = 'thumb ' + light + (mask ? ' mask' : '');
    b.querySelector('img').src = creature.clips[i].views[angle][light];
  }
}
function choose(c) {
  creature = c;
  selected = 0;
  el('plateau').hidden = !c.plateau;
  if (c.plateau) el('plateau-image').src = c.plateau;
  el('poses').replaceChildren();
  c.clips.forEach((pose,i) => {
    const b = button('', () => { selected = i; show(); });
    const thumb = document.createElement('span');
    const img = document.createElement('img');
    img.alt = '';
    thumb.className = 'thumb';
    thumb.append(img);
    const caption = document.createElement('span');
    caption.className = 'clip-label';
    caption.textContent = label(pose.name);
    b.append(thumb, caption);
    el('poses').append(b);
  });
  show();
}
for (const c of cast) el('cast').append(button(c.name, () => choose(c)));
for (const id of ['angle','lighting','distance','silhouette']) el(id).addEventListener('change', show);
choose(creature);
