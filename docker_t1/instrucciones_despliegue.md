# Guía de Despliegue Multi-Colegio con PostgreSQL

Esta guía detalla cómo poner en marcha el sistema SIGEN en el servidor Xeon de tu VPS, permitiendo gestionar uno o varios colegios independientes desde la misma máquina utilizando Docker y PostgreSQL.

## 1. Requisitos Previos en el Servidor
- **Docker** y **Docker Compose** instalados.
- **Python 3** (para ejecutar scripts de utilidad).

---

## 2. Estructura de Colegios y Bases de Datos
El sistema utiliza un contenedor central de **PostgreSQL** para almacenar de forma aislada las bases de datos de cada servicio.

- **Servicio PostgreSQL**: Puerto interno y externo `5432`
- **Registro Central**: Base de datos `sigen_registry` en puerto `8100`
- **Colegio 1** ("E.E.S.T N1 NUESTRA SEÑORA DEL VALLE MUÑIZ"):
  - Puerto de servicio: `8001`
  - Base de datos: `sigen_school_1`
  - Configuración base: `config/school.default.yml` (Sin dominio asignado)
  
- **Colegio 2** (Ejemplo de cómo agregar más):
  - Puerto de servicio: `8002`
  - Base de datos: `sigen_school_2`
  - Configuración: `config/schools/colegio2.yml`

Las bases de datos se crean automáticamente la primera vez que se inicia el servicio PostgreSQL mediante el script de inicialización `docker_t1/init-db.sql`.

---

## 3. Pasos para Agregar un Nuevo Colegio

Para agregar un segundo, tercer, o más colegios al servidor:

1. **Crear archivo de configuración**:
   Copia el archivo por defecto a la carpeta de escuelas:
   ```bash
   cp config/school.default.yml config/schools/colegio2.yml
   ```
   Edita `config/schools/colegio2.yml` para definir el nombre, colores, módulos activos y datos del nuevo colegio.

2. **Asegurar base de datos en Postgres**:
   Si agregas un Colegio 3 o superior, abre `docker_t1/init-db.sql` y agrega la sentencia de creación correspondiente antes de iniciar el contenedor por primera vez (o créala manualmente si Postgres ya está corriendo):
   ```sql
   CREATE DATABASE sigen_school_3;
   ```

3. **Editar `docker-compose.yml`**:
   Descomenta el bloque del template `school_2_backend` (o duplícalo si agregas más):
   ```yaml
   school_2_backend:
     build: ../platform/backend
     container_name: sigen-school2-backend
     ports:
       - "8002:8001"
     environment:
       - SCHOOL_CONFIG_PATH=/config/schools/colegio2.yml
       - DATABASE_URL=postgresql://sigen:sigen_pass@postgres:5432/sigen_school_2
     volumes:
       - backend_data:/app
       - ../config:/config
     depends_on:
       postgres:
         condition: service_healthy
     restart: unless-stopped
   ```

4. **Iniciar los servicios**:
   Levanta los nuevos contenedores:
   ```bash
   docker-compose up -d --build
   ```

---

## 4. Inicializar Base de Datos en Cero y Crear Superadmin

Cuando un contenedor arranca por primera vez, SQLAlchemy creará la estructura de tablas automáticamente en PostgreSQL. Sin embargo, la base de datos estará vacía.

Ejecuta el script de aprovisionamiento dentro del contenedor correspondiente suministrando tus credenciales:

### Para el Colegio 1 (E.E.S.T N1):
```bash
docker-compose exec school_1_backend python bootstrap_school.py /config/school.default.yml --admin-name "Alejo Garcia" --admin-email "alejogarcia.dev@gmail.com" --admin-password "AlejoG2802" --non-interactive
```

### Para el Colegio 2:
```bash
docker-compose exec school_2_backend python bootstrap_school.py /config/schools/colegio2.yml --admin-name "Alejo Garcia" --admin-email "alejogarcia.dev@gmail.com" --admin-password "AlejoG2802" --non-interactive
```

Este comando inicializará la base de datos completamente limpia (sin alumnos ni profesores de prueba) y registrará únicamente tu cuenta de Super Administrador.

---

## 5. Backups en PostgreSQL
Dado que ahora los datos se almacenan en el contenedor PostgreSQL, no se recomienda copiar los archivos directamente. Realiza respaldos regulares exportando las bases de datos:

**Hacer backup completo**:
```bash
docker exec -t sigen-postgres pg_dumpall -U sigen > backup_sigen_completo.sql
```

**Restaurar backup**:
```bash
cat backup_sigen_completo.sql | docker exec -i sigen-postgres psql -U sigen
```
