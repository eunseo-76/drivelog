# CLAUDE.md

두발 운송 기사 운행 기록 앱.
Flutter + Django + 문서를 한 저장소에 둠.

## 작업 원칙
- 파일을 고치기 전에 바꿀 내용을 먼저 보여주고 허락 받기
- 되돌리기 어려운 명령은 실행 전에 확인 받기
- `.env`의 값, 비밀번호, 키 등의 보안적으로 중요한 정보는 읽거나 출력하지 않음
- 새로운 설계 결정이 생기면 `docs/adr/`에 ADR(MADR 형식) 추가를 제안
- 용어는 `docs/glossary.md`를 따른다. 용어집에 없는 용어가 필요하면 먼저 추가를 제안
- 화면은 `docs/design/`의 설계서를 따른다.

## 설명 방식
- Java/Spring은 알지만 Python, Dart는 익숙하지 않으므로 설명할 때 Java/Spring과 비교해서.
- 전체 진행 순서를 먼저 보여주고 -> 지금 단계 하나만 -> 선택지가 있으면 옵션과 장단점(답이 하나이거나 주류이면 생략)
- 한 번에 여러 파일, 많은 코드 주지 않는다. 내가 이해하고 나서 넘어간다.
- 설명은 한국어로

## 기술 구성
- 서버: Python 3.13, Django 6.1, Django REST Framework, PostgreSQL 18
- 패키지 관리: uv (`backend/`에서 `uv run …`)
- 린트·포맷: Ruff (`uv run ruff check .`, `uv run ruff format .`)
- 앱: Flutter(안드로이드만), Riverpod(코드 생성 없이), dio, go_router, flutter_secure_storage

## 매일 실행
1. `cd backend` → `uv run python manage.py runserver`
2. VS Code 오른쪽 아래 기기 → Start Pixel 10 mobile emulator
3. `adb reverse tcp:8000 tcp:8000` (에뮬레이터를 켤 때마다)
4. F5 (`.vscode/launch.json`, cwd=app)
- 운행 기록 비우기: `uv run python manage.py clear_logbook` (DEBUG에서만)
- API 시험: `backend/api.http` (VS Code REST Client)


## 서버 코드 규칙 (backend/)

### 이름
- 모델은 단수(`Cargo`), DB 테이블 이름은 복수 소문자(`cargos`)로 Meta의 `db_table` 옵션에서 직접 정함
- 테이블 이름에 `tbl_`, `tb_`, `_table` 같은 말을 붙이지 않음
- 영어 이름은 용어집을 따르기. 근무 shift, 회차 run, 정차 stop, 물건 cargo, 인수·인계 cargo_event 등
- 앱(폴더)은 기능별로 나누기: `accounts`(사용자·권한), `masters`(마스터 데이터), `logbook`(운행 기록) 등
- 쓰기(만들기·고치기·지우기)는 `services.py`, 읽기는 `queries.py`(함수 이름 `find_`). 뷰는 입력 검사와 서비스 호출만.

### 모든 모델
- 공통 부모 모델 `BaseModel`을 상속: `id`(UUID), `created_at`, `updated_at`.
- 사용자를 가리킬 때는 `settings.AUTH_USER_MODEL`을 씀. `accounts.models.User`를 직접 import하지 않음.
- 외래키 삭제 동작은 모두 `on_delete=models.PROTECT`. CASCADE를 쓰지 않음.
- 마스터 데이터는 지우지 않고 `active = False`로 끔.
- 관리자 화면에 보일 `__str__`과 한글 `verbose_name`을 붙임.

### 운행 기록 모델 (근무, 회차, 정차, 물건, 인수·인계 등)
- `deleted_at`, `deleted_by`로 삭제 표시만. 기본 조회에서 삭제 표시된 행은 빠짐.
- `version`(동시 수정 충돌 방지), `created_by`를 둘 것
- 변경 이력은 django-simple-history로 남김 (마스터 데이터도 포함).

### 값
- 시각은 timezone 포함(`USE_TZ=True`). 근무 날짜(`work_date`)는 날짜로 따로 둠. 야간 근무는 시작한 날로 셈.
- 수량, LOT 수, 계기판 km는 정수. 계산용 거리는 미터 단위 정수. float를 쓰지 않음.
- 정해진 값(인수·인계, 주간·야간)은 `choices` + DB CHECK 제약.
- null은 '없음'에 뜻이 있을 때만 허용. 글자 칸은 null 대신 빈 문자열.
- 다른 테이블 값을 봐야 하는 규칙(예: 제품이면 LOT 필수)은 DB 제약이 아니라 입력 검증 코드로 막음.

### 권한
- 역할은 Django 그룹: 기사(driver), 뷰어(viewer), 관리자(admin).
- 권한은 그룹에만 줄 것. `user_permissions`(사람별 권한)는 쓰지 않음
- 권한 검사는 서버에서 함. '자기 기록만 수정' 같은 규칙은 검사 함수 한곳에 둘 것

### API
- 주소 `/api/v1/`, 복수형·하이픈(`cargo-events`), 동작은 자원 뒤(`/shifts/<id>/end/`). 필드는 snake_case, 시각은 ISO 8601 + 시간대.
- 검증 규칙은 모델 `clean()`. 서비스는 저장 전에 항상 `full_clean()`.
- 오류 응답: `{"errors": [{"field", "code", "message"}]}`. code는 `core/errors.py`의 `ErrorCode`(StrEnum). 앱은 message가 아니라 code로 분기.
- 상태 코드: 400 입력·규칙 위반, 401 인증, 403 권한, 404 없음, 409 충돌(`core.exceptions.Conflict`). 새로 만들면 201, 같은 id 재전송 200, 삭제 204.
- id는 앱이 만든 UUID(회차만 서버가 만듦). 같은 사람이 같은 id로 다시 보내면 기존 기록을 200으로, 다른 사람 id면 409 `id_conflict`.
- 수정은 PATCH(고칠 칸만) + 본문 `version`, 삭제는 DELETE `?version=`. version이 다르면 409 `version_conflict`.
- 삭제 권한은 `logbook/permissions.py`의 `LogbookPermissions`(DELETE를 change 권한으로 봄). delete 권한은 아무 그룹에도 주지 않음(/admin 실제 삭제 막기).
- 기본 매니저 `objects`는 삭제 표시된 행 제외, `all_objects`는 전부. `events__` 같은 역방향 조인 조회는 매니저를 안 거치므로 `Exists` 서브쿼리를 씀.
- 회차는 서버 자동: 기지 출발 → 시작, 기지 도착 → 끝. 기지 ↔ 기지 아님 장소 변경과 기지 정차 삭제는 막아 둠(재계산은 나중에).
- import에 `backend.`를 붙이지 않음(`from logbook.models import …`).

### DB 변경
- 테이블은 모델 코드 → `makemigrations` → `migrate` 순서로만 바꿈. DBeaver로 직접 바꾸지 않음.
- 마이그레이션 파일은 커밋할 것

### 주석
- 코드를 그대로 설명하는 주석은 달지 않음. `#` 주석은 '왜'가 코드만으로 드러나지 않을 때만 짧게 사용
-  클래스, 함수에는 무엇을 하는지 docstring("""""")을 쓸 것

## 앱 코드 규칙 (app/)
- 폴더: `lib/core/`(api, widgets, router) + `lib/features/<기능>/`. 파일 이름은 snake_case.
- import는 `package:drivelog/…` 절대 경로로 통일(상대 경로와 섞지 않음).
- id(사용자, 운행 기록)는 UUID 문자열.
- 서버 요청은 Repository 클래스(예: `AuthRepository`)가 하고, 실패는 `core/api/api_error.dart`의 `ApiError`로 바꿔 던짐. 화면은 `kind`(network/server)와 `hasCode('…')`로 안내.
- 공통 위젯은 `core/widgets/`(`PrimaryButton`, `LabeledField`, `PasswordField`). 같은 모양이 두 화면 이상이면 위젯으로 뺀다.
- 화면 이동은 go_router(`core/router.dart`). 로그인 상태에 따른 첫 화면은 `redirect` 한 곳에서.
- 계정·토큰은 `AccountStore`(암호화 저장소). PIN은 앱 안에서만 확인, 서버에 보내거나 저장하지 않음.

## 도메인에서 꼭 지킬 것

- 기사 위치 좌표는 서버로 보내거나 저장하지 않음. 도착 추천은 폰에서 계산하고 서버에는 거래처 id만 보냄.
- '운송 n건'이라는 표현을 쓰지 않음. 인수·인계 n건(인수 + 인계 횟수), 구간, 물건 중 정확한 말을 씀.
- 고객사별 거리·시간은 물건이 실려 있던 구간을 실린 고객사 모두에 더함. 고객사 합계를 더하거나 비율로 쓰지 않음
- 주간·야간 기준 시각, 카톡 끝맺음 문구 같은 값은 코드에 쓰지 않고 settings 테이블에 둘 것
- 로그인 상태 유지 체크 없음. 토큰은 마지막 사용 후 90일, 쓸 때마다 연장. 근무 종료 = 로그아웃이 아니라 잠금(계정 고르기로).
- 퇴사(계정 비활성) → 서버 401 → 앱이 그 계정을 지우고 로그인 화면으로. PIN 5번 틀리면 비밀번호 다시.
- 로그인 상태 유지 체크 없음. 토큰은 마지막 사용 후 90일, 쓸 때마다 연장. 근무 종료 = 로그아웃이 아니라 잠금(계정 고르기로).
- 퇴사(계정 비활성) → 서버 401 → 앱이 그 계정을 지우고 로그인 화면으로. PIN 5번 틀리면 비밀번호 다시.
- 기사가 자기 기록을 언제까지 고칠 수 있는지는 클라이언트 답 대기 중... 정해지면 `logbook/services.py`의 `_check_editable` 한 곳에 넣음.

## Git

- 커밋·PR 제목: `feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `build:`, `chore:` + 한국어 설명.
- 기능 작업은 Issue → 브랜치(`feat/3-master-models`) → PR → Squash merge. 문서·설정 같은 작은 변경은 main에 바로 커밋해도 됨
- PR 설명에 무엇을, 왜를 쓰고 `Closes #번호`로 Issue를 연결.
- 커밋 전에 `git status`로 `.env`가 없는지 확인할 것
- 커밋·PR 제목의 범위(scope)는 `backend`, `app` 두 개만 씀. 둘 다 바꾸면 범위를 생략. 예: `feat(backend): …`