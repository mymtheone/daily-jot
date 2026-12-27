# 值班表 App — Android APK 打包指南

## 环境准备（本机尚未安装）

以下工具链必须安装后才能执行 `flutter build`：

### 1. 安装 Java/JDK（必需）
```bash
# Homebrew 方式
brew install openjdk@17

# 配置 JAVA_HOME
export JAVA_HOME=$(/usr/libexec/java_home -v 17)
```

### 2. 安装 Flutter SDK
```bash
brew tap felipead/flutter-intellij && brew install flutter
# 或从官网下载: https://docs.flutter.dev/get-started/install/macos
flutter --version   # 确认 >= 3.0.0
```

### 3. 安装 Android SDK & 命令行工具
```bash
brew install android-platform-tools   # adb

# 或通过 IDE 安装 Android Studio 自动获取
# 确认 platform-tools 可用
adb version
```

### 4. 连接真机调试（可选但推荐）
```bash
adb devices          # 确认设备已连接
adb shell            # 进入手机
```

---

## 项目结构

```
daily_jot/
├── pubspec.yaml                     # 依赖声明（已就绪）
├── analysis_options.yaml            # 分析配置
├── .gitignore
├── simulator.html                   # HTML 模拟器（最新版，功能最全）
├── lib/
│   ├── main.dart                    # 入口（时区初始化）
│   ├── models/duty_slot.dart        # 班次模型（旧：全天00-24,固定17:30夜班）
│   ├── engine/schedule_engine.dart  # 排班引擎（旧版节假日判定）
│   ├── engine/auto_scheduler.dart   # 自动排班（旧版轮替逻辑）
│   ├── engine/calendar_holidays.dart # 日历节假日（旧版）
│   ├── services/calendar_sync.dart  # 日历读写服务
│   ├── store/local_store.dart       # localStorage/store
│   ├── pages/home_page.dart         # 今日值班页
│   ├── pages/calendar_page.dart     # 班表月历页
│   ├── pages/settings_page.dart     # 设置页
│   └── widgets/day_detail_sheet.dart # 日详情面板
│   └── widgets/person_sheet.dart     # 手动覆盖面板
│   └── widgets/day_colors.dart       # 日期颜色定义
├── android/
│   └── app/src/main/AndroidManifest.xml # 仅日历权限 + label="值班表"
```

⚠️ **Dart 代码滞后于模拟器 v6** — Simulator 已有最新功能（季节班次、多轮替独立首班日等），但 `lib/` 下 Dart 文件仍沿用旧规则，打包前需同步。

---

## 打包步骤

### Step 1: 同步模拟器最新代码到 Dart
将 `simulator.html` 中的最新逻辑移植到 `lib/` 下的 Dart 文件：

| 特性 | Simulator (v6) | Dart 当前状态 |
|------|---------------|--------------|
| 默认人员 | 孙、陈、张、李 | ✅ 同步 |
| 季节班次 | 5-9月下午12-18晚18-8 / 10-4下午12-17:30晚17:30-8 | ❌ 待同步（旧17:30） |
| 周末节假日全天 | 08:00-次日08:00 | ❌ 待同步（旧00:00-24:00） |
| 轮替人员独立设置 | 每人独立首个轮替日+周期 | ❌ 待同步（旧全局rotateStart） |
| 下月顺延上月 | unit跨月累计不重置 | ❌ 待同步 |
| 值班费计算 | 上午不计/下午50/晚上100/周末400/法定600 | ❌ 未实现 |
| 调休上班日 | 按工作日计费 | ✅ 类型有但未按工作日计 |

### Step 2: 检查编译
```bash
cd /Users/sunhao/WorkBuddy/2026-12-26-19-21-03/daily_jot
flutter analyze    # 静态分析检查
```

### Step 3: 打包 Release APK
```bash
flutter build apk --release
```

产物路径:
```
build/app/outputs/flutter-apk/app-release.apk
```

### Step 4: 安装到真机
```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -n com.example.daily_jot/.MainActivity
```

---

## 已知问题与待解决

1. **本机无 Flutter SDK** — 无法在机器上执行编译
2. **无 JDK/Java** — Flutter 需要 Java 编译环境
3. **无 Android SDK** — `platforms` 目录不存在
4. **Dart 代码落后于模拟器** — 建议先完成 v6 同步再打包

---

## 替代方案

如果本机暂不方便安装开发环境，可以：

1. **使用 CI/CD**: GitHub Actions (`android-actions/setup-android`)
2. **使用 Firebase App Distribution**: 上传到内测
3. **远程编译后通过 ADB 安装**
4. **等待团队其他开发者有 Flutter 环境协助打包**
