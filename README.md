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

## 무인도 대탈출 v2 — 지도형 보드게임
- 앱 홈은 `island-v2.html`로 연결합니다. 기존 `island.html`과 v1 방은 그대로 유지됩니다.
- 5×5 탐험 지도, 3 AP/일, 자원 채집과 거래, 도구 제작, 사건 카드, 구조선·기지 건설, 무작위 비밀 개인 임무를 지원합니다. 1인 게임은 AI 2명이 하루 종료 시 자동 진행합니다.
- `island_v2_setup.sql`: 독립된 private 스키마와 서버 권위 RPC. 기존 점수방이나 v1 테이블을 수정하지 않습니다. 세션 토큰 대신 초대 코드만 공유하세요. 실제 여러 휴대폰과 플레이 시간·밸런스 검증이 필요한 베타입니다.
- UI 렌더 테스트: `node tests/island-v2-ui.cjs`.

## 🚀 우주선 SOS — 완전 협력 파티게임
- `sos.html`: 1~9인, 9개 구역 분담, 공동 자원·위기·비공개 항법 단서·구역 점검 퍼즐. 순위 없이 모두 귀환 성공 또는 실패. 1인은 9구역 모두 조작합니다.
- `sos_setup.sql`: 독립 private 스키마/RPC, 게스트 방과 개별 세션 토큰. 기존 방을 변경하지 않습니다. 실제 여러 기기 및 난이도 균형 검증이 필요한 베타입니다.
- `node tests/sos-ui.cjs`, `tests/sos-server-test.sql` (관리 DB에서 실행, 테스트 데이터는 롤백).
