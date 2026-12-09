# Ada/SPARK + GtkAda 재고관리 CRUD 데모

Ada 2022, SPARK 형식 검증, 그리고 GtkAda(GTK 3)를 사용해 **Linux · macOS · Windows**에서 동일한 UI 코드베이스로 동작하는 테이블 형태 재고관리 CRUD 데스크톱 앱입니다.

## 주요 기능

- **테이블 CRUD**: `Gtk.Tree_View` + `Gtk.List_Store` 기반 품목 목록 조회, 추가/수정 모달 다이얼로그, 행 더블클릭 수정, 삭제 확인
- **빠른 재고 증감**: 선택 항목에 대해 `Stock -1` / `Stock +1` 버튼으로 안전 범위(`0 .. 1,000,000`) 내 즉시 조정
- **검색 · 필터 · 정렬**: SKU/품명/카테고리 대소문자 무시 실시간 검색, `Low Stock Only`(안전재고 미만) 필터, 모든 컬럼(단가·총액 숫자 정렬 포함) 정렬
- **실시간 요약 바**: 총 품목 수, 총 재고 수량, 총 재고 가치(오버플로 없음 증명), 안전재고 미만 품목 수 표시
- **로컬 CSV 영속성**: 시작 시 `inventory_data.csv` 자동 로드(없으면 샘플 8종 생성), 변경 시 자동 저장, 수동 CSV Import/Export(RFC 4180 따옴표/쉼표 및 UTF-8 한글 지원)

## 아키텍처

```text
apps/inventory_gtk (GtkAda UI + CSV I/O, SPARK_Mode => Off)
        │
        ▼
packages/inventory_application (유스케이스 · 검색/필터 · 샘플 시딩, 순수 SPARK)
        │
        ▼
packages/inventory_domain (도메인 타입 · SKU 유일성 불변식 · CRUD 저장소, 순수 SPARK)
```

| 경로 | 역할 | SPARK 증명 |
| --- | --- | --- |
| `packages/inventory_domain` | Bounded 문자열, 수량/단가/총액 안전 범위, SKU 중복 방지 및 순서 유지 삭제, 집계 요약 | `GNATprove` 100% 통과 |
| `packages/inventory_application` | 원시 입력 검증 기반 CRUD 유스케이스, 검색/부족 재고 필터링, 초기 샘플 데이터 | `GNATprove` 100% 통과 |
| `apps/inventory_gtk` | GtkAda 메인 창·입력 다이얼로그, RFC 4180 CSV 저장/불러오기, CSV 라운드트립 테스트 | UI/I/O 어댑터 계층 |

> **참고 (GNAT 버전 제약)**: 현재 Alire 인덱스의 `gtkada=26.0.0`은 GNAT 16+에서 익명 액세스 변환 오류를 일으키므로(업스트림 GtkAda 27.1에서 수정됨), `apps/inventory_gtk/alire.toml`에 `gnat = ">=13 & <16"` 제약을 선언했습니다. Alire가 전역 기본 툴체인을 건드리지 않고 호환 컴파일러를 자동 해석합니다.

## 사전 준비물

- [Alire](https://alire.ada.dev/) (`alr`)
- GTK 3 개발 라이브러리:
  - **macOS (Homebrew)**: `brew install gtk+3`
  - **Debian / Ubuntu**: `sudo apt install libgtk-3-dev pkg-config make`
  - **Windows (MSYS2 / Alire)**: Alire가 MSYS2 `mingw-w64-x86_64-gtk3`를 자동 연동
- (선택) SPARK 형식 검증용 GNATprove: `alr install gnatprove`
- (선택) 코드 포맷터: `alr install gnatformat`

## 실행 방법

### Linux / macOS

```sh
./scripts/run.sh
```

빌드 및 테스트만 수행하고 GUI 창을 띄우지 않으려면:

```sh
./scripts/run.sh --check-only
```

특정 데이터 파일을 지정해 직접 실행하려면:

```sh
cd apps/inventory_gtk
alr build
./bin/inventory_gtk --data ../../inventory_data.csv
```

### Windows (PowerShell)

```powershell
.\scripts\run.ps1
```

빌드 및 테스트만 수행하려면 `.\scripts\run.ps1 -CheckOnly`를 사용합니다.

## 테스트 및 SPARK 형식 검증

### 단위 테스트

```sh
(cd packages/inventory_domain && alr exec -- gprbuild -P inventory_tests.gpr && ./bin/test_inventory_domain)
(cd packages/inventory_application && alr exec -- gprbuild -P inventory_tests.gpr && ./bin/test_inventory_application)
(cd apps/inventory_gtk && alr exec -- gprbuild -P inventory_gtk_tests.gpr && ./bin/test_inventory_csv)
```

### GNATprove 형식 검증

```sh
./scripts/prove.sh
```

검증 항목:
- `Valid_Store` 불변식(모든 저장 항목 유효성 및 SKU 중복 불가)의 `Initialize`, `Add_Item`, `Update_Item`, `Delete_Item`, `Adjust_Quantity` 전후 보존
- 고정 용량(`Max_Items = 256`) 배열 인덱스 경계 안전성 및 삭제 시 원소 이동 무결성
- `Line_Value`, `Total_Quantity`, `Total_Value` 계산의 64비트 정수 오버플로 부재
- 모든 도메인/애플리케이션 서브프로그램의 종료성(`Always_Terminates`) 및 런타임 오류 부재
