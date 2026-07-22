-- ============================================================================
-- 학생 연락처 UPDATE 실습
-- ============================================================================
-- Database   : academic_management
-- Schema     : academic
-- 목적       : 변경 대상을 먼저 확인하고 WHERE 조건으로 한 학생만 수정
-- 실행 전제  : 02_insert_sample_data.sql이 한 번 정상 실행된 상태
-- 재실행 안내: phone IS NULL 조건이 이미 수정된 행의 중복 변경을 차단한다.
-- ============================================================================

BEGIN;

SET search_path TO academic, public;

-- 변경 전 값과 기존 수정 시각을 확인한다.
SELECT
    student_no,
    name,
    phone,
    updated_at
FROM students
WHERE student_no = 'S2026003';

-- 연락처가 아직 없는 지정 학생만 수정하고, 데이터 수정 시각도 함께 기록한다.
UPDATE students
SET phone = '010-2000-0013',
    updated_at = CURRENT_TIMESTAMP
WHERE student_no = 'S2026003'
  AND phone IS NULL
RETURNING
    student_no,
    name,
    phone,
    updated_at;

COMMIT;
