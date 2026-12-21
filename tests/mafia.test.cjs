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

// ==================== offline (one-phone pass & play) mode ====================
const pj = code => JSON.parse(JSON.stringify(run(code)));
assert.ok(html.includes('id="offlinePanel"'), 'Offline pass-and-play panel missing');
assert.ok(html.includes('id="offlineEntryBtn"'), 'Offline entry button missing');
assert.ok(html.includes('openOfflineSetup'), 'Offline setup handler missing');
assert.ok(html.includes('offlineStartGame'), 'Offline engine missing');
assert.ok(html.includes('offlineStartSecretVote'), 'Offline secret vote missing');
assert.ok(html.includes('offlineRematch'), 'Offline rematch missing');
assert.ok(html.includes('offlineNightAction'), 'Offline night action missing');
assert.ok(html.includes('offlineRevealNext'), 'Offline reveal flow missing');

// roster helpers: 4~16명, 이름 수정, 중복 검사
const roster = pj(`(() => {
  let l = offlineDefaultPlayers(6);
  const names6 = l.map(p => p.name);
  let max = offlineDefaultPlayers(16);
  const maxed = offlineAddPlayer(max).length;
  let min = offlineDefaultPlayers(4);
  const minAfter = offlineRemovePlayer(min, 'p0').length;
  l = offlineAddPlayer(l);
  const added = l[l.length - 1];
  l = offlineRemovePlayer(l, 'p2');
  l = offlineRenamePlayer(l, 'p1', '철수');
  return {
    names6, maxed, minAfter, addedName: added.name, addedId: added.id, len: l.length,
    renamed: l.find(p => p.id === 'p1').name, removed: !l.some(p => p.id === 'p2'),
    errDup: offlineNameError([{ id: 'a', name: '영희' }, { id: 'b', name: '영희' }]),
    errNone: offlineNameError([{ id: 'a', name: '영희' }, { id: 'b', name: '  ' }]),
    norm: offlineNormalizeNames([{ id: 'a', name: '  ' }, { id: 'b', name: '철수 ' }]).map(p => p.name)
  };
})()`);
assert.deepEqual(roster.names6, ['플레이어 1', '플레이어 2', '플레이어 3', '플레이어 4', '플레이어 5', '플레이어 6']);
assert.equal(roster.maxed, 16, 'offline roster caps at 16');
assert.equal(roster.minAfter, 4, 'offline roster cannot go below 4');
assert.equal(roster.addedName, '플레이어 7');
assert.equal(roster.addedId, 'p6');
assert.equal(roster.len, 6);
assert.equal(roster.renamed, '철수');
assert.equal(roster.removed, true);
assert.match(roster.errDup, /겹쳐요/);
assert.equal(roster.errNone, '');
assert.deepEqual(roster.norm, ['플레이어 1', '철수']);
assert.throws(() => run(`offlineStartGame(offlineDefaultPlayers(5), {mafia:1,police:1,doctor:1,citizen:1})`), /달라요/);
assert.throws(() => run(`offlineStartGame([{id:'p0',name:'A'},{id:'p1',name:'B'},{id:'p2',name:'C'}], {mafia:1,police:1,doctor:1,citizen:1})`), /4~16/);

// 시작: 역할 배분, 비밀 확인(가림 → 열기 → 다음),
const startReveal = pj(`(() => {
  let s = 7 >>> 0; const rng = () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296; };
  const g = offlineStartGame(offlineDefaultPlayers(8), autoRoleCounts(8), rng);
  const counts = {};
  g.players.forEach(p => { counts[p.role] = (counts[p.role] || 0) + 1; });
  const initial = { phase: g.phase, revealIndex: g.revealIndex, revealOpen: g.revealOpen, allAlive: g.players.every(p => p.alive) };
  const covered = [];
  for (let i = 0; i < 8; i++) {
    covered.push(g.revealOpen === false && g.revealIndex === i);
    offlineRevealOpen(g);
    offlineRevealNext(g);
    if (g.revealOpen !== false) throw Error('reveal must re-cover after next');
  }
  const mates = offlineMafiaTeammates(g, g.players.find(p => p.role === 'mafia').id).length;
  return { counts, initial, coveredEvery: covered.every(Boolean), after: { phase: g.phase, nightIndex: g.nightIndex, revealOpen: g.revealOpen }, mates };
})()`);
assert.deepEqual(startReveal.counts, { mafia: 2, police: 1, doctor: 1, citizen: 4 });
assert.deepEqual(startReveal.initial, { phase: 'reveal', revealIndex: 0, revealOpen: false, allAlive: true });
assert.equal(startReveal.coveredEvery, true, 'each reveal screen starts covered');
assert.deepEqual(startReveal.after, { phase: 'night', nightIndex: 0, revealOpen: false });
assert.equal(startReveal.mates, 1, 'offline mafia is shown their teammate');

// 밤: 마피아 과반 지목 + 경찰 즉시 결과 + 의사 보호(자기 포함) → 아무도 탈락하지 않음
const nightFlow = pj(`(() => {
  const g = offlineStartGame(offlineDefaultPlayers(8), autoRoleCounts(8), Math.random);
  ['mafia','mafia','police','doctor','citizen','citizen','citizen','citizen'].forEach((r, i) => { g.players[i].role = r; });
  g.phase = 'night'; g.revealIndex = 0; g.revealOpen = false; g.nightIndex = 0;
  const log = [];
  // p0 마피아 → p4
  offlineNightOpen(g); offlineNightAction(g, 'p4'); log.push(g.nightFeedback); offlineNightNext(g);
  // p1 마피아: 앞선 동료 지목 확인 후 같은 대상 → 과반
  offlineNightOpen(g); log.push('prev:' + g.nightActions['p0']); offlineNightAction(g, 'p4'); offlineNightNext(g);
  // p2 경찰 → p0 조사, 즉시 결과
  offlineNightOpen(g); offlineNightAction(g, 'p0'); log.push(g.nightFeedback); offlineNightNext(g);
  // p3 의사 → p4 보호
  offlineNightOpen(g); offlineNightAction(g, 'p4'); log.push(g.nightFeedback); offlineNightNext(g);
  // p4 시민: 가짜 선택은 아무 일도 하지 않지만 자연스럽게 넘어감
  offlineNightOpen(g); offlineNightAction(g, 'p6'); log.push('decoy:' + g.nightFeedback + ':' + JSON.stringify(g.nightActions)); offlineNightNext(g);
  // p5~p7 시민: 바로 넘어감
  while (g.phase === 'night') { offlineNightOpen(g); offlineNightNext(g); }
  return { log, phase: g.phase, dayScreen: g.dayScreen, lastEvent: g.lastEvent, alive: offlineAlive(g).length, inv: g.investigations.map(h => h.text), note: g.mafiaNote, feedbackCleared: g.nightFeedback };
})()`);
assert.match(nightFlow.log[0], /플레이어 5 님을 지목/);
assert.equal(nightFlow.log[1], 'prev:p4');
assert.equal(nightFlow.log[2], '🔎 플레이어 1 → 마피아입니다');
assert.match(nightFlow.log[3], /플레이어 5 님을 보호/);
assert.equal(nightFlow.log[4], 'decoy:확인 완료:{"p0":"p4","p1":"p4","p2":"p0","p3":"p4"}');
assert.equal(nightFlow.phase, 'day');
assert.equal(nightFlow.dayScreen, 'announce');
assert.equal(nightFlow.lastEvent, '밤사이 아무도 탈락하지 않았습니다.');
assert.equal(nightFlow.alive, 8, 'doctor protection saves the mafia target');
assert.deepEqual(nightFlow.inv, ['플레이어 1 → 마피아입니다']);
assert.match(nightFlow.note, /제거 대상: 플레이어 5/);
assert.equal(nightFlow.feedbackCleared, null);

// 밤: 보호가 다른 대상이면 제거 발생
const killFlow = pj(`(() => {
  const g = offlineStartGame(offlineDefaultPlayers(6), { mafia: 1, police: 1, doctor: 1, citizen: 3 }, Math.random);
  ['mafia','doctor','police','citizen','citizen','citizen'].forEach((r, i) => { g.players[i].role = r; });
  g.phase = 'night'; g.nightIndex = 0;
  offlineNightOpen(g); offlineNightAction(g, 'p0'); const selfBlocked = !g.nightActions['p0'] && !g.nightFeedback; offlineNightAction(g, 'p3'); offlineNightNext(g);
  offlineNightOpen(g); offlineNightAction(g, 'p0'); offlineNightNext(g);
  offlineNightOpen(g); offlineNightAction(g, 'p3'); offlineNightNext(g);
  while (g.phase === 'night') { offlineNightOpen(g); offlineNightNext(g); }
  return { selfBlocked, phase: g.phase, dayScreen: g.dayScreen, lastEvent: g.lastEvent, dead: g.players.filter(p => !p.alive).map(p => p.name), eliminated: g.eliminated, alive: offlineAlive(g).length };
})()`);
assert.equal(killFlow.selfBlocked, true, 'mafia cannot target self at night');
assert.equal(killFlow.phase, 'day');
assert.equal(killFlow.dayScreen, 'announce');
assert.equal(killFlow.lastEvent, '밤사이 플레이어 4 님이 탈락했습니다.');
assert.deepEqual(killFlow.dead, ['플레이어 4']);
assert.equal(killFlow.eliminated.reason, 'night');
assert.equal(killFlow.alive, 5);

// 밤: 마피아 지목이 갈리면 아무도 제거되지 않음 + 밤 직후 승리 판정
const splitAndWin = pj(`(() => {
  const g = offlineStartGame(offlineDefaultPlayers(7), { mafia: 2, police: 1, doctor: 1, citizen: 3 }, Math.random);
  ['mafia','mafia','police','doctor','citizen','citizen','citizen'].forEach((r, i) => { g.players[i].role = r; });
  g.phase = 'night'; g.nightIndex = 0;
  offlineNightOpen(g); offlineNightAction(g, 'p4'); offlineNightNext(g);
  offlineNightOpen(g); offlineNightAction(g, 'p5'); offlineNightNext(g);
  while (g.phase === 'night') { offlineNightOpen(g); offlineNightNext(g); }
  const split = { dead: g.players.filter(p => !p.alive).length, note: g.mafiaNote, lastEvent: g.lastEvent, phase: g.phase };

  const g2 = offlineStartGame(offlineDefaultPlayers(5), { mafia: 2, police: 0, doctor: 1, citizen: 2 }, Math.random);
  ['mafia','mafia','doctor','citizen','citizen'].forEach((r, i) => { g2.players[i].role = r; });
  g2.phase = 'night'; g2.nightIndex = 0; g2.round = 2;
  offlineNightOpen(g2); offlineNightAction(g2, 'p3'); offlineNightNext(g2);
  offlineNightOpen(g2); offlineNightAction(g2, 'p3'); offlineNightNext(g2);
  offlineNightOpen(g2); offlineNightAction(g2, 'p0'); offlineNightNext(g2);
  while (g2.phase === 'night') { offlineNightOpen(g2); offlineNightNext(g2); }
  return { split, win: { phase: g2.phase, winner: g2.winner, alive: offlineAlive(g2).length } };
})()`);
assert.equal(splitAndWin.split.dead, 0);
assert.match(splitAndWin.split.note, /모이지 않았어요/);
assert.equal(splitAndWin.split.lastEvent, '밤사이 아무도 탈락하지 않았습니다.');
assert.equal(splitAndWin.split.phase, 'day');
assert.equal(splitAndWin.win.phase, 'finished');
assert.equal(splitAndWin.win.winner, 'mafia', 'mafia reaches parity during night');
assert.equal(splitAndWin.win.alive, 4);

// 낮: 공개 지목 → 처형 → 결과 → 다음 밤 / 아무도 처형 안 함
const openDay = pj(`(() => {
  const g = offlineStartGame(offlineDefaultPlayers(6), autoRoleCounts(6), Math.random);
  ['mafia','mafia','police','doctor','citizen','citizen'].forEach((r, i) => { g.players[i].role = r; });
  g.phase = 'day'; g.dayScreen = 'announce'; g.lastEvent = '밤사이 아무도 탈락하지 않았습니다.';
  offlineBeginDiscuss(g);
  const discuss = g.dayScreen;
  offlineChooseOpenVote(g);
  const open = g.dayScreen;
  offlineOpenVote(g, 'p0');
  const afterOpen = { dead: g.players.filter(p => !p.alive).map(p => p.name), lastEvent: g.lastEvent, dayScreen: g.dayScreen, phase: g.phase, winner: g.winner };
  offlineGoNextNight(g);
  const night = { phase: g.phase, round: g.round, nightIndex: g.nightIndex, nightOpen: g.nightOpen };
  // 두 번째 낮: 아무도 처형 안 함
  g.phase = 'day'; g.dayScreen = 'discuss'; offlineChooseOpenVote(g);
  offlineOpenVote(g, null);
  return { discuss, open, afterOpen, night, noOne: { lastEvent: g.lastEvent, alive: offlineAlive(g).length, dayScreen: g.dayScreen, phase: g.phase } };
})()`);
assert.equal(openDay.discuss, 'discuss');
assert.equal(openDay.open, 'open');
assert.deepEqual(openDay.afterOpen, { dead: ['플레이어 1'], lastEvent: '투표로 플레이어 1 님이 탈락했습니다.', dayScreen: 'result', phase: 'day', winner: null });
assert.deepEqual(openDay.night, { phase: 'night', round: 2, nightIndex: 0, nightOpen: false });
assert.equal(openDay.noOne.lastEvent, '아무도 처형하지 않았습니다.');
assert.equal(openDay.noOne.alive, 5);
assert.equal(openDay.noOne.dayScreen, 'result');

// 낮: 비밀 투표(폰 돌리기) — 자기 투표 불가, 다시 선택, 다수결 처형
const secretSelected = pj(`(() => {
  const g = offlineStartGame(offlineDefaultPlayers(6), autoRoleCounts(6), Math.random);
  ['mafia','mafia','police','doctor','citizen','citizen'].forEach((r, i) => { g.players[i].role = r; });
  g.phase = 'day'; g.dayScreen = 'discuss';
  offlineStartSecretVote(g);
  const started = { dayScreen: g.dayScreen, idx: g.secretIndex, open: g.secretOpen };
  offlineSecretOpen(g);
  offlineSecretVote(g, 'p0'); const selfBlocked = !g.dayVotes['p0'] && !g.secretFeedback;
  offlineSecretVote(g, 'p2'); const voted = g.secretFeedback;
  offlineSecretReset(g); const reset = { vote: g.dayVotes['p0'] || null, fb: g.secretFeedback };
  offlineSecretVote(g, 'p2'); offlineSecretNext(g);
  // p1→p2, p2→p0, p3→p0, p4→p0, p5→p0
  ['p2','p0','p0','p0','p0'].forEach(v => { offlineSecretOpen(g); offlineSecretVote(g, v); offlineSecretNext(g); });
  return { started, selfBlocked, voted, reset, phase: g.phase, dayScreen: g.dayScreen, lastEvent: g.lastEvent, dead: g.players.filter(p => !p.alive).map(p => p.name), winner: g.winner, secretOpen: g.secretOpen, votes: g.dayVotes };
})()`);
assert.deepEqual(secretSelected.started, { dayScreen: 'secret', idx: 0, open: false });
assert.equal(secretSelected.selfBlocked, true, 'secret vote rejects self-vote');
assert.match(secretSelected.voted, /플레이어 3 님에게 투표/);
assert.deepEqual(secretSelected.reset, { vote: null, fb: null });
assert.equal(secretSelected.phase, 'day');
assert.equal(secretSelected.dayScreen, 'result');
assert.equal(secretSelected.lastEvent, '투표로 플레이어 1 님이 탈락했습니다.');
assert.deepEqual(secretSelected.dead, ['플레이어 1']);
assert.equal(secretSelected.winner, null);
assert.deepEqual(secretSelected.votes, {});

// 낮: 비밀 투표 동점 → 무효(아무도 탈락하지 않음)
const secretTie = pj(`(() => {
  const g = offlineStartGame(offlineDefaultPlayers(5), { mafia: 1, police: 0, doctor: 1, citizen: 3 }, Math.random);
  ['mafia','doctor','citizen','citizen','citizen'].forEach((r, i) => { g.players[i].role = r; });
  g.phase = 'day'; g.dayScreen = 'discuss';
  offlineStartSecretVote(g);
  ['p1','p0','p3','p4','p2'].forEach(v => { offlineSecretOpen(g); offlineSecretVote(g, v); offlineSecretNext(g); });
  return { phase: g.phase, dayScreen: g.dayScreen, lastEvent: g.lastEvent, alive: offlineAlive(g).length, winner: g.winner };
})()`);
assert.equal(secretTie.phase, 'day');
assert.equal(secretTie.dayScreen, 'result');
assert.equal(secretTie.lastEvent, '동점으로 아무도 탈락하지 않았습니다.');
assert.equal(secretTie.alive, 5);
assert.equal(secretTie.winner, null);

// 낮: 비밀 투표로 마피아가 처형되면 시민 승리
const secretWin = pj(`(() => {
  const g = offlineStartGame(offlineDefaultPlayers(4), { mafia: 1, police: 0, doctor: 1, citizen: 2 }, Math.random);
  ['mafia','doctor','citizen','citizen'].forEach((r, i) => { g.players[i].role = r; });
  g.phase = 'day'; g.dayScreen = 'discuss';
  offlineStartSecretVote(g);
  ['p2','p0','p0','p0'].forEach(v => { offlineSecretOpen(g); offlineSecretVote(g, v); offlineSecretNext(g); });
  return { phase: g.phase, dayScreen: g.dayScreen, winner: g.winner, lastEvent: g.lastEvent, dead: g.players.filter(p => !p.alive).map(p => p.name) };
})()`);
assert.equal(secretWin.phase, 'finished');
assert.equal(secretWin.winner, 'citizen');
assert.equal(secretWin.dayScreen, '');
assert.equal(secretWin.lastEvent, '투표로 플레이어 1 님이 탈락했습니다.');
assert.deepEqual(secretWin.dead, ['플레이어 1']);

// 같은 인원으로 한 판 더: 이름 유지 · 역할만 새로 섞음 · 바로 첫 비밀 확인부터
const rematch = pj(`(() => {
  let s = 99 >>> 0; const rng = () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296; };
  const g = offlineStartGame(offlineDefaultPlayers(6), autoRoleCounts(6), rng);
  g.players[0].name = '철수';
  g.players[1].alive = false;
  const before = g.players.map(p => p.role).join(',');
  const r = offlineRematch(g, rng);
  const counts = {}; r.players.forEach(p => { counts[p.role] = (counts[p.role] || 0) + 1; });
  return { names: r.players.map(p => p.name), counts, phase: r.phase, round: r.round, revealIndex: r.revealIndex, revealOpen: r.revealOpen, allAlive: r.players.every(p => p.alive), before, after: r.players.map(p => p.role).join(',') };
})()`);
assert.equal(rematch.names[0], '철수');
assert.equal(rematch.names.length, 6);
assert.deepEqual(rematch.counts, { mafia: 2, police: 1, doctor: 1, citizen: 2 });
assert.equal(rematch.phase, 'reveal');
assert.equal(rematch.round, 1);
assert.equal(rematch.revealIndex, 0);
assert.equal(rematch.revealOpen, false);
assert.equal(rematch.allAlive, true, 'rematch revives everyone');
assert.notEqual(rematch.before, rematch.after, 'rematch reshuffles roles');

// 전체 게임 시뮬레이션: 공개 지목과 비밀 투표를 섞어 40판 모두 정상 종료
const offlineSim = pj(`(() => {
  let finished = 0, citizen = 0, mafia = 0;
  for (let seed = 1; seed <= 40; seed++) {
    let s = seed >>> 0; const rng = () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296; };
    const g = offlineStartGame(offlineDefaultPlayers(8), autoRoleCounts(8), rng);
    for (let i = 0; i < 8; i++) { offlineRevealOpen(g); offlineRevealNext(g); }
    let guard = 0;
    while (g.phase !== 'finished' && guard++ < 120) {
      if (g.phase === 'night') {
        let nGuard = 0;
        while (g.phase === 'night' && nGuard++ < 30) {
          const actor = offlineNightActor(g);
          offlineNightOpen(g);
          const alive = offlineAlive(g);
          if (actor.role === 'mafia') {
            const targets = alive.filter(p => p.role !== 'mafia');
            offlineNightAction(g, targets[Math.floor(rng() * targets.length)].id);
          } else if (actor.role === 'police') {
            const targets = alive.filter(p => p.id !== actor.id);
            offlineNightAction(g, targets[Math.floor(rng() * targets.length)].id);
          } else if (actor.role === 'doctor') {
            offlineNightAction(g, alive[Math.floor(rng() * alive.length)].id);
          } else if (rng() < 0.5) {
            const targets = alive.filter(p => p.id !== actor.id);
            offlineNightAction(g, targets[Math.floor(rng() * targets.length)].id);
          }
          offlineNightNext(g);
        }
      } else if (g.phase === 'day') {
        if (g.dayScreen === 'announce') offlineBeginDiscuss(g);
        if (g.dayScreen === 'result') { offlineGoNextNight(g); continue; }
        if (g.round % 2 === 1) {
          offlineChooseOpenVote(g);
          const suspects = offlineAlive(g).filter(p => p.role === 'mafia');
          offlineOpenVote(g, suspects.length ? suspects[0].id : null);
        } else {
          offlineStartSecretVote(g);
          let vGuard = 0;
          while (g.phase === 'day' && g.dayScreen === 'secret' && vGuard++ < 30) {
            const actor = offlineSecretActor(g);
            offlineSecretOpen(g);
            const targets = offlineAlive(g).filter(p => p.id !== actor.id);
            offlineSecretVote(g, targets[Math.floor(rng() * targets.length)].id);
            offlineSecretNext(g);
          }
        }
      }
    }
    if (g.phase === 'finished') { finished++; if (g.winner === 'citizen') citizen++; else if (g.winner === 'mafia') mafia++; }
  }
  return { finished, citizen, mafia };
})()`);
assert.equal(offlineSim.finished, 40, 'all offline pass-and-play games finish');
assert.equal(offlineSim.citizen + offlineSim.mafia, 40, 'every offline game has a valid winner');

console.log('Mafia frontend regression checks passed.');
