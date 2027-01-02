-- Cooperative SOS v2; isolated from existing scoreboards and SOS v1.
create schema if not exists sos_coop;
revoke all on schema sos_coop from public,anon,authenticated;
create table if not exists sos_coop.rooms(
 code text primary key, host uuid not null, phase text not null default 'lobby',
 rounds int not null, difficulty text not null, turn int not null default 0,
 deadline timestamptz, revision bigint not null default 0, created_at timestamptz not null default now(),
 power int not null default 7, oxygen int not null default 8, hull int not null default 8,
 fuel int not null default 6, parts int not null default 3, crew int not null default 6,
 distance int not null default 0, goal int not null, event int not null default 0,
 done jsonb not null default '{}', votes jsonb not null default '{}', requested boolean not null default false,
 logs jsonb not null default '[]'
);
create table if not exists sos_coop.players(
 code text references sos_coop.rooms(code) on delete cascade, id uuid default gen_random_uuid(),
 token uuid not null, name text not null, slot int not null check(slot between 1 and 9),
 primary key(code,id),unique(code,token),unique(code,slot)
);
alter table sos_coop.rooms enable row level security;
alter table sos_coop.players enable row level security;
revoke all on all tables in schema sos_coop from public,anon,authenticated;
create or replace function public.sos_v2(p_op text,p_code text default null,p_token uuid default null,
 p_name text default null,p_rounds int default 8,p_difficulty text default 'normal',p_turn int default null,p_data jsonb default '{}')
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 r sos_coop.rooms%rowtype; me sos_coop.players%rowtype;
 tok uuid; n int; slotv int; st text; act text; ownerid uuid; note text; route text; cost int;
 playersj jsonb; stationsj jsonb; privatej jsonb:='{}'; changed boolean:=false; advance boolean:=false; timedout boolean:=false;
 keys text[]:=array['science','engine','repair','cargo','life','med','shield','comms','nav'];
 names text[]:=array['과학실','기관실','정비실','물자실','생명유지실','의료실','방어실','통신실','항해실'];
 events text[]:=array['화재','산소 누출','운석 충돌','태양 폭풍','냉각 장치 고장','통신 장애'];
 modules text[]:=array['소화 모듈','밀폐 패널','강화 합금','전력 차단기','냉각 펌프','송수신기'];
 ids uuid[]; i int; best int; score int; label text;
begin
 if p_op is null or p_op not in ('create','join','state','start','leave','action','vote','request') then raise exception 'invalid operation';end if;
 if p_op in ('create','join') and length(btrim(coalesce(p_name,''))) not between 1 and 24 then raise exception 'name required';end if;
 if p_op='create' then
  if p_rounds is null or p_rounds not in (8,12,16) or p_difficulty is null or p_difficulty not in ('easy','normal','hard') then raise exception 'invalid options';end if;
  tok:=gen_random_uuid();
  insert into sos_coop.rooms(code,host,rounds,difficulty,goal,power,oxygen,hull,fuel,parts,crew)
  values('S2'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)),tok,p_rounds,p_difficulty,p_rounds+case p_difficulty when 'easy' then -2 when 'hard' then 2 else 0 end,
   case p_difficulty when 'easy' then 10 else 7 end,9,9,case p_difficulty when 'easy' then 9 else 7 end,4,6) returning * into r;
  insert into sos_coop.players(code,token,name,slot) values(r.code,tok,btrim(p_name),1);changed:=true;
 else
  select * into r from sos_coop.rooms where code=upper(btrim(p_code)) and created_at>now()-interval '2 days' for update;
  if not found then raise exception 'room not found or expired';end if;
  if p_op='join' then
   if r.phase<>'lobby' then raise exception 'game already started';end if;
   select count(*) into n from sos_coop.players where code=r.code;
   if n>=9 then raise exception 'room full';end if;
   select min(k) into slotv from generate_series(1,9) k where not exists(select 1 from sos_coop.players where code=r.code and slot=k);
   tok:=gen_random_uuid();insert into sos_coop.players(code,token,name,slot) values(r.code,tok,btrim(p_name),slotv);changed:=true;
  else tok:=p_token;end if;
 end if;
 select * into me from sos_coop.players where code=r.code and token=tok;
 if not found then raise exception 'invalid player session';end if;
 select array_agg(id order by slot),count(*) into ids,n from sos_coop.players where code=r.code;
 if p_op='leave' then
  if r.phase<>'lobby' then raise exception 'game already started';end if;
  delete from sos_coop.players where code=r.code and id=me.id;
  if n=1 then delete from sos_coop.rooms where code=r.code;
  elsif r.host=tok then update sos_coop.rooms set host=(select token from sos_coop.players where code=r.code order by slot limit 1),revision=revision+1 where code=r.code;
  else update sos_coop.rooms set revision=revision+1 where code=r.code;end if;
  return jsonb_build_object('left',true);
 end if;
 if p_op='start' then
  if r.phase<>'lobby' or r.host<>tok then raise exception 'host only';end if;
  r.phase:='play';r.turn:=1;r.deadline:=now()+make_interval(secs=>case r.rounds when 8 then 150 when 12 then 180 else 210 end);
  r.event:=floor(random()*6)::int;note:='위기 발생! 과학실의 진단을 기다리세요.';changed:=true;
 end if;
 if r.phase='play' and r.deadline<=now() then
  timedout:=true;advance:=true;changed:=true;
 elsif p_op in ('action','vote','request') then
  if r.phase<>'play' or p_turn is distinct from r.turn then raise exception 'round changed';end if;
  if p_op='vote' then
   if not (r.done ? 'comms') then raise exception 'route not ready';end if;
   route:=p_data->>'route';
   if route is null or route not in ('safe','fast','salvage') then raise exception 'invalid route';end if;
   r.votes:=r.votes||jsonb_build_object(me.id::text,route);
   note:=me.name||'님이 항로 투표에 참여했습니다.';changed:=true;
  else
   st:=p_data->>'station';act:=p_data->>'action';i:=array_position(keys,st);
   if i is null or ids[1+mod(i-1,n)]<>me.id then raise exception 'station not assigned';end if;
   if r.done ? st then raise exception 'station already used';end if;
   label:=names[i];
   if p_op='request' then
    if st<>'repair' or not(r.done?'science') or r.requested then raise exception 'dependency not ready';end if;
    r.requested:=true;note:='정비실 → 물자실: '||modules[r.event+1]||' 전달 요청!';changed:=true;
   else
    case st
     when 'science' then
      if act='scan' and r.power>=1 then r.power:=r.power-1;r.parts:=least(8,r.parts+1);note:='정밀 진단 및 부품 회수 (+1).';
      elsif act='report' then note:='긴급 진단 완료.';
      else raise exception 'resource or action unavailable';end if;
      note:=note||' 필요한 부품: '||modules[r.event+1];
     when 'engine' then
      if act='charge' then r.power:=least(12,r.power+3);note:='전력 +3. 정비실 전원 안정.';
      elsif act='boost' and r.fuel>=1 then r.power:=least(12,r.power+5);r.fuel:=r.fuel-1;note:='연료 1 사용, 전력 +5.';
      else raise exception 'resource or action unavailable';end if;
     when 'cargo' then
      if not r.requested then raise exception 'dependency not ready';end if;
      if act='stock' and r.parts>=1 then r.parts:=r.parts-1;note:='창고 부품 1 사용.';
      elsif act='fabricate' and r.power>=2 then r.power:=r.power-2;note:='전력 2로 부품 제작.';
      else raise exception 'resource or action unavailable';end if;
      note:=note||' '||modules[r.event+1]||' 정비실에 전달!';
     when 'repair' then
      if not(r.done?'cargo' and r.done?'engine') then raise exception 'dependency not ready';end if;
      if act='patch' then note:='긴급 수리 완료.';
      elsif act='overhaul' and r.power>=1 then r.power:=r.power-1;r.hull:=least(12,r.hull+2);note:='정밀 수리: 선체 +2.';
      else raise exception 'resource or action unavailable';end if;
      if r.event=1 then r.oxygen:=least(12,r.oxygen+1);elsif r.event in (0,2,4) then r.hull:=least(12,r.hull+1);elsif r.event=3 then r.power:=least(12,r.power+1);else r.fuel:=least(12,r.fuel+1);end if;
      note:=note||' 위기 해결!';
     when 'life' then
      if act='recycle' then r.oxygen:=least(12,r.oxygen+1);note:='산소 +1.';
      elsif act='oxygen' and r.power>=1 then r.power:=r.power-1;r.oxygen:=least(12,r.oxygen+4);note:='전력 1 사용, 산소 +4.';
      else raise exception 'resource or action unavailable';end if;
     when 'med' then
      if not(r.done?'life') then raise exception 'dependency not ready';end if;
      if act='rest' then r.crew:=least(8,r.crew+1);note:='승무원 +1.';
      elsif act='treat' and r.parts>=1 then r.parts:=r.parts-1;r.crew:=least(8,r.crew+3);note:='부품 1 사용, 승무원 +3.';
      else raise exception 'resource or action unavailable';end if;
     when 'shield' then
      if act='guard' and r.power>=1 then r.power:=r.power-1;note:='방어막 작동. 급속 항로 충격 방어.';
      elsif act='save' then note:='방어막 대기: 전력 보존.';
      else raise exception 'resource or action unavailable';end if;
     when 'comms' then
      if act='relay' then note:='항로 후보 공개. 전원 투표 가능.';
      elsif act='supply' and r.power>=1 then r.power:=r.power-1;r.fuel:=least(12,r.fuel+2);note:='외부 보급 신호: 전력 1 사용, 연료 +2. 항로 후보 공개.';
      else raise exception 'resource or action unavailable';end if;
     when 'nav' then
      if (select count(*) from jsonb_object_keys(r.done))<>8 or (select count(*) from jsonb_object_keys(r.votes))<>n then raise exception 'dependency not ready';end if;
      -- Majority/plurality wins. Navigation officer breaks ties only among tied routes.
      route:=act; if route is null or route not in ('safe','fast','salvage') then raise exception 'invalid route';end if;
      select max(c) into best from(select count(*) c from jsonb_each_text(r.votes) group by value) sub;
      select count(*) into score from jsonb_each_text(r.votes) where value=route;
      if score<>best then raise exception 'route vote mismatch';end if;
      if route='safe' and r.fuel>=2 then r.fuel:=r.fuel-2;r.distance:=r.distance+1;note:='안전 항로: 거리 +1.';
      elsif route='fast' and r.fuel>=1 and r.power>=1 then r.fuel:=r.fuel-1;r.power:=r.power-1;r.distance:=r.distance+2;
       if r.done->>'shield'<>'guard' then r.hull:=greatest(0,r.hull-2);end if;note:='급속 항로: 거리 +2.';
      elsif route='salvage' then r.fuel:=least(12,r.fuel+3);r.parts:=least(8,r.parts+2);note:='보급 항로: 연료 +3, 부품 +2.';
      else raise exception 'resource or action unavailable';end if;
      advance:=true;
    end case;
    r.done:=r.done||jsonb_build_object(st,act);note:=label||': '||note;changed:=true;
   end if;
  end if;
 end if;
 if note is not null then r.logs:=jsonb_build_array(jsonb_build_object('turn',r.turn,'text',note))||r.logs;end if;
 if advance then
  if timedout then
   if not(r.done?'repair') then
    cost:=case r.difficulty when 'easy' then 2 when 'hard' then 4 else 3 end;
    case r.event when 1 then r.oxygen:=greatest(0,r.oxygen-cost);when 3 then r.power:=greatest(0,r.power-cost);when 5 then r.fuel:=greatest(0,r.fuel-cost);else r.hull:=greatest(0,r.hull-cost);end case;
   end if;
   r.logs:=jsonb_build_array(jsonb_build_object('turn',r.turn,'text','시간 초과: 미완료 위기 피해 및 이동 실패'))||r.logs;
  end if;
  r.oxygen:=greatest(0,r.oxygen-2);r.power:=greatest(0,r.power-1);r.crew:=greatest(0,r.crew-1);
  if r.hull=0 or r.oxygen=0 or r.crew=0 then r.phase:='lose';
  elsif r.distance>=r.goal then r.phase:='win';
  elsif r.turn>=r.rounds then r.phase:='lose';
  else r.turn:=r.turn+1;r.done:='{}';r.votes:='{}';r.requested:=false;r.event:=mod(r.event+1+floor(random()*5)::int,6);
   r.deadline:=now()+make_interval(secs=>case r.rounds when 8 then 150 when 12 then 180 else 210 end);
  end if;
 end if;
 if changed then
  select coalesce(jsonb_agg(x.value order by x.ordinality),'[]') into r.logs from jsonb_array_elements(r.logs) with ordinality x where x.ordinality<=30;
  update sos_coop.rooms set phase=r.phase,turn=r.turn,deadline=r.deadline,revision=revision+1,power=r.power,oxygen=r.oxygen,hull=r.hull,fuel=r.fuel,parts=r.parts,crew=r.crew,distance=r.distance,event=r.event,done=r.done,votes=r.votes,requested=r.requested,logs=r.logs where code=r.code returning * into r;
 end if;
 select jsonb_agg(jsonb_build_object('id',id,'name',name,'slot',slot) order by slot) into playersj from sos_coop.players where code=r.code;
 select jsonb_agg(jsonb_build_object('key',keys[k],'owner',ids[1+mod(k-1,n)],'used',r.done?keys[k],'action',r.done->>keys[k]) order by k) into stationsj from generate_series(1,9) k;
 if ids[1]=me.id and r.phase='play' then privatej:=jsonb_build_object('event',events[r.event+1],'module',modules[r.event+1]);end if;
 return jsonb_build_object('code',r.code,'token',tok,'host',r.host=tok,'phase',r.phase,'turn',r.turn,'rounds',r.rounds,'difficulty',r.difficulty,'deadline',r.deadline,'revision',r.revision,'power',r.power,'oxygen',r.oxygen,'hull',r.hull,'fuel',r.fuel,'parts',r.parts,'crew',r.crew,'distance',r.distance,'goal',r.goal,'event',case when r.done?'science' then events[r.event+1] else '미확인 이상 신호' end,'module',case when r.done?'science' then modules[r.event+1] else null end,'private',privatej,'requested',r.requested,'done',r.done,'votes',r.votes,'logs',r.logs,'players',playersj,'stations',stationsj,'me',jsonb_build_object('id',me.id,'slot',me.slot));
end; $$;
revoke all on function public.sos_v2(text,text,uuid,text,int,text,int,jsonb) from public;
grant execute on function public.sos_v2(text,text,uuid,text,int,text,int,jsonb) to anon,authenticated;
