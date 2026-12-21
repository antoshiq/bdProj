-- 1. Скалярная функция: сколько дней открыта вакансия (или до закрытия)
-- Параметр: p_vacancy_id - id вакансии
-- Пример: SELECT vacancy_open_days(1);
CREATE OR REPLACE FUNCTION vacancy_open_days(p_vacancy_id INT)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    v_opened DATE;
    v_closed DATE;
BEGIN
    SELECT opened_at, closed_at
    INTO v_opened, v_closed
    FROM vacancies
    WHERE id = p_vacancy_id;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    IF v_closed IS NOT NULL THEN
        RETURN v_closed - v_opened;
    ELSE
        RETURN CURRENT_DATE - v_opened;
    END IF;
END;
$$;

-- 2. Табличная функция: отчет по откликам за период
-- Параметры: p_date_from, p_date_to - границы периода
-- Пример: SELECT * FROM get_applications_report('2026-12-01', '2026-12-10');
CREATE OR REPLACE FUNCTION get_applications_report(
    p_date_from DATE,
    p_date_to DATE
)
RETURNS TABLE (
    application_id INT,
    candidate_name VARCHAR(120),
    vacancy_title VARCHAR(150),
    department_name VARCHAR(100),
    status VARCHAR(20),
    applied_at DATE
)
LANGUAGE sql
AS $$
    SELECT a.id,
           c.full_name,
           v.title,
           d.name,
           a.status,
           a.applied_at
    FROM applications a
    INNER JOIN candidates c ON c.id = a.candidate_id
    INNER JOIN vacancies v ON v.id = a.vacancy_id
    INNER JOIN departments d ON d.id = v.department_id
    WHERE a.applied_at BETWEEN p_date_from AND p_date_to
    ORDER BY a.applied_at, a.id;
$$;

-- 3. Бизнес-операция: подача отклика на вакансию с проверками
-- Параметры: p_candidate_id, p_vacancy_id, p_comment (необязательный)
-- Пример: SELECT apply_to_vacancy(46, 11, 'Отклик через сайт');
CREATE OR REPLACE FUNCTION apply_to_vacancy(
    p_candidate_id INT,
    p_vacancy_id INT,
    p_comment TEXT DEFAULT NULL
)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    v_vacancy_status VARCHAR(20);
    v_new_app_id INT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM candidates WHERE id = p_candidate_id) THEN
        RAISE EXCEPTION 'Кандидат с id=% не найден', p_candidate_id;
    END IF;

    SELECT status INTO v_vacancy_status
    FROM vacancies
    WHERE id = p_vacancy_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Вакансия с id=% не найдена', p_vacancy_id;
    END IF;

    IF v_vacancy_status <> 'open' THEN
        RAISE EXCEPTION 'Нельзя откликнуться на вакансию id=%, ее статус: %',
            p_vacancy_id, v_vacancy_status;
    END IF;

    IF EXISTS (
        SELECT 1 FROM applications
        WHERE candidate_id = p_candidate_id
          AND vacancy_id = p_vacancy_id
    ) THEN
        RAISE EXCEPTION 'Кандидат id=% уже откликался на вакансию id=%',
            p_candidate_id, p_vacancy_id;
    END IF;

    INSERT INTO applications (candidate_id, vacancy_id, status, applied_at, comment)
    VALUES (p_candidate_id, p_vacancy_id, 'new', CURRENT_DATE, p_comment)
    RETURNING id INTO v_new_app_id;

    RETURN v_new_app_id;
END;
$$;

-- Примеры вызова функций
SELECT id, title, status, opened_at, closed_at, vacancy_open_days(id) AS open_days
FROM vacancies
WHERE id IN (1, 2, 11, 14)
ORDER BY id;

SELECT *
FROM get_applications_report('2026-12-01', '2026-12-10')
LIMIT 10;
