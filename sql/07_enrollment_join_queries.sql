-- ============================================================================
-- 학사관리시스템 수강신청 JOIN 조회
-- ============================================================================
-- Database : academic_management
-- Schema   : academic
-- 목적     : 학생·수강신청·분반·과목·학기·교수·시간표의 관계 조회
-- 실행 전제: 02_insert_sample_data.sql과 03_update_student_contact.sql 실행 완료
-- 실행 정책: 데이터를 변경하지 않는 조회문만 포함
-- ============================================================================

SET search_path TO academic, public;

-- [문항 1] 현재 학기의 수강신청 현황을 학생·과목·대표 담당교수와 함께 조회한다.
-- PRIMARY 담당교수만 JOIN해 공동 강의 분반도 수강신청 한 건당 한 행으로 유지한다.
SELECT
    st.student_no,
    st.name AS student_name,
    c.course_code,
    c.credits,
    p.name AS primary_professor,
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
JOIN section_instructors si
    ON si.section_id = cs.section_id
   AND si.instructor_role = 'PRIMARY'
JOIN professors p
    ON p.professor_id = si.professor_id
WHERE s.is_current = TRUE
ORDER BY c.course_code ASC, st.student_no ASC;

-- [문항 2] 완료되거나 낙제한 과거 수강 내역을 성적표 형태로 조회한다.
SELECT
    st.student_no,
    st.name AS student_name,
    c.course_code,
    c.course_name,
    e.score,
    e.letter_grade,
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
WHERE e.enrollment_status IN ('COMPLETED', 'FAILED')
ORDER BY st.student_no ASC, s.academic_year ASC, s.term ASC, c.course_code ASC;

-- [문항 3] 두 학생의 현재 학기 시간표를 조회하고 온라인 수업도 누락 없이 표시한다.
-- 시간표와 강의실은 온라인 분반에 없을 수 있으므로 LEFT JOIN으로 연결한다.
SELECT
    st.student_no,
    c.course_code,
    p.name AS professor_name,
    ss.day_of_week,
    ss.start_time,
    ss.end_time,
    COALESCE(cr.building_name || ' ' || cr.room_number, '온라인') AS class_place
FROM students st
JOIN enrollments e
    ON e.student_id = st.student_id
JOIN course_sections cs
    ON cs.section_id = e.section_id
JOIN courses c
    ON c.course_id = cs.course_id
JOIN semesters s
    ON s.semester_id = cs.semester_id
JOIN section_instructors si
    ON si.section_id = cs.section_id
   AND si.instructor_role = 'PRIMARY'
JOIN professors p
    ON p.professor_id = si.professor_id
LEFT JOIN section_schedules ss
    ON ss.section_id = cs.section_id
LEFT JOIN classrooms cr
    ON cr.classroom_id = ss.classroom_id
WHERE s.is_current = TRUE
  AND st.student_no IN ('S2024001', 'S2025002')
ORDER BY st.student_no ASC, ss.day_of_week ASC, ss.start_time ASC;

-- [문항 4] 현재 학기의 대기 학생을 과목 정원과 대기 순번 순으로 조회한다.
SELECT
    c.course_code,
    cs.capacity,
    e.waitlist_position,
    st.student_no,
    st.name AS student_name
FROM enrollments e
JOIN students st
    ON st.student_id = e.student_id
JOIN course_sections cs
    ON cs.section_id = e.section_id
JOIN courses c
    ON c.course_id = cs.course_id
JOIN semesters s
    ON s.semester_id = cs.semester_id
WHERE s.is_current = TRUE
  AND e.enrollment_status = 'WAITLISTED'
ORDER BY c.course_code ASC, e.waitlist_position ASC;

-- [문항 5] 현재 학기에 수강신청 이력이 전혀 없는 학생을 찾는다.
-- 현재 학기 수강 학생을 먼저 한 명당 한 행으로 만든 뒤 LEFT JOIN의 미일치 행만 선택한다.
WITH current_enrolled_students AS (
    SELECT DISTINCT
        e.student_id
    FROM enrollments e
    JOIN course_sections cs
        ON cs.section_id = e.section_id
    JOIN semesters s
        ON s.semester_id = cs.semester_id
    WHERE s.is_current = TRUE
)
SELECT
    st.student_no,
    st.name,
    st.academic_status
FROM students st
LEFT JOIN current_enrolled_students ces
    ON ces.student_id = st.student_id
WHERE ces.student_id IS NULL
ORDER BY st.student_no ASC;
