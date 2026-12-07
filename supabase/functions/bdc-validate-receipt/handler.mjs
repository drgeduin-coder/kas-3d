import {verifyReceiptBytes,MAX_RECEIPT_BYTES} from '../_shared/receipt-format.mjs';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const mimeExt={'image/jpeg':'jpg','image/png':'png','image/webp':'webp'};
class Expected extends Error{constructor(status,code){super(code);this.status=status}}
async function bounded(body,max){if(!body)throw new Expected(400,'INVALID_BODY');const reader=body.getReader();const chunks=[];let n=0;try{for(;;){const {value,done}=await reader.read();if(done)break;n+=value.byteLength;if(n>max){await reader.cancel();throw new Expected(413,'SIZE_LIMIT')}chunks.push(value)}}finally{reader.releaseLock()}const a=new Uint8Array(n);let at=0;for(const c of chunks){a.set(c,at);at+=c.byteLength}return a}
export function createReceiptValidator({url,anonKey,serviceKey,allowedOrigins,fetcher=fetch}){
 if(!url||!anonKey||!serviceKey||!Array.isArray(allowedOrigins)||!allowedOrigins.length)throw Error('VALIDATOR_CONFIG_MISSING');
 const base=new URL(url);if(!['http:','https:'].includes(base.protocol)||base.username||base.password||base.search||base.hash)throw Error('VALIDATOR_CONFIG_INVALID');
 const originSet=new Set(allowedOrigins.map(s=>new URL(s).origin));
 return async req=>{
  const origin=req.headers.get('origin'),headers={'content-type':'application/json','cache-control':'no-store','vary':'Origin','x-content-type-options':'nosniff'};
  if(origin&&originSet.has(origin)){headers['access-control-allow-origin']=origin;headers['access-control-allow-methods']='POST, OPTIONS';headers['access-control-allow-headers']='authorization, apikey, content-type, x-client-info, x-region'}
  const send=(status,body)=>new Response(body===null?null:JSON.stringify(body),{status,headers});
  if(origin&&!originSet.has(origin))return send(403,{error:'ORIGIN_DENIED'});
  if(req.method==='OPTIONS')return send(204,null);
  if(req.method!=='POST')return send(405,{error:'METHOD_NOT_ALLOWED'});
  const auth=req.headers.get('authorization');if(!auth||!/^Bearer [^\s]+$/.test(auth)||auth.length>8192)return send(401,{error:'AUTH_REQUIRED'});
  const userHeaders={apikey:anonKey,authorization:auth};
  async function request(path,options={}){return fetcher(new URL(path,base),{...options,redirect:'error',cache:'no-store',signal:AbortSignal.timeout(15000)})}
  try{
   if(!req.headers.get('content-type')?.toLowerCase().startsWith('application/json'))throw new Expected(400,'INVALID_BODY');
   let input;try{input=JSON.parse(new TextDecoder().decode(await bounded(req.body,1024)))}catch(e){if(e instanceof Expected)throw e;throw new Expected(400,'INVALID_BODY')}
   if(!input||typeof input!=='object'||Array.isArray(input)||Object.keys(input).length!==1||typeof input.attachment_id!=='string'||!uuid.test(input.attachment_id))throw new Expected(400,'INVALID_ATTACHMENT');
   const userResponse=await request('/auth/v1/user',{headers:userHeaders});if(!userResponse.ok)throw new Expected(userResponse.status===401||userResponse.status===403?401:503,'AUTH_UNAVAILABLE');
   const user=await userResponse.json();if(typeof user.id!=='string'||!uuid.test(user.id))throw new Expected(401,'AUTH_REQUIRED');
   const filter=new URLSearchParams({select:'id,transaction_id,object_path,mime_type,file_size,status,created_by',id:'eq.'+input.attachment_id,limit:'1'});
   const rowResponse=await request('/rest/v1/bdc_cash_attachments?'+filter,{headers:userHeaders});if(!rowResponse.ok)throw new Expected(403,'ATTACHMENT_UNAVAILABLE');
   const rows=await rowResponse.json(),a=Array.isArray(rows)?rows[0]:null;
   if(!a||a.id!==input.attachment_id||a.created_by!==user.id)throw new Expected(403,'ATTACHMENT_UNAVAILABLE');
   if(a.status==='READY')return send(200,{status:'READY'});
   if(a.status!=='PENDING'||!uuid.test(a.transaction_id)||!mimeExt[a.mime_type]||a.object_path!==a.transaction_id+'/'+a.id+'.'+mimeExt[a.mime_type])throw new Expected(409,'ATTACHMENT_NOT_PENDING');
   const size=Number(a.file_size);if(!Number.isSafeInteger(size)||size<1||size>MAX_RECEIPT_BYTES)throw new Expected(422,'INVALID_IMAGE_SIZE');
   const file=await request('/storage/v1/object/authenticated/bdc-receipts/'+a.object_path.split('/').map(encodeURIComponent).join('/'),{headers:userHeaders});
   if(!file.ok)throw new Expected(409,'UPLOAD_UNAVAILABLE');
   const declared=file.headers.get('content-length');if(declared!==null&&Number(declared)!==size)throw new Expected(422,'INVALID_IMAGE_SIZE');
   let bytes;try{bytes=await bounded(file.body,size);verifyReceiptBytes(bytes,{mime:a.mime_type,size})}catch(e){if(e instanceof Expected)throw e;throw new Expected(422,'INVALID_IMAGE_CONTENT')}
   const sha256=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),b=>b.toString(16).padStart(2,'0')).join('');
   // This credential stays exclusively in the Edge runtime. Only the trusted service records the proof.
   const proof=await request('/rest/v1/rpc/bdc_record_receipt_validation',{method:'POST',headers:{apikey:serviceKey,authorization:'Bearer '+serviceKey,'content-type':'application/json'},body:JSON.stringify({p_attachment_id:a.id,p_actor:user.id,p_mime:a.mime_type,p_size:size,p_sha256:sha256})});
   if(!proof.ok||await proof.json()!==true)throw new Expected(409,'VALIDATION_NOT_RECORDED');
   return send(200,{status:'VALIDATED'});
  }catch(e){if(e instanceof Expected)return send(e.status,{error:e.message});return send(503,{error:'VALIDATOR_UNAVAILABLE'})}
 };
}
