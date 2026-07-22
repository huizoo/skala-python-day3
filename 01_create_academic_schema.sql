-- 종합실습 1: 확장형 학사관리시스템 DDL
-- 대상 DB: academic_management

BEGIN;

CREATE SCHEMA IF NOT EXISTS academic AUTHORIZATION kimheeju;
SET search_path TO academic, public;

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
    CONSTRAINT chk_professors_rank
        CHECK (professor_rank IN ('FULL_TIME_LECTURER', 'ASSISTANT', 'ASSOCIATE', 'FULL')),
    CONSTRAINT chk_professors_status
        CHECK (employment_status IN ('ACTIVE', 'LEAVE', 'RETIRED'))
);

-- departments와 professors의 순환 참조는 두 테이블 생성 후 추가한다.
ALTER TABLE departments
    ADD CONSTRAINT fk_departments_head_professor
    FOREIGN KEY (head_professor_id)
    REFERENCES professors (professor_id)
    ON DELETE SET NULL,
    ADD CONSTRAINT uq_departments_head_professor
    UNIQUE (head_professor_id);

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
    CONSTRAINT chk_students_status
        CHECK (academic_status IN ('ENROLLED', 'LEAVE', 'GRADUATED', 'EXPELLED'))
);

CREATE TABLE student_majors (
    student_major_id   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id         BIGINT      NOT NULL,
    department_id      BIGINT      NOT NULL,
    major_type         VARCHAR(20) NOT NULL,
    start_date         DATE        NOT NULL,
    end_date           DATE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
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
    CONSTRAINT chk_sections_status
        CHECK (section_status IN ('PLANNED', 'OPEN', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED'))
);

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

COMMIT;

