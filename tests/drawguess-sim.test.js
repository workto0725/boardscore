'use strict';
/* 함께 Draw&Guess 코어 시뮬레이션 테스트
   실행: node tests/drawguess-sim.test.js
   drawguess.html 안의 <script data-core> 블록을 추출해 그대로 테스트한다. */
const fs = require('fs');
const path = require('path');
const assert = require('assert');

const html = fs.readFileSync(path.join(__dirname, '..', 'drawguess.html'), 'utf8');
const m = html.match(/<script data-core>([\s\S]*?)<\/script>/);
assert(m, 'data-core 스크립트 블록을 찾지 못함');
const C = new Function(m[1] + '\nreturn DrawGuessCore;')();

let passed = 0;
function ok(cond, msg) { assert(cond, msg); passed++; console.log('  ✓', msg); }
const stroke = (pid) => [{ pid, c: '#222222', w: 6, pts: [[0.1, 0.1], [0.5, 0.5], [0.9, 0.2]] }];

function makeRoom(n, settings) {
  const host = C.makePlayer('p0', '방장', C.COLORS[0]);
  const st = C.newRoomState(host, settings || {});
  for (let i = 1; i < n; i++) {
    const r = C.joinPlayer(st, C.makePlayer('p' + i, '친구' + i, C.COLORS[i % C.COLORS.length]));
    assert(r.ok, r.error);
  }
  return st;
}
function drawAll(st, now) {
  let guard = 0;
  while (st.current && st.current.stage === 'draw' && guard++ < 20) {
    const drawer = C.currentDrawer(st);
    const r = C.submitDrawing(st, drawer, stroke(drawer), now);
    assert(r.ok, r.error);
  }
}

/* ---------- 제시어 은행 ---------- */
console.log('[제시어 은행]');
ok(C.CATEGORIES.length === 12, '카테고리 12종');
for (const c of C.CATEGORIES) {
  const bank = C.BANK[c.id];
  ok(bank.length >= 40, c.label + ' 제시어 ' + bank.length + '개 (40개 이상)');
  ok(new Set(bank).size === bank.length, c.label + ' 중복 없음');
}

/* ---------- 2인 ---------- */
console.log('[2인] 상대 이어 그린 뒤 바로 맞히기');
{
  const st = makeRoom(2, { category: 'animal', roundsMode: 3, drawSeconds: 20 });
  const v0 = C.startValidation(st);
  ok(v0.ok, '준비 안 눌러도 2명이면 시작 가능');
  ok(C.startGame(st, 'p0', 1000, C.mulberry32(1)).ok, '게임 시작');
  const cur = st.current;
  ok(cur.categoryLabel === '동물', '카테고리 표시: 동물');
  ok(cur.starterId === 'p0' && cur.guesserId === 'p1', '시작 p0, 맞히는 사람 p1');
  ok(cur.knowerIds.length === 1 && cur.knowerIds[0] === 'p0', '2인은 시작 사람만 답을 앎');
  ok(C.viewFor(st, 'p1').current.answer === null, '맞히는 사람 뷰에 답 없음');
  ok(C.viewFor(st, 'p1').current.categoryLabel === '동물', '맞히는 사람에게도 종류는 표시');
  ok(!C.viewFor(st, 'p1').usedWords.includes(cur.answer) && !JSON.stringify(C.viewFor(st, 'p1').feed).includes('「' + cur.answer + '」'), '맞히는 사람 뷰(사용한 단어·소식)에 답 없음');
  ok(C.currentDrawer(st) === 'p0', '먼저 시작 사람이 그림');
  ok(!C.submitDrawing(st, 'p1', stroke('p1'), 2000).ok, '차례 아닌 사람 제출 거부');
  ok(C.submitDrawing(st, 'p0', stroke('p0'), 2000).ok, '시작 사람 제출');
  ok(C.currentDrawer(st) === 'p1', '상대가 이어 그림');
  ok(C.submitDrawing(st, 'p1', stroke('p1'), 3000).ok, '이어 그리기 제출');
  ok(st.current.stage === 'guess' && st.current.guesserId === 'p1', '이어 그린 상대가 바로 맞히기');
  const ans = st.current.answer;
  const spaced = ans.split('').join(' ');
  const r = C.submitGuess(st, 'p1', spaced, 4000);
  ok(r.ok && r.correct, '띄어쓰기 무시 정답 처리');
  ok(st.phase === 'reveal', '공개 화면으로 전이');
  ok(C.playerById(st, 'p1').score === 3, '첫 정답 3점');
  ok(C.playerById(st, 'p0').score === 2, '시작 사람 1점+추가 1점=2점');
  ok(C.nextRound(st, 'p0', 5000, C.mulberry32(2)).ok, '다음 라운드');
  ok(st.current.starterId === 'p1', '라운드마다 시작 교체');
  ok(st.usedWords.length === 2 && new Set(st.usedWords).size === 2, '같은 방 제시어 반복 없음');
}

/* ---------- 3인: 두 번째 정답 + 힌트 ---------- */
console.log('[3인] 이어 그리기 → 맞히기, 힌트와 2점');
{
  const st = makeRoom(3, { category: 'food', roundsMode: 5 });
  C.startGame(st, 'p0', 1000, C.mulberry32(7));
  ok(st.current.knowerIds.length === 1, '3인은 시작 사람만 답을 앎');
  ok(st.current.drawOrder.length === 2 && st.current.guesserId === 'p2', '2명 그리고 마지막이 맞힘');
  drawAll(st, 2000);
  ok(st.current.stage === 'guess', '맞히기 단계');
  const ans = st.current.answer;
  const wrong = C.submitGuess(st, 'p2', '절대아닌답', 3000);
  ok(wrong.ok && !wrong.correct && wrong.hint === C.firstHintChar(ans), '틀리면 첫 글자 힌트');
  ok(st.current.hintFirst === C.firstHintChar(ans), '힌트가 공개 필드에 저장됨');
  ok(st.current.answerLen === C.answerLength(ans), '글자 수 힌트 공개');
  const r = C.submitGuess(st, 'p2', ans, 4000);
  ok(r.correct, '두 번째 기회 정답');
  ok(C.playerById(st, 'p2').score === 2, '두 번째 정답 2점');
  ok(C.playerById(st, 'p0').score === 2 && C.playerById(st, 'p1').score === 1, '그린 사람들 각 1점, 시작 추가 1점');
}

/* ---------- 4인: 답 아는 사람 2명 ---------- */
console.log('[4인] 시작 + 이어 그리는 사람 중 1명도 답을 앎');
{
  for (let seed = 1; seed <= 10; seed++) {
    const st = makeRoom(4, { category: 'mixed' });
    C.startGame(st, 'p0', 1000, C.mulberry32(seed));
    const cur = st.current;
    assert(cur.knowerIds.length === 2, '아는 사람 2명');
    assert(cur.knowerIds[0] === cur.starterId, '시작 사람 포함');
    const extra = cur.knowerIds[1];
    assert(cur.drawOrder.slice(1).includes(extra) && extra !== cur.guesserId, '추가 아는 사람은 이어 그리는 사람');
    // 본인 화면에만 표시: 다른 사람 뷰에는 추가 아는 사람 id가 knowerIds에 없음
    for (const p of st.players) {
      const v = C.viewFor(st, p.id);
      if (p.id === extra) {
        assert(v.isKnower && v.current.answer === cur.answer, '추가 아는 사람은 답을 봄');
        assert(v.current.knowerIds.length === 1 && v.current.knowerIds[0] === extra, '본인만 표시');
      } else if (p.id !== cur.starterId) {
        assert(!v.isKnower && v.current.answer === null, '모르는 사람은 답 숨김');
        assert(!v.current.knowerIds.includes(extra), '추가 아는 사람 정체 숨김');
      }
    }
  }
  ok(true, '시드 10개 모두 아는 사람 2명 + 본인 화면에만 표시');
  const st = makeRoom(4, { category: 'sports' });
  C.startGame(st, 'p0', 1000, C.mulberry32(3));
  ok(st.current.categoryLabel === '스포츠', '카테고리 표시: 스포츠');
  drawAll(st, 2000);
  ok(st.current.guesserId === 'p3', '마지막 사람이 맞힘');
  C.submitGuess(st, 'p3', '틀린답하나', 3000);
  const fail = C.submitGuess(st, 'p3', '틀린답둘', 4000);
  ok(fail.ok && !fail.correct && st.phase === 'reveal', '두 번 틀리면 공개');
  ok(st.players.every(p => p.score === 0), '실패 시 점수 없음');
  ok(st.current.result.answer === st.current.answer, '공개 화면에 정답');
}

/* ---------- 팀전 3팀: 교대 + 스틸 + 상대팀 숨김 ---------- */
console.log('[팀전 3팀] 그림팀 교대, 스틸, 상대팀 답·그림 숨김');
{
  const st = makeRoom(6, { mode: 'team', teamCount: 3, category: 'easy', roundsMode: 5 });
  ok(!C.startValidation(st).ok, '팀 미정이면 시작 불가 + 이유 표시');
  ok(C.autoBalance(st, 'p0', C.mulberry32(5)).ok, '자동 나누기');
  for (const t of C.activeTeams(st)) ok(C.teamMembers(st, t.id).length === 2, t.name + ' 2명');
  ok(C.renameTeam(st, 'p0', 'red', '우리팀최고예요정말로').ok, '팀 이름 수정');
  ok(C.teamById(st, 'red').name.length <= 10, '팀 이름 최대 10자');
  ok(C.startGame(st, 'p0', 1000, C.mulberry32(11)).ok, '팀전 시작');
  const teamsSeen = [];
  for (let round = 1; round <= 3; round++) {
    const cur = st.current;
    teamsSeen.push(cur.drawTeamId);
    const drawTeam = C.teamMembers(st, cur.drawTeamId);
    const opp = st.players.find(p => p.teamId !== cur.drawTeamId);
    // 상대팀 뷰: 답·그림 숨김, 종류는 표시
    const ov = C.viewFor(st, opp.id);
    ok(ov.current.answer === null && ov.drawingHidden, round + '라운드 상대팀 답·그림 숨김');
    ok(ov.current.categoryLabel === '쉬운 단어', round + '라운드 상대팀에게도 종류 표시');
    drawAll(st, 2000 + round);
    ok(C.viewFor(st, opp.id).current.strokes.length === 0, round + '라운드 상대팀 뷰에 획 없음');
    ok(!C.viewFor(st, opp.id).usedWords.includes(cur.answer) && !JSON.stringify(C.viewFor(st, opp.id).feed).includes('「' + cur.answer + '」'), round + '라운드 상대팀 뷰(사용한 단어·소식)에 답 없음');
    const guesser = cur.guesserId;
    C.submitGuess(st, guesser, '틀린답하나', 3000);
    const r2 = C.submitGuess(st, guesser, '틀린답둘', 4000);
    ok(r2.steal && st.current.stage === 'steal', round + '라운드 두 번 틀리면 스틸 기회');
    const stealTeam = C.activeTeams(st)[(C.activeTeams(st).findIndex(t => t.id === cur.drawTeamId) + 1) % 3];
    ok(st.current.stealTeamId === stealTeam.id, round + '라운드 스틸은 다음 팀');
    const rep = st.current.stealGuesserId;
    ok(C.playerById(st, rep).teamId === stealTeam.id, round + '라운드 스틸 대표는 다음 팀 소속');
    // 스틸 팀은 그림을 볼 수 있지만 답은 숨김
    const sv = C.viewFor(st, rep);
    ok(sv.current.strokes.length > 0 && sv.current.answer === null, round + '라운드 스틸 대표는 그림만 봄');
    const before = C.playerById(st, rep).score;
    const sr = C.submitSteal(st, rep, cur.answer, 5000);
    ok(sr.correct && st.phase === 'reveal', round + '라운드 스틸 성공 → 공개');
    ok(C.playerById(st, rep).score === before + 2, round + '라운드 스틸 2점');
    if (round < 3) ok(C.nextRound(st, 'p0', 6000, C.mulberry32(20 + round)).ok, '다음 라운드');
  }
  ok(new Set(teamsSeen).size === 3, '그림팀 3팀 교대: ' + teamsSeen.join('→'));
  const tr = C.teamRankings(st);
  ok(tr.length === 3 && tr[0].score >= tr[1].score, '팀 점수 순위');
}

/* ---------- 혼자 테스트 ---------- */
console.log('[혼자] 시작→이어 그리기→맞히기 연습');
{
  const me = C.makePlayer('solo1', '나', C.COLORS[0]);
  const st = C.createSoloState(me, { category: 'animal', roundsMode: 3, drawSeconds: 20 }, 1000, C.mulberry32(9));
  ok(st.phase === 'playing' && st.current.stage === 'draw', '바로 시작');
  ok(C.viewFor(st, 'solo1').current.answer === st.current.answer, '그릴 때는 답 표시');
  drawAll(st, 2000);
  ok(st.current.stage === 'guess' && st.current.guesserId === 'solo1', '한 사람이 맞히기까지');
  ok(C.viewFor(st, 'solo1').current.answer === null, '맞힐 때는 답 숨김 (연습)');
  ok(st.current.categoryLabel === '동물', '혼자도 카테고리 표시');
  const r = C.submitGuess(st, 'solo1', st.current.answer, 3000);
  ok(r.correct && me.score === 3, '연습 점수: 첫 정답 3점');
  // 끝까지 진행
  let guard = 0;
  while (st.phase !== 'finished' && guard++ < 10) {
    if (st.phase === 'reveal') C.nextRound(st, 'solo1', 4000, C.mulberry32(guard));
    else if (st.current && st.current.stage === 'draw') drawAll(st, 4000);
    else if (st.current && st.current.stage === 'guess') C.submitGuess(st, 'solo1', st.current.answer, 4000);
  }
  ok(st.phase === 'finished', '혼자 3라운드 완주 → 종료');
}

/* ---------- 설정·시간·종료 흐름 ---------- */
console.log('[설정/종료]');
{
  const st = makeRoom(2, {});
  ok(C.setSettings(st, 'p1', { drawSeconds: 15 }).ok === false, '방장 아닌 사람 설정 변경 거부');
  ok(C.setSettings(st, 'p0', { drawSeconds: 999 }).ok && st.settings.drawSeconds === 120, '그리기 시간 최대 120초로 제한');
  ok(C.setSettings(st, 'p0', { drawSeconds: 1 }).ok && st.settings.drawSeconds === 5, '그리기 시간 최소 5초로 제한');
  ok(C.setSettings(st, 'p0', { drawSeconds: 20, roundsMode: 'players', category: 'place' }).ok, '참가자 수만큼 라운드 설정');
  C.startGame(st, 'p0', 1000, C.mulberry32(4));
  ok(st.totalRounds === 2, '참가자 수만큼 = 2라운드');
  // 시간 만료 자동 넘김
  ok(C.expireTurn(st, 1000 + 20000 + 4000) === false, '마감+5초 전에는 안 넘김');
  ok(C.expireTurn(st, 1000 + 20000 + 6000) === true, '마감+5초 지나면 차례 넘김');
  drawAll(st, 30000);
  C.submitGuess(st, st.current.guesserId, st.current.answer, 31000);
  C.nextRound(st, 'p0', 32000, C.mulberry32(6));
  drawAll(st, 33000);
  C.submitGuess(st, st.current.guesserId, st.current.answer, 34000);
  const fin = C.nextRound(st, 'p0', 35000, C.mulberry32(8));
  ok(fin.finished && st.phase === 'finished', '마지막 라운드 뒤 종료');
  ok(C.rankings(st)[0].score >= C.rankings(st)[1].score, '최종 순위 정렬');
  ok(C.playAgain(st, 'p0', 36000, C.mulberry32(10)).ok && st.phase === 'playing' && st.round === 1, '한 판 더');
  ok(st.players.every(p => p.score === 0), '한 판 더 점수 초기화');
  ok(new Set(st.usedWords).size === st.usedWords.length, '한 판 더 해도 제시어 반복 없음');
  // 대기실 복귀는 종료/공개에서만 UI로 노출되지만 코어는 어느 때든 방장만
  ok(C.backToLobby(st, 'p1').ok === false, '방장 아닌 사람 대기실 복귀 거부');
  ok(C.backToLobby(st, 'p0').ok && st.phase === 'lobby', '대기실 복귀');
  // 반응
  ok(C.addReaction(st, 'p0', '👏').ok, '반응 버튼');
  ok(!C.addReaction(st, 'p0', '💣').ok, '허용 안 된 반응 거부');
  // 입장 제한
  const full = makeRoom(8, {});
  ok(!C.joinPlayer(full, C.makePlayer('p9', '아홉째', '#fff')).ok, '9번째 입장 거부 (최대 8명)');
  const one = makeRoom(1, {});
  const val = C.startValidation(one);
  ok(!val.ok && val.reason.includes('2명'), '1명이면 시작 불가 이유 표시');
}

/* ---------- UI 정적 확인 ---------- */
console.log('[UI 정적 확인]');
ok(!html.includes('requestFullscreen'), 'requestFullscreen 사용 안 함');
ok(html.includes('가로로 크게 그리기') && html.includes('세로로 돌아가기'), '가로 회전 버튼/복귀 버튼');
ok(html.includes('rotate(90deg)'), 'CSS 90도 회전');
ok(html.includes('href="index.html"'), '홈으로 돌아가기 링크');
ok(html.includes('qrcodejs'), 'QR 생성 (dalbit과 같은 qrcodejs)');
ok(html.includes('bs_create_room') && html.includes('bs_get_room') && html.includes('bs_update_room'), 'Supabase bs_rooms RPC 3종');
ok(html.includes('30초 설명'), '30초 설명 카드');
ok(html.includes('혼자 바로 시작'), '혼자 테스트 홈 버튼');

/* ---------- CAS 동기화 (가짜 저장소, 동시 제출 충돌) ---------- */
console.log('[CAS 동기화]');
async function casTest() {
  let store = null;
  let forced = 2;
  const transport = {
    get: () => Promise.resolve(store ? { state: C.clone(store.state), revision: store.revision } : null),
    update: (token, state, revision) => new Promise(res => setImmediate(() => {
      if (forced > 0) { forced--; return res(null); }
      if (!store || store.revision !== revision) return res(null);
      store = { state: C.clone(state), revision: revision + 1 };
      res({ revision: store.revision });
    }))
  };
  const st = makeRoom(2, { category: 'animal' });
  C.startGame(st, 'p0', 1000, C.mulberry32(1));
  store = { state: C.clone(st), revision: 0 };
  const res = await C.mutateRoom(transport, 'TEST01', s => {
    const r = C.submitDrawing(s, 'p0', stroke('p0'), 2000);
    if (!r.ok) throw new Error(r.error);
    return true;
  }, 12);
  ok(res.changed && res.conflicts === 2, '충돌 2회 재시도 후 저장 성공');
  ok(store.state.current.turnIndex === 1, '저장된 state에 제출 반영');
}
casTest().then(() => {
  console.log('\n전체 ' + passed + '개 통과');
}).catch(e => { console.error(e); process.exit(1); });
