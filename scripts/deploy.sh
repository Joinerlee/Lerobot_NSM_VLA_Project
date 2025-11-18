#!/bin/bash
# deploy.sh - Deploy project to Jetson Orin Nano

set -e

echo "=========================================="
echo "  LeRobot Jetson 배포 스크립트"
echo "=========================================="
echo ""

# Default values
DEFAULT_USER="jetson"
DEFAULT_PATH="~"

# Get Jetson IP address
if [ -z "$1" ]; then
    read -p "Jetson IP 주소 입력: " JETSON_IP
else
    JETSON_IP=$1
fi

# Get Jetson username
if [ -z "$2" ]; then
    read -p "Jetson 사용자명 (기본: $DEFAULT_USER): " JETSON_USER
    JETSON_USER=${JETSON_USER:-$DEFAULT_USER}
else
    JETSON_USER=$2
fi

# Get deployment path
if [ -z "$3" ]; then
    read -p "배포 경로 (기본: $DEFAULT_PATH): " DEPLOY_PATH
    DEPLOY_PATH=${DEPLOY_PATH:-$DEFAULT_PATH}
else
    DEPLOY_PATH=$3
fi

echo ""
echo "배포 설정:"
echo "  - IP: $JETSON_IP"
echo "  - 사용자: $JETSON_USER"
echo "  - 경로: $DEPLOY_PATH"
echo ""

# Confirm
read -p "계속 진행하시겠습니까? (y/n): " CONFIRM
if [ "$CONFIRM" != "y" ]; then
    echo "배포 취소됨"
    exit 0
fi

echo ""
echo "[1/4] 프로젝트 파일 전송 중..."
echo "========================================"

# Get script directory and project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Transfer project files via rsync (or scp if rsync not available)
if command -v rsync &> /dev/null; then
    rsync -avz --progress \
        --exclude '.git' \
        --exclude '__pycache__' \
        --exclude '*.pyc' \
        --exclude 'models/' \
        --exclude 'data/' \
        --exclude 'calibration/' \
        --exclude '.venv' \
        --exclude 'venv' \
        --exclude '*.log' \
        "$PROJECT_DIR/" "$JETSON_USER@$JETSON_IP:$DEPLOY_PATH/Lerobot_for_NSM/"
else
    echo "rsync 없음, scp 사용..."
    scp -r "$PROJECT_DIR" "$JETSON_USER@$JETSON_IP:$DEPLOY_PATH/"
fi

echo ""
echo "[2/4] 스크립트 실행 권한 설정..."
echo "========================================"
ssh "$JETSON_USER@$JETSON_IP" "chmod +x $DEPLOY_PATH/Lerobot_for_NSM/scripts/*.sh"

echo ""
echo "[3/4] 디렉토리 생성..."
echo "========================================"
ssh "$JETSON_USER@$JETSON_IP" "mkdir -p $DEPLOY_PATH/Lerobot_for_NSM/{models,calibration,data}"

echo ""
echo "[4/4] 배포 완료!"
echo "========================================"
echo ""
echo "다음 단계:"
echo ""
echo "1. Jetson에 SSH 접속:"
echo "   ssh $JETSON_USER@$JETSON_IP"
echo ""
echo "2. Docker 환경 설정:"
echo "   cd $DEPLOY_PATH/Lerobot_for_NSM"
echo "   ./scripts/setup.sh"
echo ""
echo "3. 하드웨어 확인:"
echo "   ./scripts/check_hardware.sh"
echo ""
echo "4. 캘리브레이션:"
echo "   ./scripts/calibrate.sh"
echo ""
echo "5. 추론 실행:"
echo "   ./scripts/run_inference.sh"
echo ""
echo "=========================================="
echo "  배포 완료!"
echo "=========================================="
