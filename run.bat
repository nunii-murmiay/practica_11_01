@echo off
chcp 65001 >nul
if not exist cometa.db python init_db.py
python app.py
pause
