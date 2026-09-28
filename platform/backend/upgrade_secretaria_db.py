import os
import sqlite3

def run_migration(db_path):
    if not os.path.exists(db_path):
        print(f"Base de datos {db_path} no encontrada.")
        return

    print(f"\n--- Migrando {db_path} ---")
    conn = sqlite3.connect(db_path)
    cur = conn.cursor()

    # 1. users table
    cur.execute("PRAGMA table_info(users);")
    user_cols = [r[1] for r in cur.fetchall()]

    new_user_cols = [
        ("must_change_password", "BOOLEAN DEFAULT 0"),
        ("account_status", "VARCHAR DEFAULT 'ACTIVA'"),
        ("identity_status", "VARCHAR DEFAULT 'NO_VERIFICADA'")
    ]
    for col_name, col_def in new_user_cols:
        if col_name not in user_cols:
            try:
                cur.execute(f"ALTER TABLE users ADD COLUMN {col_name} {col_def};")
                print(f"Columna '{col_name}' agregada a users.")
            except Exception as e:
                print(f"Error agregando '{col_name}' a users: {e}")
        else:
            print(f"Columna '{col_name}' ya existe en users.")

    # 2. alumnos table
    cur.execute("PRAGMA table_info(alumnos);")
    alumno_cols = [r[1] for r in cur.fetchall()]

    new_alumno_cols = [
        ("fecha_nacimiento", "VARCHAR"),
        ("curso", "VARCHAR"),
        ("division", "VARCHAR"),
        ("turno", "VARCHAR"),
        ("estado_academico", "VARCHAR DEFAULT 'REGULAR'"),
        ("estado_cuenta", "VARCHAR DEFAULT 'SIN_ACTIVAR'"),
        ("estado_identidad", "VARCHAR DEFAULT 'NO_VERIFICADA'")
    ]
    for col_name, col_def in new_alumno_cols:
        if col_name not in alumno_cols:
            try:
                cur.execute(f"ALTER TABLE alumnos ADD COLUMN {col_name} {col_def};")
                print(f"Columna '{col_name}' agregada a alumnos.")
            except Exception as e:
                print(f"Error agregando '{col_name}' a alumnos: {e}")
        else:
            print(f"Columna '{col_name}' ya existe en alumnos.")

    # 3. audit_logs table
    cur.execute("""
    CREATE TABLE IF NOT EXISTS audit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER REFERENCES users(id),
        user_email VARCHAR,
        user_name VARCHAR,
        user_role VARCHAR,
        action VARCHAR NOT NULL,
        target_id INTEGER,
        target_dni VARCHAR,
        target_name VARCHAR,
        details TEXT,
        status VARCHAR DEFAULT 'EXITOSO',
        school_id INTEGER REFERENCES schools(id),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    """)
    print("Tabla 'audit_logs' verificada/creada.")

    # 4. Sync existing alumnos with User account status if available
    try:
        cur.execute("""
        UPDATE alumnos
        SET estado_academico = CASE 
            WHEN LOWER(estado) = 'egresado' THEN 'EGRESADO'
            WHEN LOWER(estado) IN ('inactivo', 'traspasado') THEN 'INACTIVO'
            ELSE 'REGULAR'
        END
        WHERE estado_academico IS NULL OR estado_academico = 'REGULAR';
        """)
        
        # Existing users with role alumno should default to ACTIVA if they were already created
        cur.execute("""
        UPDATE users
        SET account_status = 'ACTIVA'
        WHERE account_status IS NULL;
        """)

        # If alumno has user_id, set estado_cuenta to ACTIVA
        cur.execute("""
        UPDATE alumnos
        SET estado_cuenta = 'ACTIVA'
        WHERE user_id IS NOT NULL AND (estado_cuenta IS NULL OR estado_cuenta = 'SIN_ACTIVAR');
        """)
    except Exception as e:
        print(f"Aviso en sincronización inicial: {e}")

    conn.commit()
    conn.close()
    print(f"Migración completada exitosamente para {db_path}.")

if __name__ == "__main__":
    dbs = [
        "sistema_central.db",
        "../../sistema_example_escuela_tecnica.db"
    ]
    for d in dbs:
        p = os.path.abspath(d)
        if os.path.exists(p):
            run_migration(p)
