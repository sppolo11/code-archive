#!/bin/bash

today=$(date --date= +"%Y/%m/%d")

#echo "***************************************"
echo "1. 에챌"
echo "2. 전기저금통2"
#echo "***************************************"
echo -n "해당하는 서비스의 번호를 입력해주세요. : "
read service

if [ "${service}" = "1" ]
then
        server=HXXX-exxxx-v4-ZEGW-PRD
        log_dir=/logs/callLog/ami-egw
elif [ "${service}" = "2" ]
then
        server=HXXX-pxxxxxxxxx-v4-ZEGW-PRD
        log_dir=/logs/callLog/ze-gw
else
        echo "잘못 입력하였습니다. 다시 시도해주세요."
        exit 1
fi

data_dir=/data/scripts/egwLogs
mkdir -p ${data_dir}

echo ""
#echo "***************************************"
echo "디바이스 아이디 뒤 3자리를 입력해주세요"
#echo "***************************************"
echo -n "HERIT-HG2000E-GE100000XXX : "
read id

device_id=HERIT-HG2000E-GE100000${id}

sshpass ssh -o StrictHostKeyChecking=no ${server} zgrep ${device_id} ${log_dir}/${today}/call.log.* | grep -v KAFKA | grep MQTT >> ${data_dir}/org_file.csv
sshpass ssh -o StrictHostKeyChecking=no ${server} grep ${device_id} ${log_dir}/call.log | grep -v KAFKA | grep MQTT >> ${data_dir}/org_file.csv

version=`cat /data/scripts/egwLogs/org_file.csv | grep -w '"7000"' | grep sub | awk -F '[' '{print $2"\t"$9}' | awk -F ']' '{print $1"  "$3}' | awk '{print $6}' | awk -F ',' '{print $3" "$4" "$5" "$6" "$7" "$8" "$9}' | uniq`

echo -e "시간               \t 세대아이디\t전기\t가스\t수도\t온수\t난방"
cat ${data_dir}/org_file.csv | awk -F '[' '{print $2"\t"$13"\n"$2"\t"$14"\n"$2"\t"$15"\n"$2"\t"$16"\n"$2"\t"$17"\n"$2"\t"$18"\n"$2"\t"$19"\n"$2"\t"$20"\n"$2"\t"$21"\n"$2"\t"$22"\n"$2"\t"$23"\n"$2"\t"$24"\n"$2"\t"$25"\n"$2"\t"$26"\n"$2"\t"$27"\n"$2"\t"$28"\n"$2"\t"$29"\n"$2"\t"$30"\n"$2"\t"$31"\n"$2"\t"$32"\n"$2"\t"$33"\n"$2"\t"$34"\n"$2"\t"$35"\n"$2"\t"$36"\n"$2"\t"$37"\n"$2"\t"$38"\n"$2"\t"$39"\n"$2"\t"$40"\n"$2"\t"$41"\n"$2"\t"$42"\n"$2"\t"$43"\n"$2"\t"$44"\n"$2"\t"$45"\n"$2"\t"$46"\n"$2"\t"$47"\n"$2"\t"$48"\n"$2"\t"$49"\n"$2"\t"$50"\n"$2"\t"$51"\n"$2"\t"$52"\n"$2"\t"$53"\n"$2"\t"$54"\n"$2"\t"$55"\n"$2"\t"$56"\n"$2"\t"$57"\n"$2"\t"$58"\n"$2"\t"$59"\n"$2"\t"$60"\n"$2"\t"$61"\n"$2"\t"$62"\n"$2"\t"$63"\n"$2"\t"$64"\n"$2"\t"$65"\n"$2"\t"$66"\n"$2"\t"$67"\n"$2"\t"$68"\n"$2"\t"$69"\n"$2"\t"$70"\n"$2"\t"$71"\n"$2"\t"$72"\n"$2"\t"$73"\n"$2"\t"$74"\n"$2"\t"$75"\n"$2"\t"$76"\n"$2"\t"$77"\n"$2"\t"$78"\n"$2"\t"$79"\n"$2"\t"$80"\n"$2"\t"$81"\n"$2"\t"$82"\n"$2"\t"$83"\n"$2"\t"$84"\n"$2"\t"$85"\n"$2"\t"$86"\n"$2"\t"$87"\n"$2"\t"$88"\n"$2"\t"$89"\n"$2"\t"$90"\n"$2"\t"$91"\n"$2"\t"$92"\n"$2"\t"$93"\n"$2"\t"$94"\n"$2"\t"$95"\n"$2"\t"$96"\n"$2"\t"$97"\n"$2"\t"$98"\n"$2"\t"$99"\n"$2"\t"$100"\n"$2"\t"$101"\n"$2"\t"$102"\n"$2"\t"$103"\n"$2"\t"$104"\n"$2"\t"$105"\n"$2"\t"$106"\n"$2"\t"$107"\n"$2"\t"$108}' | awk -F ']' '{print $1 $2 $3 $4}' | awk '{print $1" "$2 $3 $5}' | awk -F '-' '{print $1"-"$2"-"$3" "$4}' | awk -F ',' '{print "["$1","$2" "$4" "$5" "$6" "$7" "$8" "$9}' | awk -F '"' '{print $1$2" "$4$5}' | awk '{print $1" "$2"]""   "$4"   "$5"   "$6"   "$7"   "$8"   "$9}' | sort | uniq | awk '($3 != null)' > ${data_dir}/callLog.csv

rm ${data_dir}/org_file.csv

cat ${data_dir}/callLog.csv

first_time=`awk -F ']' '{print $1}' ${data_dir}/callLog.csv | awk -F '[' '{print $2}' | head -1`
last_time=`awk -F ']' '{print $1}' ${data_dir}/callLog.csv | awk -F '[' '{print $2}' | tail -1`

echo ""
echo "데이터 확인 시작 시간 : ${first_time}"
echo "데이터 확인 마지막 시간 : ${last_time}"
echo ""
total=`awk '{print $3}' ${data_dir}/callLog.csv | sort | uniq | wc -l`
echo "총 ${total}세대 데이터가 들어왔습니다. "
echo ""
echo "펌웨어 정보 : ${version}"
echo "(만약 펌웨어 정보가 없다면, 데이터 확인 시간동안 펌웨어 정보가 올라오지 않은 경우입니다.)"

rm ${data_dir}/callLog.csv

exit 0
