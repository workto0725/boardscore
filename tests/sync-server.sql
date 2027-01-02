begin;
do $$
declare s jsonb; a jsonb; c text; ts uuid[]:=array[]::uuid[]; ids uuid[]:=array[]::uuid[]; i int; t int; modev text; ans text; groupv text; blocked boolean;
begin
 s:=public.sync_v1('create',null,null,'test1',12);c:=s->>'code';ts:=array_append(ts,(s->>'token')::uuid);ids:=array_append(ids,(s->'me'->>'id')::uuid);
 for i in 2..8 loop s:=public.sync_v1('join',c,null,'test'||i);ts:=array_append(ts,(s->>'token')::uuid);ids:=array_append(ids,(s->'me'->>'id')::uuid);end loop;
 s:=public.sync_v1('start',c,ts[1]);if s->>'phase'<>'play' then raise exception 'start failed';end if;
 for t in 1..12 loop
  modev:=s->>'mode';
  if modev='hint' then
   if s->>'phase'<>'hint' then raise exception 'hint phase missing';end if;
   blocked:=false;begin perform public.sync_v1('hint',c,ts[1],null,12,t,jsonb_build_object('hint',s->'options'->>0));exception when others then if sqlerrm='invalid hint' then blocked:=true;else raise;end if;end;
   if not blocked then raise exception 'direct hint accepted';end if;
   for i in 1..8 loop s:=public.sync_v1('hint',c,ts[i],null,12,t,'{"hint":"행복"}');end loop;
   if s->>'phase'<>'play' or s->'players'->0->>'hint' is null then raise exception 'hint reveal failed';end if;
  end if;
  for i in 1..8 loop
   ans:=case modev when 'word' then case when i=1 then '붕어 빵!' else '붕어빵' end when 'split' then s->'options'->>mod(i-1,4) when 'one' then s->'options'->>case when i=1 then 0 else 1 end else s->'options'->>0 end;
   s:=public.sync_v1('answer',c,ts[i],null,12,t,jsonb_build_object('answer',ans));
   if i=1 then
    a:=public.sync_v1('state',c,ts[2]);
    if a->'players'->0->>'answer' is not null or not(a->'players'->0->>'submitted')::boolean then raise exception 'hidden answer leaked or status absent';end if;
   end if;
  end loop;
  if s->>'phase'<>'reveal' or (s->'result'->>'points')::int<>3 then raise exception 'round % % score failed: %',t,modev,s->'result';end if;
  s:=public.sync_v1('next',c,ts[1],null,12,t);
 end loop;
 if s->>'phase'<>'finished' or (s->>'score')::int<>36 then raise exception 'finish failed';end if;
 s:=public.sync_v1('create',null,null,'solo',12);c:=s->>'code';s:=public.sync_v1('start',c,(s->>'token')::uuid,null,12,null,'{"practice":true}');
 if jsonb_array_length(s->'players')<>4 or not(s->>'practice')::boolean then raise exception 'practice failed';end if;
 s:=public.sync_v1('answer',c,(s->>'token')::uuid,null,12,1,jsonb_build_object('answer',s->'options'->>0));
 if s->>'phase'<>'reveal' then raise exception 'practice reveal failed';end if;
end $$;
rollback;
