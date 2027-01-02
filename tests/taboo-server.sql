begin;
do $$
declare s jsonb; a jsonb; c text; ts uuid[]:=array[]::uuid[]; ids uuid[]:=array[]::uuid[]; i int; reportid text; blocked boolean;
begin
 s:=public.taboo_v1('create',null,null,'test1',3,3);c:=s->>'code';ts:=array_append(ts,(s->>'token')::uuid);ids:=array_append(ids,(s->'me'->>'id')::uuid);
 for i in 2..8 loop s:=public.taboo_v1('join',c,null,'test'||i);ts:=array_append(ts,(s->>'token')::uuid);ids:=array_append(ids,(s->'me'->>'id')::uuid);end loop;
 s:=public.taboo_v1('start',c,ts[1]);
 if s->>'phase'<>'play' or s->'me'->>'word' is not null or s->'players'->0->>'word' is not null or s->'players'->1->>'word' is null then raise exception 'hidden word failed';end if;
 if (select count(distinct word) from taboo_private.players where code=c)<>8 then raise exception 'duplicate taboo';end if;
 for i in 2..8 loop
  s:=public.taboo_v1('report',c,ts[1],null,3,3,1,jsonb_build_object('target',ids[i]));reportid:=s->'pending'->>'id';
  if i=2 then
   blocked:=false;begin perform public.taboo_v1('confirm',c,ts[1],null,3,3,1,jsonb_build_object('id',reportid));exception when others then if sqlerrm='need witness' then blocked:=true;else raise;end if;end;
   if not blocked then raise exception 'self-confirm allowed';end if;
   a:=public.taboo_v1('state',c,ts[2]);if a->'me'->>'word' is not null then raise exception 'pending word leak';end if;
   s:=public.taboo_v1('dispute',c,ts[2],null,3,3,1,jsonb_build_object('id',reportid));
   s:=public.taboo_v1('confirm',c,ts[3],null,3,3,1,jsonb_build_object('id',reportid));
  else s:=public.taboo_v1('confirm',c,ts[i],null,3,3,1,jsonb_build_object('id',reportid));end if;
  a:=public.taboo_v1('state',c,ts[i]);if (a->'me'->>'alive')::boolean or a->'me'->>'word' is null then raise exception 'elimination failed';end if;
 end loop;
 if s->>'phase'<>'reveal' or (s->'players'->0->>'score')::int<>1 then raise exception 'round winner failed';end if;
 s:=public.taboo_v1('next',c,ts[1],null,3,3,1);
 if (s->>'turn')::int<>2 or s->>'phase'<>'play' or s->'me'->>'word' is not null then raise exception 'next round failed';end if;
 if (select cardinality(used_words) from taboo_private.rooms where code=c)<>16 then raise exception 'new words failed';end if;
 update taboo_private.rooms set deadline=now()-interval '1 second' where code=c;
 s:=public.taboo_v1('state',c,ts[1]);if s->>'phase'<>'reveal' or (s->'players'->0->>'score')::int<>2 then raise exception 'timeout failed';end if;
 s:=public.taboo_v1('create',null,null,'solo',3,3);c:=s->>'code';s:=public.taboo_v1('start',c,(s->>'token')::uuid,null,3,3,null,'{"practice":true}');
 if jsonb_array_length(s->'players')<>4 then raise exception 'practice failed';end if;
end $$;
rollback;
