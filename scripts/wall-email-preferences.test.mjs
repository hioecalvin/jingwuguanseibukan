import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
const {outputFiles}=await build({entryPoints:['lib/wall-email-preferences.ts'],bundle:true,write:false,platform:'node',format:'esm'});
const {parseWallEmailPreference}=await import(`data:text/javascript;base64,${Buffer.from(outputFiles[0].text).toString('base64')}`);
const base={enabled:false,effective:false,can_enable:true,version:0};
test('email preference response exposes only flags/version, including paused consent',()=>{
 assert.deepEqual(parseWallEmailPreference({...base,email:'private@example.invalid',consent_address:'private',actor_id:'private'}),base);
 assert.deepEqual(parseWallEmailPreference({...base,enabled:true,can_enable:false}),{...base,enabled:true,can_enable:false});
});
test('email preference fails closed for malformed flags, version and effective consent',()=>{
 for(const bad of [null,[],{}, {...base,enabled:'true'},{...base,effective:'false'},{...base,can_enable:null},
  {...base,version:-1},{...base,version:0.5},{...base,version:2147483648},{...base,effective:true},
  {...base,enabled:true,can_enable:false,effective:true}]) assert.throws(()=>parseWallEmailPreference(bad));
});
