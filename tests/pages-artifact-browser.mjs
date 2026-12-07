import http from 'node:http';
import {spawn} from 'node:child_process';
import path from 'node:path';
import os from 'node:os';
import {mkdtemp,readFile,copyFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
import {ASSETS,buildPages,verifyPages} from '../scripts/build-pages.mjs';
const source=path.resolve(import.meta.dirname,'..');
const root=await mkdtemp(path.join(os.tmpdir(),'kas3d-pages-browser-fixture-'));
for(const name of ASSETS)await copyFile(path.join(source,name),path.join(root,name));
await buildPages(root,{});
await verifyPages(root,{});
const dist=path.join(root,'dist'),allowed=new Set(ASSETS);
const h=await readFile(path.join(dist,'_headers'),'utf8');
const csp=h.match(/^  Content-Security-Policy: (.*)$/m)?.[1];
assert.ok(csp && csp.includes("connect-src 'none'"));
const mime={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.mjs':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.webmanifest':'application/manifest+json','.svg':'image/svg+xml','.png':'image/png'};
const server=http.createServer(async(req,res)=>{
 try{
 const u=new URL(req.url,'http://127.0.0.1'),name=u.pathname==='/'?'index.html':u.pathname.slice(1);
 res.setHeader('Content-Security-Policy',csp);
 res.setHeader('Cache-Control','no-store');res.setHeader('X-Content-Type-Options','nosniff');
 if(!allowed.has(name)){res.statusCode=404;res.end();return}
 res.setHeader('Content-Type',mime[path.extname(name)]);res.end(await readFile(path.join(dist,name)));
 }catch{res.statusCode=500;res.end()}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const base='http://127.0.0.1:'+server.address().port;
try{
 for(const name of ASSETS){const r=await fetch(base+'/'+name);assert.equal(r.status,200,name);assert.deepEqual(Buffer.from(await r.arrayBuffer()),await readFile(path.join(dist,name)))}
 console.log('PASS 16 browser assets served byte-identical with fail-closed CSP');
 for(const name of ['_headers','.git/config','.ai/STATE.md','AGENTS.md','README.md','docs/3d-cash-manager-requirements.md','tests/pages-build.test.mjs','supabase/migrations/20261207042026_bdc_abandoned_receipt_cleanup.sql','supabase/functions/bdc-validate-receipt/index.ts','.env','scripts/build-pages.mjs']){const r=await fetch(base+'/'+name);assert.equal(r.status,404,name)}
 console.log('PASS _headers and private internal paths not served');
 const profile=await mkdtemp(path.join(os.tmpdir(),'kas3d-pages-browser-profile-'));
 const chrome='C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
 const dom=await new Promise((resolve,reject)=>{const p=spawn(chrome,['--headless','--disable-background-networking','--disable-sync','--no-first-run','--disable-default-apps','--disable-extensions','--user-data-dir='+profile,'--virtual-time-budget=5000','--dump-dom',base+'/'],{windowsHide:true});let s='';p.stdout.on('data',x=>s+=x);p.stderr.resume();const timer=setTimeout(()=>{p.kill();reject(Error('Chrome timeout'))},25000);p.on('error',e=>{clearTimeout(timer);reject(e)});p.on('close',code=>{clearTimeout(timer);code===0?resolve(s):reject(Error('Chrome failed'))})});
 assert.match(dom,/Konfigurasi staging lokal belum tersedia/);
 assert.match(dom,/<section id="login" hidden/);
 console.log('PASS packaged Chrome app denies auth when hosted config absent');
}finally{server.close()}
