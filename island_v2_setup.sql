-- Island Escape v2: independent map-based gameplay. No v1 or scoring tables changed.
create schema if not exists island_v2_private;
revoke all on schema island_v2_private from public, anon, authenticated;
create table if not exists island_v2_private.rooms(
 id uuid primary key default gen_random_uuid(), code text unique not null, host uuid not null,
 phase text not null default 'lobby' check(phase in ('lobby','play','finished')),
 rounds int not null check(rounds in (8,12,16)), seconds int not null, day int not null default 0,
 deadline timestamptz, ship int not null default 0, target int not null default 0,
 camp int not null default 0, event text not null default 'calm', logs jsonb not null default '[]',
 created_at timestamptz not null default now(), revision bigint not null default 0
);
create table if not exists island_v2_private.tiles(
 room uuid references island_v2_private.rooms(id) on delete cascade, pos int check(pos between 0 and 24),
 terrain text not null, seen boolean not null default false, claimed_day int not null default 0,
 primary key(room,pos)
);
create table if not exists island_v2_private.players(
 room uuid references island_v2_private.rooms(id) on delete cascade, id uuid default gen_random_uuid(), token uuid not null,
 name text not null check(char_length(name) between 1 and 24), slot int not null check(slot between 1 and 9), bot boolean not null default false,
 pos int not null default 22 check(pos between 0 and 24), ap int not null default 3 check(ap between 0 and 3),
 wood int not null default 1 check(wood>=0), food int not null default 3 check(food>=0), rope int not null default 1 check(rope>=0), stone int not null default 0 check(stone>=0),
 gear int not null default 0 check(gear between 0 and 2), score int not null default 0 check(score>=0),
 builds int not null default 0, explored int not null default 0, helped int not null default 0,
 done boolean not null default false, encounter text,
 primary key(room,id),unique(room,token),unique(room,slot)
);
create table if not exists island_v2_private.offers(
 room uuid references island_v2_private.rooms(id) on delete cascade, id uuid default gen_random_uuid(),
 sender uuid not null, recipient uuid not null, give_kind text not null, give_qty int not null check(give_qty between 1 and 3),
 want_kind text not null,want_qty int not null check(want_qty between 1 and 3),
 primary key(room,id),unique(room,sender)
);
alter table island_v2_private.players add column if not exists goal text not null default ((array['build','help','explore'])[1+floor(random()*3)::int]) check(goal in ('build','help','explore'));
alter table island_v2_private.rooms enable row level security;
alter table island_v2_private.players enable row level security;
alter table island_v2_private.tiles enable row level security;
alter table island_v2_private.offers enable row level security;
revoke all on all tables in schema island_v2_private from anon,authenticated,public;

-- Helpers are not exposed as API endpoints.
create or replace function island_v2_private.reveal(p_room uuid,p_pos int) returns void language sql set search_path='' as $$
 update island_v2_private.tiles set seen=true where room=p_room and abs(pos/5-p_pos/5)+abs(pos%5-p_pos%5)<=1;
$$;
revoke all on function island_v2_private.reveal(uuid,int) from public,anon,authenticated;

-- Anonymous guest rooms use unguessable per-player tokens. All mutations are server-authoritative.
create or replace function public.island_v2(p_op text,p_code text default null,p_token uuid default null,p_name text default null,p_rounds int default 8,p_day int default null,p_data jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 r island_v2_private.rooms%rowtype; me island_v2_private.players%rowtype; pl island_v2_private.players%rowtype;
 targetp island_v2_private.players%rowtype; t island_v2_private.tiles%rowtype; offer island_v2_private.offers%rowtype;
 tok uuid; n int; s int; d int; x int; i int; j int; need int; gain int; sc int; dest int; goal int;
 namev text; a text; terrainv text; note text; ev text; g text; w text; q int; wq int; resource_kinds text[]:=array['wood','food','rope','stone'];
 layout text[]:=array['forest','ruins','mountain','cave','forest','coast','forest','lake','mountain','coast','coast','ruins','jungle','forest','cave','coast','forest','lake','jungle','coast','coast','mountain','camp','forest','coast'];
 playersj jsonb; tilesj jsonb; offersj jsonb; senderrow island_v2_private.players%rowtype;
begin
 if p_op is null or p_op not in ('create','join','state','start','leave','move','gather','craft','build','camp','explore','resolve','end','offer','accept','decline','cancel') then raise exception 'invalid operation';end if;
 if p_op in ('create','join') then
  namev:=left(btrim(coalesce(p_name,'')),24);if namev='' then raise exception 'name required'; end if;
 end if;
 if p_op='create' then
  if p_rounds is null or p_rounds not in (8,12,16) then raise exception 'invalid duration'; end if;
  tok:=gen_random_uuid();
  insert into island_v2_private.rooms(code,host,rounds,seconds) values('V2'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)),tok,p_rounds,case p_rounds when 8 then 150 when 12 then 180 else 210 end) returning * into r;
  insert into island_v2_private.players(room,token,name,slot) values(r.id,tok,namev,1);
  -- Vary terrain left/right on each game while preserving camp and traversable map.
  for i in 0..24 loop
    j:=case when get_byte(uuid_send(r.id),0)%2=0 then i else (i/5)*5+4-i%5 end;
    insert into island_v2_private.tiles(room,pos,terrain) values(r.id,i,layout[j+1]);
  end loop;
  perform island_v2_private.reveal(r.id,22);
 else
  select * into r from island_v2_private.rooms where code=upper(btrim(p_code)) and created_at>now()-interval '2 days' for update;
  if not found then raise exception 'room not found or expired';end if;
  if p_op='join' then
   if r.phase<>'lobby' then raise exception 'game already started';end if;
   select count(*) into n from island_v2_private.players where room=r.id;
   if n>=9 then raise exception 'room full';end if;
   select min(k) into s from generate_series(1,9) k where not exists(select 1 from island_v2_private.players p where p.room=r.id and p.slot=k);
   tok:=gen_random_uuid();
   insert into island_v2_private.players(room,token,name,slot) values(r.id,tok,namev,s);
  else tok:=p_token;end if;
 end if;
 select * into me from island_v2_private.players where room=r.id and token=tok and not bot;
 if not found then raise exception 'invalid player session'; end if;
 if p_op='leave' then
  if r.phase='lobby' and r.host<>tok then delete from island_v2_private.players where room=r.id and id=me.id;return jsonb_build_object('left',true);end if;
  raise exception 'cannot leave';
 end if;
 if p_op='start' then
  if r.phase<>'lobby' or r.host<>tok then raise exception 'host only in lobby';end if;
  select count(*) into n from island_v2_private.players where room=r.id;
  if n=1 then
   insert into island_v2_private.players(room,token,name,slot,bot) values(r.id,gen_random_uuid(),'AI 모모',2,true),(r.id,gen_random_uuid(),'AI 코코',3,true);n:=3;
  end if;
  r.phase:='play';r.day:=1;r.target:=n*4;r.deadline:=now()+make_interval(secs=>r.seconds);
 end if;
 -- Reject stale moves without applying them (deadline is resolved below).
 if p_op not in ('create','join','state','start') and r.phase='play' and p_day=r.day and now()<r.deadline then
  if me.done then raise exception 'already finished day';end if;
  if me.encounter is not null and p_op not in ('resolve','end') then raise exception 'resolve encounter first';end if;
  select * into t from island_v2_private.tiles where room=r.id and pos=me.pos;
  note:=null;
  if p_op='move' then
   dest:=(p_data->>'pos')::int;
   if dest is null or dest<0 or dest>24 or abs(dest/5-me.pos/5)+abs(dest%5-me.pos%5)<>1 or me.ap<1 then raise exception 'invalid move';end if;
   me.pos:=dest;me.ap:=me.ap-1;
   perform island_v2_private.reveal(r.id,dest);note:=me.name||' 이동';
  elsif p_op='gather' then
   if me.ap<1 then raise exception 'not enough AP';end if;
   me.ap:=me.ap-1;gain:=1+me.gear;
   case t.terrain
    when 'forest' then me.wood:=me.wood+gain+1+case when me.slot=1 then 1 else 0 end;note:=me.name||' 나무 채집';
    when 'mountain' then me.stone:=me.stone+gain+1;note:=me.name||' 돌 채집';
    when 'coast' then me.rope:=me.rope+gain+1;note:=me.name||' 밧줄 재료 채집';
    when 'lake' then me.food:=me.food+gain+1+case when me.slot=2 then 1 else 0 end;note:=me.name||' 식량 채집';
    when 'jungle' then me.food:=me.food+gain+2+case when me.slot=8 then 1 else 0 end;note:=me.name||' 식량 채집';
    when 'camp' then me.food:=me.food+2+case when me.slot=6 then 1 else 0 end;note:=me.name||' 식량 채집';
    else raise exception 'nothing to gather here';
   end case;
  elsif p_op='craft' then
   if me.ap<1 or me.gear>=2 or me.wood<2 or me.stone<me.gear+1 or (me.gear=1 and me.rope<1) then raise exception 'cannot craft';end if;
   me.ap:=me.ap-1;me.wood:=me.wood-2;me.stone:=me.stone-me.gear-1;if me.gear=1 then me.rope:=me.rope-1;end if;me.gear:=me.gear+1;me.score:=me.score+2;note:=me.name||' 도구 Lv.'||me.gear||' 제작';
  elsif p_op='build' then
   if me.ap<2 or me.pos<>22 or me.wood<2 or me.rope<1 then raise exception 'cannot build';end if;
   if r.ship>=r.target then raise exception 'ship already complete';end if;
   me.ap:=me.ap-2;me.wood:=me.wood-2;me.rope:=me.rope-1;gain:=2+case when me.slot=4 then 1 else 0 end;
   r.ship:=r.ship+gain;me.builds:=me.builds+1;me.score:=me.score+4;note:=me.name||' 구조선 건설 +'||gain;
  elsif p_op='camp' then
   if me.ap<2 or me.pos<>22 or me.wood<2 or me.stone<1 or r.camp>=4 then raise exception 'cannot upgrade camp';end if;
   me.ap:=me.ap-2;me.wood:=me.wood-2;me.stone:=me.stone-1;r.camp:=r.camp+1;me.helped:=me.helped+1;me.score:=me.score+4+case when me.slot=5 then 1 else 0 end;note:=me.name||' 공동 캠프 Lv.'||r.camp||' 건설';
  elsif p_op='explore' then
   if me.ap<2 or t.terrain not in ('cave','ruins') then raise exception 'cannot explore';end if;
   if t.claimed_day=r.day then raise exception 'site explored today';end if;
   me.ap:=me.ap-2;me.explored:=me.explored+1;
   update island_v2_private.tiles set claimed_day=r.day where room=r.id and pos=me.pos;
   select count(*) into n from island_v2_private.players where room=r.id and pos=me.pos and id<>me.id;
   if n>0 then
    me.score:=me.score+2;me.helped:=me.helped+1;
    -- Only one exploration per site/day, so colleagues cannot indefinitely farm a bonus.
    update island_v2_private.players set score=score+1 where room=r.id and pos=me.pos and id<>me.id;
   end if;
   me.encounter:=(array['idol','chest','ravine','spring'])[1+floor(random()*4)::int];note:=me.name||' 탐험 발견!';
  elsif p_op='resolve' then
   if me.encounter is null or coalesce(p_data->>'choice','') not in ('safe','risk') then raise exception 'invalid encounter';end if;
   if p_data->>'choice'='safe' then
    gain:=2+case when me.slot=3 then 1 else 0 end;me.score:=me.score+gain;
    if me.encounter='spring' then me.food:=me.food+2;elsif me.encounter='chest' then me.rope:=me.rope+1;else me.stone:=me.stone+1;end if;
    note:=me.name||' 안전한 탐험 성공 +'||gain||'점';
   elsif random() < (0.55+0.1*me.gear+(case when me.slot=9 then 0.1 else 0 end)) then
    gain:=6+case when me.slot=3 then 1 else 0 end;me.score:=me.score+gain;me.rope:=me.rope+1;me.stone:=me.stone+1;note:=me.name||' 보물 발견! +'||gain||'점';
   else me.food:=greatest(0,me.food-1);me.score:=me.score+1;note:=me.name||' 위험한 탐험, 식량 1 소모';end if;
   me.encounter:=null;
  elsif p_op='offer' then
   if me.ap<1 then raise exception 'not enough AP';end if;
   select * into targetp from island_v2_private.players where room=r.id and id=(p_data->>'to')::uuid and pos=me.pos and id<>me.id and not bot and not done;
   if not found then raise exception 'trade partner unavailable';end if;
   g:=p_data->>'give';w:=p_data->>'want';q:=(p_data->>'qty')::int;wq:=(p_data->>'wantQty')::int;
   if g is null or w is null or q is null or wq is null or not(g=any(resource_kinds)) or not(w=any(resource_kinds)) or g=w or q not between 1 and 3 or wq not between 1 and 3 then raise exception 'invalid trade';end if;
   if (to_jsonb(me)->>g)::int<q then raise exception 'not enough resources';end if;
   insert into island_v2_private.offers(room,sender,recipient,give_kind,give_qty,want_kind,want_qty) values(r.id,me.id,targetp.id,g,q,w,wq)
   on conflict(room,sender) do update set recipient=excluded.recipient,give_kind=excluded.give_kind,give_qty=excluded.give_qty,want_kind=excluded.want_kind,want_qty=excluded.want_qty;
   note:=me.name||' 거래 요청';
  elsif p_op in ('accept','decline','cancel') then
   select * into offer from island_v2_private.offers where room=r.id and id=(p_data->>'id')::uuid;
   if not found or (p_op='cancel' and offer.sender<>me.id) or (p_op<>'cancel' and offer.recipient<>me.id) then raise exception 'invalid trade';end if;
   if p_op='accept' then
    select * into senderrow from island_v2_private.players where room=r.id and id=offer.sender;
    if senderrow.done or senderrow.encounter is not null or senderrow.ap<1 or senderrow.pos<>me.pos or (to_jsonb(senderrow)->>offer.give_kind)::int<offer.give_qty or (to_jsonb(me)->>offer.want_kind)::int<offer.want_qty then raise exception 'trade no longer valid';end if;
    g:=offer.give_kind;w:=offer.want_kind;q:=offer.give_qty;wq:=offer.want_qty;
    update island_v2_private.players set ap=ap-1,wood=wood-case when g='wood' then q else 0 end+case when w='wood' then wq else 0 end, food=food-case when g='food' then q else 0 end+case when w='food' then wq else 0 end,rope=rope-case when g='rope' then q else 0 end+case when w='rope' then wq else 0 end,stone=stone-case when g='stone' then q else 0 end+case when w='stone' then wq else 0 end,helped=helped+1,score=score+1+case when slot=7 then 1 else 0 end where room=r.id and id=senderrow.id;
    me.wood:=me.wood+case when g='wood' then q else 0 end-case when w='wood' then wq else 0 end;
    me.food:=me.food+case when g='food' then q else 0 end-case when w='food' then wq else 0 end;
    me.rope:=me.rope+case when g='rope' then q else 0 end-case when w='rope' then wq else 0 end;
    me.stone:=me.stone+case when g='stone' then q else 0 end-case when w='stone' then wq else 0 end;
    note:=senderrow.name||' ↔ '||me.name||' 거래 완료';
   end if;
   delete from island_v2_private.offers where room=r.id and id=offer.id;
  elsif p_op='end' then
   if me.encounter is not null then raise exception 'resolve encounter first';end if;
   me.done:=true;note:=me.name||' 하루 종료';
  end if;
  update island_v2_private.players set pos=me.pos,ap=me.ap,wood=me.wood,food=me.food,rope=me.rope,stone=me.stone,gear=me.gear,score=me.score,builds=me.builds,explored=me.explored,helped=me.helped,done=me.done,encounter=me.encounter where room=r.id and id=me.id;
  if note is not null then r.logs:=jsonb_build_array(jsonb_build_object('day',r.day,'text',note))||r.logs;end if;
 end if;
 -- Resolve the day atomically after all humans end or the time limit is reached.
 if r.phase='play' and (now()>=r.deadline or not exists(select 1 from island_v2_private.players where room=r.id and not bot and not done)) then
  -- Timed-out explorations get the safe reward, never silently lose the turn.
  update island_v2_private.players set score=score+2,stone=stone+1,encounter=null where room=r.id and not bot and encounter is not null;
  for pl in select * from island_v2_private.players where room=r.id and bot order by slot loop
   for i in 1..3 loop
    if pl.ap=0 then exit;end if;
    select terrain into terrainv from island_v2_private.tiles where room=r.id and pos=pl.pos;
    if pl.food<1 then
     if terrainv in ('lake','jungle','camp') then pl.food:=pl.food+2;pl.ap:=pl.ap-1;continue;end if;goal:=22;
    elsif r.ship<r.target and pl.wood>=2 and pl.rope>=1 then
     if pl.pos=22 and pl.ap>=2 then pl.wood:=pl.wood-2;pl.rope:=pl.rope-1;pl.ap:=pl.ap-2;pl.builds:=pl.builds+1;pl.score:=pl.score+4;r.ship:=r.ship+2;r.logs:=jsonb_build_array(jsonb_build_object('day',r.day,'text',pl.name||' 구조선 건설 +2'))||r.logs;continue;end if;goal:=22;
    elsif pl.wood<2 and r.ship<r.target then
     if terrainv='forest' then pl.wood:=pl.wood+2;pl.ap:=pl.ap-1;continue;end if;
     select pos into goal from island_v2_private.tiles where room=r.id and terrain='forest' order by abs(pos/5-pl.pos/5)+abs(pos%5-pl.pos%5),pos limit 1;
    elsif pl.rope<1 and r.ship<r.target then
     if terrainv='coast' then pl.rope:=pl.rope+2;pl.ap:=pl.ap-1;continue;end if;
     select pos into goal from island_v2_private.tiles where room=r.id and terrain='coast' order by abs(pos/5-pl.pos/5)+abs(pos%5-pl.pos%5),pos limit 1;
    else
     if terrainv in ('cave','ruins') and pl.ap>=2 and not exists(select 1 from island_v2_private.tiles where room=r.id and pos=pl.pos and claimed_day=r.day) then
      pl.ap:=pl.ap-2;pl.explored:=pl.explored+1;pl.score:=pl.score+3;update island_v2_private.tiles set claimed_day=r.day where room=r.id and pos=pl.pos;continue;
     end if;
     select pos into goal from island_v2_private.tiles where room=r.id and terrain in ('cave','ruins') and claimed_day<>r.day order by abs(pos/5-pl.pos/5)+abs(pos%5-pl.pos%5),pos limit 1;
    end if;
    if goal is null or goal=pl.pos then exit;end if;
    if goal/5>pl.pos/5 then pl.pos:=pl.pos+5;elsif goal/5<pl.pos/5 then pl.pos:=pl.pos-5;elsif goal%5>pl.pos%5 then pl.pos:=pl.pos+1;else pl.pos:=pl.pos-1;end if;
    pl.ap:=pl.ap-1;perform island_v2_private.reveal(r.id,pl.pos);
   end loop;
   update island_v2_private.players set pos=pl.pos,ap=pl.ap,wood=pl.wood,food=pl.food,rope=pl.rope,stone=pl.stone,score=pl.score,builds=pl.builds,explored=pl.explored where room=r.id and id=pl.id;
  end loop;
  ev:=(array['calm','storm','crate','rain','festival'])[1+floor(random()*5)::int];r.event:=ev;
  if ev='storm' and r.camp<2 then update island_v2_private.players set wood=greatest(0,wood-1) where room=r.id;
  elsif ev='crate' then update island_v2_private.players set rope=rope+1 where room=r.id;
  elsif ev='rain' then update island_v2_private.players set food=food+1 where room=r.id;
  elsif ev='festival' then update island_v2_private.players set score=score+1 where room=r.id;end if;
  update island_v2_private.players set score=greatest(0,score-case when food=0 then 1 else 0 end),food=greatest(0,food-1),done=false,ap=3 where room=r.id;
  delete from island_v2_private.offers where room=r.id;
  r.logs:=jsonb_build_array(jsonb_build_object('day',r.day,'text',case ev when 'storm' then case when r.camp>=2 then '폭풍! 캠프가 모두를 보호했어요.' else '폭풍! 모두 나무 1개 손실.' end when 'crate' then '표류 상자! 모두 밧줄 +1' when 'rain' then '열매 발견! 모두 식량 +1' when 'festival' then '모닥불 축제! 모두 +1점' else '평온한 밤' end))||r.logs;
  if r.day=r.rounds then r.phase:='finished';r.deadline:=null;
  else r.day:=r.day+1;r.deadline:=now()+make_interval(secs=>r.seconds);end if;
 end if;
 -- Bound log size. Update read-only polls only when day state changes or a mutation was requested.
 if jsonb_array_length(r.logs)>60 then select jsonb_agg(value order by ordinality) into r.logs from jsonb_array_elements(r.logs) with ordinality where ordinality<=60;end if;
 if p_op<>'state' or exists(select 1 from island_v2_private.rooms x where x.id=r.id and (x.day<>r.day or x.phase<>r.phase)) then
  update island_v2_private.rooms set phase=r.phase,day=r.day,deadline=r.deadline,ship=r.ship,target=r.target,camp=r.camp,event=r.event,logs=r.logs,revision=revision+1 where id=r.id returning * into r;
 end if;
 select * into me from island_v2_private.players where room=r.id and token=tok;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'slot',p.slot,'bot',p.bot,'pos',p.pos,'ap',p.ap,'done',p.done,'wood',p.wood,'food',p.food,'rope',p.rope,'stone',p.stone,'gear',p.gear,'builds',p.builds,'explored',p.explored,'helped',p.helped,
 'score',p.score+case when r.phase='finished' then (case when r.ship>=r.target then 10 else 0 end)+(case when (p.goal='build' and p.builds>=2) or (p.goal='help' and p.helped>=2) or (p.goal='explore' and p.explored>=3) then 5 else 0 end) else 0 end) order by p.slot),'[]'::jsonb) into playersj from island_v2_private.players p where p.room=r.id;
 select jsonb_agg(jsonb_build_object('pos',q.pos,'terrain',case when q.seen then q.terrain else 'fog' end,'used',q.claimed_day=r.day and r.day>0) order by q.pos) into tilesj from island_v2_private.tiles q where q.room=r.id;
 select coalesce(jsonb_agg(to_jsonb(o)-'room'),'[]'::jsonb) into offersj from island_v2_private.offers o where o.room=r.id and (o.sender=me.id or o.recipient=me.id);
 return jsonb_build_object('code',r.code,'token',tok,'host',r.host=tok,'phase',r.phase,'day',r.day,'rounds',r.rounds,'deadline',r.deadline,'ship',r.ship,'target',r.target,'camp',r.camp,'events',r.logs,'players',playersj,'tiles',tilesj,'offers',offersj,'revision',r.revision,
 'me',jsonb_build_object('id',me.id,'slot',me.slot,'pos',me.pos,'ap',me.ap,'wood',me.wood,'food',me.food,'rope',me.rope,'stone',me.stone,'gear',me.gear,'score',me.score,'done',me.done,'encounter',me.encounter,'goal',me.goal,'builds',me.builds,'explored',me.explored,'helped',me.helped));
end; $$;
revoke all on function public.island_v2(text,text,uuid,text,int,int,jsonb) from public,anon,authenticated;
grant execute on function public.island_v2(text,text,uuid,text,int,int,jsonb) to anon,authenticated;
