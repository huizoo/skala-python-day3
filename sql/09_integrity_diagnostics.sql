-- ============================================================================
-- 심화 무결성 진단 기준선 확인
-- ============================================================================
-- Database : academic_management
-- Schema   : academic
-- 목적     : 심화 규칙 설치 후 기존 데이터의 위반 후보와 경고 건수 확인
-- 실행 전제: 08_advanced_integrity_rules.sql 실행 완료
-- 실행 정책: 데이터를 변경하지 않는 조회문만 포함
-- ============================================================================

SET search_path TO academic, public;

-- [진단 1] 일곱 가지 진단 항목의 현재 위반·경고 건수를 한 화면에 요약한다.
SELECT diagnostic_name, issue_count
FROM (
    SELECT
        1 AS display_order,
        'invalid_instructor_total' AS diagnostic_name,
        COUNT(*) AS issue_count
    FROM v_section_instructor_totals
    WHERE is_valid = FALSE

    UNION ALL

    SELECT
        2,
        'over_capacity_section',
        COUNT(*)
    FROM v_section_capacity_status
    WHERE is_over_capacity = TRUE

    UNION ALL

    SELECT
        3,
        'primary_major_mismatch',
        COUNT(*)
    FROM v_primary_major_mismatches

    UNION ALL

    SELECT
        4,
        'prerequisite_violation',
        COUNT(*)
    FROM v_enrollment_prerequisite_violations

    UNION ALL

    SELECT
        5,
        'student_schedule_conflict',
        COUNT(*)
    FROM v_student_schedule_conflicts

    UNION ALL

    SELECT
        6,
        'professor_schedule_conflict',
        COUNT(*)
    FROM v_professor_schedule_conflicts

    UNION ALL

    SELECT
        7,
        'room_capacity_violation',
        COUNT(*)
    FROM v_section_room_capacity_violations
) diagnostics
ORDER BY display_order;

-- [진단 2] 선수과목을 요구 점수로 먼저 이수하지 못한 수강 기록을 확인한다.
-- 샘플 데이터는 이 진단 학습을 위해 일부 미이수 사례를 의도적으로 포함한다.
SELECT
    enrollment_id,
    student_no,
    course_code,
    missing_prerequisite_code,
    minimum_score
FROM v_enrollment_prerequisite_violations
ORDER BY student_no ASC, course_code ASC, missing_prerequisite_code ASC;

-- [진단 3] 분반 정원보다 작은 강의실이 배정된 사례를 확인한다.
SELECT
    course_code,
    academic_year,
    term,
    section_number,
    section_capacity,
    building_name,
    room_number,
    room_capacity
FROM v_section_room_capacity_violations
ORDER BY academic_year ASC, term ASC, course_code ASC;
