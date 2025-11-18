#!/bin/bash
#
# setup.sh - Docker 이미지 빌드 및 초기 설정
# Jetson용 Lerobot 자동화 스크립트
#

set -e  # 에러 발생 시 즉시 종료

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 로그 함수
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 스크립트 디렉토리 및 프로젝트 루트 설정
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

log_info "=== Lerobot Jetson Setup 시작 ==="
log_info "프로젝트 루트: $PROJECT_ROOT"

# Docker 설치 확인
check_docker() {
    log_info "Docker 설치 확인 중..."
    if ! command -v docker &> /dev/null; then
        log_error "Docker가 설치되어 있지 않습니다."
        log_info "다음 명령어로 Docker를 설치하세요:"
        echo "  sudo apt-get update && sudo apt-get install -y docker.io"
        exit 1
    fi
    log_info "Docker 버전: $(docker --version)"
}

# NVIDIA Container Toolkit 확인
check_nvidia_docker() {
    log_info "NVIDIA Container Toolkit 확인 중..."
    if ! docker info 2>/dev/null | grep -q "nvidia"; then
        log_warn "NVIDIA Container Toolkit이 설치되지 않았을 수 있습니다."
        log_info "GPU 지원을 위해 nvidia-container-toolkit 설치를 권장합니다."
    else
        log_info "NVIDIA Container Toolkit 확인됨"
    fi
}

# Dockerfile 존재 확인
check_dockerfile() {
    log_info "Dockerfile 확인 중..."
    if [ ! -f "$PROJECT_ROOT/Dockerfile" ]; then
        log_error "Dockerfile을 찾을 수 없습니다: $PROJECT_ROOT/Dockerfile"
        exit 1
    fi
    log_info "Dockerfile 확인됨"
}

# Docker 이미지 빌드
build_docker_image() {
    log_info "Docker 이미지 빌드 중..."
    log_info "이 작업은 몇 분 정도 소요될 수 있습니다..."

    cd "$PROJECT_ROOT"

    # 이미지 이름 설정
    IMAGE_NAME="lerobot-jetson"
    IMAGE_TAG="latest"

    # 빌드 실행
    if docker build -t "${IMAGE_NAME}:${IMAGE_TAG}" .; then
        log_info "Docker 이미지 빌드 완료: ${IMAGE_NAME}:${IMAGE_TAG}"
    else
        log_error "Docker 이미지 빌드 실패"
        exit 1
    fi
}

# 필요한 디렉토리 생성
create_directories() {
    log_info "필요한 디렉토리 생성 중..."

    mkdir -p "$PROJECT_ROOT/data"
    mkdir -p "$PROJECT_ROOT/outputs"
    mkdir -p "$PROJECT_ROOT/models"
    mkdir -p "$PROJECT_ROOT/logs"

    log_info "디렉토리 생성 완료"
}

# udev 규칙 설정 (USB 장치 권한)
setup_udev_rules() {
    log_info "USB 장치 권한 설정 확인 중..."

    # USB 시리얼 장치 권한
    if [ -e /dev/ttyUSB0 ] || [ -e /dev/ttyACM0 ]; then
        log_info "USB 장치에 대한 권한 설정..."
        sudo usermod -aG dialout $USER 2>/dev/null || log_warn "dialout 그룹 추가 실패"
    fi

    # 비디오 장치 권한
    if ls /dev/video* 1>/dev/null 2>&1; then
        log_info "비디오 장치에 대한 권한 설정..."
        sudo usermod -aG video $USER 2>/dev/null || log_warn "video 그룹 추가 실패"
    fi

    log_info "장치 권한 설정 완료 (변경 사항 적용을 위해 재로그인 필요할 수 있음)"
}

# 메인 실행
main() {
    check_docker
    check_nvidia_docker
    check_dockerfile
    create_directories
    setup_udev_rules
    build_docker_image

    log_info "=== Setup 완료 ==="
    log_info ""
    log_info "다음 단계:"
    log_info "  1. 하드웨어 확인: ./check_hardware.sh"
    log_info "  2. 로봇 캘리브레이션: ./calibrate.sh"
    log_info "  3. 추론 실행: ./run_inference.sh"
}

main "$@"
