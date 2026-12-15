import test from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import os from 'node:os';
import {mkdtemp,copyFile,writeFile,mkdir,readFile,readdir} from 'node:fs/promises';
import {ASSETS,OUTPUT_FILES,buildPages,verifyPages} from '../scripts/build-pages.mjs';
const source=path.resolve(import.meta.dirname,'..');
async function fixture(omit){
 const root=await mkdtemp(path.join(os.tmpdir(),'kas3d-pages-test-'));
 for(const name of ASSETS)if(name!==omit)await copyFile(path.join(source,name),path.join(root,name));
 return root;
}
const preview={environment:'preview',hostname:'release-test.kas-3d.pages.dev',branch:'release-test',url:'https://syntheticfixture.supabase.co'};
const env={CF_PAGES:'1',CF_PAGES_BRANCH:preview.branch,CF_PAGES_URL:'https://abc123def.kas-3d.pages.dev',
 KAS3D_SUPABASE_URL:preview.url,KAS3D_SUPABASE_PUBLISHABLE_KEY:'sb_publishable_fixture'};
test('only 17 browser assets plus Cloudflare _headers, no internal SQL, secrets or tests',async()=>{
 const root=await fixture();
 for(const dir of ['supabase','docs','tests','.ai']){await mkdir(path.join(root,dir));await writeFile(path.join(root,dir,'private.txt'),'synthetic marker')}
 await writeFile(path.join(root,'.env'),'SYNTHETIC_MARKER=not-a-real-secret');
 const result=await buildPages(root,{});
 assert.equal(result.length,18);
 assert.deepEqual((await readdir(path.join(root,'dist'))).sort(),[...OUTPUT_FILES].sort());
 assert.deepEqual(await verifyPages(root,{}),result);
 assert.match(await readFile(path.join(root,'dist','runtime-config.js'),'utf8'),/CASH_MANAGER_CONFIG = null;/);
 const h=await readFile(path.join(root,'dist','_headers'),'utf8');
 assert.match(h,/connect-src 'none'/);
 assert.match(h,/X-Content-Type-Options: nosniff/);
 assert.match(h,/frame-ancestors 'none'/);
 assert.match(h,/Cache-Control: no-store/);
 assert.doesNotMatch(h,/erizugopfzsapxigtuxg/);
});
test('missing required source fails before creating output',async()=>{const root=await fixture('bdc-ui.mjs');await assert.rejects(buildPages(root,{}),/ENOENT/);assert.ok(!(await readdir(root)).includes('dist'))});
test('pre-existing output cannot be overwritten',async()=>{const root=await fixture();await mkdir(path.join(root,'dist'));await writeFile(path.join(root,'dist','sentinel'),'keep');await assert.rejects(buildPages(root,{}),/EEXIST/);assert.equal(await readFile(path.join(root,'dist','sentinel'),'utf8'),'keep')});
test('configured tracked runtime target is rejected',async()=>{const root=await fixture();await writeFile(path.join(root,'runtime-config.js'),'window.CASH_MANAGER_CONFIG = {url:"https://fixture.invalid",key:"sb_publishable_fixture"};');await assert.rejects(buildPages(root,{}),/Tracked runtime configuration must remain null/);assert.ok(!(await readdir(root)).includes('dist'))});
test('unexpected HTML asset fails before publication',async()=>{const root=await fixture();await writeFile(path.join(root,'index.html'),'<script src="./unlisted.js"></script>');await assert.rejects(buildPages(root,{}),/Unlisted local dependency/)});
test('extra output file is rejected during verification',async()=>{const root=await fixture();await buildPages(root,{});await writeFile(path.join(root,'dist','extra.txt'),'synthetic');await assert.rejects(verifyPages(root,{}),/Unexpected or missing/)});
test('tampered output fails hash comparison, including Cloudflare security headers',async()=>{const root=await fixture();await buildPages(root,{});await writeFile(path.join(root,'dist','_headers'),'/*\n  Content-Security-Policy: unsafe\n');await assert.rejects(verifyPages(root,{}),/Output differs/)});
test('Cloudflare environment with zero approved targets fails before artifact generation',async()=>{const root=await fixture();await assert.rejects(buildPages(root,env),/Konfigurasi rilis/);assert.ok(!(await readdir(root)).includes('dist'))});
test('synthetic isolated preview generates scoped public config and CSP, source stays disabled',async()=>{
 const root=await fixture(),result=await buildPages(root,env,[preview]);
 assert.equal(result.length,18);
 assert.deepEqual(await verifyPages(root,env,[preview]),result);
 const runtime=await readFile(path.join(root,'dist','runtime-config.js'),'utf8');
 assert.match(runtime,/syntheticfixture\.supabase\.co/);
 assert.match(runtime,/abc123def\.kas-3d\.pages\.dev/);
 assert.doesNotMatch(runtime,/sb_secret/);
 const h=await readFile(path.join(root,'dist','_headers'),'utf8');
 assert.match(h,/connect-src https:\/\/syntheticfixture\.supabase\.co;/);
 assert.match(h,/X-Robots-Tag: noindex/);
 assert.equal((await readFile(path.join(root,'runtime-config.js'),'utf8')).includes('CASH_MANAGER_CONFIG = null;'),true);
});
test('preview environment never emits a production endpoint, secret key or another branch',async()=>{
 for(const [changed,approved] of [
  [{KAS3D_SUPABASE_URL:'https://erizugopfzsapxigtuxg.supabase.co'},[{...preview,url:'https://erizugopfzsapxigtuxg.supabase.co'}]],
  [{KAS3D_SUPABASE_PUBLISHABLE_KEY:'sb_secret_fixture'},[preview]],
  [{CF_PAGES_BRANCH:'main'},[preview]],
  [{CF_PAGES_URL:'https://wrong.example.com'},[preview]]]){
  const root=await fixture();await assert.rejects(buildPages(root,{...env,...changed},approved),/Konfigurasi rilis/);
  assert.ok(!(await readdir(root)).includes('dist'));
 }
});

test('PWA branding preserves identity and requires the maskable icon',async()=>{
 const root=await fixture(),p=path.join(root,'manifest.webmanifest'),m=JSON.parse(await readFile(p,'utf8'));
 assert.equal(m.name,'3D Cash Manager');assert.equal(m.short_name,'3D Cash');assert.equal(m.start_url,'./');assert.equal(m.scope,'./');assert.equal(m.display,'standalone');assert.equal(m.background_color,'#0c1323');assert.equal(m.theme_color,'#0c1323');
 const icon=m.icons.find(i=>i.purpose==='maskable');assert.deepEqual(icon,{src:'icon-maskable-512.png',sizes:'512x512',type:'image/png',purpose:'maskable'});
 const html=await readFile(path.join(root,'index.html'),'utf8');assert.match(html,/<link rel="icon"[^>]+href="\.\/icon-192\.png"/);assert.match(html,/<img class="login-brand" src="\.\/icon-192\.png"/);
 m.icons=m.icons.filter(i=>i.purpose!=='maskable');await writeFile(p,JSON.stringify(m));await assert.rejects(buildPages(root,{}),/PWA maskable icon missing/);assert.ok(!(await readdir(root)).includes('dist'));
});
