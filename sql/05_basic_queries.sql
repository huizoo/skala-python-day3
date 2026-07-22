-- ============================================================================
-- 학사관리시스템 기본 조회
-- ============================================================================
-- Database : academic_management
-- Schema   : academic
-- 목적     : SELECT, WHERE, 논리 조건, 패턴 검색, NULL 비교 및 정렬 연습
-- 실행 전제: 02_insert_sample_data.sql과 03_update_student_contact.sql 실행 완료
-- 실행 정책: 데이터를 변경하지 않는 조회문만 포함
-- ============================================================================

SET search_path TO academic, public;

-- [문항 1] 전체 교과목의 기본 정보를 과목 유형과 과목코드 순으로 조회한다.
SELECT
    course_code,
    course_name,
    credits,
    course_type,
    is_active
FROM courses
ORDER BY course_type ASC, course_code ASC;

-- [문항 2] 운영 중인 3~4학점 전공 과목 가운데 앞선 10개를 조회한다.
-- IN은 두 전공 과목 유형을 묶고, BETWEEN은 학점 범위를 양 끝값까지 포함한다.
SELECT
    course_code,
    course_name,
    credits,
    course_type
FROM courses
WHERE is_active = TRUE
  AND course_type IN ('MAJOR_REQUIRED', 'MAJOR_ELECTIVE')
  AND credits BETWEEN 3 AND 4
ORDER BY credits DESC, course_code ASC
LIMIT 10;

-- [문항 3] 공학관에 있는 학과 또는 학과명에 '데이터'가 포함된 학과를 찾는다.
-- '공학관%'은 접두사 검색이고, '%데이터%'는 문자열 중간까지 허용하는 포함 검색이다.
SELECT
    department_code,
    department_name,
    office_location
FROM departments
WHERE office_location LIKE '공학관%'
   OR department_name LIKE '%데이터%'
ORDER BY department_code ASC;

-- [문항 4] 연락처가 누락된 학생을 찾고 지도교수 배정 여부도 함께 확인한다.
-- NULL은 등호로 비교할 수 없으므로 IS NULL과 IS NOT NULL을 사용한다.
SELECT
    student_no,
    name,
    phone,
    advisor_professor_id IS NOT NULL AS has_advisor
FROM students
WHERE phone IS NULL
ORDER BY student_no ASC;

-- [문항 5] 현재 데이터에 실제로 존재하는 학년·학적 상태 조합만 중복 없이 조회한다.
SELECT DISTINCT
    current_grade,
    academic_status
FROM students
ORDER BY current_grade ASC, academic_status ASC;
