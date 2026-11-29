#!/bin/bash

# https://dev.herit.net/issues/20620

data_dir=/data/scripts/restoreData

mkdir -p ${data_dir}

sd=$1                   # start date
ed=$2                   # end date

start_date=$(date --date "${sd}" +"%Y-%m-%d")
end_date=$(date --date "${ed}" +"%Y-%m-%d")

start_date_epoch=$(date --date "${start_date}" '+%s')
end_date_epoch=$(date --date "${end_date}" '+%s')

database=sxxxx
client=5
db_host=hxxxx-mxxxxxxxxx-x2
source_table=XXXXXX_DEVICE_STATUS_REALTIME_STATISTIC
target_table=XXXXXX_DEVICE_STATUS_REALTIME_STATISTIC_JEJU
bucket=xxxxx-rds-backup

object_id=300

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
    echo "현재 시간: " $(date +"%Y-%m-%d %H:%M:%S")
    echo "백업 데이터 파일 다운로드 (from S3)"

    aws s3 cp s3://${bucket}/${db_host}/${source_table}/${year}/${month}/${source_table}_${start_date}.csv.gz ${data_dir}
    echo "백업 데이터 파일 압축풀기"
    gunzip ${data_dir}/${source_table}_${start_date}.csv.gz

    sleep 5

    echo "제주 단지 데이터 추출하기"
    grep -E 'v-d8cd2f5e68042fb3066f808195e7c772|v-b9628e798143692194bf02b53bbc6921|v-04b0fe2adb200979fb5a186bca14669c' ${data_dir}/${source_table}_${start_date}.csv > ${data_dir}/temp_${target_table}_${start_date}.csv
    sleep 5

    rm ${data_dir}/${source_table}_${start_date}.csv

    echo "OBJECT_ID = ${object_id} 추출하기"
    grep "/${object_id}/" ${data_dir}/temp_${target_table}_${start_date}.csv > ${data_dir}/${target_table}_${start_date}.csv
    sleep 5

    rm ${data_dir}/temp_${target_table}_${start_date}.csv

    echo '"NULL" -> NULL 변환하기'
    sed -i 's/"NULL"/NULL/g' ${data_dir}/${target_table}_${start_date}.csv
    sleep 5

    instances=`cat /svc/app/scripts/restoreData/InstanceId.dat`
    
    for instance in ${instances}
    do 
        echo "Instance = ${instance} 추출하기 (${start_date})"
        grep -w ${instance}  ${data_dir}/${target_table}_${start_date}.csv  >>  ${data_dir}/${target_table}_${start_date}_instance.csv
        sleep 5
    done 

    rm ${data_dir}/${target_table}_${start_date}.csv

    echo "csv 파일 DB에 집어 넣기"
    echo "LOAD DATA LOCAL INFILE '${data_dir}/${target_table}_${start_date}_instance.csv' INTO TABLE ${target_table} CHARACTER SET utf8 FIELDS TERMINATED BY ',' ENCLOSED BY '\"' LINES TERMINATED BY '"'\\n'"' ;" > ${data_dir}/insert.sql
    
    mysql --defaults-group-suffix=${client} --local-infile=1 -D ${database} --batch --skip-column-names < ${data_dir}/insert.sql
#    mysql --defaults-file=/home/hura/.my.cnf --defaults-group-suffix=${client} --verbose -D ${database} --batch --skip-column-names < ${data_dir}/insert.sql
    sleep 2

    rm ${data_dir}/insert.sql
    rm ${data_dir}/${target_table}_${start_date}_instance.csv

    # + 1 day
    start_date=$(date --date "${start_date} 1day" +"%Y-%m-%d")
    start_date_epoch=$(date --date "${start_date}" '+%s')

done
