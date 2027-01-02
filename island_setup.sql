-- Additive migration for Island Escape. Existing scoreboards and mafia tables are untouched.
create schema if not exists island_private;
revoke all on schema island_private from public, anon, authenticated;
create table if not exists island_private.rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  host uuid not null,
  phase text not null default 'lobby' check (phase in ('lobby','play','finished')),
  rounds int not null check (rounds in (8,12,16)),
  round int not null default 0,
  seconds int not null check(seconds in (150,180,210)),
  deadline timestamptz,
  ship int not null default 0,
  target int not null default 0,
  camp int not null default 0,
  event text not null default 'calm',
  log jsonb not null default '[]',
  created_at timestamptz not null default now()
);
create table if not exists island_private.players (
  room uuid not null references island_private.rooms(id) on delete cascade,
  id uuid not null default gen_random_uuid(),
  token uuid not null,
  name text not null check(char_length(name) between 1 and 24),
  slot int not null check(slot between 1 and 9),
  bot boolean not null default false,
  wood int not null default 2, food int not null default 2, rope int not null default 1,
  score int not null default 0, builds int not null default 0, explores int not null default 0,
  helps int not null default 0, action text,
  primary key(room,id), unique(room,token), unique(room,slot)
);
alter table island_private.rooms enable row level security;
alter table island_private.players enable row level security;
revoke all on all tables in schema island_private from public, anon, authenticated;

-- Guest gameplay deliberately uses an unguessable per-player bearer token instead of account login.
-- Only this narrow API can mutate the private tables; room row locks serialize all moves.
create or replace function public.island_v1(p_op text, p_code text default null, p_token uuid default null,
  p_name text default null, p_rounds int default 8, p_action text default null, p_round int default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r island_private.rooms%rowtype; me island_private.players%rowtype; pl island_private.players%rowtype;
  v_token uuid; n int; s int; a text; bonus int; v_name text; entries jsonb; ev text; delta int; w int; f int; rp int; sc int; b int; ex int; h int; note text; out_players jsonb;
begin
  if p_op is null or p_op not in ('create','join','state','start','choose','advance','leave') then raise exception 'invalid operation'; end if;
  if p_op in ('create','join') then
    v_name:=left(btrim(coalesce(p_name,'')),24);
    if v_name='' then raise exception 'name required'; end if;
  end if;
  if p_op='create' then
    if p_rounds is null or p_rounds not in (8,12,16) then raise exception 'invalid duration'; end if;
    v_token:=gen_random_uuid();
    insert into island_private.rooms(code,host,rounds,seconds)
      values(upper(substr(replace(gen_random_uuid()::text,'-',''),1,10)),v_token,p_rounds,case p_rounds when 8 then 150 when 12 then 180 else 210 end)
      returning * into r;
    insert into island_private.players(room,token,name,slot) values(r.id,v_token,v_name,1);
  else
    select * into r from island_private.rooms where code=upper(btrim(p_code)) and created_at>now()-interval '2 days' for update;
    if not found then raise exception 'room not found or expired'; end if;
    if p_op='join' then
      if r.phase<>'lobby' then raise exception 'game already started'; end if;
      select count(*) into n from island_private.players where room=r.id;
      if n>=9 then raise exception 'room full'; end if;
      select min(g) into s from generate_series(1,9) g where not exists(select 1 from island_private.players p where p.room=r.id and p.slot=g);
      v_token:=gen_random_uuid();
      insert into island_private.players(room,token,name,slot) values(r.id,v_token,v_name,s);
    else
      v_token:=p_token;
    end if;
  end if;
  select * into me from island_private.players where room=r.id and token=v_token and not bot;
  if not found then raise exception 'invalid player session'; end if;
  if p_op='leave' then
    if r.phase='lobby' and r.host<>v_token then delete from island_private.players where room=r.id and id=me.id; return jsonb_build_object('left',true); end if;
    raise exception 'only guests may leave the lobby';
  end if;
  if p_op='start' then
    if r.host<>v_token or r.phase<>'lobby' then raise exception 'host only in lobby'; end if;
    select count(*) into n from island_private.players where room=r.id;
    if n=1 then
      insert into island_private.players(room,token,name,slot,bot) values(r.id,gen_random_uuid(),'AI 모모',2,true),(r.id,gen_random_uuid(),'AI 코코',3,true);
      n:=3;
    end if;
    update island_private.rooms set phase='play',round=1,target=n*4,deadline=now()+make_interval(secs=>seconds) where id=r.id returning * into r;
  end if;
  if p_op='choose' then
    if r.phase<>'play' or p_round is distinct from r.round or now()>=r.deadline then raise exception 'round closed'; end if;
    if p_action is null or p_action not in ('wood','food','explore','build','camp','help','rest') then raise exception 'invalid action'; end if;
    if p_action='build' and (me.wood<2 or me.rope<1) then raise exception 'not enough materials'; end if;
    if p_action='camp' and me.wood<2 then raise exception 'not enough wood'; end if;
    if p_action='help' and me.food<2 then raise exception 'not enough food'; end if;
    update island_private.players set action=p_action where room=r.id and id=me.id;
  end if;
  if r.phase='play' and (now()>=r.deadline or not exists(select 1 from island_private.players where room=r.id and not bot and action is null)) then
    entries:='[]'::jsonb;
    -- Bots cooperate if the ship is incomplete, otherwise pursue points.
    for pl in select * from island_private.players where room=r.id order by slot loop
      a:=coalesce(pl.action,'rest');
      if pl.bot then
        a:=case when pl.food=0 then 'food' when r.ship<r.target and pl.wood>=2 and pl.rope>=1 then 'build' when r.ship<r.target and pl.wood<2 then 'wood' else 'explore' end;
      end if;
      w:=0; f:=0; rp:=0; sc:=0; b:=0; ex:=0; h:=0; delta:=0; note:=a;
      case a
        when 'wood' then w:=3+case when pl.slot=1 then 1 else 0 end; sc:=1;
        when 'food' then f:=3+case when pl.slot in (2,6,8) then 1 else 0 end; sc:=1;
        when 'explore' then rp:=1; sc:=2+floor(random()*3)::int+case when pl.slot in (3,9) then 1 else 0 end; ex:=1;
        when 'build' then w:=-2; rp:=-1; delta:=2+case when pl.slot=4 then 1 else 0 end; sc:=3; b:=1;
        when 'camp' then w:=-2; r.camp:=r.camp+1; sc:=3; h:=1;
        when 'help' then f:=-2; r.camp:=r.camp+1; sc:=3+case when pl.slot in (5,7) then 1 else 0 end; h:=1;
        else f:=1;
      end case;
      r.ship:=r.ship+delta;
      update island_private.players set wood=wood+w,food=food+f,rope=rope+rp,score=score+sc,builds=builds+b,explores=explores+ex,helps=helps+h,action=null where room=r.id and id=pl.id;
      entries:=entries||jsonb_build_array(jsonb_build_object('name',pl.name,'action',note,'points',sc,'ship',delta));
    end loop;
    ev:=(array['calm','storm','crate','sun','rain','festival'])[1+floor(random()*6)::int];
    if ev='storm' and r.camp<2 then update island_private.players set wood=greatest(0,wood-1) where room=r.id;
    elsif ev='crate' then update island_private.players set rope=rope+1 where room=r.id;
    elsif ev='rain' then update island_private.players set food=food+1 where room=r.id;
    elsif ev='festival' then update island_private.players set score=score+1 where room=r.id; end if;
    -- No elimination: empty food means only a small opportunity cost.
    update island_private.players set score=greatest(0,score-case when food=0 then 1 else 0 end),food=greatest(0,food-1) where room=r.id;
    r.log:=jsonb_build_array(jsonb_build_object('round',r.round,'event',ev,'actions',entries))||r.log;
    update island_private.rooms set ship=r.ship,camp=r.camp,event=ev,log=r.log,
      phase=case when r.round=r.rounds then 'finished' else 'play' end,
      round=least(r.round+1,r.rounds), deadline=case when r.round=r.rounds then null else now()+make_interval(secs=>r.seconds) end
      where id=r.id returning * into r;
  end if;
  select * into me from island_private.players where room=r.id and token=v_token;
  select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'slot',p.slot,'bot',p.bot,'ready',p.action is not null or p.bot,
    'score',case when r.phase='finished' then p.score+case when r.ship>=r.target then 10 else 0 end+
      case when (p.slot%3=1 and p.builds>=2) or (p.slot%3=2 and p.helps>=2) or (p.slot%3=0 and p.explores>=3) then 5 else 0 end else p.score end,
    'wood',p.wood,'food',p.food,'rope',p.rope) order by p.slot),'[]'::jsonb) into out_players from island_private.players p where p.room=r.id;
  return jsonb_build_object('code',r.code,'token',v_token,'host',r.host=v_token,'phase',r.phase,'round',r.round,'rounds',r.rounds,
    'deadline',r.deadline,'ship',r.ship,'target',r.target,'camp',r.camp,'event',r.event,'log',r.log,'players',out_players,
    'me',jsonb_build_object('id',me.id,'slot',me.slot,'wood',me.wood,'food',me.food,'rope',me.rope,'score',me.score,'action',me.action,'builds',me.builds,'helps',me.helps,'explores',me.explores));
end $$;
revoke all on function public.island_v1(text,text,uuid,text,int,text,int) from public, anon, authenticated;
grant execute on function public.island_v1(text,text,uuid,text,int,text,int) to anon, authenticated;
