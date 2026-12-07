FROM python:3.12-slim

WORKDIR /app

RUN pip install --no-cache-dir requests minio

COPY extract_weather_raw.py .

CMD ["python", "extract_weather_raw.py"]
