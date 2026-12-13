import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
import {createRequire} from 'node:module';
import sharp from 'sharp';
const key='__wallPostPhotoFixture';
const modules={
 '@/lib/application-origin':`export function configuredApplicationOrigin(){return 'https://fixture.example.invalid'}`,
 '@/lib/supabase/server':`export async function createClient(){return globalThis.${key}.client}`,
 '@/lib/supabase/admin':`export function createAdminClient(){return globalThis.${key}.admin}`,
 '@/lib/security/durable-rate-limit':`export async function consumeDurableRateLimit(){return {allowed:globalThis.${key}.allowed}}`,
};
const {outputFiles}=await build({entryPoints:['app/api/community/wall-photos/route.ts'],bundle:true,write:false,platform:'node',format:'cjs',packages:'external',alias:{'@':process.cwd()},plugins:[{name:'isolated',setup(b){b.onResolve({filter:/^@\/lib\//},a=>a.path in modules?{path:a.path,namespace:'fixture'}:undefined);b.onLoad({filter:/.*/,namespace:'fixture'},a=>({contents:modules[a.path],loader:'js'}));}}]});
const bundledRoute={exports:{}};new Function('require','module','exports',outputFiles[0].text)(createRequire(import.meta.url),bundledRoute,bundledRoute.exports);
const {GET,POST}=bundledRoute.exports;
const id=n=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
const scopes=[{classId:id(101),dojoId:id(201)}];
const input=await sharp({create:{width:800,height:600,channels:3,background:'blue'}}).withExif({IFD0:{Artist:'PRIVATE'}}).png().toBuffer();
function fixture(patch={}){
 process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED='true';
 process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED='true';
 const f={user:{id:id(3)},canPublish:true,visible:true,allowed:true,scopeMatch:true,uploadError:null,stored:null,calls:[],...patch};
 f.client={auth:{getUser:async()=>{f.calls.push('auth');return {data:{user:f.user},error:null};}},rpc:async(name,args)=>{
  f.calls.push({rpc:name,args});if(name==='get_wall_publishing_context')return {data:{canPublish:f.canPublish,allowedScopes:f.scopeMatch?scopes:[]},error:null};
  if(name==='reserve_wall_photo_upload')return {data:f.reservationMismatch?'unexpected':`${id(3)}/${args.request_id}/${args.content_sha256}.jpg`,error:f.reservationError??null};
  if(name==='get_wall_photo_path')return {data:f.visible?`${id(3)}/${id(950)}/${(f.changedPath?'b':'a').repeat(64)}.jpg`:null,error:f.pathError??null};throw Error('Unexpected RPC');
 }};
 f.admin={storage:{from:bucket=>({upload:async(path,bytes,options)=>{f.calls.push({upload:{bucket,path,bytes,options}});if(!f.uploadError)f.stored=bytes;return {error:f.uploadError};},download:async path=>{f.calls.push({download:{bucket,path}});f.onDownload?.(f);return {data:f.stored?new Blob([f.stored]):null,error:null};}})}};
 globalThis[key]=f;return f;
}
function request(bytes=input,headers={}){return new Request('https://fixture.example.invalid/api/community/wall-photos',{method:'POST',headers:{origin:'https://fixture.example.invalid','content-type':'image/png','x-wall-request-id':id(950),'x-wall-scopes':JSON.stringify(scopes),...headers},body:bytes});}
const uploads=f=>f.calls.filter(x=>x?.upload);

test('upload gate defaults closed while existing private photos remain readable',async()=>{
 for(const value of [undefined,'false']) {
  const f=fixture({stored:input});
  if(value===undefined)delete process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED;
  else process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED=value;
  assert.equal((await POST(request())).status,404);assert.deepEqual(f.calls,[]);
  assert.equal((await GET(new Request(`https://fixture.example.invalid/api/community/wall-photos?post=${id(401)}&photo=1`))).status,200);
  assert.equal(uploads(f).length,0);
 }
});
test('disabled feature, wrong origin, invalid draft, scopes and media type fail before identity access',async()=>{
 const f=fixture();process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED='false';assert.equal((await POST(request())).status,404);assert.deepEqual(f.calls,[]);
 for(const [headers,status] of [[{origin:'https://other.invalid'},403],[{'x-wall-request-id':'bad'},400],[{'x-wall-scopes':'[]'},400],[{'x-wall-scopes':'not JSON'},400],[{'content-type':'image/svg+xml'},415]]){const f=fixture();assert.equal((await POST(request(input,headers))).status,status);assert.deepEqual(f.calls,[]);}
});
test('identity, every-dojo authorization and rate limits precede privileged Storage access',async()=>{
 for(const [patch,status] of [[{user:null},401],[{canPublish:false},403],[{scopeMatch:false},403],[{allowed:false},429]]){const f=fixture(patch);assert.equal((await POST(request())).status,status);assert.equal(uploads(f).length,0);}
});

test('durable draft capacity approval and exact reserved path precede Storage writes',async()=>{
 for(const patch of [{reservationError:{message:'PRIVATE quota detail'}},{reservationMismatch:true}]){
  const f=fixture(patch);const response=await POST(request());assert.equal(response.status,409);assert.equal(uploads(f).length,0);assert.doesNotMatch(await response.text(),/PRIVATE/);
 }
 const f=fixture();await POST(request());
 const reserve=f.calls.findIndex(x=>x?.rpc==='reserve_wall_photo_upload'),upload=f.calls.findIndex(x=>x?.upload);
 assert.ok(reserve>=0&&reserve<upload);assert.equal(f.calls[reserve].args.byte_size,f.calls[upload].upload.bytes.length);
 assert.deepEqual(f.calls[reserve].args.selected_scopes,scopes);
});
test('real image is normalized without metadata and stored at a stable owner/draft/content path',async()=>{
 const f=fixture();const first=await POST(request());assert.equal(first.status,200);const path=(await first.json()).object_path;
 const upload=uploads(f)[0].upload;assert.equal(upload.bucket,'wall-post-photos');assert.match(path,new RegExp(`^${id(3)}/${id(950)}/[a-f0-9]{64}\\.jpg$`));
 const meta=await sharp(upload.bytes).metadata();assert.equal(meta.format,'jpeg');assert.equal(meta.exif,undefined);
 assert.deepEqual(upload.options,{contentType:'image/jpeg',cacheControl:'0',upsert:false});
 f.uploadError={message:'Duplicate'};const retry=await POST(request());assert.equal(retry.status,200);assert.equal((await retry.json()).object_path,path);assert.equal(f.calls.filter(x=>x?.download).length,1);
});
test('ambiguous upload cannot overwrite/delete and mismatching existing bytes are rejected privately',async()=>{
 const f=fixture({uploadError:{message:'PRIVATE'},stored:Buffer.from('different')});const response=await POST(request());assert.equal(response.status,503);assert.doesNotMatch(await response.text(),/PRIVATE/);assert.equal(uploads(f)[0].upload.options.upsert,false);
});
test('corrupt, tiny, oversized and pixel-bomb files do not reach Storage',async()=>{
 const tiny=await sharp({create:{width:10,height:10,channels:3,background:'red'}}).png().toBuffer();
 const largePixels=await sharp({create:{width:5000,height:5000,channels:3,background:'red'}}).png().toBuffer();
 for(const bytes of [Buffer.from('<svg/>'),tiny,largePixels,Buffer.alloc(4*1024*1024+1)]){const f=fixture();assert.equal((await POST(request(bytes))).status,400);assert.equal(uploads(f).length,0);}
});
test('private GET rechecks post access and ignores supplied object paths',async()=>{
 const url=`https://fixture.example.invalid/api/community/wall-photos?post=${id(401)}&photo=1&path=evil`;
 for(const [patch,status] of [[{user:null},401],[{visible:false},404]]){const f=fixture(patch);assert.equal((await GET(new Request(url))).status,status);assert.equal(f.calls.filter(x=>x?.download).length,0);}
 const f=fixture({stored:input});const response=await GET(new Request(url));assert.equal(response.status,200);assert.match(response.headers.get('cache-control'),/no-store/);assert.equal(response.headers.get('cross-origin-resource-policy'),'same-origin');assert.equal(f.calls.find(x=>x?.download).download.path,`${id(3)}/${id(950)}/${'a'.repeat(64)}.jpg`);
});

test('photo bytes are withheld when access, attachment or source validation changes during Storage download',async()=>{
 for(const onDownload of [f=>{f.visible=false;},f=>{f.changedPath=true;},f=>{f.pathError={message:'PRIVATE lookup failure'};}]){
  const f=fixture({stored:input,onDownload});
  const response=await GET(new Request(`https://fixture.example.invalid/api/community/wall-photos?post=${id(401)}&photo=1`));
  assert.equal(response.status,404);assert.equal(f.calls.filter(x=>x?.rpc==='get_wall_photo_path').length,2);
  assert.doesNotMatch(await response.text(),/PRIVATE/);assert.match(response.headers.get('cache-control'),/no-store/);
 }
});
