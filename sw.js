const PREFIXO='lista-familia-', CACHE=PREFIXO+'2';
const ARQ=['./','index.html','catalogo.js','lojas.js','leaflet.js','leaflet.css','config.js','manifest.webmanifest','icon-180.png','icon-512.png'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(CACHE).then(c=>c.addAll(ARQ.map(u=>new Request(u,{cache:'reload'})))).then(()=>self.skipWaiting()))});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(n=>n.startsWith(PREFIXO)&&n!==CACHE).map(n=>caches.delete(n)))).then(()=>self.clients.claim()))});
self.addEventListener('fetch',e=>{
  const r=e.request;
  if(r.method!=='GET'||new URL(r.url).origin!==location.origin) return;
  const guardado=async()=>{const c=await caches.open(CACHE);return (await c.match(r,{ignoreSearch:true}))||(r.mode==='navigate'?c.match('index.html'):undefined)};
  const rede=fetch(r,{cache:'no-cache'}).then(async x=>{if(x.ok){const c=await caches.open(CACHE);await c.put(r,x.clone())}return x});
  e.waitUntil(rede.catch(()=>{}));
  // Rede primeiro; se demorar mais de 3 s (ou falhar), usa a cópia do celular.
  e.respondWith((async()=>{
    const lento=new Promise(ok=>setTimeout(ok,3000));
    const x=await Promise.race([rede.catch(()=>null),lento]);
    if(x&&x.ok) return x;
    return (await guardado())||rede;
  })());
});
