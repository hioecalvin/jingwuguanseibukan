import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
import {createRequire} from 'node:module';
import sharp from 'sharp';

const fixtureKey='__jwgWallpaperRouteTest';
const modules={
 '@/lib/application-origin':`export function configuredApplicationOrigin(){return 'https://fixture.example.invalid'}`,
 '@/lib/supabase/server':`export async function createClient(){return globalThis.${fixtureKey}.client}`,
 '@/lib/supabase/admin':`export function createAdminClient(){return globalThis.${fixtureKey}.admin}`,
 '@/lib/security/durable-rate-limit':`export async function consumeDurableRateLimit(){return {allowed:globalThis.${fixtureKey}.allowed}}`,
};
const {outputFiles}=await build({entryPoints:['app/api/account/wallpaper/route.ts'],bundle:true,write:false,platform:'node',format:'cjs',packages:'external',alias:{'@':process.cwd()},plugins:[{
 name:'isolated-wallpaper-dependencies',setup(builder){
  builder.onResolve({filter:/^@\/lib\//},args=>args.path in modules?{path:args.path,namespace:'wallpaper-fixture'}:undefined);
  builder.onLoad({filter:/.*/,namespace:'wallpaper-fixture'},args=>({contents:modules[args.path],loader:'js'}));
 }
}]});
const compiledModule={exports:{}};
new Function('require','module','exports',outputFiles[0].text)(createRequire(import.meta.url),compiledModule,compiledModule.exports);
const {POST,GET,DELETE}=compiledModule.exports;
const memberId='00000000-0000-4000-8000-000000000001';
const objectPath=`${memberId}/00000000-0000-4000-8000-000000000002.jpg`;
const photo=await sharp({create:{width:2400,height:1600,channels:3,background:'blue'}}).withExif({IFD0:{Artist:'PRIVATE OWNER'}}).png().toBuffer();
function fixture(patch={}){
 process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED="true";
 process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED="true";
 const f={allowed:true,user:{id:memberId},active:true,version:0,visible:true,uploadError:null,submitError:null,calls:[],...patch};
 f.client={auth:{getUser:async()=>{f.calls.push('auth');return {data:{user:f.user},error:null}}},rpc:async(name,args)=>{
  f.calls.push({rpc:name,args});
  if(name==='get_my_wallpaper')return {data:f.active?{version:f.version,has_photo:false}:null,error:f.active?null:{message:'blocked'}};
  if(name==='get_member_wallpaper')return {data:f.visible&&f.active?{object_path:f.changedPath?objectPath.replace("000000000002.jpg","000000000003.jpg"):objectPath}:null,error:f.pathError??null};
  if(name==='reserve_wallpaper_upload')return {data:f.reservationError?null:f.reservationPath??`${memberId}/${args.request_id}.jpg`,error:f.reservationError??null};
  if(name==='set_my_wallpaper')return {data:f.submitError?null:{version:args.expected_version+1,has_photo:args.object_path!==null},error:f.submitError};
  throw new Error('Unexpected RPC');
 }};
 f.admin={storage:{from:bucket=>({
  upload:async(path,bytes,options)=>{f.calls.push({upload:{bucket,path,bytes,options}});return {error:f.uploadError}},
  download:async(path)=>{f.calls.push({download:{bucket,path}});f.onDownload?.(f);return {data:new Blob(['synthetic jpeg']),error:null}},
 })}};
 globalThis[fixtureKey]=f;return f;
}
function request(body=photo,headers={},method='POST'){return new Request('https://fixture.example.invalid/api/account/wallpaper',{method,headers:{origin:'https://fixture.example.invalid','content-type':'image/png','x-wallpaper-version':'0',...headers},...(method==='POST'?{body}:{})});}
const uploads=f=>f.calls.filter(x=>x?.upload);
test('origin, type and revision guards reject before account access',async()=>{
 for(const [headers,status] of [[{origin:'https://other.invalid'},403],[{'content-type':'image/svg+xml'},415],[{'x-wallpaper-version':'-1'},400]]) {
  const f=fixture();assert.equal((await POST(request(photo,headers))).status,status);assert.deepEqual(f.calls,[]);
 }
});
test('unauthenticated, blocked, stale and rate-limited uploads never reach Storage',async()=>{
 for(const [patch,status] of [[{user:null},401],[{active:false},403],[{version:1},409],[{allowed:false},429]]) {
  const f=fixture(patch);assert.equal((await POST(request())).status,status);assert.equal(uploads(f).length,0);
 }
});
test('photo is re-encoded as bounded JPEG without metadata, uploaded once and linked as the caller',async()=>{
 const f=fixture();const response=await POST(request());assert.equal(response.status,200);
 assert.deepEqual(await response.json(),{version:1,has_photo:true});
 const {upload}=uploads(f)[0];assert.equal(upload.bucket,'member-wallpapers');assert.match(upload.path,new RegExp(`^${memberId}/[0-9a-f-]{36}\\.jpg$`));
 assert.deepEqual(upload.options,{contentType:'image/jpeg',upsert:false,cacheControl:'0'});
 const reserved=f.calls.find(x=>x?.rpc==='reserve_wallpaper_upload');
 assert.equal(reserved.args.byte_size,upload.bytes.length);assert.equal(reserved.args.expected_version,0);
 assert.equal(upload.path,`${memberId}/${reserved.args.request_id}.jpg`);
 assert.ok(f.calls.indexOf(reserved)<f.calls.indexOf(uploads(f)[0]));
 const meta=await sharp(upload.bytes).metadata();assert.equal(meta.width,1920);assert.equal(meta.height,1280);assert.equal(meta.exif,undefined);assert.equal(meta.format,'jpeg');
 assert.deepEqual(f.calls.at(-1),{rpc:'set_my_wallpaper',args:{object_path:upload.path,expected_version:0}});
});

test('denied, stale, uncertain or mismatched reservation never reaches Storage or attaches',async()=>{
 for(const patch of [{reservationError:{code:'54000',message:'PRIVATE'}},{reservationError:{code:'55000'}},{reservationError:{code:'40001'}},{reservationError:{code:'PT409'}},{reservationPath:'another-owner/object.jpg'}]) {
  const f=fixture(patch);const response=await POST(request());
  assert.equal(response.status,['40001','PT409'].includes(patch.reservationError?.code)?409:503);
  assert.doesNotMatch(await response.text(),/PRIVATE/);assert.equal(uploads(f).length,0);
  assert.equal(f.calls.some(x=>x?.rpc==='set_my_wallpaper'),false);
 }
});
test('corrupt, tiny and oversized images never reach storage',async()=>{
 for(const body of [Buffer.from('<svg></svg>'),Buffer.alloc(5*1024*1024+1),await sharp({create:{width:30,height:20,channels:3,background:'red'}}).jpeg().toBuffer()]) {
  const f=fixture();assert.equal((await POST(request(body))).status,400);assert.equal(uploads(f).length,0);
 }
});
test('provider failures are private and ambiguous commits never delete stored bytes',async()=>{
 for(const patch of [{uploadError:{message:'PRIVATE'}},{submitError:{message:'PRIVATE'}},{submitError:{code:'40001',message:'PRIVATE'}},{submitError:{code:'PT409',message:'PRIVATE'}}]) {
  const f=fixture(patch);const response=await POST(request());assert.equal(response.status,['40001','PT409'].includes(patch.submitError?.code)?409:503);assert.doesNotMatch(await response.text(),/PRIVATE/);
  if(patch.uploadError)assert.equal(f.calls.some(x=>x?.rpc==='set_my_wallpaper'),false);
 }
});
test('remove only clears caller pointer with expected revision; does not remove physical objects',async()=>{
 const f=fixture();const response=await DELETE(request(null,{},'DELETE'));assert.equal(response.status,200);assert.deepEqual(await response.json(),{version:1,has_photo:false});
 assert.equal(uploads(f).length,0);assert.deepEqual(f.calls.at(-1),{rpc:'set_my_wallpaper',args:{object_path:null,expected_version:0}});
});
test('private viewing checks identity and visibility before any privileged download',async()=>{
 for(const [patch,status] of [[{user:null},401],[{active:false},404],[{visible:false},404]]) {
  const f=fixture(patch);assert.equal((await GET(new Request('https://fixture.example.invalid/api/account/wallpaper?member=JS-2'))).status,status);
  assert.equal(f.calls.some(x=>x?.download),false);
 }
 const f=fixture();const response=await GET(new Request('https://fixture.example.invalid/api/account/wallpaper?member=JS-2&path=arbitrary'));
 assert.equal(response.status,200);assert.equal(response.headers.get('cache-control'),'private, no-store');assert.equal(response.headers.get('cross-origin-resource-policy'),'same-origin');
 assert.deepEqual(f.calls.find(x=>x?.download),{download:{bucket:'member-wallpapers',path:objectPath}});
 assert.equal(f.calls.filter(x=>x?.rpc==='get_member_wallpaper').length,2);
});


test('disabled walls reject wallpaper reads, uploads and removal before identity or Storage access',async()=>{
 const f=fixture();process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED='false';
 for(const [handler,req] of [[GET,new Request('https://fixture.example.invalid/api/account/wallpaper?member=JS-2')],[POST,request()],[DELETE,request(null,{},'DELETE')]]){
  assert.equal((await handler(req)).status,404);
 }
 assert.deepEqual(f.calls,[]);
});

test('downloaded wallpaper is withheld after access loss, status change, replacement or lookup failure',async()=>{
 for(const onDownload of [f=>{f.visible=false;},f=>{f.active=false;},f=>{f.changedPath=true;},f=>{f.pathError={message:'PRIVATE'};}]){
  const f=fixture({onDownload});
  const response=await GET(new Request('https://fixture.example.invalid/api/account/wallpaper?member=JS-2'));
  assert.equal(response.status,404);assert.equal(f.calls.filter(x=>x?.rpc==='get_member_wallpaper').length,2);
  assert.doesNotMatch(await response.text(),/PRIVATE|synthetic jpeg/);
  assert.match(response.headers.get('cache-control'),/no-store/);
 }
});

test('upload gate defaults closed while private viewing and wallpaper removal still work',async()=>{
 for(const value of [undefined,'false']) {
  const f=fixture();
  if(value===undefined)delete process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED;
  else process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED=value;
  assert.equal((await POST(request())).status,404);assert.deepEqual(f.calls,[]);
  assert.equal((await GET(new Request('https://fixture.example.invalid/api/account/wallpaper?member=JS-2'))).status,200);
  assert.equal((await DELETE(request(null,{},'DELETE'))).status,200);
  assert.equal(f.calls.some(x=>x?.upload||x?.rpc==='reserve_wallpaper_upload'),false);
 }
});
