# LeRobot Pick & Place - Jetson Orin Nano

SOARM101 로봇팔과 Logitech C270 듀얼 카메라를 사용한 사전학습 모델 기반 Pick & Place 시스템

## 기능 명세서

### 주요 기능
| 기능 | 설명 | 상태 |
|------|------|------|
| Docker 환경 | JetPack 6.x 기반 LeRobot 컨테이너 | 개발중 |
| 하드웨어 자동 감지 | USB 로봇팔/카메라 자동 인식 | 개발중 |
| 원클릭 캘리브레이션 | 스크립트 기반 로봇 캘리브레이션 | 개발중 |
| 사전학습 모델 추론 | HuggingFace 모델로 Pick & Place 실행 | 개발중 |

### 하드웨어 요구사항
- **컴퓨팅**: Jetson Orin Nano Super (8GB)
- **로봇팔**: SOARM101 (5-DOF, Dynamixel XL330)
- **카메라**: Logitech C270 x 2 (720p, 30fps)

## 시스템 설계

### 아키텍처
```
┌─────────────────────────────────────────────┐
│              Jetson Orin Nano               │
│  ┌───────────────────────────────────────┐  │
│  │         Docker Container              │  │
│  │  ┌─────────────┐  ┌────────────────┐  │  │
│  │  │   LeRobot   │  │  사전학습 모델  │  │  │
│  │  │   (추론)    │  │   (ACT/DP)     │  │  │
│  │  └──────┬──────┘  └────────────────┘  │  │
│  └─────────┼─────────────────────────────┘  │
│            │                                │
│     ┌──────┴──────┐                        │
│     ▼             ▼                        │
│  ┌──────┐    ┌─────────┐                   │
│  │Camera│    │ Robot   │                   │
│  │ x 2  │    │SOARM101 │                   │
│  └──────┘    └─────────┘                   │
└─────────────────────────────────────────────┘
```

### 디렉토리 구조
```
Lerobot_for_NSM/
├── docker/
│   ├── Dockerfile.jetson    # L4T r36.x 기반
│   └── docker-compose.yml   # GPU/USB 설정
├── scripts/
│   ├── setup.sh             # 초기 설정
│   ├── run_inference.sh     # 추론 실행
│   ├── calibrate.sh         # 캘리브레이션
│   └── check_hardware.sh    # 하드웨어 확인
├── configs/
│   ├── robot/               # SOARM101 설정
│   └── camera/              # C270 설정
└── models/                  # 사전학습 모델
```

### 설계 결정 사항

1. **Docker 기반 배포**
   - 이유: Jetson의 복잡한 의존성 관리 단순화
   - 장점: 재현 가능한 환경, 빠른 배포

2. **사전학습 모델 사용 (학습 제외)**
   - 이유: Jetson의 제한된 연산 자원
   - 선택: HuggingFace의 검증된 ACT 모델 활용

3. **듀얼 카메라 구성**
   - Top-view: 전체 작업 공간 파악
   - Side-view: 그리퍼 정밀 제어

## 빠른 시작

### 1. Jetson에 프로젝트 전송
```bash
scp -r Lerobot_for_NSM jetson@<IP>:~/
```

### 2. Docker 환경 설정
```bash
cd ~/Lerobot_for_NSM
./scripts/setup.sh
```

### 3. 하드웨어 확인
```bash
./scripts/check_hardware.sh
```

### 4. 캘리브레이션
```bash
./scripts/calibrate.sh
```

### 5. 추론 실행
```bash
./scripts/run_inference.sh
```

## 트러블슈팅

### 로봇팔이 인식되지 않음
```bash
# USB 디바이스 확인
lsusb
ls /dev/ttyUSB* /dev/ttyACM*

# 권한 문제 해결
sudo usermod -a -G dialout $USER
sudo chmod 666 /dev/ttyUSB0
```

### 카메라가 인식되지 않음
```bash
# 카메라 디바이스 확인
v4l2-ctl --list-devices

# 카메라 테스트
python3 -c "import cv2; print(cv2.VideoCapture(0).read()[0])"

# 권한 문제
sudo usermod -a -G video $USER
```

### Docker GPU 접근 실패
```bash
# NVIDIA 런타임 확인
docker info | grep -i runtime

# 컨테이너 내부 GPU 확인
docker exec -it lerobot nvidia-smi
```

### 추론 속도가 느림
```bash
# Jetson 성능 모드 설정
sudo nvpmodel -m 0  # MAX 성능
sudo jetson_clocks  # 클럭 최대화

# FPS 낮추기 (30 → 15)
# run_inference.sh에서 --fps 15로 수정
```

### 캘리브레이션 데이터 손실
```bash
# 캘리브레이션 데이터 위치
ls ~/.cache/lerobot/calibration/

# 재캘리브레이션
./scripts/calibrate.sh
```

### 모델 로드 실패
```bash
# 모델 파일 확인
ls -la models/

# 모델 재다운로드
./scripts/download_model.sh
```

## 참고 자료

- [LeRobot GitHub](https://github.com/huggingface/lerobot)
- [Jetson Orin Nano Developer Guide](https://developer.nvidia.com/embedded/jetson-orin)
- [SOARM100 Documentation](https://github.com/TheRobotStudio/SO-ARM100)

## 라이선스

MIT License
