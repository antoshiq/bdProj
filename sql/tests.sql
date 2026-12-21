-- Проверка функций и триггеров

BEGIN;

-- 1. Проверка функции apply_to_vacancy
-- корректно: кандидат 46 откликается на открытую вакансию 11
SELECT apply_to_vacancy(46, 11, 'Тестовый отклик');

-- ошибка: повторный отклик того же кандидата на ту же вакансию
DO $$
BEGIN
    PERFORM apply_to_vacancy(46, 11, 'Дубликат');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Ошибка: %', SQLERRM;
END $$;

-- ошибка: отклик на закрытую вакансию 1
DO $$
BEGIN
    PERFORM apply_to_vacancy(46, 1, 'На закрытую');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Ошибка: %', SQLERRM;
END $$;

-- 2. Проверка триггера trg_check_interview (BEFORE INSERT/UPDATE)
-- корректно: назначаем собеседование на новый отклик
INSERT INTO interviews (application_id, recruiter_id, scheduled_at, format)
VALUES (146, 1, '2026-12-29 11:00:00', 'online');

-- ошибка: пересечение по времени у рекрутера 1 (через 30 минут)
DO $$
BEGIN
    INSERT INTO interviews (application_id, recruiter_id, scheduled_at, format)
    VALUES (146, 1, '2026-12-29 11:30:00', 'online');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Ошибка: %', SQLERRM;
END $$;

-- ошибка: собеседование на уже завершенный отклик (id = 13, status = 'hired')
DO $$
BEGIN
    INSERT INTO interviews (application_id, recruiter_id, scheduled_at, format)
    VALUES (13, 2, '2026-12-29 15:00:00', 'office');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Ошибка: %', SQLERRM;
END $$;

-- 3. Проверка триггера trg_close_filled_vacancy (AFTER UPDATE) и аудита (trg_log_application_status)
-- добавим второй отклик на вакансию 11 (там positions_count = 1)
SELECT apply_to_vacancy(47, 11, 'Второй кандидат');

-- корректно: переводим отклик 146 в screening, затем в hired
UPDATE applications SET status = 'screening' WHERE id = 146;
UPDATE applications SET status = 'hired' WHERE id = 146;

-- проверяем, что вакансия 11 сама закрылась
SELECT id, title, status, closed_at
FROM vacancies
WHERE id = 11;

-- проверяем, что смены статуса попали в status_log
SELECT application_id, old_status, new_status, changed_at
FROM status_log
WHERE application_id = 146
ORDER BY id;

-- ошибка: пробуем нанять второго кандидата (отклик 147) на уже заполненную вакансию 11
DO $$
BEGIN
    UPDATE applications SET status = 'hired' WHERE id = 147;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Ошибка: %', SQLERRM;
END $$;

-- 4. Проверка защиты журнала аудита (trg_protect_status_log)
-- ошибка: пробуем удалить запись из status_log
DO $$
BEGIN
    DELETE FROM status_log WHERE application_id = 146;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Ошибка: %', SQLERRM;
END $$;

ROLLBACK;
