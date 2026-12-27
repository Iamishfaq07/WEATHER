FROM python:3.12-slim
WORKDIR /srv
COPY backend/requirements.txt .
RUN --mount=type=secret,id=ca_bundle if [ -f /run/secrets/ca_bundle ]; then export PIP_CERT=/run/secrets/ca_bundle; fi; pip install --no-cache-dir -r requirements.txt
COPY backend backend
COPY fixtures fixtures
CMD ["uvicorn","backend.main:app","--host","0.0.0.0","--port","8090"]
