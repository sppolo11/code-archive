#!/bin/bash

data_dir=/data/scripts/restoreData

mkdir -p ${data_dir}

sd=$1                   # start date
ed=$2                   # end date


start_date=$(date --date "${sd}" +"%Y-%m-%d")
end_date=$(date --date "${ed}" +"%Y-%m-%d")

start_date_epoch=$(date --date "${start_date}" '+%s')
end_date_epoch=$(date --date "${end_date}" '+%s')

database=solar
client=4
db_host=hxxxx-mxxxxxxxxx-vx
source_table=EXXXXX_DEVICE_STATUS_HOUR_STATISTIC
target_table=EXXXXX_DEVICE_STATUS_HOUR_STATISTIC_MAGOK
bucket=xxxxx-rds-backup

echo "작업 시작 날짜 : ${start_date}"
echo "작업 마지막 날짜 : ${end_date}"
echo "확인 해 주세요..."

sleep 5

echo "작업 시작 합니다"

while [ "${start_date_epoch}" -le "${end_date_epoch}" ]  # while 조건이면 do 아래 실행  -le는  <=
do
    year=$(date --date "${start_date}" +"%Y")
    month=$(date --date "${start_date}" +"%m")
    day=$(date --date "${start_date}" +"%d")

    export AWS_DEFAULT_PROFILE=default

    echo "------------------------------------------------------------------------"
    echo "작업 중인 날짜 : ${start_date}"
    echo "현재 시간: " $(date +"%Y-%m-%d %h:%M:%S")
    echo "백업 데이터 파일 다운로드 (from S3)"

    aws s3 cp s3://${bucket}/${db_host}/${source_table}/${year}/${month}/${source_table}_${start_date}.csv.gz ${data_dir}
    echo "백업 데이터 파일 압축풀기"
    gunzip ${data_dir}/${source_table}_${start_date}.csv.gz

    echo "마곡 단지 데이터 추출하기"
    grep -E 'v-d5a00ad2881198cea01ced546cab5640|v-184463f9db7c749a489447d816b66873|v-29a40110931a8f709ddcaf7bd4d9ab46|v-02ab867614f72e0e1ecb2817cdec7a49|v-6cff77cc02f05001e6580d8d6df2573a|v-0df1cd2c2bf313531e00cf5a563e31e2|v-0c47a97828692b46de308eb4ae596e03|v-21f2232bc98a93af600ba4b456c4c836' ${data_dir}/${source_table}_${start_date}.csv | grep -v 'v-6cff77cc02f05001e6580d8d6df2573azzz' > ${data_dir}/${target_table}_${start_date}.csv 

    echo '"NULL" -> NULL 변환하기'
    #sed -i 's/"NULL"/NULL/g' ${data_dir}/${target_table}_${start_date}.csv 
    
    echo "csv 파일 DB에 집어 넣기"
    #echo "LOAD DATA LOCAL INFILE '"${data_dir}/${target_table}_${start_date}.csv"' INTO TABLE "${target_table}" CHARACTER SET utf8 FIELDS TERMINATED BY ','" > ${data_dir}/insert.sql
    #echo "ENCLOSED BY '"'"'"' LINES TERMINATED BY '\n' ;" >> ${data_dir}/insert.sql
    echo "LOAD DATA LOCAL INFILE '${data_dir}/${target_table}_${start_date}_instance.csv' INTO TABLE ${target_table} CHARACTER SET utf8 FIELDS TERMINATED BY ',' ENCLOSED BY '\"' LINES TERMINATED BY '"'\\n'"' ;" > ${data_dir}/insert.sql
    mysql --defaults-group-suffix=${client} --local-infile=1 -D ${database} --batch --skip-column-names < ${data_dir}/insert.sql

#    rm ${data_dir}/${source_table}_${start_date}.csv
#    rm ${data_dir}/insert.sql
#    rm ${data_dir}/${target_table}_${start_date}.csv 

    # + 1 day
    start_date=$(date --date "${start_date} 1day" +"%Y-%m-%d")
    start_date_epoch=$(date --date "${start_date}" '+%s')

done
