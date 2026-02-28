# Отчёт о проверке и совместимости с БД

## Соответствие PostgreSQL → SQLite

| PostgreSQL (cometa_monitoring.sql) | SQLite (init_db.py) | Статус |
|-----------------------------------|---------------------|--------|
| `coordinates POINT`               | `lat REAL, lng REAL` | ✓ Адаптировано |
| `last_coordinates POINT`          | `lat REAL, lng REAL` | ✓ Адаптировано |
| `JSONB`                           | `TEXT` с JSON       | ✓ Адаптировано |
| `BIGSERIAL`                       | `INTEGER AUTOINCREMENT` | ✓ |
| `TIMESTAMP`                       | `TEXT`              | ✓ |

## Таблицы и колонки

- **role**: role_id, role_name, security_level, functional_permissions, description ✓
- **operator**: operator_id, personal_number, full_name, role_id, last_login, last_action, certification_expiry, created_at ✓
- **data_source**: source_id, source_type, lat, lng, status, created_at, last_activity ✓
- **target**: target_id, track_number, classification, lat, lng, confidence, status, last_updated ✓
- **event**: event_id, source_id, operator_id, target_id, event_type, event_time, lat, lng ✓
- **acoustic_data**: acoustic_id, event_id, signal_strength, bearing, frequency_range, estimated_source, spectrogram_data ✓
- **environment_data**: env_id, event_id, parameter_type, parameter_value, unit, measurement_depth ✓

## Исправленные замечания

1. **event_detail**: ссылка на цель показывается только при `event.target_id` (защита от NULL)
2. **events search**: COALESCE для NULL в LEFT JOIN при поиске (события без цели теперь находятся)
3. **dashboard**: пустые графики не вызывают ошибку, отображается «Нет данных»

## Запуск проверки

```
python check_db.py
```
или двойной клик по `check_db.bat`
