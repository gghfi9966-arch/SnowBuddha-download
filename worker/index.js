const hex=b=>Array.from(new Uint8Array(b),v=>v.toString(16).padStart(2,'0')).join('')
const rand=n=>hex(crypto.getRandomValues(new Uint8Array(n)))
const hash=async s=>hex(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s)))
const json=(v,status=200)=>Response.json(v,{status,headers:{'Cache-Control':'no-store'}})
const fail=(s,error)=>json({ok:false,error},s)
async function api(r,db){
 const path=new URL(r.url).pathname, route=r.method+' '+path, now=Math.floor(Date.now()/1000)
 const q=(sql,...args)=>db.prepare(sql).bind(...args)
 if(route==='GET /health')return json({ok:!!await db.prepare("SELECT count(*) AS n FROM pairs WHERE a=''").first(),version:2})
 if(route==='GET /')return page(r)
 if(!['POST /pair/create','POST /pair/join','GET /pair/status','POST /pair/leave','GET /messages/latest','GET /messages','POST /messages'].includes(route))return fail(404,'Нет такого запроса')
 const pairing=route==='POST /pair/create'||route==='POST /pair/join'
 if(pairing||route==='POST /messages'){
 const k=await hash((r.headers.get('cf-connecting-ip')||'shared')+(pairing?'pair':'send')+Math.floor(now/600))
 const v=await q('INSERT INTO limits VALUES(?,?,1) ON CONFLICT(k) DO UPDATE SET count=limits.count+1 RETURNING count',k,now+600).first()
 if(v.count>(pairing?35:100))return fail(429,'Попробуйте через 10 минут')
 if(v.count===1)await db.batch([q('DELETE FROM limits WHERE until<=?',now),q('DELETE FROM pairs WHERE expiry<=? AND b IS NULL',now)])
 }
 let body={}
 if(r.method==='POST'){
 if(!r.headers.get('content-type')?.includes('application/json'))return fail(415,'Требуется JSON')
 const max=pairing?1024:1900000
 if(Number(r.headers.get('content-length'))>max)return fail(413,'Слишком большой файл')
 const reader=r.body?.getReader(),decoder=new TextDecoder()
 let n=0,s=''
 if(reader)for(;;){const {done,value}=await reader.read();if(done)break;n+=value.length;if(n>max){await reader.cancel();return fail(413,'Слишком большой файл')}s+=decoder.decode(value,{stream:true})}
 try{body=JSON.parse(s||'{}')||{}}catch{return fail(400,'Проверьте данные')}
 }
 if(pairing){
 const token=rand(32),key=await hash(token)
 if(path==='/pair/create'){
 const invite=rand(6).toUpperCase()
 await q('INSERT INTO pairs(a,invite,expiry) VALUES(?,?,?)',key,invite,now+86400).run()
 return json({ok:true,token,invite,paired:false})
 }
 const code=String(body.code||'').trim().toUpperCase()
 if(!/^[A-F0-9]{12}$/.test(code))return fail(400,'Введите 12 символов кода')
 const row=await q('UPDATE pairs SET b=?,invite=NULL,expiry=NULL WHERE invite=? AND expiry>? AND b IS NULL RETURNING a',key,code,now).first()
 return row?json({ok:true,paired:true,token,invite:''}):fail(404,'Код истёк, уже использован или введён неверно')
 }
 const h=r.headers.get('authorization')||''
 if(!/^Bearer [a-f0-9]{64}$/.test(h))return fail(401,'Нет ключа пары')
 const key=await hash(h.slice(7))
 const p=await q('SELECT * FROM pairs WHERE a=? OR b=?',key,key).first()
 if(!p||(!p.b&&p.expiry<=now))return fail(401,'Связь с парой отсутствует')
 if(path==='/pair/status')return json({ok:true,paired:!!p.b,invite:p.invite||''})
 if(path==='/pair/leave'){
 await db.batch([q('DELETE FROM cards WHERE pair=?',p.a),q('DELETE FROM pairs WHERE a=?',p.a)])
 return json({ok:true,paired:false})}
 if(route==='POST /messages'){
 if(!p.b)return fail(409,'Ждём подключения партнёра')
 const image=body.image
 if(typeof image!=='string'||!image.startsWith('data:image/jpeg;base64,/9j/'))return fail(400,'Нужен JPEG')
 try{const jpg=atob(image.slice(23));if(jpg.length>1400000||!jpg.endsWith('\xff\xd9'))throw Error()}catch{return fail(400,'Некорректное изображение')}
 const id=rand(16)
 await q('INSERT INTO cards(pair,sender,id,created,image) VALUES(?,?,?,?,?) ON CONFLICT(pair,sender) DO UPDATE SET id=excluded.id,created=excluded.created,image=excluded.image',p.a,key,id,now,image).run()
 return json({ok:true,id,created:now})
 }
 if(path==='/messages/latest')return json({ok:true,...await q('SELECT id,created,image FROM cards WHERE pair=? AND sender<>?',p.a,key).first()})
 return json({ok:true,messages:(await q("SELECT id,created,image,CASE WHEN sender=? THEN 'outgoing' ELSE 'incoming' END AS direction FROM cards WHERE pair=? ORDER BY created DESC",key,p.a).all()).results})
}
export default {async fetch(r,env){try{return await api(r,env.DB)}catch{return fail(500,'Не удалось выполнить запрос')}}}
function page(r){return new Response(`<!doctype html><html lang="ru"><meta charset=utf-8><meta name=viewport content="width=device-width, initial-scale=1"><title>Между нами · Связь</title><style>
*{box-sizing:border-box}body{margin:0;min-height:100svh;display:grid;place-items:center;background:radial-gradient(ellipse at 70% 0,#ffdfdf,transparent 65%),#fff8f1;color:#461e36;font:17px/1.5 system-ui}main{width:min(510px,92vw);padding:30px 12px}h1{font-family:Georgia;font-size:clamp(38px,9vw,60px);letter-spacing:-2px;margin:10px 0}small{display:block;color:#785666;font-size:14px}button{width:100%;padding:16px;border:0;border-radius:20px;background:#a82d58;color:white;font:inherit;cursor:pointer;margin:14px 0}b{color:#94334f}svg{display:block;margin:auto}output{color:#34584a;display:block;font-weight:600}hr{border:0;border-top:1px solid #eacbd5;margin:24px 0}
</style><main><svg width="162" height="100" viewBox="0 0 162 100"><path fill="#f1a8b7" d="M66 92Q-10 60 11 26Q25 6 52 24Q70 -7 94 13Q116 40 66 92"/><path fill="#c53360" d="M97 91Q45 30 88 17Q109 10 119 35Q148 18 156 44Q163 73 97 91"/></svg>
<h1>Между нами</h1><output id="state">Проверяем связь…</output>
<p>Откройте вкладку <b>«Пара»</b> на обоих телефонах. На одном создайте приглашение, на другом введите код и нажмите «Присоединиться».</p>
<small>Если в приложении есть поле «Адрес вашего сервера», вставьте туда этот адрес на обоих телефонах.</small>
<button id="copy">Скопировать адрес сервера</button><small id="url" style="overflow-wrap:anywhere"></small>
<hr><small>Код действует 24 часа. Делитесь им только с партнёром. На сервере сохраняется одно последнее послание от каждого. Сквозного шифрования нет. Для удаления посланий с сервера нажмите «Разъединить пару» в приложении.</small></main>
<script>document.querySelector('#url').textContent=location.origin;document.querySelector('#copy').onclick=async function(){try{await navigator.clipboard.writeText(location.origin);this.textContent='Адрес скопирован'}catch{this.textContent='Выделите адрес под кнопкой'}};fetch('/health').then(r=>r.json()).then(r=>{if(!r.ok)throw Error();document.querySelector('#state').textContent='● Сервер доступен'}).catch(()=>document.querySelector('#state').textContent='Связь не установлена. Обновите страницу.')</script></html>`,{headers:{'content-type':'text/html;charset=UTF-8','cache-control':'no-store'}})}
