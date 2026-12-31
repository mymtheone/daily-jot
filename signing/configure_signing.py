"""给 Flutter 生成的 android/app/build.gradle(.kts) 配置固定 release 签名。

Flutter 默认让 release 使用 debug 签名；CI 上 debug keystore 每次随机生成，
导致每次 APK 签名不同、无法覆盖安装。本脚本把 release 指向仓库内的固定 keystore。
由 .github/workflows/flutter.yml 在重新生成 android 目录后调用。
"""
import pathlib

# 兼容 Flutter 生成的 Kotlin DSL 与旧版 Groovy DSL 两种构建脚本
kts = pathlib.Path('android/app/build.gradle.kts')
groovy = pathlib.Path('android/app/build.gradle')
p = kts if kts.exists() else groovy
s = p.read_text()

# Kotlin DSL：注入 signingConfigs.release 并让 release buildType 使用它
if p == kts:
    cfg = '''    signingConfigs {
        create("release") {
            keyAlias = "dailyjot"
            keyPassword = "dailyjot2026"
            storeFile = file("release.jks")
            storePassword = "dailyjot2026"
        }
    }
'''
    s = s.replace('android {', 'android {\n' + cfg, 1)
    s = s.replace(
        'signingConfig = signingConfigs.getByName("debug")',
        'signingConfig = signingConfigs.getByName("release")',
    )
    ok = 'signingConfigs.getByName("release")' in s
# Groovy DSL：等价的 release 签名配置注入
else:
    cfg = '''    signingConfigs {
        release {
            keyAlias 'dailyjot'
            keyPassword 'dailyjot2026'
            storeFile file('release.jks')
            storePassword 'dailyjot2026'
        }
    }
'''
    s = s.replace('android {', 'android {\n' + cfg, 1)
    s = s.replace(
        'signingConfig signingConfigs.debug',
        'signingConfig signingConfigs.release',
    )
    ok = 'signingConfig signingConfigs.release' in s

assert ok, '未能把 release 指向固定签名（Flutter 模板可能已变化）'
p.write_text(s)
print('已为 release 配置固定签名:', p)
