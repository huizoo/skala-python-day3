-- ============================================================================
-- 취소 수강 기록 DELETE 및 복구 실습
-- ============================================================================
-- Database   : academic_management
-- Schema     : academic
-- 목적       : 삭제 대상을 복합 조건으로 한정하고 SAVEPOINT로 삭제를 복구
-- 실행 전제  : 02_insert_sample_data.sql이 한 번 정상 실행된 상태
-- 보존 정책  : 취소 이력은 이후 조회 실습에도 사용하므로 삭제 결과 확인 후 되돌린다.
-- ============================================================================

BEGIN;

SET search_path TO academic, public;

-- 학번·과목·학기·분반·상태를 모두 확인해 삭제할 수강 기록 한 건을 식별한다.
SELECT
    e.enrollment_id,
    st.student_no,
    c.course_code,
    s.academic_year,
    s.term,
    cs.section_number,
    e.enrollment_status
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
  AND cs.section_number = '01'
  AND e.enrollment_status = 'CANCELLED';

SAVEPOINT before_delete;

-- SELECT에서 확인한 모든 업무 식별 조건을 그대로 사용해 한 건만 삭제한다.
DELETE FROM enrollments e
USING students st, course_sections cs, courses c, semesters s
WHERE st.student_id = e.student_id
  AND cs.section_id = e.section_id
  AND c.course_id = cs.course_id
  AND s.semester_id = cs.semester_id
  AND st.student_no = 'S2026003'
  AND c.course_code = 'BA101'
  AND s.academic_year = 2026
  AND s.term = 'SUMMER'
  AND cs.section_number = '01'
  AND e.enrollment_status = 'CANCELLED'
RETURNING
    e.enrollment_id,
    e.enrollment_status;

-- DELETE 실행 결과는 확인하되 취소 이력은 원래 상태로 복구한다.
ROLLBACK TO SAVEPOINT before_delete;

-- 복구 후 동일한 수강 기록이 다시 한 건 존재하는지 확인한다.
SELECT COUNT(*) AS restored_row_count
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
  AND cs.section_number = '01'
  AND e.enrollment_status = 'CANCELLED';

COMMIT;
