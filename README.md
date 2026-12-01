# MAS Microbus Life — Egyptian Microbus Life Simulator

لعبة محاكاة حياة وسواقة مكروباص مصرية ثلاثية الأبعاد لموبايلات Android، داخل محافظة البحيرة.
A 3D Egyptian microbus driving and life simulator for Android (Godot 4.3, GDScript), built to an APK by GitHub Actions.

**الحالة الحالية / Status:** المرحلة 1 (Core Driving) فقط. شوف `PROJECT_PROGRESS.md` للتفاصيل الحقيقية.

## الفكرة
قيادة مكروباص، نقل ركاب، مرور، فلوس، تطوير العربية، بيوت ومحلات، وحياة كاملة في مراكز البحيرة. المشروع بيتبني مرحلة مرحلة (شوف `ROADMAP.md`).

## تشغيل المشروع
1. نزّل Godot 4.3 (Standard): https://godotengine.org/download
2. افتح المجلد في Godot (Import `project.godot`) واضغط Play.
3. على الكمبيوتر: الأسهم أو WASD للقيادة، Space فرامل يد، E تشغيل/إيقاف المحرك، H كلاكس، L كشافات، C كاميرا، F الباب، Q/R الإشارات، X/Z غيار، T هيدروماتيك/منوال، Esc إعدادات.

## بناء APK
- كل push على `main` بيشغّل GitHub Actions (`.github/workflows/build-apk.yml`) ويبني APK.
- التحميل: صفحة **Releases** (الـ tag `apk-latest`) أو **Actions > آخر run > Artifacts**.
- البناء المحلي: Godot + Android SDK + export templates ثم `godot --headless --export-debug "Android" build/mas-microbus-life.apk`.

## هيكل الملفات
- `scripts/core` الحالة العامة، الحفظ، مدير الاقتصاد
- `scripts/vehicle` المكروباص، الفتيس، البنزين، الموديل
- `scripts/audio` الأصوات (مولّدة بالكود، بدون ملفات صوت)
- `scripts/camera` الكاميرات
- `scripts/world` عالم الاختبار الحالي
- `scripts/ui` الواجهة والأزرار والخريطة المصغرة
- `tools` اختبارات تشغيل بدون شاشة ولقطات شاشة

## الرخص
الخط: Cairo (SIL OFL، `fonts/OFL.txt`). كل المجسمات والأصوات مولّدة بالكود. لا مفاتيح API ولا اتصال بالإنترنت.
