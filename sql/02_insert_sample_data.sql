-- ============================================================================
-- 학사관리시스템 샘플 데이터
-- ============================================================================
-- Database   : academic_management
-- Schema     : academic
-- 목적       : 기본 조회, 함수, 조건식, JOIN 및 무결성 검증에 사용할 데이터 구성
-- 실행 전제  : 01_create_academic_schema.sql 실행 후 12개 대상 테이블이 비어 있는 상태
-- 실행 정책  : 전체 입력을 하나의 트랜잭션으로 처리해 오류 발생 시 전체 롤백
-- 재실행 안내: 동일 데이터를 다시 입력하면 학번·과목코드 등의 고유성 제약조건이 중복을 차단한다.
-- ============================================================================

BEGIN;

SET search_path TO academic, public;

-- 학과는 학생·교수·교과목이 공유하는 기준 데이터다.
INSERT INTO departments (
    department_code,
    department_name,
    office_location,
    office_phone
) VALUES
    ('CSE',  '컴퓨터공학과',   '공학관 301호', '02-1000-1001'),
    ('SWE',  '소프트웨어학과', '공학관 401호', '02-1000-1002'),
    ('AI',   '인공지능학과',   'AI관 201호',   '02-1000-1003'),
    ('DS',   '데이터사이언스학과', 'AI관 301호', '02-1000-1004'),
    ('EE',   '전자공학과',     '공학관 501호', '02-1000-1005'),
    ('ME',   '기계공학과',     '공학관 601호', '02-1000-1006'),
    ('BA',   '경영학과',       '경영관 201호', '02-1000-1007'),
    ('ECO',  '경제학과',       '경영관 301호', '02-1000-1008'),
    ('ENG',  '영어영문학과',   '인문관 201호', '02-1000-1009'),
    ('MATH', '수학과',         '자연관 301호', '02-1000-1010');

-- 교수는 소속 학과를 반드시 참조하며, 직급과 재직 상태가 서로 다른 사례를 포함한다.
INSERT INTO professors (
    professor_no,
    name,
    email,
    phone,
    hire_date,
    professor_rank,
    employment_status,
    department_id
)
SELECT
    v.professor_no,
    v.name,
    v.email,
    v.phone,
    v.hire_date,
    v.professor_rank,
    v.employment_status,
    d.department_id
FROM (VALUES
    ('P001', '김도현', 'dohyun.kim@univ.example', '010-1000-0001', DATE '2012-03-01', 'FULL',              'ACTIVE',  'CSE'),
    ('P002', '이서연', 'seoyeon.lee@univ.example', '010-1000-0002', DATE '2015-03-01', 'ASSOCIATE',         'ACTIVE',  'SWE'),
    ('P003', '박지훈', 'jihun.park@univ.example',  '010-1000-0003', DATE '2020-09-01', 'ASSISTANT',         'ACTIVE',  'AI'),
    ('P004', '최유진', 'yujin.choi@univ.example',  '010-1000-0004', DATE '2013-03-01', 'FULL',              'ACTIVE',  'DS'),
    ('P005', '정민수', 'minsu.jung@univ.example',  '010-1000-0005', DATE '2017-03-01', 'ASSOCIATE',         'ACTIVE',  'EE'),
    ('P006', '강하늘', 'haneul.kang@univ.example', '010-1000-0006', DATE '2021-03-01', 'ASSISTANT',         'ACTIVE',  'ME'),
    ('P007', '조은비', 'eunbi.cho@univ.example',   '010-1000-0007', DATE '2011-03-01', 'FULL',              'ACTIVE',  'BA'),
    ('P008', '윤태호', 'taeho.yoon@univ.example',  '010-1000-0008', DATE '2016-03-01', 'ASSOCIATE',         'ACTIVE',  'ECO'),
    ('P009', '장수빈', 'subin.jang@univ.example',  '010-1000-0009', DATE '2019-09-01', 'ASSISTANT',         'ACTIVE',  'ENG'),
    ('P010', '임준호', 'junho.lim@univ.example',   '010-1000-0010', DATE '2010-03-01', 'FULL',              'ACTIVE',  'MATH'),
    ('P011', '한지민', 'jimin.han@univ.example',   NULL,            DATE '2023-03-01', 'FULL_TIME_LECTURER', 'ACTIVE',  'CSE'),
    ('P012', '신예린', 'yerin.shin@univ.example',  NULL,            DATE '2018-03-01', 'ASSOCIATE',         'LEAVE',   'AI')
) AS v(
    professor_no,
    name,
    email,
    phone,
    hire_date,
    professor_rank,
    employment_status,
    department_code
)
JOIN departments d
    ON d.department_code = v.department_code;

-- 학과장은 교수 생성 후 지정한다. updated_at도 함께 변경해 수정 시각을 보존한다.
UPDATE departments d
SET head_professor_id = p.professor_id,
    updated_at = CURRENT_TIMESTAMP
FROM professors p
WHERE (d.department_code, p.professor_no) IN (
    ('CSE', 'P001'),
    ('SWE', 'P002'),
    ('AI', 'P003'),
    ('DS', 'P004'),
    ('EE', 'P005'),
    ('ME', 'P006'),
    ('BA', 'P007'),
    ('ECO', 'P008'),
    ('ENG', 'P009'),
    ('MATH', 'P010')
);

-- 학생은 학년·학적 상태·NULL 연락처가 섞이도록 구성해 조건 및 NULL 조회에 사용한다.
INSERT INTO students (
    student_no,
    name,
    email,
    phone,
    admission_date,
    current_grade,
    academic_status,
    primary_department_id,
    advisor_professor_id
)
SELECT
    v.student_no,
    v.name,
    v.email,
    v.phone,
    v.admission_date,
    v.current_grade,
    v.academic_status,
    d.department_id,
    p.professor_id
FROM (VALUES
    ('S2024001', '김민준', 'minjun.kim@student.example',  '010-2000-0001', DATE '2024-03-02', 3, 'ENROLLED',   'CSE',  'P001'),
    ('S2024002', '이하윤', 'hayoon.lee@student.example',  '010-2000-0002', DATE '2024-03-02', 3, 'ENROLLED',   'SWE',  'P002'),
    ('S2024003', '박서준', 'seojun.park@student.example', NULL,            DATE '2024-03-02', 3, 'LEAVE',      'AI',   'P003'),
    ('S2024004', '최지우', 'jiwoo.choi@student.example',  '010-2000-0004', DATE '2024-03-02', 3, 'ENROLLED',   'DS',   'P004'),
    ('S2025001', '정도윤', 'doyoon.jung@student.example', '010-2000-0005', DATE '2025-03-03', 2, 'ENROLLED',   'CSE',  'P011'),
    ('S2025002', '강서아', 'seoa.kang@student.example',   NULL,            DATE '2025-03-03', 2, 'ENROLLED',   'AI',   'P003'),
    ('S2025003', '조현우', 'hyunwoo.cho@student.example', '010-2000-0007', DATE '2025-03-03', 2, 'ENROLLED',   'MATH', 'P010'),
    ('S2025004', '윤채원', 'chaewon.yoon@student.example','010-2000-0008', DATE '2025-03-03', 2, 'ENROLLED',   'SWE',  'P002'),
    ('S2025005', '장시우', 'siwoo.jang@student.example',  '010-2000-0009', DATE '2025-03-03', 2, 'ENROLLED',   'DS',   'P004'),
    ('S2025006', '임나은', 'naeun.lim@student.example',   NULL,            DATE '2025-03-03', 2, 'ENROLLED',   'AI',   'P003'),
    ('S2026001', '한유준', 'yujun.han@student.example',   '010-2000-0011', DATE '2026-03-02', 1, 'ENROLLED',   'CSE',  'P011'),
    ('S2026002', '신서윤', 'seoyoon.shin@student.example','010-2000-0012', DATE '2026-03-02', 1, 'ENROLLED',   'BA',   'P007'),
    ('S2026003', '오지호', 'jiho.oh@student.example',     NULL,            DATE '2026-03-02', 1, 'ENROLLED',   'EE',   'P005'),
    ('S2026004', '서예은', 'yeeun.seo@student.example',   '010-2000-0014', DATE '2026-03-02', 1, 'ENROLLED',   'ENG',  'P009'),
    ('S2026005', '권하준', 'hajun.kwon@student.example',  '010-2000-0015', DATE '2026-03-02', 1, 'ENROLLED',   'ME',   'P006')
) AS v(
    student_no,
    name,
    email,
    phone,
    admission_date,
    current_grade,
    academic_status,
    department_code,
    advisor_professor_no
)
JOIN departments d
    ON d.department_code = v.department_code
LEFT JOIN professors p
    ON p.professor_no = v.advisor_professor_no;

-- 모든 학생의 현재 주전공을 이력 테이블에도 등록한다.
INSERT INTO student_majors (
    student_id,
    department_id,
    major_type,
    start_date
)
SELECT
    s.student_id,
    s.primary_department_id,
    'PRIMARY',
    s.admission_date
FROM students s;

-- 복수전공·부전공·종료된 전공 사례를 추가한다.
INSERT INTO student_majors (
    student_id,
    department_id,
    major_type,
    start_date,
    end_date
)
SELECT
    s.student_id,
    d.department_id,
    v.major_type,
    v.start_date,
    v.end_date
FROM (VALUES
    ('S2024001', 'AI',   'DOUBLE', DATE '2025-03-03', NULL),
    ('S2024002', 'DS',   'MINOR',  DATE '2025-03-03', NULL),
    ('S2024003', 'MATH', 'MINOR',  DATE '2025-03-03', NULL),
    ('S2025001', 'BA',   'DOUBLE', DATE '2026-03-02', NULL),
    ('S2025002', 'MATH', 'MINOR',  DATE '2026-03-02', NULL),
    ('S2025003', 'CSE',  'DOUBLE', DATE '2025-09-01', DATE '2026-02-20')
) AS v(student_no, department_code, major_type, start_date, end_date)
JOIN students s
    ON s.student_no = v.student_no
JOIN departments d
    ON d.department_code = v.department_code;

-- 교과목 정의와 실제 개설 분반을 분리해 학기별 운영 이력을 보존한다.
INSERT INTO courses (
    course_code,
    course_name,
    credits,
    lecture_hours,
    practice_hours,
    course_type,
    is_active,
    department_id
)
SELECT
    v.course_code,
    v.course_name,
    v.credits,
    v.lecture_hours,
    v.practice_hours,
    v.course_type,
    v.is_active,
    d.department_id
FROM (VALUES
    ('CSE101',  '프로그래밍 기초',    3, 2, 2, 'MAJOR_REQUIRED',  TRUE,  'CSE'),
    ('CSE201',  '자료구조',           3, 3, 1, 'MAJOR_REQUIRED',  TRUE,  'CSE'),
    ('CSE301',  '알고리즘',           3, 3, 1, 'MAJOR_REQUIRED',  TRUE,  'CSE'),
    ('DS101',   '통계학 기초',        3, 3, 0, 'MAJOR_REQUIRED',  TRUE,  'DS'),
    ('DS201',   '데이터베이스 기초',  3, 2, 2, 'MAJOR_REQUIRED',  TRUE,  'DS'),
    ('AI101',   '인공지능 개론',      3, 3, 0, 'MAJOR_REQUIRED',  TRUE,  'AI'),
    ('AI201',   '머신러닝',           3, 2, 2, 'MAJOR_REQUIRED',  TRUE,  'AI'),
    ('AI301',   '딥러닝',             3, 2, 2, 'MAJOR_ELECTIVE',  TRUE,  'AI'),
    ('SWE201',  '소프트웨어공학',     3, 3, 0, 'MAJOR_REQUIRED',  TRUE,  'SWE'),
    ('SWE301',  '웹 애플리케이션',    3, 2, 2, 'MAJOR_ELECTIVE',  TRUE,  'SWE'),
    ('MATH101', '미적분학',           3, 3, 0, 'MAJOR_REQUIRED',  TRUE,  'MATH'),
    ('MATH201', '선형대수학',         3, 3, 0, 'MAJOR_REQUIRED',  TRUE,  'MATH'),
    ('BA101',   '경영학 원론',        3, 3, 0, 'GENERAL_ELECTIVE',TRUE,  'BA'),
    ('ECO101',  '경제학 원론',        3, 3, 0, 'GENERAL_ELECTIVE',TRUE,  'ECO'),
    ('ENG101',  '아카데믹 영어',      2, 2, 0, 'GENERAL_REQUIRED',TRUE,  'ENG')
) AS v(
    course_code,
    course_name,
    credits,
    lecture_hours,
    practice_hours,
    course_type,
    is_active,
    department_code
)
JOIN departments d
    ON d.department_code = v.department_code;

-- 선수과목 관계는 기초 과목에서 고급 과목으로만 이어져 순환하지 않는다.
INSERT INTO course_prerequisites (
    course_id,
    prerequisite_course_id,
    minimum_score
)
SELECT
    course.course_id,
    prerequisite.course_id,
    v.minimum_score
FROM (VALUES
    ('CSE201', 'CSE101', 60.00),
    ('CSE301', 'CSE201', 60.00),
    ('DS101',  'MATH101',60.00),
    ('DS201',  'CSE101', 60.00),
    ('AI201',  'AI101',  65.00),
    ('AI201',  'MATH201',60.00),
    ('AI201',  'DS101',  60.00),
    ('AI301',  'AI201',  70.00),
    ('SWE201', 'CSE101', 60.00),
    ('SWE301', 'SWE201', 60.00)
) AS v(course_code, prerequisite_code, minimum_score)
JOIN courses course
    ON course.course_code = v.course_code
JOIN courses prerequisite
    ON prerequisite.course_code = v.prerequisite_code;

-- 정규학기와 계절학기를 함께 입력하며 현재 학기는 2026년 여름학기로 지정한다.
INSERT INTO semesters (
    academic_year,
    term,
    registration_start_date,
    registration_end_date,
    class_start_date,
    class_end_date,
    is_current
) VALUES
    (2024, 'SPRING', DATE '2024-02-01', DATE '2024-02-20', DATE '2024-03-02', DATE '2024-06-20', FALSE),
    (2024, 'SUMMER', DATE '2024-06-01', DATE '2024-06-15', DATE '2024-06-24', DATE '2024-08-09', FALSE),
    (2024, 'FALL',   DATE '2024-08-01', DATE '2024-08-20', DATE '2024-09-01', DATE '2024-12-20', FALSE),
    (2024, 'WINTER', DATE '2024-12-01', DATE '2024-12-15', DATE '2024-12-23', DATE '2025-02-07', FALSE),
    (2025, 'SPRING', DATE '2025-02-01', DATE '2025-02-20', DATE '2025-03-03', DATE '2025-06-20', FALSE),
    (2025, 'SUMMER', DATE '2025-06-01', DATE '2025-06-15', DATE '2025-06-23', DATE '2025-08-08', FALSE),
    (2025, 'FALL',   DATE '2025-08-01', DATE '2025-08-20', DATE '2025-09-01', DATE '2025-12-19', FALSE),
    (2025, 'WINTER', DATE '2025-12-01', DATE '2025-12-15', DATE '2025-12-22', DATE '2026-02-06', FALSE),
    (2026, 'SPRING', DATE '2026-02-02', DATE '2026-02-20', DATE '2026-03-02', DATE '2026-06-19', FALSE),
    (2026, 'SUMMER', DATE '2026-06-01', DATE '2026-06-15', DATE '2026-06-29', DATE '2026-08-14', TRUE);

-- 분반에는 완료된 정규학기와 진행 중인 계절학기 사례를 함께 구성한다.
INSERT INTO course_sections (
    course_id,
    semester_id,
    section_number,
    capacity,
    delivery_mode,
    section_status
)
SELECT
    c.course_id,
    s.semester_id,
    v.section_number,
    v.capacity,
    v.delivery_mode,
    v.section_status
FROM (VALUES
    ('CSE101',  2026, 'SPRING', '01', 40, 'IN_PERSON', 'COMPLETED'),
    ('CSE201',  2026, 'SPRING', '01', 35, 'IN_PERSON', 'COMPLETED'),
    ('CSE301',  2026, 'SPRING', '01', 30, 'IN_PERSON', 'COMPLETED'),
    ('DS201',   2026, 'SPRING', '01', 35, 'IN_PERSON', 'COMPLETED'),
    ('AI101',   2026, 'SPRING', '01', 40, 'IN_PERSON', 'COMPLETED'),
    ('AI201',   2026, 'SPRING', '01', 30, 'HYBRID',    'COMPLETED'),
    ('MATH101', 2026, 'SPRING', '01', 50, 'IN_PERSON', 'COMPLETED'),
    ('SWE201',  2026, 'SPRING', '01', 35, 'IN_PERSON', 'COMPLETED'),
    ('CSE101',  2026, 'SUMMER', '01', 20, 'ONLINE',    'IN_PROGRESS'),
    ('CSE201',  2026, 'SUMMER', '01', 20, 'HYBRID',    'IN_PROGRESS'),
    ('AI101',   2026, 'SUMMER', '01', 25, 'ONLINE',    'IN_PROGRESS'),
    ('DS101',   2026, 'SUMMER', '01', 30, 'IN_PERSON', 'IN_PROGRESS'),
    ('MATH201', 2026, 'SUMMER', '01', 30, 'HYBRID',    'IN_PROGRESS'),
    ('SWE301',  2026, 'SUMMER', '01', 25, 'IN_PERSON', 'IN_PROGRESS'),
    ('ENG101',  2026, 'SUMMER', '01', 30, 'IN_PERSON', 'IN_PROGRESS'),
    ('BA101',   2026, 'SUMMER', '01', 35, 'IN_PERSON', 'IN_PROGRESS')
) AS v(
    course_code,
    academic_year,
    term,
    section_number,
    capacity,
    delivery_mode,
    section_status
)
JOIN courses c
    ON c.course_code = v.course_code
JOIN semesters s
    ON s.academic_year = v.academic_year
   AND s.term = v.term;

-- 교수 배정에는 단독 강의와 공동 강의 사례를 모두 포함한다.
INSERT INTO section_instructors (
    section_id,
    professor_id,
    instructor_role,
    responsibility_rate
)
SELECT
    cs.section_id,
    p.professor_id,
    v.instructor_role,
    v.responsibility_rate
FROM (VALUES
    ('CSE101',  2026, 'SPRING', '01', 'P001', 'PRIMARY',       60.00),
    ('CSE101',  2026, 'SPRING', '01', 'P011', 'CO_INSTRUCTOR', 40.00),
    ('CSE201',  2026, 'SPRING', '01', 'P011', 'PRIMARY',      100.00),
    ('CSE301',  2026, 'SPRING', '01', 'P001', 'PRIMARY',      100.00),
    ('DS201',   2026, 'SPRING', '01', 'P004', 'PRIMARY',      100.00),
    ('AI101',   2026, 'SPRING', '01', 'P003', 'PRIMARY',      100.00),
    ('AI201',   2026, 'SPRING', '01', 'P003', 'PRIMARY',       60.00),
    ('AI201',   2026, 'SPRING', '01', 'P012', 'CO_INSTRUCTOR', 40.00),
    ('MATH101', 2026, 'SPRING', '01', 'P010', 'PRIMARY',      100.00),
    ('SWE201',  2026, 'SPRING', '01', 'P002', 'PRIMARY',      100.00),
    ('CSE101',  2026, 'SUMMER', '01', 'P011', 'PRIMARY',      100.00),
    ('CSE201',  2026, 'SUMMER', '01', 'P001', 'PRIMARY',      100.00),
    ('AI101',   2026, 'SUMMER', '01', 'P003', 'PRIMARY',      100.00),
    ('DS101',   2026, 'SUMMER', '01', 'P004', 'PRIMARY',      100.00),
    ('MATH201', 2026, 'SUMMER', '01', 'P010', 'PRIMARY',      100.00),
    ('SWE301',  2026, 'SUMMER', '01', 'P002', 'PRIMARY',       70.00),
    ('SWE301',  2026, 'SUMMER', '01', 'P011', 'CO_INSTRUCTOR', 30.00),
    ('ENG101',  2026, 'SUMMER', '01', 'P009', 'PRIMARY',      100.00),
    ('BA101',   2026, 'SUMMER', '01', 'P007', 'PRIMARY',      100.00)
) AS v(
    course_code,
    academic_year,
    term,
    section_number,
    professor_no,
    instructor_role,
    responsibility_rate
)
JOIN courses c
    ON c.course_code = v.course_code
JOIN semesters s
    ON s.academic_year = v.academic_year
   AND s.term = v.term
JOIN course_sections cs
    ON cs.course_id = c.course_id
   AND cs.semester_id = s.semester_id
   AND cs.section_number = v.section_number
JOIN professors p
    ON p.professor_no = v.professor_no;

-- 강의실은 건물·호실·수용 인원·유형이 서로 다른 사례로 구성한다.
INSERT INTO classrooms (
    building_name,
    room_number,
    capacity,
    classroom_type,
    is_available
) VALUES
    ('공학관', 'A101', 50, 'GENERAL',      TRUE),
    ('공학관', 'A102', 40, 'GENERAL',      TRUE),
    ('공학관', 'A201', 35, 'COMPUTER_LAB', TRUE),
    ('AI관',   'B101', 40, 'COMPUTER_LAB', TRUE),
    ('자연관', 'C101', 60, 'GENERAL',      TRUE),
    ('자연관', 'C202', 30, 'LABORATORY',   TRUE),
    ('경영관', 'D101', 50, 'GENERAL',      TRUE),
    ('인문관', 'E101', 40, 'GENERAL',      TRUE),
    ('혁신관', 'F101', 25, 'COMPUTER_LAB', TRUE),
    ('혁신관', 'F202', 30, 'GENERAL',      FALSE);

-- 온라인 분반은 강의실을 배정하지 않고, 대면·혼합 분반에만 시간표를 입력한다.
INSERT INTO section_schedules (
    section_id,
    classroom_id,
    day_of_week,
    start_time,
    end_time
)
SELECT
    cs.section_id,
    cr.classroom_id,
    v.day_of_week,
    v.start_time,
    v.end_time
FROM (VALUES
    ('CSE101',  2026, 'SPRING', '01', 1, TIME '09:00', TIME '10:15', '공학관', 'A201'),
    ('CSE101',  2026, 'SPRING', '01', 3, TIME '09:00', TIME '10:15', '공학관', 'A201'),
    ('CSE201',  2026, 'SPRING', '01', 2, TIME '10:30', TIME '11:45', '공학관', 'A201'),
    ('CSE201',  2026, 'SPRING', '01', 4, TIME '10:30', TIME '11:45', '공학관', 'A201'),
    ('CSE301',  2026, 'SPRING', '01', 1, TIME '13:00', TIME '14:15', '공학관', 'A102'),
    ('CSE301',  2026, 'SPRING', '01', 3, TIME '13:00', TIME '14:15', '공학관', 'A102'),
    ('DS201',   2026, 'SPRING', '01', 2, TIME '13:00', TIME '14:15', 'AI관',   'B101'),
    ('DS201',   2026, 'SPRING', '01', 4, TIME '13:00', TIME '14:15', 'AI관',   'B101'),
    ('AI101',   2026, 'SPRING', '01', 1, TIME '15:00', TIME '16:15', 'AI관',   'B101'),
    ('AI101',   2026, 'SPRING', '01', 3, TIME '15:00', TIME '16:15', 'AI관',   'B101'),
    ('AI201',   2026, 'SPRING', '01', 2, TIME '15:00', TIME '16:15', 'AI관',   'B101'),
    ('MATH101', 2026, 'SPRING', '01', 1, TIME '10:30', TIME '11:45', '자연관', 'C101'),
    ('MATH101', 2026, 'SPRING', '01', 3, TIME '10:30', TIME '11:45', '자연관', 'C101'),
    ('SWE201',  2026, 'SPRING', '01', 2, TIME '09:00', TIME '10:15', '공학관', 'A102'),
    ('SWE201',  2026, 'SPRING', '01', 4, TIME '09:00', TIME '10:15', '공학관', 'A102'),
    ('CSE201',  2026, 'SUMMER', '01', 1, TIME '09:00', TIME '11:30', '공학관', 'A201'),
    ('DS101',   2026, 'SUMMER', '01', 2, TIME '09:00', TIME '11:30', '자연관', 'C101'),
    ('MATH201', 2026, 'SUMMER', '01', 3, TIME '09:00', TIME '11:30', '자연관', 'C101'),
    ('SWE301',  2026, 'SUMMER', '01', 4, TIME '09:00', TIME '11:30', '혁신관', 'F101'),
    ('ENG101',  2026, 'SUMMER', '01', 2, TIME '13:00', TIME '15:30', '인문관', 'E101'),
    ('BA101',   2026, 'SUMMER', '01', 3, TIME '13:00', TIME '15:30', '경영관', 'D101')
) AS v(
    course_code,
    academic_year,
    term,
    section_number,
    day_of_week,
    start_time,
    end_time,
    building_name,
    room_number
)
JOIN courses c
    ON c.course_code = v.course_code
JOIN semesters s
    ON s.academic_year = v.academic_year
   AND s.term = v.term
JOIN course_sections cs
    ON cs.course_id = c.course_id
   AND cs.semester_id = s.semester_id
   AND cs.section_number = v.section_number
JOIN classrooms cr
    ON cr.building_name = v.building_name
   AND cr.room_number = v.room_number;

-- 수강신청은 완료·낙제·진행·대기·취소·재수강 사례를 포함한다.
INSERT INTO enrollments (
    student_id,
    section_id,
    enrollment_status,
    waitlist_position,
    score,
    letter_grade,
    is_retake
)
SELECT
    st.student_id,
    cs.section_id,
    v.enrollment_status,
    v.waitlist_position,
    v.score,
    v.letter_grade,
    v.is_retake
FROM (VALUES
    ('S2024001', 'CSE201',  2026, 'SPRING', '01', 'COMPLETED',   NULL, 92.00, 'A',  FALSE),
    ('S2024001', 'AI101',   2026, 'SPRING', '01', 'COMPLETED',   NULL, 85.00, 'B+', FALSE),
    ('S2024002', 'CSE201',  2026, 'SPRING', '01', 'FAILED',      NULL, 58.00, 'F',  FALSE),
    ('S2024003', 'AI101',   2026, 'SPRING', '01', 'COMPLETED',   NULL, 95.00, 'A+', FALSE),
    ('S2024004', 'DS201',   2026, 'SPRING', '01', 'COMPLETED',   NULL, 81.00, 'B+', FALSE),
    ('S2025001', 'CSE101',  2026, 'SPRING', '01', 'COMPLETED',   NULL, 88.00, 'B+', FALSE),
    ('S2025002', 'CSE101',  2026, 'SPRING', '01', 'COMPLETED',   NULL, 72.00, 'C',  FALSE),
    ('S2025003', 'MATH101', 2026, 'SPRING', '01', 'COMPLETED',   NULL, 90.00, 'A',  FALSE),
    ('S2025004', 'SWE201',  2026, 'SPRING', '01', 'COMPLETED',   NULL, 83.00, 'B+', FALSE),
    ('S2025005', 'DS201',   2026, 'SPRING', '01', 'COMPLETED',   NULL, 78.00, 'C+', FALSE),
    ('S2025006', 'AI101',   2026, 'SPRING', '01', 'COMPLETED',   NULL, 64.00, 'D',  FALSE),
    ('S2024002', 'CSE201',  2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, TRUE),
    ('S2024001', 'MATH201', 2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, FALSE),
    ('S2024003', 'DS101',   2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, FALSE),
    ('S2025001', 'CSE101',  2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, TRUE),
    ('S2025002', 'AI101',   2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, FALSE),
    ('S2025003', 'MATH201', 2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, FALSE),
    ('S2025004', 'ENG101',  2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, FALSE),
    ('S2025005', 'BA101',   2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, FALSE),
    ('S2025006', 'DS101',   2026, 'SUMMER', '01', 'WAITLISTED',  1,    NULL,  NULL, FALSE),
    ('S2026001', 'DS101',   2026, 'SUMMER', '01', 'WAITLISTED',  2,    NULL,  NULL, FALSE),
    ('S2026002', 'DS101',   2026, 'SUMMER', '01', 'WAITLISTED',  3,    NULL,  NULL, FALSE),
    ('S2026003', 'BA101',   2026, 'SUMMER', '01', 'CANCELLED',   NULL, NULL,  NULL, FALSE),
    ('S2026004', 'ENG101',  2026, 'SUMMER', '01', 'ENROLLED',    NULL, NULL,  NULL, FALSE),
    ('S2026005', 'CSE101',  2026, 'SUMMER', '01', 'IN_PROGRESS', NULL, NULL,  NULL, FALSE)
) AS v(
    student_no,
    course_code,
    academic_year,
    term,
    section_number,
    enrollment_status,
    waitlist_position,
    score,
    letter_grade,
    is_retake
)
JOIN students st
    ON st.student_no = v.student_no
JOIN courses c
    ON c.course_code = v.course_code
JOIN semesters s
    ON s.academic_year = v.academic_year
   AND s.term = v.term
JOIN course_sections cs
    ON cs.course_id = c.course_id
   AND cs.semester_id = s.semester_id
   AND cs.section_number = v.section_number;

-- 각 테이블의 입력 건수를 한 화면에서 확인한다.
SELECT 'classrooms' AS table_name, COUNT(*) AS row_count FROM classrooms
UNION ALL SELECT 'course_prerequisites', COUNT(*) FROM course_prerequisites
UNION ALL SELECT 'course_sections', COUNT(*) FROM course_sections
UNION ALL SELECT 'courses', COUNT(*) FROM courses
UNION ALL SELECT 'departments', COUNT(*) FROM departments
UNION ALL SELECT 'enrollments', COUNT(*) FROM enrollments
UNION ALL SELECT 'professors', COUNT(*) FROM professors
UNION ALL SELECT 'section_instructors', COUNT(*) FROM section_instructors
UNION ALL SELECT 'section_schedules', COUNT(*) FROM section_schedules
UNION ALL SELECT 'semesters', COUNT(*) FROM semesters
UNION ALL SELECT 'student_majors', COUNT(*) FROM student_majors
UNION ALL SELECT 'students', COUNT(*) FROM students
ORDER BY table_name;

COMMIT;
