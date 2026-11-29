#!/bin/bash

backup_bucket=xxxxx-rds-backup
data_dir=/data/scripts/rdsDataBackup
mkdir -p ${data_dir}

slack_channel=<SLACK CHANNEL>
slack_hook='<SLACK WEBHOOK>'


curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"rdsDataBackup start\", \"icon_emoji\": \":arrow_forward:\"}" ${slack_hook}

#############################################################
#####          IOT_DEVICE_STATUS_DAY_STATISTIC          #####
#############################################################

function h_iot_day_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=DAY
local table=IOT_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}
###

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"
echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE = '${b4_date} 00:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
##curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (1)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}


################################################################
#####          ECHALL_DEVICE_STATUS_DAY_STATISTIC          #####
################################################################

function h_echall_day_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
# hevit-monitoring-v2
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=DAY
local table=ECHALL_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"
echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE = '${b4_date} 00:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (2)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}


##########################################################################
#####          IOT_DEVICE_STATUS_DAY_STATISTIC (piggybank2)          #####
##########################################################################

function p2_iot_day_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=pxxxxxxxx2-db
local database=pxxxxxxxx2
local client=2

local TYPE=DAY
local table=IOT_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"
echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE = '${b4_date} 00:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (3)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}


#####################################################
#####          USAGE_DAILY (piggybank)          #####
#####################################################

function p_daily_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
# piggybank-db
local rds=pxxxxxxxx-db
local database=pxxxxxxxx
local client=3

local TYPE=DAY
local table=USAGE_DAILY
local partition=p_${b4_year}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"
echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
echo "SELECT * FROM ${table} WHERE DATE = '${b4_date} 00:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (4)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}


###############################################################
#####          IOT_DEVICE_STATUS_MONTH_STATISTIC          #####
###############################################################

function h_iot_month_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
#local b4_date=${b4_year}-${b4_month}-${b4_day}
local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=MONTH
local table=IOT_DEVICE_STATUS_${TYPE}_STATISTIC
#local partition=p_${b4_year}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"
echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
# 해당 월 데이터 추출
echo "SELECT * FROM ${table} WHERE STAT_DATE = '${b4_date}-01 00:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (5)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"

echo ''
sleep 5

echo "========================================================"
echo "${rds} - ${table} 데이터 백업 시작"
echo "${rds} - ${table} 데이터 추출 저장"
# 해당 월 데이터 추출
echo "SELECT * FROM ${table}  ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

echo "${rds} - ${table} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

echo "${rds} - ${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/ --recursive --exclude "*" --include "${table}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${table}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (5-1)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${rds} - ${table} 데이터 백업 완료"
echo "========================================================"

}



##################################################################
#####          ECHALL_DEVICE_STATUS_MONTH_STATISTIC          #####
##################################################################

function h_echall_month_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
#local b4_date=${b4_year}-${b4_month}-${b4_day}
local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=MONTH
local table=ECHALL_DEVICE_STATUS_${TYPE}_STATISTIC
#local partition=p_${b4_year}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"
echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
# 해당 월 데이터 추출
echo "SELECT * FROM ${table} WHERE STAT_DATE = '${b4_date}-01 00:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (6)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"

echo ''
sleep 5

echo "========================================================"
echo "${rds} - ${table} 데이터 백업 시작"
echo "${rds} - ${table} 데이터 추출 저장"
# 전체 데이터 추출
echo "SELECT * FROM ${table}  ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

echo "${rds} - ${table} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

echo "${rds} - ${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/ --recursive --exclude "*" --include "${table}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${table}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (6-1)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${rds} - ${table} 데이터 백업 완료"
echo "========================================================"

}



############################################################################
#####          IOT_DEVICE_STATUS_MONTH_STATISTIC (piggybank2)          #####
############################################################################

function p2_iot_month_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
#local b4_date=${b4_year}-${b4_month}-${b4_day}
local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=pxxxxxxxx2-db
local database=pxxxxxxxx2
local client=2

local TYPE=MONTH
local table=IOT_DEVICE_STATUS_${TYPE}_STATISTIC
#local partition=p_${b4_year}
###

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"
echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
# 해당 월 데이터 추출
echo "SELECT * FROM ${table} WHERE STAT_DATE = '${b4_date}-01 00:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (7)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"

echo ''
sleep 5

echo "========================================================"
echo "${rds} - ${table} 데이터 백업 시작"
echo "${rds} - ${table} 데이터 추출 저장"
# 전체 데이터 추출
echo "SELECT * FROM ${table}  ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

echo "${rds} - ${table} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

echo "${rds} - ${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/ --recursive --exclude "*" --include "${table}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${table}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (7-1)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${rds} - ${table} 데이터 백업 완료"
echo "========================================================"

}



#######################################################
#####          USAGE_MONTHLY (piggybank)          #####
#######################################################

function p_monthly_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
#local b4_date=${b4_year}-${b4_month}-${b4_day}
local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=pxxxxxxxx-db
local database=pxxxxxxxx
local client=3

local TYPE=MONTH
local table=USAGE_MONTHLY
#local partition=p_${b4_year}
###

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"
echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
# 현재 월 데이터 추출
echo "SELECT * FROM ${table} WHERE DATE = '${b4_date}-01 00:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (8)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"

echo ''
sleep 5

echo "========================================================"
echo "${rds} - ${table} 데이터 백업 시작"
echo "${rds} - ${table} 데이터 추출 저장"
echo "SELECT * FROM ${table} ;" > ${data_dir}/${table}.sql
# 전체 데이터 추출
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

echo "${rds} - ${table} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

echo "${rds} - ${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/ --recursive --exclude "*" --include "${table}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${table}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (8-1)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${rds} - ${table} 데이터 백업 완료"
echo "========================================================"

}


##############################################################
#####          IOT_DEVICE_STATUS_HOUR_STATISTIC          #####
##############################################################

function h_iot_hour_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=HOUR
local table=IOT_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}_${b4_month}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"


for hour in $(seq 00 23)
do
        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
        echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE = '${b4_date} ${hour}:00:00' ;" > ${data_dir}/${table}.sql
        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
#       mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
done

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (9)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5  

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}



#################################################################
#####          ECHALL_DEVICE_STATUS_HOUR_STATISTIC          #####
#################################################################

function h_echall_hour_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=HOUR
local table=ECHALL_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}_${b4_month}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"


for hour in $(seq 00 23)
do
        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
        echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE = '${b4_date} ${hour}:00:00' ;" > ${data_dir}/${table}.sql
        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
done

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (10)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}



##############################################################################
#####          IOT_DEVICE_STATUS_HOUR_STATISTIC (piggybank2-db)          #####
##############################################################################

function p2_iot_hour_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정 #
local rds=pxxxxxxxx2-db
local database=pxxxxxxxx2
local client=2

local TYPE=HOUR
local table=IOT_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}_${b4_month}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"


for hour in $(seq 00 23)
do
        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
        echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE = '${b4_date} ${hour}:00:00' ;" > ${data_dir}/${table}.sql
        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
done

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (11)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}



######################################################
#####          USAGE_HOURLY (piggybank)          #####
######################################################

function p_hourly_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=pxxxxxxxx-db
local database=pxxxxxxxx
local client=3

local TYPE=HOUR
local table=USAGE_HOURLY
#local partition=p_${b4_year}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"

#for hour in $(seq 00 23)
#do
#        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
#        echo "SELECT * FROM ${table} WHERE DATE = '${b4_date} ${hour}:00:00' ;" > ${data_dir}/${table}.sql
#        mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
#done

echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
echo "SELECT * FROM ${table} WHERE DATE between '${b4_date} 00:00:00' AND '${b4_date} 23:00:00' ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (12)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz


echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}



#####################################################################
#####          IOT_DEVICE_STATUS_REALTIME_STATISTIC          #####
#####################################################################
# IOT_DEVICE_STATUS_REALTIME_STATISTIC 테이블은 현재 데이터가 쌓이지 않음


#####################################################################
#####          ECHALL_DEVICE_STATUS_REALTIME_STATISTIC          #####
#####################################################################

function h_echall_realtime_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=REALTIME
local table=ECHALL_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}_${b4_month}_${b4_day}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"


for hour in $(seq 00 23)
do
        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
        echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE between '${b4_date} ${hour}:00:00' and '${b4_date} ${hour}:58:00' ;" > ${data_dir}/${table}.sql
        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
done

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (13)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}



##############################################################################
#####          ECHALL_DEVICE_STATUS_REALTIME_STATISTIC  - EDITION        #####
##############################################################################

function h_echall_realtime_backup_edition() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=REALTIME
local table=ECHALL_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}_${b4_month}_${b4_day}

local work_dir=${data_dir}/device_id

mkdir -p ${work_dir}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"


for hour in $(seq 00 23)
do
        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
        echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE between '${b4_date} ${hour}:00:00' and '${b4_date} ${hour}:58:00' ;" > ${data_dir}/${table}.sql
        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
done

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

cp ${data_dir}/${table}_${b4_date}.csv ${data_dir}/${table}_${b4_date}.csv_org

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (13)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

mv ${data_dir}/${table}_${b4_date}.csv_org ${data_dir}/${table}_${b4_date}.csv
###


# 누리단지 DEVICE_ID 리스트 조회 후 파일로 저장
local exclude_list_file=${work_dir}/exclude_device_id_list.txt

mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 \
      -e "SELECT DISTINCT edi.VDEVICE_ID FROM EGW_DEVICE_INFO edi WHERE edi.DEVICE_ID like 'nurit%';" \
      > ${exclude_list_file}

# DEVICE_ID 기준 분리, 누리 단지 리스트 제외 - 파일 삭제되지 않았다는 조건으로 만든 부분으로 별도로 한다면 변경 필요
awk -F',' -v dir=${work_dir} -v date=${b4_date} -v exclist=${exclude_list_file} '
BEGIN {
  while ((getline id < exclist) > 0) {
    gsub(/"/, "", id);
    exclude[id] = 1;
  }
}
{
  id = $3;
  clean_id = id;
  gsub(/"/, "", clean_id);

  if (!(clean_id in exclude)) {
    out = dir "/ECHALL_DEVICE_STATUS_REALTIME_STATISTIC_" date "_" clean_id ".csv";
    print $0 >> out;
  }
}
' "${data_dir}/${table}_${b4_date}.csv"

# 압축 및 업로드
for csv in ${work_dir}/${table}_${b4_date}_*.csv; do
  gzip -9 ${csv}
  echo "압축 완료: ${csv}.gz"  # 압축 완료 출력
  # S3 업로드
    s3_file_name=$(basename ${csv}.gz)
        echo "업로드할 파일: ${s3_file_name}"  # 업로드할 파일명 출력
    aws s3 cp "${csv}.gz" "s3://${backup_bucket}/${rds}/${table}_DEVICE_ID/${b4_year}/${b4_month}/${b4_day}/${s3_file_name}"
done

# 작업폴더 삭제
rm -rf ${work_dir}
rm ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 DEVICE_ID 기준 분리 완료"


###
echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}



##############################################################################
#####          IOT_DEVICE_STATUS_HOUR_STATISTIC (piggybank2-db)          #####
##############################################################################

function p2_iot_realtime_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=pxxxxxxxx2-db
local database=pxxxxxxxx2
local client=2

local TYPE=REALTIME
local table=IOT_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}_${b4_month}_${b4_day}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"

for hour in $(seq 00 23)
do
        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
        echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE between '${b4_date} ${hour}:00:00' and '${b4_date} ${hour}:55:00' ;" > ${data_dir}/${table}.sql
        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
done

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (14)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}


#####################################################################
#####          SMDR_DEVICE_STATUS_REALTIME_STATISTIC          #####
#####################################################################

function h_smdr_realtime_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=REALTIME
local table=SMDR_DEVICE_STATUS_${TYPE}_STATISTIC
local partition=p_${b4_year}_${b4_month}_${b4_day}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"


for hour in $(seq 00 23)
do
        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
        echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE STAT_DATE between '${b4_date} ${hour}:00:00' and '${b4_date} ${hour}:55:00' ;" > ${data_dir}/${table}.sql
        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
done

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (15)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}




##########################################################
#####          ECHALL_DEVICE_STATUS_HISTORY          #####
##########################################################


function h_echall_history_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정
local rds=hxxxx-mxxxxxxxxx-x2
local database=sxxxx
local client=1

local TYPE=HISTORY
local table=ECHALL_DEVICE_STATUS_${TYPE}
local partition=p_${b4_year}_${b4_month}_${b4_day}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"

for hour in $(seq 00 23)
do
        echo "${rds} - ${table}_${b4_date} ${hour}시 데이터 추출 저장"
        echo "SELECT * FROM ${table} PARTITION (${partition}) WHERE DATA_TIME BETWEEN '${b4_date} ${hour}:00:00' AND '${b4_date} ${hour}:59:59.999' ;" > ${data_dir}/${table}.sql
        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
        #mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
done

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (16)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}




##############################################################################
#####          ESVC_DEVICE_STATUS_HISTORY (piggybank2-db)          #####
##############################################################################

function p2_history_backup() {

###
# 날짜 변수 설정
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

# 데이터베이스 변수 설정 #
local rds=pxxxxxxxx2-db
local database=pxxxxxxxx2
local client=2

local table=ESVC_DEVICE_STATUS_HISTORY
local partition=p_${b4_year}_${b4_month}_${b4_day}

echo "========================================================"
echo "${rds} - ${table}_${b4_date} 데이터 백업 시작"

echo "${rds} - ${table}_${b4_date} 데이터 추출 저장"
echo "SELECT * FROM ${table} PARTITION (${partition}) ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv
#mysql -h ${db_host} -u ${db_id} --database="${database}" --port=3306 --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 변환"
sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${b4_date}.csv           # tab -> "," 라인 앞 " 붙이기 , 라인 뒤 " 붙이기

echo "${rds} - ${table}_${b4_date} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}_${b4_date}.csv

echo "${rds} - ${table}_${b4_date} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month} --recursive --exclude "*" --include "${table}_${b4_date}.csv.gz"

sleep 5
### 파일 확인 하기 (2025.06.20 추가)
#slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${b4_year}/${b4_month}/${table}_${b4_date}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
#curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (17)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
#sleep 5

echo "${rds} - ${table}_${b4_date} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}_${b4_date}.csv.gz

echo "${rds} - ${table}_${b4_date} 데이터 백업 완료"
echo "========================================================"
echo ''

sleep 5
}





#######################################################################
#####    restore-db-instance-from-db-snapshot (iot-rds-prd-v2)    #####
#######################################################################

function iot_restore_db() {


local ago=$1
local year=$(date --date="${ago} days ago" +"%Y")
local month=$(date --date="${ago} days ago" +"%m")
local day=$(date --date="${ago} days ago" +"%d")

local rds=ixx-xxx-xxx-v2
local restore_rds=rXXXXXX-database
local snapshot=$(aws rds describe-db-snapshots \
        --db-instance-identifier ${rds} \
        --query "sort_by(DBSnapshots, &SnapshotCreateTime)[-1].DBSnapshotIdentifier" \
        --output text)

local client=9
local database=ixx
local table=IOT_DEVICE_STATUS_HISTORY

aws rds restore-db-instance-from-db-snapshot \
    --db-instance-identifier ${restore_rds} \
    --db-snapshot-identifier ${snapshot} \
    --db-instance-class db.t3.small \
    --availability-zone ap-northeast-2a \
    --db-subnet-group-name default \
    --no-multi-az \
    --storage-type gp3 \
    --publicly-accessible \
    --vpc-security-group-ids <SECURITY GROUP ID> \
    --db-parameter-group-name default-10-6 \
    --option-group-name <Group Name>

sleep 120

while true
do
        # rds_status 는 while 내부에 지정해야 계속 상태 값을 체크 함
        rds_status=`aws rds describe-db-instances \
                --db-instance-identifier ${restore_rds} \
                --query "DBInstances[0].DBInstanceStatus" \
                --output text`

        if [ "${rds_status}" == "available" ]
        then
                echo "[$(date +"%Y-%m-%d %H:%M:%S")]     db-instance status : ${rds_status} !"
                break
        fi
        echo "[$(date +"%Y-%m-%d %H:%M:%S")]     db instance status : ${rds_status}"
        sleep 120
done

sleep 60

echo "SHOW TABLES ;"  > ${data_dir}/test.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 < ${data_dir}/test.sql
rm ${data_dir}/test.sql

sleep 5

echo "SELECT * FROM iot.${table} PARTITION (p_${year}_${month}_${day}) WHERE CREATE_TIME BETWEEN '${year}-${month}-${day} 00:00:00.000' AND '${year}-${month}-${day} 01:00:00.000' limit 1000 ;" > ${data_dir}/test.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8  < ${data_dir}/test.sql
rm ${data_dir}/test.sql

sleep 60

}


###########################################################
#####    IOT_DEVICE_EVENT_HISTORY (iot-rds-prd-v2)    #####
###########################################################

function iot_history_backup() {

local ago=$1
local byear=$(date --date="${ago} days ago" +"%Y")
local bmonth=$(date --date="${ago} days ago" +"%m")
local bday=$(date --date="${ago} days ago" +"%d")

local yesterday=$(date --date="1 day ago" +"%d")

local rds=ixx-xxx-xxx-v2
local restore_rds=restore-database
local snapshot=$(aws rds describe-db-snapshots \
        --db-instance-identifier ${rds} \
        --query "sort_by(DBSnapshots, &SnapshotCreateTime)[-1].DBSnapshotIdentifier" \
        --output text)

local client=9
local database=ixx
local table=IOT_DEVICE_STATUS_HISTORY

#data_dir=/data/scripts/rdsDataBackup

while true
do
        rds_status=`aws rds describe-db-instances \
                --db-instance-identifier ${restore_rds} \
                --query "DBInstances[0].DBInstanceStatus" \
                --output text`
        if [ "${rds_status}" == "available" ]
        then
                echo "restore-db-instance status : ${rds_status} !"
                break
        fi
        echo "restore-db-instance status : ${rds_status} .."
        sleep 60
done

sleep 10



#for days in $(seq 01 ${yesterday})  # 1달치 데이터 백업 위하 for 문 추가 함
for days in $(seq ${bday} ${yesterday})
do
        day=$(printf "%02d\n" ${days})
        #day=$(printf "%02d\n" ${bday})
        for hours in $(seq 00 23)
        do
                hour=$(printf "%02d\n" ${hours})

                #echo "[$(date +"%Y-%m-%d %H:%M:%S")]    export data ${start_year}-${start_month}-${day} ${hour}:00:00"
                echo "[$(date +"%Y-%m-%d %H:%M:%S")]     export data ${byear}-${bmonth}-${day} ${hour}:00:00"
                echo "SELECT * FROM iot.${table} PARTITION (p_${byear}_${bmonth}_${day}) WHERE CREATE_TIME BETWEEN '${byear}-${bmonth}-${day} ${hour}:00:00.000' AND '${byear}-${bmonth}-${day} ${hour}:59:59.999' ;"  > ${data_dir}/database.sql
                sleep 5

#                mysql -h ${restore_rds}.caiafcuktsql.ap-northeast-2.rds.amazonaws.com \
#               -u hurasvr -p"Run&gun26811" --database="iot" --port=3306 --batch --skip-column-names --default-character-set=utf8 \
                mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names --default-character-set=utf8 \
                < ${data_dir}/database.sql >> ${data_dir}/${table}_${byear}-${bmonth}-${day}.csv
                sleep 5

                rm ${data_dir}/database.sql
                sleep 60
        done

        echo "[$(date +"%Y-%m-%d %H:%M:%S")]    sed -i ${byear}-${bmonth}-${day}"
        sed -i 's%\t%","%g ; s%^%"% ; s%$%"% ; s/"NULL"/NULL/g' ${data_dir}/${table}_${byear}-${bmonth}-${day}.csv
        sleep 10

        echo "[$(date +"%Y-%m-%d %H:%M:%S")]    gzip file"
        gzip  ${data_dir}/${table}_${byear}-${bmonth}-${day}.csv
        sleep 10

        echo "[$(date +"%Y-%m-%d %H:%M:%S")]    upload data(S3) ${start_year}-${start_month}-${day}"
        aws s3 cp ${data_dir} s3://${backup_bucket}/${rds}/${table}/${byear}/${bmonth} --recursive --exclude "*" --include "${table}_${byear}-${bmonth}-${day}.csv.gz"
        
        sleep 5
        ### 파일 확인 하기 (2025.06.20 추가)
        #slack_msg=$(aws s3 ls s3://${backup_bucket}/${rds}/${table}/${byear}/${bmonth}/${table}_${byear}-${bmonth}-${day}.csv.gz | awk '{printf "%s is %.2f MB\n", $4, $3/1024/1024}')
        #curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"rds-backup-bot\", \"text\": \"[${rds}] : ${#slack_msg} (18)\", \"icon_emoji\": \":arrows_clockwise:\"}" ${slack_hook}
        #sleep 5

        rm ${data_dir}/${table}_${byear}-${bmonth}-${day}.csv.gz
        sleep 5
done

sleep 60

echo "[$(date +"%Y-%m-%d %H:%M:%S")]    delete db-instance"
aws rds delete-db-instance --db-instance-identifier ${restore_rds} --skip-final-snapshot

}





##### function  list #####

### DAY STATISTIC
h_iot_day_backup 2
h_echall_day_backup 2
p2_iot_day_backup 2
p_daily_backup 2

### MONTH STATISTIC
h_iot_month_backup 2
h_echall_month_backup 2
p2_iot_month_backup 2
p_monthly_backup 2

### HOUR_STATISTIC
h_iot_hour_backup 2
h_echall_hour_backup 2
p2_iot_hour_backup 2
p_hourly_backup 2

### REALTIME_STATISTIC
#h_echall_realtime_backup 1  <- 사용하지 않음

h_echall_realtime_backup_edition 2
p2_iot_realtime_backup 2
h_smdr_realtime_backup 2

### STATUS_HISTORY 
h_echall_history_backup 2
p2_history_backup 2



#### IOT_DEVICE_EVENT_HISTORY  SNAPSHOT  # 206서버
#iot_restore_db 1

#### IOT_DEVICE_EVENT_HISTORY  BACKUP  # 206서버
#iot_history_backup 1
