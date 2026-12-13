import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
const {outputFiles}=await build({entryPoints:['lib/community-feed.ts'],bundle:true,write:false,platform:'node',format:'esm'});
const {parseCommunityFeed,appendFeedItems}=await import(`data:text/javascript;base64,${Buffer.from(outputFiles[0].text).toString('base64')}`);
const id='00000000-0000-4000-8000-00000000000a',sort_key='2026-11-14T12:00:00';
const post={id,title:'Event',description:'Plain <script>text</script>',event_date:'2026-11-14',event_time:null,event_timezone:'Asia/Jakarta',historical:false,like_count:0,comment_count:0,liked:false,can_comment:true,can_moderate:false,tagged_members:[],photos:[]};
const wall=()=>({kind:'wall',id,sort_key,post:{...post}});
const page=item=>({items:[item],next_cursor:null});
test('feed uses original ID and minimal content projection without private fields',()=>{
 const parsed=parseCommunityFeed(page({...wall(),private_field:'secret',post:{...post,email:'private'}}));
 assert.deepEqual(parsed,{items:[{kind:'wall',id,post}],next_cursor:null});
 const notice={kind:'announcement',id,sort_key,title:'Notice',description:'text',created_at:'2026-11-14T05:00:00+00:00',email:'private'};
 assert.deepEqual(parseCommunityFeed(page(notice)).items,[{kind:'announcement',id,title:'Notice',description:'text',created_at:notice.created_at}]);
});
test('Home rejects historical walls, invalid identity, duplicate identity and malformed kinds',()=>{
 for(const value of [page({...wall(),post:{...post,historical:true}}),page({...wall(),post:{...post,id:id.replace('00a','00b')}}),page({...wall(),kind:'external'}),{items:[wall(),{...wall(),id:id.toUpperCase(),post:{...post,id:id.toUpperCase()}}],next_cursor:null},page({...wall(),sort_key:'infinity'}),{items:Array(51).fill(wall()),next_cursor:null}])assert.throws(()=>parseCommunityFeed(value));
 assert.equal(parseCommunityFeed(page({...wall(),id:id.toUpperCase(),post:{...post,id:id.toUpperCase()}})).items[0].id,id);
});
test('continuations bind to exact final item and valid date',()=>{
 assert.deepEqual(parseCommunityFeed({items:[wall()],next_cursor:{id,sort_key}}).next_cursor,{id,sort_key});
 for(const cursor of [{id,sort_key:'2025-01-01T00:00:00'},{id:'invalid',sort_key},{id,sort_key:'NaN'}])assert.throws(()=>parseCommunityFeed({items:[wall()],next_cursor:cursor}));
 const historical={...post,historical:true};
 assert.equal(parseCommunityFeed({posts:[historical],next_cursor:{id,event_date:post.event_date}},true).items[0].post.historical,true);
 for(const event_date of ['2026-02-30','2025-11-14'])assert.throws(()=>parseCommunityFeed({posts:[historical],next_cursor:{id,event_date}},true));
});
test('overlapping pages append without duplicating or modifying existing shared IDs',()=>{
 const first=parseCommunityFeed(page(wall())).items;
 const next=[...first,{kind:'announcement',id:id.replace('00a','00b'),title:'Second',description:'text',created_at:'2026-11-14T00:00:00Z'}];
 assert.equal(appendFeedItems(first,next).length,2);assert.equal(first.length,1);assert.equal(next.length,2);
});

test('shared dojo name is bounded server metadata, never a client audience selector',()=>{
 assert.equal(parseCommunityFeed({posts:[post],next_cursor:null,wall_name:'Chushin / Zhongxin'},true).wall_name,'Chushin / Zhongxin');
 assert.equal(parseCommunityFeed({posts:[post],next_cursor:null,wall_name:null},true).wall_name,null);
 for(const wall_name of [42,{},'x'.repeat(101)])assert.throws(()=>parseCommunityFeed({posts:[post],next_cursor:null,wall_name},true));
 assert.equal(parseCommunityFeed({...page(wall()),wall_name:'Ignored on Home'}).wall_name,undefined);
});
