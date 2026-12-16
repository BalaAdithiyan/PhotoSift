const card = document.querySelector('#sample');
const result = document.querySelector('#result');
const messages = ['Queued for review. Nothing deleted.', 'Added to favorites.', 'Skipped for later.', 'Kept in your library.'];
let start;
function choose(index) {
  result.textContent = messages[index];
  if (!matchMedia('(prefers-reduced-motion: reduce)').matches) {
    const move = ['-45px,0','0,-35px','0,35px','45px,0'][index];
    card.animate([{transform:'translate('+move+')',opacity:.55},{transform:'none',opacity:1}],{duration:350});
  }
}
document.querySelectorAll('[data-act]').forEach(button => button.onclick=()=>choose(Number(button.dataset.act)));
card.onpointerdown = e => {
  card.setPointerCapture(e.pointerId);
  start=[e.clientX,e.clientY];
};
card.onpointercancel=()=>start=null;
card.onpointerup=e=>{
  if(!start)return;
  const x=e.clientX-start[0],y=e.clientY-start[1];
  start=null;
  if(Math.max(Math.abs(x),Math.abs(y))>28)choose(Math.abs(x)>Math.abs(y)?(x<0?0:3):(y<0?1:2));
};
