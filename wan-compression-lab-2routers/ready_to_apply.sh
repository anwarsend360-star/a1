#!/bin/bash

# هذا السكريبت جاهز للتطبيق مباشرة داخل مجلد wan-compression-lab-2routers
# بعد نقله إلى المستودع أو الجهاز الجديد.

set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

echo "=== بدء تشغيل تجربة WAN Compression Lab ==="

echo "1) تأكد من وجود الأدوات الأساسية: docker و python3"
command -v docker >/dev/null 2>&1 || { echo "ERROR: docker غير مثبت"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 غير مثبت"; exit 1; }

if [ "$(id -u)" -ne 0 ] && ! command -v sudo >/dev/null 2>&1; then
  echo "ERROR: مطلوب صلاحيات root أو sudo لتشغيل هذا السكريبت"
  exit 1
fi

chmod +x run_experiment_2routers.sh scripts/*.sh scripts/*.py 2>/dev/null || true
chmod +x run_directly.sh 2>/dev/null || true

echo "2) تشغيل التجربة باستخدام السكريبت المحمول"
./run_directly.sh

echo "=== انتهى التشغيل ==="
