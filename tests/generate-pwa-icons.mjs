import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import {readFile,writeFile,mkdtemp} from 'node:fs/promises';
import {spawn} from 'node:child_process';
import assert from 'node:assert/strict';
const root=path.resolve(import.meta.dirname,'..');
const svg=await readFile(path.join(root,'icon.svg'),'utf8');
const page='<!doctype html><meta charset=utf-8><pre id="result">RUNNING</pre><script src="/render.js"></script>';
const render=`(async()=>{try{const im=new Image();im.src='/icon.svg';await im.decode();const r={};for(const n of [192,512]){const c=document.createElement('canvas');c.width=c.height=n;c.getContext('2d').drawImage(im,0,0,n,n);r[n]=c.toDataURL('image/png').split(',')[1]}document.getElementById('result').textContent=JSON.stringify(r)}catch(e){document.getElementById('result').textContent='FAIL '+e.message}})()`;
const server=http.createServer((req,res)=>{res.setHeader('Content-Security-Policy',"default-src 'self'; script-src 'self'; connect-src 'none'; img-src 'self'; object-src 'none'");if(req.url==='/'){res.setHeader('Content-Type','text/html; charset=utf-8');res.end(page)}else if(req.url==='/icon.svg'){res.setHeader('Content-Type','image/svg+xml');res.end(svg)}else if(req.url==='/render.js'){res.setHeader('Content-Type','text/javascript');res.end(render)}else{res.statusCode=404;res.end()}});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
try{const profile=await mkdtemp(path.join(os.tmpdir(),'kas3d-icon-'));const dom=await new Promise((resolve,reject)=>{const p=spawn('C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',['--headless','--disable-background-networking','--disable-sync','--no-first-run','--disable-extensions','--user-data-dir='+profile,'--virtual-time-budget=5000','--dump-dom','http://127.0.0.1:'+server.address().port+'/'],{windowsHide:true});let s='';p.stdout.on('data',x=>s+=x);p.stderr.resume();const t=setTimeout(()=>{p.kill();reject(Error('Chrome timeout'))},25000);p.on('error',e=>{clearTimeout(t);reject(e)});p.on('close',code=>{clearTimeout(t);code===0?resolve(s):reject(Error('Chrome failed'))})});const result=JSON.parse(dom.match(/<pre id="result">([^<]*)<\/pre>/)[1]);for(const n of [192,512]){const buf=Buffer.from(result[n],'base64');assert.equal(buf.subarray(0,8).toString('hex'),'89504e470d0a1a0a');assert.equal(buf.readUInt32BE(16),n);assert.equal(buf.readUInt32BE(20),n);await writeFile(path.join(root,'icon-'+n+'.png'),buf,{flag:'wx'});console.log('PASS icon '+n+'x'+n+' PNG, '+buf.length+' bytes')}}finally{server.close()}
