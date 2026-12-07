import http from 'node:http';
import {spawn} from 'node:child_process';
import path from 'node:path';
import os from 'node:os';
import {mkdtemp,readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
import {ASSETS,verifyPages} from '../scripts/build-pages.mjs';
const root=path.resolve(import.meta.dirname,'..');
await verifyPages(root);
const dist=path.join(root,'dist'),allowed=new Set(ASSETS);
const mime={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.mjs':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.webmanifest':'application/manifest+json','.svg':'image/svg+xml','.png':'image/png'};
const server=http.createServer(async(req,res)=>{
 try{
 const u=new URL(req.url,'http://127.0.0.1'),name=u.pathname==='/'?'index.html':u.pathname.slice(1);
 res.setHeader('Content-Security-Policy',"default-src 'self';script-src 'self';style-src 'self' 'unsafe-inline';connect-src 'none';img-src 'self' data: blob:;worker-src 'self';object-src 'none';base-uri 'none';frame-ancestors 'none'");
 res.setHeader('Cache-Control','no-store');res.setHeader('X-Content-Type-Options','nosniff');
 if(!allowed.has(name)){res.statusCode=404;res.end();return}
 res.setHeader('Content-Type',mime[path.extname(name)]);res.end(await readFile(path.join(dist,name)));
 }catch{res.statusCode=500;res.end()}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const base='http://127.0.0.1:'+server.address().port;
try{
 for(const name of ASSETS){const r=await fetch(base+'/'+name);assert.equal(r.status,200,name);assert.deepEqual(Buffer.from(await r.arrayBuffer()),await readFile(path.join(dist,name)))}
 console.log('PASS all 16 output assets served byte-identical');
 for(const name of ['.git/config','.ai/STATE.md','AGENTS.md','README.md','docs/3d-cash-manager-requirements.md','tests/pages-build.test.mjs','supabase/migrations/20261207042026_bdc_abandoned_receipt_cleanup.sql','supabase/functions/bdc-validate-receipt/index.ts','.env','scripts/build-pages.mjs']){const r=await fetch(base+'/'+name);assert.equal(r.status,404,name)}
 console.log('PASS internal paths unavailable from artifact server');
 const profile=await mkdtemp(path.join(os.tmpdir(),'kas3d-pages-browser-'));
 const chrome='C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
 const dom=await new Promise((resolve,reject)=>{const p=spawn(chrome,['--headless','--disable-background-networking','--disable-sync','--no-first-run','--disable-default-apps','--disable-extensions','--user-data-dir='+profile,'--virtual-time-budget=5000','--dump-dom',base+'/'],{windowsHide:true});let s='';p.stdout.on('data',x=>s+=x);p.stderr.resume();const timer=setTimeout(()=>{p.kill();reject(Error('Chrome timeout'))},25000);p.on('error',e=>{clearTimeout(timer);reject(e)});p.on('close',code=>{clearTimeout(timer);code===0?resolve(s):reject(Error('Chrome failed'))})});
 assert.match(dom,/Konfigurasi staging lokal belum tersedia/);
 assert.match(dom,/<section id="login" hidden/);
 console.log('PASS actual packaged app fails closed without runtime configuration');
}finally{server.close()}
