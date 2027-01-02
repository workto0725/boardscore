-- Spaceship SOS: independent 1-9 player cooperative party game.
create schema if not exists sos_private;
revoke all on schema sos_private from public,anon,authenticated;
create table if not exists sos_private.rooms(
 id uuid primary key default gen_random_uuid(),code text not null unique,host uuid not null,
 phase text not null default 'lobby' check(phase in ('lobby','play','win','lose')),
 rounds int not null check(rounds in (8,12,16)), seconds int not null,
 difficulty text not null check(difficulty in ('easy','normal','hard')), turn int not null default 0,
 deadline timestamptz, power int not null default 7,oxygen int not null default 8,hull int not null default 8,
 fuel int not null default 6,parts int not null default 3,shield int not null default 1,crew int not null default 6,
 distance int not null default 0,distance_goal int not null default 8,
 beacons int not null default 0,beacon_goal int not null default 3,
 hazard text not null default 'quiet',mitigated boolean not null default false,
 code_a int not null default 1,code_b int not null default 1,code_c int not null default 1,
 signals jsonb not null default '{}',logs jsonb not null default '[]',
 revision bigint not null default 0,created_at timestamptz not null default now()
);
create table if not exists sos_private.players(
 room uuid references sos_private.rooms(id) on delete cascade,id uuid default gen_random_uuid(),
 token uuid not null,name text not null check(char_length(name) between 1 and 24),
 slot int not null check(slot between 1 and 9),primary key(room,id),unique(room,token),unique(room,slot)
);
create table if not exists sos_private.stations(
 room uuid references sos_private.rooms(id) on delete cascade,
 station text not null check(station in ('nav','engine','life','repair','cargo','science','comms','shield','med')),
 owner uuid not null,used boolean not null default false,action text,
 primary key(room,station),foreign key(room,owner) references sos_private.players(room,id) on delete cascade
);
alter table sos_private.rooms add column if not exists calibration jsonb not null default '{}'::jsonb;
alter table sos_private.rooms enable row level security;
alter table sos_private.players enable row level security;
alter table sos_private.stations enable row level security;
revoke all on all tables in schema sos_private from anon,authenticated,public;

-- Stable per-round challenge bank. Each prompt has exactly one answer (1..6).
create or replace function sos_private.puzzle(p_digit int,p_kind int,p_turn int,p_difficulty text)
returns text language plpgsql immutable set search_path='' as $$
declare
 d int:=p_digit; k int:=mod(p_kind,12); f int; i int; j int:=0;
 bank jsonb:=$bank$[["우주 상식",[["우리가 살고 있는 행성은?","지구","화성","수성","금성","목성","토성"],["태양계에서 가장 큰 행성은?","목성","수성","지구","화성","금성","해왕성"],["지구의 자연 위성은?","달","태양","금성","화성","목성","수성"],["태양계 중심에 있는 별은?","태양","달","지구","토성","화성","목성"],["붉은 행성이라는 별명이 있는 행성은?","화성","금성","수성","토성","천왕성","목성"],["고리가 뚜렷하게 보이는 것으로 유명한 행성은?","토성","지구","수성","화성","금성","달"],["우주에서 지구를 공전하도록 만든 장치는?","인공위성","잠수함","기차","풍차","항공모함","자동차"],["별에서 오는 빛을 관측하는 장비는?","망원경","현미경","온도계","나침반","저울","풍속계"],["태양은 무엇에 해당할까?","항성","위성","행성","소행성","혜성","우주정거장"],["지구가 태양 주위를 도는 운동은?","공전","자전","증발","결빙","침전","반사"],["달 표면에 깊게 파인 둥근 구덩이를 무엇이라 할까?","충돌구","화산재","빙하","해구","오로라","구름"],["우주선 밖에서 활동할 때 입는 보호복은?","우주복","수영복","잠옷","교복","운동복","우비"]]],["기초 과학",[["얼음이 물로 변하는 현상은?","융해","응결","응고","증발","연소","침전"],["물이 수증기로 변하는 현상은?","증발","응고","융해","응결","반사","부식"],["물체를 지구 중심 방향으로 끌어당기는 힘은?","중력","마찰력","부력","탄성력","전기력","자기력"],["소리를 전달할 수 없는 곳은?","진공","공기","물","철","나무","유리"],["식물이 빛을 이용해 양분을 만드는 과정은?","광합성","호흡","소화","증발","침전","발효"],["자석의 N극과 N극을 가까이하면?","서로 밀어낸다","서로 끌어당긴다","항상 녹는다","빛을 낸다","소리가 사라진다","색이 바뀐다"],["물에 가라앉지 않고 떠오르게 하는 힘은?","부력","마찰력","자기력","중력","탄성력","전기력"],["빛이 거울에 부딪혀 되돌아오는 현상은?","반사","증발","응결","연소","흡수","응고"],["온도를 재는 기구는?","온도계","나침반","현미경","망원경","저울","초시계"],["사람의 호흡에 필요한 기체는?","산소","헬륨","네온","아르곤","수소","질소만 있는 공기"],["금속 숟가락이 뜨거운 물에서 따뜻해지는 주요 열 전달 방식은?","전도","반사","응결","증발","자화","발효"],["전기가 잘 통하는 물질은?","구리","고무","마른 나무","플라스틱","유리","마른 종이"]]],["동식물",[["다음 중 포유류는?","돌고래","상어","문어","거북이","참치","개구리"],["다음 중 곤충은?","나비","지렁이","거미","달팽이","문어","게"],["다음 중 양서류는?","개구리","고양이","거북이","펭귄","상어","나비"],["식물이 땅에서 주로 물을 흡수하는 기관은?","뿌리","꽃잎","열매","꽃가루","씨앗","가시"],["알을 낳는 포유류는?","오리너구리","개","고양이","말","소","고래"],["다음 중 새에 해당하는 동물은?","펭귄","박쥐","돌고래","문어","거북이","악어"],["다음 중 식물을 주로 먹는 동물은?","기린","사자","호랑이","상어","늑대","독수리"],["거미의 다리는 몇 개일까?","8개","2개","4개","6개","10개","12개"],["다음 중 바다에 사는 동물은?","문어","기린","판다","사슴","낙타","두더지"],["나비의 애벌레가 성충이 되기 전에 거치는 단계는?","번데기","열매","포자","씨앗","새싹","껍질만 남은 알"],["꿀벌이 꽃에서 주로 모아 오는 것은?","꽃꿀","돌","모래","소금","나무껍질","얼음"],["다음 중 파충류는?","악어","개구리","고래","비둘기","거미","금붕어"]]],["우리말",[["'기쁘다'와 반대되는 뜻의 말은?","슬프다","즐겁다","행복하다","반갑다","신나다","유쾌하다"],["'매우 빠르다'와 비슷한 뜻의 말은?","신속하다","느긋하다","조용하다","무겁다","느리다","차갑다"],["다음 중 올바른 표기는?","며칠","몇일","몇칠","멏일","멸칠","며칠이틀"],["다음 중 의성어는?","쿵쿵","반짝반짝","살금살금","빙글빙글","울긋불긋","꾸벅꾸벅"],["'낮말은 새가 듣고 밤말은 쥐가 듣는다'의 교훈은?","말을 조심하자","낮에만 말하자","새를 키우자","밤에는 잠자자","쥐를 잡자","운동하자"],["'발이 넓다'라는 관용 표현의 의미는?","아는 사람이 많다","신발이 크다","걷는 속도가 빠르다","키가 크다","발을 다쳤다","멀리 여행했다"],["다음 중 올바른 표기는?","어떻게","어떡해가","어떻케","어뜩게","어떻해","어떡게"],["여러 사람이 조금씩 힘을 보태 큰 도움을 만든다는 한자성어는?","십시일반","청천벽력","우이독경","군계일학","좌불안석","동문서답"],["'비가 내리고 바람이 불었다'에서 날씨를 나타내는 명사는?","비","내리고","불었다","그리고","빠르게","아주"],["'아주 작은 일도 소홀히 하지 않는다'에 가까운 말은?","꼼꼼하다","게으르다","덜렁대다","성급하다","무심하다","대충하다"],["다른 사람의 의견을 듣지 않고 혼자 판단하여 결정하는 것을 무엇이라 할까?","독단","협동","배려","합의","협조","양보"],["'고양이가 야옹 울었다'에서 고양이 소리를 흉내 낸 말은?","야옹","고양이","울었다","가","에서","소리"]]],["영어",[["영어 'oxygen'의 뜻은?","산소","전력","연료","선체","위성","구름"],["영어 'planet'의 뜻은?","행성","별빛","로봇","망원경","구름","나침반"],["영어 'repair'의 뜻은?","수리하다","떠나다","먹다","잠자다","웃다","달리다"],["영어 'team'의 뜻은?","팀","온도","별","달","연료","날씨"],["영어 'water'의 뜻은?","물","불","바람","흙","빛","나무"],["영어 'moon'의 뜻은?","달","태양","지구","별자리","비","산"],["영어 'help'의 뜻은?","돕다","숨다","잊다","멈추다","부수다","던지다"],["영어 'danger'의 뜻은?","위험","평화","친구","기쁨","휴식","축제"],["영어 'return'의 뜻은?","돌아오다","달리다","떠나다","앉다","먹다","정렬하다"],["영어 'signal'의 뜻은?","신호","의자","모래","옷","장난감","구두"],["영어 'safe'의 뜻은?","안전한","차가운","큰","늦은","어두운","시끄러운"],["영어 'star'의 뜻은?","별","달","바다","산","불","돌"]]],["지리·문화",[["대한민국의 수도는?","서울","부산","대구","인천","광주","대전"],["일본의 수도는?","도쿄","오사카","교토","나라","고베","삿포로"],["프랑스의 수도는?","파리","런던","로마","마드리드","베를린","리스본"],["다음 중 아시아에 있는 나라는?","베트남","캐나다","프랑스","브라질","이집트","호주"],["다음 중 유럽에 있는 나라는?","이탈리아","대한민국","태국","멕시코","뉴질랜드","아르헨티나"],["세계에서 가장 넓은 대양은?","태평양","대서양","인도양","북극해","남극해","지중해"],["한글을 창제한 왕은?","세종","태조","정조","영조","광해군","고종"],["대한민국의 국화는?","무궁화","장미","해바라기","튤립","백합","수선화"],["피라미드로 유명한 나라는?","이집트","일본","캐나다","핀란드","필리핀","뉴질랜드"],["에펠탑이 있는 도시는?","파리","서울","도쿄","베이징","방콕","시드니"],["호주를 상징하는 동물로 널리 알려진 것은?","캥거루","기린","판다","북극곰","호랑이","라마"],["다음 중 우리나라의 전통 명절은?","추석","할로윈","발렌타인데이","부활절","블랙프라이데이","생일"]]],["생활 상식",[["시간을 정확하게 재는 물건은?","초시계","나침반","저울","온도계","망원경","거울"],["길을 찾을 때 방향을 알려 주는 도구는?","나침반","저울","계산기","빗자루","가위","온도계"],["물체의 질량을 재는 기구는?","저울","망원경","초시계","나침반","자석","스피커"],["소리 녹음에 사용하는 기기는?","마이크","모니터","프린터","키보드","마우스","선풍기"],["종이를 자르는 도구는?","가위","숟가락","자석","컵","칫솔","빗"],["사진을 찍는 기기는?","카메라","스피커","시계","저울","가위","전자레인지"],["나무에 못을 박을 때 사용하는 도구는?","망치","숟가락","솔","자","가위","필통"],["눈이 내릴 때 지면에 쌓이는 것은?","눈","모래","소금","종이","구리","기름"],["비가 올 때 몸을 가리는 도구는?","우산","망치","나침반","계산기","필통","지우개"],["다음 중 음식을 먹는 도구는?","젓가락","드라이버","망원경","마이크","자석","프린터"],["책의 내용을 찾기 위해 사용하는 것은?","목차","전원 버튼","온도계","우산","수도꼭지","바퀴"],["종이 위의 연필 글씨를 지우는 도구는?","지우개","가위","풀","색종이","자석","망치"]]],["분류·관찰",[["다음 중 악기가 아닌 것은?","우산","피아노","바이올린","기타","플루트","북"],["다음 중 과일이 아닌 것은?","감자","사과","배","포도","귤","복숭아"],["다음 중 대중교통에 해당하지 않는 것은?","냉장고","버스","지하철","기차","트램","여객선"],["다음 중 운동 종목이 아닌 것은?","양치질","축구","농구","배구","야구","수영"],["다음 중 색 이름이 아닌 것은?","망치","빨강","파랑","노랑","초록","보라"],["다음 중 날씨와 관련 없는 것은?","책장","눈","비","구름","바람","안개"],["다음 중 도형이 아닌 것은?","연필","원","삼각형","사각형","오각형","육각형"],["다음 중 바다와 관련 없는 것은?","피아노","파도","해변","조개","산호","배"],["다음 중 주방용품이 아닌 것은?","축구공","국자","냄비","프라이팬","도마","주걱"],["다음 중 학교에서 사용하는 문구류가 아닌 것은?","프라이팬","연필","지우개","자","필통","색연필"],["다음 중 전자기기가 아닌 것은?","고무줄","컴퓨터","휴대폰","텔레비전","태블릿","디지털 카메라"],["다음 중 보통 신발로 분류하지 않는 것은?","장갑","운동화","구두","슬리퍼","부츠","샌들"]]],["상황 판단·논리",[["규칙: 파란 열쇠는 창고, 노란 열쇠는 정비실을 연다. 창고에 들어가려면?","파란 열쇠","노란 열쇠","빨간 열쇠","초록 열쇠","흰 열쇠","검은 열쇠"],["A와 B는 같은 종류의 부품이다. A는 전자 부품이다. 확실한 것은?","B도 전자 부품이다","B는 식량이다","B는 물이다","B는 목재다","B는 의약품이다","B는 천이다"],["모든 별똥새는 파란색이다. 루루는 별똥새다. 확실한 것은?","루루는 파란색이다","루루는 빨간색이다","루루는 돌이다","루루는 투명하다","별똥새는 모두 흰색이다","루루는 색이 없다"],["어떤 물체가 자석에 붙고 금속이다. 다음 중 가장 알맞은 것은?","철못","나무막대","종이컵","유리병","고무공","면수건"],["모든 보라팀은 배지를 갖고 있다. 민수는 보라팀이다. 반드시 맞는 말은?","민수는 배지를 갖고 있다","민수는 배지가 없다","민수는 파란팀이다","민수는 우주복이 없다","모든 배지 소지자는 민수다","보라팀은 배지가 없다"],["상자에는 새 물건만 들어 있다. 상자에서 꺼낸 공에 대해 확실한 것은?","새 물건이다","낡은 물건이다","반드시 파란색이다","반드시 크다","금속이다","사라졌다"],["규칙: 삼각형 표시가 있는 상자에는 공구가 없다. 공구가 든 상자의 표시에 대해 확실한 것은?","삼각형이 아니다","반드시 삼각형이다","반드시 원이다","반드시 별이다","반드시 사각형이다","반드시 하트다"],["규칙: 빨간 카드는 불, 파란 카드는 물이다. 불에 대응하는 카드는?","빨간 카드","파란 카드","노란 카드","검은 카드","흰 카드","초록 카드"],["상자 A에는 물만, 상자 B에는 돌만 들어 있다. 물이 필요하면?","상자 A를 연다","상자 B를 연다","두 상자를 버린다","상자 B를 흔든다","돌을 물이라 부른다","아무 상자도 열지 않는다"],["규칙: 수리를 마친 우주선은 출발할 수 있다. 우리 우주선은 수리를 마쳤다. 확실한 것은?","출발할 수 있다","반드시 고장 났다","출발할 수 없다","우주선이 사라졌다","부품이 모두 없다","아직 수리하지 않았다"],["두 팀원이 같은 목표에 필요한 정보를 각각 갖고 있다. 해결 방법은?","서로 정보를 공유한다","각자 숨긴다","한쪽만 듣는다","정보를 모두 지운다","다른 목표로 바꾼다","서로 경쟁만 한다"],["규칙: 산소가 부족하면 생명유지실을 작동시킨다. 산소가 부족하다. 알맞은 행동은?","생명유지실을 작동시킨다","산소를 더 줄인다","생명유지실을 끈다","연료를 버린다","공조 장치를 숨긴다","아무것도 하지 않는다"]]],["그림·연상",[["🧊 얼음을 가장 잘 설명하는 말은?","얼어 있는 물","뜨거운 불","마른 모래","나무 조각","쇠못","연기"],["🌈 이 그림을 나타내는 말은?","무지개","번개","눈사람","구름","달","나무"],["🎻 이 악기의 이름은?","바이올린","피아노","플루트","트럼펫","북","하모니카"],["⚓ 선박에서 이 물건의 이름은?","닻","돛","망원경","노","바퀴","나침반"],["🐝 이 동물과 가장 관계있는 것은?","꿀","우유","감자","소금","돌","쌀"],["🦒 그림에 나온 동물은?","기린","코끼리","하마","사자","낙타","판다"],["☂️ 이 물건은 주로 언제 사용하는가?","비가 올 때","밥을 먹을 때","잠을 잘 때","연필을 깎을 때","노래를 부를 때","책을 쓸 때"],["🧭 이 기구를 사용하는 목적은?","방향을 찾기 위해","온도를 재기 위해","시간을 재기 위해","음식을 데우기 위해","종이를 자르기 위해","사진을 찍기 위해"],["🔭 이 기구는 무엇에 사용될까?","멀리 있는 물체 관측","음식 요리","손톱 자르기","물의 온도 측정","소리 녹음","바닥 청소"],["🛡️ 이 그림과 가장 관련 깊은 행동은?","방어","채집","요리","수면","연주","그리기"],["📡 이 장치는 무엇과 관련 깊은가?","신호 송수신","옷 세탁","과일 자르기","물 끓이기","신발 만들기","책 제본"],["🧩 이 그림이 나타내는 활동은?","퍼즐 맞추기","수영","낚시","달리기","요리","노래"]]]]$bank$::jsonb;
 cat jsonb; questions jsonb; q jsonb; opts text[]:=array[]::text[];
begin
 if d is null or d not between 1 and 6 then raise exception 'invalid puzzle digit';end if;
 f:=case p_difficulty when 'easy' then 2+mod(p_turn,3) when 'hard' then 7+mod(p_turn,5) else 4+mod(p_turn,5) end;
 if k=0 then
  case mod(p_turn,3)
   when 0 then return '곱셈 회로: ? × '||f||' = '||(d*f);
   when 1 then return '덧셈 회로: ? + '||f||' = '||(d+f);
   else return '복합 계산: ('||(d*f+f*2)||' - '||(f*2)||') ÷ '||f||' = ?';
  end case;
 elsif k=1 then
  case mod(p_turn,3)
   when 0 then return '나눗셈 회로: '||(d*f)||' ÷ ? = '||f;
   when 1 then return '뺄셈 회로: '||(d+f)||' - '||f||' = ?';
   else return '비율 해독: ? : '||(d*3)||' = 1 : 3';
  end case;
 end if;
 cat:=bank->(k-2); questions:=cat->1;
 q:=questions->mod(p_turn*7+(k-2)*3+case p_difficulty when 'easy' then 0 when 'hard' then 5 else 2 end,jsonb_array_length(questions));
 for i in 1..6 loop
  if i=d then opts:=array_append(opts,q->>1);
  else opts:=array_append(opts,q->>(2+mod(j+mod(p_turn,5),5))); j:=j+1;
  end if;
 end loop;
 return '선택|'||(cat->>0)||'|'||(q->>0)||'|'||array_to_string(opts,'|');
end; $$;
revoke all on function sos_private.puzzle(int,int,int,text) from public,anon,authenticated;

-- Public RPC is a deliberately narrow guest capability API. Host/player tokens never enter public room data.
create or replace function public.sos_v1(p_op text,p_code text default null,p_token uuid default null,
 p_name text default null,p_rounds int default 8,p_difficulty text default 'normal',p_turn int default null,p_data jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 r sos_private.rooms%rowtype; me sos_private.players%rowtype; stn sos_private.stations%rowtype;
 tok uuid; n int; s int; i int; severity int; idx int; digit int; target_digit text; stationv text; act text; note text; v_name text;
 station_keys text[]:=array['nav','engine','life','repair','cargo','science','comms','shield','med'];
 station_names text[]:=array['항해','기관','생명유지','정비','물자','과학','통신','방어','의료'];
 hazards text[]:=array['meteor','leak','solar','ion','stress','quiet']; ids uuid[];
 playersj jsonb; stationsj jsonb; clues jsonb:='{}'::jsonb; tasks jsonb:='{}'::jsonb; tasktext text; digits text; t0 int; changed boolean:=false; missing int;
begin
 if p_op is null or p_op not in ('create','join','state','start','leave','action','signal') then raise exception 'invalid operation'; end if;
 if p_op in ('create','join') then v_name:=left(btrim(coalesce(p_name,'')),24);if v_name='' then raise exception 'name required';end if;end if;
 if p_op='create' then
  if p_rounds is null or p_rounds not in (8,12,16) or p_difficulty is null or p_difficulty not in ('easy','normal','hard') then raise exception 'invalid options';end if;
  tok:=gen_random_uuid();
  insert into sos_private.rooms(code,host,rounds,seconds,difficulty,distance_goal,beacon_goal,power,oxygen,hull,fuel,parts,crew)
   values('S1'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)),tok,p_rounds,case p_rounds when 8 then 150 when 12 then 180 else 210 end,p_difficulty,
    p_rounds+case p_difficulty when 'easy' then -2 when 'hard' then 2 else 0 end,
    greatest(2,p_rounds/3+case p_difficulty when 'easy' then 0 when 'hard' then 2 else 1 end),
    case p_difficulty when 'easy' then 9 when 'hard' then 5 else 7 end,case p_difficulty when 'easy' then 10 when 'hard' then 6 else 8 end,
    case p_difficulty when 'easy' then 10 when 'hard' then 6 else 8 end,case p_difficulty when 'easy' then 8 when 'hard' then 5 else 6 end,case p_difficulty when 'easy' then 4 else 3 end,6)
   returning * into r;
  insert into sos_private.players(room,token,name,slot) values(r.id,tok,v_name,1);changed:=true;
 else
  select * into r from sos_private.rooms where code=upper(btrim(p_code)) and created_at>now()-interval '2 days' for update;
  if not found then raise exception 'room not found or expired';end if;
  if p_op='join' then
   if r.phase<>'lobby' then raise exception 'game already started';end if;
   select count(*) into n from sos_private.players where room=r.id;
   if n>=9 then raise exception 'room full';end if;
   select min(k) into s from generate_series(1,9) k where not exists(select 1 from sos_private.players p where p.room=r.id and p.slot=k);
   tok:=gen_random_uuid();insert into sos_private.players(room,token,name,slot) values(r.id,tok,v_name,s);changed:=true;
  else tok:=p_token;end if;
 end if;
 select * into me from sos_private.players where room=r.id and token=tok;
 if not found then raise exception 'invalid player session';end if;
 if p_op='leave' then
  if r.phase='lobby' and r.host<>tok then delete from sos_private.players where room=r.id and id=me.id;update sos_private.rooms set revision=revision+1 where id=r.id;return jsonb_build_object('left',true);end if;
  raise exception 'cannot leave';
 end if;
 if p_op='start' then
  if r.phase<>'lobby' or r.host<>tok then raise exception 'host only in lobby';end if;
  select array_agg(id order by slot) into ids from sos_private.players where room=r.id;
  n:=array_length(ids,1);
  -- Nine stations assigned evenly; solo pilots all stations, never waits on imaginary humans.
  for i in 1..9 loop insert into sos_private.stations(room,station,owner) values(r.id,station_keys[i],ids[1+(i-1)%n]);end loop;
  r.phase:='play';r.turn:=1;r.deadline:=now()+make_interval(secs=>r.seconds);
  r.hazard:='meteor';r.mitigated:=false;
  r.code_a:=1+floor(random()*6)::int;r.code_b:=1+floor(random()*6)::int;r.code_c:=1+floor(random()*6)::int;
  select jsonb_object_agg(k,1+floor(random()*6)::int) into r.calibration from unnest(array['engine','life','repair','cargo','shield','med']) k;
  r.logs:=jsonb_build_array(jsonb_build_object('turn',1,'text','비상 귀환 시작! 운석대 접근 중.'));changed:=true;
 end if;
 -- A late packet cannot perform an action on the next turn.
 if p_op in ('action','signal') and r.phase='play' and p_turn=r.turn and now()<r.deadline then
  stationv:=p_data->>'station';act:=p_data->>'action';
  select * into stn from sos_private.stations where room=r.id and station=stationv and owner=me.id;
  if not found then raise exception 'station not assigned';end if;
  idx:=array_position(station_keys,stationv);
  if p_op='signal' then
   target_digit:=case stationv when 'nav' then 'A' when 'science' then 'B' when 'comms' then 'C' else null end;
   digit:=(p_data->>'digit')::int;
   if target_digit is null or digit is null or digit not between 1 and 6 then raise exception 'invalid signal';end if;
   r.signals:=jsonb_set(r.signals,array[target_digit],to_jsonb(digit),true);changed:=true;
  else
   if stn.used then raise exception 'station already used';end if;
   if act is distinct from 'pass' and r.calibration ? stationv and coalesce(p_data->>'cal','')<>r.calibration->>stationv then raise exception 'calibration mismatch';end if;
   note:=null;
   if act='pass' then note:='대기';
   elsif stationv='nav' and act in ('safe','fast') then
    digits:=coalesce(p_data->>'code','');if digits !~ '^[1-6]{3}$' then raise exception 'enter three digits';end if;
    if act='safe' then
     if r.power<2 or r.fuel<1 then raise exception 'not enough shared resources';end if;
    else
     if r.power<3 or r.fuel<2 or r.shield<1 then raise exception 'not enough shared resources';end if;
    end if;
    if digits<>(r.code_a::text||r.code_b::text||r.code_c::text) then
     r.power:=r.power-1;note:='항법 코드 오류 · 전력 -1 (이번 회차 점프 실패)';
    elsif act='safe' then
     r.power:=r.power-2;r.fuel:=r.fuel-1;r.distance:=r.distance+1;note:='안전 점프 성공 · 거리 +1';
    else r.power:=r.power-3;r.fuel:=r.fuel-2;r.shield:=r.shield-1;r.distance:=r.distance+2;note:='초광속 점프 성공 · 거리 +2';end if;
   elsif stationv='nav' and act='hold' then r.shield:=r.shield+1;note:='회피 기동 · 방어막 +1';
   elsif stationv='engine' and act='charge' then r.power:=r.power+5;note:='원자로 충전 · 전력 +5';
   elsif stationv='engine' and act='convert' then r.power:=r.power+3;r.fuel:=r.fuel+1;note:='연료 변환 · 전력 +3, 연료 +1';
   elsif stationv='life' and act='recycle' then
    if r.power<1 then raise exception 'not enough shared resources';end if;
    r.power:=r.power-1;r.oxygen:=r.oxygen+4;note:='산소 재생 · 산소 +4';
   elsif stationv='life' and act='reserve' then
    if r.parts<1 then raise exception 'not enough shared resources';end if;
    r.parts:=r.parts-1;r.oxygen:=r.oxygen+3;note:='비상 산소통 · 산소 +3';
   elsif stationv='repair' and act='patch' then
    if r.parts<1 then raise exception 'not enough shared resources';end if;
    r.parts:=r.parts-1;r.hull:=r.hull+4;note:='선체 수리 · 선체 +4';
   elsif stationv='repair' and act='salvage' then r.parts:=r.parts+1;r.hull:=r.hull+1;note:='잔해 회수 · 부품 +1, 선체 +1';
   elsif stationv='cargo' and act='fuel' then
    if r.power<1 then raise exception 'not enough shared resources';end if;
    r.power:=r.power-1;r.fuel:=r.fuel+3;note:='연료 회수 · 연료 +3';
   elsif stationv='cargo' and act='parts' then r.parts:=r.parts+2;note:='물자 조달 · 부품 +2';
   elsif stationv='science' and act='analyze' then
    if r.power<1 or r.mitigated or r.hazard='quiet' then raise exception 'cannot mitigate hazard';end if;
    r.power:=r.power-1;r.mitigated:=true;note:='위험 분석 · 이번 위기 무효화';
   elsif stationv='science' and act='scan' then r.parts:=r.parts+1;r.fuel:=r.fuel+1;note:='탐사 · 부품 +1, 연료 +1';
   elsif stationv='comms' and act='beacon' then
    if r.power<1 or r.beacons>=r.beacon_goal then raise exception 'cannot activate beacon';end if;
    r.power:=r.power-1;r.beacons:=r.beacons+1;note:='귀환 신호 송신 · 신호 +1';
   elsif stationv='comms' and act='support' then r.oxygen:=r.oxygen+1;r.fuel:=r.fuel+1;note:='구조 물자 수신 · 산소 +1, 연료 +1';
   elsif stationv='shield' and act='shield' then
    if r.power<1 then raise exception 'not enough shared resources';end if;
    r.power:=r.power-1;r.shield:=r.shield+3;note:='방어막 충전 · 방어막 +3';
   elsif stationv='shield' and act='brace' then r.shield:=r.shield+1;note:='방어 자세 · 방어막 +1';
   elsif stationv='med' and act='heal' then r.crew:=r.crew+3;note:='응급 치료 · 승무원 상태 +3';
   elsif stationv='med' and act='assist' then
    if r.crew<2 then raise exception 'not enough shared resources';end if;
    r.crew:=r.crew-1;r.power:=r.power+1;r.hull:=r.hull+1;note:='인력 지원 · 전력 +1, 선체 +1';
   else raise exception 'invalid station action';end if;
   r.power:=least(12,r.power);r.oxygen:=least(12,r.oxygen);r.hull:=least(12,r.hull);r.fuel:=least(12,r.fuel);
   r.parts:=least(8,r.parts);r.shield:=least(5,r.shield);r.crew:=least(8,r.crew);
   update sos_private.stations set used=true,action=act where room=r.id and station=stationv;
   r.logs:=jsonb_build_array(jsonb_build_object('turn',r.turn,'text',me.name||' · '||station_names[idx]||' · '||note))||r.logs;changed:=true;
  end if;
 end if;
 -- The round resolves once under a room row lock. Missing stations pass on timeout.
 if r.phase='play' and (now()>=r.deadline or not exists(select 1 from sos_private.stations where room=r.id and not used)) then
  if now()>=r.deadline then
   select count(*) into missing from sos_private.stations where room=r.id and not used;
   if missing>0 then r.logs:=jsonb_build_array(jsonb_build_object('turn',r.turn,'text','시간 종료: 미완료 구역 '||missing||'개는 대기 처리'))||r.logs;end if;
  end if;
  severity:=case r.difficulty when 'easy' then 2 when 'hard' then 4 else 3 end;
  if r.hazard='quiet' then note:='평온한 항해';
  elsif r.mitigated then note:='과학 분석으로 위기 극복!';
  elsif r.hazard='meteor' then
   if r.shield>=2 then r.shield:=r.shield-2;note:='방어막이 운석 충돌을 막았습니다.';
   else r.hull:=r.hull-severity;note:='운석 충돌 · 선체 -'||severity;end if;
  elsif r.hazard='leak' then r.oxygen:=r.oxygen-severity;note:='산소 누출 · 산소 -'||severity;
  elsif r.hazard='solar' then r.power:=r.power-severity;note:='태양 폭풍 · 전력 -'||severity;
  elsif r.hazard='ion' then r.fuel:=r.fuel-2;note:='이온 폭풍 · 연료 -2';
  else r.crew:=r.crew-severity;note:='극심한 피로 · 승무원 -'||severity;
  end if;
  r.oxygen:=greatest(0,r.oxygen-2);r.power:=greatest(0,r.power-1);r.hull:=greatest(0,r.hull);r.fuel:=greatest(0,r.fuel);r.crew:=greatest(0,r.crew-1);
  r.logs:=jsonb_build_array(jsonb_build_object('turn',r.turn,'text',note||' / 기본 유지: 산소 -2, 전력 -1, 승무원 -1'))||r.logs;
  if r.oxygen=0 or r.hull=0 or r.crew=0 then r.phase:='lose';r.deadline:=null;
  elsif r.distance>=r.distance_goal and r.beacons>=r.beacon_goal then r.phase:='win';r.deadline:=null;
  elsif r.turn>=r.rounds then r.phase:='lose';r.deadline:=null;
  else
   r.turn:=r.turn+1;r.deadline:=now()+make_interval(secs=>r.seconds);r.hazard:=hazards[1+floor(random()*6)::int];r.mitigated:=false;
   r.code_a:=1+floor(random()*6)::int;r.code_b:=1+floor(random()*6)::int;r.code_c:=1+floor(random()*6)::int;
  select jsonb_object_agg(k,1+floor(random()*6)::int) into r.calibration from unnest(array['engine','life','repair','cargo','shield','med']) k;r.signals:='{}';
   update sos_private.stations set used=false,action=null where room=r.id;
  end if;
  changed:=true;
 end if;
 if jsonb_array_length(r.logs)>60 then select jsonb_agg(value order by ordinality) into r.logs from jsonb_array_elements(r.logs) with ordinality where ordinality<=60;end if;
 if changed then
  update sos_private.rooms set phase=r.phase,turn=r.turn,deadline=r.deadline,power=r.power,oxygen=r.oxygen,hull=r.hull,fuel=r.fuel,parts=r.parts,shield=r.shield,crew=r.crew,
    distance=r.distance,distance_goal=r.distance_goal,beacons=r.beacons,beacon_goal=r.beacon_goal,hazard=r.hazard,mitigated=r.mitigated,code_a=r.code_a,code_b=r.code_b,code_c=r.code_c,calibration=r.calibration,signals=r.signals,logs=r.logs,revision=revision+1 where id=r.id returning * into r;
 end if;
 -- Clue texts are only returned to the station owner. Actual jump digits never leave the server.
 if r.phase='play' then
  for stn in select * from sos_private.stations where room=r.id and owner=me.id and r.calibration ? station loop
   digit:=(r.calibration->>stn.station)::int;
   tasktext:=sos_private.puzzle(digit,mod(r.turn*5+array_position(station_keys,stn.station)-1,12),r.turn,r.difficulty);
   tasks:=tasks||jsonb_build_object(stn.station,tasktext);
  end loop;
  if exists(select 1 from sos_private.stations where room=r.id and owner=me.id and station='nav') then clues:=clues||jsonb_build_object('A',sos_private.puzzle(r.code_a,mod(r.turn*5+0,12),r.turn,r.difficulty));end if;
  if exists(select 1 from sos_private.stations where room=r.id and owner=me.id and station='science') then clues:=clues||jsonb_build_object('B',sos_private.puzzle(r.code_b,mod(r.turn*5+5,12),r.turn,r.difficulty));end if;
  if exists(select 1 from sos_private.stations where room=r.id and owner=me.id and station='comms') then clues:=clues||jsonb_build_object('C',sos_private.puzzle(r.code_c,mod(r.turn*5+6,12),r.turn,r.difficulty));end if;
 end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'slot',p.slot) order by p.slot),'[]'::jsonb) into playersj from sos_private.players p where p.room=r.id;
 select coalesce(jsonb_agg(jsonb_build_object('key',s.station,'owner',s.owner,'used',s.used,'action',s.action) order by array_position(station_keys,s.station)),'[]'::jsonb) into stationsj from sos_private.stations s where s.room=r.id;
 return jsonb_build_object('code',r.code,'token',tok,'host',r.host=tok,'phase',r.phase,'turn',r.turn,'rounds',r.rounds,'difficulty',r.difficulty,'deadline',r.deadline,'revision',r.revision,
 'power',r.power,'oxygen',r.oxygen,'hull',r.hull,'fuel',r.fuel,'parts',r.parts,'shield',r.shield,'crew',r.crew,'distance',r.distance,'distanceGoal',r.distance_goal,'beacons',r.beacons,'beaconGoal',r.beacon_goal,
 'hazard',r.hazard,'mitigated',r.mitigated,'signals',r.signals,'clues',clues,'tasks',tasks,'logs',r.logs,'players',playersj,'stations',stationsj,'me',jsonb_build_object('id',me.id,'slot',me.slot));
end; $$;
revoke all on function public.sos_v1(text,text,uuid,text,int,text,int,jsonb) from public,anon,authenticated;
grant execute on function public.sos_v1(text,text,uuid,text,int,text,int,jsonb) to anon,authenticated;
