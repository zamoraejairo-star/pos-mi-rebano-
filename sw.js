/* Mi Rebaño: permite abrir el punto de venta sin internet. La página siempre se pide primero a la red. */
const C='posmr-2';
self.addEventListener('install',e=>{self.skipWaiting();e.waitUntil(caches.open(C).then(c=>c.add(new Request('./',{cache:'reload'}))))});
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x.startsWith('posmr-')&&x!==C).map(x=>caches.delete(x)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{const r=e.request,u=new URL(r.url);if(r.method!=='GET')return;
 if(r.mode==='navigate'&&/\/(index\.html)?$/.test(u.pathname)&&u.href.startsWith(self.registration.scope)){e.respondWith((async()=>{const c=await caches.open(C),k=new URL('./',self.registration.scope).href;try{const x=await Promise.race([fetch(r.url,{cache:'no-cache',credentials:'same-origin'}),new Promise((_,n)=>setTimeout(()=>n(new Error('lento')),6000))]);if(x.ok)c.put(k,x.clone());return x}catch{return await c.match(k)||Response.error()}})());return}
 if(u.host==='cdn.jsdelivr.net'||u.href.startsWith(self.registration.scope)&&/\/lector\.(js|wasm)$/.test(u.pathname))e.respondWith((async()=>{const c=await caches.open(C),h=await c.match(r.url);if(h)return h;const x=await fetch(r.url,{mode:'cors'});if(x.ok)c.put(r.url,x.clone());return x})())});
