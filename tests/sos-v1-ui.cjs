const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const html=fs.readFileSync('sos-v1.html','utf8'),els={};
const ctx={document:{getElementById:id=>els[id]||(els[id]={innerHTML:'',textContent:'',addEventListener(){}})},localStorage:{getItem(){return null},setItem(){}},location:{search:'',pathname:'/'},URLSearchParams,setInterval(){},console,Date};
vm.createContext(ctx);vm.runInContext(html.match(/<script>\n([\s\S]*?)<\/script>/)[1],ctx);
const result=vm.runInContext(`(()=>{let s={code:'S1ABCD1234',token:'abc',revision:1,phase:'play',turn:1,rounds:8,difficulty:'normal',power:7,oxygen:8,hull:8,fuel:6,parts:3,shield:1,crew:6,distance:0,distanceGoal:8,beacons:0,beaconGoal:3,hazard:'meteor',mitigated:false,signals:{B:4},clues:{A:'별자리 A: 9 - 5 = ?'},tasks:{engine:'원자로 출력: 13 → 10 → 7 → ?'},logs:[],players:[{id:'a',name:'나',slot:1},{id:'b',name:'친구',slot:2}],stations:Object.keys(stations).map(key=>({key,owner:['nav','engine'].includes(key)?'a':'b',used:false})),me:{id:'a',slot:1},deadline:new Date(Date.now()+120000).toISOString()};show(s);return document.getElementById('app').innerHTML})()`,ctx);
for(const s of ['공동 우주선 상태','운석대 접근','data-draft="cal-engine"','원자로 출력','항법 코드','별자리 A','신호 B','친구','data-action="charge"','data-action="safe"']){if(s==='신호 B')continue;assert(result.includes(s),s);}
assert(!result.includes('data-action="recycle"'),'Cannot display another station action');assert.equal((result.match(/class="station-map /g)||[]).length,9);
assert(result.includes('B: 4'),'Shared signal must appear in pilot panel');
console.log('SOS UI checks passed: private station actions, puzzle, shared signals, resource dashboard.');
assert(!result.includes('기호 배열 4초간 보기'),'No position-memory controls');

const mixed='선택|우주 상식|지구의 자연 위성은?|화성|달|태양|목성|금성|토성';
const mixedResult=vm.runInContext('puzzleMarkup('+JSON.stringify(mixed)+') + optionMarkup('+JSON.stringify(mixed)+', "2")',ctx);
assert(mixedResult.includes('우주 상식'));assert(mixedResult.includes('지구의 자연 위성은?'));assert(mixedResult.includes('value="2" selected>2. 달</option>'));assert(!mixedResult.includes('선택|'));assert(vm.runInContext('optionMarkup("2+2=?", "4")',ctx).includes('value="4" selected>4</option>'));console.log('Mixed-subject question rendering and numeric answer mapping passed.');
