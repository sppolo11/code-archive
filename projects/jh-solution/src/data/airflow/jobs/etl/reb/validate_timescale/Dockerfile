FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY validate_reb_timescale.py .
RUN groupadd -g 1000 appuser && useradd -u 1000 -g 1000 -m appuser && chown -R appuser:appuser /app
USER appuser
CMD ["python", "/app/validate_reb_timescale.py"]
