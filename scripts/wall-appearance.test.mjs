import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import test from 'node:test';
import {transform} from 'esbuild';
const {code}=await transform(await readFile(new URL('../lib/wall-appearance.ts',import.meta.url),'utf8'),{loader:'ts',format:'esm'});
const {parseWallAppearance,wallThemes,wallBackgrounds}=await import(`data:text/javascript;base64,${Buffer.from(code).toString('base64')}`);
test('saved wall palettes and backgrounds roundtrip without adding profile fields',()=>{
 for(const theme of Object.keys(wallThemes)) for(const background of Object.keys(wallBackgrounds)) {
  assert.deepEqual(parseWallAppearance({theme,background,version:4,email:'private',rank:'fake'}),{theme,background,version:4});
 }
});
test('untrusted style, URL, prototype names and invalid versions are rejected',()=>{
 for(const theme of ['__proto__','constructor','url(https://external.invalid)','<script>','']) assert.throws(()=>parseWallAppearance({theme,background:'plain',version:0}));
 for(const version of [null,'1',-1,NaN,Infinity,0.5]) assert.throws(()=>parseWallAppearance({theme:'ink',background:'plain',version}));
 for(const input of [null,undefined,{}, {theme:'ink',background:'https://external.invalid',version:0}]) assert.throws(()=>parseWallAppearance(input));
});
function luminance(hex){const [r,g,b]=hex.slice(1).match(/../g).map(v=>parseInt(v,16)/255).map(v=>v<=0.04045?v/12.92:((v+0.055)/1.055)**2.4);return 0.2126*r+0.7152*g+0.0722*b;}
test('all member wall palettes retain readable text and controls',()=>{
 for(const palette of Object.values(wallThemes)) for(const foreground of [palette.text,palette.accent]) for(const background of [palette.panel,palette.background]) {
  assert.ok((luminance(foreground)+0.05)/(luminance(background)+0.05)>=4.5,`${palette.label} contrast`);
 }
});
