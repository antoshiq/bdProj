-- Физическая модель БД

-- 1. Отделы компании
CREATE TABLE departments (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    head_name VARCHAR(120) NOT NULL,
    office VARCHAR(50)
);

-- 2. Справочник навыков
CREATE TABLE skills (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(80) NOT NULL UNIQUE,
    category VARCHAR(60) NOT NULL
);

-- 3. Рекрутеры
CREATE TABLE recruiters (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department_id INT NOT NULL REFERENCES departments(id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    full_name VARCHAR(120) NOT NULL,
    email VARCHAR(120) NOT NULL UNIQUE CHECK (email LIKE '%@%.%'),
    phone VARCHAR(25),
    hired_at DATE NOT NULL DEFAULT CURRENT_DATE
);

-- 4. Вакансии
CREATE TABLE vacancies (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department_id INT NOT NULL REFERENCES departments(id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    recruiter_id INT NOT NULL REFERENCES recruiters(id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    title VARCHAR(150) NOT NULL,
    salary_from NUMERIC(10, 2) NOT NULL CHECK (salary_from > 0),
    salary_to NUMERIC(10, 2) NOT NULL CHECK (salary_to >= salary_from),
    work_format VARCHAR(20) NOT NULL DEFAULT 'office'
        CHECK (work_format IN ('office', 'remote', 'hybrid')),
    positions_count INT NOT NULL DEFAULT 1 CHECK (positions_count >= 1),
    status VARCHAR(20) NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'paused', 'closed')),
    opened_at DATE NOT NULL DEFAULT CURRENT_DATE,
    closed_at DATE,
    CHECK (closed_at IS NULL OR closed_at >= opened_at)
);

-- 5. Кандидаты
CREATE TABLE candidates (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name VARCHAR(120) NOT NULL,
    email VARCHAR(120) NOT NULL UNIQUE CHECK (email LIKE '%@%.%'),
    phone VARCHAR(25),
    city VARCHAR(80),
    experience_years SMALLINT NOT NULL DEFAULT 0
        CHECK (experience_years BETWEEN 0 AND 60),
    expected_salary NUMERIC(10, 2) CHECK (expected_salary IS NULL OR expected_salary > 0),
    registered_at DATE NOT NULL DEFAULT CURRENT_DATE
);

-- 6. Навыки кандидатов (связь M:N)
CREATE TABLE candidate_skills (
    candidate_id INT NOT NULL REFERENCES candidates(id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    skill_id INT NOT NULL REFERENCES skills(id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    level SMALLINT NOT NULL CHECK (level BETWEEN 1 AND 5),
    PRIMARY KEY (candidate_id, skill_id)
);

-- 7. Отклики на вакансии
CREATE TABLE applications (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_id INT NOT NULL REFERENCES candidates(id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    vacancy_id INT NOT NULL REFERENCES vacancies(id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    status VARCHAR(20) NOT NULL DEFAULT 'new'
        CHECK (status IN ('new', 'screening', 'interview', 'offer', 'hired', 'rejected')),
    applied_at DATE NOT NULL DEFAULT CURRENT_DATE,
    comment TEXT,
    UNIQUE (candidate_id, vacancy_id)
);

-- 8. Собеседования
CREATE TABLE interviews (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    application_id INT NOT NULL REFERENCES applications(id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    recruiter_id INT NOT NULL REFERENCES recruiters(id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    scheduled_at TIMESTAMP NOT NULL,
    format VARCHAR(20) NOT NULL DEFAULT 'online'
        CHECK (format IN ('online', 'office', 'phone')),
    score SMALLINT CHECK (score IS NULL OR score BETWEEN 1 AND 5),
    feedback TEXT
);

-- 9. Журнал смены статусов откликов
CREATE TABLE status_log (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    application_id INT NOT NULL REFERENCES applications(id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    old_status VARCHAR(20) NOT NULL,
    new_status VARCHAR(20) NOT NULL,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);
