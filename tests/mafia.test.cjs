const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');

const html = fs.readFileSync('mafia.html', 'utf8');
const scripts = [...html.matchAll(/<script(?:\s[^>]*)?>([\s\S]*?)<\/script>/g)].map(m => m[1]).filter(s => s.trim());
assert.ok(scripts.length > 0, 'mafia.html inline script missing');
for (const body of scripts) new vm.Script(body);

// Minimal browser-ish globals; no document ⇒ init() does not run.
function createContext() {
  const store = new Map();
  const ctx = {
    console, Math, Date, JSON, Array, Object, String, Number, Boolean, Map, Set, Error, Promise, URLSearchParams,
    setTimeout: () => 0, clearTimeout: () => {}, setInterval: () => 0, clearInterval: () => {},
    location: { search: '', origin: 'https://example.test', pathname: '/mafia.html', href: 'https://example.test/mafia.html' },
    history: { replaceState() {} },
    localStorage: {
      getItem: k => (store.has(k) ? store.get(k) : null),
      setItem: (k, v) => { store.set(k, String(v)); }
    },
    navigator: {},
    window: { addEventListener() {} },
    crypto: { randomUUID: () => '00000000-0000-4000-8000-000000000000' }
  };
  vm.createContext(ctx);
  vm.runInContext(scripts.join('\n'), ctx);
  return ctx;
}

const ctx = createContext();
const run = code => vm.runInContext(code, ctx);

// ---------- static checks ----------
assert.ok(html.includes('.role.police'), 'Police role color style missing');
assert.ok(html.includes('.role.doctor'), 'Doctor role color style missing');
assert.ok(html.includes('id="toast"'), 'Toast container missing');
assert.ok(!/saveRoles[\s\S]{0,700}\$\('err'\)\.textContent\s*=\s*'역할/.test(html), 'saveRoles must not write success into #err');
assert.ok(html.includes('extractRoomCode'), 'Room code extractor missing');
assert.ok(html.includes('makePracticeGame'), 'Practice mode engine missing');
assert.ok(html.includes('id="timerBox"'), 'Day discussion timer missing');
assert.ok(html.includes('id="rulesBox"'), 'Rules help missing');
assert.ok(html.includes('autoAssign'), 'Role auto-assign missing');

// ---------- room code parsing ----------
assert.equal(run(`extractRoomCode('https://workto0725.github.io/boardscore/mafia.html?room=e8f4ad8d-4057-4d16-8453-a8fd1324233f')`), 'e8f4ad8d-4057-4d16-8453-a8fd1324233f');
assert.equal(run(`extractRoomCode('  https://x.test/mafia.html?room=E8F4AD8D-4057-4D16-8453-A8FD1324233F&foo=1  ')`), 'e8f4ad8d-4057-4d16-8453-a8fd1324233f');
assert.equal(run(`extractRoomCode('e8f4ad8d-4057-4d16-8453-a8fd1324233f')`), 'e8f4ad8d-4057-4d16-8453-a8fd1324233f');
assert.equal(run(`extractRoomCode('abc')`), '');
assert.equal(run(`extractRoomCode('https://x.test/mafia.html?room=abc')`), '');
assert.equal(run(`extractRoomCode('')`), '');

// ---------- role auto assignment ----------
for (let n = 4; n <= 16; n++) {
  const counts = run(`autoRoleCounts(${n})`);
  assert.equal(counts.mafia + counts.police + counts.doctor + counts.citizen, n, `auto roles sum for ${n}`);
  assert.equal(run(`roleRuleError(${JSON.stringify(counts)})`), '', `auto roles valid for ${n}`);
  assert.ok(counts.mafia < counts.police + counts.doctor + counts.citizen, `mafia minority for ${n}`);
}
assert.deepEqual({ ...run('autoRoleCounts(8)') }, { mafia: 2, police: 1, doctor: 1, citizen: 4 });
assert.deepEqual({ ...run('autoRoleCounts(4)') }, { mafia: 1, police: 1, doctor: 1, citizen: 1 });
assert.deepEqual({ ...run('autoRoleCounts(10)') }, { mafia: 3, police: 1, doctor: 1, citizen: 5 });
assert.match(run(`startBlockReason({mafia:1,police:1,doctor:1,citizen:1},5)`), /1명 더 채워/);
assert.match(run(`startBlockReason({mafia:2,police:1,doctor:1,citizen:2},5)`), /1명 줄이거나/);
assert.match(run(`startBlockReason({mafia:1,police:1,doctor:1,citizen:1},3)`), /4명 이상/);
assert.equal(run(`startBlockReason({mafia:2,police:1,doctor:1,citizen:4},8)`), '');

// ---------- practice engine: full games to completion ----------
function lcg(seed) {
  let s = seed >>> 0;
  return () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296; };
}
const rolesSeen = new Set();
let gamesFinished = 0;
for (let seed = 1; seed <= 120; seed++) {
  const result = run(`(() => {
    const rng = (() => { let s = ${seed} >>> 0; return () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296; }; })();
    const g = makePracticeGame(8, '나', rng);
    const startRole = g.players.find(p => p.isMe).role;
    let guard = 0;
    while (g.phase !== 'finished' && guard++ < 200) {
      const me = g.players.find(p => p.isMe);
      if (g.phase === 'night') {
        if (!me.alive || me.role === 'citizen') { practiceAutoAdvance(g, rng); continue; }
        const targets = g.players.filter(p => p.alive && (p.id !== 'me' || me.role === 'doctor'));
        practiceUserPick(g, targets[0].id, rng);
      } else {
        if (!me.alive) { practiceAutoAdvance(g, rng); continue; }
        const target = g.players.find(p => p.alive && p.id !== 'me');
        practiceUserPick(g, target.id, rng);
      }
    }
    const v = practiceViewOf(g);
    return { startRole, phase: g.phase, winner: g.winner, guard, alive: g.players.filter(p => p.alive).length, rolesRevealed: v.players.filter(p => p.role).length, livingMafia: g.players.filter(p => p.alive && p.role === 'mafia').length };
  })()`);
  assert.equal(result.phase, 'finished', `practice game seed ${seed} did not finish`);
  assert.ok(['mafia', 'citizen'].includes(result.winner), `practice winner invalid seed ${seed}`);
  assert.ok(result.guard < 200, 'practice loop guard');
  assert.equal(result.rolesRevealed, 8, 'practice reveals all roles at finish');
  const livingNon = result.alive - result.livingMafia;
  if (result.winner === 'citizen') assert.equal(result.livingMafia, 0, 'citizen win has no living mafia');
  if (result.winner === 'mafia') assert.ok(result.livingMafia >= livingNon, 'mafia win has mafia >= non-mafia');
  rolesSeen.add(result.startRole);
  gamesFinished++;
}
assert.equal(gamesFinished, 120);
assert.deepEqual([...rolesSeen].sort(), ['citizen', 'doctor', 'mafia', 'police'], 'practice games covered every role');

// ---------- practice rules: mafia split vs majority ----------
const split = run(`(() => {
  const ps = [
    {id:'me',name:'나',isMe:true,role:'mafia',alive:true},
    {id:'b1',name:'봇1',isMe:false,role:'mafia',alive:true},
    {id:'b2',name:'봇2',isMe:false,role:'citizen',alive:true},
    {id:'b3',name:'봇3',isMe:false,role:'citizen',alive:true},
    {id:'b4',name:'봇4',isMe:false,role:'doctor',alive:true}
  ];
  const g = {practice:true,n:5,players:ps,phase:'night',round:1,winner:null,nightActions:{me:'b2',b1:'b3',b4:'b4'},dayVotes:{},lastEvent:'',eliminated:null,investigations:[],mafiaNote:null};
  practiceResolveNight(g);
  return { phase:g.phase, alive:g.players.filter(p=>p.alive).length, lastEvent:g.lastEvent, note:g.mafiaNote };
})()`);
assert.equal(split.alive, 5, 'split mafia vote kills nobody');
assert.match(split.note, /모이지 않았어요/);
assert.equal(split.lastEvent, '밤사이 아무도 탈락하지 않았습니다.');

const majority = run(`(() => {
  const ps = [
    {id:'me',name:'나',isMe:true,role:'mafia',alive:true},
    {id:'b1',name:'봇1',isMe:false,role:'mafia',alive:true},
    {id:'b2',name:'봇2',isMe:false,role:'mafia',alive:true},
    {id:'b3',name:'봇3',isMe:false,role:'citizen',alive:true},
    {id:'b4',name:'봇4',isMe:false,role:'citizen',alive:true},
    {id:'b5',name:'봇5',isMe:false,role:'doctor',alive:true},
    {id:'b6',name:'봇6',isMe:false,role:'citizen',alive:true}
  ];
  const g = {practice:true,n:7,players:ps,phase:'night',round:1,winner:null,nightActions:{me:'b3',b1:'b3',b2:'b4',b5:'b4'},dayVotes:{},lastEvent:'',eliminated:null,investigations:[],mafiaNote:null};
  practiceResolveNight(g);
  return { phase:g.phase, dead:g.players.filter(p=>!p.alive).map(p=>p.id), lastEvent:g.lastEvent, note:g.mafiaNote };
})()`);
assert.equal(majority.dead.join(','), 'b3', 'majority mafia target is killed');
assert.match(majority.lastEvent, /봇3 님이 탈락/);
assert.match(majority.note, /제거 대상: 봇3/);

// doctor self-protection saves
const selfSave = run(`(() => {
  const ps = [
    {id:'me',name:'나',isMe:true,role:'doctor',alive:true},
    {id:'b1',name:'봇1',isMe:false,role:'mafia',alive:true},
    {id:'b2',name:'봇2',isMe:false,role:'citizen',alive:true},
    {id:'b3',name:'봇3',isMe:false,role:'citizen',alive:true},
    {id:'b4',name:'봇4',isMe:false,role:'police',alive:true}
  ];
  const g = {practice:true,n:5,players:ps,phase:'night',round:1,winner:null,nightActions:{b1:'me'},dayVotes:{},lastEvent:'',eliminated:null,investigations:[],mafiaNote:null};
  practiceUserPick(g,'me',()=>0.5);
  return { phase:g.phase, alive:g.players.filter(p=>p.alive).length, lastEvent:g.lastEvent };
})()`);
assert.equal(selfSave.alive, 5);
assert.equal(selfSave.lastEvent, '밤사이 아무도 탈락하지 않았습니다.');

// police investigation keeps name + history
const police = run(`(() => {
  const ps = [
    {id:'me',name:'나',isMe:true,role:'police',alive:true},
    {id:'b1',name:'봇1',isMe:false,role:'mafia',alive:true},
    {id:'b2',name:'봇2',isMe:false,role:'doctor',alive:true},
    {id:'b3',name:'봇3',isMe:false,role:'citizen',alive:true},
    {id:'b4',name:'봇4',isMe:false,role:'citizen',alive:true}
  ];
  const g = {practice:true,n:5,players:ps,phase:'night',round:1,winner:null,nightActions:{b1:'b3',b2:'b1'},dayVotes:{},lastEvent:'',eliminated:null,investigations:[],mafiaNote:null};
  practiceUserPick(g,'b1',()=>0.5);
  const v = practiceViewOf(g);
  return { inv:v.investigation, history:v.investigationHistory };
})()`);
assert.equal(police.inv, '봇1 → 마피아입니다');
assert.equal(police.history.length, 1);
assert.equal(police.history[0].short, '봇1: 마피아');
assert.equal(police.history[0].round, 1);

// day tie -> nobody eliminated, next night
const tie = run(`(() => {
  const ps = [
    {id:'me',name:'나',isMe:true,role:'citizen',alive:true},
    {id:'b1',name:'봇1',isMe:false,role:'mafia',alive:true},
    {id:'b2',name:'봇2',isMe:false,role:'citizen',alive:true}
  ];
  const g = {practice:true,n:3,players:ps,phase:'day',round:1,winner:null,nightActions:{},dayVotes:{me:'b1',b1:'b2',b2:'me'},lastEvent:'',eliminated:null,investigations:[],mafiaNote:null};
  practiceResolveDay(g,()=>0.5);
  return { phase:g.phase, round:g.round, alive:g.players.filter(p=>p.alive).length, lastEvent:g.lastEvent };
})()`);
assert.equal(tie.phase, 'night');
assert.equal(tie.round, 2);
assert.equal(tie.alive, 3);
assert.equal(tie.lastEvent, '동점으로 아무도 탈락하지 않았습니다.');

// ---------- old-server elimination fallback + investigation attribution ----------
const fallback = run(`(() => {
  mode = 'online';
  prevSnapshot = { phase:'night', round:1, alive:new Map([['a','플레이어3'],['b','플레이어2']]) };
  return fallbackEliminationNotice({ phase:'day', lastEvent:'밤사이 한 명이 탈락했습니다.', players:[{id:'a',name:'플레이어3',alive:false},{id:'b',name:'플레이어2',alive:true}] });
})()`);
assert.equal(fallback, '밤사이 플레이어3 님이 탈락했습니다.');

const fallbackVote = run(`(() => {
  mode = 'online';
  prevSnapshot = { phase:'day', round:1, alive:new Map([['a','플레이어3'],['b','플레이어2']]) };
  return fallbackEliminationNotice({ phase:'finished', lastEvent:'투표로 한 명이 탈락했습니다.', players:[{id:'a',name:'플레이어3',alive:false},{id:'b',name:'플레이어2',alive:true}] });
})()`);
assert.equal(fallbackVote, '투표로 플레이어3 님이 탈락했습니다.');

const noDup = run(`(() => {
  mode = 'online';
  prevSnapshot = { phase:'night', round:1, alive:new Map([['a','플레이어3']]) };
  return fallbackEliminationNotice({ phase:'day', lastEvent:'밤사이 플레이어3 님이 탈락했습니다.', players:[{id:'a',name:'플레이어3',alive:false}] });
})()`);
assert.equal(noDup, '', 'named server event is not duplicated');

const inv = run(`(() => {
  invHistory = [];
  pendingInv = { id:'p4', name:'플레이어4', round:2 };
  recordInvestigation({ role:'police', investigation:'마피아입니다' }, pendingInv);
  recordInvestigation({ role:'police', investigation:'마피아입니다' }, pendingInv);
  const list = invHistory.map(h => h.text);
  invHistory = [];
  pendingInv = { id:'p5', name:'플레이어5', round:2 };
  recordInvestigation({ role:'police', investigation:'마피아가 아닙니다' }, pendingInv);
  return { first:list, second:invHistory.map(h=>h.short) };
})()`);
assert.equal(inv.first.join('|'), '플레이어4 → 마피아입니다');
assert.equal(inv.second.join('|'), '플레이어5: 마피아 아님');

// ---------- toast is used for save success ----------
const toastSrc = run(`toast.toString()`);
assert.ok(toastSrc.includes("show '") || toastSrc.includes('show '));
assert.ok(run(`typeof saveRoles`) === 'function');

console.log('Mafia frontend regression checks passed.');
