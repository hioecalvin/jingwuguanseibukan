import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
import {createRequire} from 'node:module';
import sharp from 'sharp';
const {outputFiles}=await build({entryPoints:['lib/wallpaper-image.ts'],bundle:true,write:false,platform:'node',format:'cjs',packages:'external'});
const compiledModule={exports:{}};
new Function('require','module','exports',outputFiles[0].text)(createRequire(import.meta.url),compiledModule,compiledModule.exports);
const {normalizeWallpaper,readWallpaperBody}=compiledModule.exports;
test('all accepted formats normalize to JPEG without preserving metadata',async()=>{
 for(const format of ['jpeg','png','webp']) {
  const bytes=await sharp({create:{width:450,height:300,channels:4,background:'#12345677'}}).withExif({IFD0:{Artist:'PRIVATE'}})[format]().toBuffer();
  const result=await sharp(await normalizeWallpaper(bytes)).metadata();assert.equal(result.format,'jpeg');assert.equal(result.hasAlpha,false);assert.equal(result.exif,undefined);
 }
});
test('image decoding rejects SVG and excessive decoded pixels',async()=>{
 await assert.rejects(()=>normalizeWallpaper(Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="600" height="400"><rect width="600" height="400"/></svg>')));
 const bomb=await sharp({create:{width:5000,height:5000,channels:3,background:'red'}}).png().toBuffer();
 assert.ok(bomb.length<5*1024*1024);await assert.rejects(()=>normalizeWallpaper(bomb));
});
test('streaming body is bounded even without Content-Length',async()=>{
 let cancelled=false;
 const stream=new ReadableStream({pull(controller){controller.enqueue(new Uint8Array(1024*1024));},cancel(){cancelled=true;}});
 await assert.rejects(()=>readWallpaperBody(new Request('http://localhost',{method:'POST',body:stream,duplex:'half'})));
 assert.equal(cancelled,true);
 await assert.rejects(()=>readWallpaperBody(new Request('http://localhost')));
});
