#!/bin/bash
#
# check_hardware.sh - 하드웨어 상태 확인
# Jetson용 Lerobot 자동화 스크립트
#
# 확인 항목:
# - lsusb: USB 장치 목록
# - /dev/ttyUSB*: USB 시리얼 장치
# - /dev/video*: 비디오 장치
# - v4l2-ctl: 카메라 상세 정보
#

set -e  # 에러 발생 시 즉시 종료

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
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

log_section() {
    echo ""
    echo -e "${CYAN}========================================${NC}"
    echo -e "${CYAN}  $1${NC}"
    echo -e "${CYAN}========================================${NC}"
    echo ""
}

# 구분선 출력
print_separator() {
    echo "----------------------------------------"
}

# USB 장치 확인
check_usb_devices() {
    log_section "USB 장치 목록 (lsusb)"

    if command -v lsusb &> /dev/null; then
        lsusb
        echo ""

        # Logitech C270 카메라 확인
        if lsusb | grep -i "logitech" | grep -i "c270"; then
            log_info "Logitech C270 카메라 감지됨"
        elif lsusb | grep -i "logitech"; then
            log_info "Logitech 장치 감지됨 (C270이 아닐 수 있음)"
        fi

        # 시리얼 장치 확인 (일반적인 USB-Serial 어댑터)
        if lsusb | grep -iE "serial|uart|ch340|cp210|ftdi"; then
            log_info "USB 시리얼 어댑터 감지됨"
        fi
    else
        log_error "lsusb 명령을 찾을 수 없습니다."
        log_info "설치: sudo apt-get install usbutils"
    fi
}

# USB 시리얼 장치 확인
check_serial_devices() {
    log_section "USB 시리얼 장치 (/dev/ttyUSB*, /dev/ttyACM*)"

    local found=false

    # ttyUSB 장치
    if ls /dev/ttyUSB* 1>/dev/null 2>&1; then
        log_info "ttyUSB 장치:"
        ls -la /dev/ttyUSB*
        echo ""

        for dev in /dev/ttyUSB*; do
            if [ -e "$dev" ]; then
                # 장치 권한 확인
                if [ -r "$dev" ] && [ -w "$dev" ]; then
                    log_info "$dev: 읽기/쓰기 가능"
                else
                    log_warn "$dev: 권한 부족 (sudo usermod -aG dialout \$USER 실행 필요)"
                fi
            fi
        done
        found=true
    fi

    # ttyACM 장치
    if ls /dev/ttyACM* 1>/dev/null 2>&1; then
        log_info "ttyACM 장치:"
        ls -la /dev/ttyACM*
        echo ""

        for dev in /dev/ttyACM*; do
            if [ -e "$dev" ]; then
                if [ -r "$dev" ] && [ -w "$dev" ]; then
                    log_info "$dev: 읽기/쓰기 가능"
                else
                    log_warn "$dev: 권한 부족 (sudo usermod -aG dialout \$USER 실행 필요)"
                fi
            fi
        done
        found=true
    fi

    if [ "$found" = false ]; then
        log_warn "USB 시리얼 장치를 찾을 수 없습니다."
        log_info "로봇이 연결되어 있는지 확인하세요."
    fi
}

# 비디오 장치 확인
check_video_devices() {
    log_section "비디오 장치 (/dev/video*)"

    if ls /dev/video* 1>/dev/null 2>&1; then
        log_info "비디오 장치 목록:"
        ls -la /dev/video*
        echo ""

        # 각 장치 권한 확인
        for dev in /dev/video*; do
            if [ -e "$dev" ]; then
                if [ -r "$dev" ]; then
                    log_info "$dev: 읽기 가능"
                else
                    log_warn "$dev: 권한 부족 (sudo usermod -aG video \$USER 실행 필요)"
                fi
            fi
        done
    else
        log_warn "비디오 장치를 찾을 수 없습니다."
        log_info "카메라가 연결되어 있는지 확인하세요."
    fi
}

# v4l2-ctl을 사용한 카메라 상세 정보
check_v4l2_info() {
    log_section "카메라 상세 정보 (v4l2-ctl)"

    if ! command -v v4l2-ctl &> /dev/null; then
        log_warn "v4l2-ctl 명령을 찾을 수 없습니다."
        log_info "설치: sudo apt-get install v4l-utils"
        return
    fi

    if ! ls /dev/video* 1>/dev/null 2>&1; then
        log_warn "비디오 장치가 없어 건너뜁니다."
        return
    fi

    # 각 비디오 장치에 대해 정보 출력
    for dev in /dev/video*; do
        if [ -e "$dev" ]; then
            echo ""
            log_info "장치: $dev"
            print_separator

            # 장치 정보
            if v4l2-ctl -d "$dev" --info 2>/dev/null; then
                echo ""
            else
                log_warn "$dev: 정보를 가져올 수 없음 (캡처 장치가 아닐 수 있음)"
                continue
            fi

            # 지원 포맷 확인
            log_info "지원 포맷:"
            v4l2-ctl -d "$dev" --list-formats-ext 2>/dev/null | head -30 || true
            echo ""
        fi
    done
}

# 특정 카메라 인덱스 확인 (C270 설정용)
check_expected_cameras() {
    log_section "예상 카메라 인덱스 확인 (인덱스 0, 2)"

    local expected_indices=(0 2)
    local all_found=true

    for idx in "${expected_indices[@]}"; do
        if [ -e "/dev/video$idx" ]; then
            log_info "/dev/video$idx: 존재함"

            # v4l2-ctl로 장치 이름 확인
            if command -v v4l2-ctl &> /dev/null; then
                local device_name
                device_name=$(v4l2-ctl -d "/dev/video$idx" --info 2>/dev/null | grep "Card type" | cut -d':' -f2 | xargs)
                if [ -n "$device_name" ]; then
                    log_info "  장치 이름: $device_name"
                fi
            fi
        else
            log_warn "/dev/video$idx: 존재하지 않음"
            all_found=false
        fi
    done

    if [ "$all_found" = true ]; then
        log_info "모든 예상 카메라가 연결되어 있습니다."
    else
        log_warn "일부 카메라가 연결되지 않았습니다."
        log_info "C270 카메라 2대가 올바르게 연결되어 있는지 확인하세요."
    fi
}

# NVIDIA GPU 확인
check_nvidia_gpu() {
    log_section "NVIDIA GPU 상태"

    if command -v nvidia-smi &> /dev/null; then
        nvidia-smi
    else
        log_warn "nvidia-smi를 찾을 수 없습니다."
        log_info "Jetson에서는 tegrastats를 사용할 수 있습니다."

        if command -v tegrastats &> /dev/null; then
            log_info "tegrastats 사용 가능 (실행: tegrastats)"
        fi
    fi
}

# Docker 상태 확인
check_docker_status() {
    log_section "Docker 상태"

    if command -v docker &> /dev/null; then
        log_info "Docker 버전: $(docker --version)"

        # NVIDIA 런타임 확인
        if docker info 2>/dev/null | grep -q "nvidia"; then
            log_info "NVIDIA Container Runtime: 활성화됨"
        else
            log_warn "NVIDIA Container Runtime: 감지되지 않음"
        fi

        # lerobot 이미지 확인
        if docker image inspect "lerobot-jetson:latest" &> /dev/null; then
            log_info "lerobot-jetson 이미지: 존재함"
        else
            log_warn "lerobot-jetson 이미지: 존재하지 않음 (setup.sh 실행 필요)"
        fi
    else
        log_error "Docker가 설치되어 있지 않습니다."
    fi
}

# 요약 출력
print_summary() {
    log_section "하드웨어 확인 요약"

    local issues=()

    # USB 시리얼 확인
    if ls /dev/ttyUSB* 1>/dev/null 2>&1 || ls /dev/ttyACM* 1>/dev/null 2>&1; then
        echo -e "  ${GREEN}[OK]${NC} USB 시리얼 장치"
    else
        echo -e "  ${RED}[X]${NC} USB 시리얼 장치"
        issues+=("로봇 연결 확인 필요")
    fi

    # 카메라 확인
    if [ -e "/dev/video0" ] && [ -e "/dev/video2" ]; then
        echo -e "  ${GREEN}[OK]${NC} 카메라 (인덱스 0, 2)"
    elif ls /dev/video* 1>/dev/null 2>&1; then
        echo -e "  ${YELLOW}[!]${NC} 카메라 (일부만 감지됨)"
        issues+=("카메라 인덱스 확인 필요")
    else
        echo -e "  ${RED}[X]${NC} 카메라"
        issues+=("카메라 연결 확인 필요")
    fi

    # Docker 확인
    if command -v docker &> /dev/null; then
        echo -e "  ${GREEN}[OK]${NC} Docker"
    else
        echo -e "  ${RED}[X]${NC} Docker"
        issues+=("Docker 설치 필요")
    fi

    # GPU 확인
    if command -v nvidia-smi &> /dev/null || command -v tegrastats &> /dev/null; then
        echo -e "  ${GREEN}[OK]${NC} GPU"
    else
        echo -e "  ${YELLOW}[!]${NC} GPU (확인 불가)"
    fi

    echo ""

    # 문제 목록 출력
    if [ ${#issues[@]} -gt 0 ]; then
        log_warn "발견된 문제:"
        for issue in "${issues[@]}"; do
            echo "  - $issue"
        done
    else
        log_info "모든 하드웨어가 정상입니다!"
    fi
}

# 메인 실행
main() {
    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   Lerobot Jetson 하드웨어 상태 확인    ║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════╝${NC}"

    check_usb_devices
    check_serial_devices
    check_video_devices
    check_v4l2_info
    check_expected_cameras
    check_nvidia_gpu
    check_docker_status
    print_summary

    echo ""
    log_info "하드웨어 확인 완료!"
}

main "$@"
