#!/bin/sh

date=$(date "+%Y%m%d_%H%M")
id=`whoami`

# 빌드 단계에서 sed 명령어를 이용해 변환 함.
Service=
ServiceDir=
BackupDir=

mkdir -p $BackupDir/$date
sleep 1

cp -apr $ServiceDir/bin $BackupDir/$date
sleep 1

cp -apr $ServiceDir/config $BackupDir/$date
sleep 1
