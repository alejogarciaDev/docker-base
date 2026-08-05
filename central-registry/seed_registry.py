import hashlib
from app.database import Base, engine, SessionLocal
from app.models import RegisteredSchool, CentralUser

Base.metadata.create_all(bind=engine)
db = SessionLocal()

def get_password_hash(password: str) -> str:
    return hashlib.sha256(password.encode('utf-8')).hexdigest()

try:
    # 1. Registrar Escuela 1 si no existe
    school1 = db.query(RegisteredSchool).filter(RegisteredSchool.name == "E.E.S.T N1 NUESTRA SEÑORA DEL VALLE MUÑIZ").first()
    if not school1:
        school1 = RegisteredSchool(
            name="E.E.S.T N1 NUESTRA SEÑORA DEL VALLE MUÑIZ",
            short_name="EEST N1",
            slogan="Educacion y Tecnologia",
            domain="",
            primary_color="#003366",
            secondary_color="#cc9900",
            address="Muñiz",
            is_active=True,
            is_verified=True,
            api_url="http://127.0.0.1:8001",
            school_type="Tecnica",
            config_file="school.default.yml"
        )
        db.add(school1)
        db.flush()
        print("[SUCCESS] Escuela principal registrada en el registry.")
    else:
        print("[INFO] Escuela principal ya existe en el registry.")

    # 2. Registrar Súper Administrador
    superadmin = db.query(CentralUser).filter(CentralUser.email == "alejogarcia.dev@gmail.com").first()
    if not superadmin:
        superadmin = CentralUser(
            email="alejogarcia.dev@gmail.com",
            password_hash=get_password_hash("AlejoG2802"),
            name="Alejo Garcia",
            role="superadmin",
            school_id=None,
            is_active=True
        )
        db.add(superadmin)
        print("[SUCCESS] Super Administrador 'alejogarcia.dev@gmail.com' creado.")
    else:
        # Asegurar contraseña e info correcta
        superadmin.password_hash = get_password_hash("AlejoG2802")
        superadmin.name = "Alejo Garcia"
        superadmin.role = "superadmin"
        print("[INFO] Super Administrador ya existia. Credenciales actualizadas.")

    db.commit()
    print("[SUCCESS] Inicializacion del registro central completada.")

except Exception as e:
    db.rollback()
    print("[ERROR] Error al inicializar:", e)
finally:
    db.close()
