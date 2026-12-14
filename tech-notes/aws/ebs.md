# EBS 볼륨 연결 및 마운트

- EBS 확인
```shell
lsblk -f

sudo file -s /dev/nvme0n1
```

- 파일 시스템 생성 및 마운트
```shell
sudo mkfs.ext4 /dev/nvme0n1    # mkfs.xfs
sudo mkdir -p /data
sudo mount /dev/nvme0n1 /data
df -h /data
```

- 자동 마운트
```shell
sudo blkid /dev/nvme0n1
sudo cp /etc/fstab /etc/fstab.bak
sudo vi /etc/fstab

UUID=<UUID>     /data       ext4        defaults.nofail     0   2
```

```shell
sudo systemctl daemon-reload
sudo findmnt --verify
sudo mount -a
findmnt /data
```

AWS 공식 문서(https://docs.aws.amazon.com/ko_kr/ebs/latest/userguide/ebs-using-volumes.html)

---

# EBS 용량 증가 후 파일시스템 확장

- EBS 상태 확인
```shell
lsblk

df -hT
```

- 파티션 확장
```shell
# root 파티션이 /dev/nvme0n1p1 로 가정
sudo growpart /dev/nvme0n1 1
lsblk
```


- 파일 시스템 확장
```shell
lsblk

# ext4
sudo resize2fs /dev/nvme0n1p1

# xfs
sudo xfs_growfs -d /data
```
