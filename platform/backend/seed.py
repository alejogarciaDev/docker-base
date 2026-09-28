import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from app.core.database import Base, engine, SessionLocal
from app.core.models import *
from app.core.school_config import get_school_config

Base.metadata.create_all(bind=engine)
db = SessionLocal()

try:
    if db.query(Materia).count() > 0:
        print("Ya hay datos, no se seedea")
        db.close()
        exit(0)

    cfg = get_school_config()
    from app.modules.users.roles.models import Role
    role_map = {}
    for role_def in cfg.roles:
        r = Role(name=role_def["name"])
        db.add(r)
        db.flush()
        role_map[role_def["name"]] = r

    permission_set = set()
    for role_def in cfg.roles:
        perms = role_def.get("permissions", [])
        if isinstance(perms, list):
            for p in perms:
                if p != "*":
                    permission_set.add(p)

    from app.modules.users.permissions.models import Permission
    perm_objects = {}
    for p_name in sorted(permission_set):
        if not db.query(Permission).filter(Permission.name == p_name).first():
            p = Permission(name=p_name)
            db.add(p)
            db.flush()
            perm_objects[p_name] = p

    for role_def in cfg.roles:
        role = role_map[role_def["name"]]
        perms = role_def.get("permissions", [])
        if perms == ["*"] or perms == "*":
            role.permissions = list(perm_objects.values()) if perm_objects else []
        else:
            for p_name in perms:
                if p_name in perm_objects:
                    role.permissions.append(perm_objects[p_name])
    db.commit()

    from app.modules.users.users.schemas import UserCreate
    from app.modules.users.users.service import create_user
    admin_role = role_map.get("admin") or role_map.get("superadmin")
    if admin_role:
        admin = UserCreate(name="Admin", email="admin@school.edu", password="admin123", role_id=admin_role.id)
        create_user(db, admin)
        print(f"Admin creado: admin@school.edu / admin123 (rol: {admin_role.name})")

    # Seed Profesor User
    prof_role = role_map.get("profesor")
    if prof_role:
        prof_user = UserCreate(name="Prof. Juan Pérez", email="profesor@school.edu", password="profesor123", role_id=prof_role.id)
        created_prof = create_user(db, prof_user)
        print(f"Profesor creado: profesor@school.edu / profesor123")

    # Seed Alumno User
    alum_role = role_map.get("alumno")
    if alum_role:
        alum_user = UserCreate(name="Carlos Gómez", email="alumno@school.edu", password="alumno123", role_id=alum_role.id)
        created_alum = create_user(db, alum_user)
        print(f"Alumno creado: alumno@school.edu / alumno123")

    # Seed Bibliotecario User
    biblio_role = role_map.get("bibliotecario")
    if biblio_role:
        biblio_user = UserCreate(name="Ana López", email="biblioteca@school.edu", password="biblioteca123", role_id=biblio_role.id)
        created_biblio = create_user(db, biblio_user)
        print(f"Bibliotecario creado: biblioteca@school.edu / biblioteca123")

    # Seed Oficina Alumnos User
    oficina_role = role_map.get("oficina_alumnos")
    if oficina_role:
        oficina_user = UserCreate(name="Marta Gómez", email="oficina@school.edu", password="oficina123", role_id=oficina_role.id)
        created_oficina = create_user(db, oficina_user)
        print(f"Oficina Alumnos creado: oficina@school.edu / oficina123")

    # Seed Preceptor User
    prec_role = role_map.get("preceptor")
    if prec_role:
        prec_user = UserCreate(name="Pedro Preceptor", email="preceptor@school.edu", password="preceptor123", role_id=prec_role.id)
        created_prec = create_user(db, prec_user)
        print(f"Preceptor creado: preceptor@school.edu / preceptor123")

    # Seed Secretaría User
    sec_role = role_map.get("secretaria")
    if sec_role:
        sec_user = UserCreate(name="Sandra Secretaria", email="secretaria@school.edu", password="secretaria123", role_id=sec_role.id)
        created_sec = create_user(db, sec_user)
        print(f"Secretaria creado: secretaria@school.edu / secretaria123")

    # Seed Pañol User
    panol_role = role_map.get("panol")
    if panol_role:
        panol_user = UserCreate(name="José Herrera", email="panol@school.edu", password="panol123", role_id=panol_role.id)
        created_panol = create_user(db, panol_user)
        print(f"Pañolero creado: panol@school.edu / panol123")

    # Seed Curso
    from app.modules.academico.cursos.models import Curso
    curso1 = Curso(nombre="1er año A", turno="Mañana", anio="1", division="A")
    db.add(curso1)
    db.flush()

    # Seed Materias
    from app.modules.academico.materias.models import Materia
    mat1 = Materia(nombre="Matematicas", descripcion="Matematicas Aplicadas", curso="1er año A")
    mat2 = Materia(nombre="Lengua", descripcion="Literatura", curso="1er año A")
    mat3 = Materia(nombre="Programacion", descripcion="Taller de Programacion", curso="1er año A")
    db.add(mat1)
    db.add(mat2)
    db.add(mat3)
    db.flush()

    # Seed Profesor details
    from app.modules.profesores.models import Profesor
    prof = Profesor(dni="12345678", nombre="Juan", apellido="Pérez", especialidad="Matemáticas y Programación", telefono="11-2233-4455", user_id=created_prof.id if prof_role else None)
    db.add(prof)
    db.flush()
    
    # Assign materias to prof
    mat1.profesor_id = prof.id
    mat3.profesor_id = prof.id

    # Seed Alumno details
    from app.modules.academico.alumnos.models import Alumno, AlumnoHistorial
    alumno = Alumno(dni="87654321", nombre="Carlos", apellido="Gómez", legajo="L-1023", folio="F-55", user_id=created_alum.id if alum_role else None)
    db.add(alumno)
    db.flush()

    # Seed AlumnoHistorial
    hist = AlumnoHistorial(alumno_id=alumno.id, anio="2026", curso="1er año A")
    db.add(hist)

    # Seed Horarios
    from app.modules.academico.horarios.models import Horario
    db.add(Horario(materia_id=mat1.id, dia_semana="Lunes", hora_inicio="07:30", hora_fin="09:30", aula="Aula 5"))
    db.add(Horario(materia_id=mat3.id, dia_semana="Miércoles", hora_inicio="09:40", hora_fin="12:00", aula="Laboratorio de Sistemas"))

    # Seed Calificaciones Académicas
    from app.modules.academico.calificaciones.models import CalificacionAcademica
    # Carlos Gómez grades
    db.add(CalificacionAcademica(alumno_id=alumno.id, materia_id=mat1.id, periodo="1° Trimestre", nota=8.5, profesor_id=created_prof.id if prof_role else 1, aprobado_preceptor=True))
    db.add(CalificacionAcademica(alumno_id=alumno.id, materia_id=mat1.id, periodo="2° Trimestre", nota=9.0, profesor_id=created_prof.id if prof_role else 1, aprobado_preceptor=False)) # pending approval

    # Seed Libros (Biblioteca)
    try:
        from app.modules.biblioteca.models import Libro
        db.add(Libro(titulo="Introducción a Python", autor="Guido van Rossum", isbn="978-3-16-148410-0", editorial="Manning", copias_totales=3, copias_disponibles=3))
        db.add(Libro(titulo="Álgebra Lineal", autor="Seymour Lipschutz", isbn="978-0-07-038007-3", editorial="McGraw-Hill", copias_totales=5, copias_disponibles=4))
        db.add(Libro(titulo="Don Quijote de la Mancha", autor="Miguel de Cervantes", isbn="978-84-206-6666-2", editorial="Alianza", copias_totales=2, copias_disponibles=2))
    except ImportError:
        print("Módulo de biblioteca no instalado o deshabilitado, omitiendo seed de libros.")

    # Seed Tramites (Oficina de alumnos)
    from app.modules.oficina_alumnos.models import Tramite
    db.add(Tramite(alumno_id=alumno.id, tipo_tramite="Constancia de Alumno Regular", fecha_solicitud="2026-06-14", estado="Pendiente", observaciones="Para presentar ante la obra social."))

    # Seed Categories (Pañol con Tipos)
    from app.modules.panol.categories.models import ToolType, Category, Tool
    
    # 1. Seed Categories
    cat_manual = Category(name="Manual")
    cat_elec = Category(name="Eléctrica")
    cat_med = Category(name="Medición")
    db.add(cat_manual)
    db.add(cat_elec)
    db.add(cat_med)
    db.flush()
    
    # 2. Seed ToolTypes
    type_dest = ToolType(name="Destornillador", category_id=cat_manual.id)
    type_mart = ToolType(name="Martillo", category_id=cat_manual.id)
    type_tala = ToolType(name="Taladro", category_id=cat_elec.id)
    type_mult = ToolType(name="Multímetro", category_id=cat_med.id)
    db.add(type_dest)
    db.add(type_mart)
    db.add(type_tala)
    db.add(type_mult)
    db.flush()
    
    # 3. Seed Tools
    db.add(Tool(name="Destornillador Phillips PH2", type_id=type_dest.id, barcode="10001", stock=12))
    db.add(Tool(name="Martillo de Peña 300g", type_id=type_mart.id, barcode="10002", stock=8))
    db.add(Tool(name="Taladro Percutor 13mm 750W", type_id=type_tala.id, barcode="20001", stock=5))
    db.add(Tool(name="Multímetro Digital Auto-rango", type_id=type_mult.id, barcode="30001", stock=10))

    db.commit()
    print("Seed completado correctamente")
    print(f"Escuela: {cfg.name}")

except Exception as e:
    db.rollback()
    print("Error:", e)
    raise
finally:
    db.close()
