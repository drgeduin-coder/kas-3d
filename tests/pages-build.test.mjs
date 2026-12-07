import test from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import os from 'node:os';
import {mkdtemp,copyFile,writeFile,mkdir,readFile,readdir} from 'node:fs/promises';
import {ASSETS,buildPages,verifyPages} from '../scripts/build-pages.mjs';
const source=path.resolve(import.meta.dirname,'..');
async function fixture(omit){
 const root=await mkdtemp(path.join(os.tmpdir(),'kas3d-pages-test-'));
 for(const name of ASSETS)if(name!==omit)await copyFile(path.join(source,name),path.join(root,name));
 return root;
}
test('exact public asset allowlist; internal SQL, secrets, docs and test fixtures excluded',async()=>{
 const root=await fixture();
 for(const dir of ['supabase','docs','tests','.ai']){await mkdir(path.join(root,dir));await writeFile(path.join(root,dir,'private.txt'),'synthetic marker')}
 await writeFile(path.join(root,'.env'),'SYNTHETIC_MARKER=not-a-real-secret');
 const result=await buildPages(root);
 assert.equal(result.length,16);
 assert.deepEqual((await readdir(path.join(root,'dist'))).sort(),[...ASSETS].sort());
 assert.deepEqual(await verifyPages(root),result);
 assert.match(await readFile(path.join(root,'dist','runtime-config.js'),'utf8'),/CASH_MANAGER_CONFIG = null;/);
});
test('missing required source fails before creating output',async()=>{const root=await fixture('bdc-ui.mjs');await assert.rejects(buildPages(root),/ENOENT/);assert.ok(!(await readdir(root)).includes('dist'))});
test('pre-existing output cannot be overwritten',async()=>{const root=await fixture();await mkdir(path.join(root,'dist'));await writeFile(path.join(root,'dist','sentinel'),'keep');await assert.rejects(buildPages(root),/EEXIST/);assert.equal(await readFile(path.join(root,'dist','sentinel'),'utf8'),'keep')});
test('configured runtime target rejected even with fake public key',async()=>{const root=await fixture();await writeFile(path.join(root,'runtime-config.js'),'window.CASH_MANAGER_CONFIG = {url:"https://fixture.invalid",key:"sb_publishable_fixture"};');await assert.rejects(buildPages(root),/Release target not authorized/);assert.ok(!(await readdir(root)).includes('dist'))});
test('unexpected HTML asset fails before publication',async()=>{const root=await fixture();await writeFile(path.join(root,'index.html'),'<script src="./unlisted.js"></script>');await assert.rejects(buildPages(root),/Unlisted local dependency/)});
test('extra output file is rejected during verification',async()=>{const root=await fixture();await buildPages(root);await writeFile(path.join(root,'dist','extra.txt'),'synthetic');await assert.rejects(verifyPages(root),/Unexpected or missing/)});
test('modified public asset fails byte verification',async()=>{const root=await fixture();await buildPages(root);await writeFile(path.join(root,'dist','style.css'),'/* changed */');await assert.rejects(verifyPages(root),/Output differs/)});
