#!/bin/bash

echo "원하는 날짜 / 단지 / 동 / 호수를 입력하면 egw 데이터를 추출 할 수 있는 스크립트입니다."
echo "잘못된 값을 입력했으면 ctrl+c를 눌러서 다시 실행 하세요"
echo 
echo -n "로그 추출할 날짜를 입력하세요 (YYYYMMDD) : "
read date1

year=`echo ${date1} | cut -c 1-4`
month=`echo ${date1} | cut -c 5-6`
day=`echo ${date1} | cut -c 7-8`
date=`echo "${year}/${month}/${day}"`

today=$(date --date= +"%Y/%m/%d")

if [ "${date}" = "${today}" ] 
then 
        today_yn=y
else
        today_yn=n
fi

echo ${date}

#echo "***************************************"
echo "1. 에챌"
echo "2. 전기저금통2"
#echo "***************************************"
echo -n "해당하는 서비스의 번호를 입력해주세요. : "
read service

if [ "${service}" = "1" ]
then
        server=XXXX-exxxx-v4-ZEGW-PRD
        log_dir=/logs/callLog/ami-egw
        client=1
        database=sxxxx
elif [ "${service}" = "2" ]
then
        server=XXXX-pxxxxxxxxx-v4-ZEGW-PRD
        log_dir=/logs/callLog/ze-gw
        client=2
        database=pxxxxxxxxx
else
        echo "잘못 입력하였습니다. 다시 시도해주세요."
        exit 1
fi

data_dir=/data/scripts/egwLogs/Export
mkdir -p ${data_dir}

echo ""
echo -n "디바이스 아이디 뒤 3자리를 입력해주세요 HERIT-HG2000E-GE100000(XXX) : "
read id

device_id=HERIT-HG2000E-GE100000${id}

sleep 5

echo "SELECT DISTINCT sa.DONG_NO FROM SVC_ADDR sa INNER JOIN EGW_DEVICE_INFO edi ON edi.ADDR_ID = sa.ID WHERE edi.DEVICE_ID = '${device_id}' ;" > ${data_dir}/dong_no.sql
mysql --defaults-group-suffix=${client} --default-character-set=utf8 -D ${database} --batch --skip-column-names < ${data_dir}/dong_no.sql > ${data_dir}/dong_no.csv
cat ${data_dir}/dong_no.csv

echo ""
echo -n "동을 입력하세요 : "
read dong_no

sleep 5

echo "SELECT DISTINCT sa.HO_NO FROM SVC_ADDR sa INNER JOIN EGW_DEVICE_INFO edi ON edi.ADDR_ID = sa.ID WHERE edi.DEVICE_ID = '${device_id}' AND sa.DONG_NO = '${dong_no}' ;" > ${data_dir}/ho_no.sql
mysql --defaults-group-suffix=${client} --default-character-set=utf8 -D ${database} --batch --skip-column-names < ${data_dir}/ho_no.sql > ${data_dir}/ho_no.csv
cat ${data_dir}/ho_no.csv

echo ""
echo -n "호수를 입력하세요 : "
read ho_no

echo "SELECT edi.INSTANCE , sa.BUILDING_NAME FROM SVC_ADDR sa INNER JOIN EGW_DEVICE_INFO edi ON edi.ADDR_ID = sa.ID WHERE edi.DEVICE_ID = '${device_id}' AND sa.DONG_NO = '${dong_no}' AND sa.HO_NO = '${ho_no}' ;" > ${data_dir}/instance.sql

mysql --defaults-group-suffix=${client} --default-character-set=utf8 -D ${database} --batch --skip-column-names < ${data_dir}/instance.sql > ${data_dir}/instance.csv

instance_id=`cat ${data_dir}/instance.csv | awk '{print $1}'`
building_name=`cat ${data_dir}/instance.csv | awk '{print $2 $3 $4}'`

echo ${instance_id}
echo ${building_name}
echo ""

printf "검침 시간\t\t\t  세대아이디\t전기\t가스\t수도\t온수\t난방\n"

sshpass ssh -o StrictHostKeyChecking=no ${server} zgrep ${device_id} ${log_dir}/${date}/call.log.* | grep -v KAFKA | grep MQTT > ${data_dir}/org_callLog

if [ "${today_yn}" = "y" ]
then 
        sshpass ssh -o StrictHostKeyChecking=no ${server} grep ${device_id} ${log_dir}/call.log | grep -v KAFKA | grep MQTT >> ${data_dir}/org_callLog
else
        :
fi

cat ${data_dir}/org_callLog | awk -F '[' '{print $2"\t"$13"\n"$2"\t"$14"\n"$2"\t"$15"\n"$2"\t"$16"\n"$2"\t"$17"\n"$2"\t"$18"\n"$2"\t"$19"\n"$2"\t"$20"\n"$2"\t"$21"\n"$2"\t"$22"\n"$2"\t"$23"\n"$2"\t"$24"\n"$2"\t"$25"\n"$2"\t"$26"\n"$2"\t"$27"\n"$2"\t"$28"\n"$2"\t"$29"\n"$2"\t"$30"\n"$2"\t"$31"\n"$2"\t"$32"\n"$2"\t"$33"\n"$2"\t"$34"\n"$2"\t"$35"\n"$2"\t"$36"\n"$2"\t"$37"\n"$2"\t"$38"\n"$2"\t"$39"\n"$2"\t"$40"\n"$2"\t"$41"\n"$2"\t"$42"\n"$2"\t"$43"\n"$2"\t"$44"\n"$2"\t"$45"\n"$2"\t"$46"\n"$2"\t"$47"\n"$2"\t"$48"\n"$2"\t"$49"\n"$2"\t"$50"\n"$2"\t"$51"\n"$2"\t"$52"\n"$2"\t"$53"\n"$2"\t"$54"\n"$2"\t"$55"\n"$2"\t"$56"\n"$2"\t"$57"\n"$2"\t"$58"\n"$2"\t"$59"\n"$2"\t"$60"\n"$2"\t"$61"\n"$2"\t"$62"\n"$2"\t"$63"\n"$2"\t"$64"\n"$2"\t"$65"\n"$2"\t"$66"\n"$2"\t"$67"\n"$2"\t"$68"\n"$2"\t"$69"\n"$2"\t"$70"\n"$2"\t"$71"\n"$2"\t"$72"\n"$2"\t"$73"\n"$2"\t"$74"\n"$2"\t"$75"\n"$2"\t"$76"\n"$2"\t"$77"\n"$2"\t"$78"\n"$2"\t"$79"\n"$2"\t"$80"\n"$2"\t"$81"\n"$2"\t"$82"\n"$2"\t"$83"\n"$2"\t"$84"\n"$2"\t"$85"\n"$2"\t"$86"\n"$2"\t"$87"\n"$2"\t"$88"\n"$2"\t"$89"\n"$2"\t"$90"\n"$2"\t"$91"\n"$2"\t"$92"\n"$2"\t"$93"\n"$2"\t"$94"\n"$2"\t"$95"\n"$2"\t"$96"\n"$2"\t"$97"\n"$2"\t"$98"\n"$2"\t"$99"\n"$2"\t"$100"\n"$2"\t"$101"\n"$2"\t"$102"\n"$2"\t"$103"\n"$2"\t"$104"\n"$2"\t"$105"\n"$2"\t"$106"\n"$2"\t"$107"\n"$2"\t"$108}' | awk -F ']' '{print $1 $2 $3 $4}' | awk '{print $1" "$2 $3 $5}' | awk -F '-' '{print $1"-"$2"-"$3" "$4}' | awk -F ',' '{print "["$1","$2" "$4" "$5" "$6" "$7" "$8" "$9}' | awk -F '"' '{print $1$2" "$4$5}' | awk '{print $1" "$2"]""   "$4"   "$5"   "$6"   "$7"   "$8"   "$9}' | sort | uniq | awk '($3 != null)' > ${data_dir}/callLog.log

grep -w ${instance_id} ${data_dir}/callLog.log > ${data_dir}/instance.log

cat ${data_dir}/instance.log
echo
echo "${building_name}  ${dong_no}동  ${ho_no}호"

rm ${data_dir}/org_callLog
rm ${data_dir}/callLog.log
rm ${data_dir}/instance.log
rm ${data_dir}/instance.csv
rm ${data_dir}/instance.sql
rm ${data_dir}/dong_no.csv
rm ${data_dir}/dong_no.sql
rm ${data_dir}/ho_no.csv
rm ${data_dir}/ho_no.sql

exit 0
