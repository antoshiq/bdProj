-- Триггеры

-- 1. BEFORE INSERT OR UPDATE на interviews:
-- нельзя назначать собеседование на rejected/hired отклик и в пересекающееся время (±1 час) у рекрутера
CREATE OR REPLACE FUNCTION fn_check_interview()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_app_status VARCHAR(20);
    v_conflict BOOLEAN;
BEGIN
    SELECT status INTO v_app_status
    FROM applications
    WHERE id = NEW.application_id;

    IF v_app_status IN ('rejected', 'hired') THEN
        RAISE EXCEPTION 'Нельзя назначить собеседование по отклику id=%, статус: %',
            NEW.application_id, v_app_status;
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM interviews
        WHERE recruiter_id = NEW.recruiter_id
          AND id <> COALESCE(NEW.id, -1)
          AND ABS(EXTRACT(EPOCH FROM (scheduled_at - NEW.scheduled_at))) < 3600
    ) INTO v_conflict;

    IF v_conflict THEN
        RAISE EXCEPTION 'У рекрутера id=% уже есть собеседование около %',
            NEW.recruiter_id, NEW.scheduled_at;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_check_interview
BEFORE INSERT OR UPDATE ON interviews
FOR EACH ROW
EXECUTE FUNCTION fn_check_interview();

-- 2. AFTER UPDATE на applications:
-- проверка лимита мест по вакансии и автоматическое закрытие при заполнении всех мест
CREATE OR REPLACE FUNCTION fn_close_filled_vacancy()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_positions INT;
    v_hired_count INT;
BEGIN
    IF NEW.status = 'hired' AND OLD.status <> 'hired' THEN
        SELECT positions_count INTO v_positions
        FROM vacancies
        WHERE id = NEW.vacancy_id;

        SELECT COUNT(*) INTO v_hired_count
        FROM applications
        WHERE vacancy_id = NEW.vacancy_id
          AND status = 'hired';

        IF v_hired_count > v_positions THEN
            RAISE EXCEPTION 'По вакансии id=% уже заняты все места (% из %)',
                NEW.vacancy_id, v_positions, v_positions;
        END IF;

        IF v_hired_count = v_positions THEN
            UPDATE vacancies
            SET status = 'closed',
                closed_at = CURRENT_DATE
            WHERE id = NEW.vacancy_id
              AND status <> 'closed';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_close_filled_vacancy
AFTER UPDATE OF status ON applications
FOR EACH ROW
EXECUTE FUNCTION fn_close_filled_vacancy();

-- 3. Аудит (AFTER UPDATE на applications): запись смены статуса в status_log
CREATE OR REPLACE FUNCTION fn_log_application_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status <> OLD.status THEN
        INSERT INTO status_log (application_id, old_status, new_status, changed_at)
        VALUES (NEW.id, OLD.status, NEW.status, CURRENT_TIMESTAMP);
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_log_application_status
AFTER UPDATE OF status ON applications
FOR EACH ROW
EXECUTE FUNCTION fn_log_application_status();

-- 4. Защита журнала аудита от изменений и удаления
CREATE OR REPLACE FUNCTION fn_protect_status_log()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'Записи в status_log нельзя изменять или удалять';
END;
$$;

CREATE TRIGGER trg_protect_status_log
BEFORE UPDATE OR DELETE ON status_log
FOR EACH ROW
EXECUTE FUNCTION fn_protect_status_log();
