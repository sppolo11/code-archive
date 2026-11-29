#!/bin/bash

deviceList_file=/svc/app/scripts/egwDeviceList/DeviceList.dat

today=$(date --date="today" +"%Y/%m/%d")
yesterday=$(date --date="yesterday" +"%Y/%m/%d")

dataDir=/data/scripts/egwLogs/egwLog7000
mkdir -p ${dataDir}

deviceList=`cat ${deviceList_file} | grep 'HERIT-HG2000E' | grep '{Y}' | awk '{print $2}'`

for deviceId in ${deviceList}
do 
    service=`grep ${deviceId} ${deviceList_file} | awk '{print $4}'`

    if [ "${service}" = "echal" ]
    then 
        server=HXXX-exxxx-v4-ZEGW-PRD
        logDir=/logs/callLog/ami-egw
    else [ "${service}" = "piggy2" ]
        server=HXXX-pxxxxxxxxx-v4-ZEGW-PRD
        logDir=/logs/callLog/ze-gw
    fi
    echo "${deviceId}"
    echo "오늘 로그 검색중.."
    sshpass ssh -o StrictHostKeyChecking=no ${server} zgrep ${deviceId} ${logDir}/${today}/call.log.* | grep -v KAFKA | grep MQTT | grep -w '"7000"' | grep protocol_version > ${dataDir}/${deviceId}.csv
    sleep 60

    cnt=`cat ${dataDir}/${deviceId}.csv | wc -l`

    if [ "${cnt}" = "0" ]
    then 
        echo "오늘(${today}) egw 로그에서 ${deviceId}의 상태메세지는 없기 때문에 어제(${yesterday}) egw 로그를 검색합니다."
        sshpass ssh -o StrictHostKeyChecking=no ${server} zgrep ${deviceId} ${logDir}/${yesterday}/call.log.* | grep -v KAFKA | grep MQTT | grep -w '"7000"' | grep protocol_version >> ${dataDir}/${deviceId}.csv
        
        cnt2=`cat ${dataDir}/${deviceId}.csv | wc -l`
        
        if [ "${cnt2}" = "0" ]
        then 
            echo "어제(${yesterday}) egw 로그에도 없습니다."
        else
            echo "어제(${yesterday}) egw 로그에서 상태메세지를 추출했습니다."
        fi

    else
        echo "${deviceId}의 상태메세지를 추출했습니다."
        echo ""
    fi

    echo "검색 완료"
    sleep 60
done

exit 0



