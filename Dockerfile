FROM python:3.12-slim

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1 \
    TZ=Asia/Taipei

# 使用國內鏡像加速 apt（Debian trixie 使用 deb822 格式的 sources）
RUN set -eux; \
    sed -i 's|deb.debian.org|mirrors.ustc.edu.cn|g' /etc/apt/sources.list.d/debian.sources 2>/dev/null || true; \
    sed -i 's|deb.debian.org|mirrors.ustc.edu.cn|g' /etc/apt/sources.list 2>/dev/null || true; \
    apt-get -o Acquire::Retries=10 -o Acquire::http::Timeout=60 update && \
    apt-get -o Acquire::Retries=10 -o Acquire::http::Timeout=60 install -y --no-install-recommends \
        ffmpeg ca-certificates tzdata && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY . .

# 依賴都有 cp312 wheel（amd64 / arm64），不需要編譯器
RUN pip3 install --timeout 60 --retries 10 \
        -i https://mirrors.ustc.edu.cn/pypi/simple \
        -r requirements.txt

ENTRYPOINT [ "python3", "-u", "aniGamerPlus.py" ]
