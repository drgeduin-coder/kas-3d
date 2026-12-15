// Manual P06 test server. Serves only application files to this PC.
import http from 'node:http';
import path from 'node:path';
import {readFile} from 'node:fs/promises';
const root=path.resolve(import.meta.dirname,'..');
const key=process.env.KAS3D_LOCAL_PUBLISHABLE_KEY;
const api='http://127.0.0.1:54321';
if(!/^sb_publishable_[A-Za-z0-9_-]+$/.test(key??''))throw Error('A local publishable key is required');
delete process.env.KAS3D_LOCAL_PUBLISHABLE_KEY;
const allowed=new Set(['index.html','app.js','module-access.mjs','module-admin.mjs','bdc-ui.mjs','bdc-domain.mjs','bdc-correction.mjs','bdc-receipts.mjs','bdc-export.mjs','style.css','manifest.webmanifest','icon.svg','icon-192.png','icon-512.png','icon-maskable-512.png','sw.js','runtime-config.js']);
const mime={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.mjs':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.webmanifest':'application/manifest+json','.svg':'image/svg+xml','.png':'image/png'};
const server=http.createServer(async(req,res)=>{
 res.setHeader('Cache-Control','no-store');
 res.setHeader('X-Content-Type-Options','nosniff');
 res.setHeader('Referrer-Policy','no-referrer');
 res.setHeader('Content-Security-Policy',"default-src 'self'; script-src 'self' https://esm.sh; style-src 'self' 'unsafe-inline'; connect-src http://127.0.0.1:54321; img-src 'self' data: blob:; worker-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'");
 if(req.headers.host!=='127.0.0.1:8088'||!['GET','HEAD'].includes(req.method)){res.statusCode=403;res.end();return}
 try{const u=new URL(req.url,'http://127.0.0.1:8088'),f=u.pathname==='/'?'index.html':u.pathname.slice(1);
 if(!allowed.has(f)){res.statusCode=404;res.end();return}
 res.setHeader('Content-Type',mime[path.extname(f)]||'application/octet-stream');
 const body=f==='runtime-config.js'?'window.CASH_MANAGER_CONFIG = '+JSON.stringify({url:api,key})+';':await readFile(path.join(root,f));
 res.end(req.method==='HEAD'?undefined:body)
 }catch{res.statusCode=500;res.end('Local file unavailable')}
});
server.on('error',e=>{console.error('Local test server failed:',e.code||'unknown');process.exitCode=1});
server.listen(8088,'127.0.0.1',()=>console.log('P06 manual test server: http://127.0.0.1:8088/ (synthetic staging only)'));
