export const RECEIPT_BUCKET='bdc-receipts';
const types=['image/jpeg','image/png','image/webp'];
export async function validateReceipt(file,expected=null){
 if(!file||!types.includes(file.type)||file.size<1||file.size>5242880)throw Error('Gunakan foto JPEG, PNG atau WebP, maksimal 5 MB.');
 if(expected&&(file.type!==expected.mime_type||file.size!==Number(expected.file_size)))throw Error('Pilih file yang sesuai dengan unggahan tertunda.');
 const a=new Uint8Array(await file.slice(0,12).arrayBuffer());
 const ok=file.type==='image/jpeg'?a[0]===255&&a[1]===216&&a[2]===255:file.type==='image/png'?[137,80,78,71,13,10,26,10].every((x,i)=>a[i]===x):String.fromCharCode(...a.slice(0,4))==='RIFF'&&String.fromCharCode(...a.slice(8,12))==='WEBP';
 if(!ok)throw Error('Isi file tidak sesuai format foto.');
 return file
}
const h=(tag,text='')=>{const e=document.createElement(tag);e.textContent=text;return e};
function button(text,fn){const b=h('button',text);b.type='button';b.className='secondary';b.onclick=fn;return b}
function check(r){if(r.error)throw Error(r.error.message||'Unggahan gagal.');return r.data}
export function receiptPanel({db,transaction,attachments,role,userId,run,isBusy,msg,refresh,showPhoto}){
 const panel=h('section');panel.className='panel receipt-panel';
 const list=attachments.filter(a=>a.transaction_id===transaction.id);
 const open=transaction.period?.status==='OPEN'&&!transaction.cancelled;
 const pending=list.find(a=>a.status==='PENDING');
 panel.append(h('h3','Bukti pengeluaran #'+transaction.transaction_no),h('p',transaction.description||'Pengeluaran klinik'));
 for(const a of list){const item=h('div');item.className='entry';item.append(h('div',a.status==='READY'?'Foto bon tersimpan':a.status==='PENDING'?'Unggahan belum selesai':'Unggahan dibatalkan'));if(a.status==='READY')item.append(button('Lihat foto',()=>run(async()=>{const blob=check(await db.storage.from(RECEIPT_BUCKET).download(a.object_path));if(!blob||!types.includes(blob.type)||blob.size!==Number(a.file_size))throw Error('File bukti tidak sesuai metadata.');showPhoto(blob)})));panel.append(item)}
 if(!list.length)panel.append(h('p','Belum ada foto bon.'));
 async function action(op,a,extra={}){return check(await db.rpc('bdc_receipt_action',{p_action:op,p_request_id:crypto.randomUUID(),p_transaction_id:transaction.id,p_attachment_id:a.id,...extra}))}
 async function finish(a){let invalid=false;try{const validation=await db.functions.invoke('bdc-validate-receipt',{body:{attachment_id:a.id}});if(validation.error){try{const data=await validation.error.context?.json();invalid=['INVALID_IMAGE_CONTENT','INVALID_IMAGE_SIZE','SIZE_LIMIT'].includes(data?.error)}catch{}throw Error('Validasi server belum berhasil')}if(validation.data?.status==='VALIDATED')await action('finalize',a);else if(validation.data?.status!=='READY')throw Error('Respons validasi tidak valid')}catch{let latest;try{latest=await refresh()}catch{throw Error('Status foto belum dapat dipastikan. Muat ulang riwayat sebelum mencoba lagi.')}if(latest?.some(x=>x.id===a.id&&x.status==='READY')){msg('Foto bon berhasil disimpan.');return}if(invalid)throw Error('Isi foto ditolak server. Batalkan unggahan tertunda, lalu pilih foto JPEG, PNG atau WebP yang valid.');throw Error('Foto belum dikonfirmasi. Periksa unggahan tertunda dan pilih Selesaikan file yang sudah terkirim.')}let latest;try{latest=await refresh()}catch{throw Error('Konfirmasi selesai, tetapi data belum dapat dimuat. Muat ulang riwayat; jangan unggah ulang.')}if(!latest?.some(x=>x.id===a.id&&x.status==='READY'))throw Error('Foto belum berstatus tersimpan. Periksa riwayat sebelum mencoba lagi.');msg('Foto bon berhasil disimpan.')}
 async function upload(a,file){await validateReceipt(file,a);try{check(await db.storage.from(RECEIPT_BUCKET).upload(a.object_path,file,{upsert:false,contentType:file.type,cacheControl:'0'}))}catch{try{await refresh()}catch{throw Error('Status unggahan belum dapat dipastikan. Muat ulang riwayat sebelum mencoba lagi.')}throw Error('Unggahan belum selesai. Periksa bukti tertunda sebelum mencoba kembali.')}await finish(a)}
 if(open&&!pending){
  const form=h('form'),label=h('label','Foto bon (opsional)'),file=h('input'),submit=h('button','Unggah foto bon');file.type='file';file.accept=types.join(',');file.required=true;label.append(file);form.append(label,submit);form.onsubmit=e=>{e.preventDefault();if(isBusy())return;run(async()=>{const f=await validateReceipt(file.files[0]);const id=crypto.randomUUID();let a;try{const reserved=await action('reserve',{id},{p_mime:f.type,p_size:f.size});a={id,object_path:reserved.object_path,mime_type:f.type,file_size:f.size}}catch(err){await refresh();throw err}await upload(a,f)})};panel.append(form,h('p','Foto baru tidak menimpa bukti lama. Maksimal 5 MB per foto.'));
 }
 if(pending&&transaction.period?.status==='OPEN'){
  const group=h('div');group.className='bdc-actions';
  if(pending.created_by===userId&&!transaction.cancelled){const f=h('form'),input=h('input'),submit=h('button','Lanjutkan unggahan');input.type='file';input.accept=types.join(',');input.required=true;f.append(input,submit);f.onsubmit=e=>{e.preventDefault();if(!isBusy())run(()=>upload(pending,input.files[0]))};panel.append(f);group.append(button('Selesaikan file yang sudah terkirim',()=>{if(confirm('Selesaikan unggahan sebelumnya tanpa mengunggah ulang?'))run(()=>finish(pending))}))}
  if(pending.created_by===userId||role==='owner')group.append(button('Batalkan unggahan tertunda',()=>{if(confirm('Batalkan unggahan tertunda? Bukti lama tetap tersimpan.'))run(async()=>{await action('abandon',pending);await refresh();msg('Unggahan tertunda dibatalkan.')})}));
  panel.append(group,h('p','Selesaikan atau batalkan unggahan tertunda sebelum penyerahan Owner.'));
 }
 return panel
}
