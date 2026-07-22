-- ============================================================================
-- 학사관리시스템 심화 무결성 규칙
-- ============================================================================
-- Database : academic_management
-- Schema   : academic
-- 목적     : 여러 테이블이나 행을 함께 확인해야 하는 업무 규칙 보완
-- 실행 전제: 01_create_academic_schema.sql과 02_insert_sample_data.sql 실행 완료
-- 실행 정책: 구조적으로 확정 가능한 오류는 트리거로 차단하고,
--            예외 판단이 필요한 상태는 진단 뷰로 조회
-- ============================================================================

BEGIN;

SET search_path TO academic, public;

-- [자동 차단 1] 학과장은 자신이 소속된 학과에서만 지정할 수 있다.
CREATE OR REPLACE FUNCTION fn_validate_department_head()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path TO academic, public
AS $$
DECLARE
    professor_department_id BIGINT;
BEGIN
    IF NEW.head_professor_id IS NULL THEN
        RETURN NEW;
    END IF;

    SELECT p.department_id
    INTO professor_department_id
    FROM professors p
    WHERE p.professor_id = NEW.head_professor_id;

    IF professor_department_id IS DISTINCT FROM NEW.department_id THEN
        RAISE EXCEPTION
            '학과장 교수 ID %는 학과 ID % 소속이 아닙니다.',
            NEW.head_professor_id,
            NEW.department_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_departments_validate_head ON departments;

CREATE TRIGGER trg_departments_validate_head
BEFORE INSERT OR UPDATE OF department_id, head_professor_id
ON departments
FOR EACH ROW
EXECUTE FUNCTION fn_validate_department_head();

-- [자동 차단 2] 새 선수과목 관계에서 시작해 원래 과목으로 돌아오면 간접 순환이다.
CREATE OR REPLACE FUNCTION fn_prevent_prerequisite_cycle()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path TO academic, public
AS $$
DECLARE
    previous_course_id BIGINT;
    previous_prerequisite_id BIGINT;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        previous_course_id := OLD.course_id;
        previous_prerequisite_id := OLD.prerequisite_course_id;
    END IF;

    IF EXISTS (
        WITH RECURSIVE prerequisite_path(course_id) AS (
            SELECT NEW.prerequisite_course_id

            UNION

            SELECT cp.prerequisite_course_id
            FROM course_prerequisites cp
            JOIN prerequisite_path path
                ON path.course_id = cp.course_id
            WHERE NOT (
                cp.course_id IS NOT DISTINCT FROM previous_course_id
                AND cp.prerequisite_course_id IS NOT DISTINCT FROM previous_prerequisite_id
            )
        )
        SELECT 1
        FROM prerequisite_path
        WHERE course_id = NEW.course_id
    ) THEN
        RAISE EXCEPTION
            '과목 ID %와 선수과목 ID %의 관계가 선수과목 순환을 만듭니다.',
            NEW.course_id,
            NEW.prerequisite_course_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_course_prerequisites_prevent_cycle
ON course_prerequisites;

CREATE TRIGGER trg_course_prerequisites_prevent_cycle
BEFORE INSERT OR UPDATE OF course_id, prerequisite_course_id
ON course_prerequisites
FOR EACH ROW
EXECUTE FUNCTION fn_prevent_prerequisite_cycle();

-- [자동 차단 3] 같은 학기·강의실·요일에서 시간이 겹치는 배정을 차단한다.
-- 종료 시각과 다른 수업의 시작 시각이 같은 인접 수업은 겹침으로 보지 않는다.
-- 강의실 단위 트랜잭션 잠금은 동시에 입력되는 충돌 일정도 순서대로 검사하게 한다.
CREATE OR REPLACE FUNCTION fn_prevent_classroom_schedule_overlap()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path TO academic, public
AS $$
DECLARE
    target_semester_id BIGINT;
    conflicting_schedule_id BIGINT;
BEGIN
    SELECT cs.semester_id
    INTO target_semester_id
    FROM course_sections cs
    WHERE cs.section_id = NEW.section_id;

    IF target_semester_id IS NULL THEN
        RETURN NEW;
    END IF;

    PERFORM pg_advisory_xact_lock(NEW.classroom_id);

    SELECT ss.schedule_id
    INTO conflicting_schedule_id
    FROM section_schedules ss
    JOIN course_sections cs
        ON cs.section_id = ss.section_id
    WHERE cs.semester_id = target_semester_id
      AND ss.classroom_id = NEW.classroom_id
      AND ss.day_of_week = NEW.day_of_week
      AND ss.start_time < NEW.end_time
      AND NEW.start_time < ss.end_time
      AND ss.schedule_id IS DISTINCT FROM NEW.schedule_id
    LIMIT 1;

    IF conflicting_schedule_id IS NOT NULL THEN
        RAISE EXCEPTION
            '같은 학기·강의실·요일에 겹치는 시간표가 있습니다. 기존 시간표 ID: %',
            conflicting_schedule_id
            USING ERRCODE = '23P01';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_section_schedules_prevent_classroom_overlap
ON section_schedules;

CREATE TRIGGER trg_section_schedules_prevent_classroom_overlap
BEFORE INSERT OR UPDATE OF section_id, classroom_id, day_of_week, start_time, end_time
ON section_schedules
FOR EACH ROW
EXECUTE FUNCTION fn_prevent_classroom_schedule_overlap();

-- [자동 차단 4] 담당교수가 변경된 분반은 트랜잭션 종료 시 담당 비율 합계가 100이어야 한다.
-- 지연 제약 트리거는 팀티칭 담당자를 여러 문장으로 변경하는 동안의 임시 합계를 허용한다.
CREATE OR REPLACE FUNCTION fn_assert_section_responsibility_total(
    target_section_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
SET search_path TO academic, public
AS $$
DECLARE
    total_rate NUMERIC(7, 2);
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM course_sections cs
        WHERE cs.section_id = target_section_id
    ) THEN
        RETURN;
    END IF;

    SELECT COALESCE(SUM(si.responsibility_rate), 0)
    INTO total_rate
    FROM section_instructors si
    WHERE si.section_id = target_section_id;

    IF total_rate <> 100.00 THEN
        RAISE EXCEPTION
            '분반 ID %의 교수 담당 비율 합계는 100이어야 합니다. 현재 합계: %',
            target_section_id,
            total_rate
            USING ERRCODE = '23514';
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION fn_validate_section_responsibility_total()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path TO academic, public
AS $$
BEGIN
    IF TG_OP = 'UPDATE'
       AND OLD.section_id IS DISTINCT FROM NEW.section_id THEN
        PERFORM fn_assert_section_responsibility_total(OLD.section_id);
    END IF;

    IF TG_OP = 'DELETE' THEN
        PERFORM fn_assert_section_responsibility_total(OLD.section_id);
    ELSE
        PERFORM fn_assert_section_responsibility_total(NEW.section_id);
    END IF;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS ctrg_section_instructors_total
ON section_instructors;

CREATE CONSTRAINT TRIGGER ctrg_section_instructors_total
AFTER INSERT OR UPDATE OR DELETE
ON section_instructors
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION fn_validate_section_responsibility_total();

-- 모든 분반의 담당교수 수와 담당 비율 합계를 보여준다.
-- 담당교수가 없는 새 분반도 표시되므로 지연 제약 트리거가 실행되지 않은 누락을 찾을 수 있다.
CREATE OR REPLACE VIEW v_section_instructor_totals AS
SELECT
    cs.section_id,
    c.course_code,
    s.academic_year,
    s.term,
    cs.section_number,
    COUNT(si.professor_id) AS instructor_count,
    COALESCE(SUM(si.responsibility_rate), 0) AS total_responsibility_rate,
    COALESCE(SUM(si.responsibility_rate), 0) = 100.00 AS is_valid
FROM course_sections cs
JOIN courses c
    ON c.course_id = cs.course_id
JOIN semesters s
    ON s.semester_id = cs.semester_id
LEFT JOIN section_instructors si
    ON si.section_id = cs.section_id
GROUP BY
    cs.section_id,
    c.course_code,
    s.academic_year,
    s.term,
    cs.section_number;

-- [진단 1] 분반 정원과 현재 좌석 사용·대기 인원을 한 행으로 비교한다.
CREATE OR REPLACE VIEW v_section_capacity_status AS
SELECT
    cs.section_id,
    c.course_code,
    s.academic_year,
    s.term,
    cs.section_number,
    cs.capacity,
    COUNT(e.enrollment_id) FILTER (
        WHERE e.enrollment_status IN ('ENROLLED', 'IN_PROGRESS')
    ) AS occupied_seats,
    COUNT(e.enrollment_id) FILTER (
        WHERE e.enrollment_status = 'WAITLISTED'
    ) AS waitlisted_students,
    COUNT(e.enrollment_id) FILTER (
        WHERE e.enrollment_status IN ('ENROLLED', 'IN_PROGRESS')
    ) > cs.capacity AS is_over_capacity
FROM course_sections cs
JOIN courses c
    ON c.course_id = cs.course_id
JOIN semesters s
    ON s.semester_id = cs.semester_id
LEFT JOIN enrollments e
    ON e.section_id = cs.section_id
GROUP BY
    cs.section_id,
    c.course_code,
    s.academic_year,
    s.term,
    cs.section_number,
    cs.capacity;

-- [진단 2] 현재 주전공 요약값과 활성 주전공 이력이 없거나 서로 다른 학생을 찾는다.
CREATE OR REPLACE VIEW v_primary_major_mismatches AS
SELECT
    st.student_id,
    st.student_no,
    current_department.department_code AS student_primary_department,
    history_department.department_code AS active_primary_major
FROM students st
JOIN departments current_department
    ON current_department.department_id = st.primary_department_id
LEFT JOIN student_majors sm
    ON sm.student_id = st.student_id
   AND sm.major_type = 'PRIMARY'
   AND sm.end_date IS NULL
LEFT JOIN departments history_department
    ON history_department.department_id = sm.department_id
WHERE sm.student_major_id IS NULL
   OR sm.department_id <> st.primary_department_id;

-- [진단 3] 신청 과목 시작 전에 요구 점수로 선수과목을 이수하지 못한 수강 기록을 찾는다.
-- 대기·취소 기록은 실제 수강 확정 상태가 아니므로 진단 대상에서 제외한다.
CREATE OR REPLACE VIEW v_enrollment_prerequisite_violations AS
SELECT
    e.enrollment_id,
    st.student_no,
    c.course_code,
    prerequisite.course_code AS missing_prerequisite_code,
    cp.minimum_score
FROM enrollments e
JOIN students st
    ON st.student_id = e.student_id
JOIN course_sections cs
    ON cs.section_id = e.section_id
JOIN courses c
    ON c.course_id = cs.course_id
JOIN semesters s
    ON s.semester_id = cs.semester_id
JOIN course_prerequisites cp
    ON cp.course_id = c.course_id
JOIN courses prerequisite
    ON prerequisite.course_id = cp.prerequisite_course_id
WHERE e.enrollment_status IN ('ENROLLED', 'IN_PROGRESS', 'COMPLETED', 'FAILED')
  AND NOT EXISTS (
      SELECT 1
      FROM enrollments passed
      JOIN course_sections passed_section
          ON passed_section.section_id = passed.section_id
      JOIN semesters passed_semester
          ON passed_semester.semester_id = passed_section.semester_id
      WHERE passed.student_id = e.student_id
        AND passed_section.course_id = cp.prerequisite_course_id
        AND passed.enrollment_status = 'COMPLETED'
        AND passed.score >= cp.minimum_score
        AND passed_semester.class_end_date < s.class_start_date
  );

-- [진단 4] 같은 학기 학생 시간표에서 서로 다른 분반의 시간이 겹치는 경우를 찾는다.
CREATE OR REPLACE VIEW v_student_schedule_conflicts AS
WITH student_schedule_slots AS (
    SELECT
        st.student_id,
        st.student_no,
        cs.semester_id,
        cs.section_id,
        c.course_code,
        ss.schedule_id,
        ss.day_of_week,
        ss.start_time,
        ss.end_time
    FROM enrollments e
    JOIN students st
        ON st.student_id = e.student_id
    JOIN course_sections cs
        ON cs.section_id = e.section_id
    JOIN courses c
        ON c.course_id = cs.course_id
    JOIN section_schedules ss
        ON ss.section_id = cs.section_id
    WHERE e.enrollment_status IN ('ENROLLED', 'IN_PROGRESS')
)
SELECT
    first_slot.student_no,
    first_slot.semester_id,
    first_slot.course_code AS first_course_code,
    second_slot.course_code AS second_course_code,
    first_slot.day_of_week,
    first_slot.start_time AS first_start_time,
    first_slot.end_time AS first_end_time,
    second_slot.start_time AS second_start_time,
    second_slot.end_time AS second_end_time
FROM student_schedule_slots first_slot
JOIN student_schedule_slots second_slot
    ON second_slot.student_id = first_slot.student_id
   AND second_slot.semester_id = first_slot.semester_id
   AND second_slot.section_id <> first_slot.section_id
   AND second_slot.day_of_week = first_slot.day_of_week
   AND first_slot.start_time < second_slot.end_time
   AND second_slot.start_time < first_slot.end_time
   AND first_slot.schedule_id < second_slot.schedule_id;

-- [진단 5] 같은 학기 교수 시간표에서 서로 다른 분반의 시간이 겹치는 경우를 찾는다.
CREATE OR REPLACE VIEW v_professor_schedule_conflicts AS
WITH professor_schedule_slots AS (
    SELECT
        p.professor_id,
        p.professor_no,
        cs.semester_id,
        cs.section_id,
        c.course_code,
        ss.schedule_id,
        ss.day_of_week,
        ss.start_time,
        ss.end_time
    FROM section_instructors si
    JOIN professors p
        ON p.professor_id = si.professor_id
    JOIN course_sections cs
        ON cs.section_id = si.section_id
    JOIN courses c
        ON c.course_id = cs.course_id
    JOIN section_schedules ss
        ON ss.section_id = cs.section_id
)
SELECT
    first_slot.professor_no,
    first_slot.semester_id,
    first_slot.course_code AS first_course_code,
    second_slot.course_code AS second_course_code,
    first_slot.day_of_week,
    first_slot.start_time AS first_start_time,
    first_slot.end_time AS first_end_time,
    second_slot.start_time AS second_start_time,
    second_slot.end_time AS second_end_time
FROM professor_schedule_slots first_slot
JOIN professor_schedule_slots second_slot
    ON second_slot.professor_id = first_slot.professor_id
   AND second_slot.semester_id = first_slot.semester_id
   AND second_slot.section_id <> first_slot.section_id
   AND second_slot.day_of_week = first_slot.day_of_week
   AND first_slot.start_time < second_slot.end_time
   AND second_slot.start_time < first_slot.end_time
   AND first_slot.schedule_id < second_slot.schedule_id;

-- [진단 6] 분반 정원이 배정 강의실 수용 인원보다 큰 경우를 찾는다.
CREATE OR REPLACE VIEW v_section_room_capacity_violations AS
SELECT DISTINCT
    cs.section_id,
    c.course_code,
    s.academic_year,
    s.term,
    cs.section_number,
    cs.capacity AS section_capacity,
    cr.building_name,
    cr.room_number,
    cr.capacity AS room_capacity
FROM section_schedules ss
JOIN course_sections cs
    ON cs.section_id = ss.section_id
JOIN courses c
    ON c.course_id = cs.course_id
JOIN semesters s
    ON s.semester_id = cs.semester_id
JOIN classrooms cr
    ON cr.classroom_id = ss.classroom_id
WHERE cs.capacity > cr.capacity;

-- 기존 데이터도 담당교수 누락이나 비율 오류가 없는지 설치 트랜잭션 안에서 확인한다.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM v_section_instructor_totals
        WHERE is_valid = FALSE
    ) THEN
        RAISE EXCEPTION
            '기존 분반 중 담당교수 비율 합계가 100이 아닌 행이 있습니다.'
            USING ERRCODE = '23514';
    END IF;
END;
$$;

-- 설치된 자동 차단 트리거와 진단 뷰의 개수를 확인한다.
SELECT 'blocking_triggers' AS object_type, COUNT(*) AS object_count
FROM pg_trigger t
JOIN pg_class c
    ON c.oid = t.tgrelid
JOIN pg_namespace n
    ON n.oid = c.relnamespace
WHERE n.nspname = 'academic'
  AND NOT t.tgisinternal
  AND t.tgname IN (
      'trg_departments_validate_head',
      'trg_course_prerequisites_prevent_cycle',
      'trg_section_schedules_prevent_classroom_overlap',
      'ctrg_section_instructors_total'
  )

UNION ALL

SELECT 'diagnostic_views', COUNT(*)
FROM pg_views
WHERE schemaname = 'academic'
  AND viewname IN (
      'v_section_instructor_totals',
      'v_section_capacity_status',
      'v_primary_major_mismatches',
      'v_enrollment_prerequisite_violations',
      'v_student_schedule_conflicts',
      'v_professor_schedule_conflicts',
      'v_section_room_capacity_violations'
  )
ORDER BY object_type;

COMMIT;
