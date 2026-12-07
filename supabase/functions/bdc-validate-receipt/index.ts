import { createReceiptValidator } from './handler.mjs';
const handler=createReceiptValidator({
 url:Deno.env.get('SUPABASE_URL'),
 anonKey:Deno.env.get('SUPABASE_ANON_KEY'),
 serviceKey:Deno.env.get('SUPABASE_SERVICE_ROLE_KEY'),
 allowedOrigins:(Deno.env.get('BDC_ALLOWED_ORIGINS')||'http://127.0.0.1:8088').split(',').map(s=>s.trim()).filter(Boolean)
});
Deno.serve(handler);
