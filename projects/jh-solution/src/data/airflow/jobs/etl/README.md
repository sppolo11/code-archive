1. extract

역할:

외부에서 데이터 가져오기

예시:

API 호출
Excel 읽기
CSV 수집
Kafka consume

산출물:

raw/
2. normalize

역할:

데이터 정리 + 표준화

예시:

컬럼명 통일
dtype 정리
timestamp 변환
parquet 생성
partition 생성

산출물:

processed/
3. load

역할:

DW/Serving DB 적재

예시:

Timescale insert
upsert
hypertable 적재

산출물:

serving layer
4. validate

역할:

데이터 품질 보증

예시:

row count
null check
freshness
duplicate check
schema check
