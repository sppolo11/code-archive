# Java 기본 버전 변경

- JAVA 버전 변경
```shell
# 목록에서 원하는 버전 번호를 선택
sudo update-alternatives --config java
```

- java 버전 확인
```shell
java -version
```

- java 실행파일의 실제 경로 확인 (JAVA_HOME 등록 용)
```shell
readlink -f "$(command -v java)"
```

