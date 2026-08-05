# SIGEN - Sistema Integral de Gestión Educativa Multi-escuela

**SIGEN** es un sistema modular de gestión educativa diseñado para administrar múltiples escuelas desde una plataforma unificada. Cada escuela tiene su propia configuración YAML, base de datos y experiencia de marca personalizada.

---

## Arquitectura

```
sistema multiinstitucional/
├── config/              # Configuración YAML por escuela
│   ├── school.default.yml          # Plantilla por defecto
│   └── schools/                    # Configuraciones individuales
├── central-registry/    # Registro central de escuelas (FastAPI)
├── platform/            # Plataforma principal
│   ├── backend/         # API REST (FastAPI)
│   └── frontend/        # Frontend web (Express + HTML/CSS/JS)
└── deploy/              # Scripts de despliegue
```

### Componentes

- **Config YAML**: Cada escuela tiene un archivo `.yml` en `config/schools/` con su identidad visual, módulos habilitados, roles, dashboards y configuración de base de datos.
- **Central Registry**: Servicio FastAPI en puerto `8100` que lleva el registro de todas las escuelas del ecosistema.
- **Platform Backend**: API REST FastAPI en puerto `8001` que sirve a una escuela específica, cargando su configuración YAML.
- **Platform Frontend**: Servidor Express en puerto `3000` que sirve los HTML/CSS/JS.

---

## Configuración de escuela

Cada escuela se define con un archivo YAML en `config/schools/{school_id}.yml`. Ejemplo:

```yaml
school:
  name: "E.E.S.T. N°1 Nuestra Señora del Valle"
  domain: "tecnica1.edu.ar"
  modules:
    panol: true
    campus: true
    alumnos: true
  # ... más opciones
database:
  url: "sqlite:///./sistema.db"
```

El loader en `config/loader.py` parsea estos archivos y expone la configuración a través de `SchoolConfig`.

---

## Cómo agregar una nueva escuela

Usa el script `setup_school.py`:

```bash
python deploy/setup_school.py tecnica2 --name "EEST N°2" --domain "tecnica2.edu.ar" --primary-color "#2c3e50" --secondary-color "#e74c3c"
```

Opcional: registrarla en el registry central:

```bash
python deploy/setup_school.py tecnica2 --name "EEST N°2" --domain "tecnica2.edu.ar" --registry-url "http://127.0.0.1:8100"
```

---

## Cómo ejecutar

### Backend (plataforma de una escuela)

```powershell
cd platform\backend
$env:SCHOOL_CONFIG_PATH="..\..\config\schools\example_escuela_tecnica.yml"
python run.py
```

O usando el script principal:

```powershell
.\run.ps1 -SchoolId "example_escuela_tecnica"
```

El backend corre en `http://127.0.0.1:8001`.

### Frontend

```powershell
cd platform\frontend
npm install
npm start
```

El frontend corre en `http://localhost:3000`.

### Central Registry

```powershell
cd central-registry
pip install -r requirements.txt
python -m uvicorn app.main:app --port 8100
```

O con Docker:

```powershell
cd deploy
docker-compose up registry
```

### Seed de datos

```powershell
cd platform\backend
python seed.py
```

Crea roles, permisos, un admin (`admin@school.edu` / `admin123`) y materias base.

---

## Variables de entorno

| Variable | Descripción | Default |
|---|---|---|
| `SCHOOL_CONFIG_PATH` | Ruta al YAML de configuración | - |
| `SCHOOL_ID` | ID de escuela (busca en `config/schools/{id}.yml`) | - |
| `DATABASE_URL` | URL de base de datos | desde YAML |
| `SECRET_KEY` | Clave para JWT | `sigen_clave_secreta_cambiar_en_produccion` |
| `TOKEN_EXPIRE_MINUTES` | Expiración del token JWT | `60` |
| `PORT` | Puerto del backend | `8001` |
| `REGISTRY_DATABASE_URL` | URL de BD del registry | `sqlite:///./registry.db` |

---

## Endpoints de la API

### Auth
- `POST /auth/login` - Iniciar sesión
- `POST /auth/token` - Obtener token JWT (OAuth2)
- `GET /auth/mis-dashboards` - Dashboards del usuario

### School Config
- `GET /school/config` - Configuración de la escuela activa
- `POST /school/config/reload` - Recargar configuración

### Users
- `GET /users` - Listar usuarios
- `POST /users` - Crear usuario
- `GET /users/{id}` - Obtener usuario
- `DELETE /users/{id}` - Eliminar usuario
- `PUT /users/{id}/role` - Cambiar rol

### Roles
- `GET /roles` - Listar roles
- `POST /roles` - Crear rol
- `DELETE /roles/{id}` - Eliminar rol

### Permissions
- `GET /permissions` - Listar permisos
- `POST /permissions` - Crear permiso
- `POST /permissions/assign` - Asignar permisos

### Pañol
- `GET /categories` - Listar categorías
- `POST /categories` - Crear categoría
- `GET /loans` - Listar préstamos
- `POST /loans` - Crear préstamo
- `POST /loans/{id}/return` - Devolver préstamo
- `GET /orders` - Listar pedidos
- `POST /orders` - Crear pedido

### Académico
- `GET /alumnos` - Listar alumnos
- `POST /alumnos` - Crear alumno
- `GET /materias` - Listar materias
- `POST /materias` - Crear materia
- `POST /archivos/upload` - Subir archivo

### Campus Virtual
- `GET /campus/tareas` - Listar tareas
- `POST /campus/tareas` - Crear tarea
- `GET /campus/entregas` - Listar entregas
- `GET /campus/materiales` - Listar materiales

### Notificaciones
- `GET /notifications` - Listar notificaciones
- `GET /notifications/count` - Contar no leídas
- `POST /notifications/{id}/read` - Marcar como leída

### Health
- `GET /health` - Estado del servicio

---

## Módulos

Cada escuela puede habilitar/deshabilitar módulos en su YAML:

- `panol` - Gestión de pañol (préstamos, pedidos, categorías)
- `campus` - Campus virtual (tareas, entregas, materiales)
- `alumnos` - Gestión de alumnos
- `materias` - Gestión de materias
- `archivos` - Subida y gestión de archivos
- `notificaciones` - Sistema de notificaciones

---

## Licencia

Uso interno - Sistema de Gestión Educativa Multi-escuela
