import os
import sqlite3
import sys

def migrate_database(db_path):
    print(f"Migrando base de datos: {db_path}")
    if not os.path.exists(db_path):
        print(f"El archivo {db_path} no existe. Omitiendo.")
        return

    conn = sqlite3.connect(db_path)
    cursor = conn.cursor()

    try:
        # 1. Crear tabla de escuelas
        cursor.execute("""
        CREATE TABLE IF NOT EXISTS schools (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name VARCHAR(200) NOT NULL,
            domain VARCHAR(200) UNIQUE NOT NULL,
            school_type VARCHAR(50) DEFAULT 'Tecnica',
            primary_color VARCHAR(7) DEFAULT '#003366',
            secondary_color VARCHAR(7) DEFAULT '#cc9900',
            logo_url VARCHAR(500),
            is_active BOOLEAN DEFAULT 1,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
        """)
        print("- Tabla 'schools' creada o ya existente.")

        # Check which tables exist
        cursor.execute("SELECT name FROM sqlite_master WHERE type='table';")
        existing_tables = [row[0] for row in cursor.fetchall()]

        # 2. Agregar school_id y datos adicionales a users
        if "users" in existing_tables:
            try:
                cursor.execute("ALTER TABLE users ADD COLUMN school_id INTEGER REFERENCES schools(id);")
                print("- Columna 'school_id' agregada a 'users'.")
            except sqlite3.OperationalError as e:
                if "duplicate column name" in str(e).lower() or "already exists" in str(e).lower():
                    print("- Columna 'school_id' ya existe en 'users'.")
                else:
                    raise e

            # Agregar dni, domicilio, fecha_nacimiento, accepted_terms
            for col, col_type in [("dni", "VARCHAR"), ("domicilio", "VARCHAR"), ("fecha_nacimiento", "VARCHAR"), ("accepted_terms", "BOOLEAN DEFAULT 0")]:
                try:
                    cursor.execute(f"ALTER TABLE users ADD COLUMN {col} {col_type};")
                    print(f"- Columna '{col}' agregada a 'users'.")
                except sqlite3.OperationalError as e:
                    if "duplicate column name" in str(e).lower() or "already exists" in str(e).lower():
                        print(f"- Columna '{col}' ya existe en 'users'.")
                    else:
                        raise e
        else:
            print("- Tabla 'users' no existe. Saltando migración de esta tabla.")

        # 3. Agregar school_id y estado a alumnos
        if "alumnos" in existing_tables:
            try:
                cursor.execute("ALTER TABLE alumnos ADD COLUMN school_id INTEGER REFERENCES schools(id);")
                print("- Columna 'school_id' agregada a 'alumnos'.")
            except sqlite3.OperationalError as e:
                if "duplicate column name" in str(e).lower() or "already exists" in str(e).lower():
                    print("- Columna 'school_id' ya existe en 'alumnos'.")
                else:
                    raise e

            try:
                cursor.execute("ALTER TABLE alumnos ADD COLUMN estado VARCHAR DEFAULT 'Activo';")
                print("- Columna 'estado' agregada a 'alumnos'.")
            except sqlite3.OperationalError as e:
                if "duplicate column name" in str(e).lower() or "already exists" in str(e).lower():
                    print("- Columna 'estado' ya existe en 'alumnos'.")
                else:
                    raise e
        else:
            print("- Tabla 'alumnos' no existe. Saltando migración de esta tabla.")

        # 4. Reconstruir tabla cursos para remover constraint UNIQUE en nombre y agregar school_id
        if "cursos" in existing_tables:
            cursor.execute("PRAGMA table_info(cursos);")
            columns = [row[1] for row in cursor.fetchall()]
            if "school_id" not in columns:
                print("- Reconstruyendo tabla 'cursos'...")
                cursor.execute("ALTER TABLE cursos RENAME TO cursos_old;")
                cursor.execute("""
                CREATE TABLE cursos (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    nombre VARCHAR NOT NULL,
                    turno VARCHAR NOT NULL,
                    anio VARCHAR,
                    division VARCHAR,
                    preceptor_principal_id INTEGER REFERENCES users(id),
                    school_id INTEGER REFERENCES schools(id),
                    UNIQUE(school_id, nombre)
                );
                """)
                # Find column intersection
                cursor.execute("PRAGMA table_info(cursos_old);")
                old_columns = [row[1] for row in cursor.fetchall()]
                target_columns = ["id", "nombre", "turno", "anio", "division", "preceptor_principal_id"]
                valid_columns = [col for col in target_columns if col in old_columns]
                
                cols_str = ", ".join(valid_columns)
                cursor.execute(f"""
                INSERT INTO cursos ({cols_str})
                SELECT {cols_str} FROM cursos_old;
                """)
                cursor.execute("DROP TABLE cursos_old;")
                print("- Tabla 'cursos' reconstruida con éxito.")
            else:
                print("- Tabla 'cursos' ya tiene la estructura migrada.")
        else:
            print("- Tabla 'cursos' no existe. Saltando migración de esta tabla.")

        # 5. Reconstruir tabla materias para remover constraint UNIQUE en nombre y agregar school_id
        if "materias" in existing_tables:
            cursor.execute("PRAGMA table_info(materias);")
            columns = [row[1] for row in cursor.fetchall()]
            if "school_id" not in columns:
                print("- Reconstruyendo tabla 'materias'...")
                cursor.execute("ALTER TABLE materias RENAME TO materias_old;")
                cursor.execute("""
                CREATE TABLE materias (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    nombre VARCHAR,
                    descripcion VARCHAR,
                    profesor_id INTEGER REFERENCES profesores(id),
                    school_id INTEGER REFERENCES schools(id),
                    curso VARCHAR,
                    tipo VARCHAR NOT NULL DEFAULT 'aula',
                    UNIQUE(school_id, nombre)
                );
                """)
                # Find column intersection
                cursor.execute("PRAGMA table_info(materias_old);")
                old_columns = [row[1] for row in cursor.fetchall()]
                target_columns = ["id", "nombre", "descripcion", "profesor_id", "curso", "tipo"]
                valid_columns = [col for col in target_columns if col in old_columns]
                
                cols_str = ", ".join(valid_columns)
                cursor.execute(f"""
                INSERT INTO materias ({cols_str})
                SELECT {cols_str} FROM materias_old;
                """)
                cursor.execute("DROP TABLE materias_old;")
                print("- Tabla 'materias' reconstruida con éxito.")
            else:
                print("- Tabla 'materias' ya tiene la estructura migrada.")
        else:
            print("- Tabla 'materias' no existe. Saltando migración de esta tabla.")

        # 6. Agregar school_id a profesores
        if "profesores" in existing_tables:
            try:
                cursor.execute("ALTER TABLE profesores ADD COLUMN school_id INTEGER REFERENCES schools(id);")
                print("- Columna 'school_id' agregada a 'profesores'.")
            except sqlite3.OperationalError as e:
                if "duplicate column name" in str(e).lower() or "already exists" in str(e).lower():
                    print("- Columna 'school_id' ya existe en 'profesores'.")
                else:
                    raise e
        else:
            print("- Tabla 'profesores' no existe. Saltando migración de esta tabla.")

        # Asegurar escuela por defecto
        cursor.execute("SELECT id FROM schools LIMIT 1;")
        row = cursor.fetchone()
        if not row:
            cursor.execute("""
            INSERT INTO schools (name, domain, school_type, primary_color, secondary_color)
            VALUES ('E.E.S.T N1 NUESTRA SEÑORA DEL VALLE MUÑIZ', '', 'Tecnica', '#003366', '#cc9900');
            """)
            default_school_id = cursor.lastrowid
            print(f"- Escuela por defecto creada (ID: {default_school_id}).")
        else:
            default_school_id = row[0]

        # Actualizar registros existentes para asociarlos a la escuela por defecto
        if "users" in existing_tables:
            cursor.execute("UPDATE users SET school_id = ? WHERE school_id IS NULL;", (default_school_id,))
        if "alumnos" in existing_tables:
            cursor.execute("UPDATE alumnos SET school_id = ? WHERE school_id IS NULL;", (default_school_id,))
        if "cursos" in existing_tables:
            cursor.execute("UPDATE cursos SET school_id = ? WHERE school_id IS NULL;", (default_school_id,))
        if "materias" in existing_tables:
            cursor.execute("UPDATE materias SET school_id = ? WHERE school_id IS NULL;", (default_school_id,))
        if "profesores" in existing_tables:
            cursor.execute("UPDATE profesores SET school_id = ? WHERE school_id IS NULL;", (default_school_id,))
        print(f"- Registros asociados a escuela default ID: {default_school_id}")

        conn.commit()
        print("Migración completada exitosamente.")
    except Exception as e:
        conn.rollback()
        print(f"Error durante la migración: {e}")
        raise e
    finally:
        conn.close()

if __name__ == "__main__":
    dbs_to_migrate = [
        "sistema.db",
        "sistema_example_escuela_tecnica.db",
        "sistema_mi-escuela_edu_ar.db"
    ]
    for db in dbs_to_migrate:
        if os.path.exists(db):
            migrate_database(db)
        else:
            # Intentar ruta relativa desde platform/backend
            rel_path = os.path.join(os.path.dirname(__file__), db)
            if os.path.exists(rel_path):
                migrate_database(rel_path)
