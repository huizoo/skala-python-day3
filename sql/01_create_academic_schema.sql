-- ============================================================================
-- 학사관리시스템 데이터베이스 스키마
-- ============================================================================
-- DBMS       : PostgreSQL 17
-- Database   : academic_management
-- Schema     : academic
-- 목적       : 학과·학생·교수·교과목·분반·시간표·수강신청 데이터 관리
-- 실행 전제  : academic_management 데이터베이스에 접속한 상태에서 실행
-- 실행 정책  : 일반 DDL을 하나의 트랜잭션으로 처리해 오류 발생 시 전체 롤백
-- ============================================================================

-- 실행 환경 확인
-- 데이터베이스 인코딩은 UTF8이어야 하며 로케일과 타임존은 프로젝트 정책과 일치해야 한다.
SHOW server_encoding;
SELECT datname,
       pg_encoding_to_char(encoding) AS database_encoding,
       datcollate,
       datctype
FROM pg_database
WHERE datname = current_database();
SHOW timezone;

BEGIN;

-- 모든 테이블 이름 앞에 academic을 반복하지 않도록 검색 경로를 지정한다.
-- public은 PostgreSQL 기본 함수와 확장 객체를 찾기 위한 보조 경로로 유지한다.
CREATE SCHEMA IF NOT EXISTS academic AUTHORIZATION kimheeju;
SET search_path TO academic, public;

-- [1. 학과]
-- 학생·교수·교과목이 공통으로 참조하는 상위 엔터티이므로 가장 먼저 생성한다.
-- department_id는 관계가 바뀌어도 변하지 않는 숫자 대체키를 사용한다.
-- 학과 코드와 이름은 업무상 중복될 수 없지만 변경 가능하므로 PK가 아닌 UNIQUE로 둔다.
-- head_professor_id는 professors가 아직 없으므로 컬럼만 먼저 만들고 FK는 뒤에서 추가한다.
CREATE TABLE departments (
    department_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department_code     VARCHAR(20)  NOT NULL UNIQUE,
    department_name     VARCHAR(100) NOT NULL UNIQUE,
    office_location     VARCHAR(100),
    office_phone        VARCHAR(30),
    head_professor_id   BIGINT,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- [2. 교수]
-- 교수는 정확히 한 학과에 소속되므로 department_id를 NOT NULL FK로 둔다.
-- 교수번호와 이메일은 외부에서 식별·검색하는 자연키이므로 각각 UNIQUE를 적용한다.
-- 직급과 재직 상태는 현재 범위가 작고 안정적이어서 CHECK로 제한한다.
-- 값별 설명이나 유효기간 관리가 필요해지면 Lookup 테이블로 분리할 수 있다.
CREATE TABLE professors (
    professor_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    professor_no        VARCHAR(20)  NOT NULL UNIQUE,
    name                VARCHAR(100) NOT NULL,
    email               VARCHAR(255) NOT NULL UNIQUE,
    phone               VARCHAR(30),
    hire_date           DATE         NOT NULL,
    professor_rank      VARCHAR(20)  NOT NULL,
    employment_status   VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE',
    department_id       BIGINT       NOT NULL,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_professors_department
        FOREIGN KEY (department_id)
        REFERENCES departments (department_id)
        ON DELETE RESTRICT,
    -- 값의 범위가 작고 변경 빈도가 낮아 CHECK로 관리한다.
    -- 값의 변경이 잦아지면 professor_rank_types Lookup 테이블로 분리한다.
    CONSTRAINT chk_professors_rank
        CHECK (professor_rank IN ('FULL_TIME_LECTURER', 'ASSISTANT', 'ASSOCIATE', 'FULL')),
    CONSTRAINT chk_professors_status
        CHECK (employment_status IN ('ACTIVE', 'LEAVE', 'RETIRED'))
);

-- departments와 professors의 순환 참조는 두 테이블 생성 후 추가한다.
-- SET NULL은 학과장 교수가 삭제되어도 학과 자체는 보존하기 위한 정책이다.
-- UNIQUE는 한 명의 교수가 동시에 여러 학과의 학과장이 되는 것을 방지한다.
ALTER TABLE departments
    ADD CONSTRAINT fk_departments_head_professor
    FOREIGN KEY (head_professor_id)
    REFERENCES professors (professor_id)
    ON DELETE SET NULL,
    ADD CONSTRAINT uq_departments_head_professor
    UNIQUE (head_professor_id);

-- [3. 학생]
-- 학생은 반드시 하나의 주전공 학과를 가지므로 primary_department_id는 NOT NULL이다.
-- 지도교수는 배정되지 않을 수 있으므로 NULL을 허용하고, 교수 삭제 시 SET NULL로 처리한다.
-- current_grade와 academic_status는 잘못된 범위·상태 입력을 CHECK로 차단한다.
-- phone은 모든 학생에게 반드시 존재하는 정보가 아니므로 NULL을 허용한다.
CREATE TABLE students (
    student_id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_no             VARCHAR(20)  NOT NULL UNIQUE,
    name                   VARCHAR(100) NOT NULL,
    email                  VARCHAR(255) NOT NULL UNIQUE,
    phone                  VARCHAR(30),
    admission_date         DATE         NOT NULL,
    current_grade          SMALLINT     NOT NULL,
    academic_status        VARCHAR(20)  NOT NULL DEFAULT 'ENROLLED',
    primary_department_id  BIGINT       NOT NULL,
    advisor_professor_id   BIGINT,
    created_at             TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at             TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_students_primary_department
        FOREIGN KEY (primary_department_id)
        REFERENCES departments (department_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_students_advisor
        FOREIGN KEY (advisor_professor_id)
        REFERENCES professors (professor_id)
        ON DELETE SET NULL,
    CONSTRAINT chk_students_grade
        CHECK (current_grade BETWEEN 1 AND 4),
    -- 학적 상태의 설명·유효기간 관리가 필요해지면 Lookup 테이블로 분리한다.
    CONSTRAINT chk_students_status
        CHECK (academic_status IN ('ENROLLED', 'LEAVE', 'GRADUATED', 'EXPELLED'))
);

-- [4. 학생 전공 이력]
-- 학생과 학과의 N:M 관계를 해소하며 주전공·복수전공·부전공과 기간 이력을 관리한다.
-- 별도 student_major_id를 PK로 두어 한 학생의 전공 변경 이력을 개별 행으로 식별한다.
-- 학생 삭제 시 개인 소유 이력도 함께 삭제하되, 사용 중인 학과 삭제는 RESTRICT한다.
-- end_date가 start_date보다 빠른 잘못된 기간은 CHECK로 차단한다.
CREATE TABLE student_majors (
    student_major_id   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id         BIGINT      NOT NULL,
    department_id      BIGINT      NOT NULL,
    major_type         VARCHAR(20) NOT NULL,
    start_date         DATE        NOT NULL,
    end_date           DATE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_student_majors_student
        FOREIGN KEY (student_id)
        REFERENCES students (student_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_student_majors_department
        FOREIGN KEY (department_id)
        REFERENCES departments (department_id)
        ON DELETE RESTRICT,
    CONSTRAINT uq_student_majors_history
        UNIQUE (student_id, department_id, major_type, start_date),
    CONSTRAINT chk_student_majors_type
        CHECK (major_type IN ('PRIMARY', 'DOUBLE', 'MINOR')),
    CONSTRAINT chk_student_majors_dates
        CHECK (end_date IS NULL OR end_date >= start_date)
);

-- [5. 교과목]
-- 교과목 편람의 정의를 저장하며, 특정 학기의 실제 개설 분반과 분리한다.
-- course_code는 업무상 고유하지만 변경될 수 있어 대체키 course_id와 별도로 UNIQUE 처리한다.
-- 학점은 정확한 정수 범위, 강의·실습 시간은 음수가 아니며 합계가 0보다 크도록 제한한다.
-- is_active를 사용해 과거 과목을 삭제하지 않고 폐지·비활성 상태로 보존한다.
CREATE TABLE courses (
    course_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    course_code        VARCHAR(20)  NOT NULL UNIQUE,
    course_name        VARCHAR(150) NOT NULL,
    credits            SMALLINT     NOT NULL,
    lecture_hours      SMALLINT     NOT NULL DEFAULT 0,
    practice_hours     SMALLINT     NOT NULL DEFAULT 0,
    course_type        VARCHAR(30)  NOT NULL,
    is_active          BOOLEAN      NOT NULL DEFAULT TRUE,
    department_id      BIGINT       NOT NULL,
    created_at         TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_courses_department
        FOREIGN KEY (department_id)
        REFERENCES departments (department_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_courses_credits
        CHECK (credits BETWEEN 1 AND 6),
    CONSTRAINT chk_courses_hours
        CHECK (lecture_hours >= 0 AND practice_hours >= 0
               AND lecture_hours + practice_hours > 0),
    CONSTRAINT chk_courses_type
        CHECK (course_type IN ('MAJOR_REQUIRED', 'MAJOR_ELECTIVE',
                               'GENERAL_REQUIRED', 'GENERAL_ELECTIVE'))
);

-- [6. 선수과목]
-- courses가 자기 자신과 N:M 관계를 맺는 교차 테이블이다.
-- 두 FK의 조합을 PK로 사용해 같은 선수과목 관계가 중복 저장되는 것을 막는다.
-- 직접 자기 자신을 선수과목으로 지정하는 경우는 CHECK로 차단한다.
-- 여러 단계를 거친 순환 관계는 한 행만 보는 CHECK로 판단할 수 없어 재귀 조회나 트리거가 필요하다.
CREATE TABLE course_prerequisites (
    course_id               BIGINT        NOT NULL,
    prerequisite_course_id  BIGINT        NOT NULL,
    minimum_score           NUMERIC(5, 2) NOT NULL DEFAULT 60,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (course_id, prerequisite_course_id),
    CONSTRAINT fk_prerequisites_course
        FOREIGN KEY (course_id)
        REFERENCES courses (course_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_prerequisites_required_course
        FOREIGN KEY (prerequisite_course_id)
        REFERENCES courses (course_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_prerequisites_not_self
        CHECK (course_id <> prerequisite_course_id),
    CONSTRAINT chk_prerequisites_score
        CHECK (minimum_score BETWEEN 0 AND 100)
);

-- [7. 학기]
-- 연도와 정규·계절학기를 독립 엔터티로 관리해 분반·수강신청의 기준 기간으로 사용한다.
-- 같은 연도와 학기 조합은 한 번만 생성되도록 복합 UNIQUE를 적용한다.
-- 수강신청 기간과 수업 기간의 시작·종료 순서를 CHECK로 검증한다.
-- is_current가 TRUE인 학기를 하나만 허용하려면 TRUE 행만 대상으로 하는 부분 고유 인덱스가 필요하다.
CREATE TABLE semesters (
    semester_id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    academic_year           SMALLINT    NOT NULL,
    term                    VARCHAR(10) NOT NULL,
    registration_start_date DATE        NOT NULL,
    registration_end_date   DATE        NOT NULL,
    class_start_date        DATE        NOT NULL,
    class_end_date          DATE        NOT NULL,
    is_current              BOOLEAN     NOT NULL DEFAULT FALSE,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_semesters_year_term
        UNIQUE (academic_year, term),
    CONSTRAINT chk_semesters_year
        CHECK (academic_year BETWEEN 2000 AND 2100),
    CONSTRAINT chk_semesters_term
        CHECK (term IN ('SPRING', 'SUMMER', 'FALL', 'WINTER')),
    CONSTRAINT chk_semesters_registration_dates
        CHECK (registration_start_date <= registration_end_date),
    CONSTRAINT chk_semesters_class_dates
        CHECK (class_start_date <= class_end_date),
    CONSTRAINT chk_semesters_registration_before_class
        CHECK (registration_end_date <= class_start_date)
);

-- [8. 강의 분반]
-- 교과목 자체와 달리 특정 학기에 실제 개설되는 수업 단위를 표현한다.
-- 같은 학기·과목에서 분반 번호가 중복되지 않도록 복합 UNIQUE를 적용한다.
-- 수강 인원은 중복 저장하지 않고 enrollments를 COUNT해 계산하며, 여기에는 정원만 저장한다.
-- 강좌 상태는 삭제 대신 예정·진행·종료·폐강 이력을 보존하기 위해 사용한다.
CREATE TABLE course_sections (
    section_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    course_id         BIGINT      NOT NULL,
    semester_id       BIGINT      NOT NULL,
    section_number    VARCHAR(10) NOT NULL,
    capacity          INTEGER     NOT NULL,
    delivery_mode     VARCHAR(20) NOT NULL,
    section_status    VARCHAR(20) NOT NULL DEFAULT 'PLANNED',
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_sections_course
        FOREIGN KEY (course_id)
        REFERENCES courses (course_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_sections_semester
        FOREIGN KEY (semester_id)
        REFERENCES semesters (semester_id)
        ON DELETE RESTRICT,
    CONSTRAINT uq_sections_semester_course_number
        UNIQUE (semester_id, course_id, section_number),
    CONSTRAINT chk_sections_capacity
        CHECK (capacity > 0),
    CONSTRAINT chk_sections_delivery_mode
        CHECK (delivery_mode IN ('IN_PERSON', 'ONLINE', 'HYBRID')),
    -- 강좌 상태 흐름이 복잡해지면 상태 Lookup 테이블과 전이 규칙으로 확장한다.
    CONSTRAINT chk_sections_status
        CHECK (section_status IN ('PLANNED', 'OPEN', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED'))
);

-- [9. 분반 담당 교수]
-- 교수와 분반의 N:M 관계를 해소해 팀티칭과 주·공동 담당을 표현한다.
-- 같은 교수가 같은 분반에 중복 배정되지 않도록 두 FK를 복합 PK로 사용한다.
-- responsibility_rate 합계 100% 규칙은 여러 행의 합계를 계산해야 하므로 CHECK가 아닌 트리거가 필요하다.
CREATE TABLE section_instructors (
    section_id          BIGINT        NOT NULL,
    professor_id        BIGINT        NOT NULL,
    instructor_role     VARCHAR(20)   NOT NULL,
    responsibility_rate NUMERIC(5, 2) NOT NULL,
    assigned_at         TIMESTAMPTZ   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (section_id, professor_id),
    CONSTRAINT fk_section_instructors_section
        FOREIGN KEY (section_id)
        REFERENCES course_sections (section_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_section_instructors_professor
        FOREIGN KEY (professor_id)
        REFERENCES professors (professor_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_section_instructors_role
        CHECK (instructor_role IN ('PRIMARY', 'CO_INSTRUCTOR')),
    CONSTRAINT chk_section_instructors_rate
        CHECK (responsibility_rate > 0 AND responsibility_rate <= 100)
);

-- [10. 강의실]
-- 건물명과 호실의 조합이 실제 강의실을 고유하게 식별하므로 복합 UNIQUE를 적용한다.
-- 분반 정원과 강의실 수용 인원의 비교는 두 테이블이 필요하므로 검증 JOIN으로 확인한다.
-- 폐쇄된 강의실 이력을 보존하기 위해 삭제 대신 is_available을 사용한다.
CREATE TABLE classrooms (
    classroom_id    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    building_name   VARCHAR(100) NOT NULL,
    room_number     VARCHAR(20)  NOT NULL,
    capacity        INTEGER      NOT NULL,
    classroom_type  VARCHAR(20)  NOT NULL,
    is_available    BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_classrooms_building_room
        UNIQUE (building_name, room_number),
    CONSTRAINT chk_classrooms_capacity
        CHECK (capacity > 0),
    CONSTRAINT chk_classrooms_type
        CHECK (classroom_type IN ('GENERAL', 'COMPUTER_LAB', 'LABORATORY'))
);

-- [11. 분반 시간표]
-- 한 분반이 월·수처럼 여러 시간대를 가질 수 있으므로 course_sections와 1:N으로 분리한다.
-- day_of_week은 1~7, 수업 시작 시간은 종료 시간보다 빠르도록 CHECK를 적용한다.
-- 완전히 같은 분반 시간 행은 UNIQUE로 막되, 부분적으로 겹치는 시간대는 범위 배제 제약조건이 필요하다.
-- 강의실 삭제는 과거 시간표 보존을 위해 RESTRICT한다.
CREATE TABLE section_schedules (
    schedule_id    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    section_id     BIGINT    NOT NULL,
    classroom_id   BIGINT    NOT NULL,
    day_of_week    SMALLINT  NOT NULL,
    start_time     TIME      NOT NULL,
    end_time       TIME      NOT NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_schedules_section
        FOREIGN KEY (section_id)
        REFERENCES course_sections (section_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_schedules_classroom
        FOREIGN KEY (classroom_id)
        REFERENCES classrooms (classroom_id)
        ON DELETE RESTRICT,
    CONSTRAINT uq_schedules_exact_slot
        UNIQUE (section_id, day_of_week, start_time, end_time),
    CONSTRAINT chk_schedules_day
        CHECK (day_of_week BETWEEN 1 AND 7),
    CONSTRAINT chk_schedules_time
        CHECK (start_time < end_time)
);

-- [12. 수강신청]
-- 학생과 개설 분반의 N:M 관계를 해소하고 신청·대기·취소·성적 이력을 한곳에서 관리한다.
-- 같은 학생의 동일 분반 중복 신청은 UNIQUE로 차단하고 재신청은 기존 행의 상태를 변경한다.
-- 다른 학기의 새 분반에는 다시 신청할 수 있으므로 재수강 이력을 보존할 수 있다.
-- 대기 상태일 때만 양수 대기 순번을 허용해 상태와 부가 데이터의 일관성을 보장한다.
-- 점수·등급 연결, 정원 초과, 선수과목 이수 여부는 다른 행·테이블 조회가 필요해 함수나 트리거로 검증한다.
CREATE TABLE enrollments (
    enrollment_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id          BIGINT        NOT NULL,
    section_id          BIGINT        NOT NULL,
    enrolled_at         TIMESTAMPTZ   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    enrollment_status   VARCHAR(20)   NOT NULL DEFAULT 'ENROLLED',
    waitlist_position   INTEGER,
    score               NUMERIC(5, 2),
    letter_grade        VARCHAR(2),
    is_retake           BOOLEAN       NOT NULL DEFAULT FALSE,
    updated_at          TIMESTAMPTZ   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_enrollments_student
        FOREIGN KEY (student_id)
        REFERENCES students (student_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_enrollments_section
        FOREIGN KEY (section_id)
        REFERENCES course_sections (section_id)
        ON DELETE RESTRICT,
    CONSTRAINT uq_enrollments_student_section
        UNIQUE (student_id, section_id),
    -- CHECK는 허용 상태값을 제한하며, 상태 간 전환 순서는 OLD·NEW 값을 비교하는 트리거로 검증한다.
    CONSTRAINT chk_enrollments_status
        CHECK (enrollment_status IN ('ENROLLED', 'WAITLISTED', 'CANCELLED',
                                     'IN_PROGRESS', 'COMPLETED', 'FAILED')),
    CONSTRAINT chk_enrollments_waitlist_position
        CHECK ((enrollment_status = 'WAITLISTED' AND waitlist_position IS NOT NULL
                AND waitlist_position > 0)
               OR
               (enrollment_status <> 'WAITLISTED' AND waitlist_position IS NULL)),
    CONSTRAINT chk_enrollments_score
        CHECK (score IS NULL OR score BETWEEN 0 AND 100),
    CONSTRAINT chk_enrollments_letter_grade
        CHECK (letter_grade IS NULL OR letter_grade IN
               ('A+', 'A', 'B+', 'B', 'C+', 'C', 'D+', 'D', 'F'))
);

-- PostgreSQL은 FK를 선언해도 자식 FK 컬럼의 인덱스를 자동 생성하지 않는다.
-- PK/UNIQUE 인덱스의 선두 컬럼으로 이미 지원되는 FK는 중복 생성하지 않는다.
-- 아래 인덱스는 부모 행 삭제·수정 시 참조 행 확인과 FK JOIN 성능을 높인다.
CREATE INDEX idx_professors_department_id
    ON professors (department_id);

CREATE INDEX idx_students_primary_department_id
    ON students (primary_department_id);

CREATE INDEX idx_students_advisor_professor_id
    ON students (advisor_professor_id);

CREATE INDEX idx_student_majors_department_id
    ON student_majors (department_id);

CREATE INDEX idx_courses_department_id
    ON courses (department_id);

CREATE INDEX idx_course_prerequisites_prerequisite_id
    ON course_prerequisites (prerequisite_course_id);

CREATE INDEX idx_course_sections_course_id
    ON course_sections (course_id);

CREATE INDEX idx_section_instructors_professor_id
    ON section_instructors (professor_id);

CREATE INDEX idx_section_schedules_classroom_id
    ON section_schedules (classroom_id);

CREATE INDEX idx_enrollments_section_id
    ON enrollments (section_id);

-- created_at은 DEFAULT로 자동 입력된다.
-- DEFAULT는 INSERT 시점에만 적용되므로 updated_at은 UPDATE문에서 now()로 갱신하거나 트리거로 자동화한다.

COMMIT;
