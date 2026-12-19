-- 1. Простая выборка (WHERE, ORDER BY, LIMIT): топ-10 открытых вакансий по максимальной зарплате
SELECT id, title, salary_from, salary_to, work_format, opened_at
FROM vacancies
WHERE status = 'open'
ORDER BY salary_to DESC, opened_at ASC
LIMIT 10;

-- 2. INNER JOIN по 3 таблицам: открытые вакансии с отделом и рекрутером
SELECT v.id,
       v.title AS vacancy,
       d.name AS department,
       r.full_name AS recruiter,
       v.salary_from,
       v.salary_to
FROM vacancies v
INNER JOIN departments d ON d.id = v.department_id
INNER JOIN recruiters r ON r.id = v.recruiter_id
WHERE v.status = 'open'
ORDER BY d.name, v.title;

-- 3. INNER JOIN по 4 таблицам: активные отклики с кандидатом, вакансией и отделом
SELECT a.id AS application_id,
       c.full_name AS candidate,
       c.city,
       v.title AS vacancy,
       d.name AS department,
       a.status,
       a.applied_at
FROM applications a
INNER JOIN candidates c ON c.id = a.candidate_id
INNER JOIN vacancies v ON v.id = a.vacancy_id
INNER JOIN departments d ON d.id = v.department_id
WHERE a.status IN ('interview', 'offer')
ORDER BY a.applied_at DESC
LIMIT 15;

-- 4. LEFT JOIN: вакансии, на которые еще нет откликов
SELECT v.id,
       v.title,
       d.name AS department,
       v.status,
       v.opened_at
FROM vacancies v
INNER JOIN departments d ON d.id = v.department_id
LEFT JOIN applications a ON a.vacancy_id = v.id
WHERE a.id IS NULL
ORDER BY v.opened_at;

-- 5. LEFT JOIN + GROUP BY: число вакансий по отделам (включая отделы с 0 вакансий)
SELECT d.id,
       d.name AS department,
       COUNT(v.id) AS total_vacancies
FROM departments d
LEFT JOIN vacancies v ON v.department_id = d.id
GROUP BY d.id, d.name
ORDER BY total_vacancies DESC, d.name;

-- 6. GROUP BY, агрегаты, HAVING: отделы с 3 и более вакансиями и их зарплаты
SELECT d.name AS department,
       COUNT(v.id) AS vacancies_count,
       ROUND(AVG(v.salary_from), 0) AS avg_salary_from,
       ROUND(AVG(v.salary_to), 0) AS avg_salary_to,
       MAX(v.salary_to) AS max_salary
FROM departments d
INNER JOIN vacancies v ON v.department_id = d.id
GROUP BY d.id, d.name
HAVING COUNT(v.id) >= 3
ORDER BY avg_salary_to DESC;

-- 7. GROUP BY, агрегаты, HAVING: рекрутеры, проведшие не менее 4 оцененных интервью
SELECT r.full_name AS recruiter,
       COUNT(i.id) AS interviews_count,
       ROUND(AVG(i.score), 2) AS avg_score
FROM recruiters r
INNER JOIN interviews i ON i.recruiter_id = r.id
WHERE i.score IS NOT NULL
GROUP BY r.id, r.full_name
HAVING COUNT(i.id) >= 4
ORDER BY interviews_count DESC, avg_score DESC;

-- 8. Скалярный подзапрос: кандидаты с желаемой зарплатой выше средней по базе
SELECT id, full_name, city, experience_years, expected_salary
FROM candidates
WHERE expected_salary > (
    SELECT AVG(expected_salary)
    FROM candidates
    WHERE expected_salary IS NOT NULL
)
ORDER BY expected_salary DESC
LIMIT 15;

-- 9. Подзапрос с IN: кандидаты со знанием PostgreSQL или Python на уровне >= 4
SELECT c.id, c.full_name, c.city, c.experience_years, c.expected_salary
FROM candidates c
WHERE c.id IN (
    SELECT cs.candidate_id
    FROM candidate_skills cs
    INNER JOIN skills s ON s.id = cs.skill_id
    WHERE s.name IN ('PostgreSQL', 'Python')
      AND cs.level >= 4
)
ORDER BY c.experience_years DESC, c.full_name;

-- 10. Подзапрос с EXISTS: вакансии, по которым есть хотя бы одна оценка 5 на интервью
SELECT v.id, v.title, v.status, v.salary_to
FROM vacancies v
WHERE EXISTS (
    SELECT 1
    FROM applications a
    INNER JOIN interviews i ON i.application_id = a.id
    WHERE a.vacancy_id = v.id
      AND i.score = 5
)
ORDER BY v.id;

-- 11. CTE (WITH): воронка подбора по отделам и процент найма
WITH dept_funnel AS (
    SELECT d.name AS department,
           COUNT(DISTINCT a.id) AS total_apps,
           COUNT(DISTINCT i.application_id) AS interviewed_apps,
           COUNT(DISTINCT CASE WHEN a.status = 'hired' THEN a.id END) AS hired_apps
    FROM departments d
    LEFT JOIN vacancies v ON v.department_id = d.id
    LEFT JOIN applications a ON a.vacancy_id = v.id
    LEFT JOIN interviews i ON i.application_id = a.id
    GROUP BY d.id, d.name
)
SELECT department,
       total_apps,
       interviewed_apps,
       hired_apps,
       CASE
           WHEN total_apps = 0 THEN 0
           ELSE ROUND(hired_apps * 100.0 / total_apps, 1)
       END AS hire_rate_pct
FROM dept_funnel
ORDER BY total_apps DESC;

-- 12. Оконная функция (RANK): рейтинг кандидатов внутри каждой вакансии по средней оценке
WITH cand_scores AS (
    SELECT v.id AS vacancy_id,
           v.title AS vacancy,
           c.full_name AS candidate,
           ROUND(AVG(i.score), 2) AS avg_score,
           COUNT(i.id) AS interviews_cnt
    FROM applications a
    INNER JOIN vacancies v ON v.id = a.vacancy_id
    INNER JOIN candidates c ON c.id = a.candidate_id
    INNER JOIN interviews i ON i.application_id = a.id
    WHERE i.score IS NOT NULL
    GROUP BY v.id, v.title, c.id, c.full_name
)
SELECT vacancy,
       candidate,
       avg_score,
       interviews_cnt,
       RANK() OVER (PARTITION BY vacancy_id ORDER BY avg_score DESC) AS rank_in_vacancy
FROM cand_scores
ORDER BY vacancy_id, rank_in_vacancy
LIMIT 20;

-- 13. Оконная функция (SUM OVER): число откликов по месяцам с накопительным итогом
WITH monthly_apps AS (
    SELECT DATE_TRUNC('month', applied_at)::DATE AS month_start,
           COUNT(*) AS apps_in_month
    FROM applications
    GROUP BY DATE_TRUNC('month', applied_at)::DATE
)
SELECT TO_CHAR(month_start, 'YYYY-MM') AS month,
       apps_in_month,
       SUM(apps_in_month) OVER (ORDER BY month_start) AS cumulative_apps
FROM monthly_apps
ORDER BY month_start;

-- 14. Операция над множествами (EXCEPT): навыки БД и ЯП, которых нет у кандидата id = 1
SELECT s.id, s.name, s.category
FROM skills s
WHERE s.category IN ('Базы данных', 'Языки программирования')
EXCEPT
SELECT s.id, s.name, s.category
FROM skills s
INNER JOIN candidate_skills cs ON cs.skill_id = s.id
WHERE cs.candidate_id = 1
ORDER BY id;

-- 15. CASE, работа с датами и строками: срок открытия вакансии и сокращение ФИО рекрутера
SELECT v.id,
       v.title AS vacancy_title,
       SPLIT_PART(r.full_name, ' ', 1) || ' ' || LEFT(SPLIT_PART(r.full_name, ' ', 2), 1) || '.' AS recruiter_short,
       v.opened_at,
       (CURRENT_DATE - v.opened_at) AS days_open,
       CASE
           WHEN (CURRENT_DATE - v.opened_at) <= 21 THEN 'Свежая'
           WHEN (CURRENT_DATE - v.opened_at) <= 60 THEN 'В работе'
           ELSE 'Долго открыта'
       END AS urgency_group
FROM vacancies v
INNER JOIN recruiters r ON r.id = v.recruiter_id
WHERE v.status = 'open'
ORDER BY days_open ASC
LIMIT 15;

-- 16. Представление (CREATE VIEW): сводка по открытым вакансиям
CREATE OR REPLACE VIEW v_open_vacancies_summary AS
SELECT v.id AS vacancy_id,
       v.title AS vacancy_title,
       d.name AS department,
       r.full_name AS recruiter,
       v.salary_from,
       v.salary_to,
       v.work_format,
       v.positions_count,
       COUNT(DISTINCT a.id) AS applications_count,
       COUNT(DISTINCT i.id) AS interviews_count
FROM vacancies v
INNER JOIN departments d ON d.id = v.department_id
INNER JOIN recruiters r ON r.id = v.recruiter_id
LEFT JOIN applications a ON a.vacancy_id = v.id
LEFT JOIN interviews i ON i.application_id = a.id
WHERE v.status = 'open'
GROUP BY v.id, v.title, d.name, r.full_name,
         v.salary_from, v.salary_to, v.work_format, v.positions_count;

SELECT vacancy_id, vacancy_title, department, applications_count, interviews_count
FROM v_open_vacancies_summary
ORDER BY applications_count DESC, vacancy_id
LIMIT 10;
