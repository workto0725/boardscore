-- Spaceship SOS: independent 1-9 player cooperative party game.
create schema if not exists sos_private;
revoke all on schema sos_private from public,anon,authenticated;
create table if not exists sos_private.rooms(
 id uuid primary key default gen_random_uuid(),code text not null unique,host uuid not null,
 phase text not null default 'lobby' check(phase in ('lobby','play','win','lose')),
 rounds int not null check(rounds in (8,12,16)), seconds int not null,
 difficulty text not null check(difficulty in ('easy','normal','hard')), turn int not null default 0,
 deadline timestamptz, power int not null default 7,oxygen int not null default 8,hull int not null default 8,
 fuel int not null default 6,parts int not null default 3,shield int not null default 1,crew int not null default 6,
 distance int not null default 0,distance_goal int not null default 8,
 beacons int not null default 0,beacon_goal int not null default 3,
 hazard text not null default 'quiet',mitigated boolean not null default false,
 code_a int not null default 1,code_b int not null default 1,code_c int not null default 1,
 signals jsonb not null default '{}',logs jsonb not null default '[]',
 revision bigint not null default 0,created_at timestamptz not null default now()
);
create table if not exists sos_private.players(
 room uuid references sos_private.rooms(id) on delete cascade,id uuid default gen_random_uuid(),
 token uuid not null,name text not null check(char_length(name) between 1 and 24),
 slot int not null check(slot between 1 and 9),primary key(room,id),unique(room,token),unique(room,slot)
);
create table if not exists sos_private.stations(
 room uuid references sos_private.rooms(id) on delete cascade,
 station text not null check(station in ('nav','engine','life','repair','cargo','science','comms','shield','med')),
 owner uuid not null,used boolean not null default false,action text,
 primary key(room,station),foreign key(room,owner) references sos_private.players(room,id) on delete cascade
);
alter table sos_private.rooms add column if not exists calibration jsonb not null default '{}'::jsonb;
alter table sos_private.rooms enable row level security;
alter table sos_private.players enable row level security;
alter table sos_private.stations enable row level security;
revoke all on all tables in schema sos_private from anon,authenticated,public;

-- Stable per-round challenge bank. Each prompt has exactly one answer (1..6).
create or replace function sos_private.puzzle(p_digit int,p_kind int,p_turn int,p_difficulty text)
returns text language plpgsql immutable set search_path='' as $$
declare
 d int:=p_digit; k int:=mod(p_kind,12); f int; n int; i int;
 base text[]:=array['◇','◆','○','●','△','□']; symbols text[]:=array[]::text[];
 seq text; target text; bins text[]:=array['○','○','○','○','○','○']; parity text;
begin
 if d is null or d not between 1 and 6 then raise exception 'invalid puzzle digit';end if;
 f:=case p_difficulty when 'easy' then 2+mod(p_turn,3) when 'hard' then 7+mod(p_turn,5) else 4+mod(p_turn,5) end;
 for i in 1..6 loop symbols:=array_append(symbols,base[1+mod(i+p_turn-2,6)]);end loop;
 target:=symbols[d];seq:=array_to_string(symbols,'  ');
 parity:=case when mod(d,2)=0 then '짝수' else '홀수' end;
 case k
  when 0 then return '곱셈 회로: ? × '||f||' = '||(d*f);
  when 1 then return '나눗셈 회로: '||(d*f)||' ÷ ? = '||f;
  when 2 then return '복합 계산: ('||(d*f+f*2)||' - '||(f*2)||') ÷ '||f||' = ?';
  when 3 then return '제곱 정렬: ? × ? = '||(d*d)||' (두 ?는 같은 양의 정수)';
  when 4 then return '기호 해독: 1='||symbols[1]||'  2='||symbols[2]||'  3='||symbols[3]||'  4='||symbols[4]||'  5='||symbols[5]||'  6='||symbols[6]||' / 목표 기호 '||target||'의 값은?';
  when 5 then return '논리 추리: 1~6 중 '||(d-2)||'보다 크고 '||(d+2)||'보다 작으며 '||parity||'인 수는?';
  when 6 then return '교차 수열: 9, '||(d*3)||', 9, '||(d*2)||', 9, ?  (두 규칙이 번갈아 나타납니다)';
  when 7 then bins[d]:='★';return '좌표 탐색: 왼쪽부터 1~6번 패널. 별이 있는 번호는?  '||array_to_string(bins,'  ');
  when 8 then return '기억|'||seq||'|'||target||' 기호가 왼쪽에서 몇 번째에 있었나요?';
  when 9 then return '문자 배열: F E D C B A / 문자 '||substr('FEDCBA',d,1)||'의 왼쪽부터 순서는?';
  when 10 then return '연속 나눗셈: '||(d*12)||' ÷ 3 ÷ 4 = ?';
  else
   bins:=symbols; bins[mod(d,6)+1]:=target;
   -- Only one symbol repeats; use the original key to decode it.
   return '중복 기호 탐지: 키 '||seq||' (1~6 순서) / 검사 '||array_to_string(bins,'  ')||' / 두 번 등장한 기호의 키 번호는?';
 end case;
end; $$;
revoke all on function sos_private.puzzle(int,int,int,text) from public,anon,authenticated;

-- Public RPC is a deliberately narrow guest capability API. Host/player tokens never enter public room data.
create or replace function public.sos_v1(p_op text,p_code text default null,p_token uuid default null,
 p_name text default null,p_rounds int default 8,p_difficulty text default 'normal',p_turn int default null,p_data jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 r sos_private.rooms%rowtype; me sos_private.players%rowtype; stn sos_private.stations%rowtype;
 tok uuid; n int; s int; i int; severity int; idx int; digit int; target_digit text; stationv text; act text; note text; v_name text;
 station_keys text[]:=array['nav','engine','life','repair','cargo','science','comms','shield','med'];
 station_names text[]:=array['항해','기관','생명유지','정비','물자','과학','통신','방어','의료'];
 hazards text[]:=array['meteor','leak','solar','ion','stress','quiet']; ids uuid[];
 playersj jsonb; stationsj jsonb; clues jsonb:='{}'::jsonb; tasks jsonb:='{}'::jsonb; tasktext text; digits text; t0 int; changed boolean:=false; missing int;
begin
 if p_op is null or p_op not in ('create','join','state','start','leave','action','signal') then raise exception 'invalid operation'; end if;
 if p_op in ('create','join') then v_name:=left(btrim(coalesce(p_name,'')),24);if v_name='' then raise exception 'name required';end if;end if;
 if p_op='create' then
  if p_rounds is null or p_rounds not in (8,12,16) or p_difficulty is null or p_difficulty not in ('easy','normal','hard') then raise exception 'invalid options';end if;
  tok:=gen_random_uuid();
  insert into sos_private.rooms(code,host,rounds,seconds,difficulty,distance_goal,beacon_goal,power,oxygen,hull,fuel,parts,crew)
   values('S1'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)),tok,p_rounds,case p_rounds when 8 then 150 when 12 then 180 else 210 end,p_difficulty,
    p_rounds+case p_difficulty when 'easy' then -2 when 'hard' then 2 else 0 end,
    greatest(2,p_rounds/3+case p_difficulty when 'easy' then 0 when 'hard' then 2 else 1 end),
    case p_difficulty when 'easy' then 9 when 'hard' then 5 else 7 end,case p_difficulty when 'easy' then 10 when 'hard' then 6 else 8 end,
    case p_difficulty when 'easy' then 10 when 'hard' then 6 else 8 end,case p_difficulty when 'easy' then 8 when 'hard' then 5 else 6 end,case p_difficulty when 'easy' then 4 else 3 end,6)
   returning * into r;
  insert into sos_private.players(room,token,name,slot) values(r.id,tok,v_name,1);changed:=true;
 else
  select * into r from sos_private.rooms where code=upper(btrim(p_code)) and created_at>now()-interval '2 days' for update;
  if not found then raise exception 'room not found or expired';end if;
  if p_op='join' then
   if r.phase<>'lobby' then raise exception 'game already started';end if;
   select count(*) into n from sos_private.players where room=r.id;
   if n>=9 then raise exception 'room full';end if;
   select min(k) into s from generate_series(1,9) k where not exists(select 1 from sos_private.players p where p.room=r.id and p.slot=k);
   tok:=gen_random_uuid();insert into sos_private.players(room,token,name,slot) values(r.id,tok,v_name,s);changed:=true;
  else tok:=p_token;end if;
 end if;
 select * into me from sos_private.players where room=r.id and token=tok;
 if not found then raise exception 'invalid player session';end if;
 if p_op='leave' then
  if r.phase='lobby' and r.host<>tok then delete from sos_private.players where room=r.id and id=me.id;update sos_private.rooms set revision=revision+1 where id=r.id;return jsonb_build_object('left',true);end if;
  raise exception 'cannot leave';
 end if;
 if p_op='start' then
  if r.phase<>'lobby' or r.host<>tok then raise exception 'host only in lobby';end if;
  select array_agg(id order by slot) into ids from sos_private.players where room=r.id;
  n:=array_length(ids,1);
  -- Nine stations assigned evenly; solo pilots all stations, never waits on imaginary humans.
  for i in 1..9 loop insert into sos_private.stations(room,station,owner) values(r.id,station_keys[i],ids[1+(i-1)%n]);end loop;
  r.phase:='play';r.turn:=1;r.deadline:=now()+make_interval(secs=>r.seconds);
  r.hazard:='meteor';r.mitigated:=false;
  r.code_a:=1+floor(random()*6)::int;r.code_b:=1+floor(random()*6)::int;r.code_c:=1+floor(random()*6)::int;
  select jsonb_object_agg(k,1+floor(random()*6)::int) into r.calibration from unnest(array['engine','life','repair','cargo','shield','med']) k;
  r.logs:=jsonb_build_array(jsonb_build_object('turn',1,'text','비상 귀환 시작! 운석대 접근 중.'));changed:=true;
 end if;
 -- A late packet cannot perform an action on the next turn.
 if p_op in ('action','signal') and r.phase='play' and p_turn=r.turn and now()<r.deadline then
  stationv:=p_data->>'station';act:=p_data->>'action';
  select * into stn from sos_private.stations where room=r.id and station=stationv and owner=me.id;
  if not found then raise exception 'station not assigned';end if;
  idx:=array_position(station_keys,stationv);
  if p_op='signal' then
   target_digit:=case stationv when 'nav' then 'A' when 'science' then 'B' when 'comms' then 'C' else null end;
   digit:=(p_data->>'digit')::int;
   if target_digit is null or digit is null or digit not between 1 and 6 then raise exception 'invalid signal';end if;
   r.signals:=jsonb_set(r.signals,array[target_digit],to_jsonb(digit),true);changed:=true;
  else
   if stn.used then raise exception 'station already used';end if;
   if act is distinct from 'pass' and r.calibration ? stationv and coalesce(p_data->>'cal','')<>r.calibration->>stationv then raise exception 'calibration mismatch';end if;
   note:=null;
   if act='pass' then note:='대기';
   elsif stationv='nav' and act in ('safe','fast') then
    digits:=coalesce(p_data->>'code','');if digits !~ '^[1-6]{3}$' then raise exception 'enter three digits';end if;
    if act='safe' then
     if r.power<2 or r.fuel<1 then raise exception 'not enough shared resources';end if;
    else
     if r.power<3 or r.fuel<2 or r.shield<1 then raise exception 'not enough shared resources';end if;
    end if;
    if digits<>(r.code_a::text||r.code_b::text||r.code_c::text) then
     r.power:=r.power-1;note:='항법 코드 오류 · 전력 -1 (이번 회차 점프 실패)';
    elsif act='safe' then
     r.power:=r.power-2;r.fuel:=r.fuel-1;r.distance:=r.distance+1;note:='안전 점프 성공 · 거리 +1';
    else r.power:=r.power-3;r.fuel:=r.fuel-2;r.shield:=r.shield-1;r.distance:=r.distance+2;note:='초광속 점프 성공 · 거리 +2';end if;
   elsif stationv='nav' and act='hold' then r.shield:=r.shield+1;note:='회피 기동 · 방어막 +1';
   elsif stationv='engine' and act='charge' then r.power:=r.power+5;note:='원자로 충전 · 전력 +5';
   elsif stationv='engine' and act='convert' then r.power:=r.power+3;r.fuel:=r.fuel+1;note:='연료 변환 · 전력 +3, 연료 +1';
   elsif stationv='life' and act='recycle' then
    if r.power<1 then raise exception 'not enough shared resources';end if;
    r.power:=r.power-1;r.oxygen:=r.oxygen+4;note:='산소 재생 · 산소 +4';
   elsif stationv='life' and act='reserve' then
    if r.parts<1 then raise exception 'not enough shared resources';end if;
    r.parts:=r.parts-1;r.oxygen:=r.oxygen+3;note:='비상 산소통 · 산소 +3';
   elsif stationv='repair' and act='patch' then
    if r.parts<1 then raise exception 'not enough shared resources';end if;
    r.parts:=r.parts-1;r.hull:=r.hull+4;note:='선체 수리 · 선체 +4';
   elsif stationv='repair' and act='salvage' then r.parts:=r.parts+1;r.hull:=r.hull+1;note:='잔해 회수 · 부품 +1, 선체 +1';
   elsif stationv='cargo' and act='fuel' then
    if r.power<1 then raise exception 'not enough shared resources';end if;
    r.power:=r.power-1;r.fuel:=r.fuel+3;note:='연료 회수 · 연료 +3';
   elsif stationv='cargo' and act='parts' then r.parts:=r.parts+2;note:='물자 조달 · 부품 +2';
   elsif stationv='science' and act='analyze' then
    if r.power<1 or r.mitigated or r.hazard='quiet' then raise exception 'cannot mitigate hazard';end if;
    r.power:=r.power-1;r.mitigated:=true;note:='위험 분석 · 이번 위기 무효화';
   elsif stationv='science' and act='scan' then r.parts:=r.parts+1;r.fuel:=r.fuel+1;note:='탐사 · 부품 +1, 연료 +1';
   elsif stationv='comms' and act='beacon' then
    if r.power<1 or r.beacons>=r.beacon_goal then raise exception 'cannot activate beacon';end if;
    r.power:=r.power-1;r.beacons:=r.beacons+1;note:='귀환 신호 송신 · 신호 +1';
   elsif stationv='comms' and act='support' then r.oxygen:=r.oxygen+1;r.fuel:=r.fuel+1;note:='구조 물자 수신 · 산소 +1, 연료 +1';
   elsif stationv='shield' and act='shield' then
    if r.power<1 then raise exception 'not enough shared resources';end if;
    r.power:=r.power-1;r.shield:=r.shield+3;note:='방어막 충전 · 방어막 +3';
   elsif stationv='shield' and act='brace' then r.shield:=r.shield+1;note:='방어 자세 · 방어막 +1';
   elsif stationv='med' and act='heal' then r.crew:=r.crew+3;note:='응급 치료 · 승무원 상태 +3';
   elsif stationv='med' and act='assist' then
    if r.crew<2 then raise exception 'not enough shared resources';end if;
    r.crew:=r.crew-1;r.power:=r.power+1;r.hull:=r.hull+1;note:='인력 지원 · 전력 +1, 선체 +1';
   else raise exception 'invalid station action';end if;
   r.power:=least(12,r.power);r.oxygen:=least(12,r.oxygen);r.hull:=least(12,r.hull);r.fuel:=least(12,r.fuel);
   r.parts:=least(8,r.parts);r.shield:=least(5,r.shield);r.crew:=least(8,r.crew);
   update sos_private.stations set used=true,action=act where room=r.id and station=stationv;
   r.logs:=jsonb_build_array(jsonb_build_object('turn',r.turn,'text',me.name||' · '||station_names[idx]||' · '||note))||r.logs;changed:=true;
  end if;
 end if;
 -- The round resolves once under a room row lock. Missing stations pass on timeout.
 if r.phase='play' and (now()>=r.deadline or not exists(select 1 from sos_private.stations where room=r.id and not used)) then
  if now()>=r.deadline then
   select count(*) into missing from sos_private.stations where room=r.id and not used;
   if missing>0 then r.logs:=jsonb_build_array(jsonb_build_object('turn',r.turn,'text','시간 종료: 미완료 구역 '||missing||'개는 대기 처리'))||r.logs;end if;
  end if;
  severity:=case r.difficulty when 'easy' then 2 when 'hard' then 4 else 3 end;
  if r.hazard='quiet' then note:='평온한 항해';
  elsif r.mitigated then note:='과학 분석으로 위기 극복!';
  elsif r.hazard='meteor' then
   if r.shield>=2 then r.shield:=r.shield-2;note:='방어막이 운석 충돌을 막았습니다.';
   else r.hull:=r.hull-severity;note:='운석 충돌 · 선체 -'||severity;end if;
  elsif r.hazard='leak' then r.oxygen:=r.oxygen-severity;note:='산소 누출 · 산소 -'||severity;
  elsif r.hazard='solar' then r.power:=r.power-severity;note:='태양 폭풍 · 전력 -'||severity;
  elsif r.hazard='ion' then r.fuel:=r.fuel-2;note:='이온 폭풍 · 연료 -2';
  else r.crew:=r.crew-severity;note:='극심한 피로 · 승무원 -'||severity;
  end if;
  r.oxygen:=greatest(0,r.oxygen-2);r.power:=greatest(0,r.power-1);r.hull:=greatest(0,r.hull);r.fuel:=greatest(0,r.fuel);r.crew:=greatest(0,r.crew-1);
  r.logs:=jsonb_build_array(jsonb_build_object('turn',r.turn,'text',note||' / 기본 유지: 산소 -2, 전력 -1, 승무원 -1'))||r.logs;
  if r.oxygen=0 or r.hull=0 or r.crew=0 then r.phase:='lose';r.deadline:=null;
  elsif r.distance>=r.distance_goal and r.beacons>=r.beacon_goal then r.phase:='win';r.deadline:=null;
  elsif r.turn>=r.rounds then r.phase:='lose';r.deadline:=null;
  else
   r.turn:=r.turn+1;r.deadline:=now()+make_interval(secs=>r.seconds);r.hazard:=hazards[1+floor(random()*6)::int];r.mitigated:=false;
   r.code_a:=1+floor(random()*6)::int;r.code_b:=1+floor(random()*6)::int;r.code_c:=1+floor(random()*6)::int;
  select jsonb_object_agg(k,1+floor(random()*6)::int) into r.calibration from unnest(array['engine','life','repair','cargo','shield','med']) k;r.signals:='{}';
   update sos_private.stations set used=false,action=null where room=r.id;
  end if;
  changed:=true;
 end if;
 if jsonb_array_length(r.logs)>60 then select jsonb_agg(value order by ordinality) into r.logs from jsonb_array_elements(r.logs) with ordinality where ordinality<=60;end if;
 if changed then
  update sos_private.rooms set phase=r.phase,turn=r.turn,deadline=r.deadline,power=r.power,oxygen=r.oxygen,hull=r.hull,fuel=r.fuel,parts=r.parts,shield=r.shield,crew=r.crew,
    distance=r.distance,distance_goal=r.distance_goal,beacons=r.beacons,beacon_goal=r.beacon_goal,hazard=r.hazard,mitigated=r.mitigated,code_a=r.code_a,code_b=r.code_b,code_c=r.code_c,calibration=r.calibration,signals=r.signals,logs=r.logs,revision=revision+1 where id=r.id returning * into r;
 end if;
 -- Clue texts are only returned to the station owner. Actual jump digits never leave the server.
 if r.phase='play' then
  for stn in select * from sos_private.stations where room=r.id and owner=me.id and r.calibration ? station loop
   digit:=(r.calibration->>stn.station)::int;
   tasktext:=sos_private.puzzle(digit,mod(r.turn*5+array_position(station_keys,stn.station)-1,12),r.turn,r.difficulty);
   tasks:=tasks||jsonb_build_object(stn.station,tasktext);
  end loop;
  if exists(select 1 from sos_private.stations where room=r.id and owner=me.id and station='nav') then clues:=clues||jsonb_build_object('A',sos_private.puzzle(r.code_a,mod(r.turn*5+0,12),r.turn,r.difficulty));end if;
  if exists(select 1 from sos_private.stations where room=r.id and owner=me.id and station='science') then clues:=clues||jsonb_build_object('B',sos_private.puzzle(r.code_b,mod(r.turn*5+5,12),r.turn,r.difficulty));end if;
  if exists(select 1 from sos_private.stations where room=r.id and owner=me.id and station='comms') then clues:=clues||jsonb_build_object('C',sos_private.puzzle(r.code_c,mod(r.turn*5+6,12),r.turn,r.difficulty));end if;
 end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'slot',p.slot) order by p.slot),'[]'::jsonb) into playersj from sos_private.players p where p.room=r.id;
 select coalesce(jsonb_agg(jsonb_build_object('key',s.station,'owner',s.owner,'used',s.used,'action',s.action) order by array_position(station_keys,s.station)),'[]'::jsonb) into stationsj from sos_private.stations s where s.room=r.id;
 return jsonb_build_object('code',r.code,'token',tok,'host',r.host=tok,'phase',r.phase,'turn',r.turn,'rounds',r.rounds,'difficulty',r.difficulty,'deadline',r.deadline,'revision',r.revision,
 'power',r.power,'oxygen',r.oxygen,'hull',r.hull,'fuel',r.fuel,'parts',r.parts,'shield',r.shield,'crew',r.crew,'distance',r.distance,'distanceGoal',r.distance_goal,'beacons',r.beacons,'beaconGoal',r.beacon_goal,
 'hazard',r.hazard,'mitigated',r.mitigated,'signals',r.signals,'clues',clues,'tasks',tasks,'logs',r.logs,'players',playersj,'stations',stationsj,'me',jsonb_build_object('id',me.id,'slot',me.slot));
end; $$;
revoke all on function public.sos_v1(text,text,uuid,text,int,text,int,jsonb) from public,anon,authenticated;
grant execute on function public.sos_v1(text,text,uuid,text,int,text,int,jsonb) to anon,authenticated;
