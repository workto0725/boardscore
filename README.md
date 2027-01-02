# 모두의 보드점수

16개 보드게임 자동 점수 계산 및 공동 점수판 프로젝트.

## 배포 준비
- `index.html`: 앱 웹 파일 (현재 저장소에 업로드 필요)
- `SUPABASE_SETUP.sql`: Supabase SQL Editor에서 실행할 초기 스키마 예시
  - 앞부분: 공동 점수판 방(`bs_rooms`) 함수
  - 뒤부분(🎭 마피아 게임 v2): 마피아 방 테이블(`mafia_rooms_v2`, `mafia_players_v2`)과 RPC(`mafia_action`, `mafia_config`). 여러 번 실행해도 안전합니다.
  - `mafia.html`은 이 SQL을 실행하지 않은 이전 서버와도 호환되며, SQL을 실행하면 경찰 조사 이력·탈락자 이름·방장 강제 진행/추방·한 판 더가 켜집니다.

## 테스트
- `node tests/score.test.cjs`, `node tests/release-smoke.cjs`, `node tests/mafia.test.cjs`

## 중요
공동 게임방은 Supabase 프로젝트 URL과 publishable/anon 키를 앱에서 설정한 뒤 통합 테스트해야 합니다. `service_role` 키를 GitHub에 올리지 마세요.
공식 계산식은 게임의 판본별 규칙으로 검증해야 합니다.

## 무인도 대탈출 (베타)
- `island.html`: 동시에 행동을 선택하는 1~9명 협력 경쟁 파티게임. 1명은 AI 2명과 플레이. 8/12/16라운드, 20/36/56분 제한 (조기 진행 가능).
- `island_setup.sql`: 별도 스키마와 서버 권위 RPC. 기존 테이블은 변경하지 않습니다. 개인 세션 토큰을 공유하지 마세요. 초대 코드로 방에 참가하고 48시간 이후 방은 만료됩니다.
- 공개 베타: 두 기기 실제 플레이, 장시간 밸런스, 게스트 생성 요청 제한/오래된 방 정리 정책은 추가 검증 대상입니다.
