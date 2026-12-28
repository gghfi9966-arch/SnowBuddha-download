import {DatabaseSync} from 'node:sqlite'
import {readFileSync} from 'node:fs'
import worker from './worker/index.js'
import assert from 'node:assert/strict'
const db=new DatabaseSync(':memory:')
db.exec(readFileSync('drizzle/0000_sync.sql','utf8'))
const DB={prepare(sql){return {bind(...args){const s=db.prepare(sql);return {first:()=>s.get(...args),all:()=>({results:s.all(...args)}),run:()=>s.run(...args)}},first:()=>db.prepare(sql).get()}},batch:a=>a.map(x=>x.run())}
async function call(path,token,body,status=200){
const r=await worker.fetch(new Request('https://example.org/'+path,{method:body?'POST':'GET',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:body?JSON.stringify(body):undefined}),{DB})
const v=await r.json();assert.equal(r.status,status,path+': '+v.error);return v}
await call('health')
let a=await call('pair/create',null,{}),b=await call('pair/join',null,{code:a.invite})
await call('pair/join',null,{code:a.invite},404)
assert((await call('pair/status',a.token)).paired)
await call('messages/latest','fake',null,401)
const c=await call('pair/create',null,{})
const image='data:image/jpeg;base64,/9j/2Q=='
for(let [x,y] of [[a,b],[b,a],[a,b]]){
const sent=await call('messages',x.token,{image})
assert.equal((await call('messages/latest',y.token)).id,sent.id)
assert(!(await call('messages/latest',c.token)).image)}
assert.equal((await call('messages',a.token)).messages.length,2)
await call('pair/leave',a.token,{})
await call('pair/status',b.token,null,401)
assert.equal(db.prepare('select count(*) n from cards').get().n,0)
db.exec('UPDATE pairs SET expiry=0')
await call('pair/join',null,{code:c.invite},404)
console.log('PASS')
