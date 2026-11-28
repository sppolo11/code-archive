FROM ubuntu:22.04

# 기본 패키지
RUN apt-get update && apt-get install -y wget gnupg apt-transport-https curl vim

# Elastic GPG key 등록 + APT repo 추가
RUN wget -qO - https://artifacts.elastic.co/GPG-KEY-elasticsearch | apt-key add - && \
    echo "deb https://artifacts.elastic.co/packages/8.x/apt stable main" \
    > /etc/apt/sources.list.d/elastic-8.x.list

# Filebeat 설치
RUN apt-get update && apt-get install -y filebeat

# 설정파일 복사
COPY filebeat.yml /etc/filebeat/filebeat.yml

# Filebeat data path 생성 (root라 사실 필요 없지만 안전용)
RUN mkdir -p /usr/share/filebeat/data

# root 실행이 기본값이라 USER 설정하지 않음
# USER root   ← 생략해도 동일

# 실행
CMD ["filebeat", "-e", "-c", "/etc/filebeat/filebeat.yml"]

