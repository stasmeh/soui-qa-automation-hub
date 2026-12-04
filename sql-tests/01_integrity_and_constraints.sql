-- ============================================================================
-- SOUI QA — Integrity & Constraints Tests
-- Негативные тесты: каждый INSERT/DELETE обязан упасть на ограничении БД.
-- Ожидаемое поведение: psql выводит ERROR, транзакция откатывается.
-- ============================================================================

-- Тест 1: CHECK на диапазон оценки (grade BETWEEN 0 AND 60)
-- Вход: grade = 75
-- Ожидание: ERROR: new row for relation "journal" violates check constraint
INSERT INTO journal (teacher_id, student_id, control_point_id, assignment_id, grade, submission_date)
VALUES (1, 2, 1, 1, 75, '2026-05-15');

-- Тест 2: CHECK-regex на кириллицу в ФИО студента
-- Вход: last_name = 'Smith' (латиница)
-- Ожидание: ERROR: violates check constraint "student_last_name_check"
INSERT INTO student (last_name, first_name, middle_name, student_card_number, education_form, group_id)
VALUES ('Smith', 'John', 'Ivanovich', 101003, 'бюджетное', 1);

-- Тест 3: Ссылочная целостность (ON DELETE RESTRICT)
-- Вход: удаление specialty_id = 1, на которую ссылаются student_group
-- Ожидание: ERROR: violates foreign key constraint
DELETE FROM specialty WHERE specialty_id = 1;
