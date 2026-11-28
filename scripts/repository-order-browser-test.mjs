import {build} from 'esbuild';
import {chromium} from '@playwright/test';
import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
const built=await build({entryPoints:['tests/browser/fixtures/repository-order.tsx'],bundle:true,write:false,jsx:'automatic',platform:'browser',define:{'process.env.NODE_ENV':'"production"'}});
const html=`<html><meta name="viewport" content="width=device-width, initial-scale=1"><style>body{font:16px Arial;background:#111;color:#fff}button{padding:10px;margin:2px}li{display:flex;align-items:center;gap:8px;border:1px solid #444;padding:8px;margin:6px 0;list-style:none}li>span{flex:1}li>div{display:flex;flex-direction:column}ol{padding:0}button[aria-label^=Drag]{touch-action:none}button:disabled{opacity:.4}</style><div id="root"></div><script>${built.outputFiles[0].text}</script></html>`;
const browser=await chromium.launch({headless:true});const results=[];
try{for(const mobile of [false,true]){
  const context=await browser.newContext({viewport:mobile?{width:390,height:844}:{width:1280,height:900},hasTouch:mobile,isMobile:mobile});
  await context.route('**/*',r=>r.request().url()==='https://fixture.invalid/'?r.fulfill({contentType:'text/html',body:html}):r.abort());
  const page=await context.newPage();await page.goto('https://fixture.invalid/');
  await page.getByRole('button',{name:'Reorder content',exact:true}).click();
  const handle=page.getByRole('button',{name:'Drag Third lesson'});const target=page.locator('[data-repository-order-id=a]');
  const h=await handle.boundingBox(),t=await target.boundingBox();
  if(mobile){
    const client=await context.newCDPSession(page);
    await client.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:h.x+h.width/2,y:h.y+h.height/2}]});
    await client.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{x:t.x+80,y:t.y+10}]});
    await client.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  }else{await page.mouse.move(h.x+h.width/2,h.y+h.height/2);await page.mouse.down();await page.mouse.move(t.x+80,t.y+10,{steps:1});await page.mouse.up();}
  await page.waitForFunction(()=>document.querySelector('[data-repository-order-id]')?.getAttribute('data-repository-order-id')==='c');
  assert.equal(await page.evaluate(()=>window.orderTest.calls.length),0,'Dragging must not write before Save');
  await page.evaluate(()=>window.orderTest.pending=true);
  await page.getByRole('button',{name:'Save order',exact:true}).click();
  assert.equal(await page.getByRole('button',{name:'Saving order...'}).isDisabled(),true);
  await page.evaluate(()=>{window.orderTest.pending=false;window.orderTest.finish()});
  await page.getByText('Order saved.',{exact:true}).waitFor();
  assert.deepEqual(await page.evaluate(()=>window.orderTest.calls[0]),{ids:['c','a','b'],expected:{a:1,b:2,c:3}});
  await page.getByRole('button',{name:'Reorder content',exact:true}).click();
  await page.getByRole('button',{name:'Move Third lesson down'}).focus();await page.keyboard.press('Enter');
  assert.equal(await page.locator('[data-repository-order-id]').first().getAttribute('data-repository-order-id'),'a');
  await page.evaluate(()=>window.orderTest.fail=true);
  await page.getByRole('button',{name:'Save order',exact:true}).click();
  await page.getByText('Content changed. Reload this tier before reordering.',{exact:true}).waitFor();
  assert.equal(await page.locator('[data-repository-order-id]').count(),3);
  await page.getByRole('button',{name:'Cancel',exact:true}).click();
  await page.getByRole('button',{name:'Reorder content',exact:true}).click();
  assert.equal(await page.locator('[data-repository-order-id]').first().getAttribute('data-repository-order-id'),'c');
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true);
  await mkdir('test-results/repository-order',{recursive:true});await page.screenshot({path:`test-results/repository-order/${mobile?'mobile':'desktop'}.png`});
  results.push({device:mobile?'mobile-touch':'desktop-pointer',dragSaveKeyboardFailureCancel:true});await context.close();
}}finally{await browser.close()}
await writeFile('repository-order-browser-result.json',JSON.stringify({passed:true,results,hostedChanges:false},null,2));console.log(JSON.stringify(results));
