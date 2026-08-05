import sqlite3
conn = sqlite3.connect('registry.db')
conn.execute("UPDATE registered_schools SET api_url='https://sigen-tecnica1.loca.lt' WHERE domain='tecnica1.edu.ar'")
conn.commit()
conn.close()
