import test from 'node:test';
import assert from 'node:assert/strict';
import {hostedConfig,pagesConfig,APPROVED_HOSTED_TARGETS} from '../release-config.mjs';

const preview={environment:'preview',hostname:'release-test.kas-3d.pages.dev',branch:'release-test',url:'https://syntheticfixture.supabase.co'};
const cfg={environment:'preview',branch:preview.branch,hostname:preview.hostname,deploymentHost:'abc123def.kas-3d.pages.dev',url:preview.url,key:'sb_publishable_fixture'};
const env={CF_PAGES:'1',CF_PAGES_BRANCH:cfg.branch,CF_PAGES_URL:'https://'+cfg.deploymentHost,
 KAS3D_SUPABASE_URL:cfg.url,KAS3D_SUPABASE_PUBLISHABLE_KEY:cfg.key};
test('checked-in hosted policy permits only the approved production target',()=>{
 assert.deepEqual(APPROVED_HOSTED_TARGETS,[{environment:'production',branch:'main',hostname:'kas-3d.pages.dev',url:'https://erizugopfzsapxigtuxg.supabase.co'}]);
 assert.throws(()=>hostedConfig(cfg,cfg.deploymentHost));
 assert.throws(()=>pagesConfig(env));
});
test('pure policy accepts a synthetic exact target and dynamic Cloudflare deployment host',()=>{
 assert.deepEqual(pagesConfig(env,[preview]),cfg);
 assert.deepEqual(hostedConfig(cfg,cfg.deploymentHost,[preview]),cfg);
 assert.deepEqual(hostedConfig(cfg,preview.hostname,[preview]),cfg);
});
test('synthetic production deployment hash and canonical production alias both work only on main',()=>{
 const t={environment:'production',branch:'main',hostname:'kas-3d.pages.dev',url:'https://erizugopfzsapxigtuxg.supabase.co'};
 const e={...env,CF_PAGES_BRANCH:'main',CF_PAGES_URL:'https://a1b2c3d4.kas-3d.pages.dev',KAS3D_SUPABASE_URL:t.url};
 const config=pagesConfig(e,[t]);assert.equal(config.branch,'main');
 assert.equal(hostedConfig(config,t.hostname,[t]),config);
 assert.throws(()=>hostedConfig({...config,branch:'other'},t.hostname,[t]));
});
test('preview never uses production backend, including mistaken approved target',()=>{
 const t={...preview,url:'https://erizugopfzsapxigtuxg.supabase.co'};
 assert.throws(()=>pagesConfig({...env,KAS3D_SUPABASE_URL:t.url},[t]));
 assert.throws(()=>hostedConfig({...cfg,url:t.url},cfg.deploymentHost,[t]));
});
test('browser blocks wrong, attacker and canonical production domains for preview',()=>{
 for(const host of ['kas-3d.pages.dev','outsider.pages.dev','abc123def.another.pages.dev','nested.abc123def.kas-3d.pages.dev','evil.kas-3d.pages.dev'])
  assert.throws(()=>hostedConfig(cfg,host,[preview]));
});
test('reject keys that are secrets, JWTs, empty or absent',()=>{
 for(const key of ['sb_secret_fixture','eyJ.fixture.fixture','',undefined,'sb_publishable_wrong!'])
  assert.throws(()=>pagesConfig({...env,KAS3D_SUPABASE_PUBLISHABLE_KEY:key},[preview]));
});
test('reject different branch/backend, malformed deployment URL, spoofed Pages marker',()=>{
 for(const change of [{CF_PAGES_BRANCH:'main'},{CF_PAGES_URL:'http://'+cfg.deploymentHost},
  {CF_PAGES_URL:'https://abc123def.kas-3d.pages.dev/path'},
  {CF_PAGES_URL:'https://abc123def.kas-3d.pages.dev?token=foo'},
  {CF_PAGES_URL:'https://nested.abc123def.kas-3d.pages.dev'},
  {CF_PAGES_URL:'https://attacker.pages.dev'},
  {CF_PAGES:'0'},{KAS3D_SUPABASE_URL:'https://different.supabase.co'}])
  assert.throws(()=>pagesConfig({...env,...change},[preview]));
});
test('duplicate target approvals and wrong browser release identity fail closed',()=>{
 assert.throws(()=>pagesConfig(env,[preview,preview]));
 assert.throws(()=>hostedConfig({...cfg,hostname:'different.kas-3d.pages.dev'},preview.hostname,[preview]));
 assert.throws(()=>hostedConfig({...cfg,deploymentHost:'other.pages.dev'},preview.hostname,[preview]));
});
