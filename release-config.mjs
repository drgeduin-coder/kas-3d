// Hosted targets remain empty until the owner approves an exact release environment.
export const APPROVED_HOSTED_TARGETS=Object.freeze([]);
const PROD_URL='https://erizugopfzsapxigtuxg.supabase.co';
const PROD_HOST='kas-3d.pages.dev';
const keyOK=k=>typeof k==='string'&&/^sb_publishable_[A-Za-z0-9_-]+$/.test(k);
const fail=()=>{throw Error('Konfigurasi rilis belum disetujui atau tidak sesuai lingkungan.')};
function target(config,hostname,targets){
 if(!config||!keyOK(config.key)||!['preview','production'].includes(config.environment)||typeof hostname!=='string')fail();
 const t=targets.find(x=>x.environment===config.environment&&x.hostname===hostname&&x.url===config.url);
 if(!t||!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(t.url))fail();
 if(t.environment==='production'){if(t.hostname!==PROD_HOST||t.url!==PROD_URL||t.branch!=='main')fail()}
 else if(t.url===PROD_URL||t.hostname===PROD_HOST||!t.hostname.endsWith('.kas-3d.pages.dev')||t.branch==='main')fail();
 return t;
}
export function hostedConfig(config,hostname,targets=APPROVED_HOSTED_TARGETS){
 target(config,hostname,targets);return config;
}
export function pagesConfig(env,targets=APPROVED_HOSTED_TARGETS){
 if(env.CF_PAGES!=='1')fail();
 let hostname;try{const u=new URL(env.CF_PAGES_URL);if(u.protocol!=='https:'||u.username||u.password||u.port||u.pathname!=='/'||u.search||u.hash)fail();hostname=u.hostname}catch{fail()}
 const config={environment:env.CF_PAGES_BRANCH==='main'?'production':'preview',url:env.KAS3D_SUPABASE_URL,key:env.KAS3D_SUPABASE_PUBLISHABLE_KEY};
 // CF_PAGES_URL is a unique deployment host even for production builds.
 // Require an explicit approved deployment host for the build, and canonical host for browser runtime.
 const t=targets.find(x=>x.branch===env.CF_PAGES_BRANCH&&x.deploymentHost===hostname&&x.environment===config.environment&&x.url===config.url);
 if(!t)fail();
 target(config,t.hostname,targets);
 return config;
}
