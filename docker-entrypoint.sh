#!/bin/sh
# aniGamerPlus 容器進入點
# 把持久化資料集中在 $DATA_DIR（預設 /app/data），並用 symlink 接回程式工作目錄，
# 讓 config.json / cookie.txt / sn_list.txt / aniGamer.db / logs / temp / bangumi
# 全部自動生成並落在同一個 bind mount 目錄裡。
set -eu

DATA_DIR="${DATA_DIR:-/app/data}"

mkdir -p "$DATA_DIR/logs" "$DATA_DIR/temp" "$DATA_DIR/bangumi"

# config.json：以官方 config-sample.json 為範本自動生成，只覆寫容器必要的兩項
if [ ! -f "$DATA_DIR/config.json" ]; then
    echo "[entrypoint] 生成 config.json（官方 template）"
    DATA_DIR="$DATA_DIR" python3 - <<'PY'
import json, os

data_dir = os.environ['DATA_DIR']
with open('/app/config-sample.json', encoding='utf-8') as f:
    cfg = json.load(f)

# 容器必要覆寫：對外開放 Dashboard、資料目錄交給 bind mount
cfg['bangumi_dir'] = ''
cfg['temp_dir'] = ''
cfg.setdefault('dashboard', {})['host'] = '0.0.0.0'
cfg['dashboard']['port'] = int(os.environ.get('DASHBOARD_PORT', cfg['dashboard'].get('port', 5000)))

with open(os.path.join(data_dir, 'config.json'), 'w', encoding='utf-8') as f:
    json.dump(cfg, f, ensure_ascii=False, indent=4)
PY
fi

# cookie.txt：空檔案（之後用 Dashboard 或手動貼入）
[ -f "$DATA_DIR/cookie.txt" ] || : > "$DATA_DIR/cookie.txt"

# aniGamer.db：空檔案，程式啟動時自動建表
[ -f "$DATA_DIR/aniGamer.db" ] || : > "$DATA_DIR/aniGamer.db"

# sn_list.txt：以官方 sn_list-sample.txt 為範本
if [ ! -f "$DATA_DIR/sn_list.txt" ]; then
    echo "[entrypoint] 生成 sn_list.txt（官方 template）"
    cp /app/sn_list-sample.txt "$DATA_DIR/sn_list.txt"
fi

# 把程式工作目錄下的路徑接回資料目錄
for item in config.json cookie.txt sn_list.txt aniGamer.db logs temp bangumi; do
    ln -sfn "$DATA_DIR/$item" "/app/$item"
done

echo "[entrypoint] 資料目錄: $DATA_DIR"
ls -1 "$DATA_DIR"

exec python3 -u aniGamerPlus.py "$@"
