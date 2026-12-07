// Server-side format preflight; not a decoder, malware scanner, or authorization check.
// Enforce on bytes fetched from private Storage, never on a client-supplied assertion.
export const MAX_RECEIPT_BYTES=5*1024*1024;
const eq=(a,off,b)=>off+b.length<=a.length&&b.every((v,i)=>a[off+i]===v);
const ascii=(a,o,n)=>String.fromCharCode(...a.subarray(o,o+n));
const fail=()=>{throw Error('INVALID_IMAGE_CONTENT')};
function png(a){
 const v=new DataView(a.buffer,a.byteOffset,a.byteLength);
 if(!eq(a,0,[137,80,78,71,13,10,26,10]))fail();
 let off=8,first=true,idat=false,ended=false;
 while(off+12<=a.length){
  const n=v.getUint32(off),type=ascii(a,off+4,4);
  if(n>a.length-off-12||!/^[A-Za-z]{4}$/.test(type))fail();
  if(first){if(type!=='IHDR'||n!==13||v.getUint32(off+8)===0||v.getUint32(off+12)===0)fail();first=false}
  else if(type==='IHDR')fail();
  // Validate chunk checksum without trusting extension or declared MIME.
  let crc=0xffffffff;for(let i=off+4;i<off+8+n;i++){crc^=a[i];for(let b=0;b<8;b++)crc=(crc>>>1)^((crc&1)?0xedb88320:0)}
  if(((crc^0xffffffff)>>>0)!==v.getUint32(off+8+n))fail();
  if(type==='IDAT'&&n>0)idat=true;
  off+=n+12;
  if(type==='IEND'){if(n!==0||off!==a.length)fail();ended=true;break}
 }
 if(!idat||!ended)fail();
}
function jpeg(a){
 if(!eq(a,0,[255,216])||!eq(a,a.length-2,[255,217]))fail();
 let off=2,frame=false,scan=false;
 // Inspect marker boundaries up to the first scan. Entropy-coded data is not decoded.
 while(off<a.length-2){
  if(a[off++]!==255)fail();while(a[off]===255)off++;
  const m=a[off++];
  if(m===0||m===216||m===217||m===1||(m>=208&&m<=215)||off+2>a.length)fail();
  const n=a[off]*256+a[off+1];if(n<2||off+n>a.length-2)fail();
  if([192,193,194,195,197,198,199,201,202,203,205,206,207].includes(m)){
   if(n<8||!(a[off+3]*256+a[off+4])||!(a[off+5]*256+a[off+6]))fail();frame=true;
  }
  if(m===218){if(!frame||n<6||off+n>=a.length-2)fail();scan=true;break}
  off+=n;
 }
 if(!frame||!scan)fail();
}
function webp(a){
 if(a.length<20||ascii(a,0,4)!=='RIFF'||ascii(a,8,4)!=='WEBP')fail();
 const v=new DataView(a.buffer,a.byteOffset,a.byteLength);
 if(v.getUint32(4,true)!==a.length-8)fail();
 let off=12,image=false;
 while(off+8<=a.length){
  const type=ascii(a,off,4),n=v.getUint32(off+4,true),start=off+8;
  if(n>a.length-start||start+n+(n%2)>a.length)fail();
  if(type==='VP8 '){if(n<10||!eq(a,start+3,[157,1,42])||!(v.getUint16(start+6,true)&0x3fff)||!(v.getUint16(start+8,true)&0x3fff))fail();image=true}
  if(type==='VP8L'){if(n<5||a[start]!==47)fail();image=true}
  if(type==='VP8X'){if(n!==10)fail();if(a[start]&2)throw Error('ANIMATED_IMAGE_UNSUPPORTED')}
  if(type==='ANIM'||type==='ANMF')throw Error('ANIMATED_IMAGE_UNSUPPORTED');
  off=start+n+(n%2);
 }
 if(off!==a.length||!image)fail();
}
export function verifyReceiptBytes(bytes,{mime,size}){
 if(!(bytes instanceof Uint8Array)||!Number.isSafeInteger(size)||size<1||size>MAX_RECEIPT_BYTES||bytes.length!==size)throw Error('INVALID_IMAGE_SIZE');
 if(mime==='image/png')png(bytes);
 else if(mime==='image/jpeg')jpeg(bytes);
 else if(mime==='image/webp')webp(bytes);
 else throw Error('INVALID_IMAGE_MIME');
 return {mime,size};
}
