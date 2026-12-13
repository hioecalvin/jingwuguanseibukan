import assert from 'node:assert/strict';
import test from 'node:test';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';
import ts from 'typescript';

const props={allowedScopes:[],schoolDate:'2026-12-12'};
function panel(env){
 const dependencies={
  react:{},
  'react/jsx-runtime':{jsx:(type,props)=>({type,props})},
  '@/lib/supabase/client':{createClient(){throw Error('Disabled panel opened a client');}},
  '@/lib/member-wall':{},
  './wall-instructor-composer':{default:'appointment-composer'},
  '@/lib/wall-instructor-publication':{},
 };
 const output=ts.transpileModule(readFileSync('components/wall-instructor-panel.tsx','utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2022,jsx:ts.JsxEmit.ReactJSX}}).outputText;
 const fixtureModule={exports:{}};
 vm.runInNewContext(output,{module:fixtureModule,exports:fixtureModule.exports,process:{env},require(name){assert.ok(Object.hasOwn(dependencies,name),name);return dependencies[name];}},{timeout:1000});
 return fixtureModule.exports.default;
}
test('appointment publisher is absent unless both wall and adapter gates are explicitly enabled',()=>{
 for(const wall of [undefined,'false','true'])for(const instructor of [undefined,'false','TRUE','1','true']){
  if(wall==='true'&&instructor==='true')continue;
  assert.equal(panel({NEXT_PUBLIC_MEMBER_WALLS_ENABLED:wall,NEXT_PUBLIC_WALL_INSTRUCTOR_PUBLISHING_ENABLED:instructor})(props),null);
 }
});
test('explicit dual opt-in mounts the existing appointment publisher with unchanged scope',()=>{
 const element=panel({NEXT_PUBLIC_MEMBER_WALLS_ENABLED:'true',NEXT_PUBLIC_WALL_INSTRUCTOR_PUBLISHING_ENABLED:'true'})(props);
 assert.equal(typeof element.type,'function');
 assert.equal(element.props.allowedScopes,props.allowedScopes);
 assert.equal(element.props.schoolDate,props.schoolDate);
});
