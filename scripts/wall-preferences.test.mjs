import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
const {outputFiles}=await build({entryPoints:['lib/wall-preferences.ts'],bundle:true,write:false,platform:'node',format:'esm'});
const {parseWallPreferences}=await import(`data:text/javascript;base64,${Buffer.from(outputFiles[0].text).toString('base64')}`);
const base={birthday_enabled:false,effective_birthday:false,can_enable_birthday:true,version:0};
test('preferences return only own minimal flags and version, without DOB or audit identity',()=>{
 assert.deepEqual(parseWallPreferences({...base,date_of_birth:'2000-01-01',age:26,member_id:'private',consent_birth_date:'2000-01-01'}),base);
 assert.deepEqual(parseWallPreferences({...base,birthday_enabled:true,can_enable_birthday:false}),{...base,birthday_enabled:true,can_enable_birthday:false});
});
test('malformed consent or impossible effective state fails closed',()=>{
 for(const value of [null,[],{...base,birthday_enabled:'true'},{...base,effective_birthday:'false'},{...base,version:-1},{...base,version:0.5},{...base,can_enable_birthday:null},{...base,effective_birthday:true},{...base,birthday_enabled:true,can_enable_birthday:false,effective_birthday:true}])assert.throws(()=>parseWallPreferences(value));
});
