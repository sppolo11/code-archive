# AWS CLI v2 설치 및 인증

### Linux 설치

- Install script
```shell
curl -fsSL https://awscli.amazonaws.com/v2/install.sh | bash
```

- Command line installer
```shell
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
sudo apt install unzip
unzip awscliv2.zip
sudo ./aws/install
aws --version
```

### Windows 

- MSI installer - All users
```text
https://awscli.amazonaws.com/AWSCLIV2.msi 에서 다운로드 후 설치
```
