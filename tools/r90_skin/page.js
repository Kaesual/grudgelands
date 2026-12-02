'use strict';
const el = id => document.getElementById(id);
const data = JSON.parse(el('data').textContent);
const names = {worm:'Suturemaw',brood:'Cradleback'};
function pair(section, key) {
  const block = document.createElement('div');
  block.className = 'pair';
  const heading = document.createElement('h3');
  heading.textContent = names[key];
  const plates = document.createElement('div');
  plates.className = 'plates';
  const slots = [];
  for (let i = 0; i < 2; i++) {
    const figure = document.createElement('figure');
    const image = document.createElement('img');
    image.width = 400;
    image.height = 302;
    const caption = document.createElement('figcaption');
    figure.append(image,caption);
    plates.append(figure);
    slots.push({image, caption});
  }
  block.append(heading,plates);
  el(section).append(block);
  return slots;
}
const models = Object.keys(names).map(key => ({
  key, skins:pair('gallery',key), profiles:pair('profiles',key)
}));
function show(slot, src, label, alt) {
  slot.image.src = src;
  slot.image.alt = alt;
  slot.caption.textContent = label;
}
function update(){
  const chosen = document.querySelector('input[name="skin"]:checked');
  const skin = chosen.value, title = chosen.parentElement.textContent.trim();
  const pose = el('pose').value, light = el('light').value, ground = el('ground').value;
  el('family').src = data.family[skin];
  el('skin-title').textContent = title;
  el('note').textContent = data.notes[skin];
  for (const {key,skins,profiles} of models) {
    ['current',skin].forEach((name,i) => {
      const label = i ? title : 'First-test texture';
      show(skins[i],data.plates[[name,key,pose,light].join('/')],label,
           [names[key],label,pose,light].join(', '));
    });
    ['before','rooted'].forEach((name,i) => {
      const label = i ? 'Rooted' : 'Previous mesh';
      show(profiles[i],data.profile[[key,ground,name].join('/')],label,
           [names[key],label,'profile',ground].join(', '));
    });
  }
}
document.addEventListener('change',update);
update();
