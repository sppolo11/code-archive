#!/bin/bash
  
DATE=$(date "+%Y-%m-%d %H:%M:%S")

# 디렉토리 위치 선언
# script 위치
home_dir=/svc/app/scripts/egwDataRate
# 스크립트 결과 임시 저장 위치
data_dir=/data/scripts/egwDataRate
# ${data_dir} 없으면 만들기
mkdir -p ${data_dir}

# 데이터 확인 간격 (단위 분)
itv=30 

# DeviceList.dat 파일
devicelist=/svc/app/scripts/egwDeviceList/DeviceList.dat

vdevices=`cat ${devicelist} | grep -v VDEVICE_ID | awk '{print $3}'`
for vdevice_id in ${vdevices}
do
	no=`cat ${devicelist} | grep -w ${vdevice_id} | head -1 | awk '{print $1}'`
	device_id=`cat ${devicelist} | grep -w ${vdevice_id} | awk '{print $2}'`
	#vdevice_id=`cat ${devicelist} | grep -w ${vdevice_id} | awk '{print $3}'`			# vdevice_id (위에서 변수 선언하였기 때문에 주석)
	service=`cat ${devicelist} | grep -w ${vdevice_id} | head -1 | awk '{print $4}'`        # 마곡엠밸리3단지와 유니시티1단지의 디바이스아이디가 일부분 동일하기 때문에 head -1 삽입
	total_cnt=`cat ${devicelist} | grep -w ${vdevice_id} | awk '{print $5}'`                          # 총 세대 수
	# check=`cat ${devicelist} | grep -w ${vdevice_id} | awk '{print $6}'  -- 여기에선 필요하지 않음
	apt_name=`cat ${devicelist} | grep -w ${vdevice_id} | awk '{print $7}'`

    # 지금 진행 중인 단계 표시
	echo ${no} ${service}

	# 1. 에챌
	#if [ ${service} = 'echal' ] || [ ${service} = 'kdn' ] ; then
	if [ ${service} = 'exxxx' ] ; then
		# DATABASE 정보 (~/.my.cnf 참조)
		database=sxxxx
		client=1
		table=EXXXXX_DEVICE_CURRENT_STATUS
		# 예전 참조 테이블 (2024.04)
		#table=XXX_DEVICE_STATUS_REALTIME_LAST_STATISTIC
		
		if [ ${table} = 'EXXXXX_DEVICE_CURRENT_STATUS' ] ; then
			# ${itv}분 동안 들어온 디바이스 별 데이터 건수 추출 쿼리문 (중복 없음, 전기 사용량)
			echo "SELECT COUNT(edcs.DEVICE_ID) FROM ${table} edcs INNER JOIN EGW_DEVICE_INFO edi ON SUBSTRING_INDEX(SUBSTRING_INDEX(edcs.RESOURCE_URI , '/' , 3), '/' , -1) = edi.INSTANCE and edi.VDEVICE_ID = edcs.DEVICE_ID WHERE edcs.RESOURCE_URI LIKE '/300/%' AND edcs.DEVICE_ID = '${vdevice_id}' AND edcs.UPDATE_TIME >= DATE_ADD(now() , INTERVAL -${itv} MINUTE) ;" > ${data_dir}/${service}.sql
			#SUBSTRING_INDEX(SUBSTRING(idshls.RESOURCE_URI , 6)  , '/' , 1)
		elif [ ${table} = 'IXX_DEVICE_STATUS_REALTIME_LAST_STATISTIC' ] ; then
			# 현재 쓰이지 않는 테이블
			# ${itv}분 동안 들어온 디바이스 별 데이터 건수 추출 쿼리문 (중복 없음, 전기 사용량)
			echo "SELECT COUNT(idsrls.DEVICE_ID) FROM ${table} idsrls INNER JOIN EGW_DEVICE_INFO edi ON idsrls.INSTANCE_ID = edi.INSTANCE AND idsrls.DEVICE_ID = edi.VDEVICE_ID WHERE idsrls.RESOURCE_URI LIKE '/300/%' AND idsrls.DEVICE_ID = '${vdevice_id}' AND idsrls.UPDATE_TIME >= DATE_ADD(now() , INTERVAL -${itv} MINUTE);" > ${data_dir}/${service}.sql
		else
			echo ''
		fi

		# mysql client 버전 업에 의해 command도 변경. (보안)
		# ${itv}분 안에 디바이스(단지) 별로 얼만큼 들어왔는지 확인
		mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${service}.sql > ${data_dir}/${service}_cnt_${no}
		#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=${port} --batch --skip-column-names < ${here_dir}/temp/${service}.sql > ${here_dir}/temp/${service}_cnt_$no

		# 위 결과 값을 datacnt 변수로 지정
       	datacnt=`cat ${data_dir}/${service}_cnt_${no}`

		# 들어온 데이터 건수 / 총 세대수 * 100 = 데이터 수신율
    	echo ${datacnt} ${total_cnt} | awk '{print $1/$2*100}' > ${data_dir}/temp_rate

		# 데이터 수신율 소수점 버리기
		awk -F '.' '{print $1}' ${data_dir}/temp_rate > ${data_dir}/${service}_${no}

		# 불필요 파일 삭제 (${service}_${no}는 삭제X)
	    rm ${data_dir}/temp_rate
		rm ${data_dir}/${service}.sql 
		rm ${data_dir}/${service}_cnt_${no}

    elif [ ${service} = 'samsung' ] ; then
		# DATABASE 정보
		database=sxxxx
		client=1
            table=EXXXXX_DEVICE_CURRENT_STATUS
		#table=IXX_DEVICE_STATUS_REALTIME_LAST_STATISTIC

		object_id=`echo "${no}" | awk -F '_' '{print $2}'`
            vdevice_id=`echo ${vdevice_id} | awk -F '_' '{print $1}'`
		
		echo "SELECT COUNT(DISTINCT RESOURCE_URI) FROM ${table} WHERE RESOURCE_URI LIKE '/${object_id}/%' AND DEVICE_ID = '${vdevice_id}' AND UPDATE_TIME >= DATE_ADD(now() , INTERVAL -${itv} MINUTE);" > ${data_dir}/${service}.sql
		
		# itv 동안 들어온 전력 소비량 데이터 갯수
		mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${service}.sql > ${data_dir}/${service}_cnt_${no}
		#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=${port} --batch --skip-column-names < ${here_dir}/temp/${service}.sql > ${here_dir}/temp/${service}_cnt_${no}
		rm ${data_dir}/${service}.sql
        
		datacnt=`cat ${data_dir}/${service}_cnt_${no}`

		# 소비량 데이터 갯수 / 총 instance 수 * 100
        echo ${datacnt} ${total_cnt} | awk '{print $1/$2*100}' > ${data_dir}/temp_rate
		
		# 소수점 이하 버리기
		awk -F '.' '{print $1}' ${data_dir}/temp_rate > ${data_dir}/${service}_${no}

		# 불필요 파일 삭제
		rm ${data_dir}/temp_rate
		#rm ${data_dir}/${service}_300_cnt_${no}
		rm ${data_dir}/${service}_cnt_${no}


		# 전기저금통2
		# AMI
		# 가입한 회원 데이터만 저장되기에 따로 분리

	elif [ ${service} = 'ami' ] || [ ${service} = 'piggy2' ] || [ ${service} = 'omni' ] || [ ${service} = 'kepco' ] || [ ${service} = 'kdn' ]
	then

		if [ ${service} = 'ami' ] || [ ${service} = 'omni' ] || [ ${service} = 'kepco' ] || [ ${service} = 'kdn' ]
		then
			# DATABASE 정보
			database=solar
			client=1
			table=EXXXXX_DEVICE_CURRENT_STATUS
			#table=XXX_DEVICE_STATUS_REALTIME_LAST_STATISTIC

		elif [ ${service} = 'piggy2' ]
		then
			# DATABASE 정보
			database=pxxxxxxxx2
			client=2
			#table=EXXX_DEVICE_STATUS_REALTIME_LAST_STATISTIC
			table=EXXX_DEVICE_CURRENT_STATUS 

		else
			exit 1
		fi

		# 가입자 수 추출
		if [ ${service} = 'omni' ] || [ ${service} = 'kepco' ] || [ ${service} = 'piggy2' ] || [ ${service} = 'kdn' ]
		then
			# omni , kepco(sg단지) , piggybank2의 가입자 수 
			echo "SELECT COUNT(sg.ID) FROM EGW_DEVICE_INFO edi INNER JOIN SVC_GROUP sg ON sg.ADDR_ID = edi.ADDR_ID WHERE edi.VDEVICE_ID = '${vdevice_id}';" > ${data_dir}/member.sql
		elif [ ${service} = 'ami' ] 
		then
			# ami 가입자 수 (SVC_GROUP를 사용하지 않는 이유는 탈퇴자처리를 AMI 에서 하지 않기 때문)
			echo "SELECT COUNT(*) FROM ECHALL_DEVICE_CURRENT_STATUS edcs WHERE DEVICE_ID  = '${vdevice_id}' ;" >  ${data_dir}/member.sql
		else
			exit 1
		fi

		mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/member.sql > ${data_dir}/${service}_member_${no}
		#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=${port} --batch --skip-column-names < ${data_dir}/user.sql > ${data_dir}/${service}_user_$no

		rm ${data_dir}/member.sql

		# 가입자 수
		member_cnt=`cat ${data_dir}/${service}_member_${no}`
		
		# DeviceList.dat 에서 새 데이터 업데이트
		#sed -i "/${device_id}/s%\t${datacnt}\t%\t${member_cnt}\t%g" ${devicelist}

		#echo "SELECT COUNT(DEVICE_ID) FROM $table WHERE DEVICE_ID = '$vdevice_id' AND UPDATE_TIME >= DATE_ADD(now() , INTERVAL -$INTV MINUTE);" > $DHOME/$service.sql

		if [ ${table} = 'IOT_DEVICE_STATUS_REALTIME_LAST_STATISTIC' ] ; then

			# 2023.09.19 query 변경
            # IXX_DEVICE_STATUS_REALTIME_LAST_STATISTIC
			echo "SELECT COUNT(idsrls.DEVICE_ID) FROM ${table} idsrls INNER JOIN EGW_DEVICE_INFO edi ON idsrls.INSTANCE_ID = edi.INSTANCE AND idsrls.DEVICE_ID = edi.VDEVICE_ID WHERE idsrls.RESOURCE_URI LIKE '/300/%' AND idsrls.DEVICE_ID = '${vdevice_id}' AND idsrls.UPDATE_TIME >= DATE_ADD(now() , INTERVAL -${itv} MINUTE);" > ${data_dir}/${service}.sql

		elif [ ${table} = 'EXXXXX_DEVICE_CURRENT_STATUS' ] || [ ${table} = 'EXXX_DEVICE_CURRENT_STATUS' ] ; then

			# 2024.04.29 : EXXXXX_DEVICE_CURRENT_STATUS (echall)
			# 2025.05.28 : EXXX_DEVICE_CURRENT_STATUS (piggybank2)
			echo "SELECT COUNT(edcs.DEVICE_ID) FROM ${table} edcs INNER JOIN EGW_DEVICE_INFO edi ON SUBSTRING_INDEX(SUBSTRING_INDEX(edcs.RESOURCE_URI , '/' , 3), '/' , -1) = edi.INSTANCE and edi.VDEVICE_ID = edcs.DEVICE_ID WHERE edcs.RESOURCE_URI LIKE '/300/%' AND edcs.DEVICE_ID = '${vdevice_id}' AND edcs.UPDATE_TIME >= DATE_ADD(now() , INTERVAL - ${itv} MINUTE) ;" > ${data_dir}/${service}.sql

		else
			:
		fi

		mysql --defaults-group-suffix=${client} -D ${database} --batch --skip-column-names < ${data_dir}/${service}.sql > ${data_dir}/${service}_cnt_${no}
		#mysql -h ${db_host} -u ${db_id} -p${db_pw} --database="${database}" --port=${port} --batch --skip-column-names < ${data_dir}/$service.sql > ${data_dir}/${service}_cnt_${no}

		data_cnt=`cat ${data_dir}/${service}_cnt_${no}`                                   # 수신데이터수
	
	    # ami 가입자 수가 0이면 강제로 1로 변경하기. (rate 계산 시 분모가 0이기 때문에 에러 발생)
	    if [ "${member_cnt}" -eq 0 ]; then
			member_cnt=1
	    else
            :
	    fi

		# ami 수신율 계산
		echo ${data_cnt} ${member_cnt} | awk '{print $1/$2*100}' > ${data_dir}/temp_rate
		awk -F '.' '{print $1}' ${data_dir}/temp_rate > ${data_dir}/${service}_${no}

		rm ${data_dir}/temp_rate
		rm ${data_dir}/${service}.sql
		rm ${data_dir}/${service}_cnt_${no}
		rm ${data_dir}/${service}_member_${no}

		data_rate=`cat ${data_dir}/${service}_${no}`

		if [ "${data_rate}" -gt 100 ] ; then
			echo '100' > ${data_dir}/${service}_${no}
		else
			:
		fi

	else
		:
	fi
done
