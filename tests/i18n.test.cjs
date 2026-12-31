const fs=require('node:fs');
const vm=require('node:vm');
const assert=require('node:assert/strict');
const localeScript=fs.readFileSync('i18n.js','utf8');
const app=fs.readFileSync('index.html','utf8');
const source=app.slice(app.indexOf('const f='),app.indexOf('function pgInt'));
function context(language, stored){
 const ctx={navigator:{language},localStorage:{getItem:()=>stored},pgScore(){}};
 vm.createContext(ctx);vm.runInContext(localeScript,ctx);vm.runInContext(source,ctx);return ctx;
}
const en=context('en-US'),ko=context('ko-KR'),explicit=context('ja-JP','ko');
assert.equal(en.BoardScoreI18n.lang,'en');assert.equal(ko.BoardScoreI18n.lang,'ko');assert.equal(explicit.BoardScoreI18n.lang,'ko');
assert.equal(context('ko-KR','en').BoardScoreI18n.lang,'en');
assert.equal(context('fr-FR').BoardScoreI18n.lang,'en');
const rows=vm.runInContext('Object.entries(GAME)',en);
assert.equal(rows.length,45);
for(const [id,g] of rows){
 const l=en.BoardScoreI18n;
 assert.ok(l.gameRows[id],id); assert.ok(!/[가-힣]/.test(l.title(id,g.name)),id);
 assert.ok(!/[가-힣]/.test(l.kind(id,g.kind)),id);
 assert.ok(!/[가-힣]/.test(l.note(id,g.note)),id);
 assert.equal(l.gameRows[id][2]?l.gameRows[id][2].split('|').length:0,g.fields.length,id);
 g.fields.forEach((f,i)=>assert.ok(!/[가-힣]/.test(l.field(id,i,f.label)),id+' '+f.key));
 assert.equal(ko.BoardScoreI18n.title(id,g.name),g.name);
 assert.equal(ko.BoardScoreI18n.note(id,g.note),g.note);
 assert.ok(l.search(id,g.name,g.name.toLowerCase()));
 assert.ok(l.search(id,g.name,l.title(id,g.name).toLowerCase()));
}
assert.equal(en.BoardScoreI18n.tr('점수 입력'),'Enter scores');
assert.equal(en.BoardScoreI18n.tr('12점'),'12 pts');
assert.equal(en.BoardScoreI18n.tr('홍길동'),'홍길동');
assert.equal(ko.BoardScoreI18n.tr('점수 입력'),'점수 입력');
assert.ok(app.includes('src="i18n.js"'));
assert.ok(app.includes('id="bsLanguage"'));
console.log('Localization: all 45 game names, labels, notes, bilingual search and language preferences passed.');
