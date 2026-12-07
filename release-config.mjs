import {APPROVED_HOSTED_TARGETS, hostedConfig} from './module-access.mjs';
export {APPROVED_HOSTED_TARGETS, hostedConfig};
const invalid = () => { throw Error('Konfigurasi rilis belum disetujui atau tidak sesuai lingkungan.'); };

function deploymentHost(value) {
  if (typeof value !== 'string') invalid();
  let url;
  try { url = new URL(value); } catch { invalid(); }
  if (url.protocol !== 'https:' || url.username || url.password || url.port || url.pathname !== '/' || url.search || url.hash) invalid();
  if (!/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.kas-3d\.pages\.dev$/.test(url.hostname)) invalid();
  return url.hostname;
}

export function pagesConfig(env, targets = APPROVED_HOSTED_TARGETS) {
  if (env?.CF_PAGES !== '1' || typeof env.CF_PAGES_BRANCH !== 'string' || !env.CF_PAGES_BRANCH) invalid();
  const host = deploymentHost(env.CF_PAGES_URL);
  const branch = env.CF_PAGES_BRANCH;
  const environment = branch === 'main' ? 'production' : 'preview';
  const matches = targets.filter(t => t.environment === environment && t.branch === branch &&
    t.url === env.KAS3D_SUPABASE_URL);
  if (matches.length !== 1) invalid();
  const config = {environment, branch, hostname: matches[0].hostname, deploymentHost: host,
    url: env.KAS3D_SUPABASE_URL, key: env.KAS3D_SUPABASE_PUBLISHABLE_KEY};
  hostedConfig(config, host, targets);
  return config;
}
