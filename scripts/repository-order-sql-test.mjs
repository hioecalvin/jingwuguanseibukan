import assert from 'node:assert/strict';
import {spawnSync,spawn} from 'node:child_process';
import {mkdtempSync,readFileSync,writeFileSync,openSync,closeSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {createServer} from 'node:net';
const bin='C:/Users/hioec/.codex/.chatgpt-projects/g-p-6a82d9108974819182fef42ef83189ba/tools/postgresql-17.11/pgsql/bin';
const root=mkdtempSync(join(tmpdir(),'jwg-order-synthetic-'));
const port=await new Promise(r=>{const s=createServer();s.listen(0,'127.0.0.1',()=>{const p=s.address().port;s.close(()=>r(p));});});
const env=Object.fromEntries(Object.entries(process.env).filter(([k])=>!/(^PG|SUPABASE|DATABASE|TOKEN|SECRET|PASSWORD)/i.test(k)));
function run(name,args,input){const r=spawnSync(join(bin,name+'.exe'),args,{input,env,windowsHide:true,encoding:'utf8',timeout:60000,maxBuffer:4e6});if(r.status!==0)throw Error(r.stderr||r.error||`${name} failed`);return r.stdout.trim();}
const args=['-X','-qAt','-h','127.0.0.1','-p',String(port),'-U','postgres','-d','postgres','-v','ON_ERROR_STOP=1'];
const q=s=>run('psql',args,s);
const id=n=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
const request=(ids,expected)=>`select public.reorder_repository_content('${id(10)}','${id(20)}','${id(30)}',array[${ids.map(n=>`'${id(n)}'::uuid`).join(',')}],'${JSON.stringify(expected)}');`;
const snapshot={ [id(1)]:1,[id(2)]:2,[id(3)]:3 };
const reordered={ [id(1)]:2,[id(2)]:3,[id(3)]:1 };
const auth=`set role authenticated; set request.jwt.claim.sub='${id(90)}';`;
let started=false,passed=false;
try{
  run('initdb',['-D',join(root,'data'),'-U','postgres','--auth=trust','--no-locale','--encoding=UTF8']);
  const log=openSync(join(root,'control.log'),'a');try{const r=spawnSync(join(bin,'pg_ctl.exe'),['-D',join(root,'data'),'-l',join(root,'server.log'),'-o',`-h 127.0.0.1 -p ${port}`,'-w','start'],{env,windowsHide:true,stdio:['ignore',log,log],timeout:30000});assert.equal(r.status,0);}finally{closeSync(log);}started=true;
  q(`create role anon;create role authenticated;create role service_role;
    create schema auth;grant usage on schema auth to authenticated;
    create function auth.uid() returns uuid language sql as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
    create function public.is_repository_uploader(uuid,uuid) returns boolean language sql as $$select $1='${id(10)}'::uuid and $2='${id(90)}'::uuid$$;
    create table ranks(id uuid primary key,class_id uuid);create table sub_ranks(id uuid primary key,rank_id uuid);
    create table content(id uuid primary key,class_id uuid,rank_id uuid,sub_rank_id uuid,sort_order integer,title text,status text,video_id text,updated_at timestamptz default now());
    insert into ranks values('${id(20)}','${id(10)}');insert into sub_ranks values('${id(30)}','${id(20)}');
    insert into content values ('${id(1)}','${id(10)}','${id(20)}','${id(30)}',1,'First','published','mux-one',now()),
    ('${id(2)}','${id(10)}','${id(20)}','${id(30)}',2,'Second','draft','mux-two',now()),
    ('${id(3)}','${id(10)}','${id(20)}','${id(30)}',3,'Legacy','published','legacy',now());
    insert into content values('${id(4)}','${id(11)}','${id(21)}','${id(31)}',7,'Other','published','other',now());`);
  q(readFileSync('supabase/pending/101_repository_content_order.sql','utf8'));
  const metadata=q(`select jsonb_agg(to_jsonb(c)-'sort_order'-'updated_at' order by id) from content c;`);
  function denied(sql,code){q(`begin;${auth}do $$begin ${sql.replace(/^select /,'perform ')} raise exception 'Unexpected success';exception when sqlstate '${code}' then null;end$$;rollback;`);}
  denied(request([1,1,3],snapshot),'22023');
  denied(request([1,2,4],snapshot),'22023');
  denied(request([1,2],snapshot),'22023');
  denied(`perform set_config('request.jwt.claim.sub','${id(91)}',true);${request([3,1,2],snapshot).replace('select ','perform ')}`,'42501');
  // SELECT isn't permitted in PL/pgSQL without INTO; use PERFORM in exception assertions.
  q(`${auth}${request([3,1,2],snapshot)}`);
  assert.equal(q('select string_agg(title,\',\' order by sort_order) from content where class_id=\''+id(10)+'\';'),'Legacy,First,Second');
  assert.equal(q('select count(*) from repository_order_private.audit;'),'1');
  denied(request([1,2,3],snapshot),'40001');
  q(`${auth}${request([3,1,2],reordered)}`);assert.equal(q('select count(*) from repository_order_private.audit;'),'1');
  assert.equal(q(`select has_table_privilege('authenticated','public.content','UPDATE');`),'f');
  assert.equal(q(`select has_schema_privilege('authenticated','repository_order_private','USAGE');`),'f');
  assert.equal(q(`select has_function_privilege('anon','public.reorder_repository_content(uuid,uuid,uuid,uuid[],jsonb)','EXECUTE');`),'f');
  assert.equal(q(`select jsonb_agg(to_jsonb(c)-'sort_order'-'updated_at' order by id) from content c;`),metadata);
  // Hold the complete content writer lock, insert a new item, and let a stale save wait.
  const child=spawn(join(bin,'psql.exe'),args,{env,windowsHide:true,stdio:['pipe','pipe','pipe']});
  let output='',error='';child.stdout.on('data',b=>output+=b);child.stderr.on('data',b=>error+=b);
  child.stdin.write('begin;lock table content in share row exclusive mode;select \'LOCK_READY\';\n');
  const wait=async f=>{const until=Date.now()+10000;while(!f()){if(Date.now()>until)throw Error('Concurrency timeout');await new Promise(r=>setTimeout(r,25));}};
  await wait(()=>output.includes('LOCK_READY'));
  const rival=spawn(join(bin,'psql.exe'),args,{env,windowsHide:true,stdio:['pipe','pipe','pipe']});let rivalError='';rival.stderr.on('data',b=>rivalError+=b);rival.stdout.resume();
  const rivalExit=new Promise(r=>rival.on('exit',r));rival.stdin.end(`${auth}set application_name='jwg_order_rival';${request([1,2,3],reordered)}`);
  await wait(()=>q("select count(*) from pg_stat_activity where application_name='jwg_order_rival' and wait_event_type='Lock';")==='1');
  const childExit=new Promise(r=>child.on('exit',r));child.stdin.end(`insert into content values('${id(5)}','${id(10)}','${id(20)}','${id(30)}',4,'New','draft','new',now());commit;`);
  assert.equal(await childExit,0,error);assert.notEqual(await rivalExit,0);assert.match(rivalError,/Content changed/);
  assert.equal(q('select count(*) from repository_order_private.audit;'),'1');passed=true;
  console.log('PASS: atomic reorder, scope/duplicate/missing/stale denial, metadata preservation, private audit, ACL and concurrent insertion.');
}finally{
  let stopped=false;if(started){run('pg_ctl',['-D',join(root,'data'),'-m','fast','-w','stop']);stopped=true;}
  writeFileSync('repository-order-sql-result.json',JSON.stringify({passed,stopped,syntheticOnly:true,hostedChanges:false,root},null,2));
}
