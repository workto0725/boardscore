-- Monster Expedition, guest room based cooperative card battle. No effect on board score/SOS tables.
create schema if not exists quest_private;
revoke all on schema quest_private from public,anon,authenticated;
create table if not exists quest_private.rooms(
 code text primary key,host uuid not null,phase text not null default 'lobby',duration int not null,difficulty text not null,
 stage int not null default 0,stages int not null,round int not null default 0,maxround int not null,hp int not null default 0,maxhp int not null default 0,
 target uuid, deadline timestamptz,revision bigint not null default 0,created_at timestamptz not null default now(),
 offers jsonb not null default '[]',logs jsonb not null default '[]'
);
create table if not exists quest_private.players(
 code text references quest_private.rooms(code) on delete cascade,id uuid default gen_random_uuid(),token uuid not null,name text not null,
 slot int not null check(slot between 1 and 9),role text not null,hp int not null default 10,maxhp int not null default 10,
 weapon int not null default 0,armor int not null default 0,charm int not null default 0,hand jsonb not null default '[]',
 plan jsonb not null default '[]',ready boolean not null default false,traded boolean not null default false,loot text,
 primary key(code,id),unique(code,token),unique(code,slot),unique(code,role)
);
alter table quest_private.rooms enable row level security;
alter table quest_private.players enable row level security;
revoke all on all tables in schema quest_private from public,anon,authenticated;
create or replace function quest_private.cards() returns jsonb language sql immutable set search_path='' as $$
select '{
"strike":["⚔️","참격",1,"attack",3,"공격 3",""],
"heavy":["🪓","강타",2,"attack",7,"공격 7",""],
"pierce":["🏹","관통탄",1,"pierce",2,"방어력 무시 공격 2",""],
"guard":["🛡️","방패",1,"shield",3,"선택한 영웅 방어 3",""],
"heal":["🌿","약초",1,"heal",3,"선택한 영웅 회복 3 · 부활 가능",""],
"mark":["🎯","약점 표시",1,"mark",1,"이번 전투 모든 공격 카드 피해 +1 (최대 +3)",""],
"break":["🔨","균열",1,"break",1,"이번 전투 몬스터 방어력 -1",""],
"frost":["❄️","서리",1,"freeze",1,"이번 몬스터 공격 피해 -1",""],
"warcry":["🔥","전장의 함성",1,"mark",2,"모든 공격 카드 피해 +2 (최대 +3)","warrior"],
"cleave":["⚔️","회전 베기",2,"attack",9,"공격 9","warrior"],
"fortress":["🛡️","철벽 수호",2,"shield",7,"선택한 영웅 방어 7","guardian"],
"aegis":["✨","수호의 결계",1,"ward",1,"전원 방어 +1","guardian"],
"sniper":["🏹","저격",2,"pierce",6,"방어력 무시 공격 6","archer"],
"weakspot":["🎯","급소 포착",1,"mark",2,"모든 공격 카드 피해 +2 (최대 +3)","archer"],
"fireball":["🔥","화염구",2,"attack",8,"공격 8","mage"],
"blizzard":["🧊","눈보라",2,"freeze",3,"몬스터 공격 피해 -3","mage"],
"blessing":["💖","치유의 빛",2,"heal",7,"선택한 영웅 회복 7 · 부활 가능","healer"],
"prayer":["🌟","회복 기도",2,"groupheal",2,"전원 회복 2 · 부활 가능","healer"],
"ambush":["🗡️","그림자 습격",1,"burst",3,"공격 3 · 약점 표시와 연계하면 +2","assassin"],
"venom":["🐍","독침",2,"pierce",6,"방어력 무시 공격 6","assassin"],
"potion":["🧪","회복 물약",1,"heal",4,"선택한 영웅 회복 4","alchemist"],
"acid":["🧪","부식 폭탄",1,"break",2,"이번 전투 몬스터 방어력 -2","alchemist"],
"anthem":["🎵","전투 찬가",1,"mark",2,"모든 공격 카드 피해 +2 (최대 +3)","bard"],
"song":["🎶","보호의 노래",2,"ward",2,"전원 방어 +2","bard"],
"spirit":["🐺","정령의 발톱",2,"burst",6,"공격 6 · 약점 표시와 연계하면 +2","summoner"],
"sprite":["🦋","요정의 가호",1,"heal",4,"선택한 영웅 회복 4","summoner"]
}'::jsonb;
$$;
create or replace function quest_private.refill(h jsonb, role text) returns jsonb language plpgsql volatile set search_path='' as $$
declare k text;
begin
 while jsonb_array_length(h)<5 loop
  if random()<0.42 then select key into k from jsonb_each(quest_private.cards()) where value->>6=role order by random() limit 1;
  else select key into k from jsonb_each(quest_private.cards()) where value->>6='' order by random() limit 1;end if;
  h:=h||jsonb_build_array(jsonb_build_object('id',gen_random_uuid()::text,'card',k));
 end loop;
 return h;
end;$$;
create or replace function quest_private.monster(stage int,stages int,round int,n int,difficulty text) returns jsonb language plpgsql immutable set search_path='' as $$
declare k int; mode text; armor int; dmg int; hp int; m text; ico text;
begin
 k:=case when stage=stages then 5 else stage end;
 case k
 when 1 then m:='바위 골렘';ico:='🗿';armor:=2;dmg:=4;
 when 2 then m:='가시 슬라임';ico:='🟢';armor:=0;dmg:=3;
 when 3 then m:='서리 와이번';ico:='🐉';armor:=1;dmg:=4;
 when 4 then m:='그림자 망령';ico:='👻';armor:=1;dmg:=4;
 else m:='황혼의 화룡';ico:='🔥';armor:=2;dmg:=5;
 end case;
 mode:=case when n>1 and mod(round+k,3)=0 then 'all' else 'target' end;
 if mode='all' then dmg:=greatest(2,dmg-2);end if;
 dmg:=greatest(1,dmg+case difficulty when 'easy' then -1 when 'hard' then 1 else 0 end);
 hp:=greatest(8,n*(case when k=5 then 12 when k=1 then 9 else 10 end)+case difficulty when 'easy' then -n*2 when 'hard' then n*3 else 0 end);
 return jsonb_build_object('name',m,'icon',ico,'armor',armor,'damage',dmg,'mode',mode,'maxhp',hp,'regen',case when k=2 then greatest(1,n/2) else 0 end);
end;$$;
revoke all on all functions in schema quest_private from public,anon,authenticated;
create or replace function public.quest_v1(p_op text,p_code text default null,p_token uuid default null,p_name text default null,p_duration int default 20,p_difficulty text default 'normal',p_round int default null,p_data jsonb default '{}')
returns jsonb language plpgsql security definer set search_path='' as $$
declare r quest_private.rooms%rowtype; me quest_private.players%rowtype; x quest_private.players%rowtype; y quest_private.players%rowtype;
 tok uuid; n int; sl int; roles text[]:=array['warrior','guardian','archer','mage','healer','assassin','alchemist','bard','summoner']; roleval text;
 catalog jsonb:=quest_private.cards(); mons jsonb; planv jsonb; a jsonb; b jsonb; cv jsonb; cardv text; idv text; targetv uuid; energy int;
 offer jsonb; offerid text; cid text; cid2 text; changed boolean:=false; note text; readycount int; alive int;
 dmg int; mark int; br int; frost_total int; effective_armor int; amount int; total int; shieldmap jsonb; keyv text; typ text; sec int; resolve boolean:=false; lootdone boolean:=false;
 logs jsonb; playersj jsonb; myoffers jsonb;
begin
 if p_op is null or p_op not in ('create','join','state','start','leave','role','plan','ready','unready','offer','accept','cancel','loot') then raise exception 'invalid operation';end if;
 if p_op in ('create','join') and length(btrim(coalesce(p_name,''))) not between 1 and 24 then raise exception 'name required';end if;
 if p_op='create' then
  if p_duration is null or p_duration not in (20,40,60) or p_difficulty is null or p_difficulty not in ('easy','normal','hard') then raise exception 'invalid options';end if;
  tok:=gen_random_uuid();
  insert into quest_private.rooms(code,host,duration,difficulty,stages,maxround)
  values('Q1'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)),tok,p_duration,p_difficulty,case p_duration when 20 then 3 when 40 then 4 else 5 end,case p_duration when 20 then 10 when 40 then 16 else 20 end) returning * into r;
  insert into quest_private.players(code,token,name,slot,role) values(r.code,tok,btrim(p_name),1,roles[1]);changed:=true;
 else
  select * into r from quest_private.rooms where code=upper(btrim(p_code)) and created_at>now()-interval '2 days' for update;
  if not found then raise exception 'room not found or expired';end if;
  if p_op='join' then
   if r.phase<>'lobby' then raise exception 'game already started';end if;
   select count(*) into n from quest_private.players where code=r.code;
   if n>=9 then raise exception 'room full';end if;
   select min(k) into sl from generate_series(1,9) k where not exists(select 1 from quest_private.players where code=r.code and slot=k);
   select rr into roleval from unnest(roles) with ordinality t(rr,ord) where not exists(select 1 from quest_private.players where code=r.code and role=rr) order by ord limit 1;
   tok:=gen_random_uuid();insert into quest_private.players(code,token,name,slot,role) values(r.code,tok,btrim(p_name),sl,roleval);changed:=true;
  else tok:=p_token;end if;
 end if;
 select * into me from quest_private.players where code=r.code and token=tok;
 if not found then raise exception 'invalid player session';end if;
 select count(*) into n from quest_private.players where code=r.code;
 sec:=case r.duration when 20 then 120 when 40 then 145 else 175 end;
 if p_op='leave' then
  if r.phase<>'lobby' then raise exception 'game already started';end if;
  delete from quest_private.players where code=r.code and id=me.id;
  if n=1 then delete from quest_private.rooms where code=r.code;
  elsif r.host=tok then update quest_private.rooms set host=(select token from quest_private.players where code=r.code order by slot limit 1),revision=revision+1 where code=r.code;
  else update quest_private.rooms set revision=revision+1 where code=r.code;end if;
  return jsonb_build_object('left',true);
 end if;
 if p_op='role' then
  roleval:=p_data->>'role';
  if r.phase<>'lobby' or roleval is null or not(roleval=any(roles)) or exists(select 1 from quest_private.players where code=r.code and role=roleval and id<>me.id) then raise exception 'role unavailable';end if;
  update quest_private.players set role=roleval where code=r.code and id=me.id;changed:=true;
 end if;
 if p_op='start' then
  if r.phase<>'lobby' or r.host<>tok then raise exception 'host only';end if;
  r.phase:='play';r.stage:=1;r.round:=1;r.deadline:=now()+make_interval(secs=>sec);
  mons:=quest_private.monster(r.stage,r.stages,r.round,n,r.difficulty);r.hp:=(mons->>'maxhp')::int;r.maxhp:=r.hp;
  for x in select * from quest_private.players where code=r.code loop
   planv:=(select jsonb_agg(jsonb_build_object('id',gen_random_uuid()::text,'card',key)) from jsonb_each(catalog) where value->>6=x.role);
   update quest_private.players set maxhp=case x.role when 'guardian' then 13 when 'warrior' then 12 else 10 end,hp=case x.role when 'guardian' then 13 when 'warrior' then 12 else 10 end,hand=quest_private.refill(planv,x.role) where code=r.code and id=x.id;
  end loop;
  select id into r.target from quest_private.players where code=r.code order by slot limit 1;
  note:='원정 시작! 몬스터의 공격 예고를 보고 카드를 조합하세요.';changed:=true;
 elsif p_op in ('plan','ready','unready','offer','accept','cancel','loot') then
  if p_round is distinct from r.round or r.deadline<=now() then raise exception 'round changed';end if;
  if p_op='loot' then
   if r.phase<>'loot' or me.loot is not null then raise exception 'loot unavailable';end if;
   keyv:=p_data->>'type';if keyv is null or keyv not in ('weapon','armor','charm') then raise exception 'loot unavailable';end if;
   update quest_private.players set loot=keyv,weapon=weapon+case keyv when 'weapon' then 1 else 0 end,armor=armor+case keyv when 'armor' then 1 else 0 end,charm=charm+case keyv when 'charm' then 1 else 0 end where code=r.code and id=me.id;changed:=true;
  else
   if r.phase<>'play' or me.hp<=0 then raise exception 'cannot act';end if;
   if p_op='unready' then update quest_private.players set ready=false where code=r.code and id=me.id;changed:=true;
   elsif p_op in ('plan','ready') then
    if me.ready then raise exception 'already ready';end if;
    planv:=p_data->'plan';if planv is null or jsonb_typeof(planv)<>'array' then raise exception 'invalid plan';end if;
    if jsonb_array_length(planv)>3 then raise exception 'energy exceeded';end if;
    energy:=0;
    for a in select value from jsonb_array_elements(planv) loop
     idv:=a->>'id';select value into b from jsonb_array_elements(me.hand) where value->>'id'=idv;
     if not found or (select count(*) from jsonb_array_elements(planv) where value->>'id'=idv)<>1 then raise exception 'invalid card';end if;
     cv:=catalog->(b->>'card');energy:=energy+(cv->>2)::int;typ:=cv->>3;
     if typ in ('shield','heal') then
      if not exists(select 1 from quest_private.players where code=r.code and id::text=a->>'target') then raise exception 'invalid target';end if;
     end if;
    end loop;
    if energy>3 then raise exception 'energy exceeded';end if;
    update quest_private.players set plan=planv,ready=(p_op='ready') where code=r.code and id=me.id;
    -- A pending offer cannot retain a card committed in a plan.
    select coalesce(jsonb_agg(value),'[]') into r.offers from jsonb_array_elements(r.offers) where not(value->>'from'=me.id::text and exists(select 1 from jsonb_array_elements(planv) z where z->>'id'=value->>'cardid'));
    changed:=true;
   elsif p_op='offer' then
    if me.ready or me.traded then raise exception 'trade unavailable';end if;
    select * into y from quest_private.players where code=r.code and id::text=p_data->>'to' and id<>me.id and hp>0 and not ready and not traded;
    if not found then raise exception 'trade unavailable';end if;
    cid:=p_data->>'card';select value into b from jsonb_array_elements(me.hand) where value->>'id'=cid;
    if not found or exists(select 1 from jsonb_array_elements(me.plan) where value->>'id'=cid) then raise exception 'invalid card';end if;
    select coalesce(jsonb_agg(value),'[]') into r.offers from jsonb_array_elements(r.offers) where value->>'from'<>me.id::text;
    r.offers:=r.offers||jsonb_build_array(jsonb_build_object('id',gen_random_uuid()::text,'from',me.id,'to',y.id,'cardid',cid,'card',b->>'card'));changed:=true;
   elsif p_op in ('accept','cancel') then
    offerid:=p_data->>'offer';select value into offer from jsonb_array_elements(r.offers) where value->>'id'=offerid and (value->>'from'=me.id::text or value->>'to'=me.id::text);
    if not found then raise exception 'trade unavailable';end if;
    if p_op='cancel' then select coalesce(jsonb_agg(value),'[]') into r.offers from jsonb_array_elements(r.offers) where value->>'id'<>offerid;changed:=true;
    else
     if offer->>'to'<>me.id::text or me.ready or me.traded then raise exception 'trade unavailable';end if;
     select * into y from quest_private.players where code=r.code and id::text=offer->>'from' and not ready and not traded and hp>0;
     if not found then raise exception 'trade unavailable';end if;
     cid:=offer->>'cardid';cid2:=p_data->>'card';
     select value into a from jsonb_array_elements(y.hand) where value->>'id'=cid;
     select value into b from jsonb_array_elements(me.hand) where value->>'id'=cid2;
     if a is null or b is null or exists(select 1 from jsonb_array_elements(y.plan) where value->>'id'=cid) or exists(select 1 from jsonb_array_elements(me.plan) where value->>'id'=cid2) then raise exception 'invalid card';end if;
     update quest_private.players set hand=(select coalesce(jsonb_agg(value),'[]') from jsonb_array_elements(hand) where value->>'id'<>cid)||jsonb_build_array(b),traded=true where code=r.code and id=y.id;
     update quest_private.players set hand=(select coalesce(jsonb_agg(value),'[]') from jsonb_array_elements(hand) where value->>'id'<>cid2)||jsonb_build_array(a),traded=true where code=r.code and id=me.id;
     select coalesce(jsonb_agg(value),'[]') into r.offers from jsonb_array_elements(r.offers) where value->>'from' not in (me.id::text,y.id::text) and value->>'to' not in (me.id::text,y.id::text);
     note:=y.name||' ↔ '||me.name||' 카드 교환 완료';changed:=true;
    end if;
   end if;
  end if;
 end if;
 if note is not null then r.logs:=jsonb_build_array(jsonb_build_object('round',r.round,'text',note))||r.logs;end if;
 if r.phase='play' then
  select count(*) filter(where hp>0),count(*) filter(where hp>0 and ready) into alive,readycount from quest_private.players where code=r.code;
  resolve:=alive>0 and (alive=readycount or r.deadline<=now());
  if resolve then
   mons:=quest_private.monster(r.stage,r.stages,r.round,n,r.difficulty);mark:=0;br:=0;frost_total:=0;total:=0;shieldmap:='{}';
   -- All support modifiers resolve before all attacks, regardless of who confirmed first.
   for x in select * from quest_private.players where code=r.code and hp>0 loop
    for a in select value from jsonb_array_elements(x.plan) loop
     select value into b from jsonb_array_elements(x.hand) where value->>'id'=a->>'id';
     cv:=catalog->(b->>'card');typ:=cv->>3;amount:=(cv->>4)::int;
     case typ when 'mark' then mark:=least(3,mark+amount);when 'break' then br:=br+amount;when 'freeze' then frost_total:=frost_total+amount;
      when 'shield' then keyv:=a->>'target';shieldmap:=shieldmap||jsonb_build_object(keyv,coalesce((shieldmap->>keyv)::int,0)+amount+x.charm);
      when 'ward' then for y in select * from quest_private.players where code=r.code loop keyv:=y.id::text;shieldmap:=shieldmap||jsonb_build_object(keyv,coalesce((shieldmap->>keyv)::int,0)+amount+x.charm);end loop;
      when 'heal' then update quest_private.players set hp=least(maxhp,hp+amount+x.charm) where code=r.code and id::text=a->>'target';
      when 'groupheal' then update quest_private.players set hp=least(maxhp,hp+amount+x.charm) where code=r.code;
      else null;end case;
    end loop;
   end loop;
   effective_armor:=greatest(0,(mons->>'armor')::int-br);
   for x in select * from quest_private.players where code=r.code loop
    for a in select value from jsonb_array_elements(x.plan) loop
     select value into b from jsonb_array_elements(x.hand) where value->>'id'=a->>'id';cv:=catalog->(b->>'card');typ:=cv->>3;
     if typ in ('attack','pierce','burst') then
      amount:=greatest(0,(cv->>4)::int+x.weapon+mark+case when typ='burst' and mark>0 then 2 else 0 end-case when typ='pierce' then 0 else effective_armor end);total:=total+amount;
     end if;
    end loop;
    update quest_private.players set hand=(select coalesce(jsonb_agg(value),'[]') from jsonb_array_elements(x.hand) where not exists(select 1 from jsonb_array_elements(x.plan) z where z->>'id'=value->>'id')),plan='[]',ready=false,traded=false,loot=null where code=r.code and id=x.id;
   end loop;
   r.hp:=greatest(0,r.hp-total);
   note:='연계 공격 피해 '||total||' · 약점 +'||mark||' · 방어 파괴 '||br||' · 냉기 '||frost_total;
   r.logs:=jsonb_build_array(jsonb_build_object('round',r.round,'text',note))||r.logs;
   if r.hp=0 then
    r.logs:=jsonb_build_array(jsonb_build_object('round',r.round,'text',(mons->>'name')||' 격파!'))||r.logs;
    if r.stage=r.stages then r.phase:='win';
    else r.phase:='loot';r.deadline:=now()+interval '45 seconds';end if;
   else
    for x in select * from quest_private.players where code=r.code and hp>0 loop
     if mons->>'mode'='all' or x.id=r.target then
      dmg:=greatest(0,(mons->>'damage')::int-frost_total-x.armor-coalesce((shieldmap->>x.id::text)::int,0));
      update quest_private.players set hp=greatest(0,hp-dmg) where code=r.code and id=x.id;
      if dmg>0 then r.logs:=jsonb_build_array(jsonb_build_object('round',r.round,'text',x.name||' 피해 '||dmg))||r.logs;end if;
     end if;
    end loop;
    r.hp:=least(r.maxhp,r.hp+(mons->>'regen')::int);
    if not exists(select 1 from quest_private.players where code=r.code and hp>0) or r.round>=r.maxround then r.phase:='lose';
    else r.round:=r.round+1;r.deadline:=now()+make_interval(secs=>sec);
     select id into r.target from quest_private.players where code=r.code and hp>0 order by mod(slot+r.round,9),slot limit 1;
     update quest_private.players set hand=quest_private.refill(hand,role) where code=r.code;
    end if;
   end if;
   r.offers:='[]';changed:=true;
  end if;
 end if;
 if r.phase='loot' then
  lootdone:=not exists(select 1 from quest_private.players where code=r.code and loot is null) or r.deadline<=now();
  if lootdone then
   if r.round>=r.maxround then r.phase:='lose';
   else
    update quest_private.players set weapon=weapon+case when loot is null then 1 else 0 end,loot=null,hp=least(maxhp,greatest(3,hp)+2),hand=quest_private.refill(hand,role),ready=false,plan='[]',traded=false where code=r.code;
    r.stage:=r.stage+1;r.round:=r.round+1;r.phase:='play';r.deadline:=now()+make_interval(secs=>sec);
    mons:=quest_private.monster(r.stage,r.stages,r.round,n,r.difficulty);r.hp:=(mons->>'maxhp')::int;r.maxhp:=r.hp;
    select id into r.target from quest_private.players where code=r.code and hp>0 order by mod(slot+r.round,9),slot limit 1;
    r.logs:=jsonb_build_array(jsonb_build_object('round',r.round,'text','새 몬스터 등장: '||(mons->>'name')||' · 전원 체력 일부 회복'))||r.logs;
   end if;
   changed:=true;
  end if;
 end if;
 if changed then
  select coalesce(jsonb_agg(value order by ordinality),'[]') into r.logs from jsonb_array_elements(r.logs) with ordinality where ordinality<=30;
  update quest_private.rooms set phase=r.phase,stage=r.stage,round=r.round,hp=r.hp,maxhp=r.maxhp,target=r.target,deadline=r.deadline,offers=r.offers,logs=r.logs,revision=revision+1 where code=r.code returning * into r;
 end if;
 select * into me from quest_private.players where code=r.code and token=tok;
 select jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'slot',p.slot,'role',p.role,'hp',p.hp,'maxhp',p.maxhp,'weapon',p.weapon,'armor',p.armor,'charm',p.charm,'ready',p.ready,'handCount',jsonb_array_length(p.hand),'loot',p.loot,'plan',(select coalesce(jsonb_agg(jsonb_build_object('card',h.value->>'card','target',z.value->>'target')),'[]') from jsonb_array_elements(p.plan) z join jsonb_array_elements(p.hand) h on h.value->>'id'=z.value->>'id')) order by p.slot) into playersj from quest_private.players p where p.code=r.code;
 select coalesce(jsonb_agg(value),'[]') into myoffers from jsonb_array_elements(r.offers) where value->>'from'=me.id::text or value->>'to'=me.id::text;
 mons:=quest_private.monster(greatest(1,r.stage),r.stages,greatest(1,r.round),n,r.difficulty);
 return jsonb_build_object('code',r.code,'token',tok,'host',r.host=tok,'phase',r.phase,'stage',r.stage,'stages',r.stages,'round',r.round,'maxround',r.maxround,'hp',r.hp,'maxhp',r.maxhp,'monster',mons,'target',r.target,'deadline',r.deadline,'revision',r.revision,'players',playersj,'me',jsonb_build_object('id',me.id,'role',me.role,'hp',me.hp,'hand',me.hand,'plan',me.plan,'ready',me.ready,'traded',me.traded,'loot',me.loot),'offers',myoffers,'logs',r.logs,'cards',catalog);
end;$$;
revoke all on function public.quest_v1(text,text,uuid,text,integer,text,integer,jsonb) from public;
grant execute on function public.quest_v1(text,text,uuid,text,integer,text,integer,jsonb) to anon,authenticated;
