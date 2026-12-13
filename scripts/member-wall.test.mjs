import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
const {outputFiles}=await build({entryPoints:['lib/member-wall.ts'],bundle:true,write:false,platform:'node',format:'esm'});
const {parseMemberWall,appendWallPosts,parseWallComments}=await import(`data:text/javascript;base64,${Buffer.from(outputFiles[0].text).toString('base64')}`);
const post={id:'00000000-0000-4000-8000-000000000001',title:'A post',description:'<script>text only</script>',event_date:'2020-02-03',event_time:null,event_timezone:'Asia/Jakarta',historical:true,like_count:0,comment_count:0,liked:false,can_comment:true,can_moderate:false,tagged_members:[]};
const data=()=>({member_id:'JS-2',name:'Member',can_edit:false,appearance:{theme:'ink',background:'plain',version:0},wallpaper:{version:0,has_photo:false},posts:[{...post,photos:[]}],next_cursor:null});
test('wall response retains only public wall fields, never internal profile or storage fields',()=>{
 const input={...data(),private_details:{email:'private@example.invalid'},personal_edit_id:'private-id',wallpaper:{...data().wallpaper,object_path:'private/path'},posts:[{...post,email:'private@example.invalid'}]};
 const parsed=parseMemberWall(input);assert.deepEqual(parsed,data());assert.equal(parsed.posts[0].description,post.description);
});
test('invalid authority, appearance, counts, cursor or page size fail closed',()=>{
 for(const value of [{...data(),can_edit:'true'},{...data(),wallpaper:{version:0,has_photo:'yes'}},{...data(),appearance:{theme:'url(evil)',background:'plain',version:0}},{...data(),next_cursor:{id:'bad',event_date:'2020-02-03'}},{...data(),posts:[{...post,like_count:-1}]},{...data(),posts:Array(51).fill(post)}])assert.throws(()=>parseMemberWall(value));
});
test('overlapping pages retain one copy per post and do not mutate source arrays',()=>{
 const first=[post],next=[post,{...post,id:'00000000-0000-4000-8000-000000000002'}];
 const result=appendWallPosts(first,next);assert.equal(result.length,2);assert.equal(first.length,1);assert.equal(next.length,2);assert.equal(result[0],post);
});

test('comments strip private author fields and reject malformed authority, versions and oversized pages',()=>{
 const comment={id:post.id,body:'Safe text',version:1,created_at:'2026-11-14T01:00:00Z',is_mine:false,author_name:'Member',author_member_id:null};
 assert.deepEqual(parseWallComments({comments:[{...comment,email:'private@example.invalid',member_id:'private'}],next_cursor:null}),{comments:[comment],next_cursor:null});
 for(const invalid of [{...comment,is_mine:'true'},{...comment,version:0},{...comment,id:'bad'},{...comment,body:'a'.repeat(2001)}])assert.throws(()=>parseWallComments({comments:[invalid],next_cursor:null}));
 assert.throws(()=>parseWallComments({comments:Array(51).fill(comment),next_cursor:null}));
 assert.throws(()=>parseMemberWall({...data(),posts:[{...post,can_moderate:'true'}]}));
 for(const photos of [[1,1],[0],[7],['https://untrusted.invalid/photo']])assert.throws(()=>parseMemberWall({...data(),posts:[{...post,photos}]}));
});
