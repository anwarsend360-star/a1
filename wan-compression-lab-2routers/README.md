# WAN Compression Lab 2 Routers

مشروع تجريبي لإعداد بيئة WAN باستخدام Containerlab وقياس أداء ضغط البيانات ونقلها بين مصدر ووجهة عبر رابط بين راوترين.

## الهيكلية

- topologies/wan-topology-2routers.yml
- frr-router1/
- frr-router2/
- scripts/wan_configurer_2routers.sh
- scripts/generate_test_data.py
- scripts/compression_benchmark.py
- scripts/statistical_analysis.py
- run_experiment_2routers.sh
- data/textual/
- data/binary/
- results/raw/
- results/processed/
- results/figures/

## التعليمات

1. ثبت Docker و Containerlab.
2. اجعل السكريبتات قابلة للتنفيذ:

```bash
chmod +x run_experiment_2routers.sh scripts/*.sh scripts/*.py
chmod +x run_directly.sh
```

3. شغّل التجربة:

```bash
./run_directly.sh
```

> بدلاً من الأمر السابق، يمكنك تشغيل الملف المحمول مباشرة إذا كان موجودًا في المجلد.

> ملاحظة: السكريبت سيحاول تثبيت الأدوات اللازمة داخل الحاويات بعد نشر البيئة.
> الحاويات تستخدم مجلدات مشتركة:
> - `/scripts`
> - `/data`
> - `/results`
