// Node로 구문·데이터 형식·학생 폼을 검사한다. 레이아웃은 browser_smoke.py에서 검증한다.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

const args=process.argv.slice(2);
const option=(key,fallback)=>args.includes(key)?args[args.indexOf(key)+1]:fallback;
const source=option('--source-root',process.cwd());
const dataRoot=option('--data-root',path.join(source,'docs/data'));
const results=[];
function check(name,fn) {
  try { fn();results.push({name,passed:true}); }
  catch(e) {results.push({name,passed:false,detail:String(e)});}
}
const tabs=[];
const context=vm.createContext({App:{register:t=>tabs.push(t)}});
for(const file of fs.readdirSync(path.join(source,'docs/tabs')).filter(x=>x.endsWith('.js'))) {
  check('syntax:'+file,()=>vm.runInContext(fs.readFileSync(path.join(source,'docs/tabs',file),'utf8'),context,{filename:file}));
}
const html=fs.readFileSync(path.join(source,'docs/index.html'),'utf8');
for (const [,asset] of html.matchAll(/(?:src|href)="([^"#]+)"/g)) {
  if(!/^https?:/.test(asset))check('asset:'+asset,()=>assert.ok(fs.existsSync(path.join(source,'docs',asset))));
}
function finite(value) {
  if(typeof value==='number')assert.ok(Number.isFinite(value));
  else if(Array.isArray(value))value.forEach(finite);
  else if(value && typeof value==='object')Object.values(value).forEach(finite);
}
for(const file of fs.readdirSync(path.join(source,'docs/data')).filter(x=>x.endsWith('.json'))) {
  check('json:'+file,()=>finite(JSON.parse(fs.readFileSync(path.join(source,'docs/data',file),'utf8').replace(/^\uFEFF/,''))));
}
const read=name=>JSON.parse(fs.readFileSync(path.join(dataRoot,name+'.json'),'utf8').replace(/^\uFEFF/,''));
check('export:budget',()=>{
  const d=read('budget');assert.equal(d.mode,'database');assert.ok(d.programs.length>0);
  assert.equal(new Set(d.programs.map(x=>x.id)).size,d.programs.length);
  d.programs.forEach(p=>{assert.ok(p.approved>0);assert.ok(p.satisfied<=p.attendees);finite(p);});
});
check('export:students',()=>{
  const d=read('students');assert.equal(d.students.length,1596);
  assert.equal(new Set(d.students.map(s=>s.no)).size,d.students.length);
  for(const s of d.students) {
    assert.equal(s.att,s.terms.reduce((sum,t)=>sum+t[1],0));
    assert.equal(s.mil,s.terms.reduce((sum,t)=>sum+t[2],0));
    assert.ok(!('email' in s || 'phone_number' in s || 'user_name' in s));
  }
});
check('export:schedule',()=>{
  const d=read('schedule');assert.ok(d.sessions?.length>0);assert.ok(d.model.auc>=0 && d.model.auc<=1);
  for(const s of d.sessions) {
    assert.equal(s.slots.length,25);assert.equal(s.slots.filter(x=>x.cur).length,1);
    assert.equal(new Set(s.slots.map(x=>x.wd+' '+x.t)).size,25);
    for(const x of s.slots){assert.ok(x.att>=0 && x.att<=x.reg+0.11);assert.ok(x.conf>=0 && x.conf<=1);finite(x);}
    if(s.status==='SCHEDULED'){assert.equal(s.actualReg,null);assert.equal(s.actualAtt,null);}
  }
});
check('student:form_html_injection',()=>{
  const elements={form:{},input:{value:''},out:{innerHTML:''}};
  const root={innerHTML:'',querySelector:selector=>elements[selector.match(/"([^"]+)"/)[1]],querySelectorAll:()=>[]};
  tabs.find(t=>t.id==='student').render(root,{students:[],terms:[],groupAvg:{}});
  elements.input.value='<img src=x onerror="globalThis.compromised=true">';
  elements.form.onsubmit({preventDefault(){}});
  assert.doesNotMatch(elements.out.innerHTML,/<img\b/i);
  assert.match(elements.out.innerHTML,/&lt;img\b/i);
});
process.stdout.write(JSON.stringify({checks:results,passed:results.filter(x=>x.passed).length,failed:results.filter(x=>!x.passed).length},null,2)+'\n');
process.exitCode=results.some(x=>!x.passed)?1:0;
