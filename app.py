"""Веб-интерфейс системы мониторинга акваторий АО «Комета»"""
import os
import json
import sqlite3
from functools import wraps
from flask import Flask, render_template, request, redirect, url_for, session, g

app = Flask(__name__)
app.secret_key = 'cometa-monitoring-secret-key-2026'
DB_PATH = os.path.join(os.path.dirname(__file__), 'cometa.db')


def get_db():
    if 'db' not in g:
        g.db = sqlite3.connect(DB_PATH)
        g.db.row_factory = sqlite3.Row
    return g.db


@app.teardown_appcontext
def close_db(e):
    db = g.pop('db', None)
    if db:
        db.close()


def login_required(f):
    @wraps(f)
    def decorated(*args, **kwargs):
        if 'operator_id' not in session:
            return redirect(url_for('login'))
        return f(*args, **kwargs)
    return decorated


def get_permissions():
    """Права текущего пользователя на основе роли"""
    if 'operator_id' not in session:
        return set()
    db = get_db()
    row = db.execute(
        'SELECT functional_permissions FROM role r JOIN operator o ON r.role_id=o.role_id WHERE o.operator_id=?',
        (session['operator_id'],)
    ).fetchone()
    if not row:
        return set()
    return set(json.loads(row[0] or '[]'))


def can_access(perm):
    """Проверка доступа: все_права даёт полный доступ"""
    perms = get_permissions()
    return 'все_права' in perms or perm in perms


@app.route('/login', methods=['GET', 'POST'])
def login():
    if request.method == 'POST':
        operator_id = request.form.get('operator_id')
        if operator_id:
            db = get_db()
            op = db.execute('SELECT o.*, r.role_name, r.security_level FROM operator o JOIN role r ON o.role_id=r.role_id WHERE o.operator_id=?',
                           (operator_id,)).fetchone()
            if op:
                session['operator_id'] = op['operator_id']
                session['operator_name'] = op['full_name']
                session['role_name'] = op['role_name']
                session['personal_number'] = op['personal_number']
                session['security_level'] = op['security_level']
                db.execute('UPDATE operator SET last_login=CURRENT_TIMESTAMP WHERE operator_id=?', (op['operator_id'],))
                db.commit()
                return redirect(url_for('dashboard'))
    db = get_db()
    operators = db.execute(
        'SELECT o.operator_id, o.full_name, o.personal_number, r.role_name FROM operator o JOIN role r ON o.role_id=r.role_id ORDER BY o.operator_id'
    ).fetchall()
    return render_template('login.html', operators=operators)


@app.route('/logout')
def logout():
    session.clear()
    return redirect(url_for('login'))


@app.route('/')
def index():
    if 'operator_id' in session:
        return redirect(url_for('dashboard'))
    return redirect(url_for('login'))


@app.route('/dashboard')
@login_required
def dashboard():
    db = get_db()
    stats = {
        'targets': db.execute('SELECT COUNT(*) FROM target').fetchone()[0],
        'events': db.execute('SELECT COUNT(*) FROM event').fetchone()[0],
        'sources': db.execute('SELECT COUNT(*) FROM data_source').fetchone()[0],
        'operators': db.execute('SELECT COUNT(*) FROM operator').fetchone()[0],
    }
    recent_events = db.execute('''
        SELECT e.event_id, e.event_type, e.event_time, ds.source_type, t.track_number
        FROM event e
        LEFT JOIN data_source ds ON e.source_id=ds.source_id
        LEFT JOIN target t ON e.target_id=t.target_id
        ORDER BY e.event_time DESC LIMIT 8
    ''').fetchall()
    event_types = db.execute(
        'SELECT event_type, COUNT(*) as cnt FROM event GROUP BY event_type'
    ).fetchall()
    target_classes = db.execute(
        'SELECT classification, COUNT(*) as cnt FROM target GROUP BY classification'
    ).fetchall()
    return render_template('dashboard.html', stats=stats, recent_events=recent_events,
                          event_types=event_types, target_classes=target_classes)


@app.route('/map')
@login_required
def map_page():
    if not (can_access('просмотр_всех_данных') or can_access('просмотр_карт') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    sources_list = db.execute('SELECT source_id, source_type, lat, lng, status FROM data_source').fetchall()
    targets_list = db.execute('SELECT target_id, track_number, classification, lat, lng, confidence, status FROM target').fetchall()
    sources_json = [{'id': s['source_id'], 'type': s['source_type'], 'lat': s['lat'], 'lng': s['lng'], 'status': s['status']} for s in sources_list]
    targets_json = [{'id': t['target_id'], 'track': t['track_number'], 'class': t['classification'],
                    'lat': t['lat'], 'lng': t['lng'], 'confidence': t['confidence'], 'status': t['status']} for t in targets_list]
    return render_template('map.html', sources=json.dumps(sources_json), targets=json.dumps(targets_json))


@app.route('/targets')
@login_required
def targets():
    if not (can_access('просмотр_всех_данных') or can_access('просмотр_карт') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    q = request.args.get('q', '').strip()
    status_filter = request.args.get('status', '')
    sql = 'SELECT * FROM target WHERE 1=1'
    params = []
    if q:
        sql += ' AND (track_number LIKE ? OR classification LIKE ?)'
        params.extend([f'%{q}%', f'%{q}%'])
    if status_filter:
        sql += ' AND status = ?'
        params.append(status_filter)
    sql += ' ORDER BY confidence DESC'
    targets_list = db.execute(sql, params).fetchall()
    return render_template('targets.html', targets=targets_list, q=q, status_filter=status_filter)


@app.route('/target/<int:target_id>')
@login_required
def target_detail(target_id):
    if not (can_access('просмотр_всех_данных') or can_access('просмотр_карт') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    t = db.execute('SELECT * FROM target WHERE target_id=?', (target_id,)).fetchone()
    if not t:
        return redirect(url_for('targets'))
    events_list = db.execute('''
        SELECT e.*, ds.source_type, o.full_name as operator_name
        FROM event e LEFT JOIN data_source ds ON e.source_id=ds.source_id
        LEFT JOIN operator o ON e.operator_id=o.operator_id
        WHERE e.target_id=? ORDER BY e.event_time DESC
    ''', (target_id,)).fetchall()
    acoustic_list = db.execute('''
        SELECT a.*, e.event_time FROM acoustic_data a
        JOIN event e ON a.event_id=e.event_id WHERE e.target_id=?
    ''', (target_id,)).fetchall()
    return render_template('target_detail.html', target=t, events=events_list, acoustic=acoustic_list)


@app.route('/events')
@login_required
def events():
    if not (can_access('просмотр_всех_данных') or can_access('просмотр_карт') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    q = request.args.get('q', '').strip()
    type_filter = request.args.get('type', '')
    sql = '''
        SELECT e.*, ds.source_type, t.track_number, t.classification, o.full_name as operator_name
        FROM event e LEFT JOIN data_source ds ON e.source_id=ds.source_id
        LEFT JOIN target t ON e.target_id=t.target_id
        LEFT JOIN operator o ON e.operator_id=o.operator_id
        WHERE 1=1
    '''
    params = []
    if q:
        sql += ''' AND (COALESCE(t.track_number,'') LIKE ? OR e.event_type LIKE ? 
               OR COALESCE(ds.source_type,'') LIKE ? OR COALESCE(o.full_name,'') LIKE ?)'''
        params.extend([f'%{q}%', f'%{q}%', f'%{q}%', f'%{q}%'])
    if type_filter:
        sql += ' AND e.event_type = ?'
        params.append(type_filter)
    sql += ' ORDER BY e.event_time DESC'
    events_list = db.execute(sql, params).fetchall()
    return render_template('events.html', events=events_list, q=q, type_filter=type_filter)


@app.route('/event/<int:event_id>', methods=['GET', 'POST'])
@login_required
def event_detail(event_id):
    if not (can_access('просмотр_всех_данных') or can_access('просмотр_карт') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    if request.method == 'POST':
        op_id = request.form.get('operator_id')
        if op_id and (can_access('назначение_треков') or can_access('управление_операторами') or can_access('все_права')):
            db.execute('UPDATE event SET operator_id=? WHERE event_id=?', (op_id, event_id))
            db.execute('UPDATE operator SET last_action=CURRENT_TIMESTAMP WHERE operator_id=?', (op_id,))
            db.commit()
        return redirect(url_for('event_detail', event_id=event_id))
    ev = db.execute('''
        SELECT e.*, ds.source_type,
               t.track_number, t.classification, t.target_id,
               o.full_name as operator_name, o.operator_id
        FROM event e LEFT JOIN data_source ds ON e.source_id=ds.source_id
        LEFT JOIN target t ON e.target_id=t.target_id
        LEFT JOIN operator o ON e.operator_id=o.operator_id
        WHERE e.event_id=?
    ''', (event_id,)).fetchone()
    if not ev:
        return redirect(url_for('events'))
    acoustic = db.execute('SELECT * FROM acoustic_data WHERE event_id=?', (event_id,)).fetchone()
    env_data = db.execute('SELECT * FROM environment_data WHERE event_id=?', (event_id,)).fetchall()
    operators_list = db.execute(
        'SELECT operator_id, full_name, personal_number FROM operator ORDER BY full_name'
    ).fetchall()
    can_assign = can_access('назначение_треков') or can_access('управление_операторами') or can_access('все_права')
    return render_template('event_detail.html', event=ev, acoustic=acoustic, env_data=env_data,
                          operators=operators_list, can_assign=can_assign)


@app.route('/sources')
@login_required
def sources():
    if not (can_access('просмотр_всех_данных') or can_access('просмотр_карт') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    q = request.args.get('q', '').strip()
    type_filter = request.args.get('type', '')
    sql = 'SELECT * FROM data_source WHERE 1=1'
    params = []
    if q:
        sql += ' AND (source_type LIKE ? OR CAST(source_id AS TEXT) LIKE ?)'
        params.extend([f'%{q}%', f'%{q}%'])
    if type_filter:
        sql += ' AND source_type = ?'
        params.append(type_filter)
    sql += ' ORDER BY source_id'
    sources_list = db.execute(sql, params).fetchall()
    return render_template('sources.html', sources=sources_list, q=q, type_filter=type_filter)


@app.route('/operators')
@login_required
def operators():
    if not (can_access('управление_операторами') or can_access('управление_пользователями') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    operators_list = db.execute('''
        SELECT o.*, r.role_name, r.security_level FROM operator o
        JOIN role r ON o.role_id=r.role_id ORDER BY o.operator_id
    ''').fetchall()
    return render_template('operators.html', operators=operators_list)


@app.route('/acoustic')
@login_required
def acoustic():
    if not (can_access('просмотр_спектрограмм') or can_access('просмотр_всех_данных') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    acoustic_list = db.execute('''
        SELECT a.*, e.event_time, ds.source_type, t.track_number
        FROM acoustic_data a
        JOIN event e ON a.event_id=e.event_id
        JOIN data_source ds ON e.source_id=ds.source_id
        LEFT JOIN target t ON e.target_id=t.target_id
        ORDER BY a.signal_strength DESC
    ''').fetchall()
    return render_template('acoustic.html', acoustic=acoustic_list)


@app.route('/acoustic/<int:acoustic_id>')
@login_required
def acoustic_detail(acoustic_id):
    if not (can_access('просмотр_спектрограмм') or can_access('просмотр_всех_данных') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    a = db.execute('''
        SELECT a.*, e.event_time, e.event_id, ds.source_type, t.track_number
        FROM acoustic_data a
        JOIN event e ON a.event_id=e.event_id
        JOIN data_source ds ON e.source_id=ds.source_id
        LEFT JOIN target t ON e.target_id=t.target_id
        WHERE a.acoustic_id=?
    ''', (acoustic_id,)).fetchone()
    if not a:
        return redirect(url_for('acoustic'))
    spectrogram = json.loads(a['spectrogram_data'] or '{}')
    return render_template('acoustic_detail.html', acoustic=a, spectrogram=spectrogram)


@app.route('/profile')
@login_required
def profile():
    db = get_db()
    op = db.execute('''
        SELECT o.*, r.role_name, r.security_level, r.description as role_description, r.functional_permissions
        FROM operator o JOIN role r ON o.role_id=r.role_id WHERE o.operator_id=?
    ''', (session['operator_id'],)).fetchone()
    if not op:
        return redirect(url_for('dashboard'))
    perms = json.loads(op['functional_permissions'] or '[]')
    return render_template('profile.html', operator=op, permissions=perms)


@app.route('/environment')
@login_required
def environment():
    if not (can_access('просмотр_всех_данных') or can_access('все_права')):
        return render_template('access_denied.html'), 403
    db = get_db()
    env_list = db.execute('''
        SELECT env.*, e.event_time, ds.source_type FROM environment_data env
        JOIN event e ON env.event_id=e.event_id
        JOIN data_source ds ON e.source_id=ds.source_id
        ORDER BY env.env_id
    ''').fetchall()
    return render_template('environment.html', env=env_list)


if __name__ == '__main__':
    if not os.path.exists(DB_PATH):
        from init_db import init_db
        init_db()
    app.run(debug=True, port=5000)
