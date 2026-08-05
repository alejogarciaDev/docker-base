import sqlite3
conn = sqlite3.connect('registry.db')
conn.execute("UPDATE registered_schools SET api_url='http://127.0.0.1:8001' WHERE domain='tecnica1.edu.ar'")
conn.commit()
conn.close()
