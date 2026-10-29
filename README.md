# drivelog

# 폴더 구조
```
drivelog/
├─ backend/        Django 서버
│  ├─ config/      설정 (settings.py, urls.py)
│  └─ accounts/    사용자·권한
├─ app/            Flutter 앱
└─ docs/
   ├─ glossary.md  용어집
   └─ adr/         설계 결정 기록
```

## 처음 실행하기
### 1. 준비
- Git
- uv: `winget install astral-sh.uv`
- PostgreSQL 18

### 2. DB 만들기
PostgreSQL 관리자 계정(`postgres`)으로 접속해서 실행한다.

```sql
CREATE USER drivelog_app WITH PASSWORD '비밀번호';
CREATE DATABASE drivelog_dev OWNER drivelog_app;
```

### 3. 환경 변수 파일 만들기

`backend/.env.example`을 복사해 `backend/.env`를 만들고 값을 채운다.

- `SECRET_KEY`: `uv run python -c "import secrets; print(secrets.token_urlsafe(50))"`로 만든 값
- `DATABASE_URL`: 2번에서 정한 계정·비밀번호·DB 이름

`.env`는 git에 올리지 않는다.

### 4. 설치하고 실행하기

```powershell
cd backend
uv sync
uv run python manage.py migrate
uv run python manage.py createsuperuser
uv run python manage.py runserver
```

브라우저에서 http://127.0.0.1:8000/admin 에 접속해 로그인한다.


## 자주 쓰는 명령

`backend/` 폴더에서 실행한다.

| 명령 | 하는 일 |
|---|---|
| `uv run python manage.py check` | 설정과 코드 검사 |
| `uv run python manage.py makemigrations` | 모델 변경을 마이그레이션 파일로 만들기 |
| `uv run python manage.py migrate` | 마이그레이션을 DB에 적용 |
| `uv run python manage.py setup_groups` | 권한 그룹을 권한 표대로 맞춤 |
| `uv run python manage.py runserver` | 개발 서버 실행 |
| `uv run python manage.py shell` | Django가 연결된 Python 대화창 |

### `uv run python manage.py setup_groups`
- **언제:** DB를 새로 만들었을 때, 서버에 배포할 때, `accounts/management/commands/setup_groups.py`를 고쳤을 때
- **주의:** 그룹 권한은 admin 화면에서 바꾸지 않음. 다음 실행 때 코드 내용으로 되돌아감. 권한을 바꾸려면 이 파일 고칠 것

## 규칙

- 용어는 [용어집] 용어집(docs/glossary.md)를 따른다.
- 중요 설계 결정은 [ADR](docs/adr/)에 기록한다.
- DB 구조는 직접 바꾸지 않는다. 모델 코드 → `makemigrations` → `migrate` 순서로만 바꾼다.