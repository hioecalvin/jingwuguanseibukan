import assert from 'node:assert/strict';
import test from 'node:test';
import {build} from 'esbuild';
import {fileURLToPath} from 'node:url';
const {outputFiles}=await build({entryPoints:[fileURLToPath(new URL('../lib/wall-events.ts',import.meta.url))],bundle:true,write:false,platform:'node',format:'esm'});
const {projectWallEvent,canAuthorWallPost}=await import(`data:text/javascript;base64,${Buffer.from(outputFiles[0].contents).toString('base64')}`);
const id=n=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
const base={sourceId:id(1),memberRecordId:id(2),memberName:'Synthetic Member',classId:id(3),className:'Aikido',dojoId:id(4),dojoName:'Original Dojo',eventDate:'2018-04-03',verified:true,revision:1,revoked:false};
const enrollment={...base,kind:'enrollment',transition:'first_js_join',effective:true};
const promotion={...base,kind:'promotion',confirmed:true,outcome:'pass',awardedGrade:'Shodan',announcementId:null,historicalDojoVerified:true};

test('welcome types distinguish first enrollment, additional class and new dojo without requiring Auth',()=>{
 for(const transition of ['first_js_join','additional_class','new_dojo']){
  const post=projectWallEvent({...enrollment,transition},'live');
  assert.equal(post.memberRecordId,id(2));assert.equal(post.eventDate,'2018-04-03');assert.equal(post.notify,true);
 }
 assert.match(projectWallEvent(enrollment,'live').description,/officially joined Jingwuguan/);
 assert.match(projectWallEvent({...enrollment,transition:'additional_class'},'live').title,/New Martial Arts/);
 assert.doesNotMatch(projectWallEvent({...enrollment,transition:'new_dojo'},'live').description,/joined Jingwuguan/);
});
test('pending enrollment and administrative corrections never create false welcomes',()=>{
 for(const patch of [{effective:false},{verified:false},{transition:'administrative_correction'}])assert.equal(projectWallEvent({...enrollment,...patch},'live'),null);
});
test('promotion requires a confirmed pass and exact verified historical dojo and grade',()=>{
 for(const patch of [{confirmed:false},{outcome:'pending'},{outcome:'fail'},{outcome:'lost'},{outcome:'skipped'},{awardedGrade:null},{historicalDojoVerified:false}])assert.equal(projectWallEvent({...promotion,...patch},'live'),null);
 assert.match(projectWallEvent({...promotion,className:'Taijiquan',awardedGrade:'Gaoyi'},'live').description,/Taijiquan Gaoyi at Original Dojo/);
});
test('historical projection keeps actual event date and cannot fan out or enter home feed',()=>{
 for(const source of [enrollment,promotion]){
  const post=projectWallEvent(source,'historical');
  assert.equal(post.notify,false);assert.equal(post.includeInHomeFeed,false);assert.equal(post.eventDate,'2018-04-03');
 }
});
test('batch promotions reuse their original announcement and never repeat notifications',()=>{
 const a=projectWallEvent({...promotion,announcementId:id(5)},'live');
 const b=projectWallEvent({...promotion,sourceId:id(6),memberRecordId:id(7),announcementId:id(5)},'live');
 assert.equal(a.originalAnnouncementId,b.originalAnnouncementId);assert.notEqual(a.sourceKey,b.sourceKey);
 assert.equal(a.notify,false);assert.equal(b.notify,false);
});
test('correction and revocation preserve source identity instead of creating independent posts',()=>{
 const original=projectWallEvent(promotion,'live');
 const correction=projectWallEvent({...promotion,revision:2,awardedGrade:'2nd Dan',eventDate:'2018-04-04'},'live');
 const revoked=projectWallEvent({...promotion,revision:3,revoked:true},'live');
 assert.equal(original.sourceKey,correction.sourceKey);assert.equal(original.sourceKey,revoked.sourceKey);
 assert.equal(correction.revision,2);assert.equal(correction.notify,false);assert.equal(revoked.state,'retracted');assert.equal(revoked.notify,false);assert.equal(revoked.includeInHomeFeed,false);
});
test('missing historical evidence remains unprojected instead of inventing dates or a dojo',()=>{
 for(const patch of [{eventDate:null},{eventDate:'2018-02-30'},{dojoId:null},{dojoName:null},{verified:false}])assert.equal(projectWallEvent({...promotion,...patch},'historical'),null);
 assert.throws(()=>projectWallEvent({...promotion,memberRecordId:'JS-0001'},'live'));
 assert.throws(()=>projectWallEvent({...promotion,revision:0},'live'));
 assert.throws(()=>projectWallEvent(promotion,'untrusted'));
});
test('only Super Admin and explicit assigned Dojo Admin can author within every selected scope',()=>{
 const scopes=[{dojoId:id(4),classId:id(3)}];
 const member={appAccessAllowed:true,superAdmin:false,assignedDojos:[]};
 assert.equal(canAuthorWallPost(member,scopes),false);
 // Instructor and former Class Admin labels cannot create authority.
 assert.equal(canAuthorWallPost({...member,instructor:true,classAdmin:true},scopes),false);
 const admin={...member,assignedDojos:scopes};
 assert.equal(canAuthorWallPost(admin,scopes),true);
 assert.equal(canAuthorWallPost(admin,[...scopes,{dojoId:id(8),classId:id(3)}]),false);
 assert.equal(canAuthorWallPost(admin,[{dojoId:id(4),classId:id(9)}]),false);
 assert.equal(canAuthorWallPost({...member,superAdmin:true},[{dojoId:id(8),classId:id(9)}]),true);
 assert.equal(canAuthorWallPost({...admin,appAccessAllowed:false,superAdmin:true},scopes),false);
 assert.equal(canAuthorWallPost({...member,superAdmin:true},[]),false);
 assert.equal(canAuthorWallPost({...member,superAdmin:true},[{dojoId:'invalid',classId:id(3)}]),false);
});
