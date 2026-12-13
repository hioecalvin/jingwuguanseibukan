import assert from 'node:assert/strict';
import test from 'node:test';
import {loadRoute} from './load-route-test.mjs';
import ts from 'typescript';
import vm from 'node:vm';
import {readFileSync} from 'node:fs';
function loadComponent(path,dependencies){const result={exports:{}};const code=ts.transpileModule(readFileSync(path,'utf8'),{fileName:path,compilerOptions:{target:ts.ScriptTarget.ES2022,module:ts.ModuleKind.CommonJS,jsx:ts.JsxEmit.ReactJSX}}).outputText;vm.runInNewContext(code,{exports:result.exports,module:result,require:name=>{if(!(name in dependencies))throw Error('Unmocked '+name);return dependencies[name];}});return result.exports;}
const resource=loadRoute('lib/class-learning.ts',{});
const classId='00000000-0000-4000-8000-000000000001';
const other='00000000-0000-4000-8000-000000000002';
const entry={id:'00000000-0000-4000-8000-000000000011',class_id:classId,language:'japanese',script:'fixture',pronunciation:'fixture',bahasa:'fixture',status:'published',revision:1,martial_arts:[{id:classId,name:'Aikido'}]};
test('dictionary rejects other-class entries and martial-art labels',()=>{
 assert.throws(()=>resource.parseDictionaryPage({items:[{...entry,class_id:other}],can_manage:false,next_cursor:null},classId));
 assert.throws(()=>resource.parseDictionaryPage({items:[{...entry,martial_arts:[{id:other,name:'Other'}]}],can_manage:false,next_cursor:null},classId));
});
test('dictionary rejects unpublished member payload, duplicate entries and unrelated cursor',()=>{
 for(const data of [{items:[{...entry,status:'draft'}],next_cursor:null},{items:[entry,entry],next_cursor:null},{items:[entry],next_cursor:{id:other}}])assert.throws(()=>resource.parseDictionaryPage({...data,can_manage:false},classId));
 const result=resource.parseDictionaryPage({items:[entry],can_manage:false,next_cursor:{id:entry.id}},classId);assert.equal(result.items.length,1);assert.equal(result.next,entry.id);
});
test('class context requires authenticated server decision for expected class',()=>{
 const context={id:classId,name:'Aikido',description:'',active:true,revision:0,enrolled:false,can_manage:false};
 assert.equal(resource.parseClassContext(context,classId).enrolled,false);
 assert.throws(()=>resource.parseClassContext(context,other));
 assert.throws(()=>resource.parseClassContext({...context,enrolled:'false'},classId));
});
const element=(type,props)=>({type,props:props??{}});
const runtime={'react/jsx-runtime':{jsx:element,jsxs:element,Fragment:'fragment'}};
function nodes(tree){if(Array.isArray(tree))return tree.flatMap(nodes);if(!tree||typeof tree!=='object')return [];const children=tree.props?.children;return [tree,...(Array.isArray(children)?children:[children]).flatMap(nodes)];}
test('About footer offers protected destinations only to enrolled members',()=>{
 const Footer=loadComponent('components/martial-art-about-actions.tsx',{...runtime,'next/link':{default:'a'}}).default;
 const enrolled=nodes(Footer({classId,enrolled:true,enrollmentAvailable:true})).filter(n=>n.type==='a');
 assert.deepEqual(enrolled.map(n=>n.props.href),[`/my-class/${classId}/dictionary`,`/my-class/${classId}/timeline`]);
 const visitor=nodes(Footer({classId,enrolled:false,enrollmentAvailable:true})).filter(n=>n.type==='a');assert.equal(visitor.length,1);assert.equal(visitor[0].props.href,`/my-class/${classId}/enroll`);
 assert.equal(nodes(Footer({classId,enrolled:false,enrollmentAvailable:false})).filter(n=>n.type==='a').length,0);
});
test('dictionary language filters and only supplied class choices act independently, with logos before names',()=>{
 const Filters=loadComponent('components/dictionary-filters.tsx',{...runtime,'@/components/class-logo':{default:'logo'}}).default;
 const changed=[];const classes=[{id:classId,name:'Aikido',dojos:[]},{id:other,name:'Taijiquan',dojos:[]}];
 const tree=Filters({classes,selectedClass:classId,language:'japanese',search:'term',onClass:id=>changed.push(['class',id]),onLanguage:value=>changed.push(['language',value]),onSearch:value=>changed.push(['search',value])});
 const all=nodes(tree),buttons=all.filter(n=>n.type==='button');
 buttons.find(n=>n.props.children==='Chinese').props.onClick();
 const classButtons=buttons.filter(n=>Array.isArray(n.props.children)&&n.props.children[0]?.type==='logo');
 assert.equal(classButtons.length,2);assert.equal(classButtons[0].props.children[0].props.name,'Aikido');classButtons[1].props.onClick();
 buttons.find(n=>n.props.children==='Clear').props.onClick();
 assert.deepEqual(changed,[['language','chinese'],['class',other],['search','']]);
});
test('martial-art label links to class About page with the canonical logo name',()=>{
 const Label=loadComponent('components/martial-art-link.tsx',{...runtime,'next/link':{default:'a'},'@/components/class-logo':{default:'logo'}}).default;
 const tree=Label({id:classId,name:'Karate'});assert.equal(tree.props.href,`/my-class/${classId}/about`);assert.equal(tree.props.children[0].props.name,'Karate');
});
