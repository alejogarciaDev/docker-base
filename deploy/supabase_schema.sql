-- 1. Crear tabla de Escuelas
CREATE TABLE IF NOT EXISTS public.schools (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    domain TEXT UNIQUE NOT NULL,
    school_type TEXT DEFAULT 'Tecnica',
    is_active BOOLEAN DEFAULT true,
    api_url TEXT,
    primary_color TEXT DEFAULT '#003366',
    secondary_color TEXT DEFAULT '#cc9900',
    logo_url TEXT,
    modules JSONB DEFAULT '{"panol": true, "campus": true, "alumnos": true}'::jsonb,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Habilitar RLS en schools
ALTER TABLE public.schools ENABLE ROW LEVEL SECURITY;

-- Crear política de lectura pública para escuelas
CREATE POLICY "Permitir lectura pública de escuelas" 
ON public.schools FOR SELECT 
USING (true);

-- 2. Crear tabla de Perfiles de Usuario vinculada a Auth
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID REFERENCES auth.users ON DELETE CASCADE PRIMARY KEY,
    name TEXT NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('alumno', 'profesor', 'panolero', 'oficina_alumnos', 'admin', 'superadmin')),
    school_id INT REFERENCES public.schools(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Habilitar RLS en profiles
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Crear políticas para profiles
CREATE POLICY "Permitir lectura de perfiles propios" 
ON public.profiles FOR SELECT 
TO authenticated 
USING (auth.uid() = id);

CREATE POLICY "Permitir actualizar perfil propio" 
ON public.profiles FOR UPDATE 
TO authenticated 
USING (auth.uid() = id);

-- 3. Trigger para crear automáticamente el perfil tras el registro en Auth
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, name, role, school_id)
    VALUES (
        new.id,
        COALESCE(new.raw_user_meta_data->>'name', 'Usuario Nuevo'),
        COALESCE(new.raw_user_meta_data->>'role', 'alumno'),
        (new.raw_user_meta_data->>'school_id')::int
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 4. Insertar Datos de Prueba (Escuela de Ejemplo)
INSERT INTO public.schools (name, domain, api_url, primary_color, secondary_color, modules)
VALUES (
    'E.E.S.T. N°1 Nuestra Señora del Valle',
    'tecnica1.edu.ar',
    'http://127.0.0.1:8001',
    '#1E3A8A',
    '#F59E0B',
    '{"panol": true, "campus": true, "alumnos": true, "notificaciones": true}'
)
ON CONFLICT (domain) DO UPDATE 
SET name = EXCLUDED.name,
    api_url = EXCLUDED.api_url,
    primary_color = EXCLUDED.primary_color,
    secondary_color = EXCLUDED.secondary_color,
    modules = EXCLUDED.modules;

-- 5. Migraciones para bases de datos existentes
ALTER TABLE public.schools ADD COLUMN IF NOT EXISTS school_type TEXT DEFAULT 'Tecnica';
ALTER TABLE public.schools ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true;
