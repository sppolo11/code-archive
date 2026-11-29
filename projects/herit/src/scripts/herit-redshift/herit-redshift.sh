#!/bin/bash

backup_bucket=xxxxx-rds-backup
redshift_bucket=xxxxx-redshift

data_dir=/data/scripts/herit-redshift
mkdir -p ${data_dir}

export AWS_DEFAULT_PROFILE=default

############################################
#####          ADDR_DONG_INFO          #####
############################################

function addr_dong_info() {

#####
local table=ADDR_DONG_INFO

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT CD, STAT_CD, SIGUNGU_CD, DONG_CD, LI_CD, STAT_NM, SIGUNGU_NM, DONG_NM, LI_NM FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



############################################
#####          APARTMENT_INFO          #####
############################################

function apartment_info() {

#####
local table=APARTMENT_INFO

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ID, BUILDING_TYPE, BUILDING_NO, BUILDING_PURPOSE, APT_NAME, REGISTER_TIME, '1' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT ID, '001' , BUILDING_NO, BUILDING_PURPOSE, APT_NAME, REGISTER_TIME, '2' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



###########################################
#####          AUTODR_DEVICE          #####
###########################################

function autodr_device() {

#####
local table=AUTODR_DEVICE

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ID, SVC_USER_ID, INTERLOCK_COMPANY, APPLIANCE_CODE, CREATE_TIME , '1' FROM ECHALL_AUTODR_DEVICE ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



##################################################
#####          DR_AGREEMENT_MAPPING          #####
##################################################

function dr_agreement_mapping() {

#####
local table=DR_AGREEMENT_MAPPING

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT GROUP_ID, SVC_USER_ID, APPLIER_NAME, CREATE_TIME, '1' FROM ${table} ;" >  ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT GROUP_ID, SVC_USER_ID, APPLIER_NAME, CREATE_TIME, '2' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



#####################################
#####          DR_CARD          #####
#####################################

function dr_card() {

#####
local table=DR_CARD

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ID, EVENT_SPONSOR_ID, USE_YN, CARD_NM, '1' FROM ${table} ;" >  ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



#####################################
#####          DR_INFO          #####
#####################################

function dr_info() {

#####
local table=DR_INFO

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ID, TYPE, GPOINT, DR_CARD_ID, '1' FROM ECHALL_${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT ID, TYPE, GPOINT, NULL, '2' FROM ESVC_${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



##############################3###############
#####          DR_RESOURCE_INFO          #####
##############################################

function dr_resource_info() {

#####
local table=DR_RESOURCE_INFO

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT METER_RES_ID, DEL_YN, RESOURCE_UID, CREATE_TIME, UPDATE_TIME, '1' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT METER_RES_ID, DEL_YN, RESOURCE_UID, CREATE_TIME, UPDATE_TIME, '2' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



#######################################
#####          DR_STATUS          #####
#######################################

function dr_status() {

#####
local table=DR_STATUS

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ID, DR_INFO_ID, START_TIME, END_TIME, COMPLETE, SVC_USER_ID, SVC_GROUP_ID, ADDR_ID, SAVE, SUCCESS, CURRENT_VALUE, START_VALUE, AVERAGE, ACTUAL_SAVED_VALUE, '1' FROM ECHALL_${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT eds.ID, eds.DR_INFO_ID, eds.START_TIME, eds.END_TIME, eds.COMPLETE, eds.SVC_USER_ID, eds.SVC_GROUP_ID, sg.ADDR_ID, eds.SAVE, eds.SUCCESS, eds.CURRENT_VALUE, eds.START_VALUE, eds.AVERAGE, eds.AVERAGE-(eds.CURRENT_VALUE - eds.START_VALUE), '2' FROM ESVC_${table} eds INNER JOIN SVC_GROUP sg ON sg.ID = eds.SVC_GROUP_ID ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



#############################################
#####          EGW_DEVICE_INFO          #####
#############################################

function egw_device_info() {

#####
local table=EGW_DEVICE_INFO

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ADDR_ID, VDEVICE_ID, INSTANCE, MODEL_ID, METER_RES_ID, '1' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT ADDR_ID, VDEVICE_ID, INSTANCE, MODEL_ID, METER_RES_ID, '2' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



#############################################
#####           EVENT_SPONSOR           #####
#############################################

function event_sponsor() {

#####
local table=EVENT_SPONSOR

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ID, NAME, '1' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT ID, NAME, '2' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



#####################################################
#####          EVENT_SPONSOR_APARTMENT          #####
#####################################################

function event_sponsor_apartment() {

#####
local table=EVENT_SPONSOR_APARTMENT

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT BUILDING_NO , EVENT_SPONSOR_ID, '1' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT BUILDING_NO , EVENT_SPONSOR_ID, '2' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



##########################################
#####          SERVICE_USER          #####
##########################################

function service_user() {

#####
local table=SERVICE_USER

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT SVC_GROUP_ID, SVC_USER_ID, '1' FROM ECHALL_USER ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT SVC_GROUP_ID, SVC_USER_ID, '2' FROM ESVC_USER ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



######################################
#####          SVC_ADDR          #####
######################################

function svc_addr() {

#####
local table=SVC_ADDR

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT sa.ID , sa.BUILDING_NO , sa.DONG_NO , sa.HOUSE_AREA , cc.NAME, sa.STAT_CD, sa.SIGUNGU_CD, sa.DONG_CD, '1' FROM SVC_ADDR sa INNER JOIN COMMON_CODE cc ON cc.PARENT_CODE = 958 AND cc.CODE = sa.HOUSE_AREA ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT ID , BUILDING_NO , DONG_NO , CASE when HOUSE_AREA / 0.75 * 0.3025 <= 13 THEN '001' when HOUSE_AREA / 0.75 * 0.3025 > 13 and HOUSE_AREA / 0.75 * 0.3025 <= 24 then '002' when HOUSE_AREA / 0.75 * 0.3025 > 24 and HOUSE_AREA / 0.75 * 0.3025 <= 32 then '003' when HOUSE_AREA / 0.75 * 0.3025 > 32 and HOUSE_AREA / 0.75 * 0.3025 <= 38 then '004' when HOUSE_AREA / 0.75 * 0.3025 > 38 and HOUSE_AREA / 0.75 * 0.3025 <= 42 then '005' when HOUSE_AREA / 0.75 * 0.3025 > 42  then '006' ELSE '007' END AS HOUSE_AREA , ROUND(HOUSE_AREA / 0.75 * 0.3025 , 0), STAT_CD, SIGUNGU_CD, DONG_CD, '2' FROM ${table} ; " > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



#######################################
#####          SVC_GROUP          #####
#######################################

function svc_group() {

#####
local table=SVC_GROUP

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ID, ADDR_ID, DR_PERMISSION, CREATE_TIME, '1' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT ID, ADDR_ID, DR_PERMISSION, CREATE_TIME, '2' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



######################################
#####          SVC_USER          #####
######################################

function svc_user() {

#####
local table=SVC_USER

local database=sxxxx
local client=1

echo "========================================================"
echo "${table} 데이터 추출 시작"
echo "SELECT ID, NAME, NICKNAME, CREATE_TIME, '1' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql > ${data_dir}/${table}.csv

#####
local database=pxxxxxxxxx
local client=2

echo "${table} 데이터 추출 시작"
echo "SELECT ID, NAME, NICKNAME, CREATE_TIME, '2' FROM ${table} ;" > ${data_dir}/${table}.sql
mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${table}.sql >> ${data_dir}/${table}.csv

echo "${table} 데이터 파일 변환"
sed -i 's%\t%,%g' ${data_dir}/${table}.csv

echo "${table} 데이터 파일 압축"
gzip -9 ${data_dir}/${table}.csv

#####
export AWS_DEFAULT_PROFILE=redshift

echo "${table} 데이터 파일 S3 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${table} --recursive --exclude "*" --include "${table}.csv.gz"

echo "${table} 데이터 파일 삭제"
rm ${data_dir}/${table}.sql
rm ${data_dir}/${table}.csv.gz

echo "${table} 데이터 추출 완료"
echo "========================================================"
echo ''

sleep 5
}



##################################################################################################################################################################
##
##
##
##################################################################################################################################################################


################################################
#####          REALTIME_STATISTIC          #####
################################################

function realtime_statistic() {

### 날짜 변수 설정 ###
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=$(date --date="${ago} days ago" +"%Y-%m-%d")
#local b4_date=${b4_year}-${b4_month}

### table 정보 ###
local redshift_table=REALTIME_STATISTIC
local echal_table=ECHALL_DEVICE_STATUS_${redshift_table}
local piggy2_table=IOT_DEVICE_STATUS_${redshift_table}

echo ""
echo "********************************************************************************"
local rds=hevit-monitoring-v2
echo "에챌 ${echal_table}_${b4_date} 데이터 다운로드"
aws s3 cp s3://${backup_bucket}/${rds}/${echal_table}/${b4_year}/${b4_month}/${echal_table}_${b4_date}.csv.gz ${data_dir}
sleep 1

echo "에챌 ${echal_table}_${b4_date} 데이터 압축풀기"
gunzip ${data_dir}/${echal_table}_${b4_date}.csv.gz
sleep 1

local rds=piggybank2-db
echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 다운로드"
aws s3 cp s3://${backup_bucket}/${rds}/${piggy2_table}/${b4_year}/${b4_month}/${piggy2_table}_${b4_date}.csv.gz ${data_dir}
sleep 1

echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 압축풀기"
gunzip ${data_dir}/${piggy2_table}_${b4_date}.csv.gz
sleep 1

echo "에챌 ${echal_table}_${b4_date} 데이터 서비스코드1  추가"
sed -i 's/$/,"1"/g' ${data_dir}/${echal_table}_${b4_date}.csv
sleep 1

echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 서비스코드2  추가"
sed -i 's/$/,"2"/g' ${data_dir}/${piggy2_table}_${b4_date}.csv
sleep 1

# STAT_DATE / DEVICE_ID / INSTANCE_ID / START_VALUE / PREVIOUS_VALUE /STAT_VALUE / OBJECT_ID / SERVICECODE
echo "에챌 ${echal_table}_${b4_date} 필요 컬럼만 추출하기"
cat ${data_dir}/${echal_table}_${b4_date}.csv | awk -F ',' '{print $2","$3","$6","$10","$11","$12","$5","$15}' > ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "전기저금틍2 ${piggy2_table}_${b4_date} 필요 컬럼만 추출 후 ${redshift_table}_${b4_date}.csv 파일 생성"
cat ${data_dir}/${piggy2_table}_${b4_date}.csv | awk -F ',' '{print $2","$3","$6","$10","$11","$12","$5","$15}' >> ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1


### object 별로 데이터 추출 후 파일 생성 ###
objects='300 310 320 330 340'
for object in ${objects}
do
        export AWS_DEFAULT_PROFILE=default
        echo "${redshift_table}_${b4_date}.csv 파일에서 OBJECT_ID = ${object} 만 추출해서 ${redshift_table}_${object}_${b4_date}.csv 생성"
        grep  '"'${object}'"' ${data_dir}/${redshift_table}_${b4_date}.csv > ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일에서 "'"'"없애기"
        sed -i 's%"%%g' ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일 압축"
        gzip -9 ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        export AWS_DEFAULT_PROFILE=redshift
        echo "${redshift_table}_${object}_${b4_date}.csv.gz 파일 redshift S3에 업로드"
        aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}_${object}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${object}_${b4_date}.csv.gz"
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv.gz 파일 삭제"
        rm ${data_dir}/${redshift_table}_${object}_${b4_date}.csv.gz
        sleep 1
done

echo "${redshift_table}_${b4_date}.csv 파일 압축"
gzip -9 ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "${redshift_table}_${b4_date}.csv.gz 파일 redshift S3에 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${b4_date}.csv.gz"
sleep 1

echo "나머지 불필요 파일 삭제"
rm ${data_dir}/${redshift_table}_${b4_date}.csv.gz
rm ${data_dir}/${echal_table}_${b4_date}.csv
rm ${data_dir}/${piggy2_table}_${b4_date}.csv
sleep 1

echo "********************************************************************************"
echo ''
sleep 5
}




############################################
#####          HOUR_STATISTIC          #####
############################################

function hour_statistic() {

### 날짜 변수 설정 ###
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=$(date --date="${ago} days ago" +"%Y-%m-%d")
#local b4_date=${b4_year}-${b4_month}

### table 정보 ###
local redshift_table=HOUR_STATISTIC
local echal_table=ECHALL_DEVICE_STATUS_${redshift_table}
local piggy2_table=IOT_DEVICE_STATUS_${redshift_table}

export AWS_DEFAULT_PROFILE=default

echo ""
echo "********************************************************************************"
local rds=hevit-monitoring-v2
echo "에챌 ${echal_table}_${b4_date} 데이터 다운로드"
aws s3 cp s3://${backup_bucket}/${rds}/${echal_table}/${b4_year}/${b4_month}/${echal_table}_${b4_date}.csv.gz ${data_dir}
sleep 1

echo "에챌 ${echal_table}_${b4_date} 데이터 압축풀기"
gunzip ${data_dir}/${echal_table}_${b4_date}.csv.gz
sleep 1

local rds=piggybank2-db
echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 다운로드"
aws s3 cp s3://${backup_bucket}/${rds}/${piggy2_table}/${b4_year}/${b4_month}/${piggy2_table}_${b4_date}.csv.gz ${data_dir}
sleep 1

echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 압축풀기"
gunzip ${data_dir}/${piggy2_table}_${b4_date}.csv.gz
sleep 1

echo "에챌 ${echal_table}_${b4_date} 데이터 서비스코드1  추가"
sed -i 's/$/,"1"/g' ${data_dir}/${echal_table}_${b4_date}.csv
sleep 1

echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 서비스코드2  추가"
sed -i 's/$/,"2"/g' ${data_dir}/${piggy2_table}_${b4_date}.csv
sleep 1

# STAT_DATE / DEVICE_ID / INSTANCE_ID / START_VALUE / PREVIOUS_VALUE /STAT_VALUE / OBJECT_ID / SERVICECODE
echo "에챌 ${echal_table}_${b4_date} 필요 컬럼만 추출하기"
cat ${data_dir}/${echal_table}_${b4_date}.csv | awk -F ',' '{print $2","$3","$6","$10","$11","$12","$5","$15}' > ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "전기저금틍2 ${piggy2_table}_${b4_date} 필요 컬럼만 추출 후 ${redshift_table}_${b4_date}.csv 파일 생성"
cat ${data_dir}/${piggy2_table}_${b4_date}.csv | awk -F ',' '{print $2","$3","$6","$10","$11","$12","$5","$15}' >> ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1


### object 별로 데이터 추출 후 파일 생성 ###
objects='300 310 320 330 340'
for object in ${objects}
do
        export AWS_DEFAULT_PROFILE=default
        echo "${redshift_table}_${b4_date}.csv 파일에서 OBJECT_ID = ${object} 만 추출해서 ${redshift_table}_${object}_${b4_date}.csv 생성"
        grep  '"'${object}'"' ${data_dir}/${redshift_table}_${b4_date}.csv > ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일에서 "'"'"없애기"
        sed -i 's%"%%g' ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일 압축"
        gzip -9 ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        export AWS_DEFAULT_PROFILE=redshift
        echo "${redshift_table}_${object} - 데이터 파일 S3 업로드"
        aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}_${object}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${object}_${b4_date}.csv.gz"
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv.gz 파일 삭제"
        rm ${data_dir}/${redshift_table}_${object}_${b4_date}.csv.gz
        sleep 1
done

echo "${redshift_table}_${b4_date}.csv 파일 압축"
gzip -9 ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "${redshift_table}_${b4_date}.csv.gz 파일 redshift S3에 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${b4_date}.csv.gz"
sleep 1

echo "나머지 불필요 파일 삭제"
rm ${data_dir}/${redshift_table}_${b4_date}.csv.gz
rm ${data_dir}/${echal_table}_${b4_date}.csv
rm ${data_dir}/${piggy2_table}_${b4_date}.csv
sleep 1

echo "********************************************************************************"
echo ''
sleep 5
}



############################################
#####          DAY_STATISTIC          #####
############################################

function day_statistic() {

### 날짜 변수 설정 ###
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=${b4_year}-${b4_month}-${b4_day}
#local b4_date=${b4_year}-${b4_month}

### table 정보 ###
local redshift_table=DAY_STATISTIC
local echal_table=ECHALL_DEVICE_STATUS_${redshift_table}
local piggy2_table=IOT_DEVICE_STATUS_${redshift_table}

export AWS_DEFAULT_PROFILE=default

echo ""
echo "********************************************************************************"
local rds=hevit-monitoring-v2
echo "에챌 ${echal_table}_${b4_date} 데이터 다운로드"
aws s3 cp s3://${backup_bucket}/${rds}/${echal_table}/${b4_year}/${b4_month}/${echal_table}_${b4_date}.csv.gz ${data_dir}
sleep 1

echo "에챌 ${echal_table}_${b4_date} 데이터 압축풀기"
gunzip ${data_dir}/${echal_table}_${b4_date}.csv.gz
sleep 1

#####
local rds=piggybank2-db
echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 다운로드"
aws s3 cp s3://${backup_bucket}/${rds}/${piggy2_table}/${b4_year}/${b4_month}/${piggy2_table}_${b4_date}.csv.gz ${data_dir}
sleep 1

echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 압축풀기"
gunzip ${data_dir}/${piggy2_table}_${b4_date}.csv.gz
sleep 1

echo "에챌 ${echal_table}_${b4_date} 데이터 서비스코드1  추가"
sed -i 's/$/,"1"/g' ${data_dir}/${echal_table}_${b4_date}.csv
sleep 1

echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 서비스코드2  추가"
sed -i 's/$/,"2"/g' ${data_dir}/${piggy2_table}_${b4_date}.csv
sleep 1

# STAT_DATE / DEVICE_ID / INSTANCE_ID / START_VALUE / PREVIOUS_VALUE /STAT_VALUE / OBJECT_ID / SERVICECODE
echo "에챌 ${echal_table}_${b4_date} 필요 컬럼만 추출하기"
cat ${data_dir}/${echal_table}_${b4_date}.csv | awk -F ',' '{print $1","$2","$5","$9","$10","$11","$4","$15}' > ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "전기저금틍2 ${piggy2_table}_${b4_date} 필요 컬럼만 추출 후 ${redshift_table}_${b4_date}.csv 파일 생성"
cat ${data_dir}/${piggy2_table}_${b4_date}.csv | awk -F ',' '{print $2","$3","$6","$10","$11","$12","$5","$16}' >> ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1


### object 별로 데이터 추출 후 파일 생성 ###
objects='300 310 320 330 340'
for object in ${objects}
do
        export AWS_DEFAULT_PROFILE=default
        echo "${redshift_table}_${b4_date}.csv 파일에서 OBJECT_ID = ${object} 만 추출해서 ${redshift_table}_${object}_${b4_date}.csv 생성"
        grep  '"'${object}'"' ${data_dir}/${redshift_table}_${b4_date}.csv > ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일에서 "'"'"없애기"
        sed -i 's%"%%g' ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일 압축"
        gzip -9 ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        export AWS_DEFAULT_PROFILE=redshift
        echo "${redshift_table}_${object}_${b4_date}.csv.gz 파일 redshift S3에 업로드"
        aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}_${object}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${object}_${b4_date}.csv.gz"
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv.gz 파일 삭제"
        rm ${data_dir}/${redshift_table}_${object}_${b4_date}.csv.gz
        sleep 1
done

echo "${redshift_table}_${b4_date}.csv 파일 압축"
gzip -9 ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "${redshift_table}_${b4_date}.csv.gz 파일 redshift S3에 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${b4_date}.csv.gz"
sleep 1

echo "나머지 불필요 파일 삭제"
rm ${data_dir}/${redshift_table}_${b4_date}.csv.gz
rm ${data_dir}/${echal_table}_${b4_date}.csv
rm ${data_dir}/${piggy2_table}_${b4_date}.csv
sleep 1

echo "********************************************************************************"
echo ''
sleep 5
}





################################################
#####          SVC_HOUR_STATISTIC          #####
################################################

function svc_hour_statistic() {

### 날짜 변수 설정 ###
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=$(date --date="${ago} days ago" +"%Y-%m-%d")

local database=sxxxx
local client=1

### table 정보 ###
local table=HOUR_STATISTIC
local redshift_table=SVC_HOUR_STATISTIC
local echal_table=ECHALL_DEVICE_STATUS_${table}
local piggy2_table=IOT_DEVICE_STATUS_${table}

echo ""
echo "********************************************************************************"
echo "에챌 ${echal_table} 데이터와 JOIN 하여 추출"

for hour in $(seq 00 23)
do
        echo " - ${hour}시 데이터 추출 중"
        echo "SELECT edshs.STAT_DATE , edshs.DEVICE_ID , edshs.INSTANCE_ID , edshs.START_VALUE , edshs.PREVIOUS_VALUE , edshs.STAT_VALUE , edshs.OBJECT_ID , edshs.CREATE_TIME , edshs.UPDATE_TIME , edi.ADDR_ID , sg.ID as SVC_GROUP_ID, '1', '${b4_year}', '${b4_month}', '${b4_day}' FROM ${echal_table} edshs INNER JOIN EGW_DEVICE_INFO edi ON edi.VDEVICE_ID = edshs.DEVICE_ID and edi.INSTANCE = edshs.INSTANCE_ID INNER JOIN SVC_GROUP sg ON sg.ADDR_ID = edi.ADDR_ID where STAT_DATE = '${b4_date} ${hour}:00:00' ; " > ${data_dir}/${redshift_table}.sql
        sleep 1

	mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${redshift_table}.sql >> ${data_dir}/${redshift_table}_${b4_date}.csv
        sleep 1

        rm ${data_dir}/${redshift_table}.sql
        sleep 1

        echo " - ${hour}시 데이터 추출 완료"
        sleep 60
done

echo ""

#####
local database=pxxxxxxxxx
local client=2

echo "전기저금통2 ${piggy2_table} 데이터와 JOIN 하여 추출"

for hour in $(seq 00 23)
do
        echo " - ${hour}시 데이터 추출 중"
        echo "SELECT edshs.STAT_DATE , edshs.DEVICE_ID , edshs.INSTANCE_ID , edshs.START_VALUE , edshs.PREVIOUS_VALUE , edshs.STAT_VALUE , edshs.OBJECT_ID , edshs.CREATE_TIME , edshs.UPDATE_TIME , edi.ADDR_ID , sg.ID as SVC_GROUP_ID, '2', '${b4_year}', '${b4_month}', '${b4_day}'  FROM ${piggy2_table} edshs INNER JOIN EGW_DEVICE_INFO edi ON edi.VDEVICE_ID = edshs.DEVICE_ID and edi.INSTANCE = edshs.INSTANCE_ID INNER JOIN SVC_GROUP sg ON sg.ADDR_ID = edi.ADDR_ID where STAT_DATE = '${b4_date} ${hour}:00:00' ; " > ${data_dir}/${redshift_table}.sql
        sleep 1

	mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${redshift_table}.sql >> ${data_dir}/${redshift_table}_${b4_date}.csv
        sleep 1

        rm ${data_dir}/${redshift_table}.sql
        sleep 1

        echo " - ${hour}시 데이터 추출 완료"
        sleep 60
done

echo "${redshift_table}_${b4_date}.csv 파일 생성 완료"
sleep 1

echo "${redshift_table}_${b4_date}.csv 구분자 tab을 , 로 변경"
sed -i 's%\t%,%g' ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

### object 별로 데이터 추출 후 파일 생성 ###
objects='300 310 320 330 340'
for object in ${objects}
do
        export AWS_DEFAULT_PROFILE=default
        echo "${redshift_table}_${b4_date}.csv 파일에서 OBJECT_ID = ${object} 만 추출해서 ${redshift_table}_${object}_${b4_date}.csv 생성"
        grep  ",${object}," ${data_dir}/${redshift_table}_${b4_date}.csv > ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일 압축"
        gzip -9 ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        export AWS_DEFAULT_PROFILE=redshift
        echo "${redshift_table}_${object}_${b4_date}.csv.gz 파일 redshift S3에 업로드"
        aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}_${object}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${object}_${b4_date}.csv.gz"
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv.gz 파일 삭제"
        rm ${data_dir}/${redshift_table}_${object}_${b4_date}.csv.gz
        sleep 10
done

echo "${redshift_table}_${b4_date}.csv 파일 압축"
gzip -9 ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "${redshift_table}_${b4_date}.csv.gz 파일 redshift S3에 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${b4_date}.csv.gz"
sleep 1

echo "나머지 불필요 파일 삭제"
rm ${data_dir}/${redshift_table}_${b4_date}.csv.gz
sleep 1

echo "********************************************************************************"
echo ''
sleep 5
}


#####################################



##############################################
#####          HOUR_STATISTIC_2          #####
##############################################

function hour_statistic_2() {

### 날짜 변수 설정 ###
local ago=$1
local b4_year=$(date --date="${ago} days ago" +"%Y")
local b4_month=$(date --date="${ago} days ago" +"%m")
local b4_day=$(date --date="${ago} days ago" +"%d")
local b4_date=$(date --date="${ago} days ago" +"%Y-%m-%d")
#local b4_date=${b4_year}-${b4_month}

### table 정보 ###
local redshift_table=HOUR_STATISTIC
local echal_table=ECHALL_DEVICE_STATUS_${redshift_table}
local piggy2_table=IOT_DEVICE_STATUS_${redshift_table}

export AWS_DEFAULT_PROFILE=default

local redshift_bucket=hour-statistic-combined

echo ""
echo "********************************************************************************"
local rds=hevit-monitoring-v2
echo "에챌 ${echal_table}_${b4_date} 데이터 다운로드"
aws s3 cp s3://${backup_bucket}/${rds}/${echal_table}/${b4_year}/${b4_month}/${echal_table}_${b4_date}.csv.gz ${data_dir}
sleep 1

echo "에챌 ${echal_table}_${b4_date} 데이터 압축풀기"
gunzip ${data_dir}/${echal_table}_${b4_date}.csv.gz
sleep 1

local rds=piggybank2-db
echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 다운로드"
aws s3 cp s3://${backup_bucket}/${rds}/${piggy2_table}/${b4_year}/${b4_month}/${piggy2_table}_${b4_date}.csv.gz ${data_dir}
sleep 1

echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 압축풀기"
gunzip ${data_dir}/${piggy2_table}_${b4_date}.csv.gz
sleep 1

echo "에챌 ${echal_table}_${b4_date} 데이터 서비스코드1  추가"
sed -i 's/$/,"1"/g' ${data_dir}/${echal_table}_${b4_date}.csv
sleep 1

echo "전기저금통2 ${piggy2_table}_${b4_date} 데이터 서비스코드2  추가"
sed -i 's/$/,"2"/g' ${data_dir}/${piggy2_table}_${b4_date}.csv
sleep 1

# STAT_DATE / DEVICE_ID / INSTANCE_ID / START_VALUE / PREVIOUS_VALUE /STAT_VALUE / OBJECT_ID / SERVICECODE
echo "에챌 ${echal_table}_${b4_date} 필요 컬럼만 추출하기"
cat ${data_dir}/${echal_table}_${b4_date}.csv | awk -F ',' '{print $2","$3","$6","$10","$11","$12","$5","$15}' > ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "전기저금틍2 ${piggy2_table}_${b4_date} 필요 컬럼만 추출 후 ${redshift_table}_${b4_date}.csv 파일 생성"
cat ${data_dir}/${piggy2_table}_${b4_date}.csv | awk -F ',' '{print $2","$3","$6","$10","$11","$12","$5","$15}' >> ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1


### object 별로 데이터 추출 후 파일 생성 ###
objects='300 310 320 330 340'
for object in ${objects}
do
        export AWS_DEFAULT_PROFILE=default
        echo "${redshift_table}_${b4_date}.csv 파일에서 OBJECT_ID = ${object} 만 추출해서 ${redshift_table}_${object}_${b4_date}.csv 생성"
        grep  '"'${object}'"' ${data_dir}/${redshift_table}_${b4_date}.csv > ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일에서 "'"'"없애기"
        sed -i 's%"%%g' ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv 파일 압축"
        gzip -9 ${data_dir}/${redshift_table}_${object}_${b4_date}.csv
        sleep 1

        export AWS_DEFAULT_PROFILE=redshift
        echo "${redshift_table}_${object} - 데이터 파일 S3 업로드"
        aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}_${object}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${object}_${b4_date}.csv.gz"
        sleep 1

        echo "${redshift_table}_${object}_${b4_date}.csv.gz 파일 삭제"
        rm ${data_dir}/${redshift_table}_${object}_${b4_date}.csv.gz
        sleep 1
done

echo "${redshift_table}_${b4_date}.csv 파일 압축"
gzip -9 ${data_dir}/${redshift_table}_${b4_date}.csv
sleep 1

echo "${redshift_table}_${b4_date}.csv.gz 파일 redshift S3에 업로드"
aws s3 cp ${data_dir} s3://${redshift_bucket}/${redshift_table}/${b4_year}/${b4_month}/${b4_day} --recursive --exclude "*" --include "${redshift_table}_${b4_date}.csv.gz"
sleep 1

echo "나머지 불필요 파일 삭제"
rm ${data_dir}/${redshift_table}_${b4_date}.csv.gz
rm ${data_dir}/${echal_table}_${b4_date}.csv
rm ${data_dir}/${piggy2_table}_${b4_date}.csv
sleep 1

echo "********************************************************************************"
echo ''
sleep 5
}








##### function  list #####

#addr_dong_info
#apartment_info
#autodr_device
#dr_agreement_mapping
#dr_card
#dr_info
#dr_resource_info
#dr_status
#egw_device_info
#event_sponsor
#event_sponsor_apartment
#service_user
#svc_addr
#svc_group
#svc_user


#####

#realtime_statistic 1
#hour_statistic 1
#day_statistic 1
#svc_hour_statistic 1
hour_statistic_2 1
