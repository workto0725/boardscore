const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const html = fs.readFileSync('index.html','utf8');
const source = html.split('<script>').slice(1).map(x => x.split('</script>')[0]).join('\n');
new vm.Script(source);
const ctx = { console, localStorage: {getItem:()=>null}, document:{}, window:{}, structuredClone };
vm.createContext(ctx);
const block = source.slice(source.indexOf('const f='),source.indexOf('function persist()'));
if (!block.includes('function skullScore')) throw Error('Cannot find scoring functions');
vm.runInContext(block,ctx);
const result = vm.runInContext(`(()=>{
gameId='skull';
players=[{name:'A',values:{extra:0},rounds:[{bid:1,won:0,bonus:50}]}];
const fail=skullScore(players[0],0);
players[0].rounds[0].won=1;
const success=skullScore(players[0],0);
gameId='wonders';
const points=GAME.wonders.calc({gear:3,tablet:2,compass:1,coins:14});
return {fail,success,points};
})()`,ctx);
assert.equal(result.fail,-10,'Skull King: bonus must not count on missed bid');
assert.equal(result.success,70,'Skull King: bonus counts on successful bid');
assert.equal(result.points,25,'7 Wonders: 21 science + 4 coins');
const skullAccumulation = vm.runInContext(`(()=>{
  gameId='skull'; rounds=3;
  const p={name:'A',values:{extra:0},rounds:[
    {bid:1,won:1,bonus:10},
    {bid:0,won:0,bonus:0},
    {bid:2,won:2,bonus:5}
  ]};
  players=[p];
  return {round1:skullTotalThrough(p,0),round2:skullTotalThrough(p,1),round3:skullTotalThrough(p,2),total:score(p)};
})()`,ctx);
assert.equal(skullAccumulation.round1,30,'Skull: first round scores 20+10');
assert.equal(skullAccumulation.round2,50,'Skull: second round adds zero bid/won reward');
assert.equal(skullAccumulation.round3,95,'Skull: third round adds 40+5');
assert.equal(skullAccumulation.total,95,'Skull: player total equals running sum');
console.log('Skull cumulative scoring checks passed',skullAccumulation);
console.log('Scoring regression checks passed',result);

const diceSource=source.slice(source.indexOf('const diceFaces='),source.indexOf('function showHome(fromHistory=false)'));
assert.ok(diceSource.includes('function sortDiceByValue()'));
assert.ok(diceSource.includes('function restoreUsedDie(i)'));
assert.ok(diceSource.includes('function setDiceMode()'));
assert.ok(diceSource.includes('function rollDice()'));
const diceElements = new Map();
const element = id => {if(!diceElements.has(id))diceElements.set(id,{value:id==='diceCount'?'6':'normal',classList:{toggle(){},contains(){return false}},textContent:'',innerHTML:'',style:{}});return diceElements.get(id)};
const diceCtx={document:{getElementById:element},window:{crypto:{getRandomValues:a=>{a[0]=10;return a}}},crypto:{getRandomValues:a=>{a[0]=10;return a}},console,Math,Date,Array,Uint32Array,navigator:{},setInterval,clearInterval,confirm:()=>true,toast:()=>{}};
vm.createContext(diceCtx);
vm.runInContext(diceSource,diceCtx);
const diceCheck=vm.runInContext(`(()=>{
diceValues=[4,1,3,4,2,6];diceColors=['#ee6767','#62a9f6','#ee6767','#62a9f6','#f6d26e','#f7faf7'];diceMode='normal';
setDiceMode();const preserved=diceValues.join(',')==='4,1,3,4,2,6';
diceMode='vegas';useVegasDice(0);
const removed=diceUsed[0]===true&&diceValues[0]===4;
restoreUsedDie(0);const restored=!diceUsed[0]&&diceValues[0]===4;
sortDiceByValue();const sorted=diceValues.join(',')==='1,2,3,4,4,6';
return {preserved,removed,restored,sorted};
})()`,diceCtx);
for(const [name,passed] of Object.entries(diceCheck))assert.ok(passed,'Dice check failed: '+name);
console.log('Dice regression checks passed',diceCheck);

const pgChecks=vm.runInContext(`(()=>{
 gameId='powergrid';
 const a={values:{connected:17,capacity:15,cash:99,plant:25}}, b={values:{connected:16,capacity:19,cash:18,plant:50}}, c={values:{connected:17,capacity:16,cash:45,plant:44}};
 return {limited:score(a),excess:score(b),cashTie:pgCompare(b,c)>0,cityFirst:pgCompare(a,b)>0,privateTie:pgCompare(b,c,false)===0,order:pgOrder(a,b)<0&&pgOrder(a,c)>0,zero:pgIncome(0),six:pgIncome(6),twenty:pgIncome(21),target2:pgTarget(2),target4:pgTarget(4),target6:pgTarget(6),complete:pgComplete(c),incomplete:pgComplete({values:{connected:17,capacity:16}})};
})()`,ctx);
assert.equal(pgChecks.limited,15);assert.equal(pgChecks.excess,16);
assert.equal(pgChecks.zero,10);assert.equal(pgChecks.six,73);assert.equal(pgChecks.twenty,150);
assert.equal(pgChecks.target2,18);assert.equal(pgChecks.target4,17);assert.equal(pgChecks.target6,14);
for(const key of ['cashTie','cityFirst','privateTie','order','complete'])assert.equal(pgChecks[key],true,key);
assert.equal(pgChecks.incomplete,false);
console.log('Power Grid scoring checks passed',pgChecks);

const antidoteSource=source.slice(source.indexOf('function antidoteOptions()'),source.indexOf('function inputField(i,f)'));
vm.runInContext(antidoteSource,ctx);
const antidoteChecks=vm.runInContext(`(()=>{
 gameId='antidote';
 const a={name:'A',values:{round1:5,round2:-3,round3:-1}};
 const b={name:'B',values:{round1:-2,round2:1,round3:2}};
 players=[a,b]; const ready=antidoteReady();
 const items=players.map(p=>({p,s:score(p)})).sort((x,y)=>y.s-x.s);
 const ranks=items.map((x,i)=>antidoteRank(items,i)).join(',');
 delete a.values.round3;
 return {totalA:items[0].s,totalB:items[1].s,ranks,ready,partial:score(a),incomplete:antidoteReady(),special:antidoteOptions().some(([v,label])=>v===-1&&label.includes('주사기')),limit:antidoteOptions().length};
})()`,ctx);
assert.equal(antidoteChecks.totalA,1);
assert.equal(antidoteChecks.totalB,1);
assert.equal(antidoteChecks.ranks,'1,1');
assert.equal(antidoteChecks.ready,true);
assert.equal(antidoteChecks.partial,2);
assert.equal(antidoteChecks.incomplete,false);
assert.equal(antidoteChecks.special,true);
assert.equal(antidoteChecks.limit,14);
console.log('Antidote scoring checks passed',antidoteChecks);

const noteSource=source.slice(source.indexOf('const antNoteTypes='),source.indexOf('function antidoteOptions()'));
const privateStore=new Map();
const noteCtx={console,onlineRoom:null,localStorage:{getItem:k=>privateStore.get(k)||null,setItem:(k,v)=>privateStore.set(k,v)},document:{getElementById:()=>null},toast:()=>{},confirm:()=>true,readSmallStore:(k,fallback)=>{try{return JSON.parse(privateStore.get(k))??fallback}catch{return fallback}}};
vm.createContext(noteCtx);vm.runInContext(noteSource,noteCtx);
const noteChecks=vm.runInContext(`(()=>{
 antNoteRecord('red-3');antNoteRecord('S');antNoteRecord('S');antNoteRecord('red-3');
 const start=antNoteReplay(antNoteLoad().logs[1]);
 antNoteSetMode('give');antNoteTarget='B';antNoteRecord('red-3');
 antNoteSetMode('receive');antNoteRecord('purple-2');
 antNoteSetMode('use');antNoteRecord('S');
 antNoteSetMode('seen');antNoteRecord('lime-X');
 const after=antNoteReplay(antNoteLoad().logs[1]);
 const history=antNoteLoad().logs[1];
 const target=history.find(e=>e.action==='give').target;
 antNoteSetRound(2);const round2=antNoteLoad().logs[2].length;
 antNoteSetRound(1);antNoteUndo();const undone=antNoteReplay(antNoteLoad().logs[1]);
 onlineRoom='B';const separate=antNoteLoad().logs[1].length;
 onlineRoom=null;const restored=antNoteReplay(antNoteLoad().logs[1]);
 return {startRed:start.hand['red-3'],startS:start.hand.S,afterRed:after.hand['red-3'],afterPurple:after.hand['purple-2'],afterS:after.hand.S,excluded:after.excluded.has('lime'),seenIsNotHeld:!after.hand['lime-X'],target,round2,undo:!undone.excluded.has('lime'),roomSeparate:separate,restored:restored.hand['purple-2']};
})()`,noteCtx);
assert.deepEqual(JSON.parse(JSON.stringify(noteChecks)),{startRed:1,startS:2,afterRed:0,afterPurple:1,afterS:1,excluded:true,seenIsNotHeld:true,target:'B',round2:0,undo:true,roomSeparate:0,restored:1});
assert.ok(privateStore.has('boardscore-antidote-private-v1:local'));
assert.ok(!source.slice(source.indexOf('function onlineState()'),source.indexOf('function onlineState()')+190).includes('antNote'),'private notes must not be in shared room state');
console.log('Antidote private note checks passed',noteChecks);
