# 내일 아침 현장 작업 체크리스트

> **날짜**: 2025-11-19 (예정)
> **목표**: Jetson Orin Nano에서 LeRobot Pick & Place 추론 실행

---

## 준비물 확인

- [ ] Jetson Orin Nano Super (전원 어댑터 포함)
- [ ] SOARM101 로봇팔 (전원 공급)
- [ ] Logitech C270 카메라 x 2
- [ ] USB 허브 (필요시)
- [ ] 모니터, 키보드, 마우스 (초기 설정용)
- [ ] 이더넷 케이블 또는 WiFi 설정

---

## Phase 1: Jetson 하드웨어 설정

### 1.1 Jetson 부팅 및 네트워크

```bash
# IP 주소 확인
ip addr show

# SSH 활성화 확인
sudo systemctl status ssh
```

### 1.2 Git에서 프로젝트 가져오기

```bash
# 프로젝트 클론
cd ~
git clone <YOUR_REPO_URL> Lerobot_for_NSM
cd Lerobot_for_NSM

# 또는 이미 클론된 경우
cd ~/Lerobot_for_NSM
git pull
```

### 1.3 Docker Hub에서 이미지 Pull

```bash
# Docker Hub에서 이미지 다운로드
docker pull <YOUR_DOCKERHUB_USERNAME>/lerobot-jetson:latest

# 또는 로컬 빌드
docker-compose -f docker/docker-compose.yml build
```

### 1.4 하드웨어 연결

1. **SOARM101 로봇팔 연결**
   - USB 케이블로 Jetson에 연결
   - 전원 공급

2. **C270 카메라 2대 연결**
   - Top-view 카메라
   - Side-view 카메라

3. **연결 확인**
   ```bash
   # USB 장치 확인
   lsusb

   # 시리얼 포트 확인
   ls /dev/ttyUSB* /dev/ttyACM*

   # 카메라 확인
   ls /dev/video*
   v4l2-ctl --list-devices
   ```

### 1.5 Docker 컨테이너 실행

```bash
# 컨테이너 시작
docker-compose -f docker/docker-compose.yml up -d

# 컨테이너 접속
docker exec -it lerobot-jetson bash
```

### 1.6 하드웨어 체크 (컨테이너 내부)

```bash
./scripts/check_hardware.sh
```

---

## Phase 2: 캘리브레이션

### 2.1 로봇 포트 찾기

```bash
python -m lerobot.find_port
```

**결과 기록**: `/dev/ttyUSB___` 또는 `/dev/ttyACM___`

### 2.2 캘리브레이션 실행

```bash
./scripts/calibrate.sh

# 또는 직접 실행
python -m lerobot.calibrate \
  --robot.type=so100 \
  --robot.port=/dev/ttyUSB0 \
  --robot.id=my_soarm
```

### 2.3 카메라 인덱스 찾기

```bash
python -m lerobot.find_cameras opencv
```

**결과 기록**:
- Top-view: `/dev/video___`
- Side-view: `/dev/video___`

---

## Phase 3: 추론 실행

### 3.1 모델 다운로드

```bash
./scripts/download_model.sh
```

### 3.2 추론 실행

```bash
./scripts/run_inference.sh

# 또는 직접 실행 (카메라 인덱스 수정 필요)
python -m lerobot.infer \
  --policy.path=lerobot/act_so100_real \
  --robot.type=so100 \
  --robot.port=/dev/ttyUSB0 \
  --robot.cameras.top.index=0 \
  --robot.cameras.side.index=2 \
  --fps=30 \
  --device=cuda
```

### 3.3 결과 기록

| 시도 | 결과 | 비고 |
|------|------|------|
| 1 | 성공 / 실패 | |
| 2 | 성공 / 실패 | |
| 3 | 성공 / 실패 | |
| 4 | 성공 / 실패 | |
| 5 | 성공 / 실패 | |

---

## 트러블슈팅

### 로봇이 인식되지 않음

```bash
# 권한 설정
sudo chmod 666 /dev/ttyUSB0
sudo usermod -aG dialout $USER
```

### 카메라가 인식되지 않음

```bash
# 권한 설정
sudo usermod -aG video $USER

# 카메라 테스트
python3 -c "import cv2; cap = cv2.VideoCapture(0); print(cap.read()[0])"
```

### 추론 속도가 느림

```bash
# Jetson 성능 모드
sudo nvpmodel -m 0
sudo jetson_clocks
```

### Docker GPU 오류

```bash
# NVIDIA 런타임 확인
docker info | grep -i runtime

# 컨테이너 내부 GPU 확인
nvidia-smi
```

---

## 완료 후

- [ ] 캘리브레이션 데이터 백업
- [ ] 카메라 인덱스 기록
- [ ] 성공적인 설정값 문서화
- [ ] 사진/영상 촬영

---

## 연락처

문제 발생 시:
- LeRobot GitHub Issues: https://github.com/huggingface/lerobot/issues
- Jetson Forum: https://forums.developer.nvidia.com/c/agx-autonomous-machines/jetson-embedded-systems/
