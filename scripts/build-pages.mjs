import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {lstat,mkdir,readFile,readdir,writeFile} from 'node:fs/promises';

// Explicit browser asset allowlist; never recursively copy the repository.
export const ASSETS=Object.freeze(['index.html','style.css','app.js','runtime-config.js','manifest.webmanifest','sw.js','icon.svg','icon-192.png','icon-512.png','module-access.mjs','module-admin.mjs','bdc-correction.mjs','bdc-domain.mjs','bdc-export.mjs','bdc-receipts.mjs','bdc-ui.mjs']);
const digest=bytes=>createHash('sha256').update(bytes).digest('hex');
const allowed=new Set(ASSETS);
const rootPath=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
async function readRegular(file){const st=await lstat(file);if(!st.isFile()||st.isSymbolicLink())throw Error('Non-regular asset: '+path.basename(file));return readFile(file)}
async function sourceFiles(root){
 const files=new Map();
 for(const name of ASSETS)files.set(name,await readRegular(path.join(root,name)));
 // This milestone does not authorize any hosted runtime target.
 const config=files.get('runtime-config.js').toString('utf8').replace(/^\uFEFF/,'').replace(/^\s*\/\/[^\r\n]*$/gm,'').trim();
 if(config!=='window.CASH_MANAGER_CONFIG = null;')throw Error('Release target not authorized: runtime configuration must remain null');
 const manifest=JSON.parse(files.get('manifest.webmanifest'));
 if(manifest.start_url!=='./'||manifest.scope!=='./'||manifest.display!=='standalone')throw Error('Unexpected manifest scope or display');
 const ref=(s,from)=>{if(typeof s!=='string'||!allowed.has(s.replace(/^\.\//,'')))throw Error('Unlisted local dependency in '+from)};
 for(const icon of manifest.icons??[])ref(icon.src,'manifest.webmanifest');
 if(![192,512].every(n=>manifest.icons?.some(i=>i.src==='icon-'+n+'.png'&&i.sizes===n+'x'+n)))throw Error('PWA PNG icons missing');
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
export async function verifyPages(root=rootPath){
 const sources=await sourceFiles(root),out=path.join(root,'dist'),st=await lstat(out);
 if(!st.isDirectory()||st.isSymbolicLink())throw Error('Output must be a regular directory');
 const entries=(await readdir(out)).sort();
 if(JSON.stringify(entries)!==JSON.stringify([...ASSETS].sort()))throw Error('Unexpected or missing public output files');
 const result=[];
 for(const name of ASSETS){const b=await readRegular(path.join(out,name));if(!b.equals(sources.get(name)))throw Error('Output differs from source: '+name);result.push({name,bytes:b.length,sha256:digest(b)})}
 return result;
}
export async function buildPages(root=rootPath){
 const files=await sourceFiles(root),out=path.join(root,'dist');
 // Exclusive creation: never overwrite or remove a pre-existing directory.
 await mkdir(out);
 for(const [name,bytes] of files)await writeFile(path.join(out,name),bytes,{flag:'wx'});
 return verifyPages(root);
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const args=process.argv.slice(2);
 if(args.length>1||(args.length===1&&args[0]!=='--verify'))throw Error('Usage: node scripts/build-pages.mjs [--verify]');
 const inventory=await (args.length?verifyPages():buildPages());
 console.log('PASS public artifact: '+inventory.length+' allowlisted files; runtime target intentionally disabled');
 for(const f of inventory)console.log(f.sha256+'  '+f.bytes+'  '+f.name);
}
