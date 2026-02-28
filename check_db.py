"""Проверка БД и совместимости приложения"""
import os
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))

if not os.path.exists('cometa.db'):
    from init_db import init_db
    init_db()

import sqlite3
conn = sqlite3.connect('cometa.db')
conn.row_factory = sqlite3.Row
c = conn.cursor()
errors = []

expected_tables = {
    'role': ['role_id', 'role_name', 'security_level', 'functional_permissions', 'description'],
    'operator': ['operator_id', 'personal_number', 'full_name', 'role_id', 'last_login', 'last_action', 'certification_expiry', 'created_at'],
    'data_source': ['source_id', 'source_type', 'lat', 'lng', 'status', 'created_at', 'last_activity'],
    'target': ['target_id', 'track_number', 'classification', 'lat', 'lng', 'confidence', 'status', 'last_updated'],
    'event': ['event_id', 'source_id', 'operator_id', 'target_id', 'event_type', 'event_time', 'lat', 'lng'],
    'acoustic_data': ['acoustic_id', 'event_id', 'signal_strength', 'bearing', 'frequency_range', 'estimated_source', 'spectrogram_data'],
    'environment_data': ['env_id', 'event_id', 'parameter_type', 'parameter_value', 'unit', 'measurement_depth'],
}

for table, cols in expected_tables.items():
    try:
        info = c.execute('PRAGMA table_info(%s)' % table).fetchall()
        actual = [x[1] for x in info]
        for col in cols:
            if col not in actual:
                errors.append('%s: missing column %s' % (table, col))
    except Exception as e:
        errors.append('%s: %s' % (table, str(e)))

counts = {'target': 6, 'event': 11, 'operator': 6, 'role': 4, 'data_source': 8, 'acoustic_data': 5, 'environment_data': 7}
for tbl, expected in counts.items():
    try:
        n = c.execute('SELECT COUNT(*) FROM %s' % tbl).fetchone()[0]
        if n != expected:
            errors.append('%s: expected %d rows, got %d' % (tbl, expected, n))
    except Exception as e:
        errors.append('%s: %s' % (tbl, str(e)))

try:
    rows = c.execute('SELECT event_type, COUNT(*) as cnt FROM event GROUP BY event_type').fetchall()
    for r in rows:
        _ = r['event_type']
        _ = r['cnt']
except Exception as e:
    errors.append('event_types query: %s' % str(e))

try:
    from app import app, get_db
    with app.app_context():
        db = get_db()
        n = db.execute('SELECT COUNT(*) FROM target').fetchone()[0]
        assert n == 6
except Exception as e:
    errors.append('Flask app: %s' % str(e))

conn.close()

if errors:
    print('Ошибки:')
    for e in errors:
        print(' -', e)
    sys.exit(1)
else:
    print('OK: БД и приложение совместимы.')
