import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {lstat,mkdir,readFile,readdir,writeFile} from 'node:fs/promises';
import {pagesConfig} from '../release-config.mjs';

// Only these browser assets and the Cloudflare header manifest can reach a published artifact.
export const ASSETS=Object.freeze(['index.html','style.css','app.js','runtime-config.js','manifest.webmanifest','sw.js','icon.svg','icon-192.png','icon-512.png','icon-maskable-512.png','module-access.mjs','module-admin.mjs','bdc-correction.mjs','bdc-domain.mjs','bdc-export.mjs','bdc-receipts.mjs','bdc-ui.mjs']);
export const OUTPUT_FILES=Object.freeze([...ASSETS,'_headers']);
const digest=bytes=>createHash('sha256').update(bytes).digest('hex');
const allowed=new Set(ASSETS);
const rootPath=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
async function readRegular(file){const st=await lstat(file);if(!st.isFile()||st.isSymbolicLink())throw Error('Non-regular asset: '+path.basename(file));return readFile(file)}
async function sourceFiles(root){
 const files=new Map();
 for(const name of ASSETS)files.set(name,await readRegular(path.join(root,name)));
 // The checked-in runtime config must always stay disabled; build may generate a scoped copy.
 const config=files.get('runtime-config.js').toString('utf8').replace(/^\uFEFF/,'').replace(/^\s*\/\/[^\r\n]*$/gm,'').trim();
 if(config!=='window.CASH_MANAGER_CONFIG = null;')throw Error('Tracked runtime configuration must remain null');
 const manifest=JSON.parse(files.get('manifest.webmanifest'));
 if(manifest.start_url!=='./'||manifest.scope!=='./'||manifest.display!=='standalone')throw Error('Unexpected manifest scope or display');
 const ref=(s,from)=>{if(typeof s!=='string'||!allowed.has(s.replace(/^\.\//,'')))throw Error('Unlisted local dependency in '+from)};
 for(const icon of manifest.icons??[])ref(icon.src,'manifest.webmanifest');
 if(![192,512].every(n=>manifest.icons?.some(i=>i.src==='icon-'+n+'.png'&&i.sizes===n+'x'+n)))throw Error('PWA PNG icons missing');
 if(!manifest.icons?.some(i=>i.src==='icon-maskable-512.png'&&i.sizes==='512x512'&&i.type==='image/png'&&i.purpose==='maskable'))throw Error('PWA maskable icon missing');
 const html=files.get('index.html').toString('utf8');
 for(const m of html.matchAll(/\b(?:src|href)=["']([^"']+)["']/g))ref(m[1],'index.html');
 for(const [name,bytes] of files)if(/\.(?:mjs|js)$/.test(name)){
  const src=bytes.toString('utf8');
  for(const m of src.matchAll(/(?:^|\n)\s*(?:import|export)\b[^;\r\n]*?\bfrom\s*['"]([^'"]+)['"]/g))ref(m[1],name);
  for(const m of src.matchAll(/\bimport\s*\(\s*['"]([^'"]+)['"]\s*\)/g)){
   if(m[1]==='https://esm.sh/@supabase/supabase-js@2.49.4')continue;
   ref(m[1],name);
  }
 }
 return files;
}
function hasHostedMarkers(env){
 return ['CF_PAGES','CF_PAGES_BRANCH','CF_PAGES_URL','KAS3D_SUPABASE_URL','KAS3D_SUPABASE_PUBLISHABLE_KEY'].some(k=>Object.hasOwn(env,k));
}
function headers(config){
 const api=config?.url??"'none'";
 const csp="default-src 'self'; script-src 'self' https://esm.sh; style-src 'self' 'unsafe-inline'; connect-src "+api+"; img-src 'self' data: blob:; worker-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'";
 return ["/*","  Cache-Control: no-store","  Content-Security-Policy: "+csp,
  "  X-Content-Type-Options: nosniff","  Referrer-Policy: no-referrer",
  "  X-Frame-Options: DENY","  Permissions-Policy: camera=(), microphone=(), geolocation=()",
  ...(config?.environment==='production'?[]:["  X-Robots-Tag: noindex"]),"",""].join('\n');
}
async function expectedFiles(root,env,targets){
 const files=await sourceFiles(root);
 const config=hasHostedMarkers(env)?pagesConfig(env,targets):null;
 if(config)files.set('runtime-config.js',Buffer.from('window.CASH_MANAGER_CONFIG = '+JSON.stringify(config)+';\n'));
 files.set('_headers',Buffer.from(headers(config)));
 return files;
}
export async function verifyPages(root=rootPath,env=process.env,targets=undefined){
 const sources=await expectedFiles(root,env,targets),out=path.join(root,'dist'),st=await lstat(out);
 if(!st.isDirectory()||st.isSymbolicLink())throw Error('Output must be a regular directory');
 const entries=(await readdir(out)).sort();
 if(JSON.stringify(entries)!==JSON.stringify([...OUTPUT_FILES].sort()))throw Error('Unexpected or missing public output files');
 const result=[];
 for(const name of OUTPUT_FILES){const b=await readRegular(path.join(out,name));if(!b.equals(sources.get(name)))throw Error('Output differs from expected: '+name);result.push({name,bytes:b.length,sha256:digest(b)})}
 return result;
}
export async function buildPages(root=rootPath,env=process.env,targets=undefined){
 const files=await expectedFiles(root,env,targets),out=path.join(root,'dist');
 // Exclusive: never delete, overwrite, or deploy a pre-existing output directory.
 await mkdir(out);
 for(const [name,bytes] of files)await writeFile(path.join(out,name),bytes,{flag:'wx'});
 return verifyPages(root,env,targets);
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const args=process.argv.slice(2);
 if(args.length>1||(args.length===1&&args[0]!=='--verify'))throw Error('Usage: node scripts/build-pages.mjs [--verify]');
 const inventory=await (args.length?verifyPages():buildPages());
 console.log('PASS public artifact: '+inventory.length+' allowlisted output files; hosted target only when explicitly approved');
 for(const f of inventory)console.log(f.sha256+'  '+f.bytes+'  '+f.name);
}
