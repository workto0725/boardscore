-- Boardscore collaborative rooms (review before running)
create table if not exists public.bs_rooms (
  token uuid primary key,
  state jsonb not null,
  revision integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint bs_state_size check (octet_length(state::text) <= 90000)
);
alter table public.bs_rooms enable row level security;
revoke all on public.bs_rooms from anon, authenticated, public;
create or replace function public.bs_create_room(p_token uuid,p_state jsonb)
returns void language plpgsql security definer set search_path = '' as $$
begin
 if octet_length(p_state::text)>90000 or not (p_state ? 'gameId') then raise exception 'invalid state'; end if;
 insert into public.bs_rooms(token,state) values(p_token,p_state);
end $$;
create or replace function public.bs_get_room(p_token uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
 select jsonb_build_object('state',state,'revision',revision) from public.bs_rooms where token=p_token;
$$;
create or replace function public.bs_update_room(p_token uuid,p_state jsonb,p_revision integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare new_rev integer;
begin
 if octet_length(p_state::text)>90000 or not (p_state ? 'gameId') then raise exception 'invalid state'; end if;
 update public.bs_rooms set state=p_state,revision=revision+1,updated_at=now()
 where token=p_token and revision=p_revision returning revision into new_rev;
 if new_rev is null then return null; end if;
 return jsonb_build_object('revision',new_rev);
end $$;
revoke all on function public.bs_create_room(uuid,jsonb) from public;
revoke all on function public.bs_get_room(uuid) from public;
revoke all on function public.bs_update_room(uuid,jsonb,integer) from public;
grant execute on function public.bs_create_room(uuid,jsonb),public.bs_get_room(uuid),public.bs_update_room(uuid,jsonb,integer) to anon,authenticated;

-- ============================================================
-- 🎭 마피아 게임 v2 (모두의 보드점수+)
-- Supabase SQL Editor에서 그대로 실행하세요.
-- 기존 mafia_rooms / mafia_players 테이블은 건드리지 않고
-- 새 테이블(mafia_rooms_v2 / mafia_players_v2)과 RPC를 새로 만듭니다.
-- 여러 번 실행해도 안전합니다.
-- 실행 후부터는 새로 만드는 방부터 v2 규칙으로 동작합니다.
--   · 마피아 여러 명: 과반이 같은 대상을 지목해야 제거, 아니면 마피아에게만 안내
--   · 경찰 조사 결과에 대상 이름 + 조사 이력
--   · 탈락자 안내에 이름 포함
--   · 방장 도구: 강제 진행(force), 추방(kick), 게임 후 한 판 더(reset)
-- ============================================================
create table if not exists public.mafia_rooms_v2 (
  id uuid primary key,
  host uuid not null,
  phase text not null default 'lobby',
  round integer not null default 0,
  winner text,
  role_counts jsonb not null default '{"mafia":1,"doctor":1,"police":1,"citizen":3}'::jsonb,
  last_event text,
  night_actions jsonb not null default '{}'::jsonb,
  day_votes jsonb not null default '{}'::jsonb,
  investigations jsonb not null default '[]'::jsonb,
  mafia_note text,
  eliminated jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint mafia_v2_phase check (phase in ('lobby','night','day','finished'))
);

create table if not exists public.mafia_players_v2 (
  room_id uuid not null references public.mafia_rooms_v2(id) on delete cascade,
  id uuid not null,
  token uuid not null,
  name text not null,
  role text,
  alive boolean not null default true,
  joined_at timestamptz not null default now(),
  primary key (room_id, id),
  unique (room_id, token),
  constraint mafia_v2_name_len check (char_length(name) between 1 and 24),
  constraint mafia_v2_role check (role is null or role in ('mafia','police','doctor','citizen'))
);

alter table public.mafia_rooms_v2 enable row level security;
alter table public.mafia_players_v2 enable row level security;
revoke all on public.mafia_rooms_v2 from anon, authenticated, public;
revoke all on public.mafia_players_v2 from anon, authenticated, public;

-- 같은 이름의 이전 함수(오버로드 포함) 정리
do $$
declare r record;
begin
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname in ('mafia_action','mafia_config')
  loop
    execute 'drop function ' || r.sig;
  end loop;
end $$;

-- 역할 인원 설정 검증/정규화
create or replace function public.mafia_v2_role_counts(p_counts jsonb)
returns jsonb language plpgsql immutable set search_path = '' as $$
declare
  v_mafia int; v_police int; v_doctor int; v_citizen int; v_total int;
begin
  if p_counts is null or jsonb_typeof(p_counts) <> 'object' then
    raise exception '역할 설정 값이 올바르지 않아요';
  end if;
  begin
    v_mafia := (p_counts->>'mafia')::int;
    v_police := coalesce((p_counts->>'police')::int, 0);
    v_doctor := coalesce((p_counts->>'doctor')::int, 0);
    v_citizen := (p_counts->>'citizen')::int;
  exception when others then
    raise exception '역할 설정 값이 올바르지 않아요';
  end;
  if v_mafia is null or v_citizen is null or v_mafia < 0 or v_police < 0 or v_doctor < 0 or v_citizen < 0 then
    raise exception '역할 설정 값이 올바르지 않아요';
  end if;
  v_total := v_mafia + v_police + v_doctor + v_citizen;
  if v_total < 4 or v_total > 16 or v_mafia < 1 or v_citizen < 1 or v_mafia >= v_total - v_mafia then
    raise exception '전체 4~16명, 시민과 마피아 각 1명 이상, 마피아는 비마피아보다 적어야 해요';
  end if;
  return jsonb_build_object('mafia', v_mafia, 'police', v_police, 'doctor', v_doctor, 'citizen', v_citizen);
end $$;

-- 상태 조회 (요청한 사람 기준으로 보이는 정보만)
create or replace function public.mafia_v2_state(p_room uuid, p_token uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  r public.mafia_rooms_v2%rowtype;
  me public.mafia_players_v2%rowtype;
  v_players jsonb;
  v_role text;
  v_voted boolean;
  v_inv text;
  v_inv_target jsonb;
  v_inv_history jsonb;
  v_note text;
  v_last jsonb;
begin
  select * into r from public.mafia_rooms_v2 where id = p_room;
  if not found then raise exception '방을 찾을 수 없습니다'; end if;
  select * into me from public.mafia_players_v2 where room_id = p_room and token = p_token;
  if not found then raise exception '참가 권한이 없습니다'; end if;

  v_role := case when r.phase = 'lobby' then null else me.role end;
  v_voted := case
    when r.phase = 'night' then (r.night_actions ? me.id::text)
    when r.phase = 'day' then (r.day_votes ? me.id::text)
    else false
  end;

  select coalesce(jsonb_agg(jsonb_build_object(
      'id', p.id,
      'name', p.name,
      'role', case when r.phase = 'finished' then p.role else null end,
      'alive', p.alive,
      'voted', case when r.phase = 'day' then (p.alive and (r.day_votes ? p.id::text)) else false end
    ) order by p.joined_at, p.id), '[]'::jsonb)
  into v_players
  from public.mafia_players_v2 p
  where p.room_id = p_room;

  v_inv := null; v_inv_target := null; v_inv_history := null; v_note := null;
  if me.role = 'police' and r.phase <> 'lobby' and jsonb_array_length(r.investigations) > 0 then
    v_last := r.investigations -> (jsonb_array_length(r.investigations) - 1);
    v_inv := v_last ->> 'text';
    v_inv_target := jsonb_build_object('id', v_last -> 'targetId', 'name', v_last ->> 'name');
    v_inv_history := r.investigations;
  end if;
  if me.role = 'mafia' and r.phase in ('night','day') then
    v_note := r.mafia_note;
  end if;

  return jsonb_build_object(
    'version', 2,
    'features', jsonb_build_array('reset','kick','force','named_events','investigation_history','mafia_note','auto_assign'),
    'host', (me.id = r.host),
    'myId', me.id,
    'role', v_role,
    'alive', me.alive,
    'phase', r.phase,
    'round', r.round,
    'voted', v_voted,
    'winner', r.winner,
    'players', v_players,
    'lastEvent', r.last_event,
    'roleCounts', r.role_counts,
    'investigation', v_inv,
    'investigationTarget', v_inv_target,
    'investigationHistory', v_inv_history,
    'mafiaNote', v_note,
    'eliminated', r.eliminated
  );
end $$;

-- 밤 결과 처리 (마피아 과반 지목 / 의사 보호 / 경찰 조사 / 탈락 / 승리 판정)
create or replace function public.mafia_v2_resolve_night(p_room uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  r public.mafia_rooms_v2%rowtype;
  v_mafia_alive int;
  v_kill uuid;
  v_saved uuid;
  v_police_target uuid;
  v_picks jsonb := '{}'::jsonb;
  v_best uuid;
  v_best_cnt int;
  v_summary text;
  v_note text;
  v_name text;
  v_event text;
  v_elim jsonb := null;
  v_hist jsonb;
  v_tgt public.mafia_players_v2%rowtype;
  v_is_mafia boolean;
  v_alive_mafia int;
  v_alive_non int;
  v_winner text;
  rec record;
begin
  select * into r from public.mafia_rooms_v2 where id = p_room for update;
  if not found then return; end if;

  select count(*) into v_mafia_alive from public.mafia_players_v2 where room_id = p_room and alive and role = 'mafia';

  -- 살아 있는 마피아들의 지목 집계
  for rec in
    select p.id, r.night_actions ->> (p.id::text) as tid
    from public.mafia_players_v2 p
    where p.room_id = p_room and p.alive and p.role = 'mafia'
  loop
    if rec.tid is not null then
      v_picks := jsonb_set(v_picks, array[rec.tid], to_jsonb(coalesce((v_picks ->> rec.tid)::int, 0) + 1), true);
    end if;
  end loop;

  -- 과반(2*표 > 마피아 생존자 수)을 받은 대상 찾기
  v_best := null; v_best_cnt := 0;
  for rec in
    select e.key as tid, (e.value #>> '{}')::int as c
    from jsonb_each(v_picks) e
    where (e.value #>> '{}')::int * 2 > v_mafia_alive
  loop
    if rec.c > v_best_cnt then v_best_cnt := rec.c; v_best := rec.tid::uuid; end if;
  end loop;

  -- 대상이 실제로 살아 있는지 확인
  if v_best is not null and not exists(select 1 from public.mafia_players_v2 where room_id = p_room and id = v_best and alive) then
    v_best := null;
  end if;

  select string_agg(coalesce(p.name, '?') || ' ' || (e.value #>> '{}') || '표', ' · ' order by (e.value #>> '{}')::int desc, p.name)
  into v_summary
  from jsonb_each(v_picks) e
  join public.mafia_players_v2 p on p.room_id = p_room and p.id::text = e.key;

  v_note := null;
  if v_mafia_alive > 0 then
    if v_best is null then
      v_note := '마피아 지목이 모이지 않았어요 (' || coalesce(v_summary, '지목 없음') || '). 과반(' || (v_mafia_alive / 2 + 1) || '명)이 같은 대상을 지목해야 제거돼요.';
    else
      select name into v_name from public.mafia_players_v2 where room_id = p_room and id = v_best;
      v_note := '제거 대상: ' || coalesce(v_name, '?') || ' (' || coalesce(v_summary, '') || ')';
    end if;
  end if;

  -- 의사 보호 대상
  select (r.night_actions ->> (p.id::text))::uuid into v_saved
  from public.mafia_players_v2 p
  where p.room_id = p_room and p.alive and p.role = 'doctor'
  limit 1;

  -- 경찰 조사 (이름 + 이력)
  v_hist := coalesce(r.investigations, '[]'::jsonb);
  select (r.night_actions ->> (p.id::text))::uuid into v_police_target
  from public.mafia_players_v2 p
  where p.room_id = p_room and p.alive and p.role = 'police'
  limit 1;
  if v_police_target is not null then
    select * into v_tgt from public.mafia_players_v2 where room_id = p_room and id = v_police_target;
    if found then
      v_is_mafia := (v_tgt.role = 'mafia');
      v_hist := v_hist || jsonb_build_array(jsonb_build_object(
        'round', r.round,
        'targetId', v_tgt.id,
        'name', v_tgt.name,
        'isMafia', v_is_mafia,
        'text', v_tgt.name || ' → ' || case when v_is_mafia then '마피아입니다' else '마피아가 아닙니다' end,
        'short', v_tgt.name || ': ' || case when v_is_mafia then '마피아' else '마피아 아님' end
      ));
    end if;
  end if;

  -- 처형/살해
  if v_best is not null and v_saved is distinct from v_best then
    update public.mafia_players_v2 set alive = false where room_id = p_room and id = v_best;
    select name into v_name from public.mafia_players_v2 where room_id = p_room and id = v_best;
    v_event := '밤사이 ' || v_name || ' 님이 탈락했습니다.';
    v_elim := jsonb_build_object('id', v_best, 'name', v_name, 'reason', 'night');
  else
    v_event := '밤사이 아무도 탈락하지 않았습니다.';
  end if;

  -- 승리 판정
  select count(*) filter (where alive and role = 'mafia'),
         count(*) filter (where alive and role is distinct from 'mafia')
  into v_alive_mafia, v_alive_non
  from public.mafia_players_v2 where room_id = p_room;
  v_winner := null;
  if v_alive_mafia = 0 then v_winner := 'citizen';
  elsif v_alive_mafia >= v_alive_non then v_winner := 'mafia';
  end if;

  update public.mafia_rooms_v2 set
    phase = case when v_winner is not null then 'finished' else 'day' end,
    winner = v_winner,
    last_event = v_event,
    eliminated = v_elim,
    investigations = v_hist,
    mafia_note = v_note,
    day_votes = '{}'::jsonb,
    night_actions = '{}'::jsonb,
    updated_at = now()
  where id = p_room;
end $$;

-- 낮 투표 결과 처리 (최다 득표 처형 / 동점이면 없음 / 승리 판정 / 다음 밤)
create or replace function public.mafia_v2_resolve_day(p_room uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  r public.mafia_rooms_v2%rowtype;
  v_best uuid;
  v_best_cnt int := 0;
  v_tie boolean := false;
  v_name text;
  v_event text;
  v_elim jsonb := null;
  v_alive_mafia int;
  v_alive_non int;
  v_winner text;
  rec record;
begin
  select * into r from public.mafia_rooms_v2 where id = p_room for update;
  if not found then return; end if;

  for rec in
    select v.value as tid, count(*) as c
    from jsonb_each_text(r.day_votes) v
    join public.mafia_players_v2 voter on voter.room_id = p_room and voter.id::text = v.key and voter.alive
    join public.mafia_players_v2 tgt on tgt.room_id = p_room and tgt.id::text = v.value and tgt.alive
    group by v.value
    order by c desc
  loop
    if rec.c > v_best_cnt then
      v_best_cnt := rec.c; v_best := rec.tid::uuid; v_tie := false;
    elsif rec.c = v_best_cnt then
      v_tie := true;
    end if;
  end loop;

  if v_best is not null and not v_tie then
    update public.mafia_players_v2 set alive = false where room_id = p_room and id = v_best;
    select name into v_name from public.mafia_players_v2 where room_id = p_room and id = v_best;
    v_event := '투표로 ' || v_name || ' 님이 탈락했습니다.';
    v_elim := jsonb_build_object('id', v_best, 'name', v_name, 'reason', 'vote');
  elsif v_best is null then
    v_event := '아무도 투표하지 않아 탈락자가 없습니다.';
  else
    v_event := '동점으로 아무도 탈락하지 않았습니다.';
  end if;

  select count(*) filter (where alive and role = 'mafia'),
         count(*) filter (where alive and role is distinct from 'mafia')
  into v_alive_mafia, v_alive_non
  from public.mafia_players_v2 where room_id = p_room;
  v_winner := null;
  if v_alive_mafia = 0 then v_winner := 'citizen';
  elsif v_alive_mafia >= v_alive_non then v_winner := 'mafia';
  end if;

  update public.mafia_rooms_v2 set
    phase = case when v_winner is not null then 'finished' else 'night' end,
    round = r.round + 1,
    winner = v_winner,
    last_event = v_event,
    eliminated = v_elim,
    day_votes = '{}'::jsonb,
    night_actions = '{}'::jsonb,
    mafia_note = null,
    updated_at = now()
  where id = p_room;
end $$;

-- 메인 RPC
create or replace function public.mafia_action(p_room uuid, p_player uuid, p_action text, p_name text, p_target uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r public.mafia_rooms_v2%rowtype;
  me public.mafia_players_v2%rowtype;
  tgt public.mafia_players_v2%rowtype;
  v_name text;
  v_pid uuid;
  v_total int;
  v_sum int;
  v_need int;
  v_done int;
  v_roles text[] := array[]::text[];
  v_idx int := 1;
  v_alive_mafia int;
  v_alive_non int;
  v_winner text;
  rec record;
  i int;
begin
  if p_room is null then raise exception '방 코드가 올바르지 않아요'; end if;
  if p_action is null then raise exception '알 수 없는 요청입니다'; end if;

  -- 방 만들기
  if p_action = 'create' then
    v_name := btrim(coalesce(p_name, ''));
    if v_name = '' then raise exception '이름을 입력해 주세요'; end if;
    if char_length(v_name) > 24 then raise exception '이름은 1~24자로 입력해 주세요'; end if;
    if p_player is null then raise exception '참가 권한이 없습니다'; end if;
    if exists(select 1 from public.mafia_rooms_v2 where id = p_room) then
      raise exception '이미 사용 중인 방 코드예요. 다시 시도해 주세요';
    end if;
    v_pid := gen_random_uuid();
    insert into public.mafia_rooms_v2(id, host, phase, round, role_counts)
    values (p_room, v_pid, 'lobby', 0, '{"mafia":1,"doctor":1,"police":1,"citizen":3}'::jsonb);
    insert into public.mafia_players_v2(room_id, id, token, name) values (p_room, v_pid, p_player, v_name);
    return public.mafia_v2_state(p_room, p_player);
  end if;

  select * into r from public.mafia_rooms_v2 where id = p_room for update;
  if p_action = 'join' then
    if not found or r.phase <> 'lobby' then raise exception '참가할 수 없는 방입니다'; end if;
  else
    if not found then raise exception '방을 찾을 수 없습니다'; end if;
  end if;

  select * into me from public.mafia_players_v2 where room_id = p_room and token = p_player;
  if p_action = 'join' then
    if me.id is not null then
      return public.mafia_v2_state(p_room, p_player);
    end if;
    v_name := btrim(coalesce(p_name, ''));
    if v_name = '' then raise exception '이름을 입력해 주세요'; end if;
    if char_length(v_name) > 24 then raise exception '이름은 1~24자로 입력해 주세요'; end if;
    if p_player is null then raise exception '참가 권한이 없습니다'; end if;
    select count(*) into v_total from public.mafia_players_v2 where room_id = p_room;
    if v_total >= 16 then raise exception '16명까지 참가할 수 있어요'; end if;
    insert into public.mafia_players_v2(room_id, id, token, name) values (p_room, gen_random_uuid(), p_player, v_name);
    return public.mafia_v2_state(p_room, p_player);
  end if;

  if not found then raise exception '참가 권한이 없습니다'; end if;

  -- 상태 조회
  if p_action = 'state' then
    return public.mafia_v2_state(p_room, p_player);
  end if;

  -- 게임 시작 (방장)
  if p_action = 'start' then
    if me.id <> r.host then raise exception '방장만 시작할 수 있습니다'; end if;
    if r.phase <> 'lobby' then raise exception '현재 행동할 수 없습니다'; end if;
    select count(*) into v_total from public.mafia_players_v2 where room_id = p_room;
    v_sum := coalesce((r.role_counts->>'mafia')::int, 0) + coalesce((r.role_counts->>'police')::int, 0)
           + coalesce((r.role_counts->>'doctor')::int, 0) + coalesce((r.role_counts->>'citizen')::int, 0);
    if v_total < 4 or v_total > 16 or v_sum <> v_total then
      raise exception '참가자 수와 설정한 역할 인원 합계가 같아야 해요';
    end if;
    for i in 1..coalesce((r.role_counts->>'mafia')::int, 0) loop v_roles := array_append(v_roles, 'mafia'); end loop;
    for i in 1..coalesce((r.role_counts->>'police')::int, 0) loop v_roles := array_append(v_roles, 'police'); end loop;
    for i in 1..coalesce((r.role_counts->>'doctor')::int, 0) loop v_roles := array_append(v_roles, 'doctor'); end loop;
    for i in 1..coalesce((r.role_counts->>'citizen')::int, 0) loop v_roles := array_append(v_roles, 'citizen'); end loop;
    for rec in select id from public.mafia_players_v2 where room_id = p_room order by random() loop
      update public.mafia_players_v2 set role = v_roles[v_idx], alive = true where room_id = p_room and id = rec.id;
      v_idx := v_idx + 1;
    end loop;
    update public.mafia_rooms_v2 set
      phase = 'night', round = 1, winner = null, last_event = '첫 번째 밤입니다.',
      night_actions = '{}'::jsonb, day_votes = '{}'::jsonb, investigations = '[]'::jsonb,
      mafia_note = null, eliminated = null, updated_at = now()
    where id = p_room;
    return public.mafia_v2_state(p_room, p_player);
  end if;

  -- 밤/낮 선택 (투표)
  if p_action = 'vote' then
    if r.phase not in ('night','day') or not me.alive then raise exception '현재 행동할 수 없습니다'; end if;
    if p_target is null then raise exception '대상을 선택할 수 없습니다'; end if;
    select * into tgt from public.mafia_players_v2 where room_id = p_room and id = p_target;
    if tgt.id is null or not tgt.alive then raise exception '대상을 선택할 수 없습니다'; end if;

    if r.phase = 'night' then
      if me.role not in ('mafia','police','doctor') then raise exception '밤 행동 권한이 없습니다'; end if;
      if p_target = me.id and me.role <> 'doctor' then raise exception '자기 자신을 선택할 수 없습니다'; end if;
      r.night_actions := coalesce(r.night_actions, '{}'::jsonb) || jsonb_build_object(me.id::text, p_target::text);
      update public.mafia_rooms_v2 set night_actions = r.night_actions, updated_at = now() where id = p_room;
      select count(*) into v_need from public.mafia_players_v2 where room_id = p_room and alive and role in ('mafia','police','doctor');
      select count(*) into v_done from public.mafia_players_v2 p
        where p.room_id = p_room and p.alive and p.role in ('mafia','police','doctor') and r.night_actions ? p.id::text;
      if v_need > 0 and v_done >= v_need then
        perform public.mafia_v2_resolve_night(p_room);
      end if;
    else
      if p_target = me.id then raise exception '자기 자신을 선택할 수 없습니다'; end if;
      r.day_votes := coalesce(r.day_votes, '{}'::jsonb) || jsonb_build_object(me.id::text, p_target::text);
      update public.mafia_rooms_v2 set day_votes = r.day_votes, updated_at = now() where id = p_room;
      select count(*) into v_need from public.mafia_players_v2 where room_id = p_room and alive;
      select count(*) into v_done from public.mafia_players_v2 p
        where p.room_id = p_room and p.alive and r.day_votes ? p.id::text;
      if v_need > 0 and v_done >= v_need then
        perform public.mafia_v2_resolve_day(p_room);
      end if;
    end if;
    return public.mafia_v2_state(p_room, p_player);
  end if;

  -- 방장 강제 진행
  if p_action = 'force' then
    if me.id <> r.host then raise exception '방장만 진행할 수 있습니다'; end if;
    if r.phase = 'night' then
      perform public.mafia_v2_resolve_night(p_room);
    elsif r.phase = 'day' then
      perform public.mafia_v2_resolve_day(p_room);
    else
      raise exception '지금은 진행할 수 없습니다';
    end if;
    return public.mafia_v2_state(p_room, p_player);
  end if;

  -- 방장 강제 추방
  if p_action = 'kick' then
    if me.id <> r.host then raise exception '방장만 추방할 수 있습니다'; end if;
    if r.phase = 'finished' then raise exception '지금은 추방할 수 없습니다'; end if;
    if p_target is null or p_target = r.host then raise exception '대상을 선택할 수 없습니다'; end if;
    select * into tgt from public.mafia_players_v2 where room_id = p_room and id = p_target;
    if tgt.id is null then raise exception '대상을 선택할 수 없습니다'; end if;
    v_name := tgt.name;
    delete from public.mafia_players_v2 where room_id = p_room and id = p_target;
    update public.mafia_rooms_v2 set
      night_actions = coalesce(night_actions, '{}'::jsonb) - p_target::text,
      day_votes = coalesce(day_votes, '{}'::jsonb) - p_target::text,
      updated_at = now()
    where id = p_room;

    if r.phase = 'lobby' then
      return public.mafia_v2_state(p_room, p_player);
    end if;

    select count(*) filter (where alive and role = 'mafia'),
           count(*) filter (where alive and role is distinct from 'mafia')
    into v_alive_mafia, v_alive_non
    from public.mafia_players_v2 where room_id = p_room;
    v_winner := null;
    if v_alive_mafia = 0 then v_winner := 'citizen';
    elsif v_alive_mafia >= v_alive_non then v_winner := 'mafia';
    end if;
    if v_winner is not null then
      update public.mafia_rooms_v2 set phase = 'finished', winner = v_winner,
        last_event = v_name || ' 님이 방장에 의해 추방되었습니다.', updated_at = now()
      where id = p_room;
      return public.mafia_v2_state(p_room, p_player);
    end if;

    select * into r from public.mafia_rooms_v2 where id = p_room;
    if r.phase = 'night' then
      select count(*) into v_need from public.mafia_players_v2 where room_id = p_room and alive and role in ('mafia','police','doctor');
      select count(*) into v_done from public.mafia_players_v2 p
        where p.room_id = p_room and p.alive and p.role in ('mafia','police','doctor') and r.night_actions ? p.id::text;
      if v_need > 0 and v_done >= v_need then
        perform public.mafia_v2_resolve_night(p_room);
      end if;
    elsif r.phase = 'day' then
      select count(*) into v_need from public.mafia_players_v2 where room_id = p_room and alive;
      select count(*) into v_done from public.mafia_players_v2 p
        where p.room_id = p_room and p.alive and r.day_votes ? p.id::text;
      if v_need > 0 and v_done >= v_need then
        perform public.mafia_v2_resolve_day(p_room);
      end if;
    end if;
    return public.mafia_v2_state(p_room, p_player);
  end if;

  -- 게임 종료 후 같은 방에서 한 판 더 (로비로 리셋)
  if p_action = 'reset' then
    if me.id <> r.host then raise exception '방장만 한 판 더 시작할 수 있어요'; end if;
    if r.phase <> 'finished' then raise exception '게임이 끝난 뒤에만 새로 시작할 수 있어요'; end if;
    update public.mafia_players_v2 set alive = true, role = null where room_id = p_room;
    update public.mafia_rooms_v2 set
      phase = 'lobby', round = 0, winner = null,
      last_event = '새 게임을 준비합니다. 역할을 다시 정하고 시작하세요.',
      night_actions = '{}'::jsonb, day_votes = '{}'::jsonb, investigations = '[]'::jsonb,
      mafia_note = null, eliminated = null, updated_at = now()
    where id = p_room;
    return public.mafia_v2_state(p_room, p_player);
  end if;

  raise exception '알 수 없는 요청입니다';
end $$;

-- 역할 설정 저장 RPC (기존과 같은 이름/시그니처)
create or replace function public.mafia_config(p_room uuid, p_player uuid, p_counts jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r public.mafia_rooms_v2%rowtype;
  me public.mafia_players_v2%rowtype;
  v_counts jsonb;
begin
  select * into r from public.mafia_rooms_v2 where id = p_room for update;
  if not found then raise exception '방을 찾을 수 없습니다'; end if;
  select * into me from public.mafia_players_v2 where room_id = p_room and token = p_player;
  if me.id is null or me.id <> r.host or r.phase <> 'lobby' then
    raise exception '대기 중인 방의 방장만 설정을 변경할 수 있어요';
  end if;
  v_counts := public.mafia_v2_role_counts(p_counts);
  update public.mafia_rooms_v2 set role_counts = v_counts, updated_at = now() where id = p_room;
  return v_counts;
end $$;

-- 권한: RPC 두 개만 anon/authenticated에 공개 (헬퍼는 비공개)
revoke all on function public.mafia_v2_role_counts(jsonb) from public, anon, authenticated;
revoke all on function public.mafia_v2_state(uuid, uuid) from public, anon, authenticated;
revoke all on function public.mafia_v2_resolve_night(uuid) from public, anon, authenticated;
revoke all on function public.mafia_v2_resolve_day(uuid) from public, anon, authenticated;
revoke all on function public.mafia_action(uuid, uuid, text, text, uuid) from public;
revoke all on function public.mafia_config(uuid, uuid, jsonb) from public;
grant execute on function public.mafia_action(uuid, uuid, text, text, uuid) to anon, authenticated;
grant execute on function public.mafia_config(uuid, uuid, jsonb) to anon, authenticated;

-- PostgREST 스키마 캐시를 바로 새로고침
notify pgrst, 'reload schema';
