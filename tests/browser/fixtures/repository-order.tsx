import React, { useState } from 'react';
import { createRoot } from 'react-dom/client';
import RepositoryContentOrder from '../../../components/repository-content-order';
const initial=[{id:'a',title:'First lesson',sort_order:1},{id:'b',title:'Second lesson',sort_order:2},{id:'c',title:'Third lesson',sort_order:3}];
declare global {interface Window {orderTest:{calls:unknown[];fail:boolean;pending:boolean;finish:()=>void}}}
window.orderTest={calls:[],fail:false,pending:false,finish:()=>{}};
function Fixture(){const [items,setItems]=useState(initial);return <main style={{maxWidth:600,margin:'auto'}}>
  <h1>Repository content</h1><RepositoryContentOrder items={items} disabled={false} onSave={async(ids,expected)=>{
    window.orderTest.calls.push({ids,expected});
    if(window.orderTest.pending)await new Promise<void>(r=>{window.orderTest.finish=r});
    if(window.orderTest.fail)throw Error('Content changed. Reload this tier before reordering.');
    setItems(ids.map((id,index)=>({...items.find(item=>item.id===id)!,sort_order:index+1})));
  }}/></main>}
createRoot(document.getElementById('root')!).render(<Fixture/>);
