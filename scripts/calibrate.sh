#!/bin/bash
#
# calibrate.sh - 로봇 캘리브레이션
# Jetson용 Lerobot 자동화 스크립트
#
# lerobot calibrate 명령어 래핑
#

set -e  # 에러 발생 시 즉시 종료

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

log_debug() {
    echo -e "${BLUE}[DEBUG]${NC} $1"
}

# 스크립트 디렉토리 및 프로젝트 루트 설정
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# 기본 설정값
ROBOT_TYPE="soarm101"
IMAGE_NAME="lerobot-jetson:latest"
CALIBRATION_DIR="${CALIBRATION_DIR:-$PROJECT_ROOT/.cache/calibration}"

# 도움말 출력
show_help() {
    echo "사용법: $0 [OPTIONS]"
    echo ""
    echo "로봇 캘리브레이션을 수행합니다."
    echo ""
    echo "옵션:"
    echo "  -r, --robot TYPE      로봇 타입 (기본값: soarm101)"
    echo "  -o, --output DIR      캘리브레이션 저장 디렉토리"
    echo "  --arm NAME            암 이름 (예: leader, follower)"
    echo "  -h, --help            도움말 출력"
    echo ""
    echo "예시:"
    echo "  $0                           # 기본 캘리브레이션"
    echo "  $0 --arm leader              # leader 암 캘리브레이션"
    echo "  $0 -r soarm101 --arm follower # follower 암 캘리브레이션"
}

# 인자 파싱
ARM_NAME=""

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -r|--robot)
                ROBOT_TYPE="$2"
                shift 2
                ;;
            -o|--output)
                CALIBRATION_DIR="$2"
                shift 2
                ;;
            --arm)
                ARM_NAME="$2"
                shift 2
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                log_error "알 수 없는 옵션: $1"
                show_help
                exit 1
                ;;
        esac
    done
}

# 사전 조건 확인
check_prerequisites() {
    log_info "사전 조건 확인 중..."

    # Docker 확인
    if ! command -v docker &> /dev/null; then
        log_error "Docker가 설치되어 있지 않습니다. setup.sh를 먼저 실행하세요."
        exit 1
    fi

    # Docker 이미지 확인
    if ! docker image inspect "$IMAGE_NAME" &> /dev/null; then
        log_error "Docker 이미지를 찾을 수 없습니다: $IMAGE_NAME"
        log_info "setup.sh를 먼저 실행하세요."
        exit 1
    fi

    log_info "사전 조건 확인 완료"
}

# USB 장치 확인
check_robot_connection() {
    log_info "로봇 연결 확인 중..."

    local found=false

    if ls /dev/ttyUSB* 1>/dev/null 2>&1; then
        log_info "USB 시리얼 장치 발견:"
        ls -la /dev/ttyUSB* 2>/dev/null || true
        found=true
    fi

    if ls /dev/ttyACM* 1>/dev/null 2>&1; then
        log_info "ACM 장치 발견:"
        ls -la /dev/ttyACM* 2>/dev/null || true
        found=true
    fi

    if [ "$found" = false ]; then
        log_error "USB 시리얼 장치를 찾을 수 없습니다."
        log_info "로봇이 올바르게 연결되어 있는지 확인하세요."
        exit 1
    fi
}

# Docker 실행 명령 구성
build_docker_command() {
    local docker_cmd="docker run --rm -it"

    # 네트워크 설정
    docker_cmd+=" --network=host"

    # 장치 마운트
    # USB 시리얼 장치
    for dev in /dev/ttyUSB* /dev/ttyACM*; do
        if [ -e "$dev" ]; then
            docker_cmd+=" --device=$dev"
        fi
    done

    # 볼륨 마운트
    docker_cmd+=" -v $PROJECT_ROOT:/workspace"
    docker_cmd+=" -v $CALIBRATION_DIR:/root/.cache/calibration"

    # 이미지 이름
    docker_cmd+=" $IMAGE_NAME"

    echo "$docker_cmd"
}

# 캘리브레이션 명령 구성
build_calibration_command() {
    local calib_cmd="python -m lerobot.scripts.control_robot calibrate"

    calib_cmd+=" --robot.type=$ROBOT_TYPE"

    # 암 이름이 지정된 경우
    if [ -n "$ARM_NAME" ]; then
        calib_cmd+=" --robot.arm=$ARM_NAME"
    fi

    echo "$calib_cmd"
}

# 캘리브레이션 안내
show_calibration_guide() {
    echo ""
    echo "=========================================="
    echo "        로봇 캘리브레이션 안내"
    echo "=========================================="
    echo ""
    echo "캘리브레이션 절차:"
    echo "  1. 로봇이 안전하게 고정되어 있는지 확인하세요."
    echo "  2. 로봇 주변에 장애물이 없는지 확인하세요."
    echo "  3. 화면의 지시에 따라 로봇을 특정 위치로 이동하세요."
    echo "  4. 각 관절의 최소/최대 위치를 기록합니다."
    echo ""
    echo "주의사항:"
    echo "  - 캘리브레이션 중에는 로봇이 움직일 수 있습니다."
    echo "  - 긴급 시 Ctrl+C를 눌러 중단하세요."
    echo ""
    echo "계속하려면 Enter를 누르세요..."
    read -r
}

# 메인 실행
main() {
    parse_args "$@"

    log_info "=== Lerobot 로봇 캘리브레이션 ==="
    log_info "로봇 타입: $ROBOT_TYPE"
    log_info "캘리브레이션 저장 위치: $CALIBRATION_DIR"
    if [ -n "$ARM_NAME" ]; then
        log_info "암 이름: $ARM_NAME"
    fi

    check_prerequisites
    check_robot_connection

    # 캘리브레이션 디렉토리 생성
    mkdir -p "$CALIBRATION_DIR"

    # 캘리브레이션 안내
    show_calibration_guide

    # Docker 명령 구성
    DOCKER_CMD=$(build_docker_command)
    CALIB_CMD=$(build_calibration_command)

    log_debug "Docker 명령: $DOCKER_CMD"
    log_debug "캘리브레이션 명령: $CALIB_CMD"

    log_info "캘리브레이션 시작..."
    echo ""

    # 실행
    eval "$DOCKER_CMD $CALIB_CMD"

    log_info "캘리브레이션 완료!"
    log_info "캘리브레이션 데이터 저장 위치: $CALIBRATION_DIR"
}

main "$@"
