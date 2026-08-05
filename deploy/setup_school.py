#!/usr/bin/env python3
import os, sys, json, argparse, shutil
from pathlib import Path

def setup_school(school_id, name, domain, primary_color="#1a3a5c", secondary_color="#e67e22"):
    base_dir = Path(__file__).parent.parent
    config_dir = base_dir / "config" / "schools"
    config_dir.mkdir(parents=True, exist_ok=True)
    config_path = config_dir / f"{school_id}.yml"
    if config_path.exists():
        print(f"Ya existe configuracion para {school_id}")
        return
    default_path = base_dir / "config" / "school.default.yml"
    with open(default_path, "r", encoding="utf-8") as f:
        content = f.read()
    content = content.replace("Mi Escuela", name)
    content = content.replace("mi-escuela.edu.ar", domain)
    content = content.replace("#1a3a5c", primary_color)
    content = content.replace("#e67e22", secondary_color)
    with open(config_path, "w", encoding="utf-8") as f:
        f.write(content)
    print(f"Configuracion creada: {config_path}")
    data_dir = base_dir / "platform" / "backend" / "data" / school_id
    data_dir.mkdir(parents=True, exist_ok=True)
    print(f"Directorio de datos: {data_dir}")

def register_in_registry(registry_url, school_id, name, domain):
    import urllib.request
    data = json.dumps({"name": name, "domain": domain, "short_name": school_id}).encode("utf-8")
    req = urllib.request.Request(f"{registry_url.rstrip('/')}/api/v1/schools/", data=data, headers={"Content-Type": "application/json"}, method="POST")
    try:
        with urllib.request.urlopen(req) as resp:
            result = json.loads(resp.read())
            print(f"Escuela registrada en registry (ID: {result['id']})")
            return result
    except Exception as e:
        print(f"No se pudo registrar: {e}")
        return None

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Configurar nueva escuela en SIGEN")
    parser.add_argument("school_id", help="ID único (ej: tecnica1)")
    parser.add_argument("--name", required=True, help="Nombre completo")
    parser.add_argument("--domain", required=True, help="Dominio")
    parser.add_argument("--primary-color", default="#1a3a5c")
    parser.add_argument("--secondary-color", default="#e67e22")
    parser.add_argument("--registry-url", help="URL del registry central")
    args = parser.parse_args()
    setup_school(args.school_id, args.name, args.domain, args.primary_color, args.secondary_color)
    if args.registry_url:
        register_in_registry(args.registry_url, args.school_id, args.name, args.domain)
