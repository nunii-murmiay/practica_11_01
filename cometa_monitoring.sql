-- =====================================================
-- ПОЛНАЯ БАЗА ДАННЫХ: СИСТЕМА МОНИТОРИНГА АКВАТОРИЙ
-- АО "Корпорация "Комета""
-- =====================================================
-- Этот файл содержит ВСЁ: создание структуры + тестовые данные
-- Выполните этот файл в вашей БД PostgreSQL
-- =====================================================

-- =====================================================
-- ЧАСТЬ 1: СОЗДАНИЕ СТРУКТУРЫ БД
-- =====================================================

-- =====================================================
-- 1. ТАБЛИЦА: РОЛЬ (ROLE)
-- =====================================================
CREATE TABLE IF NOT EXISTS role (
    role_id BIGSERIAL PRIMARY KEY,
    role_name VARCHAR(50) UNIQUE NOT NULL,
    security_level VARCHAR(20) NOT NULL CHECK (security_level IN ('ОВ', 'СЕКРЕТНО', 'ДСП', 'ОБЫЧНЫЙ')),
    functional_permissions JSONB NOT NULL DEFAULT '{}'::JSONB,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE role IS 'Роли операторов с уровнями доступа и правами';
COMMENT ON COLUMN role.role_name IS 'Название роли: ГИДРОАКУСТИК, АНАЛИТИК, КОМАНДИР_СМЕНЫ';
COMMENT ON COLUMN role.security_level IS 'Уровень секретности: ОВ (Особой важности), СЕКРЕТНО, ДСП';
COMMENT ON COLUMN role.functional_permissions IS 'JSON массив прав: ["просмотр_спектрограмм", "классификация_целей"]';

-- =====================================================
-- 2. ТАБЛИЦА: ОПЕРАТОР (OPERATOR)
-- =====================================================
CREATE TABLE IF NOT EXISTS operator (
    operator_id BIGSERIAL PRIMARY KEY,
    personal_number VARCHAR(20) UNIQUE NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    role_id BIGINT REFERENCES role(role_id) ON DELETE SET NULL,
    last_login TIMESTAMP,
    last_action TIMESTAMP,
    certification_expiry DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE operator IS 'Сотрудники, работающие с системой';
COMMENT ON COLUMN operator.personal_number IS 'Табельный или военный номер: ВС-001-2024';
COMMENT ON COLUMN operator.role_id IS 'Ссылка на роль (все права и уровень доступа определяются ролью)';
COMMENT ON COLUMN operator.certification_expiry IS 'Дата окончания сертификации/допуска';

-- =====================================================
-- 3. ТАБЛИЦА: ИСТОЧНИК ДАННЫХ (DATA_SOURCE)
-- =====================================================
CREATE TABLE IF NOT EXISTS data_source (
    source_id BIGSERIAL PRIMARY KEY,
    source_type VARCHAR(50) NOT NULL CHECK (source_type IN ('БУЙ', 'КОРАБЛЬ', 'ПОДЛОДКА')),
    coordinates POINT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'АКТИВЕН' CHECK (status IN ('АКТИВЕН', 'НЕАКТИВЕН', 'НА_ОБСЛУЖИВАНИИ', 'ПОТЕРЯН')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_activity TIMESTAMP
);

COMMENT ON TABLE data_source IS 'Физические объекты в акватории: буи, корабли, подлодки. Координаты только в морях и океанах.';
COMMENT ON COLUMN data_source.coordinates IS 'Текущие координаты источника (широта, долгота) — только в акватории';
COMMENT ON COLUMN data_source.source_type IS 'Тип источника: БУЙ, КОРАБЛЬ, ПОДЛОДКА';

-- =====================================================
-- 4. ТАБЛИЦА: ЦЕЛЬ (TARGET)
-- =====================================================
CREATE TABLE IF NOT EXISTS target (
    target_id BIGSERIAL PRIMARY KEY,
    track_number VARCHAR(20) UNIQUE NOT NULL,
    classification VARCHAR(50) NOT NULL CHECK (classification IN (
        'ПОДЛОДКА_АПЛ', 'ПОДЛОДКА_ДЭПЛ', 'НАДВОДНЫЙ_КОРАБЛЬ', 
        'БИОЛОГИЧЕСКИЙ', 'НЕИДЕНТИФИЦИРОВАН', 'АНАМАЛИЯ_СРЕДЫ'
    )),
    last_coordinates POINT NOT NULL,
    confidence NUMERIC(3,2) NOT NULL CHECK (confidence >= 0.00 AND confidence <= 1.00),
    status VARCHAR(20) NOT NULL DEFAULT 'НА_СОПРОВОЖДЕНИИ' CHECK (status IN ('НА_СОПРОВОЖДЕНИИ', 'ПОТЕРЯН', 'УНИЧТОЖЕН', 'АРХИВ')),
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE target IS 'Обнаруженные объекты для сопровождения: подлодки, корабли';
COMMENT ON COLUMN target.track_number IS 'Оперативный номер для связи: К-155, Н-001';
COMMENT ON COLUMN target.confidence IS 'Достоверность классификации: 0.00-1.00 (1.00 = 100% уверенность)';
COMMENT ON COLUMN target.classification IS 'Тип цели: ПОДЛОДКА_АПЛ, ПОДЛОДКА_ДЭПЛ, НАДВОДНЫЙ_КОРАБЛЬ';

-- =====================================================
-- 5. ТАБЛИЦА: СОБЫТИЕ (EVENT)
-- =====================================================
CREATE TABLE IF NOT EXISTS event (
    event_id BIGSERIAL PRIMARY KEY,
    source_id BIGINT REFERENCES data_source(source_id) ON DELETE CASCADE,
    operator_id BIGINT REFERENCES operator(operator_id) ON DELETE SET NULL,
    target_id BIGINT REFERENCES target(target_id) ON DELETE SET NULL,
    event_type VARCHAR(30) NOT NULL CHECK (event_type IN (
        'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', 'РАДИОПЕРЕХВАТ', 
        'ИЗМЕРЕНИЕ_СРЕДЫ', 'ТЕПЛОВИЗИОННОЕ_ОБНАРУЖЕНИЕ'
    )),
    event_time TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    coordinates POINT NOT NULL
);

COMMENT ON TABLE event IS 'Факты получения данных от источников';
COMMENT ON COLUMN event.operator_id IS 'Оператор, обрабатывающий событие (может быть NULL)';
COMMENT ON COLUMN event.target_id IS 'Цель, на которую указывает событие (может быть NULL для фоновых данных)';
COMMENT ON COLUMN event.event_type IS 'Тип события: АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ, ИЗМЕРЕНИЕ_СРЕДЫ';

-- =====================================================
-- 6. ТАБЛИЦА: АКУСТИЧЕСКИЕ ДАННЫЕ (ACOUSTIC_DATA)
-- =====================================================
CREATE TABLE IF NOT EXISTS acoustic_data (
    acoustic_id BIGSERIAL PRIMARY KEY,
    event_id BIGINT UNIQUE REFERENCES event(event_id) ON DELETE CASCADE,
    signal_strength NUMERIC(6,2) NOT NULL CHECK (signal_strength >= 0 AND signal_strength <= 200),
    bearing NUMERIC(5,2) NOT NULL CHECK (bearing >= 0.00 AND bearing < 360.00),
    frequency_range VARCHAR(50) NOT NULL,
    estimated_source VARCHAR(50) NOT NULL CHECK (estimated_source IN (
        'ДИЗЕЛЬНЫЙ_ДВИГАТЕЛЬ', 'ЭЛЕКТРОДВИГАТЕЛЬ', 'ТУРБИНА', 
        'БИОЛОГИЧЕСКИЙ', 'НЕИЗВЕСТНО'
    )),
    spectrogram_data JSONB NOT NULL DEFAULT '{}'::JSONB
);

COMMENT ON TABLE acoustic_data IS 'Детальная информация об акустических обнаружениях';
COMMENT ON COLUMN acoustic_data.signal_strength IS 'Сила сигнала в децибелах (дБ). 60-80=слабый, 120-140=сильный';
COMMENT ON COLUMN acoustic_data.bearing IS 'Пеленг на источник в градусах (0=Север, 90=Восток)';
COMMENT ON COLUMN acoustic_data.frequency_range IS 'Диапазон частот: "10-500 Гц"';
COMMENT ON COLUMN acoustic_data.spectrogram_data IS 'JSONB с данными спектрограммы: основные_частоты, гармоники, отношение_сигнал_шум';

-- =====================================================
-- 7. ТАБЛИЦА: ДАННЫЕ СРЕДЫ (ENVIRONMENT_DATA)
-- =====================================================
CREATE TABLE IF NOT EXISTS environment_data (
    env_id BIGSERIAL PRIMARY KEY,
    event_id BIGINT NOT NULL REFERENCES event(event_id) ON DELETE CASCADE,
    parameter_type VARCHAR(50) NOT NULL CHECK (parameter_type IN (
        'СКОРОСТЬ_ЗВУКА', 'ТЕМПЕРАТУРА_ВОДЫ', 'СОЛЁНОСТЬ',
        'СКОРОСТЬ_ТЕЧЕНИЯ', 'НАПРАВЛЕНИЕ_ТЕЧЕНИЯ', 'ВЫСОТА_ВОЛНЫ',
        'СКОРОСТЬ_ВЕТРА', 'НАПРАВЛЕНИЕ_ВЕТРА', 'АТМОСФЕРНОЕ_ДАВЛЕНИЕ',
        'ВИДИМОСТЬ', 'ТОЛЩИНА_ЛЬДА', 'КОНЦЕНТРАЦИЯ_ЛЬДА'
    )),
    parameter_value NUMERIC(10,4) NOT NULL,
    unit VARCHAR(20) NOT NULL CHECK (unit IN ('м/с', '°C', 'PSU', 'узлы', 'градусы', 'м', 'гПа', '%', 'км')),
    measurement_depth NUMERIC(7,2) CHECK (measurement_depth >= 0)
);

COMMENT ON TABLE environment_data IS 'Физические параметры окружающей среды: океан, атмосфера';
COMMENT ON COLUMN environment_data.parameter_type IS 'Тип параметра: СКОРОСТЬ_ЗВУКА, ТЕМПЕРАТУРА_ВОДЫ, СОЛЁНОСТЬ';
COMMENT ON COLUMN environment_data.parameter_value IS 'Числовое значение измерения';
COMMENT ON COLUMN environment_data.measurement_depth IS 'Глубина измерения в метрах (NULL = поверхность)';

-- =====================================================
-- ИНДЕКСЫ ДЛЯ ОПТИМИЗАЦИИ
-- =====================================================

-- Индексы для таблицы EVENT
CREATE INDEX IF NOT EXISTS idx_event_source ON event(source_id);
CREATE INDEX IF NOT EXISTS idx_event_operator ON event(operator_id);
CREATE INDEX IF NOT EXISTS idx_event_target ON event(target_id);
CREATE INDEX IF NOT EXISTS idx_event_time ON event(event_time);
CREATE INDEX IF NOT EXISTS idx_event_type ON event(event_type);

-- Индексы для таблицы TARGET
CREATE INDEX IF NOT EXISTS idx_target_track_number ON target(track_number);
CREATE INDEX IF NOT EXISTS idx_target_classification ON target(classification);
CREATE INDEX IF NOT EXISTS idx_target_status ON target(status);
CREATE INDEX IF NOT EXISTS idx_target_confidence ON target(confidence DESC);

-- Индексы для таблицы ACOUSTIC_DATA
CREATE INDEX IF NOT EXISTS idx_acoustic_signal_strength ON acoustic_data(signal_strength DESC);
CREATE INDEX IF NOT EXISTS idx_acoustic_bearing ON acoustic_data(bearing);
CREATE INDEX IF NOT EXISTS idx_acoustic_estimated_source ON acoustic_data(estimated_source);
CREATE INDEX IF NOT EXISTS idx_acoustic_spectrogram_gin ON acoustic_data USING gin(spectrogram_data);

-- Индексы для таблицы ENVIRONMENT_DATA
CREATE INDEX IF NOT EXISTS idx_env_event ON environment_data(event_id);
CREATE INDEX IF NOT EXISTS idx_env_parameter_type ON environment_data(parameter_type);
CREATE INDEX IF NOT EXISTS idx_env_depth ON environment_data(measurement_depth);

-- Индексы для таблицы DATA_SOURCE
CREATE INDEX IF NOT EXISTS idx_source_type ON data_source(source_type);
CREATE INDEX IF NOT EXISTS idx_source_status ON data_source(status);

-- Индексы для таблицы OPERATOR
CREATE INDEX IF NOT EXISTS idx_operator_role ON operator(role_id);
CREATE INDEX IF NOT EXISTS idx_operator_personal_number ON operator(personal_number);

-- =====================================================
-- ТРИГГЕРЫ
-- =====================================================

-- Триггер для автоматического обновления времени в TARGET
CREATE OR REPLACE FUNCTION update_target_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.last_updated = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS target_update_timestamp ON target;
CREATE TRIGGER target_update_timestamp
BEFORE UPDATE ON target
FOR EACH ROW
EXECUTE FUNCTION update_target_timestamp();

-- Триггер для обновления last_activity в DATA_SOURCE
CREATE OR REPLACE FUNCTION update_source_activity()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE data_source 
    SET last_activity = CURRENT_TIMESTAMP 
    WHERE source_id = NEW.source_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS event_update_source_activity ON event;
CREATE TRIGGER event_update_source_activity
AFTER INSERT ON event
FOR EACH ROW
EXECUTE FUNCTION update_source_activity();

-- Триггер для обновления last_action в OPERATOR
CREATE OR REPLACE FUNCTION update_operator_action()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.operator_id IS NOT NULL THEN
        UPDATE operator 
        SET last_action = CURRENT_TIMESTAMP 
        WHERE operator_id = NEW.operator_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS event_update_operator_action ON event;
CREATE TRIGGER event_update_operator_action
AFTER INSERT OR UPDATE ON event
FOR EACH ROW
EXECUTE FUNCTION update_operator_action();

-- =====================================================
-- ПРЕДСТАВЛЕНИЯ (VIEWS)
-- =====================================================

-- Представление: активные цели с высокой достоверностью
DROP VIEW IF EXISTS active_high_confidence_targets;
CREATE VIEW active_high_confidence_targets AS
SELECT 
    t.track_number,
    t.classification,
    t.confidence,
    t.last_coordinates,
    t.last_updated
FROM target t
WHERE t.status = 'НА_СОПРОВОЖДЕНИИ'
  AND t.confidence > 0.7
ORDER BY t.confidence DESC;

COMMENT ON VIEW active_high_confidence_targets IS 'Активные цели с достоверностью выше 70%';

-- Представление: сводка по событиям за последние 24 часа
DROP VIEW IF EXISTS last_24h_events_summary;
CREATE VIEW last_24h_events_summary AS
SELECT 
    e.event_id,
    e.event_time,
    ds.source_type,
    e.event_type,
    t.track_number,
    t.classification,
    o.full_name as operator_name
FROM event e
LEFT JOIN data_source ds ON e.source_id = ds.source_id
LEFT JOIN target t ON e.target_id = t.target_id
LEFT JOIN operator o ON e.operator_id = o.operator_id
WHERE e.event_time > CURRENT_TIMESTAMP - INTERVAL '24 hours'
ORDER BY e.event_time DESC;

COMMENT ON VIEW last_24h_events_summary IS 'Сводка всех событий за последние 24 часа';

-- Представление: акустические события с деталями
DROP VIEW IF EXISTS acoustic_events_detail;
CREATE VIEW acoustic_events_detail AS
SELECT 
    e.event_id,
    e.event_time,
    ds.source_type,
    a.signal_strength,
    a.bearing,
    a.frequency_range,
    a.estimated_source,
    a.spectrogram_data->>'основные_частоты' as main_frequencies,
    (a.spectrogram_data->>'гармоники_обнаружены')::boolean as harmonics_detected,
    t.track_number,
    t.classification
FROM event e
JOIN acoustic_data a ON e.event_id = a.event_id
JOIN data_source ds ON e.source_id = ds.source_id
LEFT JOIN target t ON e.target_id = t.target_id
ORDER BY e.event_time DESC;

COMMENT ON VIEW acoustic_events_detail IS 'Детальная информация об акустических событиях';

-- =====================================================
-- ФУНКЦИИ И ПРОЦЕДУРЫ
-- =====================================================

-- Функция для классификации по силе сигнала
CREATE OR REPLACE FUNCTION classify_by_signal_strength(signal_db NUMERIC)
RETURNS VARCHAR AS $$
BEGIN
    RETURN CASE
        WHEN signal_db > 120 THEN 'БЛИЗКАЯ_ЦЕЛЬ'
        WHEN signal_db BETWEEN 80 AND 120 THEN 'СРЕДНЯЯ_ДИСТАНЦИЯ'
        WHEN signal_db < 80 THEN 'ДАЛЁКАЯ_ЦЕЛЬ'
        ELSE 'НЕОПРЕДЕЛЕНО'
    END;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION classify_by_signal_strength IS 'Классифицирует расстояние до цели по силе сигнала';

-- Процедура для назначения события оператору
CREATE OR REPLACE PROCEDURE assign_event_to_operator(
    p_event_id BIGINT,
    p_operator_id BIGINT
) AS $$
BEGIN
    UPDATE event 
    SET operator_id = p_operator_id
    WHERE event_id = p_event_id;
    
    -- Обновляем время последнего действия оператора
    UPDATE operator
    SET last_action = CURRENT_TIMESTAMP
    WHERE operator_id = p_operator_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON PROCEDURE assign_event_to_operator IS 'Назначает событие оператору и обновляет его активность';

-- =====================================================
-- ЧАСТЬ 2: ТЕСТОВЫЕ ДАННЫЕ
-- =====================================================

-- Очистка существующих данных (если нужно пересоздать)
TRUNCATE TABLE environment_data CASCADE;
TRUNCATE TABLE acoustic_data CASCADE;
TRUNCATE TABLE event CASCADE;
TRUNCATE TABLE target CASCADE;
TRUNCATE TABLE data_source CASCADE;
TRUNCATE TABLE operator CASCADE;
TRUNCATE TABLE role CASCADE;

-- Сброс последовательностей для правильной нумерации
ALTER SEQUENCE IF EXISTS role_role_id_seq RESTART WITH 1;
ALTER SEQUENCE IF EXISTS operator_operator_id_seq RESTART WITH 1;
ALTER SEQUENCE IF EXISTS data_source_source_id_seq RESTART WITH 1;
ALTER SEQUENCE IF EXISTS target_target_id_seq RESTART WITH 1;
ALTER SEQUENCE IF EXISTS event_event_id_seq RESTART WITH 1;
ALTER SEQUENCE IF EXISTS acoustic_data_acoustic_id_seq RESTART WITH 1;
ALTER SEQUENCE IF EXISTS environment_data_env_id_seq RESTART WITH 1;

-- =====================================================
-- 1. ЗАПОЛНЕНИЕ ТАБЛИЦЫ РОЛЬ
-- =====================================================
INSERT INTO role (role_id, role_name, security_level, functional_permissions, description) VALUES
(1, 'ГИДРОАКУСТИК', 'СЕКРЕТНО', 
 '["просмотр_спектрограмм", "базовая_классификация", "просмотр_карт"]'::jsonb,
 'Оператор гидроакустики, анализирует акустические данные'),
 
(2, 'АНАЛИТИК', 'ОВ', 
 '["просмотр_всех_данных", "полная_классификация", "назначение_треков", "просмотр_тактических_карт"]'::jsonb,
 'Аналитик сектора, полный доступ к данным'),
 
(3, 'КОМАНДИР_СМЕНЫ', 'ОВ', 
 '["все_права", "управление_операторами", "принятие_решений", "доступ_к_боевой_информации"]'::jsonb,
 'Командир смены, управление операцией'),
 
(4, 'СИСТЕМНЫЙ_АДМИНИСТРАТОР', 'ДСП', 
 '["системное_администрирование", "управление_пользователями", "резервное_копирование"]'::jsonb,
 'Системный администратор, техническое обслуживание');

-- Обновление последовательности для ролей
SELECT setval('role_role_id_seq', (SELECT MAX(role_id) FROM role));

-- =====================================================
-- 2. ЗАПОЛНЕНИЕ ТАБЛИЦЫ ОПЕРАТОР
-- =====================================================
INSERT INTO operator (operator_id, personal_number, full_name, role_id, certification_expiry) VALUES
(1, 'ВС-001-2024', 'Иванов Иван Иванович', 1, '2026-12-31'),
(2, 'ВС-002-2024', 'Петров Петр Петрович', 2, '2026-12-31'),
(3, 'ВС-003-2024', 'Сидоров Алексей Владимирович', 3, '2026-12-31'),
(4, 'ВС-004-2024', 'Козлова Мария Сергеевна', 1, '2026-12-31'),
(5, 'ВС-005-2024', 'Смирнов Дмитрий Анатольевич', 2, '2026-12-31'),
(6, 'ВС-006-2024', 'Волков Андрей Николаевич', 4, '2027-12-31');

-- Обновление последовательности для операторов
SELECT setval('operator_operator_id_seq', (SELECT MAX(operator_id) FROM operator));

-- =====================================================
-- 3. ЗАПОЛНЕНИЕ ТАБЛИЦЫ ИСТОЧНИК ДАННЫХ
-- Координаты — Чёрное море (44°N, 35°E)
-- =====================================================
INSERT INTO data_source (source_id, source_type, coordinates, status) VALUES
(1, 'БУЙ', POINT(44.123, 35.456), 'АКТИВЕН'),
(2, 'БУЙ', POINT(44.234, 35.567), 'АКТИВЕН'),
(3, 'БУЙ', POINT(44.345, 35.678), 'АКТИВЕН'),
(4, 'КОРАБЛЬ', POINT(43.987, 35.512), 'АКТИВЕН'),
(5, 'КОРАБЛЬ', POINT(44.001, 35.333), 'АКТИВЕН'),
(6, 'ПОДЛОДКА', POINT(44.211, 35.555), 'АКТИВЕН');

-- Обновление последовательности для источников
SELECT setval('data_source_source_id_seq', (SELECT MAX(source_id) FROM data_source));

-- =====================================================
-- 4. ЗАПОЛНЕНИЕ ТАБЛИЦЫ ЦЕЛЬ
-- Координаты — Чёрное море
-- =====================================================
INSERT INTO target (target_id, track_number, classification, last_coordinates, confidence, status) VALUES
(1, 'К-155', 'ПОДЛОДКА_ДЭПЛ', POINT(44.120, 35.450), 0.92, 'НА_СОПРОВОЖДЕНИИ'),
(2, 'К-201', 'ПОДЛОДКА_АПЛ', POINT(44.230, 35.560), 0.88, 'НА_СОПРОВОЖДЕНИИ'),
(3, 'Н-001', 'НЕИДЕНТИФИЦИРОВАН', POINT(43.980, 35.510), 0.45, 'ПОТЕРЯН'),
(4, 'Б-044', 'БИОЛОГИЧЕСКИЙ', POINT(44.000, 35.330), 0.88, 'НА_СОПРОВОЖДЕНИИ'),
(5, 'К-312', 'НАДВОДНЫЙ_КОРАБЛЬ', POINT(44.110, 35.220), 0.95, 'НА_СОПРОВОЖДЕНИИ'),
(6, 'К-178', 'ПОДЛОДКА_ДЭПЛ', POINT(44.345, 35.675), 0.75, 'НА_СОПРОВОЖДЕНИИ');

-- Обновление последовательности для целей
SELECT setval('target_target_id_seq', (SELECT MAX(target_id) FROM target));

-- =====================================================
-- 5. ЗАПОЛНЕНИЕ ТАБЛИЦЫ СОБЫТИЕ
-- =====================================================
INSERT INTO event (event_id, source_id, operator_id, target_id, event_type, event_time, coordinates) VALUES
-- Акустические события (Чёрное море)
(1, 1, 1, 1, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 12:00:00', POINT(44.120, 35.450)),
(2, 2, 1, 2, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 12:15:00', POINT(44.230, 35.560)),
(3, 3, 2, 4, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 13:00:00', POINT(44.000, 35.330)),
(4, 1, 2, 5, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 14:30:00', POINT(44.110, 35.220)),
(5, 2, 1, 6, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 15:00:00', POINT(44.345, 35.675)),

-- События измерения среды (в т.ч. солёность воды)
(6, 1, NULL, NULL, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 12:00:00', POINT(44.123, 35.456)),
(7, 2, NULL, NULL, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 12:15:00', POINT(44.234, 35.567)),
(8, 3, NULL, NULL, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 13:00:00', POINT(44.345, 35.678)),
(9, 4, NULL, NULL, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 14:00:00', POINT(43.987, 35.512)),
(10, 5, NULL, NULL, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 14:30:00', POINT(44.001, 35.333)),
(11, 6, 2, 2, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 12:20:00', POINT(44.230, 35.560));

-- Обновление последовательности для событий
SELECT setval('event_event_id_seq', (SELECT MAX(event_id) FROM event));

-- =====================================================
-- 6. ЗАПОЛНЕНИЕ ТАБЛИЦЫ АКУСТИЧЕСКИЕ ДАННЫЕ
-- =====================================================
INSERT INTO acoustic_data (acoustic_id, event_id, signal_strength, bearing, frequency_range, estimated_source, spectrogram_data) VALUES
-- Дизельная подлодка (с гармониками)
(1, 1, 115.5, 127.3, '10-500 Гц', 'ДИЗЕЛЬНЫЙ_ДВИГАТЕЛЬ',
 '{
   "основные_частоты": [87.3, 174.6, 261.9, 349.2],
   "гармоники_обнаружены": true,
   "отношение_гармоник": [2.0, 3.0, 4.0],
   "количество_гармоник": 4,
   "длительность_сигнала": 5.67,
   "отношение_сигнал_шум": 24.5,
   "форма_спектра": "ШИРОКОПОЛОСНЫЙ",
   "импульсный_сигнал": false,
   "спектральный_центр": 87.3,
   "ширина_полосы": 85.7
 }'::jsonb),

-- Атомная подлодка (электродвигатель)
(2, 2, 108.2, 145.7, '20-300 Гц', 'ЭЛЕКТРОДВИГАТЕЛЬ',
 '{
   "основные_частоты": [50.1],
   "гармоники_обнаружены": false,
   "количество_гармоник": 0,
   "длительность_сигнала": 8.23,
   "отношение_сигнал_шум": 18.7,
   "форма_спектра": "УЗКОПОЛОСНЫЙ",
   "импульсный_сигнал": false,
   "спектральный_центр": 50.1,
   "ширина_полосы": 12.3
 }'::jsonb),

-- Биологический источник (киты)
(3, 3, 95.8, 215.4, '5-200 Гц', 'БИОЛОГИЧЕСКИЙ',
 '{
   "основные_частоты": [45.2, 67.8, 89.1],
   "гармоники_обнаружены": false,
   "количество_гармоник": 0,
   "длительность_сигнала": 12.45,
   "отношение_сигнал_шум": 15.2,
   "форма_спектра": "СЛОЖНЫЙ",
   "импульсный_сигнал": true,
   "спектральный_центр": 67.4,
   "ширина_полосы": 45.6
 }'::jsonb),

-- Надводный корабль (турбина)
(4, 4, 122.3, 89.1, '50-1000 Гц', 'ТУРБИНА',
 '{
   "основные_частоты": [120.5, 241.0, 361.5],
   "гармоники_обнаружены": true,
   "отношение_гармоник": [2.0, 3.0],
   "количество_гармоник": 3,
   "длительность_сигнала": 3.45,
   "отношение_сигнал_шум": 28.9,
   "форма_спектра": "ШИРОКОПОЛОСНЫЙ",
   "импульсный_сигнал": false,
   "спектральный_центр": 120.5,
   "ширина_полосы": 120.0
 }'::jsonb),

-- Ещё одна дизельная подлодка
(5, 5, 112.7, 178.9, '15-450 Гц', 'ДИЗЕЛЬНЫЙ_ДВИГАТЕЛЬ',
 '{
   "основные_частоты": [92.4, 184.8, 277.2],
   "гармоники_обнаружены": true,
   "отношение_гармоник": [2.0, 3.0],
   "количество_гармоник": 3,
   "длительность_сигнала": 6.12,
   "отношение_сигнал_шум": 22.1,
   "форма_спектра": "ШИРОКОПОЛОСНЫЙ",
   "импульсный_сигнал": false,
   "спектральный_центр": 92.4,
   "ширина_полосы": 78.5
 }'::jsonb);

-- Обновление последовательности для акустических данных
SELECT setval('acoustic_data_acoustic_id_seq', (SELECT MAX(acoustic_id) FROM acoustic_data));

-- =====================================================
-- 7. ЗАПОЛНЕНИЕ ТАБЛИЦЫ ДАННЫЕ СРЕДЫ
-- =====================================================
INSERT INTO environment_data (env_id, event_id, parameter_type, parameter_value, unit, measurement_depth) VALUES
-- Вертикальный профиль скорости звука (буй 1)
(1, 6, 'СКОРОСТЬ_ЗВУКА', 1532.10, 'м/с', 10.0),
(2, 6, 'СКОРОСТЬ_ЗВУКА', 1510.45, 'м/с', 50.0),
(3, 6, 'СКОРОСТЬ_ЗВУКА', 1501.20, 'м/с', 100.0),
(4, 6, 'СКОРОСТЬ_ЗВУКА', 1498.75, 'м/с', 200.0),
(5, 6, 'ТЕМПЕРАТУРА_ВОДЫ', 18.50, '°C', 10.0),
(6, 6, 'ТЕМПЕРАТУРА_ВОДЫ', 8.20, '°C', 50.0),
(7, 6, 'ТЕМПЕРАТУРА_ВОДЫ', 7.80, '°C', 200.0),
(8, 6, 'СОЛЁНОСТЬ', 35.12, 'PSU', 10.0),

-- Данные с буя 2
(9, 7, 'СКОРОСТЬ_ЗВУКА', 1528.30, 'м/с', 10.0),
(10, 7, 'СКОРОСТЬ_ЗВУКА', 1515.60, 'м/с', 50.0),
(11, 7, 'ТЕМПЕРАТУРА_ВОДЫ', 17.80, '°C', 10.0),
(12, 7, 'ТЕМПЕРАТУРА_ВОДЫ', 8.50, '°C', 50.0),
(13, 7, 'СОЛЁНОСТЬ', 35.08, 'PSU', 10.0),
(14, 7, 'СКОРОСТЬ_ТЕЧЕНИЯ', 2.34, 'узлы', NULL),
(15, 7, 'НАПРАВЛЕНИЕ_ТЕЧЕНИЯ', 215.7, 'градусы', NULL),

-- Данные с буя 3
(16, 8, 'СКОРОСТЬ_ЗВУКА', 1530.45, 'м/с', 10.0),
(17, 8, 'ТЕМПЕРАТУРА_ВОДЫ', 19.20, '°C', 10.0),
(18, 8, 'СОЛЁНОСТЬ', 35.15, 'PSU', 10.0),
(19, 8, 'ВЫСОТА_ВОЛНЫ', 4.56, 'м', NULL),
(20, 8, 'СКОРОСТЬ_ВЕТРА', 15.8, 'м/с', NULL),
(21, 8, 'НАПРАВЛЕНИЕ_ТЕЧЕНИЯ', 220.3, 'градусы', NULL),

-- Данные с корабля
(22, 9, 'ТЕМПЕРАТУРА_ВОДЫ', 16.50, '°C', NULL),
(23, 9, 'СОЛЁНОСТЬ', 35.05, 'PSU', NULL),
(24, 9, 'ВЫСОТА_ВОЛНЫ', 3.21, 'м', NULL),
(25, 9, 'АТМОСФЕРНОЕ_ДАВЛЕНИЕ', 1013.25, 'гПа', NULL),
(26, 9, 'ВИДИМОСТЬ', 12.5, 'км', NULL),

-- Данные с корабля 2 (солёность воды)
(27, 10, 'СОЛЁНОСТЬ', 35.18, 'PSU', 5.0),
(28, 10, 'ТЕМПЕРАТУРА_ВОДЫ', 17.20, '°C', 5.0);

-- Обновление последовательности для данных среды
SELECT setval('environment_data_env_id_seq', (SELECT MAX(env_id) FROM environment_data));

-- =====================================================
-- ПРОВЕРКА ДАННЫХ
-- =====================================================
DO $$
DECLARE
    role_count INTEGER;
    operator_count INTEGER;
    source_count INTEGER;
    target_count INTEGER;
    event_count INTEGER;
    acoustic_count INTEGER;
    env_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO role_count FROM role;
    SELECT COUNT(*) INTO operator_count FROM operator;
    SELECT COUNT(*) INTO source_count FROM data_source;
    SELECT COUNT(*) INTO target_count FROM target;
    SELECT COUNT(*) INTO event_count FROM event;
    SELECT COUNT(*) INTO acoustic_count FROM acoustic_data;
    SELECT COUNT(*) INTO env_count FROM environment_data;
    
    RAISE NOTICE '========================================';
    RAISE NOTICE 'БАЗА ДАННЫХ УСПЕШНО СОЗДАНА И ЗАПОЛНЕНА!';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Загружено тестовых данных:';
    RAISE NOTICE '  Ролей: %', role_count;
    RAISE NOTICE '  Операторов: %', operator_count;
    RAISE NOTICE '  Источников данных: %', source_count;
    RAISE NOTICE '  Целей: %', target_count;
    RAISE NOTICE '  Событий: %', event_count;
    RAISE NOTICE '  Акустических данных: %', acoustic_count;
    RAISE NOTICE '  Данных среды: %', env_count;
    RAISE NOTICE '========================================';
END $$;
