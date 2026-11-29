#!/bin/sh

year=$(date +"%Y")
month=$(date +"%m")
day=$(date +"%d")
hour=$(date +"%H")
minute=$(date +"%M")

home_dir=/svc/app/scripts/egwCheck
data_dir=/data/scripts/egwCheck
mkdir -p ${data_dir}

devicelist=/svc/app/scripts/egwDeviceList/DeviceList.dat

vdevices=`cat ${devicelist} | grep -v VDEVICE_ID | awk '{print $3}'`

interval=60   #단위는 분

# 헤리트 Slack Webhook
slack_hook='<SLACK WEBHOOK>'

# Channel Information
slack_channel=egw-alarm
#slack_channel=test-channel

for vdevice_id in ${vdevices}
do
    device_id=`grep -w ${vdevice_id} ${devicelist} | awk '{print $2}'`
    imei=`echo ${device_id} | awk -F '-' '{print $3}'`
    service=`grep -w ${vdevice_id} ${devicelist} | awk '{print $4}'`
    apt_name=`grep -w ${vdevice_id} ${devicelist} | awk '{print $7}'`
    check=`grep -w ${vdevice_id} ${devicelist} | awk '{print $6}' | head -1`   # 동해대동아파트

    if [ "${service}" = 'piggy2' ]; then
        database=piggybank2
        client=2
        table=EXXX_DEVICE_CURRENT_STATUS
        #interval=60

    elif [ "${service}" = 'samsung' ]; then
        database=sxxxx
        client=1
        table=EXXXXX_DEVICE_CURRENT_STATUS
        vdevice_id=`echo ${vdevice_id} | awk -F '_' '{print $1}'`

    elif [ "${service}" = 'smdr' ]; then
        database=sxxxx
        client=1
        table=EXXX_DEVICE_STATUS_REALTIME_STATISTIC
        interval=1440
        
    else
        database=sxxxx
        client=1
        table=EXXXXX_DEVICE_CURRENT_STATUS
        #interval=60
    fi

    if [ "${check}" = '{N}' ] ; then
        echo "SELECT COUNT(*) FROM ${table} WHERE RESOURCE_URI LIKE '/300/%' AND DEVICE_ID = '${vdevice_id}' AND UPDATE_TIME >= DATE_ADD(now() , INTERVAL - ${interval} MINUTE) ;" > ${data_dir}/datacnt.sql
        datacnt=`mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/datacnt.sql`

        if [ ${datacnt} != '0' ] ; then
            slack_msg=`echo "[${apt_name}] 데이터가 다시 들어오고 있습니다. (${imei})"`
            echo ${slack_msg}
            #curl -X POST --data-urlencode  "payload={\"channel\": \"#egw-alarm\", \"username\": \"egw-alarm-bot\", \"text\": \"$msg\", \"icon_emoji\": \":skull:\"}" <SLACK_WEBHOOK_URL>WA
            curl -X POST --data-urlencode  "payload={\"channel\": \"${slack_channel}\", \"username\": \"egw-alarm-bot\", \"text\": \"${slack_msg}\", \"icon_emoji\": \":skull:\"}" ${slack_hook}
            sed -i "/${device_id}/s%{N}%{Y}%g" ${devicelist}                     # sed "/NURIT-XXXXXXXXXXXXXXXXXXX/s%\tN%\tY%g" ${list_file}  # sed "/pattern/s%변경전%변경후%g" 파일
            rm ${data_dir}/datacnt.sql
        else
            echo "[${apt_name}] 데이터 미수신ing (${imei})"
        fi

    elif [ "${check}" = '{Y}' ]; then
        echo "SELECT COUNT(*) FROM "${table}" WHERE RESOURCE_URI LIKE '/300/%' AND DEVICE_ID = '${vdevice_id}' AND UPDATE_TIME >= DATE_ADD(now() , INTERVAL -${interval} MINUTE) ;" > ${data_dir}/datacnt.sql
        #datacnt=`mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${db_name}" --port=${port} --skip-column-names < ${data_dir}/datacnt.sql`
        datacnt=`mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names  < ${data_dir}/datacnt.sql`
        echo "SELECT MAX(UPDATE_TIME) FROM ${table} WHERE RESOURCE_URI LIKE '/300/%' AND DEVICE_ID = '${vdevice_id}' ;" > ${data_dir}/time.sql
        last_update_time=`mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names  < ${data_dir}/time.sql`
        rm ${data_dir}/datacnt.sql
        rm ${data_dir}/time.sql
        if [ "${datacnt}" = '0' ] ; then
            slack_msg=`echo "[${apt_name}] ${last_update_time} 이후로 데이터가 들어오고 있지 않습니다. (${imei})"`
            echo ${slack_msg}
            curl -X POST --data-urlencode  "payload={\"channel\": \"#${slack_channel}\", \"username\": \"egw-alarm-bot\", \"text\": \"${slack_msg}\", \"icon_emoji\": \":skull:\"}" ${slack_hook}
            sed -i "/${device_id}/s%{Y}%{N}%g" ${devicelist}
        else
            echo "[${apt_name}] 정상입니다."
        fi
    elif [ "${check}" = '{X}' ]; then
        :       # status=X 는 완전 종료한 단지
    else
        echo "DEVICE LIST에 {Y}/{N}/{X} 이외의 값이 입력되었습니다. 다시 한번 확인해주세요."
        exit 1
    fi
done

exit 0
