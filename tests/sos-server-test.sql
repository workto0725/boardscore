-- Integration checks. All temporary rooms are rolled back.
begin;
do $$ declare a jsonb;b jsonb;c text;rid uuid;tokens uuid[]:=array[]::uuid[];i int;d int;jump text;hz text;cal jsonb;begin
a:=public.sos_v1('create',null,null,'P1',8,'normal');c:=a->>'code';tokens:=array_append(tokens,(a->>'token')::uuid);
for i in 2..9 loop b:=public.sos_v1('join',c,null,'P'||i);tokens:=array_append(tokens,(b->>'token')::uuid);end loop;
begin b:=public.sos_v1('join',c,null,'overflow');raise exception 'overflow allowed';exception when others then if sqlerrm<>'room full' then raise;end if;end;
a:=public.sos_v1('start',c,tokens[1]);if jsonb_array_length(a->'stations')<>9 or not(a->'clues'?'A') or (a->'clues'?'B') then raise exception 'station/clue error';end if;
b:=public.sos_v1('state',c,tokens[6]);if not(b->'clues'?'B') or (b->'clues'?'A') then raise exception 'private clue leak';end if;
begin b:=public.sos_v1('action',c,tokens[1],null,8,'normal',1,'{"station":"engine","action":"charge"}');raise exception 'unauthorized';exception when others then if sqlerrm<>'station not assigned' then raise;end if;end;
select id into rid from sos_private.rooms where code=c;
 b:=public.sos_v1('state',c,tokens[2]);if not(b->'tasks'?'engine') or (b->'tasks'?'life') then raise exception 'private calibration leak';end if;
 begin b:=public.sos_v1('action',c,tokens[2],null,8,'normal',1,'{"station":"engine","action":"charge","cal":0}');raise exception 'wrong calibration accepted';exception when others then if sqlerrm<>'calibration mismatch' then raise;end if;end;
for d in 1..8 loop
 select code_a::text||code_b::text||code_c::text,hazard,calibration into jump,hz,cal from sos_private.rooms where id=rid;
 b:=public.sos_v1('signal',c,tokens[6],null,8,'normal',d,jsonb_build_object('station','science','digit',substr(jump,2,1)::int));
 a:=public.sos_v1('state',c,tokens[1]);if a->'signals'->>'B'<>substr(jump,2,1) then raise exception 'signal failed';end if;
 b:=public.sos_v1('action',c,tokens[2],null,8,'normal',d,jsonb_build_object('station','engine','action','charge','cal',cal->>'engine'));
 b:=public.sos_v1('action',c,tokens[3],null,8,'normal',d,jsonb_build_object('station','life','action','recycle','cal',cal->>'life'));
 b:=public.sos_v1('action',c,tokens[4],null,8,'normal',d,jsonb_build_object('station','repair','action','salvage','cal',cal->>'repair'));
 b:=public.sos_v1('action',c,tokens[5],null,8,'normal',d,jsonb_build_object('station','cargo','action','parts','cal',cal->>'cargo'));
 b:=public.sos_v1('action',c,tokens[6],null,8,'normal',d,jsonb_build_object('station','science','action',case when hz='quiet' then 'scan' else 'analyze' end));
 b:=public.sos_v1('action',c,tokens[7],null,8,'normal',d,jsonb_build_object('station','comms','action',case when d<=3 then 'beacon' else 'support' end));
 b:=public.sos_v1('action',c,tokens[8],null,8,'normal',d,jsonb_build_object('station','shield','action','brace','cal',cal->>'shield'));
 b:=public.sos_v1('action',c,tokens[9],null,8,'normal',d,jsonb_build_object('station','med','action','heal','cal',cal->>'med'));
 b:=public.sos_v1('action',c,tokens[1],null,8,'normal',d,jsonb_build_object('station','nav','action','safe','code',jump));
 if d<8 and b->>'turn'<>(d+1)::text then raise exception 'advance failed %',b;end if;
end loop;
if b->>'phase'<>'win' then raise exception 'cooperative win failed %',b;end if;
a:=public.sos_v1('create',null,null,'solo',8,'easy');c:=a->>'code';a:=public.sos_v1('start',c,(a->>'token')::uuid);
if jsonb_array_length(a->'stations')<>9 or not(a->'clues'?'A' and a->'clues'?'B' and a->'clues'?'C') then raise exception 'solo failure';end if;
end $$;
rollback;
