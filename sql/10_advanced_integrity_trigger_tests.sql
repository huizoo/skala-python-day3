-- ============================================================================
-- 심화 무결성 자동 차단 트리거 테스트
-- ============================================================================
-- Database : academic_management
-- Schema   : academic
-- 목적     : 자동 차단 규칙 4개의 정상·위반 사례 검증
-- 실행 전제: 08_advanced_integrity_rules.sql 실행 완료
-- 실행 정책: 테스트 결과를 조회한 뒤 전체 ROLLBACK하여 운영 데이터를 보존
-- ============================================================================

BEGIN;

SET search_path TO academic, public;

-- 임시 결과표는 현재 세션과 테스트 트랜잭션 안에서만 사용한다.
CREATE TEMP TABLE integrity_test_results (
    test_order SMALLINT    NOT NULL,
    rule_name  VARCHAR(50) NOT NULL,
    case_type  VARCHAR(20) NOT NULL,
    result     VARCHAR(10) NOT NULL
) ON COMMIT DROP;

DO $$
DECLARE
    affected_rows INTEGER;
    violation_blocked BOOLEAN;
BEGIN
    -- [규칙 1 정상] CSE 학과의 기존 학과장을 같은 값으로 다시 지정해 소속 검사를 통과시킨다.
    UPDATE departments
    SET head_professor_id = head_professor_id
    WHERE department_code = 'CSE';

    GET DIAGNOSTICS affected_rows = ROW_COUNT;

    INSERT INTO integrity_test_results
    VALUES (1, 'department_head_membership', 'VALID',
            CASE WHEN affected_rows = 1 THEN 'PASS' ELSE 'FAIL' END);

    -- [규칙 1 위반] AI 소속 P012 교수를 CSE 학과장으로 지정하면 소속 불일치로 차단된다.
    violation_blocked := FALSE;

    BEGIN
        UPDATE departments d
        SET head_professor_id = p.professor_id
        FROM professors p
        WHERE d.department_code = 'CSE'
          AND p.professor_no = 'P012';
    EXCEPTION
        WHEN check_violation THEN
            violation_blocked := TRUE;
    END;

    INSERT INTO integrity_test_results
    VALUES (2, 'department_head_membership', 'INVALID',
            CASE WHEN violation_blocked THEN 'PASS' ELSE 'FAIL' END);

    -- [규칙 2 정상] 기존 CSE201 → CSE101 관계를 같은 값으로 갱신해 비순환 관계를 확인한다.
    UPDATE course_prerequisites cp
    SET course_id = cp.course_id,
        prerequisite_course_id = cp.prerequisite_course_id
    FROM courses course, courses prerequisite
    WHERE cp.course_id = course.course_id
      AND cp.prerequisite_course_id = prerequisite.course_id
      AND course.course_code = 'CSE201'
      AND prerequisite.course_code = 'CSE101';

    GET DIAGNOSTICS affected_rows = ROW_COUNT;

    INSERT INTO integrity_test_results
    VALUES (3, 'prerequisite_cycle', 'VALID',
            CASE WHEN affected_rows = 1 THEN 'PASS' ELSE 'FAIL' END);

    -- [규칙 2 위반] CSE101 → CSE201을 추가하면 기존 반대 방향과 순환하므로 차단된다.
    violation_blocked := FALSE;

    BEGIN
        INSERT INTO course_prerequisites (
            course_id,
            prerequisite_course_id,
            minimum_score
        )
        SELECT
            course.course_id,
            prerequisite.course_id,
            60.00
        FROM courses course
        CROSS JOIN courses prerequisite
        WHERE course.course_code = 'CSE101'
          AND prerequisite.course_code = 'CSE201';
    EXCEPTION
        WHEN check_violation THEN
            violation_blocked := TRUE;
    END;

    INSERT INTO integrity_test_results
    VALUES (4, 'prerequisite_cycle', 'INVALID',
            CASE WHEN violation_blocked THEN 'PASS' ELSE 'FAIL' END);

    -- [규칙 3 정상] 기존 시간표를 같은 값으로 갱신하면 자기 자신을 충돌로 판단하지 않는다.
    UPDATE section_schedules ss
    SET start_time = ss.start_time,
        end_time = ss.end_time
    FROM course_sections cs, courses c, semesters s
    WHERE ss.section_id = cs.section_id
      AND cs.course_id = c.course_id
      AND cs.semester_id = s.semester_id
      AND c.course_code = 'CSE201'
      AND s.academic_year = 2026
      AND s.term = 'SUMMER'
      AND ss.day_of_week = 1;

    GET DIAGNOSTICS affected_rows = ROW_COUNT;

    INSERT INTO integrity_test_results
    VALUES (5, 'classroom_schedule_overlap', 'VALID',
            CASE WHEN affected_rows = 1 THEN 'PASS' ELSE 'FAIL' END);

    -- [규칙 3 위반] DS101 시간표를 CSE201과 같은 월요일 A201의 겹치는 시간으로 바꾸면 차단된다.
    violation_blocked := FALSE;

    BEGIN
        UPDATE section_schedules target_schedule
        SET classroom_id = conflicting_room.classroom_id,
            day_of_week = 1,
            start_time = TIME '10:00',
            end_time = TIME '11:00'
        FROM course_sections target_section,
             courses target_course,
             semesters target_semester,
             classrooms conflicting_room
        WHERE target_schedule.section_id = target_section.section_id
          AND target_section.course_id = target_course.course_id
          AND target_section.semester_id = target_semester.semester_id
          AND target_course.course_code = 'DS101'
          AND target_semester.academic_year = 2026
          AND target_semester.term = 'SUMMER'
          AND target_schedule.day_of_week = 2
          AND conflicting_room.building_name = '공학관'
          AND conflicting_room.room_number = 'A201';
    EXCEPTION
        WHEN exclusion_violation THEN
            violation_blocked := TRUE;
    END;

    INSERT INTO integrity_test_results
    VALUES (6, 'classroom_schedule_overlap', 'INVALID',
            CASE WHEN violation_blocked THEN 'PASS' ELSE 'FAIL' END);

    -- [규칙 4 정상] 단독 담당 비율 100을 유지한 뒤 지연 제약을 즉시 검사한다.
    UPDATE section_instructors si
    SET responsibility_rate = si.responsibility_rate
    FROM course_sections cs, courses c, semesters s
    WHERE si.section_id = cs.section_id
      AND cs.course_id = c.course_id
      AND cs.semester_id = s.semester_id
      AND c.course_code = 'CSE201'
      AND s.academic_year = 2026
      AND s.term = 'SUMMER'
      AND si.instructor_role = 'PRIMARY';

    GET DIAGNOSTICS affected_rows = ROW_COUNT;
    SET CONSTRAINTS ctrg_section_instructors_total IMMEDIATE;
    SET CONSTRAINTS ctrg_section_instructors_total DEFERRED;

    INSERT INTO integrity_test_results
    VALUES (7, 'instructor_responsibility_total', 'VALID',
            CASE WHEN affected_rows = 1 THEN 'PASS' ELSE 'FAIL' END);

    -- [규칙 4 위반] 단독 담당 비율을 90으로 바꾸고 즉시 검사하면 합계 오류로 차단된다.
    violation_blocked := FALSE;

    BEGIN
        UPDATE section_instructors si
        SET responsibility_rate = 90.00
        FROM course_sections cs, courses c, semesters s
        WHERE si.section_id = cs.section_id
          AND cs.course_id = c.course_id
          AND cs.semester_id = s.semester_id
          AND c.course_code = 'CSE201'
          AND s.academic_year = 2026
          AND s.term = 'SUMMER'
          AND si.instructor_role = 'PRIMARY';

        SET CONSTRAINTS ctrg_section_instructors_total IMMEDIATE;
    EXCEPTION
        WHEN check_violation THEN
            violation_blocked := TRUE;
    END;

    SET CONSTRAINTS ctrg_section_instructors_total DEFERRED;

    INSERT INTO integrity_test_results
    VALUES (8, 'instructor_responsibility_total', 'INVALID',
            CASE WHEN violation_blocked THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

-- 정상 사례는 허용되고 위반 사례는 차단되면 여덟 행 모두 PASS다.
SELECT
    test_order,
    rule_name,
    case_type,
    result
FROM integrity_test_results
ORDER BY test_order;

-- 정상 테스트에서 실행한 동일 값 UPDATE까지 모두 되돌려 원래 데이터를 유지한다.
ROLLBACK;
