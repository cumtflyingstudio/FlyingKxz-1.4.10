const assert = require('node:assert/strict');
const vm = require('node:vm');
const code = require('node:fs').readFileSync('lib/ui/jw_login.dart','utf8').split('r"""')[1].split('"""')[0];
const cipher = Buffer.alloc(256, 213).toString('base64');
const form = {};
const fields = {mm:{value:'',type:'text',form,focus(){}},yhm:{value:''},dl:{contains:t=>t===fields.dl}};
const events={}, calls=[];
const page={location:{hostname:'jwxt.cumt.edu.cn',pathname:'/jwglxt/xtgl/login_slogin.html'},
  document:{getElementById:k=>fields[k]},
  flutter_inappwebview:{callHandler:(...args)=>calls.push(args)},
  addEventListener:(name,fn,capture)=>{assert.ok(capture);assert.ok(!events[name]);events[name]=fn;}};
page.window=page.top=page;
const install=vm.runInNewContext(code,page);
install('demo','sample');install('demo','sample');
assert.equal(fields.mm.type,'password');
assert.equal(fields.mm.value,'sample');
events.click({type:'click',target:fields.dl});
fields.mm.value=cipher;
events.submit({type:'submit',target:form});
assert.deepEqual(calls,[['inputValueHandler','demo','sample']]);
assert.equal(fields.mm.value,cipher);
let blocked=false;
events.click({type:'click',target:fields.dl,preventDefault(){blocked=true},stopImmediatePropagation(){}});
assert.ok(blocked);assert.equal(fields.mm.value,'');
fields.mm.value='second';
events.keydown({type:'keydown',key:'Enter',target:fields.mm});
assert.equal(calls.at(-1)[2],'second');
assert.ok(!calls.some(x=>x.includes(cipher)));
console.log('PASS login capture, repeated install, encrypted submit, retry, enter');
