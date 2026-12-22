# Тема: Система подбора персонала

## Структура

```text
.
├── README.md
├── docs/
│   ├── er_diagram.png
│   ├── logical_schema.png
│   └── report.pdf
└── sql/
    ├── schema.sql
    ├── data.sql
    ├── queries.sql
    ├── functions.sql
    ├── triggers.sql
    └── tests.sql
```

## Запуск

Скрипты выполняются последовательно на чистой бд:

```bash
createdb recruitment_db
psql -d recruitment_db -v ON_ERROR_STOP=1 -f sql/schema.sql
psql -d recruitment_db -v ON_ERROR_STOP=1 -f sql/data.sql
psql -d recruitment_db -v ON_ERROR_STOP=1 -f sql/queries.sql
psql -d recruitment_db -v ON_ERROR_STOP=1 -f sql/functions.sql
psql -d recruitment_db -v ON_ERROR_STOP=1 -f sql/triggers.sql
psql -d recruitment_db -v ON_ERROR_STOP=1 -f sql/tests.sql
```
