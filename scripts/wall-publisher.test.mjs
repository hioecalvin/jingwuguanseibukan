import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
const {outputFiles}=await build({entryPoints:['lib/wall-publisher.ts'],bundle:true,write:false,platform:'node',format:'esm'});
const {parseWallPublishingContext,parseWallTagPage}=await import(`data:text/javascript;base64,${Buffer.from(outputFiles[0].text).toString('base64')}`);
const id=n=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
const scope={id:`${id(101)}:${id(201)}`,classId:id(101),dojoId:id(201),className:'Aikido',dojoName:'Chushin'};
const context={canPublish:true,allowedScopes:[scope],schoolDate:'2026-11-14',schoolTime:'12:00',schoolTimezone:'Asia/Jakarta'};
const candidate={recordId:id(2),memberId:'JS-0002',name:'Sample',scopeIds:[scope.id]};
test('publishing context strips private fields and rejects conflicting permissions, clocks and scopes',()=>{
 assert.deepEqual(parseWallPublishingContext({...context,secret:'private',allowedScopes:[{...scope,email:'private'}]}),context);
 for(const bad of [{...context,canPublish:'true'},{...context,canPublish:false},{...context,schoolTime:'25:00'},{...context,schoolTimezone:'UTC'},{...context,allowedScopes:[scope,scope]},{...context,allowedScopes:[{...scope,id:'wrong'}]}])assert.throws(()=>parseWallPublishingContext(bad));
 assert.equal(parseWallPublishingContext({...context,canPublish:false,allowedScopes:[]}).canPublish,false);
});
test('tag choices retain only minimal fields and reject out-of-scope, repeated or invalid pagination results',()=>{
 assert.deepEqual(parseWallTagPage({candidates:[{...candidate,email:'private',phone:'private'}],next_cursor:{recordId:id(2)}},[scope.id]),{candidates:[candidate],next_cursor:{recordId:id(2)}});
 for(const bad of [{candidates:[{...candidate,scopeIds:['wrong']}],next_cursor:null},{candidates:[candidate,candidate],next_cursor:null},{candidates:[candidate],next_cursor:{recordId:id(9)}},{candidates:Array(26).fill(candidate),next_cursor:null}])assert.throws(()=>parseWallTagPage(bad,[scope.id]));
});
