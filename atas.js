// Butang "Kembali ke atas" untuk semua halaman awam. Muncul selepas pelawat menatal ke bawah,
// dan duduk di atas footer supaya tidak menutup pautan di situ.
(()=>{
 const gaya=document.createElement('style')
 gaya.textContent='#atas{position:fixed;right:16px;bottom:16px;z-index:20;width:48px;height:48px;min-height:0;padding:0;display:flex;align-items:center;justify-content:center;border:2px solid #09251e;border-radius:50%;background:#efc16c;color:#102b22;cursor:pointer;box-shadow:0 3px 10px #0006}#atas[hidden]{display:none}#atas:hover{background:#ffdb91}#atas:focus-visible{outline:3px solid #b57a1e;outline-offset:3px}#atas svg{width:24px;height:24px;fill:none;stroke:currentColor;stroke-width:2.5;stroke-linecap:round;stroke-linejoin:round}@media print{#atas{display:none}}'
 document.head.append(gaya)
 const b=document.createElement('button'),kaki=document.querySelector('footer')
 b.id='atas';b.type='button';b.hidden=true;b.title='Kembali ke atas';b.setAttribute('aria-label','Kembali ke atas')
 b.innerHTML='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 20V4M5 11l7-7 7 7"/></svg>'
 b.onclick=()=>scrollTo({top:0,behavior:matchMedia('(prefers-reduced-motion:reduce)').matches?'auto':'smooth'})
 document.body.append(b)
 const papar=()=>{
  b.hidden=scrollY<400
  b.style.bottom=16+(kaki?Math.max(0,innerHeight-kaki.getBoundingClientRect().top):0)+'px'
 }
 addEventListener('scroll',papar,{passive:true});addEventListener('resize',papar);papar()
})()
