import http from 'node:http'
import {readFileSync} from 'node:fs'
import worker from './worker/index.js'
const schema=readFileSync(new URL('./drizzle/0000_sync.sql',import.meta.url),'utf8').replaceAll('CREATE TABLE ','CREATE TABLE IF NOT EXISTS ').replaceAll('CREATE INDEX ','CREATE INDEX IF NOT EXISTS ')
const local=process.env.LOCAL_TEST==='1'
let sql
if(local){
 const {DatabaseSync}=await import('node:sqlite')
 const db=new DatabaseSync(':memory:')
 db.exec(schema)
 sql=async(q,args)=>db.prepare(q).all(...args)
}else{
 if(!process.env.DATABASE_URL)throw Error('DATABASE_URL required')
 const {Pool}=await import('pg')
 const pg=new Pool({connectionString:process.env.DATABASE_URL,max:5})
 await pg.query(schema)
 sql=async(q,args)=>{let i=0;return (await pg.query(q.replaceAll('?',()=>'$'+(++i)),args)).rows}
}
const DB={prepare(q){
 function bind(...args){return {first:async()=>(await sql(q,args))[0],all:async()=>({results:await sql(q,args)}),run:()=>sql(q,args)}}
 return {bind,...bind()}
},batch:async ops=>{for(const op of ops)await op.run()}}
http.createServer(async(req,res)=>{
 try{
 let n=0,buf=[]
 for await(const chunk of req){n+=chunk.length;if(n>1900000){res.writeHead(413);res.end();return}buf.push(chunk)}
 const headers=new Headers(req.headers)
 headers.set('cf-connecting-ip',local?'local':(headers.get('x-forwarded-for')||'shared').split(',').pop().trim())
 const r=await worker.fetch(new Request('https://localhost'+req.url,{headers,method:req.method,body:n?Buffer.concat(buf):undefined}),{DB})
 res.writeHead(r.status,Object.fromEntries(r.headers))
 res.end(Buffer.from(await r.arrayBuffer()))
 }catch{res.writeHead(500,{'Content-Type':'application/json'});res.end('{"ok":false}')}
}).listen(Number(process.env.PORT||8787),local?'127.0.0.1':'0.0.0.0')
