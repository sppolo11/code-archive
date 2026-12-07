FROM jupyter/pyspark-notebook:spark-3.5.0

USER root

WORKDIR /app

RUN pip install --no-cache-dir psycopg2-binary

RUN mkdir -p /usr/local/spark/jars && \
    curl -L -o /usr/local/spark/jars/hadoop-aws-3.3.4.jar \
      https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-aws/3.3.4/hadoop-aws-3.3.4.jar && \
    curl -L -o /usr/local/spark/jars/aws-java-sdk-bundle-1.12.262.jar \
      https://repo1.maven.org/maven2/com/amazonaws/aws-java-sdk-bundle/1.12.262/aws-java-sdk-bundle-1.12.262.jar && \
    curl -L -o /usr/local/spark/jars/postgresql-42.7.3.jar \
      https://jdbc.postgresql.org/download/postgresql-42.7.3.jar 


COPY load_weather_timescale.py .

CMD ["spark-submit", "/app/load_weather_timescale.py"]
