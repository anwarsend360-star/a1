# دليل سريع لنقل وتشغيل تجربة WAN Compression Lab 2 Routers

هذا الملف مخصص للطرف الآخر لفتح المجلد وفهم خطوات التشغيل بسرعة.

## ما يجب نسخه

انسخ كامل مجلد `wan-compression-lab-2routers` إلى المستودع أو الجهاز الجديد.

## ما يحتويه المجلد

- `run_experiment_2routers.sh`  : سكريبت تشغيل التجربة الكاملة
- `scripts/`                  : سكريبتات الإعداد والتوليد والقياس
- `topologies/wan-topology-2routers.yml` : تعريف الشبكة إن كان `containerlab` متاحًا
- `data/`                     : بيانات الاختبار
- `results/`                  : نتائج التشغيل

## المتطلبات الأساسية

1. Docker
2. Python 3
3. صلاحية root أو `sudo`
4. (اختياري) `containerlab` إذا أردت استخدام ملف الطوبولوجيا بدلاً من الشبكة اليدوية

## خطوات التشغيل

1. افتح المجلد:
   ```bash
   cd /path/to/wan-compression-lab-2routers
   ```
2. اجعل السكريبتات قابلة للتنفيذ:
   ```bash
   chmod +x run_experiment_2routers.sh scripts/*.sh scripts/*.py
   chmod +x run_directly.sh
   ```
3. شغل التجربة:
   ```bash
   ./run_directly.sh
   ```

> إذا نقلت هذا المجلد للطرف الآخر، فاستخدم `run_directly.sh` لتشغيل التجربة مباشرة.

## أين تظهر النتائج

- النتائج النهائية في ملف:
  - `results/raw/all_results.csv`
- التحليل الإحصائي يخرج إلى:
  - `results/processed/`

## ملاحظات مهمة

- السكريبت ينشئ أربع حاويات Docker: `source`, `destination`, `wan-router1`, `wan-router2`
- إذا كان `containerlab` مثبتًا، سيستخدم ملف الطوبولوجيا الموجود في `topologies/wan-topology-2routers.yml`
- لإيقاف البيئة بعد التشغيل، استخدم:
  ```bash
  sudo containerlab destroy -t topologies/wan-topology-2routers.yml
  ```

> هذا الملف مصمم لتسهيل نقل المجلد والتركيز على تشغيل التجربة دون الحاجة لقراءة كل الملفات.
