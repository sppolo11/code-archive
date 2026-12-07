FROM python:3.12-slim

WORKDIR /app

RUN pip install --no-cache-dir psycopg2-binary

COPY validate_weather_timescale.py .

CMD ["python", "validate_weather_timescale.py"]
