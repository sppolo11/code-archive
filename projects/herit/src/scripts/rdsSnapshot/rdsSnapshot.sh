#!/bin/sh

date=$(date "+%Y%m%d")
yyyymm_1=$(date --date="1 month ago" +"%Y%m")

day=$(date "+%d")

for rds in `aws rds describe-db-instances --query 'DBInstances[*].DBInstanceIdentifier' --output text`
do

    if [ ${day} = "01" ] ; then
        create_snapshot=${rds}-${date}
        #snapshot=$rds'-'$yyyymm01
        delete_snapshot=${rds}-${yyyymm_1}${day}
        #매월 1일에 스냅샷 생성
        echo "===================================================================================="
        echo "---------- create-db-snapshot ${create_snapshot} ----------"
        echo ""
        aws rds create-db-snapshot --db-instance-identifier ${rds} --db-snapshot-identifier ${create_snapshot}
        echo ""
        sleep 5
        echo "====================================================================================="
        echo ""
        echo "---------- delete-db-snapshot ${delete_snapshot} ----------"
        aws rds delete-db-snapshot --db-snapshot-identifier ${delete_snapshot}
        echo ""
        echo "====================================================================================="
        echo ""
        sleep 10

#elif [ $DAY = '15' ] ; then
#스냅샷 S3로 보내기
#elif [ $DAY = '2' ] ; then
#       aws rds start-export-task \
#       --export-task-identifier snapshot-to-S3 \
#       --source-arn arn:aws:rds:ap-northeast-2:<AWS ACCOUNT ID>:snapshot:$SNAPSHOT \
#       --s3-bucket-name calllog-backup \
#       --iam-role-arn arn:aws:iam::<AWS ACCOUNT ID>:role/rds-snapshot-export-to-s3-role \
#       --kms-key-id <KMS KEY ID>

    else
        echo "Today is ${date}"
    fi
done