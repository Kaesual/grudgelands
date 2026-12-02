"use strict";
const assets=JSON.parse(document.querySelector("#assets").textContent);
for(const room of document.querySelectorAll(".room")) {
  const state={view:"quarter", light:"room", pose:room.querySelector("[data-pose]").dataset.pose};
  function update() {
    for(const el of room.querySelectorAll("button[data-field]")) {
      el.setAttribute("aria-pressed",String(el.value===state[el.dataset.field]));
    }
    for(const study of room.querySelectorAll(".study")) {
      const key=study.dataset.key, img=study.querySelector(".portrait");
      img.src=assets.views[key][state.view][state.light];
      const angle={quarter:"three-quarter",side:"side",front:"front"}[state.view];
      img.alt=study.dataset.name+", "+angle+" view in "+(state.light==="room"?"Expedition light":"neutral light")+", beside a level 60 Human";
    }
    for(const panel of room.querySelectorAll(".pose-panel")) panel.hidden=panel.dataset.pose!==state.pose;
  }
  room.addEventListener("click",event=>{
    const choice=event.target.closest("button[data-field]");
    if(choice) {state[choice.dataset.field]=choice.value; update();}
  });
  update();
}
const zoom=document.querySelector("#zoom");
document.addEventListener("click",event=>{
  const source=event.target.closest("button.expand");
  if(!source) return;
  const original=source.querySelector("img"), img=document.querySelector("#large");
  img.src=original.src; img.alt=original.alt;
  document.querySelector("#zoom-title").textContent=original.alt;
  zoom.showModal();
});
document.querySelector("#close").addEventListener("click",()=>zoom.close());
zoom.addEventListener("click",event=>{if(event.target===zoom) zoom.close();});
const texture=new Image();
texture.onload=()=>playProof(Uint8Array.from(atob(assets.model),c=>c.charCodeAt(0)),texture,assets.clips);
texture.src=assets.texture;
