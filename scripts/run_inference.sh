#!/bin/bash
#
# run_inference.sh - 추론 실행 (사전학습 모델 사용)
# Jetson용 Lerobot 자동화 스크립트
#
# 설정:
# - 로봇: SOARM101
# - 카메라: C270 2대 (인덱스 0, 2)
# - FPS: 30
# - CUDA 사용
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
CAMERA_INDICES="0,2"
FPS=30
USE_CUDA=true
IMAGE_NAME="lerobot-jetson:latest"

# 사용자 정의 가능한 변수
MODEL_PATH="${MODEL_PATH:-}"
POLICY_TYPE="${POLICY_TYPE:-act}"
OUTPUT_DIR="${OUTPUT_DIR:-$PROJECT_ROOT/outputs}"

# 도움말 출력
show_help() {
    echo "사용법: $0 [OPTIONS]"
    echo ""
    echo "옵션:"
    echo "  -m, --model PATH      사전학습 모델 경로 (필수)"
    echo "  -p, --policy TYPE     정책 타입 (기본값: act)"
    echo "  -o, --output DIR      출력 디렉토리 (기본값: $OUTPUT_DIR)"
    echo "  -c, --cameras INDICES 카메라 인덱스 (기본값: 0,2)"
    echo "  -f, --fps FPS         프레임 레이트 (기본값: 30)"
    echo "  --no-cuda             CUDA 비활성화"
    echo "  -h, --help            도움말 출력"
    echo ""
    echo "예시:"
    echo "  $0 -m /path/to/model"
    echo "  $0 -m /path/to/model -p diffusion -f 15"
}

# 인자 파싱
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -m|--model)
                MODEL_PATH="$2"
                shift 2
                ;;
            -p|--policy)
                POLICY_TYPE="$2"
                shift 2
                ;;
            -o|--output)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            -c|--cameras)
                CAMERA_INDICES="$2"
                shift 2
                ;;
            -f|--fps)
                FPS="$2"
                shift 2
                ;;
            --no-cuda)
                USE_CUDA=false
                shift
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

    # 모델 경로 확인
    if [ -z "$MODEL_PATH" ]; then
        log_error "모델 경로가 지정되지 않았습니다."
        log_info "사용법: $0 -m /path/to/model"
        exit 1
    fi

    if [ ! -d "$MODEL_PATH" ] && [ ! -f "$MODEL_PATH" ]; then
        log_error "모델 경로를 찾을 수 없습니다: $MODEL_PATH"
        exit 1
    fi

    log_info "사전 조건 확인 완료"
}

# 카메라 확인
check_cameras() {
    log_info "카메라 확인 중..."

    IFS=',' read -ra CAMERA_ARRAY <<< "$CAMERA_INDICES"
    for idx in "${CAMERA_ARRAY[@]}"; do
        if [ ! -e "/dev/video$idx" ]; then
            log_warn "카메라를 찾을 수 없습니다: /dev/video$idx"
        else
            log_info "카메라 확인됨: /dev/video$idx"
        fi
    done
}

# USB 장치 확인 (로봇)
check_robot() {
    log_info "로봇 연결 확인 중..."

    if ls /dev/ttyUSB* 1>/dev/null 2>&1 || ls /dev/ttyACM* 1>/dev/null 2>&1; then
        log_info "USB 시리얼 장치 확인됨"
    else
        log_warn "USB 시리얼 장치를 찾을 수 없습니다. 로봇이 연결되어 있는지 확인하세요."
    fi
}

# Docker 실행 명령 구성
build_docker_command() {
    local docker_cmd="docker run --rm -it"

    # GPU 지원
    if [ "$USE_CUDA" = true ]; then
        docker_cmd+=" --runtime=nvidia --gpus all"
    fi

    # 네트워크 설정
    docker_cmd+=" --network=host"

    # 장치 마운트
    # USB 시리얼 장치
    for dev in /dev/ttyUSB* /dev/ttyACM*; do
        if [ -e "$dev" ]; then
            docker_cmd+=" --device=$dev"
        fi
    done

    # 카메라 장치
    IFS=',' read -ra CAMERA_ARRAY <<< "$CAMERA_INDICES"
    for idx in "${CAMERA_ARRAY[@]}"; do
        if [ -e "/dev/video$idx" ]; then
            docker_cmd+=" --device=/dev/video$idx"
        fi
    done

    # 볼륨 마운트
    docker_cmd+=" -v $PROJECT_ROOT:/workspace"
    docker_cmd+=" -v $MODEL_PATH:/models"
    docker_cmd+=" -v $OUTPUT_DIR:/outputs"

    # 환경 변수
    docker_cmd+=" -e CUDA_VISIBLE_DEVICES=0"

    # 이미지 이름
    docker_cmd+=" $IMAGE_NAME"

    echo "$docker_cmd"
}

# 추론 명령 구성
build_inference_command() {
    local inference_cmd="python -m lerobot.scripts.control_robot"

    inference_cmd+=" --robot.type=$ROBOT_TYPE"
    inference_cmd+=" --control.type=record"
    inference_cmd+=" --control.fps=$FPS"
    inference_cmd+=" --control.policy.path=/models"
    inference_cmd+=" --control.policy.type=$POLICY_TYPE"

    # 카메라 설정
    IFS=',' read -ra CAMERA_ARRAY <<< "$CAMERA_INDICES"
    local cam_count=0
    for idx in "${CAMERA_ARRAY[@]}"; do
        inference_cmd+=" --robot.cameras.cam$cam_count.type=opencv"
        inference_cmd+=" --robot.cameras.cam$cam_count.index=$idx"
        inference_cmd+=" --robot.cameras.cam$cam_count.fps=$FPS"
        ((cam_count++))
    done

    echo "$inference_cmd"
}

# 메인 실행
main() {
    parse_args "$@"

    log_info "=== Lerobot 추론 실행 ==="
    log_info "로봇 타입: $ROBOT_TYPE"
    log_info "카메라 인덱스: $CAMERA_INDICES"
    log_info "FPS: $FPS"
    log_info "CUDA 사용: $USE_CUDA"
    log_info "모델 경로: $MODEL_PATH"
    log_info "정책 타입: $POLICY_TYPE"

    check_prerequisites
    check_cameras
    check_robot

    # 출력 디렉토리 생성
    mkdir -p "$OUTPUT_DIR"

    # Docker 명령 구성
    DOCKER_CMD=$(build_docker_command)
    INFERENCE_CMD=$(build_inference_command)

    log_debug "Docker 명령: $DOCKER_CMD"
    log_debug "추론 명령: $INFERENCE_CMD"

    log_info "추론 시작..."
    log_info "종료하려면 Ctrl+C를 누르세요."
    echo ""

    # 실행
    eval "$DOCKER_CMD $INFERENCE_CMD"
}

main "$@"
