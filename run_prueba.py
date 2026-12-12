"""Levanta el backend en modo prueba con la base y puerto que elijas.

  python run_prueba.py --env .env --port 8001            # contra Supabase
  python run_prueba.py --env .env.local --port 8002      # contra la BD local

Activa el registro publico de cuentas (en produccion queda apagado).
"""
import argparse, os
from dotenv import dotenv_values

ap = argparse.ArgumentParser()
ap.add_argument("--env", default=".env")
ap.add_argument("--port", type=int, default=8001)
ap.add_argument("--sin-reload", action="store_true")
a = ap.parse_args()

for k, v in dotenv_values(a.env).items():
    if v is not None:
        os.environ[k] = v          # tiene prioridad sobre .env
os.environ.setdefault("REGISTRO_PUBLICO_HABILITADO", "1")

import uvicorn
uvicorn.run("main:app", host="127.0.0.1", port=a.port, reload=not a.sin_reload)
