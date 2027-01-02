/* BoardScore+ display localization. Storage keys, game IDs, score rules and room payloads are unchanged. */
(function (root) {
  'use strict';
  const key = 'boardscore-language-v1';
  const catalog = Object.create(null);
  function add(rows) {
    for (const row of rows.trim().split('\n')) {
      const [ko, en] = row.split('\t');
      if (ko && en) catalog[ko] = en;
    }
  }
  add(`
보드게임 점수판+ 2.7	BoardScore+
🎲 보드게임	🎲 Board
점수판+	Score+
한 화면에 모이는 자동 점수판 · 47종 · v2.7	Automatic scoring · 47 games · v2.7
🏠 홈	🏠 Home
새 게임	New game
새로고침	Refresh
주사위 굴리기	Roll dice
🎲 주사위	🎲 Dice
타이머 열기	Open timer
⏱ 타이머	⏱ Timer
어떤 게임을 하시나요?	What are you playing?
게임을 고르고 점수를 기록하세요.	Choose a game and track your scores.
QR로 친구들이 같은 게임방에 접속하면 각자 점수를 입력하고 모두의 점수와 순위를 함께 볼 수 있어요.	Invite friends by QR code so everyone can enter their scores and see live rankings.
처음 사용하는 방법	Getting started
시작 방법 · 딱 3단계	Get started in 3 steps
사용 방법 접기/보기	Show/hide instructions
① 게임 선택	① Choose a game
아래 목록에서 게임을 누르세요.	Select a game below.
② 함께할 사람 추가	② Add players
플레이어 이름을 입력해요.	Enter player names.
③ 점수 입력	③ Enter scores
점수를 넣으면 합계와 순위가 자동 계산돼요.	Totals and rankings update automatically.
※ 혼자 사용할 때는 공동 게임방 없이도 점수를 계산할 수 있어요. 공유 점수는 연결 상태에 따라 잠시 늦게 반영될 수 있어요.	You can score locally without creating a room. Shared scores may take a moment to sync.
📱 친구에게 앱 공유하기 · QR 보기	📱 Share app · Show QR
앱 주소를 공유하는 QR입니다. 공동 게임방 QR은 게임을 선택한 뒤 만들 수 있어요.	This QR opens the app. Choose a game to create a shared room QR.
게임 찾기	Find a game
47종	47 games
🔎 보드게임 검색	🔎 Search board games
★ 즐겨찾기만 보기	★ Favorites only
🎭 마피아게임	🎭 Mafia
사회자 없이 QR 입장 · 각자 비밀 역할 · 자동 진행	QR entry · Secret roles · No moderator needed
시작하기 →	Start →
점수 입력	Enter scores
🔒 개인 카드 기록	🔒 Private card notes
＋ 플레이어 추가	＋ Add player
📺 점수판 전체화면	📺 Full-screen scoreboard
☰ 더보기	☰ More
플레이어 관리	Manage players
📖 게임 설명서	📖 Game guide
지난 기록	History
↶ 실행 취소	↶ Undo
⚙️ 오늘만 규칙 수정	⚙️ House rules for this game
🚩 오류 신고·의견	🚩 Feedback
↓ 백업	↓ Backup
↑ 복원	↑ Restore
인쇄	Print
닫기 ✕	Close ✕
✕ 닫기	✕ Close
👥 플레이어 관리	👥 Manage players
이름을 바꾸거나 참가자를 삭제할 수 있어요. 삭제 전 확인창이 나옵니다.	Rename or remove players. Removal requires confirmation.
방 만들기	Create room
닫기	Close
🏷️ 방 이름	🏷️ Room name
예: 금요일 스컬킹 모임	e.g. Friday Skull King
➕ 방 만들고 QR 보기	➕ Create room & show QR
고급 연결 설정 열기	Advanced connection settings
Supabase 프로젝트 URL	Supabase project URL
https://프로젝트.supabase.co	https://project.supabase.co
Supabase 공개용 키	Supabase public key
연결 설정 저장	Save connection settings
현재 오프라인 모드입니다.	Currently offline.
📸 사진·점수판 공유	📸 Share photo & scores
이미지를 확인한 뒤 아래 버튼으로 공유하거나 저장하세요.	Preview the image, then share or save it below.
📤 공유하기	📤 Share
⬇ 이미지 저장	⬇ Save image
앱 내 브라우저에서 저장이 안 되면 이미지를 길게 눌러 저장해 주세요.	If saving fails in the in-app browser, press and hold the image to save it.
각자의 폰으로 QR을 찍고, 내 이름·팀을 골라 내 점수만 입력하세요.	Scan the QR on your phone, select your name or team, then enter your own scores.
📤 초대 링크 공유	📤 Share invite link
추가 옵션	More options
사진 삭제	Delete photo
초대 링크가 있으면 누구나 점수를 편집할 수 있어요. 함께 플레이하는 사람에게만 공유하세요.	Anyone with the invite can edit scores. Share only with your group.
▶ 게임방법 영상	▶ How to play video
방 관리	Manage room
사진	Photo
+ 방 만들기	+ Create room
방 삭제	Delete room
자동 저장됨	Autosaved
함께 점수를 기록하려면	To share scores,
먼저 방을 만드세요.	create a room first.
방 사진	Room photo
사진 메뉴 닫기	Close photo menu
사진찍기	Take photo
사진선택	Choose photo
사진 공유	Share photo
방 이름	Room name
방 이름 입력	Enter room name
저장	Save
취소	Cancel
방 나가기	Leave room
🏆 전체 점수판	🏆 Scoreboard
점수 리셋	Reset scores
개인 카드 기록	Private card notes
🧪 내 카드 · 추리 기록	🧪 My cards & deduction notes
숨기기 ✕	Hide ✕
저장된 완료 기록	Completed games
공식 기본 규칙은 바뀌지 않아요. 이 게임을 하는 동안에만 적용되며, 새 게임을 시작하거나 앱을 다시 열면 사라집니다. 완료 기록에는 계산된 결과 점수만 저장됩니다.	Official rules stay unchanged. These changes apply only to this game and reset when starting a new game or reopening the app. History stores final scores only.
💾 현재 규칙 별도 저장	💾 Save current rules as a preset
기본 규칙으로 되돌리기	Restore default rules
내가 저장한 규칙	My saved rules
규칙을 저장해도 자동 적용되지 않습니다. 다음 게임에서 목록에서 선택한 경우에만 적용돼요. 기본 규칙은 항상 그대로 유지됩니다. 저장한 사용자 규칙은 이 브라우저에만 보관됩니다.	Presets are not applied automatically. Select one in a future game to use it. Default rules stay unchanged. Presets are stored on this browser only.
🚩 계산 오류 신고 · 수정 의견	🚩 Report scoring issues or suggestions
작성한 내용은 이 기기에 임시 보관됩니다. 개발자에게 자동 전송되지는 않아요. 「내용 복사」로 메시지를 보내거나 「신고 파일 저장」로 전달할 수 있습니다.	Feedback is saved on this device, not sent automatically. Copy the text or save a report file to send it.
유형	Type
계산 오류	Scoring issue
규칙 수정 제안	Rule suggestion
기능 제안	Feature request
기타	Other
상세 내용	Details
어떤 점수가 어떻게 잘못 계산되었나요? 올바른 계산 규칙과 예시를 적어주세요.	Describe the problem, expected scoring rule and an example.
신고 내용 보관	Save feedback
내용 복사	Copy text
신고 파일 저장	Save report file
보관한 신고 · 의견	Saved feedback
✏️ 점수 입력	✏️ Enter scores
점수 계산 방법	Scoring method
내 이름	My name
점수 입력 중	Entering scores
입력 완료 시 자동 저장	Automatically saves when entered
결과 저장 ✓	Save results ✓
가상 주사위 굴리기	Virtual dice
🎲 가상 주사위	🎲 Virtual dice
잃어버린 주사위 대신 사용하세요. 개수와 색을 고른 뒤 폰을 흔들거나 버튼을 누르면 됩니다.	Choose the number and color of dice, then shake your phone or press Roll.
주사위 사용 방식	Dice mode
일반 주사위 (기본)	Standard dice
주사위 빼기	Set aside dice
주사위를 굴리고 결과를 확인하세요.	Roll and check your results.
↕ 숫자순 정렬	↕ Sort by value
주사위 개수	Number of dice
기본 색깔	Default color
흰색	White
빨강	Red
파랑	Blue
노랑	Yellow
초록	Green
보라	Purple
검정	Black
🎲 굴리기	🎲 Roll
📱 흔들기 켜기	📱 Enable shake
📱 흔들기 끄기	📱 Disable shake
주사위를 하나씩 터치하면 그 주사위의 색을 바꿀 수 있어요.	Tap a die to change its color.
✅ 사용 완료한 주사위	✅ Used dice
잘못 뺐다면 주사위를 눌러 복구	Tap a used die to restore it.
사용 완료한 주사위	Used dice
아직 굴리지 않았어요.	Not rolled yet.
휴대폰 흔들기 기능은 기기와 브라우저에 따라 지원 여부가 달라요. 버튼은 항상 사용 가능합니다.	Shake support depends on your device and browser. The Roll button always works.
↺ 새 게임 시작	↺ New game
보드게임 타이머	Board game timer
차례 시간 제한에 사용하세요. 닫아도 타이머는 계속 돌아가고, 위쪽 타이머 버튼에 남은 시간이 표시돼요.	Set a time limit for turns. The timer keeps running when closed, and remaining time appears in the header.
시간을 고르고 시작을 누르세요	Choose a duration and press Start
분	min
초	sec
직접 설정	Custom
▶ 시작	▶ Start
↺ 리셋	↺ Reset
개인정보 처리방침	Privacy policy
표시할 게임이 없어요. 검색어 또는 즐겨찾기 필터를 확인해 주세요.	No matching games. Check your search or favorites filter.
즐겨찾기 해제	Remove favorite
즐겨찾기 추가	Add favorite
전체 점수판	Scoreboard
점수를 입력하면 자동 반영됩니다.	Scores update automatically.
플레이어 이름	Player name
플레이어 삭제	Remove player
오늘만 개인 점수 보정	Temporary score adjustment
(+/− 점수)	(+/− points)
현재 합계	Current total
음수 입력 가능 (-10)	Negative values allowed (-10)
점수 부호 바꾸기	Change score sign
점수 보정 부호 바꾸기	Change adjustment sign
자동 계산	Auto-calculated
점수 미포함	Not included in score
결과 선택	Select result
해독제 성공	Antidote success
실패 / 특수 카드	Failure / special card
플레이어를 추가하세요	Add players
공동 선두	Tied for lead
동점 · 작품 심사로 결정	Tied · decided by judging the paintings
점수	Points
점	pts
장수	cards
상품 카드	Merchandise cards
× 2점	× 2 pts
동점 기준 · 점수 미포함	Tiebreaker · not scored
비교 보너스·정령 효과까지 합한 점수를 직접 입력하세요.	Enter the score yourself, including the comparison bonus and djinn effects.
이전 재상 개수 기록이 있습니다. 최종 점수를 새로 입력하세요.	A previous vizier count is on record. Enter the final score anew.
자동 저장	Autosave
✓ 기기에 자동 저장됨	✓ Saved on device
동점 기준:	Tiebreaker:
공급 가능 도시 수 (연료 포함)	Cities you can power (with fuel)
최종 잔액 (Elektro)	Final cash (Elektro)
실제 공급	Cities powered
이번 수입 (종료 라운드 제외):	Income this round (except final):
📖 설명서 준비 중	📖 Guide coming soon
공식 설명서·제작사 자료 보기 ↗	Official rules & publisher resources ↗
개	items
장	cards
점	pts
달러	dollars
연결 도시 수	Connected cities
가장 큰 발전소 번호	Highest plant number
⚪ 오프라인 모드 · 이 기기에만 저장	⚪ Offline · Saved on this device only
🟢 공동 게임방 연결 · 약 2초마다 동기화	🟢 Room connected · Syncs about every 2 seconds
점수 전송 중…	Sending scores…
되돌릴 기록이 없습니다	Nothing to undo
이전 상태로 되돌렸습니다	Previous state restored
최대 12명까지 추가할 수 있습니다	Up to 12 players can be added
초대 링크 복사 완료	Invite link copied
게임을 먼저 선택하세요	Choose a game first
온라인 연결 설정을 확인해 주세요	Check online connection settings
저장 공간을 확인해 주세요	Check available storage
점수를 서버에 전송 중이에요. 잠시 후 다시 새로고침해 주세요	Scores are syncing. Please refresh again shortly.
`);
  // English game names, scoring categories, and labels in the existing field order.
  add(`
게임방	Room
🎲 모두의 보드점수+ · 함께한 게임 기록	🎲 BoardScore+ · Game results
방 대표 사진이 아직 없습니다	No room photo yet
🏆 현재 점수판	🏆 Current scoreboard
⏰ 시간 종료!	⏰ Time is up!
돌아가는 중…	Running…
일시정지 중	Paused
▶ 이어서 시작	▶ Resume
⏰ 종료	⏰ Done
내 팀	My team
내 팀 선택	Choose my team
내 이름 선택	Choose my name
삭제	Delete
완료한 게임 기록이 아직 없습니다.	No completed games yet.
라운드 / 항목	Round / category
＋ 다음 라운드	＋ Next round
티츄 · 팀별 라운드 기록	Tichu · Team round scores
일시정지	Pause
▶ 재개	▶ Resume
시간 종료	Time is up
⏸ 일시정지	⏸ Pause
정지	Stopped
실행 중	Running
예측	Bid
획득	Won
보너스	Bonus
누적	Total
확인	Confirm
현재 게임의 점수와 플레이어 기록을 초기화할까요? 완료된 과거 기록은 유지됩니다.	Reset this game’s scores and players? Completed game history will be kept.
올바른 숫자를 입력해 주세요	Enter a valid number.
이번 게임에만 계산 규칙을 적용했습니다	Rules applied to this game only.
공식 기본 규칙으로 돌아왔습니다	Default rules restored.
새 게임: 공식 기본 규칙으로 시작합니다	New game started with default rules.
먼저 내 팀을 선택하세요	Choose your team first.
먼저 내 이름을 선택하세요	Choose your name first.
자기 점수만 입력할 수 있어요	You can only edit your own score.
2~7명 참가자의 3라운드 결과를 모두 선택하세요	Select all three round results for 2–7 players.
해독제는 최대 7명입니다	Antidote supports up to 7 players.
파워그리드는 최대 6명입니다	Power Grid supports up to 6 players.
티츄는 2팀으로 기록합니다. 팀 이름에 팀원 이름을 적어 주세요	Tichu is scored for two teams. Enter teammates in the team name.
최종 순위를 저장할까요? 남은 돈도 완료 기록에 저장됩니다.	Save final rankings? Remaining cash will also be recorded.
파워그리드 순위는 기본판 규칙으로 계산합니다	Power Grid rankings use base game rules.
`);
  // Dynamic dice, Skull King/Tichu panel, toast and room strings (from the Muse implementation).
  add(`
보드게임 점수판+ 앱 접속 QR	QR code to open Board Game Scoreboard+
즐겨찾기	Favorites
사진과 점수판 공유 이미지 미리보기	Preview of shared photo and scoreboard
게임방법 영상	How-to video
✓ 흔들기 끄기	✓ Disable shake
처음 굴린 주사위에서 원하는 주사위를 하나씩 터치해 제외하세요. 남은 주사위의 눈은 그대로 유지됩니다.	Tap dice from your roll to set them aside one by one. The remaining dice keep their values.
한 번 굴린 결과에서 원하는 주사위만 계속 제외	Keep setting aside dice from one roll
굴릴 때마다 전체 주사위 사용	Use all dice on every roll
이전에 굴린 주사위 눈금을 그대로 유지했어요	Kept your previous roll
굴리기 버튼을 눌러 시작하세요	Tap Roll to start
아직 사용한 주사위가 없어요	No dice set aside yet
누르면 다시 사용 가능	Tap to use again
모든 주사위를 사용했어요. 주사위 모두 되돌리기를 눌러주세요	All dice are set aside. Tap to bring them all back.
🎲 주사위를 굴리는 중…	🎲 Rolling…
숫자순 정렬 완료 · 남은 주사위와 사용 완료 주사위를 구분했어요	Sorted · Remaining and set-aside dice are separated
숫자순 정렬 완료 · 1부터 6까지 순서대로 모았어요	Sorted · Grouped in order from 1 to 6
모든 주사위를 되돌렸어요. 새 차례를 시작하세요	All dice are back. Start a new turn.
흔들기가 켜져 있어요. 폰을 흔들거나 버튼을 눌러 보세요.	Shake is on. Shake your phone or tap the button.
흔들기가 꺼져 있어요. 버튼을 누르면 주사위가 굴러갑니다.	Shake is off. Tap the button to roll.
이 브라우저는 흔들기 센서를 지원하지 않습니다. 굴리기 버튼을 이용하세요.	This browser does not support motion sensors. Please use the Roll button.
30초	30 sec
1분	1 min
3분	3 min
5분	5 min
−10초	−10 sec
+10초	+10 sec
수정	Edit
🗑 삭제	🗑 Delete
스컬킹 라운드별 기록	Skull King round-by-round
마지막 라운드	Final round
라운드/항목	Round / item
※ 빈칸은 0으로 계산합니다. 한 사람의 라운드 칸이 모두 비어 있으면 그 라운드는 0점입니다. 보너스는 예측과 획득이 일치했을 때만 반영됩니다. 획득 트릭 합계가 맞지 않으면 경고가 표시됩니다.	※ Blanks count as 0. If a player's whole round is blank, that round scores 0. Bonuses count only when the bid is made exactly. A warning appears if tricks won do not add up.
획득 트릭 합계는 빈칸을 0으로 계산합니다.	Blank trick counts are treated as 0.
일반 카드 정산	Normal card points
카드 점수	Card points
팀원 1 선언	Teammate 1 call
팀원 2 선언	Teammate 2 call
없음	None
스몰티츄 성공 +100	Small Tichu made +100
스몰티츄 실패 −100	Small Tichu failed −100
라지티츄 성공 +200	Grand Tichu made +200
라지티츄 실패 −200	Grand Tichu failed −200
누적 점수	Total score
카드 점수는 마지막 사람의 손패·트릭 이전과 용·봉황을 정산한 뒤 입력하세요. 원투를 선택하면 카드 점수 대신 200:0을 적용합니다. 선언은 각 팀원별로 한 가지 결과를 선택하세요.	Enter card points after settling the last player's hand, trick transfer, Dragon and Phoenix. A one-two applies 200:0 instead of card points. Pick one call result per teammate.
1000점 이상 동점입니다. 다음 라운드를 진행하세요.	Tied at 1000+ points. Play another round.
성공 +1	Success +1
성공 +2	Success +2
성공 +3	Success +3
성공 +4	Success +4
성공 +5	Success +5
성공 +6	Success +6
성공 +7	Success +7
실패 −1 / X·주사기	Failure −1 / X·syringe
실패 −2	Failure −2
실패 −3	Failure −3
실패 −4	Failure −4
실패 −5	Failure −5
실패 −6	Failure −6
실패 −7	Failure −7
결과가 저장되었습니다	Result saved
점수를 초기화했어요	Scores reset
현재 게임의 점수를 모두 초기화할까요?	Reset all scores for this game?
이 방의 모든 참가자 점수를 초기화할까요? 같은 방에도 반영돼요.	Reset all scores in this room? It will sync to the room.
최소 한 명은 남겨주세요	Keep at least one player
티츄는 2팀을 유지합니다	Tichu keeps 2 teams
해독제는 최소 2명입니다	Antidote needs at least 2 players
파워그리드는 최소 2명입니다	Power Grid needs at least 2 players
저장 공간 문제: 백업 파일로 내보내 주세요	Storage problem: please export a backup file
이 링크를 복사하세요	Copy this link
카드 점수는 −25~125점의 5점 단위로 입력하세요	Enter card points from −25 to 125 in steps of 5
주사위가 멈춘 뒤 정렬해 주세요	Wait for the dice to stop, then sort
먼저 주사위를 굴려 주세요	Roll the dice first
1초 이상으로 설정해 주세요	Set at least 1 second
남은 주사위의 눈도 새로 굴릴까요? 기존 결과는 바뀝니다.	Re-roll the remaining dice too? Their values will change.
공동 게임방	Shared game room
QR 공유를 위해 GitHub Pages 등 HTTPS로 게시하세요.	Publish over HTTPS (e.g. GitHub Pages) to share by QR.
QR 라이브러리를 불러오지 못했습니다.	Could not load the QR library.
초대 링크 공유 버튼을 이용하세요.	Please use the Share invite link button.
＋ 방 만들기	＋ Create room
방 확인	View room
⚪ 오프라인 · 공동 게임방 미접속	⚪ Offline · Not in a shared room
🔴 공동 게임방 연결 확인 필요 · 눌러서 확인	🔴 Shared room connection needs checking · Tap to check
🟡 공동 게임방 접속 중 · 점수 전송 중	🟡 Joining shared room · Sending scores
5R 이후	After R5
이후 라운드	Later rounds
추가 라운드	Extra round
공급 가능	Can supply
모두의 보드점수+ 게임방 초대	BoardScore+ game room invite
파워그리드 결과	Power Grid results
`);
  const gameRows = {
canvas:['Canvas','1–5 players · colored ribbon sets · auto total','🔴 Red ribbon set|🟢 Green ribbon set|🔵 Blue ribbon set|🟣 Purple ribbon set|⚪ Silver ribbons|🎨 Inspiration tokens left'],
fivetribes:['Five Tribes','2–4 players · final VP · merchandise sets auto-calculated','Gold coins left (total value)|Yellow tribe (viziers) final score|White tribe (elders)|Djinn cards printed VP total|Djinn ability extra VP|Palm trees on your tiles|Palaces on your tiles|Printed VP on your tiles total|Merchandise · Ivory|Merchandise · Jewels|Merchandise · Gold|Merchandise · Papyrus|Merchandise · Silk|Merchandise · Spices|Merchandise · Fish|Merchandise · Wheat|Merchandise · Pottery'],
antidote:['Antidote','3 rounds · survival and failure scores','Round 1|Round 2|Round 3'],
tichu:['Tichu','2 teams · round totals and declarations',''],
harmonies:['Harmonies','Landscapes and animals','Trees|Mountains|Fields|Buildings|Water|Animal card points|Spirit points (optional)'],
forestshuffle:['Forest Shuffle','Forest and cave points','Tree card points|Top cards|Bottom cards|Left cards|Right cards|Cards in cave|Expansion / adjustments'],
faraway:['Faraway','8 regions and sanctuaries','Region 8 (score first)|Region 7|Region 6|Region 5|Region 4|Region 3|Region 2|Region 1 (score last)|Sanctuary points'],
wingspan:['Wingspan','Final scoring','Bird card points|Bonus card points|End-of-round goals|Eggs|Cached food|Tucked cards|Unused food (tiebreaker)'],
splendor:['Splendor','Final scoring','Development card points|Noble tile points|Purchased development cards (tiebreaker)'],
skull:['Skull King','Cumulative round scoring','Other bonuses / adjustments'],
azul:['Azul','Rounds and end-game bonuses','Round 1 placement points|Round 2 placement points|Round 3 placement points|Round 4 placement points|Round 5+ placement points|Floor penalties|Completed rows|Completed columns|Completed color sets'],
orleans:['Orléans','Final scoring and multipliers','Remaining coins|Grain|Cheese|Wine|Wool|Brocade|Trading stations|Citizen tiles|Development level multiplier'],
arknova:['Ark Nova','Conservation track difference','Final appeal|Appeal target at conservation marker|Supported conservation projects (tiebreaker)'],
acquire:['Acquire','Final assets','Cash|Share sale proceeds|Majority and minority bonuses|Other adjustments'],
distilled:['Distilled','Final scoring','Spirit points|Label, bottle and bonus points|Personal goals and achievements|Remaining money|Money converted to points|Other card / final points'],
earth:['Earth','Final scoring','Printed card points|Event card points (may be negative)|Compost cards|Sprouts|Incomplete growth trunks|Completed canopy points|Terrain card points|Ecosystem goal points|Fauna and completion bonuses'],
wonders:['7 Wonders','Final scoring and science','Military victory / defeat tokens|Coins|Wonder stage points|Civilian buildings (blue)|Commercial buildings (yellow)|Guilds (purple)|Other / expansion points|Science: gear|Science: tablet|Science: compass|Science: wild symbols'],
terraforming:['Terraforming Mars','Final scoring','Terraform rating (TR)|Greenery tile points|Greenery adjacent to cities|Milestones and awards|Final card points|Other points'],
agricola:['Agricola','Farm scoring','Field points (scoring chart)|Pasture points|Grain points|Vegetable points|Sheep points|Wild boar points|Cattle points|House / room points|Family members|Fenced stables|Improvement / occupation card points|Unused farm spaces|Begging cards|Other points'],
puerto:['Puerto Rico','Final scoring','VP chips|Printed building points|Large building bonus points|Edition / expansion bonus points'],
puerto1897:['Puerto Rico 1897','Final scoring','VP chips|Printed building points|Large building bonus points|Expansion bonus points'],
carcassonne:['Carcassonne','In-game and final scoring','Points earned during play|Incomplete roads|Incomplete cities|Incomplete monasteries|Farmers / fields|Other points'],
winnerscircle:["Winner’s Circle",'3 races · payouts and final cash','Starting cash|'+Array.from({length:3},(_,i)=>[1,2,3].flatMap(n=>['Race '+(i+1)+' · place '+n+' payout per share','Race '+(i+1)+' · my place '+n+' bet (0/1/2)']).concat(['Race '+(i+1)+' · bet on top-three face horse (0/1/2)','Race '+(i+1)+' · bet on last horse (0/1/2)']).join('|')).join('|')],
powergrid:['Power Grid','Cities powered · final rank · turn aid','Connected cities|Cities you can power (with fuel)|Final cash|Highest plant number'],
formaggio:['Formaggio','Seasonal locations and final points','Spring location|Summer location|Autumn location|Winter location|Buildings|Fruit|Orders|Remaining resources (1 per 2)|Cheeses made (tiebreaker)'],
brass:['Brass','Scoring by era','Canal era industry tiles|Canal era links|Rail era industry tiles|Rail era links|Other adjustments|Final income level (tiebreaker)|Final cash (tiebreaker)'],
maracaibo:['Maracaibo','Final scoring and influence multipliers','Points on score track|Card / project final points|Doubloon income track points|VP income track points|France influence / combat multiplier|France control factor|Spain influence / combat multiplier|Spain control factor|England influence / combat multiplier|England control factor|Other final points'],
cascadia:['Cascadia','Wildlife and habitat scoring','Bear pattern|Elk pattern|Salmon pattern|Hawk pattern|Fox pattern|Largest habitat corridors|Habitat majority bonus|Remaining nature tokens'],
ticket:['Ticket to Ride','Automatic route scoring','Length 1 routes|Length 2 routes|Length 3 routes|Length 4 routes|Length 5 routes|Length 6 routes|Length 8 routes|Completed destination tickets|Failed destination ticket penalties|Longest route / other bonus'],
sushi:['Sushi Go!','Card sets and 3-round scoring','Tempura cards|Sashimi cards|Dumpling cards|Egg nigiri points|Salmon nigiri points|Squid nigiri points|Extra wasabi points|Maki roll ranking points|Final pudding points (may be negative)|Other rounds / expansion points'],
kingdomino:['Kingdomino','Territory scoring','Territory 1 (squares × crowns)|Territory 2 (squares × crowns)|Territory 3 (squares × crowns)|Territory 4 (squares × crowns)|Territory 5 (squares × crowns)|Territory 6 (squares × crowns)|Optional castle / complete kingdom bonuses'],
welcome:['Welcome To…','Digital score sheet','Parks|Pools|Housing estates|City plans|Bis points|Temporary workers / other points|Building permit refusal penalties'],
clever:['That’s Pretty Clever!','Color scoring','Yellow points|Blue points|Green points|Orange points|Purple points|Other bonuses'],
rummikub:['Rummikub','Cumulative game scoring','Points earned / won this game|Remaining tile penalties|Previous game total'],
yahtzee:['Yahtzee','13 scoring boxes + bonus','Ones|Twos|Threes|Fours|Fives|Sixes|Three of a kind|Four of a kind|Full house|Small straight|Large straight|Yahtzee|Chance|Extra Yahtzee bonus'],
railroad:['Railroad Ink','Networks and exits','Connected exit points|Longest road|Longest railway|Central spaces|Open-end penalties|Expansion / other points'],
cartographers:['Cartographers','Seasonal scoring','Spring|Summer|Autumn|Winter|Gold coins|Monster penalties'],
pointsalad:['Point Salad','Objective card scoring','Score card 1|Score card 2|Score card 3|Score card 4|Score card 5|Score card 6|Additional card points'],
skyjo:['Skyjo','Cumulative round scoring','Round 1 points|Round 2 points|Round 3 points|Round 4 points|Round 5 points|Later round points'],
skullbluff:['Skull','Track challenge wins','Victory points earned|House rule adjustments'],
lasvegas:['Las Vegas','Money earned per round','Round 1 earnings|Round 2 earnings|Round 3 earnings|Round 4 earnings|Extra round earnings'],
sagrada:['Sagrada','Objective scoring','Public objective 1|Public objective 2|Public objective 3|Private objective|Remaining favor tokens|Empty space penalties|Additional points'],
century:['Century: Spice Road','Point cards and coins','VP cards|Gold coins|Silver coins|Other points'],
patchwork:['Patchwork','Buttons and empty spaces','Remaining buttons|Empty spaces|7×7 bonus etc.'],
qwixx:['Qwixx','Checked box scoring','Red checks|Yellow checks|Green checks|Blue checks|Missed turns'],
flip7:['Flip 7','Cumulative round scoring','Number card total|Additive bonus|Multiplier|Flip 7 bonus|Previous round total'],
wondersduel:['7 Wonders Duel','Civilian victory scoring','Blue buildings|Yellow buildings|Guilds|Wonders|Military points|Science points|Coins|Other points']
  };
  const notes = {
canvas:'Base game: gather the ribbons from your three completed paintings by color and enter the set points shown on the current scoring cards. Enter the points converted from the cards, not the number of ribbons of each color. Silver ribbons score two points each; inspiration tokens are compared only to break ties. If final scores and inspiration tokens are both tied, a neutral judge evaluates the paintings to decide the winner.',
fivetribes:'For base-game final scoring. Enter gold as its total value, not the number of coins, and djinn and tiles as their printed VP totals. For the yellow tribe, enter the final score you calculated yourself, including base points, comparison with other players and djinn card effects; the app does not add the vizier bonus automatically. Enter how many merchandise cards of each type you hold under its icon and the set score is calculated automatically. Exclude fakirs. Do not enter djinn effects already included in the vizier final score again as djinn ability extra VP; enter only other extra VP gained from djinn abilities. Tied highest scores share the win.',
antidote:'Base game, 2–7 players. Reveal the last card each round and choose the result. Success adds the card number; failure subtracts it. Unnumbered cards (X, syringe, etc.) score −1. Highest total after three rounds wins. Expansions are separate.',
tichu:'Four players form two teams. Enter one team’s settled card points; the other team automatically receives 100 minus that amount (negative values allowed). A one-two finish replaces card points with 200:0. Each declaration succeeds only if that player goes out first. Small Tichu scores ±100 and Grand Tichu ±200 in addition to the one-two. After a round, if a team reaches 1,000, the higher total wins; continue if tied.',
harmonies:'Enter the calculated points for each landscape, not the number of tokens. Score water using your A/B board. Enter only final animal habitat points; do not double-count intermediate rewards. Enter spirit points only when using that optional rule.',
forestshuffle:'Check card conditions in your forest, then enter the resulting totals by position. Covered half-cards do not score. Cave cards automatically score one each. Do not double-count expansion cards in Other if already included by position.',
faraway:'Score regions in reverse placement order (8 to 1). When revealing each region, use the resources, symbols and sanctuaries currently visible. Unfulfilled conditions score zero. This screen adds your calculated card points.',
wingspan:'Eggs, cached food and tucked cards score one each. Unused food is not part of the score; it is used only to break ties.',
splendor:'Base game: development card and noble points. Ties favor the player who bought fewer development cards.',
skull:'Enter bids and tricks won each round. A successful nonzero bid scores 20 × bid; a successful zero bid scores 10 × round number; missed bids score −10 × difference (failed zero bid: −10 × round). Enter pirate, mermaid, Skull King and other bonuses separately; they count only on a successful bid. Check special rules for your edition.',
azul:'Base game: calculate adjacency points according to the board and enter them by round. Enter floor penalties as positive values to subtract them. Completed rows score 2, columns 7 and color sets 10 each automatically. Avoid double-counting rounds.',
orleans:'(Trading stations + citizen tiles) × development level + coins + goods points. Include the citizen tile awarded for the most trading stations before final scoring.',
arknova:'Do not add conservation points directly to appeal. Read the appeal target corresponding to your final conservation marker on the board. Final score = appeal − target. Apply end-game cards and card effects first.',
acquire:'Share prices and shareholder bonuses vary by company and size. Enter the settled proceeds for all shares and add cash. The highest dollar total wins; ties are shared.',
distilled:'Add the actual VP from spirits, labels, goals and other categories. Check your edition for cash conversion and enter the converted VP in its field. Do not count money twice.',
earth:'Compost cards, sprouts and incomplete growth trunks score one each. For completed canopies, enter the completion value instead of trunk points. Enter the seven points for first completing a 4×4 tableau in the fauna category.',
wonders:'Base-game science scores the sum of squared symbol counts plus seven per complete set. Wild symbols are assigned automatically to maximize points. Every three coins gives one point, rounded down. Ties favor more remaining coins. Do not double-count science under Other.',
terraforming:'TR counts directly. Greenery tiles owned score one each. Enter city adjacency, card conditions, milestones and awards separately. Enter expansion points under Other.',
agricola:'Enter the actual points (including negatives) for fields, pastures, crops, livestock and rooms from your edition scoring chart. Each family member scores three; unused spaces −1; begging cards −3. Count only qualifying stables.',
puerto:'Add VP chips, printed building VP and qualifying large-building bonuses. Calculate large-building bonuses separately.',
puerto1897:'Enter the sum of values on VP chips, not the number of chips. Enter printed building points and qualifying large-building bonuses separately. Leave expansion points blank if unused.',
carcassonne:'Base-game final scoring adds incomplete features and farmers. Road, city and monastery ownership and farmer majorities depend on the actual layout. Calculate each category from the scoring rules before entering it.',
winnerscircle:'For each race, enter the payout per share from the payout chart and the number on your chip. A chip marked 2 counts as two bets. For total bets 1/2/3/4/5+, payouts are: first 500/350/250/200/150; second 350/250/200/150/100; third 250/200/150/100/100. Enter the face-horse bonus only if that horse placed in the top three. Face bonuses and last-place penalties are 100 per chip unit. Race 3 payouts and penalties double automatically; do not double entries yourself. Cash is floored at zero each race. Default starting cash is zero.',
powergrid:'Based on the Recharged base game. Cities powered is the smaller of connected cities and cities you can power with fuel. Final ties are broken by remaining cash. Keep cash private during play and enter it only at final scoring.',
formaggio:'Enter each location’s points according to its season. Enter building, fruit and order points separately. Enter the combined number of remaining resources. Ties favor more cheeses made; if still tied, share the win.',
brass:'Shared entry sheet for Brass: Birmingham and Lancashire. Enter scored industry tiles and links at the end of each era. Check edition-specific tiebreakers before deciding the winner. Cash and income are not VP.',
maracaibo:'This helper multiplies the influence multipliers and control factors you calculate from the board. Check the nation-specific formulas and units in your rules. Enter campaign effects in Other.',
cascadia:'Calculate wildlife points from the scoring cards used in your game. Check actual habitat corridors and majority bonuses on the table.',
ticket:'Uses the USA base-game route-length scoring chart. Enter failed ticket penalties as positive values to subtract them. Check your edition for length-eight routes and longest-route bonuses.',
sushi:'Tempura, sashimi and dumpling sets are scored per round. Manually total set points from multiple rounds before entering them. Determine maki and pudding rankings by comparing all players.',
kingdomino:'Enter the result of squares × crowns for each territory. Enter optional bonuses only if using the corresponding rules.',
welcome:'Enter the calculated points from each box of your score sheet. Follow your edition’s scoring rules and building permit refusal penalties.',
clever:'Calculate final points for each color on your physical sheet. Apply chain bonuses on the sheet during play.',
rummikub:'Enter the sum of remaining tile numbers as a positive penalty. The winner receives the other players’ remaining tile totals. Enter previous cumulative points for multiple games.',
yahtzee:'Enter points earned for each combination. A total of at least 63 in the six upper categories automatically adds a 35-point bonus.',
railroad:'Calculate connected exit groups and the longest road/railway from the board. Enter unconnected ends as positive values to subtract them.',
cartographers:'Avoid double-counting seasonal goals, gold and monster penalties. If seasonal totals already include gold or monsters, leave those separate fields blank.',
pointsalad:'Each scoring card has different conditions. Calculate its final points before entering them. Negative scores are allowed.',
skyjo:'Lower scores are better. Enter revealed card points at the end of each round and apply any doubling condition for the first player to finish.',
skullbluff:'Skull is won by two successful challenges rather than by cumulative points. Use this screen to track successful challenges.',
lasvegas:'Resolve tied dice and distribute money cards at the table, then enter earnings. The highest total wins.',
sagrada:'Enter empty spaces as positive values to subtract them. Calculate objectives according to your actual objective cards.',
century:'Base game: gold coins score three each and silver coins one each. Adjust for different expansion rules.',
patchwork:'Base score = remaining buttons − two per empty space. Enter the completed 7×7 bonus separately.',
qwixx:'Automatically scores checked boxes in each color (one check = one point, two = three, etc.). Include the lock box on closed rows.',
flip7:'Round score = (number total × multiplier) + additive bonus + Flip 7 bonus. A blank multiplier is ×1. For a bust, enter zero for the round.',
wondersduel:'For a civilian victory, calculate each category. Remaining coins automatically score one point per three coins. Military and scientific instant victories are not decided by points.'
  };
  function resolve(pref, locales) {
    if (pref === 'ko' || pref === 'en') return pref;
    return /^ko(?:-|$)/i.test((locales || [])[0] || '') ? 'ko' : 'en';
  }
  let preference='auto';
  // Fall back to the Muse implementation's key so an earlier manual choice survives the merge.
  try { preference=root.localStorage.getItem(key)||root.localStorage.getItem('boardscore-lang')||'auto'; } catch {}
  if(!['auto','ko','en'].includes(preference))preference='auto';
  const lang=resolve(preference,root.navigator?.languages?.length?root.navigator.languages:[root.navigator?.language]);
  function tr(value) {
    if(lang!=='en'||typeof value!=='string')return value;
    const t=value.trim();
    let e=catalog[t];
    if(!e){
      const n=t.match(/^(\d+)개 즐겨찾기$/); const p=t.match(/^([−+\-]?\d+)초$/); const m=t.match(/^(\d+)분$/); const count=t.match(/^(\d+)개$/); const pts=t.match(/^([−+\-]?[\d,.]+)점$/); const rank=t.match(/^(🏆 )?(\d+)위$/);
      const ok=t.match(/^성공 (\+\d+)$/), fail=t.match(/^실패 (−\d+)( \/ X·주사기)?$/), round=t.match(/^(\d+)R 확인$/);
      if(ok)e='Success '+ok[1];else if(fail)e='Failure '+fail[1]+(fail[2]?' / X or syringe':'');else if(round)e='Confirm R'+round[1];else if(n)e=n[1]+' favorites';else if(p)e=p[1]+' sec';else if(m)e=m[1]+' min';else if(count)e=count[1];else if(pts)e=pts[1]+' pts';else if(rank)e=(rank[1]||'')+'#'+rank[2];
      if(!e){
        // Dynamic messages with names/numbers embedded (toast, confirm, aria-label, banners).
        const patterns=[
          [/^🏆 (.+) 공동 우승$/,'🏆 $1 tie for the win'],[/^🏆 (.+) 우승$/,'🏆 $1 wins'],[/^🏆 (.+) 선두$/,'🏆 $1 leads'],
          [/^([-\d,]+)점 · (\d+)명 참가$/,'$1 pts · $2 players'],[/^([-\d,]+)점 · (\d+)팀 참가$/,'$1 pts · $2 teams'],
          [/^(\d+)\/3 라운드 완료 · (\d+)명$/,'$1/3 rounds done · $2 players'],
          [/^\+([-\d,]+)점 · 누적 ([-\d,]+)점$/,'+$1 pts · Total $2 pts'],[/^([-\d,]+)점 · 누적 ([-\d,]+)점$/,'$1 pts · Total $2 pts'],
          [/^✎ (.+)님이 수정$/,'✎ Edited by $1'],[/^동점 기준: (.+)$/,'Tiebreaker: $1'],
          [/^(\d+)라운드 점수$/,'Round $1 scores'],[/^(\d+)R까지 누적$/,'Total through R$1'],[/^(\d+)R · 플레이어$/,'R$1 · Players'],
          [/^(\d+)R · 예측$/,'R$1 · Bid'],[/^(\d+)R · 획득$/,'R$1 · Won'],[/^(\d+)R · 보너스$/,'R$1 · Bonus'],[/^(\d+)R · 원투$/,'R$1 · One-two'],[/^(\d+)R 점수$/,'R$1 score'],
          [/^(\d+)라운드 (.+) 예측$/,'Round $1 $2 bid'],[/^(\d+)라운드 (.+) 획득$/,'Round $1 $2 won'],[/^(\d+)라운드 (.+) 보너스$/,'Round $1 $2 bonus'],
          [/^(\d+)라운드 (.+) 카드 점수$/,'Round $1 $2 card points'],[/^(\d+)라운드 (.+) 팀원 (\d+) 선언$/,'Round $1 $2 teammate $3 call'],
          [/^(\d+)라운드 원투$/,'Round $1 one-two'],[/^(.+) 원투$/,'$1 one-two'],
          [/^(\d+)라운드 예측 확인 완료$/,'Round $1 bids confirmed'],[/^(\d+)라운드 예측을 수정할 수 있어요$/,'You can now edit Round $1 bids'],
          [/^(\d+)라운드는 0~(\d+)트릭까지만 입력할 수 있어요$/,'Round $1: enter 0–$2 tricks'],
          [/^(.+) 즐겨찾기 추가$/,'Add $1 to favorites'],[/^(.+) 즐겨찾기 해제$/,'Remove $1 from favorites'],
          [/^(.+) 점수 입력$/,'Enter scores for $1'],[/^(.+) 임시 점수 보정$/,'Temporary adjustment for $1'],[/^(.+) 삭제$/,'Delete $1'],
          [/^플레이어 (\d+) 이름 수정$/,'Edit player $1 name'],[/^플레이어 (\d+) 이름$/,'Player $1 name'],[/^플레이어 (\d+)$/,'Player $1'],[/^팀 (\d+)$/,'Team $1'],
          [/^(.+) 님의 기록을 삭제할까요\?$/,"Delete $1's record?"],
          [/^(.+)의 점수를 수정할까요\? 전체 점수판에 (.+)님의 수정 표시가 남습니다\.$/,"Edit $1's score? The scoreboard will show it was edited by $2."],
          [/^(.+) 승리 조건 달성! 라운드 정산을 확인하고 게임 완료를 눌러 주세요\.$/,'$1 has met the win condition! Check the round totals, then save the result.'],
          [/^(\d+)번째 주사위 선택$/,'Select die $1'],[/^(\d+)번째 주사위 색 변경$/,'Change color of die $1'],
          [/^사용한 (\d+) 주사위 되돌리기$/,'Restore used die $1'],[/^(\d+)번 눈$/,'Rolled $1'],
          [/^남은 주사위 (\d+)개 \/ 사용 완료 (\d+)개$/,'Dice left: $1 / Set aside: $2'],
          [/^(\d+)의 눈 1개 제외 · 남은 (\d+)개 \(숫자는 그대로 유지\)$/,'Set aside one $1 · $2 left (values unchanged)'],
          [/^(\d+)번 눈 주사위 복구 완료 · 다시 사용할 수 있어요$/,'Die showing $1 restored · ready to use again'],
          [/^사용 완료: (.+)$/,'Set aside: $1'],
          [/^재상 ([-\d,]+)점 · 상품 ([-\d,]+)점$/,'Viziers $1 pts · Merchandise $2 pts'],
          [/^🔴 동기화 오류 · (.+)$/,'🔴 Sync error · $1'],[/^🟢 (.+) · 연결 완료$/,'🟢 $1 · Connected']
        ];
        for(const [re,repl] of patterns){if(re.test(t)){e=t.replace(re,repl);break}}
        if(!e&&t.startsWith('⚠️ 획득 트릭 수 확인: ')){
          e='⚠️ Check tricks won: '+t.slice('⚠️ 획득 트릭 수 확인: '.length).replace(/(\d+)라운드: 획득 합계 (\d+)회 \/ 실제 가능 (\d+)회/g,'Round $1: tricks won $2 / possible $3');
        }
      }
    }
    return e?value.replace(t,e):value;
  }
  function title(id, korean){return lang==='en'?(gameRows[id]?.[0]||korean):korean}
  function note(id,korean){return lang==='en'?(notes[id]||korean):korean}
  function kind(id, korean){return lang==='en'?(gameRows[id]?.[1]||korean):korean}
  function field(id, index, korean){return lang==='en'?(gameRows[id]?.[2].split('|')[index]||korean):korean}
  function search(id, korean, query){return [id,korean,gameRows[id]?.[0]||''].some(x=>x.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().includes(query.normalize('NFD').replace(/[\u0300-\u036f]/g,'')))}
  function staticTranslate(doc){
    if(lang!=='en')return;
    const walker=doc.createTreeWalker(doc.documentElement,4);
    for(let node=walker.nextNode();node;node=walker.nextNode()){
      if(!node.parentElement?.closest('script,style,textarea'))node.nodeValue=tr(node.nodeValue);
    }
    for(const el of doc.querySelectorAll('[placeholder],[aria-label],[title]'))for(const a of ['placeholder','aria-label','title'])if(el.hasAttribute(a))el.setAttribute(a,tr(el.getAttribute(a)));
  }
  // Translate fixed dynamic labels only. User names, room names, notes and input values are never rewritten.
  function dynamicTranslate(node) {
    if(lang!=='en')return;
    const rootEl=node.nodeType===1?node:node.parentElement;
    if(!rootEl)return;
    const allowed='button:not(.game-select), label, option, optgroup, .unit, .calcresult strong, .calcresult, .rank, .fsboard-rank, #favoriteCount, #bottomwinner, #bottomsub, .detail, .score-edit-notice, #saveflag, #toast, #onlineStatus, #roomConnectionBanner, #timerStatus, #timerToggle, #diceSummary, #diceUsedSummary, #diceModeInfo, #diceMotionStatus, #diceTapHint, #roundcontainer .bar b, #roundcontainer td:first-child, #roundcontainer th:first-child, #roundcontainer .helper, #roundcontainer .help, #roundcontainer .note, #roundcontainer input[aria-label], #roundcontainer select[aria-label]';
    const blocked='.name,.fsboard-name,.my-score-name,.formtitle input,#gameRoomName,#currentRoomName,#gametitle,#fsboardTitle,.historyrow,.feedbackrow,.presetchip,#gameGuideBody,#antNoteBody,#roomScorePlayer';
    const candidates=[rootEl,...rootEl.querySelectorAll(allowed)].filter(el=>el.matches(allowed)&&!el.closest(blocked));
    for(const el of candidates){
      for(const n of el.childNodes)if(n.nodeType===3){const v=tr(n.nodeValue);if(v!==n.nodeValue)n.nodeValue=v}
      for(const a of ['placeholder','aria-label','title','label','alt'])if(el.hasAttribute(a)){const v=tr(el.getAttribute(a));if(v!==el.getAttribute(a))el.setAttribute(a,v)}
    }
  }
  function start(doc,canSwitch){
    doc.documentElement.lang=lang;
    const picker=doc.getElementById('bsLanguage');
    if(picker){picker.value=['auto','ko','en'].includes(preference)?preference:'auto';picker.addEventListener('change',()=>{if(canSwitch&&!canSwitch()){picker.value=preference;return}try{root.localStorage.setItem(key,picker.value)}catch{picker.value=preference;return}root.location.reload()})}
    staticTranslate(doc);
    if(lang==='en'){for(const method of ['confirm','alert','prompt'])if(typeof root[method]==='function'){const native=root[method].bind(root);root[method]=(message,...args)=>native(tr(message),...args)}}
    if(lang==='en'&&root.MutationObserver){
      new root.MutationObserver(records=>{for(const r of records){if(r.type==='characterData')dynamicTranslate(r.target);else for(const n of r.addedNodes)dynamicTranslate(n)}}).observe(doc.body,{subtree:true,childList:true,characterData:true});
    }
  }
  root.BoardScoreI18n={lang,resolve,tr,title,kind,field,search,note,start,gameRows};
})(typeof window==='undefined'?globalThis:window);
