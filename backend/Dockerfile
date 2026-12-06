FROM python:3.12-slim

WORKDIR /app/backend

COPY backend/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY backend/ .
# app.py serves pages from ../frontend
COPY frontend/ ../frontend/

EXPOSE 5001
CMD ["flask", "--app", "app", "run", "--host", "0.0.0.0", "--port", "5001"]
