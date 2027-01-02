-- Forbidden Word Survival; independent guest rooms, no microphone or speech data.
create schema if not exists taboo_private;
revoke all on schema taboo_private from public,anon,authenticated;
create table if not exists taboo_private.rooms(
 code text primary key,host uuid not null,phase text not null default 'lobby',rounds int not null,minutes int not null,
 turn int not null default 0,deadline timestamptz,revision bigint not null default 0,created_at timestamptz not null default now(),
 practice boolean not null default false,topic text,used_words text[] not null default '{}',pending jsonb,report_deadline timestamptz,
 history jsonb not null default '[]',events jsonb not null default '[]'
);
create table if not exists taboo_private.players(
 code text references taboo_private.rooms(code) on delete cascade,id uuid default gen_random_uuid(),token uuid not null,
 name text not null,slot int not null check(slot between 1 and 9),bot boolean not null default false,
 word text,alive boolean not null default true,score int not null default 0,
 primary key(code,id),unique(code,token),unique(code,slot)
);
alter table taboo_private.rooms enable row level security;
alter table taboo_private.players enable row level security;
revoke all on all tables in schema taboo_private from public,anon,authenticated;
create or replace function taboo_private.words() returns text[] language sql immutable set search_path='' as $$
select array['진짜','근데','아니','그냥','왜','맞아','그래','완전','대박','좋아','몰라','그렇지','어떻게','엄청','정말','사실','그러니까','잠깐','뭔데','있잖아','아마','혹시','그러면','아무튼','그래서','당연히','솔직히','결국','어쨌든','괜찮아','그러게','맞지','그럼','어디','뭐야','그거','이거','아까','오늘','어제','내일','요즘','친구','시간','생각','사람','이야기','재미','게임','사진','휴대폰','친구들','먹다','맛있어','배고파','웃겨','피곤해','좋겠다','싫어','알겠어','모르겠어','기억','처음','마지막','기분','여행','카페','음식','커피','운동','학교','집','가족','일단','그리고','또는','하지만','언제','누구','얼마','어떤','조금','많이','너무','계속','다시','지금','빨리','천천히','한번','같이','혼자','아직','벌써','항상','가끔','갑자기','보통','절대','무조건','분명히','바로','직접','특히','예를 들어','제가','우리','나중에','기다려','어려워','쉽다','이해','행복','걱정','약속','선물','음악','노래','영화','일요일','주말','기념일','계획','준비','느낌','웃음'];
$$;
revoke all on all functions in schema taboo_private from public,anon,authenticated;
create or replace function public.taboo_v1(p_op text,p_code text default null,p_token uuid default null,p_name text default null,p_rounds int default 5,p_minutes int default 5,p_turn int default null,p_data jsonb default '{}')
returns jsonb language plpgsql security definer set search_path='' as $$
declare r taboo_private.rooms%rowtype; me taboo_private.players%rowtype; x taboo_private.players%rowtype; targetp taboo_private.players%rowtype;
 tok uuid; n int; sl int; i int; pool text[]; w text; targetid uuid; reporterid uuid; p_id text; eventtext text;
 newround boolean:=false; changed boolean:=false; finishround boolean:=false; confirmed boolean:=false;
 topics text[]:=array['요즘 제일 재미있었던 일','친구들과 꼭 가 보고 싶은 여행지','인생에서 가장 맛있었던 음식','어릴 때 있었던 웃긴 기억','쉬는 날 꼭 하는 일','갑자기 100만원이 생기면?','가장 좋아하는 영화나 드라마','하루 동안 초능력을 얻는다면?','친구에게 추천하고 싶은 장소','최근 있었던 황당한 사건','새로운 취미를 하나 고른다면?','가장 기억에 남는 생일','나만 알고 싶은 맛집','단체 여행에서 생길 법한 일','내가 생각하는 완벽한 주말','다음 모임에 하고 싶은 일'];
 playersj jsonb; winners jsonb; scoresj jsonb;
begin
 if p_op is null or p_op not in ('create','join','state','start','leave','report','confirm','dispute','cancel','next') then raise exception 'invalid operation';end if;
 if p_op in ('create','join') and length(btrim(coalesce(p_name,''))) not between 1 and 20 then raise exception 'name required';end if;
 if p_op='create' then
  if p_rounds is null or p_rounds not in (3,5,7) or p_minutes is null or p_minutes not in (3,5,8) then raise exception 'invalid options';end if;
  tok:=gen_random_uuid();insert into taboo_private.rooms(code,host,rounds,minutes) values('F1'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)),tok,p_rounds,p_minutes) returning * into r;
  insert into taboo_private.players(code,token,name,slot) values(r.code,tok,btrim(p_name),1);changed:=true;
 else
  select * into r from taboo_private.rooms where code=upper(btrim(p_code)) and created_at>now()-interval '2 days' for update;
  if not found then raise exception 'room not found or expired';end if;
  if p_op='join' then
   if r.phase<>'lobby' then raise exception 'game already started';end if;
   select count(*) into n from taboo_private.players where code=r.code;if n>=9 then raise exception 'room full';end if;
   select min(k) into sl from generate_series(1,9) k where not exists(select 1 from taboo_private.players where code=r.code and slot=k);
   tok:=gen_random_uuid();insert into taboo_private.players(code,token,name,slot) values(r.code,tok,btrim(p_name),sl);changed:=true;
  else tok:=p_token;end if;
 end if;
 select * into me from taboo_private.players where code=r.code and token=tok and not bot;if not found then raise exception 'invalid player session';end if;
 select count(*) into n from taboo_private.players where code=r.code;
 if p_op='leave' then
  if r.phase<>'lobby' then raise exception 'game already started';end if;
  delete from taboo_private.players where code=r.code and id=me.id;
  if n=1 then delete from taboo_private.rooms where code=r.code;
  else update taboo_private.rooms set revision=revision+1,host=case when host=tok then (select token from taboo_private.players where code=r.code order by slot limit 1) else host end where code=r.code;end if;
  return jsonb_build_object('left',true);
 end if;
 if p_op='start' then
  if r.phase<>'lobby' or r.host<>tok then raise exception 'host only';end if;
  if n=1 then
   if coalesce(p_data->>'practice','false')<>'true' then raise exception 'need players';end if;
   for i in 2..4 loop insert into taboo_private.players(code,token,name,slot,bot) values(r.code,gen_random_uuid(),(array['연습 친구 A','연습 친구 B','연습 친구 C'])[i-1],i,true);end loop;
   n:=4;r.practice:=true;
  end if;
  r.turn:=1;newround:=true;
 elsif p_op='next' then
  if r.phase<>'reveal' or p_turn is distinct from r.turn then raise exception 'round changed';end if;
  if r.host<>tok and now()<r.deadline then raise exception 'host only';end if;
  if r.turn>=r.rounds then r.phase:='finished';changed:=true;else r.turn:=r.turn+1;newround:=true;end if;
 elsif p_op in ('report','confirm','dispute','cancel') then
  if r.phase<>'play' or p_turn is distinct from r.turn or r.deadline<=now() then raise exception 'round changed';end if;
  if r.pending is not null and r.report_deadline<=now() then r.pending:=null;r.report_deadline:=null;changed:=true;end if;
  if p_op='report' then
   if r.pending is not null then raise exception 'pending report';end if;
   select * into targetp from taboo_private.players where code=r.code and id::text=p_data->>'target' and id<>me.id and alive;
   if not found then raise exception 'invalid target';end if;
   r.pending:=jsonb_build_object('id',gen_random_uuid(),'target',targetp.id,'reporter',me.id,'disputed',false);r.report_deadline:=now()+interval '30 seconds';changed:=true;
   if r.practice and targetp.bot then confirmed:=true;end if;
  else
   if r.pending is null or p_data->>'id' is distinct from r.pending->>'id' then raise exception 'report expired';end if;
   targetid:=(r.pending->>'target')::uuid;reporterid:=(r.pending->>'reporter')::uuid;
   if p_op='confirm' then
    if me.id=reporterid then raise exception 'need witness';end if;
    confirmed:=true;
   elsif p_op='dispute' then
    if me.id<>targetid then raise exception 'invalid action';end if;
    r.pending:=r.pending||jsonb_build_object('disputed',true);changed:=true;
   else
    if me.id<>reporterid and r.host<>tok then raise exception 'invalid action';end if;
    r.pending:=null;r.report_deadline:=null;changed:=true;
   end if;
  end if;
 end if;
 if newround then
  select array_agg(z order by random()) into pool from (select distinct v z from unnest(taboo_private.words()) v where not(v=any(r.used_words))) u;
  if coalesce(cardinality(pool),0)<n then raise exception 'word bank exhausted';end if;
  i:=1;
  for x in select * from taboo_private.players where code=r.code order by slot loop
   w:=pool[i];i:=i+1;r.used_words:=array_append(r.used_words,w);
   update taboo_private.players set word=w,alive=true where code=r.code and id=x.id;
  end loop;
  r.phase:='play';r.deadline:=now()+make_interval(mins=>r.minutes);r.pending:=null;r.report_deadline:=null;r.events:='[]';r.topic:=topics[1+floor(random()*cardinality(topics))::int];changed:=true;
 end if;
 if confirmed then
  targetid:=(r.pending->>'target')::uuid;
  update taboo_private.players set alive=false where code=r.code and id=targetid and alive returning * into targetp;
  if not found then raise exception 'invalid target';end if;
  r.events:=r.events||jsonb_build_array(jsonb_build_object('name',targetp.name,'word',targetp.word,'target',targetp.id));
  r.pending:=null;r.report_deadline:=null;changed:=true;
 end if;
 if r.phase='play' then
  if r.pending is not null and r.report_deadline<=now() then r.pending:=null;r.report_deadline:=null;changed:=true;end if;
  select count(*)<=1 into finishround from taboo_private.players where code=r.code and alive;
  if finishround or r.deadline<=now() then
   select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name)),'[]') into winners from taboo_private.players where code=r.code and alive;
   update taboo_private.players set score=score+1 where code=r.code and alive;
   r.history:=r.history||jsonb_build_array(jsonb_build_object('turn',r.turn,'winners',winners));
   r.phase:='reveal';r.deadline:=now()+interval '15 seconds';r.pending:=null;r.report_deadline:=null;changed:=true;
  end if;
 end if;
 if changed then
  update taboo_private.rooms set phase=r.phase,turn=r.turn,deadline=r.deadline,practice=r.practice,topic=r.topic,used_words=r.used_words,pending=r.pending,report_deadline=r.report_deadline,history=r.history,events=r.events,revision=revision+1 where code=r.code returning * into r;
 end if;
 select * into me from taboo_private.players where code=r.code and token=tok;
 select jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'slot',p.slot,'bot',p.bot,'alive',p.alive,'score',p.score,'word',case when r.phase in ('reveal','finished') or p.id<>me.id or not p.alive then p.word else null end) order by p.slot) into playersj from taboo_private.players p where p.code=r.code;
 return jsonb_build_object('code',r.code,'token',tok,'host',r.host=tok,'phase',r.phase,'rounds',r.rounds,'minutes',r.minutes,'turn',r.turn,'deadline',r.deadline,'revision',r.revision,'practice',r.practice,'topic',r.topic,'pending',r.pending,'reportDeadline',r.report_deadline,'history',r.history,'events',r.events,'players',playersj,'me',jsonb_build_object('id',me.id,'alive',me.alive,'word',case when r.phase in ('reveal','finished') or not me.alive then me.word else null end,'score',me.score));
end;$$;
revoke all on function public.taboo_v1(text,text,uuid,text,int,int,int,jsonb) from public;
grant execute on function public.taboo_v1(text,text,uuid,text,int,int,int,jsonb) to anon,authenticated;
