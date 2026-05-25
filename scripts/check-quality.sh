#!/usr/bin/env bash

# ==============================================================================
# Quality Gate Check Script for Antigravity IDE
# 
# 이 스크립트는 린트, 포맷, 정적 타입, 보안성, 비밀키 유출 검사 및 테스트를
# 일괄 수행하여 프로젝트 품질을 보증합니다.
# ==============================================================================

set -euo pipefail

# Set PYTHONPATH to root directory to allow import of src.* modules
export PYTHONPATH=.

# ANSI Color Codes
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Check if python files exist in src/
# If no python files exist, warn and pass (since this is an empty template)
PYTHON_FILES_COUNT=$(find src -name "*.py" 2>/dev/null | wc -l || echo 0)
if [ "$PYTHON_FILES_COUNT" -eq 0 ]; then
    echo -e "${YELLOW}[WARNING] src/ 디렉토리에 Python 파일이 존재하지 않습니다.${NC}"
    echo -e "${YELLOW}빈 템플릿 상태이므로 모든 검사를 스킵하고 성공 처리합니다.${NC}"
    echo -e "\n${GREEN}====================================================${NC}"
    echo -e "${GREEN}    🎉 EMPTY TEMPLATE - QUALITY GATE PASSED 🎉        ${NC}"
    echo -e "${GREEN}====================================================${NC}"
    exit 0
fi

echo -e "${BLUE}====================================================${NC}"
echo -e "${BLUE}        Starting Antigravity Quality Gate           ${NC}"
echo -e "${BLUE}====================================================${NC}"

# Ensure uv is installed
if ! command -v uv &> /dev/null; then
    echo -e "${RED}[ERROR] 'uv' 패키지 매니저가 설치되어 있지 않습니다.${NC}"
    echo -e "설치 가이드: curl -LsSf https://astral.sh/uv/install.sh | sh"
    exit 1
fi

# ==============================================================================
# Step 1: Secrets & Key Leak Scan
# ==============================================================================
echo -e "\n${BLUE}[Step 1/5] Secrets & Key Leak Scan...${NC}"

# Secrets detection regex for sensitive patterns in source files (excluding env/tests/scripts)
# API keys, passwords, secrets, tokens with minimum length of 8 chars
SECRETS_PATTERN="(API_KEY|SECRET_KEY|PASSWORD|TOKEN|SECRET|CREDENTIALS|AWS_ACCESS|PRIVATE_KEY)\s*=\s*['\"][a-zA-Z0-9_\-\.\+\=\/]{8,}['\"]"

FOUND_SECRETS=$(grep -rnE "${SECRETS_PATTERN}" src/ --exclude-dir=__pycache__ || true)

if [ -n "${FOUND_SECRETS}" ]; then
    echo -e "${RED}[FAIL] 소스 코드(src/) 내에 하드코딩된 시크릿이 발견되었습니다!${NC}"
    echo -e "${YELLOW}${FOUND_SECRETS}${NC}"
    echo -e "${RED}보안 유출 방지를 위해 환경 변수나 .env 파일을 사용해 주세요.${NC}"
    exit 1
else
    echo -e "${GREEN}[PASS] 하드코딩된 시크릿 검출 없음.${NC}"
fi

# ==============================================================================
# Step 2: Code Formatting & Lint Check (Ruff)
# ==============================================================================
echo -e "\n${BLUE}[Step 2/5] Running Ruff Lint & Format Checks...${NC}"

echo "1) Ruff Format Check..."
if ! uv run ruff format --check src/ tests/ ; then
    echo -e "${RED}[FAIL] 코드 포맷팅 검사 실패. 'uv run ruff format src/ tests/'를 실행하여 해결하세요.${NC}"
    exit 1
fi

echo "2) Ruff Lint Check..."
if ! uv run ruff check src/ tests/ ; then
    echo -e "${RED}[FAIL] 린트 검사 실패. 'uv run ruff check --fix src/ tests/'로 자동 수정이 가능한지 확인하세요.${NC}"
    exit 1
fi

echo -e "${GREEN}[PASS] Ruff 포맷팅 및 린트 검사 통과.${NC}"

# ==============================================================================
# Step 3: Security Static Analysis (Bandit)
# ==============================================================================
echo -e "\n${BLUE}[Step 3/5] Running Bandit Security Scan...${NC}"

if ! uv run bandit -c pyproject.toml -r src/ ; then
    echo -e "${RED}[FAIL] Bandit 보안 정적 분석에서 잠재적 취약점이 발견되었습니다.${NC}"
    exit 1
fi
echo -e "${GREEN}[PASS] Bandit 보안 분석 통과.${NC}"

# ==============================================================================
# Step 4: Type Check (Pyright)
# ==============================================================================
echo -e "\n${BLUE}[Step 4/5] Running Pyright Type Check...${NC}"

if ! uv run pyright src/ ; then
    echo -e "${RED}[FAIL] Pyright 타입 체크 실패.${NC}"
    exit 1
fi
echo -e "${GREEN}[PASS] Pyright 타입 체크 통과.${NC}"

# ==============================================================================
# Step 5: Run Unit Tests (Pytest with Coverage)
# ==============================================================================
echo -e "\n${BLUE}[Step 5/5] Running Pytest Suite...${NC}"

if ! uv run pytest ; then
    echo -e "${RED}[FAIL] Pytest 단위 테스트 혹은 커버리지 기준 달성에 실패했습니다.${NC}"
    exit 1
fi
echo -e "${GREEN}[PASS] Pytest 단위 테스트 및 커버리지 통과.${NC}"

# ==============================================================================
# Summary
# ==============================================================================
echo -e "\n${GREEN}====================================================${NC}"
echo -e "${GREEN}    🎉 ALL QUALITY GATE CHECKS PASSED SUCCESSFULLY 🎉  ${NC}"
echo -e "${GREEN}====================================================${NC}"
exit 0
