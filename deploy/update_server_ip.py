import sqlite3
import sys
import os

if len(sys.argv) != 2:
    print("Uso: python update_server_ip.py <DIRECCION_IP_DEL_SERVIDOR>")
    print("Ejemplo: python update_server_ip.py 192.168.1.50")
    sys.exit(1)

server_ip = sys.argv[1]
registry_db_path = '../central-registry/registry.db'

if not os.path.exists(registry_db_path):
    print(f"Error: No se encontró la base de datos en {registry_db_path}")
    sys.exit(1)

conn = sqlite3.connect(registry_db_path)
cursor = conn.cursor()

new_url = f"http://{server_ip}:8001"
print(f"Actualizando la URL de la escuela Técnica 1 a: {new_url}")

cursor.execute("UPDATE registered_schools SET api_url=? WHERE domain='tecnica1.edu.ar'", (new_url,))
conn.commit()
conn.close()

print("¡Actualización exitosa! La base de datos central ahora apunta a la nueva IP.")
