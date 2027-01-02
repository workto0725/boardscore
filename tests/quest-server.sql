begin;
do $$
declare s jsonb; t uuid[]:=array[]::uuid[]; ids uuid[]:=array[]::uuid[]; c text; i int; j int; roundv int; p jsonb; h jsonb; z jsonb; aid text; bid text; offerid text; blocked boolean; rev bigint;
begin
 s:=public.quest_v1('create',null,null,'영웅1',20,'easy');c:=s->>'code';t:=array_append(t,(s->>'token')::uuid);ids:=array_append(ids,(s->'me'->>'id')::uuid);
 for i in 2..8 loop s:=public.quest_v1('join',c,null,'영웅'||i);t:=array_append(t,(s->>'token')::uuid);ids:=array_append(ids,(s->'me'->>'id')::uuid);end loop;
 s:=public.quest_v1('start',c,t[1]);if s->>'phase'<>'play' or jsonb_array_length(s->'players')<>8 or jsonb_array_length(s->'me'->'hand')<>5 then raise exception 'start failed';end if;
 if exists(select 1 from jsonb_array_elements(s->'players') where value?'hand' or value?'token') then raise exception 'private data leaked';end if;
 aid:=s->'me'->'hand'->0->>'id';s:=public.quest_v1('state',c,t[2]);bid:=s->'me'->'hand'->0->>'id';
 s:=public.quest_v1('offer',c,t[1],null,20,'easy',1,jsonb_build_object('to',ids[2],'card',aid));offerid:=s->'offers'->0->>'id';
 s:=public.quest_v1('accept',c,t[2],null,20,'easy',1,jsonb_build_object('offer',offerid,'card',bid));
 if not exists(select 1 from jsonb_array_elements(s->'me'->'hand') where value->>'id'=aid) then raise exception 'swap failed';end if;
 s:=public.quest_v1('state',c,t[1]);if not exists(select 1 from jsonb_array_elements(s->'me'->'hand') where value->>'id'=bid) then raise exception 'swap reverse failed';end if;
 blocked:=false;begin perform public.quest_v1('plan',c,t[1],null,20,'easy',1,jsonb_build_object('plan',jsonb_build_array(jsonb_build_object('id',aid))));exception when others then if sqlerrm='invalid card' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'foreign card bypass';end if;
 -- Deterministic test hands demonstrate cross-player synergy and complete three battles.
 for j in 1..6 loop
  s:=public.quest_v1('state',c,t[1]);if s->>'phase'='win' then exit;end if;
  roundv:=(s->>'round')::int;
  if s->>'phase'='loot' then
   for i in 1..8 loop s:=public.quest_v1('loot',c,t[i],null,20,'easy',roundv,'{"type":"weapon"}');end loop;
   roundv:=(s->>'round')::int;
  end if;
  for i in 1..8 loop
   h:=jsonb_build_array(jsonb_build_object('id',gen_random_uuid()::text,'card',case when i=1 then 'mark' when i=2 then 'break' else 'strike' end),jsonb_build_object('id',gen_random_uuid()::text,'card','heavy'));
   update quest_private.players set hand=h where code=c and id=ids[i];
   p:=jsonb_build_array(jsonb_build_object('id',h->0->>'id'),jsonb_build_object('id',h->1->>'id'));
   s:=public.quest_v1('ready',c,t[i],null,20,'easy',roundv,jsonb_build_object('plan',p));
  end loop;
 end loop;
 if s->>'phase'<>'win' then raise exception 'multi-stage victory failed: % stage %',s->>'phase',s->>'stage';end if;
 s:=public.quest_v1('create',null,null,'solo',20,'easy');c:=s->>'code';s:=public.quest_v1('start',c,(s->>'token')::uuid);if jsonb_array_length(s->'players')<>1 then raise exception 'solo failed';end if;
end $$;
rollback;
