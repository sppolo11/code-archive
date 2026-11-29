#!/bin/sh

date=$(date "+%Y%m%d_%H%M")
id=`whoami`

Service=
ServiceDir=
BackupDir=

mkdir -p $BackupDir/$date
sleep 1

cp -apr $ServiceDir/bin $BackupDir/$date
sleep 1

cp -apr $ServiceDir/config $BackupDir/$date
sleep 1
