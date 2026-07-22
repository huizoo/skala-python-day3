-- ============================================================================
-- 학사관리시스템 최종 데이터베이스 검증
-- ============================================================================
-- Database : academic_management
-- Schema   : academic
-- 목적     : 구조·데이터·심화 규칙의 실제 상태를 예상값과 한 화면에서 대조
-- 실행 전제: 01~10번 SQL 가운데 실행용 파일을 순서대로 완료한 상태
-- 실행 정책: 시스템 카탈로그와 저장 데이터를 조회하며 어떤 값도 변경하지 않음
-- ============================================================================

SET search_path TO academic, public;

WITH validation_checks AS (
    SELECT
        1 AS check_order,
        'base_table_count' AS check_name,
        12::BIGINT AS expected_value,
        (
            SELECT COUNT(*)
            FROM pg_tables
            WHERE schemaname = 'academic'
        ) AS actual_value

    UNION ALL

    SELECT
        2,
        'sample_data_total',
        184,
        (
            SELECT SUM(row_count)
            FROM (
                SELECT COUNT(*) AS row_count FROM classrooms
                UNION ALL SELECT COUNT(*) FROM course_prerequisites
                UNION ALL SELECT COUNT(*) FROM course_sections
                UNION ALL SELECT COUNT(*) FROM courses
                UNION ALL SELECT COUNT(*) FROM departments
                UNION ALL SELECT COUNT(*) FROM enrollments
                UNION ALL SELECT COUNT(*) FROM professors
                UNION ALL SELECT COUNT(*) FROM section_instructors
                UNION ALL SELECT COUNT(*) FROM section_schedules
                UNION ALL SELECT COUNT(*) FROM semesters
                UNION ALL SELECT COUNT(*) FROM student_majors
                UNION ALL SELECT COUNT(*) FROM students
            ) table_counts
        )

    UNION ALL

    SELECT
        3,
        'primary_key_count',
        12,
        COUNT(*) FILTER (WHERE constraint_type = 'p')
    FROM (
        SELECT con.contype AS constraint_type
        FROM pg_constraint con
        JOIN pg_class c
            ON c.oid = con.conrelid
        JOIN pg_namespace n
            ON n.oid = c.relnamespace
        WHERE n.nspname = 'academic'
    ) constraints

    UNION ALL

    SELECT
        4,
        'foreign_key_count',
        17,
        COUNT(*) FILTER (WHERE constraint_type = 'f')
    FROM (
        SELECT con.contype AS constraint_type
        FROM pg_constraint con
        JOIN pg_class c
            ON c.oid = con.conrelid
        JOIN pg_namespace n
            ON n.oid = c.relnamespace
        WHERE n.nspname = 'academic'
    ) constraints

    UNION ALL

    SELECT
        5,
        'unique_constraint_count',
        14,
        COUNT(*) FILTER (WHERE constraint_type = 'u')
    FROM (
        SELECT con.contype AS constraint_type
        FROM pg_constraint con
        JOIN pg_class c
            ON c.oid = con.conrelid
        JOIN pg_namespace n
            ON n.oid = c.relnamespace
        WHERE n.nspname = 'academic'
    ) constraints

    UNION ALL

    SELECT
        6,
        'check_constraint_count',
        29,
        COUNT(*) FILTER (WHERE constraint_type = 'c')
    FROM (
        SELECT con.contype AS constraint_type
        FROM pg_constraint con
        JOIN pg_class c
            ON c.oid = con.conrelid
        JOIN pg_namespace n
            ON n.oid = c.relnamespace
        WHERE n.nspname = 'academic'
    ) constraints

    UNION ALL

    SELECT
        7,
        'explicit_index_count',
        15,
        COUNT(*)
    FROM pg_indexes
    WHERE schemaname = 'academic'
      AND (
          indexname LIKE 'idx_%'
          OR indexdef LIKE '% WHERE %'
      )

    UNION ALL

    SELECT
        8,
        'blocking_trigger_count',
        4,
        COUNT(*)
    FROM pg_trigger t
    JOIN pg_class c
        ON c.oid = t.tgrelid
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    WHERE n.nspname = 'academic'
      AND NOT t.tgisinternal

    UNION ALL

    SELECT
        9,
        'diagnostic_view_count',
        7,
        COUNT(*)
    FROM pg_views
    WHERE schemaname = 'academic'

    UNION ALL

    SELECT
        10,
        'updated_student_contact',
        1,
        COUNT(*)
    FROM students
    WHERE student_no = 'S2026003'
      AND phone = '010-2000-0013'

    UNION ALL

    SELECT
        11,
        'restored_cancelled_enrollment',
        1,
        COUNT(*)
    FROM enrollments e
    JOIN students st
        ON st.student_id = e.student_id
    JOIN course_sections cs
        ON cs.section_id = e.section_id
    JOIN courses c
        ON c.course_id = cs.course_id
    JOIN semesters s
        ON s.semester_id = cs.semester_id
    WHERE st.student_no = 'S2026003'
      AND c.course_code = 'BA101'
      AND s.academic_year = 2026
      AND s.term = 'SUMMER'
      AND e.enrollment_status = 'CANCELLED'

    UNION ALL

    SELECT
        12,
        'invalid_instructor_total',
        0,
        COUNT(*)
    FROM v_section_instructor_totals
    WHERE is_valid = FALSE

    UNION ALL

    SELECT
        13,
        'over_capacity_section',
        0,
        COUNT(*)
    FROM v_section_capacity_status
    WHERE is_over_capacity = TRUE

    UNION ALL

    SELECT
        14,
        'primary_major_mismatch',
        0,
        COUNT(*)
    FROM v_primary_major_mismatches

    UNION ALL

    SELECT
        15,
        'prerequisite_violation',
        7,
        COUNT(*)
    FROM v_enrollment_prerequisite_violations

    UNION ALL

    SELECT
        16,
        'student_schedule_conflict',
        0,
        COUNT(*)
    FROM v_student_schedule_conflicts

    UNION ALL

    SELECT
        17,
        'professor_schedule_conflict',
        0,
        COUNT(*)
    FROM v_professor_schedule_conflicts

    UNION ALL

    SELECT
        18,
        'room_capacity_violation',
        1,
        COUNT(*)
    FROM v_section_room_capacity_violations
)
SELECT
    check_order,
    check_name,
    expected_value,
    actual_value,
    CASE
        WHEN actual_value = expected_value THEN 'PASS'
        ELSE 'FAIL'
    END AS result
FROM validation_checks
ORDER BY check_order;
