#!/bin/bash
#
# LeRobot 사전학습 모델 다운로드 스크립트
# HuggingFace Hub에서 SOARM100/101 호환 Pick & Place 모델을 다운로드합니다.
#

set -e

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 기본 설정
DEFAULT_MODEL="lerobot/act_so100_real"
MODEL_DIR="../models"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 사용 가능한 모델 목록 (SOARM100/101 호환)
declare -A AVAILABLE_MODELS
AVAILABLE_MODELS=(
    ["act_so100_real"]="lerobot/act_so100_real"
    ["act_so100_sim"]="lerobot/act_so100_sim"
    ["act_aloha_sim"]="lerobot/act_aloha_sim_insertion_human"
    ["act_aloha_real"]="lerobot/act_aloha_sim_insertion_scripted"
    ["diffusion_pusht"]="lerobot/diffusion_pusht"
    ["tdmpc_pusht"]="lerobot/tdmpc_pusht"
)

# 함수: 사용법 출력
usage() {
    echo -e "${BLUE}사용법:${NC} $0 [옵션]"
    echo ""
    echo "옵션:"
    echo "  -m, --model MODEL_ID    다운로드할 모델 ID (기본값: $DEFAULT_MODEL)"
    echo "  -d, --dir DIRECTORY     모델 저장 디렉토리 (기본값: $MODEL_DIR)"
    echo "  -l, --list              사용 가능한 모델 목록 출력"
    echo "  -h, --help              이 도움말 출력"
    echo ""
    echo "예제:"
    echo "  $0                                    # 기본 모델 다운로드"
    echo "  $0 -m lerobot/act_so100_real          # 특정 모델 다운로드"
    echo "  $0 -d /custom/path                    # 사용자 지정 경로에 저장"
    echo "  $0 --list                             # 모델 목록 출력"
}

# 함수: 모델 목록 출력
list_models() {
    echo -e "${BLUE}=== 사용 가능한 LeRobot 사전학습 모델 ===${NC}"
    echo ""
    echo -e "${YELLOW}SOARM100/101 호환 모델:${NC}"
    for key in "${!AVAILABLE_MODELS[@]}"; do
        echo "  - ${AVAILABLE_MODELS[$key]}"
    done
    echo ""
    echo -e "${YELLOW}전체 모델 목록:${NC} https://huggingface.co/lerobot"
}

# 함수: 에러 출력
error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
    exit 1
}

# 함수: 정보 출력
info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

# 함수: 경고 출력
warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

# 함수: 필수 도구 확인
check_dependencies() {
    info "필수 도구 확인 중..."

    local missing_deps=()

    # huggingface-cli 확인
    if command -v huggingface-cli &> /dev/null; then
        info "huggingface-cli 발견됨"
        USE_HF_CLI=true
    else
        warn "huggingface-cli가 설치되어 있지 않습니다"
        USE_HF_CLI=false
    fi

    # git-lfs 확인
    if command -v git-lfs &> /dev/null || git lfs version &> /dev/null; then
        info "git-lfs 발견됨"
        USE_GIT_LFS=true
    else
        warn "git-lfs가 설치되어 있지 않습니다"
        USE_GIT_LFS=false
    fi

    # 둘 다 없으면 에러
    if [ "$USE_HF_CLI" = false ] && [ "$USE_GIT_LFS" = false ]; then
        error "huggingface-cli 또는 git-lfs가 필요합니다.

설치 방법:
  huggingface-cli: pip install huggingface_hub
  git-lfs: https://git-lfs.github.com/"
    fi
}

# 함수: 모델 디렉토리 생성
create_model_dir() {
    local dir="$1"

    # 상대 경로인 경우 스크립트 디렉토리 기준으로 변환
    if [[ "$dir" != /* ]]; then
        dir="$SCRIPT_DIR/$dir"
    fi

    if [ ! -d "$dir" ]; then
        info "모델 디렉토리 생성 중: $dir"
        mkdir -p "$dir" || error "디렉토리 생성 실패: $dir"
    fi

    echo "$dir"
}

# 함수: huggingface-cli로 다운로드
download_with_hf_cli() {
    local model_id="$1"
    local output_dir="$2"

    info "huggingface-cli를 사용하여 모델 다운로드 중..."
    info "모델: $model_id"
    info "저장 위치: $output_dir"
    echo ""

    # 진행 상황 표시와 함께 다운로드
    if ! huggingface-cli download "$model_id" \
        --local-dir "$output_dir/$(basename $model_id)" \
        --local-dir-use-symlinks False \
        --resume-download; then
        error "huggingface-cli 다운로드 실패"
    fi

    info "다운로드 완료!"
}

# 함수: git lfs로 다운로드
download_with_git_lfs() {
    local model_id="$1"
    local output_dir="$2"

    info "git-lfs를 사용하여 모델 다운로드 중..."
    info "모델: $model_id"
    info "저장 위치: $output_dir"
    echo ""

    local repo_url="https://huggingface.co/$model_id"
    local model_name=$(basename "$model_id")
    local target_dir="$output_dir/$model_name"

    # 이미 존재하는 경우
    if [ -d "$target_dir" ]; then
        warn "모델 디렉토리가 이미 존재합니다: $target_dir"
        read -p "덮어쓰시겠습니까? [y/N] " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            info "다운로드 취소됨"
            exit 0
        fi
        rm -rf "$target_dir"
    fi

    # git lfs 초기화
    git lfs install

    # 진행 상황 표시와 함께 클론
    GIT_LFS_SKIP_SMUDGE=0 git clone --progress "$repo_url" "$target_dir" || error "git clone 실패"

    info "다운로드 완료!"
}

# 함수: 모델 다운로드
download_model() {
    local model_id="$1"
    local output_dir="$2"

    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}  LeRobot 모델 다운로드${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""

    # huggingface-cli 우선 사용
    if [ "$USE_HF_CLI" = true ]; then
        download_with_hf_cli "$model_id" "$output_dir"
    elif [ "$USE_GIT_LFS" = true ]; then
        download_with_git_lfs "$model_id" "$output_dir"
    fi

    # 다운로드 결과 확인
    local model_name=$(basename "$model_id")
    local downloaded_path="$output_dir/$model_name"

    if [ -d "$downloaded_path" ]; then
        echo ""
        echo -e "${GREEN}========================================${NC}"
        echo -e "${GREEN}  다운로드 완료!${NC}"
        echo -e "${GREEN}========================================${NC}"
        echo ""
        info "모델 위치: $downloaded_path"
        info "파일 목록:"
        ls -lh "$downloaded_path" | head -20

        # 용량 확인
        local size=$(du -sh "$downloaded_path" | cut -f1)
        echo ""
        info "총 용량: $size"
    else
        error "다운로드 실패: 모델 디렉토리를 찾을 수 없습니다"
    fi
}

# 메인 스크립트
main() {
    local model_id="$DEFAULT_MODEL"
    local output_dir="$MODEL_DIR"

    # 인자 파싱
    while [[ $# -gt 0 ]]; do
        case $1 in
            -m|--model)
                model_id="$2"
                shift 2
                ;;
            -d|--dir)
                output_dir="$2"
                shift 2
                ;;
            -l|--list)
                list_models
                exit 0
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                error "알 수 없는 옵션: $1"
                ;;
        esac
    done

    # 의존성 확인
    check_dependencies

    # 모델 디렉토리 생성
    output_dir=$(create_model_dir "$output_dir")

    # 모델 다운로드
    download_model "$model_id" "$output_dir"
}

# 스크립트 실행
main "$@"
