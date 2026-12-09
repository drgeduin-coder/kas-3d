export function moduleAccess(member, rows){const out=Object.create(null);if(member?.active!==true||!Array.isArray(rows))return out;for(const row of rows){if(['personal','bdc'].includes(row.module_id)&&['owner','admin'].includes(row.role)){if(Object.hasOwn(out,row.module_id)&&out[row.module_id]!==row.role)throw Error('Hak akses modul tidak konsisten.');out[row.module_id]=row.role}}return out}
export const canOpen=(access,key)=>['personal','bdc'].includes(key)&&Object.hasOwn(access,key)&&['owner','admin'].includes(access[key]);
export function localConfig(config,hostname){if(!['127.0.0.1','localhost'].includes(hostname)||!config||config.url!=='http://127.0.0.1:54321'||typeof config.key!=='string'||!/^sb_publishable_[A-Za-z0-9_-]+$/.test(config.key))throw Error('Konfigurasi staging lokal belum tersedia. Aplikasi tidak terhubung ke produksi.');return config}

//
// Hosted policy stays disabled until exact targets are approved for publication.
// Keep this in a browser-served module so the hosted runtime can check its own identity.
export const APPROVED_HOSTED_TARGETS = Object.freeze([Object.freeze({environment:'production',branch:'main',hostname:'kas-3d.pages.dev',url:'https://erizugopfzsapxigtuxg.supabase.co'})]);
const PRODUCTION_HOST = 'kas-3d.pages.dev';
const PRODUCTION_API = 'https://erizugopfzsapxigtuxg.supabase.co';
const validPagesDeployment = host => typeof host === 'string' && /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.kas-3d\.pages\.dev$/.test(host);
const validPublishableKey = key => typeof key === 'string' && /^sb_publishable_[A-Za-z0-9_-]+$/.test(key);
const invalidHosted = () => { throw Error('Konfigurasi rilis belum disetujui atau tidak sesuai lingkungan.'); };
export function hostedConfig(config, hostname, targets = APPROVED_HOSTED_TARGETS) {
  if (!config || !validPublishableKey(config.key) || !['preview', 'production'].includes(config.environment) ||
      !validPagesDeployment(config.deploymentHost) || typeof config.branch !== 'string') invalidHosted();
  const matches = targets.filter(t => t.environment === config.environment && t.branch === config.branch &&
      t.hostname === config.hostname && t.url === config.url);
  if (matches.length !== 1) invalidHosted();
  const t = matches[0];
  if (!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(t.url)) invalidHosted();
  if (t.environment === 'production') {
    if (t.hostname !== PRODUCTION_HOST || t.url !== PRODUCTION_API || t.branch !== 'main') invalidHosted();
  } else {
    if (t.hostname === PRODUCTION_HOST || !validPagesDeployment(t.hostname) ||
        t.url === PRODUCTION_API || t.branch === 'main') invalidHosted();
  }
  if (hostname !== t.hostname && hostname !== config.deploymentHost) invalidHosted();
  if (t.environment === 'preview' && hostname === PRODUCTION_HOST) invalidHosted();
  return config;
}
