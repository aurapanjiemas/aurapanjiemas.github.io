// Menu utama untuk semua halaman awam. Ubah senarai MENU di bawah sahaja; telefon dan laptop ikut sendiri.
// Setiap item: [nama, pautan] atau [nama, [subitem...]]. Untuk kejohanan baharu, tambah satu baris dalam KMT.
(()=>{
 const MENU=[
  ['Laman utama','/#'],
  ['Kelab',[
   ['Tentang APE','/#kelab'],
   ['AJK','/#ajk'],
   ['Pendaftaran PJS','/#pjs']]],
  ['Keahlian',[
   ['Kelebihan Ahli','/#manfaat'],
   ['Cara Daftar','/#sop'],
   ['Senarai Ahli','/senarai-ahli.html']]],
  ['KMT',[
   ['KMTK 2027','/#kmtk'],
   ['KMT Kedah 2026',[
    ['Semua maklumat','/kmt-kedah.html'],
    ['Keputusan LIVE','/kmt-kedah.html#keputusan'],
    ['Tentatif','/kmt-kedah.html#tentatif'],
    ['Pemanah APE','/kmt-kedah.html#ape'],
    ['Sasaran','/kmt-kedah.html#sasaran'],
    ['Pemarkahan','/kmt-kedah.html#markah'],
    ['Parkir, makanan, tandas','/kmt-kedah.html#kemudahan']]]]]
 ]
 const laluan=location.pathname.replace(/index\.html$/,'').replace(/^(\/.+?)(\.html)?$/,'$1.html')
 const kini=p=>(p==='/#'?'/':p)===laluan
 const adaKini=x=>Array.isArray(x[1])?x[1].some(adaKini):kini(x[1])
 const pautan=([n,p])=>'<a href="'+p+'"'+(kini(p)?' aria-current=page':'')+'>'+n+'</a>'
 const anak='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m6 9 6 6 6-6"/></svg>'
 const logo='<a class=logo href="/#" aria-label="APE, laman utama"><img src="/logo.png" alt="" width=48 height=48>APE</a>'
 // Laptop: senarai jatuh. Subkumpulan dipaparkan terus dalam panel yang sama.
 const lebar=MENU.map((x,i)=>Array.isArray(x[1])
  ?'<div class=kump><button type=button aria-expanded=false aria-controls=panel'+i+(adaKini(x)?' class=sini':'')+'>'+x[0]+anak+'</button><div class=panel id=panel'+i+' hidden>'
   +x[1].map(y=>Array.isArray(y[1])?'<div class=subkump><b>'+y[0]+'</b>'+y[1].map(pautan).join('')+'</div>':pautan(y)).join('')+'</div></div>'
  :pautan(x)).join('')
 // Telefon: laci dari kiri dengan kumpulan yang boleh dibuka. Kumpulan halaman semasa terbuka sendiri.
 const laci=s=>s.map(x=>Array.isArray(x[1])?'<details'+(adaKini(x)?' open':'')+'><summary>'+x[0]+anak+'</summary><div>'+laci(x[1])+'</div></details>':pautan(x)).join('')

 const gaya=document.createElement('style')
 gaya.textContent=`
:root{scroll-padding-top:88px}:root:has(#laci[open]){overflow:hidden}
#menu{position:sticky;top:0;z-index:30;display:flex;align-items:center;gap:24px;min-height:76px;padding:8px 7%;background:#09251e;color:#fff;box-shadow:0 1px 0 #ecca8433}
#menu *,#laci *{box-sizing:border-box}
#menu a,#menu button,#laci a,#laci button,#laci summary{font:600 15px/1.35 system-ui;color:inherit;text-decoration:none;cursor:pointer}
#menu button,#laci button{background:none;border:0;padding:0;margin:0}
#menu .logo,#laci .logo{display:flex;align-items:center;gap:10px;color:#f3cd83;font:bold 26px Georgia;letter-spacing:3px}
#menu .logo img,#laci .logo img{width:48px;height:48px;object-fit:contain}
#menu svg,#laci svg{width:18px;height:18px;flex:none;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;transition:transform .15s}
#menu .lebar{display:flex;align-items:center;gap:4px;margin-left:auto}
#menu .lebar>a,#menu .kump>button{display:flex;align-items:center;gap:6px;min-height:44px;padding:0 14px;border-radius:7px;white-space:nowrap}
#menu .lebar>a:hover,#menu .kump>button:hover,#menu .kump>button[aria-expanded=true]{background:#123e30}
#menu .lebar>[aria-current],#menu .sini{color:#efc16c}
#menu [aria-expanded=true] svg,#laci [open]>summary svg{transform:rotate(180deg)}
#menu .kump{position:relative}
#menu .panel{position:absolute;top:calc(100% + 8px);right:0;min-width:240px;max-height:calc(100vh - 92px);overflow:auto;padding:8px;background:#fffdf6;color:#132f26;border:1px solid #d7c9aa;border-radius:10px;box-shadow:0 12px 32px #0005}
#menu .panel[hidden]{display:none}
#menu .panel a{display:block;padding:11px 12px;border-radius:6px}
#menu .panel a:hover{background:#eae7db}#menu .panel [aria-current]{background:#f3e3bf}
#menu .subkump{margin-top:8px;padding-top:12px;border-top:1px solid #d7c9aa}
#menu .subkump b{display:block;padding:0 12px 4px;font:700 14px system-ui;color:#7d531b}
#menu .subkump a{font-weight:500;padding-block:8px}
#menu .portal{display:flex;align-items:center;min-height:44px;padding:0 18px;border:1px solid #ecca84;border-radius:7px;color:#ffda91;white-space:nowrap}
#menu .portal:hover{background:#ffdb91;color:#102b22}
#menu .buka{display:none}
#menu :focus-visible,#laci :focus-visible{outline:3px solid #efc16c;outline-offset:2px}#menu .panel :focus-visible{outline-color:#b57a1e;outline-offset:-2px}
#laci{position:fixed;inset:0 auto 0 0;width:min(330px,86vw);height:100vh;height:100dvh;max-width:none;max-height:none;margin:0;padding:0;border:0;border-radius:0;background:#09251e;color:#fff;overflow:hidden}
#laci[open]{display:flex;flex-direction:column}#laci::backdrop{background:#051c19bc}
#laci .atas{display:flex;align-items:center;justify-content:space-between;min-height:68px;padding:8px 8px 8px 20px;border-bottom:1px solid #ecca8433}
#laci .tutup{display:grid;place-items:center;width:48px;height:48px}#laci .tutup svg,#menu .buka svg{width:26px;height:26px}
#laci .isi{flex:1;overflow-y:auto;overscroll-behavior:contain;padding:8px 12px}
#laci .isi a,#laci summary{display:flex;align-items:center;justify-content:space-between;min-height:50px;padding:8px 12px;border-radius:7px;font-size:17px;list-style:none}
#laci summary::-webkit-details-marker{display:none}
#laci details>div{margin:0 0 8px 12px;padding-left:8px;border-left:1px solid #ecca8455}
#laci details details>div{margin-bottom:0}
#laci details a,#laci details summary{min-height:46px;font-size:16px;font-weight:500}
#laci .isi a:active,#laci summary:active{background:#123e30}
#laci .isi [aria-current]{background:#efc16c;color:#102b22}
#laci .kaki{padding:14px 20px calc(14px + env(safe-area-inset-bottom));border-top:1px solid #ecca8433}
#laci .kaki a{display:flex;align-items:center;justify-content:center;min-height:50px;border-radius:7px;background:#efc16c;color:#102b22;font-size:16px}
@media(max-width:860px){:root{scroll-padding-top:78px}#menu{min-height:64px;padding:6px 16px 6px 6px;gap:4px}#menu .lebar{display:none}#menu .buka{display:grid;place-items:center;width:48px;height:48px}#menu .logo{font-size:23px;letter-spacing:2px;gap:8px}#menu .logo img{width:42px;height:42px}#menu .portal{margin-left:auto;padding:0 14px;font-size:14px}}
@media(prefers-reduced-motion:no-preference){#laci[open]{animation:laci .2s ease-out}@keyframes laci{from{transform:translateX(-100%)}}}
@media(prefers-reduced-motion:reduce){#menu svg,#laci svg{transition:none}}
@media print{#menu,#laci{display:none!important}}`
 document.head.append(gaya)
 document.currentScript.insertAdjacentHTML('afterend',
  '<div id=menu><button class=buka type=button aria-label="Buka menu" aria-haspopup=dialog><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 6h18M3 12h18M3 18h18"/></svg></button>'+logo
  +'<div class=lebar role=navigation aria-label="Menu utama">'+lebar+'</div><a class=portal href="/#portal">Portal Ahli</a></div>'
  +'<dialog id=laci aria-label="Menu"><div class=atas>'+logo+'<button class=tutup type=button aria-label="Tutup menu"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 5l14 14M19 5 5 19"/></svg></button></div>'
  +'<div class=isi role=navigation aria-label="Menu utama">'+laci(MENU)+'</div><div class=kaki><a href="/#daftar">Daftar Ahli</a></div></dialog>')

 const menu=document.getElementById('menu'),d=document.getElementById('laci'),butang=[...menu.querySelectorAll('.kump>button')]
 const set=(b,x)=>{b.setAttribute('aria-expanded',x);b.nextElementSibling.hidden=!x}
 const tutup=kecuali=>butang.forEach(b=>b!==kecuali&&set(b,false))
 butang.forEach(b=>b.onclick=()=>{tutup(b);set(b,b.getAttribute('aria-expanded')!=='true')})
 menu.querySelector('.buka').onclick=()=>d.showModal()
 d.querySelector('.tutup').onclick=()=>d.close()
 d.addEventListener('click',e=>{if(e.target===d||e.target.closest('a'))d.close()})
 document.addEventListener('click',e=>{
  if(!e.target.closest('.kump')||e.target.closest('.panel a'))tutup()
  // Portal dan borang perlu boleh dibuka semula walaupun alamat sudah berakhir dengan # yang sama.
  const a=e.target.closest('#menu a,#laci a')
  if(a&&a.hash&&a.href===location.href)dispatchEvent(new HashChangeEvent('hashchange'))
 })
 document.addEventListener('keydown',e=>{if(e.key!=='Escape')return;const b=butang.find(b=>b.getAttribute('aria-expanded')==='true');if(b){set(b,false);b.focus()}})
 menu.addEventListener('focusout',e=>{if(e.relatedTarget&&!e.relatedTarget.closest('.kump'))tutup()})
 matchMedia('(min-width:861px)').addEventListener('change',e=>{if(e.matches&&d.open)d.close()})
})()
