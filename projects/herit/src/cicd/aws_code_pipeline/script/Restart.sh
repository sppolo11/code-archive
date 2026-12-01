#!/bin/sh

date=$(date "+%Y%m%d_%H%M")
id=`whoami`

# 빌드 단계에서 sed 명령어를 이용해 변환 함.
BranchName=
CommitId=
CId=`echo $CommitId | cut -c 1-8`  # CommitID 값이 길어서 8자리로 자름

Service=
ServiceDir=

Delimiter=

BinDir=
Run=

SlackChannel=

#############################################################################################
#####									   hostname									    #####
#############################################################################################

if [ "$BranchName" = "develop" ]; then 
	hostname='10.101.101.95'
elif [ "$BranchName" = "master" ]; then 
	hostname=`hostname`
else
	exit 1
fi

############################################################
#####               1. 반영 시작 알림 - slack               #####
############################################################

curl -X POST --data-urlencode  "payload={\"channel\": \"#$SlackChannel\", \"username\": \"CodePipeline\", \"text\": \"$hostname : $Service ($BranchName) 서비스 반영 시작\", \"icon_emoji\": \":white_check_mark:\"}" <SLACK_WEBHOOK_URL>WA
sleep 1

############################################################
#####                    2. 서비스 중지                    #####
############################################################

cd $BinDir
sleep 1

sh $Run stop
sleep 5

#############################################################
#####                2. 서비스 중지 확인                      #####
#############################################################

while [ `ps -ef | grep $Delimiter | grep -v grep | wc -l` -eq 1 ]
do
	curl -X POST --data-urlencode  "payload={\"channel\": \"#$SlackChannel\", \"username\": \"CodePipeline\", \"text\": \"$hostname : $Service ($BranchName) 서비스 중지가 정상적으로 되지 않아 10초 후 다시 시도 합니다\", \"icon_emoji\": \":x:\"}" <SLACK_WEBHOOK_URL>WA
	cd $BinDir
	sleep 1
	sh $Run stop
	sleep 10
done
	
curl -X POST --data-urlencode  "payload={\"channel\": \"#$SlackChannel\", \"username\": \"CodePipeline\", \"text\": \"$hostname : $Service ($BranchName) 서비스 중지 완료\", \"icon_emoji\": \":white_check_mark:\"}" <SLACK_WEBHOOK_URL>WA
	
sleep 1

#############################################################
#####                    3. 서비스 시작                     #####
#############################################################

cd $BinDir
sleep 1

sh $Run start
sleep 5

#############################################################
#####                   4. 서비스 시작 확인                   #####
#############################################################

while [ `ps -ef | grep $Delimiter | grep -v grep | wc -l` -eq 0 ]
do
	curl -X POST --data-urlencode  "payload={\"channel\": \"#$SlackChannel\", \"username\": \"CodePipeline\", \"text\": \"$hostname : $Service ($BranchName) 서비스 시작이 정상적으로 되지 않아 10초 후 다시 시도 합니다\", \"icon_emoji\": \":x:\"}" <SLACK_WEBHOOK_URL>WA
	cd $BinDir
	sleep 1
	sh $Run start
	sleep 10
done

curl -X POST --data-urlencode  "payload={\"channel\": \"#$SlackChannel\", \"username\": \"CodePipeline\", \"text\": \"$hostname : $Service ($BranchName) 서비스 시작 완료\", \"icon_emoji\": \":white_check_mark:\"}" <SLACK_WEBHOOK_URL>WA

sleep 10

#############################################################
#####                  5. 서비스 정상 재 확인                  #####
#############################################################
	
while [ `ps -ef | grep $Delimiter | grep -v grep | wc -l` -eq 0 ]
do
	curl -X POST --data-urlencode  "payload={\"channel\": \"#$SlackChannel\", \"username\": \"CodePipeline\", \"text\": \"$hostname : $Service ($BranchName) 서비스 시작이 정상적으로 되지 않아 확인이 필요합니다\", \"icon_emoji\": \":x:\"}" <SLACK_WEBHOOK_URL>WA
	cd $BinDir
	sleep 1
	sh $Run start
	sleep 10
done
	
sleep 1
		
#############################################################
#####               6. 반영 완료 알림 - slack                #####
#############################################################

curl -X POST --data-urlencode  "payload={\"channel\": \"#$SlackChannel\", \"username\": \"CodePipeline\", \"text\": \"$hostname : $Service ($BranchName) 서비스 반영 완료 , CommitId : $CId\", \"icon_emoji\": \":white_check_mark:\"}" <SLACK_WEBHOOK_URL>WA
