from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
import os
from fastapi.staticfiles import StaticFiles
from .database import Base, engine
from .routes import router, student_router

Base.metadata.create_all(bind=engine)
app = FastAPI(title="SIGEN - Registry Central", description="Registro central de escuelas", version="1.0.0-beta")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_credentials=True, allow_methods=["*"], allow_headers=["*"])
app.include_router(router)
app.include_router(student_router)

# Serve static files from public/ folder
current_dir = os.path.dirname(os.path.abspath(__file__))
public_dir = os.path.normpath(os.path.join(current_dir, "..", "public"))
app.mount("/", StaticFiles(directory=public_dir, html=True), name="public")

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8100)

