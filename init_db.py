"""Инициализация SQLite БД с тестовыми данными системы мониторинга Комета"""
import sqlite3
import json
import os

DB_PATH = os.path.join(os.path.dirname(__file__), 'cometa.db')

def init_db():
    conn = sqlite3.connect(DB_PATH)
    c = conn.cursor()

    # Таблицы
    c.executescript('''
    CREATE TABLE IF NOT EXISTS role (
        role_id INTEGER PRIMARY KEY AUTOINCREMENT,
        role_name TEXT UNIQUE NOT NULL,
        security_level TEXT NOT NULL,
        functional_permissions TEXT NOT NULL DEFAULT '[]',
        description TEXT
    );

    CREATE TABLE IF NOT EXISTS operator (
        operator_id INTEGER PRIMARY KEY AUTOINCREMENT,
        personal_number TEXT UNIQUE NOT NULL,
        full_name TEXT NOT NULL,
        role_id INTEGER REFERENCES role(role_id),
        last_login TEXT,
        last_action TEXT,
        certification_expiry TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS data_source (
        source_id INTEGER PRIMARY KEY AUTOINCREMENT,
        source_type TEXT NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        status TEXT NOT NULL DEFAULT 'АКТИВЕН',
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        last_activity TEXT
    );

    CREATE TABLE IF NOT EXISTS target (
        target_id INTEGER PRIMARY KEY AUTOINCREMENT,
        track_number TEXT UNIQUE NOT NULL,
        classification TEXT NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        confidence REAL NOT NULL,
        status TEXT NOT NULL DEFAULT 'НА_СОПРОВОЖДЕНИИ',
        last_updated TEXT DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS event (
        event_id INTEGER PRIMARY KEY AUTOINCREMENT,
        source_id INTEGER REFERENCES data_source(source_id),
        operator_id INTEGER REFERENCES operator(operator_id),
        target_id INTEGER REFERENCES target(target_id),
        event_type TEXT NOT NULL,
        event_time TEXT DEFAULT CURRENT_TIMESTAMP,
        lat REAL NOT NULL,
        lng REAL NOT NULL
    );

    CREATE TABLE IF NOT EXISTS acoustic_data (
        acoustic_id INTEGER PRIMARY KEY AUTOINCREMENT,
        event_id INTEGER UNIQUE REFERENCES event(event_id),
        signal_strength REAL NOT NULL,
        bearing REAL NOT NULL,
        frequency_range TEXT NOT NULL,
        estimated_source TEXT NOT NULL,
        spectrogram_data TEXT NOT NULL DEFAULT '{}'
    );

    CREATE TABLE IF NOT EXISTS environment_data (
        env_id INTEGER PRIMARY KEY AUTOINCREMENT,
        event_id INTEGER NOT NULL REFERENCES event(event_id),
        parameter_type TEXT NOT NULL,
        parameter_value REAL NOT NULL,
        unit TEXT NOT NULL,
        measurement_depth REAL
    );
    ''')

    # Очистка
    for t in ['environment_data', 'acoustic_data', 'event', 'target', 'data_source', 'operator', 'role']:
        c.execute(f'DELETE FROM {t}')

    # Роли
    roles = [
        (1, 'ГИДРОАКУСТИК', 'СЕКРЕТНО', json.dumps(["просмотр_спектрограмм", "базовая_классификация", "просмотр_карт"]),
         'Оператор гидроакустики'),
        (2, 'АНАЛИТИК', 'ОВ', json.dumps(["просмотр_всех_данных", "полная_классификация", "назначение_треков"]),
         'Аналитик сектора'),
        (3, 'КОМАНДИР_СМЕНЫ', 'ОВ', json.dumps(["все_права", "управление_операторами", "принятие_решений"]),
         'Командир смены'),
        (4, 'СИСТЕМНЫЙ_АДМИНИСТРАТОР', 'ДСП', json.dumps(["системное_администрирование", "управление_пользователями"]),
         'Системный администратор'),
    ]
    c.executemany('INSERT INTO role VALUES (?,?,?,?,?)', roles)

    # Операторы
    operators = [
        (1, 'ВС-001-2024', 'Иванов Иван Иванович', 1, None, None, '2026-12-31', None),
        (2, 'ВС-002-2024', 'Петров Петр Петрович', 2, None, None, '2026-12-31', None),
        (3, 'ВС-003-2024', 'Сидоров Алексей Владимирович', 3, None, None, '2026-12-31', None),
        (4, 'ВС-004-2024', 'Козлова Мария Сергеевна', 1, None, None, '2026-12-31', None),
        (5, 'ВС-005-2024', 'Смирнов Дмитрий Анатольевич', 2, None, None, '2026-12-31', None),
        (6, 'ВС-006-2024', 'Волков Андрей Николаевич', 4, None, None, '2027-12-31', None),
    ]
    c.executemany('INSERT INTO operator VALUES (?,?,?,?,?,?,?,?)', operators)

    # Источники (только БУЙ, КОРАБЛЬ, ПОДЛОДКА) — координаты Чёрное море
    sources = [
        (1, 'БУЙ', 44.123, 35.456, 'АКТИВЕН'),
        (2, 'БУЙ', 44.234, 35.567, 'АКТИВЕН'),
        (3, 'БУЙ', 44.345, 35.678, 'АКТИВЕН'),
        (4, 'КОРАБЛЬ', 43.987, 35.512, 'АКТИВЕН'),
        (5, 'КОРАБЛЬ', 44.001, 35.333, 'АКТИВЕН'),
        (6, 'ПОДЛОДКА', 44.211, 35.555, 'АКТИВЕН'),
    ]
    c.executemany('INSERT INTO data_source(source_id, source_type, lat, lng, status) VALUES (?,?,?,?,?)', sources)

    # Цели (координаты Чёрное море)
    targets = [
        (1, 'К-155', 'ПОДЛОДКА_ДЭПЛ', 44.120, 35.450, 0.92, 'НА_СОПРОВОЖДЕНИИ', '2026-02-03 12:00:00'),
        (2, 'К-201', 'ПОДЛОДКА_АПЛ', 44.230, 35.560, 0.88, 'НА_СОПРОВОЖДЕНИИ', '2026-02-03 12:15:00'),
        (3, 'Н-001', 'НЕИДЕНТИФИЦИРОВАН', 43.980, 35.510, 0.45, 'ПОТЕРЯН', '2026-02-03 12:00:00'),
        (4, 'Б-044', 'БИОЛОГИЧЕСКИЙ', 44.000, 35.330, 0.88, 'НА_СОПРОВОЖДЕНИИ', '2026-02-03 13:00:00'),
        (5, 'К-312', 'НАДВОДНЫЙ_КОРАБЛЬ', 44.110, 35.220, 0.95, 'НА_СОПРОВОЖДЕНИИ', '2026-02-03 14:30:00'),
        (6, 'К-178', 'ПОДЛОДКА_ДЭПЛ', 44.345, 35.675, 0.75, 'НА_СОПРОВОЖДЕНИИ', '2026-02-03 15:00:00'),
    ]
    c.executemany('INSERT INTO target VALUES (?,?,?,?,?,?,?,?)', targets)

    # События (координаты Чёрное море)
    events = [
        (1, 1, 1, 1, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 12:00:00', 44.120, 35.450),
        (2, 2, 1, 2, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 12:15:00', 44.230, 35.560),
        (3, 3, 2, 4, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 13:00:00', 44.000, 35.330),
        (4, 1, 2, 5, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 14:30:00', 44.110, 35.220),
        (5, 2, 1, 6, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 15:00:00', 44.345, 35.675),
        (6, 1, None, None, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 12:00:00', 44.123, 35.456),
        (7, 2, None, None, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 12:15:00', 44.234, 35.567),
        (8, 3, None, None, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 13:00:00', 44.345, 35.678),
        (9, 4, None, None, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 14:00:00', 43.987, 35.512),
        (10, 5, None, None, 'ИЗМЕРЕНИЕ_СРЕДЫ', '2026-02-03 14:30:00', 44.001, 35.333),
        (11, 6, 2, 2, 'АКУСТИЧЕСКОЕ_ОБНАРУЖЕНИЕ', '2026-02-03 12:20:00', 44.230, 35.560),
    ]
    c.executemany('INSERT INTO event VALUES (?,?,?,?,?,?,?,?)', events)

    # Акустические данные
    spectrogram = lambda d: json.dumps(d)
    acoustic = [
        (1, 1, 115.5, 127.3, '10-500 Гц', 'ДИЗЕЛЬНЫЙ_ДВИГАТЕЛЬ', spectrogram({"основные_частоты": [87.3, 174.6], "гармоники_обнаружены": True})),
        (2, 2, 108.2, 145.7, '20-300 Гц', 'ЭЛЕКТРОДВИГАТЕЛЬ', spectrogram({"основные_частоты": [50.1], "гармоники_обнаружены": False})),
        (3, 3, 95.8, 215.4, '5-200 Гц', 'БИОЛОГИЧЕСКИЙ', spectrogram({"основные_частоты": [45.2, 67.8]})),
        (4, 4, 122.3, 89.1, '50-1000 Гц', 'ТУРБИНА', spectrogram({"основные_частоты": [120.5, 241.0]})),
        (5, 5, 112.7, 178.9, '15-450 Гц', 'ДИЗЕЛЬНЫЙ_ДВИГАТЕЛЬ', spectrogram({"основные_частоты": [92.4, 184.8]})),
    ]
    c.executemany('INSERT INTO acoustic_data VALUES (?,?,?,?,?,?,?)', acoustic)

    # Данные среды (солёность воды и др.)
    env = [
        (1, 6, 'СКОРОСТЬ_ЗВУКА', 1532.10, 'м/с', 10.0),
        (2, 6, 'ТЕМПЕРАТУРА_ВОДЫ', 18.50, '°C', 10.0),
        (3, 6, 'СОЛЁНОСТЬ', 35.12, 'PSU', 10.0),
        (4, 7, 'СКОРОСТЬ_ЗВУКА', 1528.30, 'м/с', 10.0),
        (5, 7, 'СОЛЁНОСТЬ', 35.08, 'PSU', 10.0),
        (6, 8, 'СОЛЁНОСТЬ', 35.15, 'PSU', 10.0),
        (7, 9, 'ТЕМПЕРАТУРА_ВОДЫ', 16.50, '°C', None),
        (8, 9, 'СОЛЁНОСТЬ', 35.05, 'PSU', None),
        (9, 10, 'СОЛЁНОСТЬ', 35.18, 'PSU', 5.0),
    ]
    c.executemany('INSERT INTO environment_data VALUES (?,?,?,?,?,?)', env)

    conn.commit()
    conn.close()
    print('База данных cometa.db создана и заполнена!')

if __name__ == '__main__':
    init_db()
