import sqlite3
conn = sqlite3.connect('registry.db')
conn.execute("UPDATE registered_schools SET api_url='http://192.168.1.39:8001' WHERE domain='tecnica1.edu.ar'")
conn.commit()
conn.close()
