import assert from 'node:assert/strict';
import test from 'node:test';
import {readFile} from 'node:fs/promises';
import {transform} from 'esbuild';
const {code}=await transform(await readFile(new URL('../lib/wall-celebrations.ts',import.meta.url),'utf8'),{loader:'ts',format:'esm'});
const {civilDate,schoolDate,memberCelebrations,dojoCelebration}=await import(`data:text/javascript;base64,${Buffer.from(code).toString('base64')}`);
const member={memberRecordId:'00000000-0000-4000-8000-000000000001',name:'Synthetic Member',accountStatus:'active',deceased:false,
 memberships:[{status:'active',classActive:true}],birthday:'1990-02-28',birthdayVisible:true,guardianConsentVerified:false,
 originalJsJoinedDate:'2020-02-28',originalJsJoinedDateVerified:true};
const now=new Date('2026-02-28T05:00:00Z');
test('Jakarta date, valid dates and leap century boundaries',()=>{
 assert.equal(schoolDate(new Date('2026-02-27T18:00:00Z'),'Asia/Jakarta'),'2026-02-28');
 for(const date of ['2025-02-29','1900-02-29','2026-04-31','2026-00-01','2026-1-1','0000-01-01'])assert.equal(civilDate(date),null);
 assert.equal(civilDate('2000-02-29').day,29);
 assert.throws(()=>schoolDate(now,'invalid/timezone'));
});
test('birthday exposes day/month only, never age or date of birth; retries reuse permanent event keys',()=>{
 const events=memberCelebrations(member,now,'Asia/Jakarta');
 assert.equal(events.length,2);assert.equal(events[0].dateLabel,'28 February');
 assert.equal(events[0].eventKey,'birthday:00000000-0000-4000-8000-000000000001:2026');
 assert.deepEqual(events,memberCelebrations(member,now,'Asia/Jakarta'));
 assert.equal(JSON.stringify(events[0]).includes('1990'),false);
 assert.deepEqual(Object.keys(events[0]).sort(),['dateLabel','description','eventDate','eventKey','kind','title']);
});
test('inactive, terminated, deceased, Break and inactive class cannot generate new celebrations',()=>{
 for(const accountStatus of ['inactive','terminated','pending'])assert.deepEqual(memberCelebrations({...member,accountStatus},now,'Asia/Jakarta'),[]);
 assert.deepEqual(memberCelebrations({...member,deceased:true},now,'Asia/Jakarta'),[]);
 for(const status of ['break','break_1','break_2','inactive','pending'])assert.deepEqual(memberCelebrations({...member,memberships:[{status,classActive:true}]},now,'Asia/Jakarta'),[]);
 assert.deepEqual(memberCelebrations({...member,memberships:[{status:'active',classActive:false}]},now,'Asia/Jakarta'),[]);
});
test('birthday opt-in and minor consent fail closed, without preventing an eligible membership anniversary',()=>{
 for(const extra of [{birthdayVisible:false},{birthday:'2015-02-28'}])assert.deepEqual(memberCelebrations({...member,...extra},now,'Asia/Jakarta').map(x=>x.kind),['membership_anniversary']);
 assert.equal(memberCelebrations({...member,birthday:'2015-02-28',guardianConsentVerified:true},now,'Asia/Jakarta').length,2);
});
test('February 29 uses February 28 only in non-leap years',()=>{
 const leapMember={...member,birthday:'2000-02-29',originalJsJoinedDate:'2020-02-29'};
 assert.equal(memberCelebrations(leapMember,now,'Asia/Jakarta').length,2);
 assert.equal(memberCelebrations(leapMember,new Date('2028-02-28T05:00:00Z'),'Asia/Jakarta').length,0);
 assert.equal(memberCelebrations(leapMember,new Date('2028-02-29T05:00:00Z'),'Asia/Jakarta').length,2);
});
test('every completed membership year qualifies, using only verified original date and never backfilling earlier days',()=>{
 for(const years of [1,2,3,4,5,11,12,13,21,102]){
  const event=memberCelebrations({...member,originalJsJoinedDate:`${2026-years}-02-28`},now,'Asia/Jakarta').find(x=>x.kind==='membership_anniversary');
  assert.equal(event.completedYears,years);
 }
 for(const patch of [{originalJsJoinedDate:null},{originalJsJoinedDateVerified:false},{originalJsJoinedDate:'2026-02-28'},{originalJsJoinedDate:'2027-02-28'},{originalJsJoinedDate:'2020-02-27'}]){
  assert.equal(memberCelebrations({...member,...patch},now,'Asia/Jakarta').some(x=>x.kind==='membership_anniversary'),false);
 }
});
test('dojo anniversaries have independent keys, exact established dates and active-only eligibility',()=>{
 const dojo={dojoRecordId:member.memberRecordId,name:'Synthetic Dojo',active:true,establishmentDate:'2010-02-28'};
 const event=dojoCelebration(dojo,now,'Asia/Jakarta');
 assert.equal(event.completedYears,16);assert.match(event.eventKey,/^dojo_anniversary:/);
 assert.notEqual(event.eventKey,memberCelebrations(member,now,'Asia/Jakarta')[0].eventKey);
 for(const patch of [{active:false},{establishmentDate:null},{establishmentDate:'2026-02-28'},{establishmentDate:'2027-02-28'}])assert.equal(dojoCelebration({...dojo,...patch},now,'Asia/Jakarta'),null);
});
