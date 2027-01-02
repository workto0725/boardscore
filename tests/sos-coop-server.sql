begin;
do $$
declare s jsonb; a jsonb; c text; tokens uuid[]:=array[]::uuid[]; t int; i int; station text; act text; blocked boolean;
begin
 s:=public.sos_v2('create',null,null,'test1',8,'normal');c:=s->>'code';tokens:=array_append(tokens,(s->>'token')::uuid);
 for i in 2..9 loop s:=public.sos_v2('join',c,null,'test'||i);tokens:=array_append(tokens,(s->>'token')::uuid);end loop;
 s:=public.sos_v2('start',c,tokens[1]);
 if s->>'phase'<>'play' then raise exception 'start failed';end if;
 a:=public.sos_v2('state',c,tokens[2]);if a->'private'<>'{}'::jsonb or a->>'module' is not null then raise exception 'private diagnosis leaked';end if;
 blocked:=false;begin perform public.sos_v2('action',c,tokens[4],null,8,'normal',1,'{"station":"cargo","action":"stock"}');exception when others then if sqlerrm='dependency not ready' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'cargo bypass';end if;
 blocked:=false;begin perform public.sos_v2('action',c,tokens[2],null,8,'normal',1,'{"station":"science","action":"report"}');exception when others then if sqlerrm='station not assigned' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'ownership bypass';end if;
 for t in 1..4 loop
  s:=public.sos_v2('action',c,tokens[1],null,8,'normal',t,'{"station":"science","action":"report"}');
  if s->>'module' is null then raise exception 'diagnosis not shared';end if;
  s:=public.sos_v2('action',c,tokens[2],null,8,'normal',t,'{"station":"engine","action":"charge"}');
  s:=public.sos_v2('request',c,tokens[3],null,8,'normal',t,'{"station":"repair"}');
  if not (s->>'requested')::boolean then raise exception 'request missing';end if;
  s:=public.sos_v2('action',c,tokens[4],null,8,'normal',t,'{"station":"cargo","action":"stock"}');
  s:=public.sos_v2('action',c,tokens[3],null,8,'normal',t,'{"station":"repair","action":"patch"}');
  s:=public.sos_v2('action',c,tokens[5],null,8,'normal',t,'{"station":"life","action":"oxygen"}');
  s:=public.sos_v2('action',c,tokens[6],null,8,'normal',t,'{"station":"med","action":"rest"}');
  s:=public.sos_v2('action',c,tokens[7],null,8,'normal',t,'{"station":"shield","action":"guard"}');
  s:=public.sos_v2('action',c,tokens[8],null,8,'normal',t,'{"station":"comms","action":"relay"}');
  for i in 1..9 loop s:=public.sos_v2('vote',c,tokens[i],null,8,'normal',t,'{"route":"fast"}');end loop;
  blocked:=false;begin perform public.sos_v2('action',c,tokens[9],null,8,'normal',t,'{"station":"nav","action":"safe"}');exception when others then if sqlerrm='route vote mismatch' then blocked:=true;else raise;end if;end;
  if not blocked then raise exception 'vote bypass';end if;
  s:=public.sos_v2('action',c,tokens[9],null,8,'normal',t,'{"station":"nav","action":"fast"}');
 end loop;
 if s->>'phase'<>'win' then raise exception 'cooperative victory failed %',s;end if;
 s:=public.sos_v2('create',null,null,'solo',8,'easy');c:=s->>'code';s:=public.sos_v2('start',c,(s->>'token')::uuid);
 if jsonb_array_length(s->'stations')<>9 or s->'private'='{}'::jsonb then raise exception 'solo failure';end if;
end $$;
rollback;
