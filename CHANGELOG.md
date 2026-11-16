===============================================================================
ПРОЕКТ: кастомное ядро Android для Xiaomi 11T Pro (vili) — дерево Hitomatito
Дата создания документа: 2026-10-25 (вечер)
Собрано по материалам migration-pack от предыдущей сессии (START-HERE.md, 43 раздела)
===============================================================================

ЦЕЛЬ
----
Собрать ядро 5.4.302 из репозитория автора Hitomatito (vili-hitcore) БЕЗ своих
правок в конфиге (кроме необходимы для нашей системы — ограничении по RAM/диску).
Выход: out/vili-hitcore-v31.zip (AnyKernel3).

ПОРЯДОК ТЕСТА (согласовано):
1. Сборка (фон, ~1.5-2 часа), out/vili-hitcore-v31.zip
2. Распаковать zip, достать boot.img => fastboot boot (ТЕСТ БЕЗ ПРОШИВКИ)
3. Только при успешной загрузке => adb sideload zip через recovery
   (их zip флашит boot + vendor_boot + dtbo — без проверки не шиндить!)


ССЫЛКИ
------
- Репо (цель):    https://github.com/Hitomatito/vili-hitcore   [main @ 2d1a143d, 12.09.2026]
- Сабмодуль:      https://github.com/rifsxd/KernelSU-Next.git [@ 9b08e888]
- База дерева:    https://github.com/xiaomi-lisa-devs/android_kernel_qcom_sm8350 (5.4.302)
- Clang r522817:  https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/heads/main/clang-r522817
- Сборка доков/справка прошлых сессий: migration-pack (общая папка Windows):
  /media/sf_.../migration-pack/docs/START-HERE.md, LINKS-AND-FACTS.md, OLD-TREE-INFO.txt
  /media/sf_.../migration-pack/{ref,tmod,scripts}


...
Full history: see releases.
