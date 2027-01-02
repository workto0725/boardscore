-- Private room storage for cooperative party game.
create schema if not exists sync_party;
revoke all on schema sync_party from public,anon,authenticated;
create table if not exists sync_party.rooms(
 code text primary key,host uuid not null,phase text not null default 'lobby',
 rounds int not null,turn int not null default 0,seconds int not null,score int not null default 0,goal int not null,
 deck jsonb not null default '[]',groups jsonb not null default '{}',spotlight uuid,
 deadline timestamptz,revision bigint not null default 0,created_at timestamptz not null default now(),
 result jsonb not null default '{}',history jsonb not null default '[]',practice boolean not null default false
);
create table if not exists sync_party.players(
 code text references sync_party.rooms(code) on delete cascade,id uuid default gen_random_uuid(),token uuid not null,
 name text not null,slot int not null check(slot between 1 and 9),bot boolean not null default false,answer text,hint text,
 primary key(code,id),unique(code,token),unique(code,slot)
);
alter table sync_party.rooms enable row level security;
alter table sync_party.players enable row level security;
revoke all on all tables in schema sync_party from public,anon,authenticated;
create or replace function sync_party.bank() returns jsonb language sql immutable set search_path='' as $bank$ select '[{"mode": "same", "question": "밤 11시인데 출출하다. 모두가 주문할 야식은?", "options": ["🍗 치킨", "🍜 라면", "🍕 피자", "🍙 김밥"]}, {"mode": "same", "question": "복권 당첨이 아니라 하루 동안 초능력을 얻는다면?", "options": ["순간이동", "투명인간", "시간 멈추기", "마음 읽기"]}, {"mode": "same", "question": "무인 가게에서 딱 하나 무료로 가져갈 수 있다면?", "options": ["아이스크림", "과자", "음료수", "컵라면"]}, {"mode": "same", "question": "여행 첫날 갑자기 비가 온다. 가장 하고 싶은 것은?", "options": ["맛집 탐방", "카페", "숙소에서 쉬기", "쇼핑"]}, {"mode": "same", "question": "친구들과 자유 시간이 딱 2시간 생겼다.", "options": ["노래방", "보드게임", "영화", "카페"]}, {"mode": "same", "question": "사진을 찍을 때 모두가 취할 포즈는?", "options": ["손하트", "브이", "팔짱", "엄지척"]}, {"mode": "same", "question": "고민 없이 하루 동안 먹을 수 있는 음식은?", "options": ["떡볶이", "삼겹살", "초밥", "국수"]}, {"mode": "same", "question": "아무 계획 없이 떠나는 당일치기 여행지는?", "options": ["바다", "산", "놀이공원", "전통시장"]}, {"mode": "same", "question": "아침에 눈을 떴는데 휴일이다. 첫 행동은?", "options": ["다시 자기", "휴대폰 보기", "맛있는 아침", "산책"]}, {"mode": "same", "question": "모두 같은 색 옷을 입어야 한다면?", "options": ["검정", "흰색", "파랑", "초록"]}, {"mode": "same", "question": "동물 친구를 한 마리 데려올 수 있다면?", "options": ["강아지", "고양이", "토끼", "수달"]}, {"mode": "same", "question": "일주일간 매일 하나만 즐길 수 있다면?", "options": ["음악", "웹툰", "영화", "게임"]}, {"mode": "predict", "question": "이 사람에게 가장 반가운 깜짝 선물은?", "options": ["맛있는 음식", "여행 상품권", "편지", "현금"]}, {"mode": "predict", "question": "아무도 모르게 하루 쉴 수 있다면 이 사람은?", "options": ["늦잠", "카페", "쇼핑", "산책"]}, {"mode": "predict", "question": "이 사람의 여행 스타일은?", "options": ["계획 철저", "즉흥 여행", "맛집 중심", "숙소 중심"]}, {"mode": "predict", "question": "이 사람은 길에서 강아지를 만나면?", "options": ["말을 건다", "사진 찍는다", "그냥 지나간다", "주인에게 인사"]}, {"mode": "predict", "question": "이 사람에게 더 어려운 것은?", "options": ["아침 일찍 일어나기", "휴대폰 내려놓기", "간식 참기", "일찍 자기"]}, {"mode": "predict", "question": "주말에 갑자기 연락하면 이 사람은?", "options": ["바로 나온다", "시간을 정한다", "전화부터 한다", "집에 있고 싶다"]}, {"mode": "predict", "question": "이 사람이 첫눈을 보면 가장 먼저 할 일은?", "options": ["사진 찍기", "창밖 보기", "밖으로 나가기", "친구에게 연락"]}, {"mode": "predict", "question": "이 사람이 새 취미로 고를 것은?", "options": ["요리", "운동", "그림", "악기"]}, {"mode": "predict", "question": "이 사람이 무대에 올라가야 한다면?", "options": ["노래", "춤", "개그", "사회"]}, {"mode": "predict", "question": "이 사람이 친구에게 가장 듣고 싶은 말은?", "options": ["고마워", "최고야", "괜찮아", "보고 싶어"]}, {"mode": "predict", "question": "이 사람이 잠깐만 시간을 멈출 수 있다면?", "options": ["잠자기", "여행 준비", "일 끝내기", "간식 먹기"]}, {"mode": "predict", "question": "이 사람은 식당에서 메뉴를 고를 때?", "options": ["항상 같은 메뉴", "새로운 메뉴", "인기 메뉴", "친구 따라"]}, {"mode": "split", "question": "축제에서 네 역할을 골고루 나눠 맡아야 한다.", "options": ["먹거리 담당", "무대 담당", "사진 담당", "정리 담당"]}, {"mode": "split", "question": "단체 여행에서 네 팀을 골고루 꾸리자.", "options": ["숙소 조사", "맛집 조사", "교통 조사", "놀거리 조사"]}, {"mode": "split", "question": "친구들과 카페를 연다. 역할을 골고루 선택하자.", "options": ["커피", "디저트", "홍보", "계산"]}, {"mode": "split", "question": "파티를 준비한다. 팀원을 골고루 배치하자.", "options": ["음식", "음악", "장식", "게임"]}, {"mode": "split", "question": "모두 영화 제작진이 된다. 네 역할을 나누자.", "options": ["배우", "감독", "작가", "촬영"]}, {"mode": "split", "question": "놀이공원에서 네 구역에 골고루 흩어지자.", "options": ["롤러코스터", "회전목마", "퍼레이드", "먹거리"]}, {"mode": "split", "question": "보물 찾기 팀을 네 가지 도구에 배치하자.", "options": ["지도", "나침반", "손전등", "가방"]}, {"mode": "split", "question": "우리 밴드에는 골고루 연주자가 필요하다.", "options": ["보컬", "기타", "드럼", "키보드"]}, {"mode": "split", "question": "오늘은 교실 축제다. 네 일을 나눠 하자.", "options": ["포스터", "간식", "진행", "사진"]}, {"mode": "split", "question": "동네 시장 체험 팀을 고르게 구성하자.", "options": ["과일", "분식", "공예", "꽃"]}, {"mode": "split", "question": "대형 피크닉 준비물을 맡자.", "options": ["돗자리", "음료", "음식", "게임"]}, {"mode": "split", "question": "우리는 코미디 공연단이다. 역할을 나누자.", "options": ["개그", "소품", "음향", "진행"]}, {"mode": "word", "question": "여름이면 가장 먼저 떠오르는 음식 하나는?", "options": ["수박", "냉면", "빙수", "아이스크림"]}, {"mode": "word", "question": "편의점 하면 가장 먼저 떠오르는 간식 하나는?", "options": ["삼각김밥", "라면", "과자", "핫바"]}, {"mode": "word", "question": "학교 운동장 하면 떠오르는 물건 하나는?", "options": ["축구공", "모래", "운동화", "철봉"]}, {"mode": "word", "question": "겨울 하면 가장 먼저 떠오르는 음식 하나는?", "options": ["붕어빵", "호빵", "어묵", "귤"]}, {"mode": "word", "question": "노란색 하면 가장 먼저 떠오르는 과일 하나는?", "options": ["바나나", "레몬", "참외", "파인애플"]}, {"mode": "word", "question": "동물원 하면 가장 먼저 떠오르는 동물 하나는?", "options": ["사자", "코끼리", "기린", "원숭이"]}, {"mode": "word", "question": "바다 하면 가장 먼저 떠오르는 물건 또는 생물 하나는?", "options": ["파도", "모래", "조개", "물고기"]}, {"mode": "word", "question": "빨간색 음식 하나를 떠올려 보자.", "options": ["사과", "딸기", "토마토", "고추"]}, {"mode": "word", "question": "생일 하면 떠오르는 음식 하나는?", "options": ["케이크", "미역국", "치킨", "피자"]}, {"mode": "word", "question": "분식집 하면 떠오르는 메뉴 하나는?", "options": ["떡볶이", "김밥", "순대", "튀김"]}, {"mode": "word", "question": "비 오는 날 가장 먼저 떠오르는 물건 하나는?", "options": ["우산", "장화", "우비", "빗물"]}, {"mode": "word", "question": "봄 하면 떠오르는 꽃 하나는?", "options": ["벚꽃", "개나리", "진달래", "튤립"]}, {"mode": "pair", "question": "파트너와 동시에 고르기. 둘이 먹을 디저트는?", "options": ["아이스크림", "케이크", "쿠키", "빙수"]}, {"mode": "pair", "question": "파트너와 같은 동물을 고르면 성공.", "options": ["🐼 판다", "🦊 여우", "🐱 고양이", "🐶 강아지"]}, {"mode": "pair", "question": "파트너와 같은 여행 교통수단을 고르자.", "options": ["기차", "버스", "자동차", "비행기"]}, {"mode": "pair", "question": "함께 고를 영화 장르는?", "options": ["코미디", "모험", "판타지", "로맨스"]}, {"mode": "pair", "question": "파트너와 같은 과일을 고르자.", "options": ["딸기", "수박", "포도", "복숭아"]}, {"mode": "pair", "question": "파트너와 같은 휴일 활동은?", "options": ["산책", "맛집", "게임", "늦잠"]}, {"mode": "pair", "question": "둘이 함께 고를 간식은?", "options": ["팝콘", "초콜릿", "감자칩", "젤리"]}, {"mode": "pair", "question": "파트너와 같은 계절을 선택하자.", "options": ["봄", "여름", "가을", "겨울"]}, {"mode": "pair", "question": "둘이 받을 선물의 색은?", "options": ["분홍", "노랑", "보라", "민트"]}, {"mode": "pair", "question": "파트너와 같은 소리를 고르자.", "options": ["빗소리", "파도 소리", "새소리", "장작 소리"]}, {"mode": "pair", "question": "파트너와 같은 별명을 고르자.", "options": ["감자", "콩떡", "왕만두", "토스트"]}, {"mode": "pair", "question": "둘이 카페에서 같은 메뉴를 고르자.", "options": ["아메리카노", "라떼", "주스", "차"]}, {"mode": "one", "question": "첫 번째로 춤을 출 사람은 딱 한 명이면 된다.", "options": ["춤출게!", "박수칠게"]}, {"mode": "one", "question": "식당에서 주문 대표가 한 명만 필요하다.", "options": ["내가 주문!", "기다릴게"]}, {"mode": "one", "question": "한 명만 마이크를 잡고 노래를 시작해야 한다.", "options": ["내가 시작!", "응원할게"]}, {"mode": "one", "question": "단체 사진에서 딱 한 명만 재미있는 표정을 짓는다.", "options": ["내가 웃길게", "평범한 표정"]}, {"mode": "one", "question": "딱 한 명만 무대에 올라가 한마디를 한다.", "options": ["내가 올라갈게", "관객할게"]}, {"mode": "one", "question": "퀴즈 대회에서 답변 대표 한 명을 정해야 한다.", "options": ["내가 대표!", "뒤에서 응원"]}, {"mode": "one", "question": "피크닉에서 마지막 과자 하나를 먹을 사람이 한 명 필요하다.", "options": ["내가 먹을게", "양보할게"]}, {"mode": "one", "question": "한 명만 여행의 깜짝 일정 담당자가 되어야 한다.", "options": ["내가 맡을게", "따라갈게"]}, {"mode": "one", "question": "친구 생일에 딱 한 명만 축하 노래를 먼저 부른다.", "options": ["내가 시작!", "같이 부를게"]}, {"mode": "one", "question": "한 명만 단체 채팅방에 첫 인사를 남긴다.", "options": ["내가 인사!", "기다릴게"]}, {"mode": "one", "question": "한 명만 다음 게임의 사회자가 된다.", "options": ["내가 진행!", "참가할게"]}, {"mode": "one", "question": "팀에서 한 사람만 웃긴 별명을 공개한다.", "options": ["내가 공개!", "지켜볼게"]}, {"mode": "hint", "question": "힌트를 한마디씩 낸 뒤 같은 메뉴를 골라 보자.", "options": ["햄버거", "치킨", "피자", "떡볶이"]}, {"mode": "hint", "question": "힌트를 보고 같은 여행 목적지를 고르자.", "options": ["제주", "부산", "서울", "경주"]}, {"mode": "hint", "question": "힌트를 보고 같은 동물을 골라 보자.", "options": ["호랑이", "기린", "돌고래", "펭귄"]}, {"mode": "hint", "question": "힌트를 보고 모두 같은 파티 소품을 고르자.", "options": ["풍선", "케이크", "모자", "폭죽"]}, {"mode": "hint", "question": "힌트를 보고 같은 주말 놀이를 고르자.", "options": ["등산", "영화", "노래방", "보드게임"]}, {"mode": "hint", "question": "힌트를 붙여 모두 같은 디저트 선택에 도전!", "options": ["아이스크림", "마카롱", "빙수", "와플"]}, {"mode": "hint", "question": "한마디 힌트로 같은 날씨를 골라 보자.", "options": ["맑음", "비", "눈", "바람"]}, {"mode": "hint", "question": "한마디 힌트로 미래의 공통 취미를 정하자.", "options": ["요리", "그림", "운동", "사진"]}, {"mode": "hint", "question": "힌트로 같은 색을 골라 보자.", "options": ["빨강", "파랑", "노랑", "초록"]}, {"mode": "hint", "question": "한마디로 우리 팀의 공통 별명을 정하자.", "options": ["오리", "감자", "찹쌀떡", "토마토"]}, {"mode": "hint", "question": "힌트를 보고 모두 같은 계절을 고르자.", "options": ["봄", "여름", "가을", "겨울"]}, {"mode": "hint", "question": "한마디 힌트로 오늘의 단체 간식을 정하자.", "options": ["붕어빵", "팝콘", "과일", "쿠키"]}]'::jsonb; $bank$;
create or replace function sync_party.norm(v text) returns text language sql immutable set search_path='' as $$ select lower(regexp_replace(btrim(coalesce(v,'')), '[[:space:][:punct:]]', '', 'g')); $$;
revoke all on all functions in schema sync_party from public,anon,authenticated;

create or replace function public.sync_v1(p_op text,p_code text default null,p_token uuid default null,p_name text default null,p_rounds int default 12,p_turn int default null,p_data jsonb default '{}')
returns jsonb language plpgsql security definer set search_path='' as $$
declare r sync_party.rooms%rowtype; me sync_party.players%rowtype; x sync_party.players%rowtype;
 tok uuid; n int; sl int; i int; modev text; q jsonb; mode_order text[]:=array['same','predict','split','word','pair','one','hint']; opts jsonb;
 assembled jsonb:='[]'; chosen jsonb; answer_v text; hint_v text; norm_v text; newround boolean:=false; changed boolean:=false;
 reveal_now boolean:=false; answered int; hinted int; hits int; pts int; total_g int; minc int; maxc int; distinctc int; target_ans text;
 explanation text; playersj jsonb; groupj jsonb; botchoice text;
begin
 if p_op is null or p_op not in ('create','join','state','start','leave','hint','answer','next') then raise exception 'invalid operation';end if;
 if p_op in ('create','join') and length(btrim(coalesce(p_name,''))) not between 1 and 20 then raise exception 'name required';end if;
 if p_op='create' then
  if p_rounds is null or p_rounds not in (12,18,24) then raise exception 'invalid rounds';end if;
  tok:=gen_random_uuid();
  insert into sync_party.rooms(code,host,rounds,seconds,goal)
  values('T1'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)),tok,p_rounds,case p_rounds when 12 then 65 when 18 then 85 else 105 end,ceil(p_rounds*1.6)::int) returning * into r;
  insert into sync_party.players(code,token,name,slot) values(r.code,tok,btrim(p_name),1);changed:=true;
 else
  select * into r from sync_party.rooms where code=upper(btrim(p_code)) and created_at>now()-interval '2 days' for update;
  if not found then raise exception 'room not found or expired';end if;
  if p_op='join' then
   if r.phase<>'lobby' then raise exception 'game already started';end if;
   select count(*) into n from sync_party.players where code=r.code;
   if n>=9 then raise exception 'room full';end if;
   select min(k) into sl from generate_series(1,9) k where not exists(select 1 from sync_party.players where code=r.code and slot=k);
   tok:=gen_random_uuid();insert into sync_party.players(code,token,name,slot) values(r.code,tok,btrim(p_name),sl);changed:=true;
  else tok:=p_token;end if;
 end if;
 select * into me from sync_party.players where code=r.code and token=tok and not bot;
 if not found then raise exception 'invalid player session';end if;
 select count(*) into n from sync_party.players where code=r.code;
 if p_op='leave' then
  if r.phase<>'lobby' then raise exception 'game already started';end if;
  delete from sync_party.players where code=r.code and id=me.id;
  if n=1 then delete from sync_party.rooms where code=r.code;
  elsif r.host=tok then update sync_party.rooms set host=(select token from sync_party.players where code=r.code order by slot limit 1),revision=revision+1 where code=r.code;
  else update sync_party.rooms set revision=revision+1 where code=r.code;end if;
  return jsonb_build_object('left',true);
 end if;
 if p_op='start' then
  if r.phase<>'lobby' or r.host<>tok then raise exception 'host only';end if;
  if n=1 then
   if coalesce(p_data->>'practice','false')<>'true' then raise exception 'need players';end if;
   for i in 2..4 loop insert into sync_party.players(code,token,name,slot,bot) values(r.code,gen_random_uuid(),(array['연습 친구 콩이','연습 친구 모찌','연습 친구 밤이'])[i-1],i,true);end loop;
   n:=4;r.practice:=true;
  end if;
  for i in 1..r.rounds loop
   modev:=mode_order[1+mod(i-1,7)];
   select qrow.item into chosen from jsonb_array_elements(sync_party.bank()) qrow(item) where qrow.item->>'mode'=modev and not exists(select 1 from jsonb_array_elements(assembled) a(prior_item) where a.prior_item->>'question'=qrow.item->>'question') order by random() limit 1;
   if chosen is null then raise exception 'question bank exhausted';end if;
   assembled:=assembled||jsonb_build_array(chosen);
  end loop;
  r.deck:=assembled;r.turn:=1;newround:=true;
 elsif p_op='next' then
  if r.phase<>'reveal' or p_turn is distinct from r.turn then raise exception 'round changed';end if;
  if r.host<>tok and now()<r.deadline then raise exception 'host only';end if;
  if r.turn>=r.rounds then r.phase:='finished';changed:=true;
  else r.turn:=r.turn+1;newround:=true;end if;
 elsif p_op in ('hint','answer') then
  if p_turn is distinct from r.turn or r.deadline<=now() then raise exception 'round changed';end if;
  q:=r.deck->(r.turn-1);modev:=q->>'mode';opts:=q->'options';
  if p_op='hint' then
   if r.phase<>'hint' or me.hint is not null then raise exception 'already submitted';end if;
   hint_v:=btrim(coalesce(p_data->>'hint',''));norm_v:=sync_party.norm(hint_v);
   if length(hint_v) not between 1 and 12 or norm_v='' or exists(select 1 from jsonb_array_elements_text(opts) val where sync_party.norm(val)=norm_v) then raise exception 'invalid hint';end if;
   update sync_party.players set hint=hint_v where code=r.code and id=me.id;changed:=true;
  else
   if r.phase<>'play' or me.answer is not null then raise exception 'already submitted';end if;
   answer_v:=btrim(coalesce(p_data->>'answer',''));
   if modev='word' then
    if length(answer_v) not between 1 and 16 or sync_party.norm(answer_v)='' then raise exception 'invalid answer';end if;
   elsif not(opts ? answer_v) then raise exception 'invalid answer';end if;
   update sync_party.players set answer=answer_v where code=r.code and id=me.id;changed:=true;
  end if;
 end if;
 if newround then
  q:=r.deck->(r.turn-1);modev:=q->>'mode';opts:=q->'options';r.result:='{}';r.groups:='{}';r.spotlight:=null;
  update sync_party.players set answer=null,hint=null where code=r.code;
  if modev='predict' then
   select id into r.spotlight from sync_party.players where code=r.code and (not r.practice or not bot) order by slot offset mod(r.turn/7,case when r.practice then 1 else n end) limit 1;
  elsif modev='pair' then
   select jsonb_object_agg(id::text,least((rn-1)/2+1,n/2)) into r.groups from(select id,row_number() over(order by random())::int rn from sync_party.players where code=r.code) pairs;
  end if;
  if modev='hint' then
   r.phase:='hint';r.deadline:=now()+interval '25 seconds';
   update sync_party.players set hint='느낌대로!' where code=r.code and bot;
  else
   r.phase:='play';r.deadline:=now()+make_interval(secs=>r.seconds);
   for x in select * from sync_party.players where code=r.code and bot loop
    botchoice:=opts->>floor(random()*jsonb_array_length(opts))::int;
    update sync_party.players set answer=botchoice where code=r.code and id=x.id;
   end loop;
  end if;
  changed:=true;
 end if;
 if r.phase='hint' then
  select count(*) into hinted from sync_party.players where code=r.code and hint is not null;
  if hinted=n or r.deadline<=now() then
   r.phase:='play';r.deadline:=now()+make_interval(secs=>r.seconds);q:=r.deck->(r.turn-1);opts:=q->'options';
   for x in select * from sync_party.players where code=r.code and bot loop
    botchoice:=opts->>floor(random()*jsonb_array_length(opts))::int;
    update sync_party.players set answer=botchoice where code=r.code and id=x.id;
   end loop;
   changed:=true;
  end if;
 end if;
 if r.phase='play' then
  select count(*) into answered from sync_party.players where code=r.code and answer is not null;
  reveal_now:=answered=n or now()>=r.deadline;
 end if;
 if reveal_now then
  q:=r.deck->(r.turn-1);modev:=q->>'mode';opts:=q->'options';pts:=0;hits:=0;
  case modev
   when 'predict' then
    select answer into target_ans from sync_party.players where code=r.code and id=r.spotlight;
    select count(*) into hits from sync_party.players where code=r.code and id<>r.spotlight and answer=target_ans;
    pts:=case when hits=n-1 then 3 when hits*2>=n-1 then 2 when hits>0 then 1 else 0 end;
    explanation:=hits||'/'||(n-1)||'명이 주인공의 마음을 맞혔어요!';
   when 'split' then
    select min(c),max(c),count(*) filter(where c>0) into minc,maxc,distinctc from(select (select count(*) from sync_party.players p where p.code=r.code and p.answer=val) c from jsonb_array_elements_text(opts) val) sub;
    pts:=case when maxc-minc<=1 and answered=n then 3 when maxc-minc<=2 and answered=n then 2 when distinctc>=2 then 1 else 0 end;
    explanation:='배치된 팀 수 '||distinctc||'/'||jsonb_array_length(opts)||' · 가장 많은 팀 '||maxc||'명 / 가장 적은 팀 '||minc||'명';
   when 'one' then
    select count(*) into hits from sync_party.players where code=r.code and answer=opts->>0;
    pts:=case when hits=1 and answered=n then 3 when hits<=2 and answered=n then 1 else 0 end;
    explanation:='용감하게 나선 사람은 '||hits||'명! 딱 한 명이면 성공.';
   when 'pair' then
    select count(*),count(*) filter(where fullgroup and sameanswer) into total_g,hits from(
     select count(answer)=count(*) fullgroup,count(distinct answer)=1 sameanswer from sync_party.players where code=r.code group by r.groups->>(id::text)
    ) pairresults;
    pts:=case when hits=total_g then 3 when hits*2>=total_g then 2 when hits>0 then 1 else 0 end;
    explanation:=hits||'/'||total_g||'팀의 마음이 통했어요!';
   else
    select coalesce(max(c),0) into hits from(select count(*) c from sync_party.players where code=r.code and answer is not null group by case when modev='word' then sync_party.norm(answer) else answer end) grouped;
    pts:=case when hits=n then 3 when hits*4>=n*3 then 2 when hits*2>n then 1 else 0 end;
    explanation:=hits||'/'||n||'명이 같은 답을 골랐어요!';
  end case;
  r.score:=r.score+pts;
  r.result:=jsonb_build_object('points',pts,'summary',explanation,'answered',answered);
  r.history:=r.history||jsonb_build_array(jsonb_build_object('turn',r.turn,'mode',modev,'question',q->>'question','points',pts));
  r.phase:='reveal';r.deadline:=now()+interval '30 seconds';changed:=true;
 end if;
 if changed then
  update sync_party.rooms set phase=r.phase,turn=r.turn,score=r.score,deck=r.deck,groups=r.groups,spotlight=r.spotlight,deadline=r.deadline,result=r.result,history=r.history,practice=r.practice,revision=revision+1 where code=r.code returning * into r;
 end if;
 select * into me from sync_party.players where code=r.code and token=tok;
 q:=r.deck->(greatest(1,r.turn)-1);
 select jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'slot',p.slot,'bot',p.bot,'submitted',p.answer is not null,'hinted',p.hint is not null,'group',r.groups->>(p.id::text),
 'answer',case when r.phase in ('reveal','finished') or p.id=me.id then p.answer else null end,
 'hint',case when r.phase in ('play','reveal','finished') or p.id=me.id then p.hint else null end) order by p.slot) into playersj from sync_party.players p where p.code=r.code;
 return jsonb_build_object('code',r.code,'token',tok,'host',r.host=tok,'phase',r.phase,'rounds',r.rounds,'turn',r.turn,'score',r.score,'goal',r.goal,'deadline',r.deadline,'revision',r.revision,'mode',q->>'mode','question',q->>'question','options',case when q->>'mode'='word' then '[]'::jsonb else q->'options' end,'spotlight',r.spotlight,
 'result',r.result,'history',r.history,'practice',r.practice,'players',playersj,'me',jsonb_build_object('id',me.id,'answer',me.answer,'hint',me.hint,'group',r.groups->>(me.id::text)));
end;$$;
revoke all on function public.sync_v1(text,text,uuid,text,int,int,jsonb) from public;
grant execute on function public.sync_v1(text,text,uuid,text,int,int,jsonb) to anon,authenticated;
