FROM python:3.12-slim

ARG APT_MIRROR=mirrors.ustc.edu.cn
ARG PIP_INDEX=https://mirrors.ustc.edu.cn/pypi/simple

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1 \
    TZ=Asia/Taipei \
    DATA_DIR=/app/data

# 加速 apt（Debian trixie 使用 deb822 格式的 sources）；APT_MIRROR=deb.debian.org 即用官方源
RUN set -eux; \
    sed -i "s|deb.debian.org|${APT_MIRROR}|g" /etc/apt/sources.list.d/debian.sources 2>/dev/null || true; \
    sed -i "s|deb.debian.org|${APT_MIRROR}|g" /etc/apt/sources.list 2>/dev/null || true; \
    apt-get -o Acquire::Retries=10 -o Acquire::http::Timeout=60 update && \
    apt-get -o Acquire::Retries=10 -o Acquire::http::Timeout=60 install -y --no-install-recommends \
        ffmpeg ca-certificates tzdata && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY . .

# 依賴都有 cp312 wheel（amd64 / arm64），不需要編譯器
RUN pip3 install --timeout 60 --retries 10 \
        -i "${PIP_INDEX}" \
        -r requirements.txt

# 資料初始化 + 啟動（config.json / cookie.txt / sn_list.txt / aniGamer.db 自動生成）
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod +x /usr/local/bin/docker-entrypoint.sh

VOLUME ["/app/data"]
ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
