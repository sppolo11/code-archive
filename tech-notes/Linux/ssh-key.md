# ssh key 인증

### ed25519 방식

- 키 생성
```shell
ssh-keygen -t ed25519
```

- 공개키 등록
```shell
ssh-copy-id -i ~/.ssh/id_ed25519.pub user@192.168.0.1
```

- 키를 통한 SSH 접속
```shell
ssh -i ~/.ssh/id_ed25519.pub user@192.168.0.1
```


### RSA 방식 (regacy)

- 키 생성
```shell
ssh-keygen -t rsa -b 4096
```

- 공개키 등록
```shell
ssh-copy-id -i ~/.ssh/id_rsa.pub user@192.168.0.1
```

- 키를 통한 SSH 접속
```shell
ssh -i ~/.ssh/id_rsa user@192.168.0.1
```

---

### ed25519 vs RSA 비교 
| 구분 | RSA | Ed25519 |
|---|---|---|
| 알고리즘 | RSA | 타원곡선 기반 EdDSA |
| 키 길이 | 일반적으로 2048~4096bit | 256bit 고정 |
| 키 크기 | 상대적으로 큼 | 작음 |
| 연산 성능 | 상대적으로 느림 | 빠름 |
| 레거시 호환성 | 높음 | 오래된 시스템에서는 제한적 |
| FIPS 환경 | 사용 가능 | 제한될 수 있음 |
| 신규 환경 권장 | 호환성이 필요한 경우 | 일반적인 환경에서 우선 권장 |


