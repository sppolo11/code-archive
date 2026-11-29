#!/bin/sh

# 현재 시각
year=$(date +"%Y")
month=$(date +"%m")
day=$(date +"%d")
hour=$(date +"%H")
minute=$(date +"%M")

# 디렉토리
here_dir=/svc/app/scripts/egwLastDataDate
data_dir=/data/scripts/egwLastDataDate
mkdir -p ${data_dir}

# grep 할 log file 갯수
logfile_cnt=10

# DEVICE LIST FILE
list_file=device_list.dat
devicelist=/svc/app/scripts/egwDeviceList/DeviceList.dat

# 확인 할 device들
devices=`cat ${devicelist} | grep -v DEVICE_ID | awk '{print $2}'`

# 마지막으로 들어온 데이터 시간 테이블
check_table=DEVICE_LAST_DATA_TIME

# DB 정보
database=solar
client=4

# 마지막으로 들어온 데이터 시간 테이블
check_table=DEVICE_LAST_DATA_TIME

#devices=$1

# 각 device 별로...
for device_id in ${devices}
do
        # device가 EGW 인지 AMI 인지 구분
        Type=`echo ${device_id} | awk -F '-' '{print $1}'`

        if [ "${Type}" = 'HERIT' ]; then
                #vdevice_id=`grep -w ${device_id} ${devicelist} | awk '{print $3}'`
                service=`grep -w ${device_id} ${devicelist} | awk '{print $4}'`
                apt_name=`grep -w ${device_id} ${devicelist} | awk '{print $7}'`
                check_yn=`grep -w ${device_id} ${devicelist} | awk '{print $6}'`

                #
                #if [ "${service}" = 'echal' ] || [ "${service}" = 'kdn' ] || [ "${service}" = 'omni' ] || [ "${service}" = 'kepco' ]; then
                if [ "${service}" = 'echal' ]; then
                        server=HXXX-exxx-v4-ZEGW-PRD
                        log_location=/logs/callLog/ami-egw
                elif [ "${service}" = 'samsung' ]; then
                        server=HXXX-exxxx-v4-ZEGW-PRD
                        log_location=/logs/callLog/ami-egw
                        device_id=`echo ${device_id} | awk -F '_' '{print $1}'`
                elif [ "${service}" = 'piggy2' ]; then
                        server=HXXX-pXXXXXXXXX-v4-ZEGW-PRD
                        log_location=/logs/callLog/ze-gw
                else
                        echo "echal도 아니고 piggy2도 아닌 너"
                        exit 1
                fi

                #####

                if [ "${check_yn}" = '{X}' ]; then
                       : #skip
                elif [ "${check_yn}" = '{Y}' ]||[ "${check_yn}" = '{N}' ]; then
                sshpass ssh ${server} grep ${device_id} ${log_location}/call.log | grep -v KAFKA | grep MQTT | grep -vw '"7000"' >> ${data_dir}/${device_id}
                cnt=`cat ${data_dir}/${device_id} | wc -l`

                        if [ "${cnt}" -eq '0' ]; then
                                log_files=`sshpass ssh ${server} ls -lrt ${log_location}/${year}/${month}/${day}/* | grep -v gz | tail -${logfile_cnt} | awk '{print $9}' | awk -F '/' '{print $8}'`

                                for log_file in ${log_files}
                                do
                                        sshpass ssh ${server} grep ${device_id} ${log_location}/${year}/${month}/${day}/${log_file} | grep -v KAFKA | grep MQTT | grep -vw '"7000"' >> ${data_dir}/${device_id}
                                done

                        else
                                :
                        fi

                        #####

                        last_time=`cat ${data_dir}/${device_id} | awk -F '[' '{print $2}' | awk -F ']' '{print $1}' | awk -F ',' '{print $1}' | sort | tail -1`
                        echo ${last_time} > ${data_dir}/${device_id}_last_time
                        last_time_check=`cat ${data_dir}/${device_id}_last_time | grep ${year} | wc -l`

                        echo ${service} " --- " ${device_id} " --- " ${last_time}

                        echo "SELECT * FROM ${db_name}.${check_table} WHERE DEVICE_ID = '${device_id}' ;" > ${data_dir}/device_check.sql
                        #MYSQL_PWD="us&them100" mysql -h ${db_host_replica} -u ${db_id} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}device_check.sql > ${data_dir}/${device_id}_check
                        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/device_check.sql > ${data_dir}/${device_id}_check
                        row_cnt=`cat ${data_dir}/${device_id}_check | wc -l`

                        if [ "${row_cnt}" -eq '0' ]; then
                                if [ "${last_time_check}" -eq '0' ]; then
                                        echo "INSERT INTO ${db_name}.${check_table} (DEVICE_ID) VALUES ('${device_id}') ;" > ${data_dir}/insert.sql
                                        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/insert.sql
#                                       mysql -h ${db_host} -u ${db_id} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}insert.sql
#                                       mysql -h ${db_host} -u ${db_id} -p${db_pw} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}insert.sql
                                 else
                                        echo "INSERT INTO ${db_name}.${check_table} (DEVICE_ID, LAST_TIME) VALUES ('${device_id}', '${last_time}') ;" > ${data_dir}/insert.sql
#                                       mysql -h ${db_host} -u ${db_id} -p${db_pw} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}insert.sql
#                                       mysql -h ${db_host} -u ${db_id} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}insert.sql
                                        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/insert.sql
                                fi

                        else
                                if [ "${last_time_check}" -eq '0' ]; then
                                        echo "UPDATE ${db_name}.${check_table} SET UPDATE_TIME = now() WHERE DEVICE_ID = '${device_id}' ;" > ${data_dir}/update.sql
#                                       mysql -h ${db_host} -u ${db_id} -p${db_pw} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}/update.sql
#                                       mysql -h ${db_host} -u ${db_id} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}/update.sql
                                        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/update.sql
                                else
                                        echo "UPDATE ${db_name}.${check_table} SET LAST_TIME = '${last_time}' WHERE DEVICE_ID = '${device_id}' ;" > ${data_dir}/update.sql
#                                       mysql -h ${db_host} -u ${db_id} -p${db_pw} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}update.sql
#                                       mysql -h ${db_host} -u ${db_id} --database=${db_name} --port=3306 --batch --skip-column-names < ${data_dir}update.sql
                                        mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/update.sql
                                fi

                        fi

                        rm ${data_dir}/*
                else
                        echo '???'
                        exit 1
                fi

#       elif [ "${Type}" = 'XXXHERIT' ]; then
#               echo 'X'
        elif [ "${Type}" = ' NURIT' ]; then
                echo 'NURI?'
        else
                echo '?????'
        fi

done
