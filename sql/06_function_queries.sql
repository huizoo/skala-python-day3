-- ============================================================================
-- 학사관리시스템 함수 활용 조회
-- ============================================================================
-- Database : academic_management
-- Schema   : academic
-- 목적     : NULL 정제, 조건별 표시, 문자열 가공 및 날짜 계산 연습
-- 실행 전제: 02_insert_sample_data.sql과 03_update_student_contact.sql 실행 완료
-- 실행 정책: 데이터를 변경하지 않는 조회문만 포함
-- ============================================================================

SET search_path TO academic, public;

-- [문항 1] 연락처 양쪽의 불필요한 공백과 빈 문자열을 NULL로 정규화한 뒤 표시값을 채운다.
-- NULLIF는 정리된 빈 문자열을 NULL로 바꾸고, COALESCE는 최종 NULL을 안내 문구로 바꾼다.
SELECT
    student_no,
    name,
    COALESCE(NULLIF(TRIM(phone), ''), '연락처 미등록') AS contact
FROM students
WHERE phone IS NULL
   OR student_no IN ('S2026001', 'S2026003')
ORDER BY student_no ASC;

-- [문항 2] 입학 연도와 현재 학년·학적 상태를 사람이 읽기 쉬운 설명으로 변환한다.
SELECT
    student_no,
    name,
    EXTRACT(YEAR FROM admission_date)::INTEGER AS admission_year,
    CASE current_grade
        WHEN 1 THEN '1학년'
        WHEN 2 THEN '2학년'
        WHEN 3 THEN '3학년'
        WHEN 4 THEN '4학년'
        ELSE '학년 미정'
    END AS grade_label,
    CASE academic_status
        WHEN 'ENROLLED' THEN '재학'
        WHEN 'LEAVE' THEN '휴학'
        WHEN 'GRADUATED' THEN '졸업'
        WHEN 'EXPELLED' THEN '제적'
        ELSE '상태 미정'
    END AS status_label
FROM students
ORDER BY admission_date ASC, student_no ASC
LIMIT 10;

-- [문항 3] 교수 식별자와 이메일을 같은 표기 규칙으로 정리하고 이메일 아이디를 분리한다.
SELECT
    professor_no,
    UPPER(professor_no) AS normalized_no,
    LOWER(email) AS normalized_email,
    SUBSTRING(email FROM 1 FOR POSITION('@' IN email) - 1) AS email_id
FROM professors
ORDER BY professor_no ASC
LIMIT 5;

-- [문항 4] 교수명 길이, 숫자형 연락처, 이름과 직급을 결합한 표시 문구를 만든다.
SELECT
    professor_no,
    LENGTH(name) AS name_length,
    REPLACE(phone, '-', '') AS phone_digits,
    CONCAT(name, ' / ', professor_rank) AS professor_label
FROM professors
WHERE phone IS NOT NULL
ORDER BY professor_no ASC
LIMIT 5;

-- [문항 5] 2026년 학기의 시작 월, 수업 일수와 시작일 한 달 뒤 날짜를 계산한다.
SELECT
    academic_year,
    term,
    TO_CHAR(class_start_date, 'YYYY-MM-DD') AS start_date,
    class_end_date - class_start_date + 1 AS class_days,
    DATE_TRUNC('month', class_start_date)::DATE AS start_month,
    (class_start_date + INTERVAL '1 month')::DATE AS one_month_after_start
FROM semesters
WHERE academic_year = 2026
ORDER BY class_start_date ASC;

-- [문항 6] 조회 시점과 현재 학기의 날짜 범위를 비교해 수업 진행 상태를 계산한다.
SELECT
    academic_year,
    term,
    CURRENT_DATE AS checked_on,
    TO_CHAR(CURRENT_TIMESTAMP, 'YYYY-MM-DD HH24:MI:SS TZ') AS checked_at,
    CASE
        WHEN CURRENT_DATE < class_start_date THEN '수업 시작 전'
        WHEN CURRENT_DATE > class_end_date THEN '수업 종료'
        ELSE '수업 진행 중'
    END AS calculated_status
FROM semesters
WHERE is_current = TRUE;
