# 外骨骼控制系统 (Exoskeleton Control System)

一个基于Flutter开发的外骨骼设备蓝牙控制应用，支持实时电机状态监控、参数调节和智能助力控制。

## 📱 应用概述

本应用是一个专业的外骨骼设备控制界面，通过蓝牙连接与外骨骼设备通信，实现：
- **智能设备扫描**：自动识别并连接目标外骨骼设备
- **实时状态监控**：显示双腿电机的位置、电流、助力等实时数据
- **活动检测**：识别用户当前活动状态（静止、行走、爬楼等）
- **参数调节**：支持阈值、力矩、平滑系数等参数的精确调节
- **安全控制**：提供紧急停止等安全保护功能

## 🏗️ 技术架构

### 核心技术栈
- **Flutter** (^3.8.1) - 跨平台UI框架
- **Provider** (^6.1.2) - 状态管理
- **flutter_reactive_ble** (^5.2.0) - 蓝牙低功耗通信
- **flutter_blue_plus** (^1.28.4) - 蓝牙功能增强
- **permission_handler** (^11.3.0) - 权限管理

### 项目结构
```
lib/
├── main.dart                    # 应用入口点
├── providers/
│   └── exoskeleton_provider.dart # 外骨骼设备状态管理
├── services/
│   └── ble_service.dart         # 蓝牙通信服务
├── screens/
│   ├── scan_screen.dart         # 设备扫描界面
│   └── control_screen.dart      # 控制主界面
├── widgets/
│   ├── motor_status_card.dart   # 电机状态卡片组件
│   └── parameters_form.dart     # 参数设置表单组件
└── utils/
    └── app_styles.dart          # 应用样式定义
```

## 🔧 功能特性

### 1. 蓝牙连接管理
- **自动扫描**：支持自动识别目标设备（登山外骨骼-BLE、ESP32_Exoskeleton等）
- **权限处理**：智能处理Android各版本的蓝牙权限要求
- **连接稳定性**：包含重连机制和连接状态监控
- **MTU优化**：自动协商最大传输单元以提高数据传输效率

### 2. 实时数据监控
```dart
// 电机数据结构
class MotorData {
  final int id;              // 电机ID (1=左腿, 2=右腿)
  final double position;     // 位置 (弧度)
  final double current;      // 电流 (安培)
  final double targetTorque; // 目标力矩 (牛米)
  final SystemState systemState;        // 系统状态
  final DetectedActivity detectedActivity; // 检测到的活动
  final bool emergencyStop;  // 紧急停止状态
}
```

### 3. 活动状态识别
应用能够实时识别用户的活动状态：
- **静止** - 用户处于静止状态
- **平地行走** - 正常步行
- **爬楼** - 上下楼梯
- **大幅度爬楼** - 陡峭楼梯或坡道

### 4. 参数调节系统
```dart
// 助力参数配置
class AssistParameters {
  final double walkThreshold;    // 行走检测阈值 (0.1-1.0 rad)
  final double climbThreshold;   // 爬楼检测阈值 (0.2-1.5 rad)
  final double steepThreshold;   // 大幅爬楼阈值 (0.5-2.0 rad)
  final double walkTorque;       // 行走助力力矩 (0-5 Nm)
  final double climbTorque;      // 爬楼助力力矩 (0-10 Nm)
  final double steepTorque;      // 大幅爬楼力矩 (0-15 Nm)
  final double smoothFactor;     // 力矩平滑系数 (0-0.5)
  final bool intermittentEnabled; // 间歇式辅助开关
  final double intermittentDuty;  // 间歇占空比 (0.1-0.9)
  final double intermittentReduction; // 间歇减少系数 (0-1.0)
  final bool autoDisableEnabled; // 自动失能开关
}
```

### 5. 安全保护机制
- **紧急停止**：一键停止所有电机运行
- **权限检查**：确保应用具有必要的蓝牙和位置权限
- **连接监控**：实时监控设备连接状态
- **数据校验**：对接收到的数据进行完整性检查

## 🔌 蓝牙通信协议

### 服务UUID
```
服务UUID: 4fafc201-1fb5-459e-8fcc-c5c9c331914b
```

### 特征UUID
```
电机数据特征: a8c8473c-1481-42a1-a734-71f3a223f3da
参数设置特征: beb5483e-36e1-4688-b7f5-ea07361b26a8
命令发送特征: da1a9a2a-e149-4f35-a768-2a1b5351336c
```

### 通信协议
- **数据格式**：JSON格式传输
- **数据缓冲**：支持分段数据接收和缓冲
- **命令系统**：支持get_motor_data、get_params、emergency_stop等命令
- **参数更新**：支持单个参数更新和批量参数设置

## 📱 用户界面

### 扫描界面 (ScanScreen)
- 蓝牙设备列表显示
- 自动连接开关
- 权限状态提示
- 故障排除指南

### 控制界面 (ControlScreen)
**电机控制标签页**：
- 左右腿电机状态显示
- 实时活动检测显示
- 助力值监控
- 电机启停控制按钮
- 紧急停止功能

**参数设置标签页**：
- 滑块式参数调节
- 实时数值显示
- 参数保存和重置
- 间歇式辅助配置

## 🚀 安装和运行

### 环境要求
- Flutter SDK ≥ 3.8.1
- Dart SDK ≥ 3.0.0
- Android SDK (for Android development)
- Xcode (for iOS development)

### 安装步骤
1. **克隆项目**
   ```bash
   git clone <repository-url>
   cd flutter_exoskeleton_control
   ```

2. **安装依赖**
   ```bash
   flutter pub get
   ```

3. **检查环境**
   ```bash
   flutter doctor
   ```

4. **运行应用**
   ```bash
   flutter run
   ```

### Android权限配置
在 `android/app/src/main/AndroidManifest.xml` 中确保包含以下权限：
```xml
<!-- 蓝牙权限 -->
<uses-permission android:name="android.permission.BLUETOOTH" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />

<!-- Android 12+ 新增权限 -->
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
```

## 🔍 故障排除

### 常见问题

**1. 无法扫描到设备**
- 确保蓝牙和位置服务已开启
- 检查应用权限是否完整授予
- 确认外骨骼设备已通电且处于可连接状态

**2. 连接失败**
- 检查设备是否已连接到其他设备
- 尝试重启蓝牙服务
- 确认设备距离在有效范围内

**3. 数据接收异常**
- 检查蓝牙连接稳定性
- 确认设备固件版本兼容性
- 查看调试日志获取详细错误信息

**4. 参数保存失败**
- 确认设备连接正常
- 检查参数值是否在有效范围内
- 尝试重新连接设备

### 调试建议
- 启用Flutter的调试模式查看详细日志
- 使用 `flutter logs` 命令查看实时日志
- 检查设备的蓝牙状态和信号强度

## 🛡️ 安全注意事项

1. **设备安全**：确保外骨骼设备的机械安全检查已完成
2. **紧急停止**：熟悉紧急停止按钮的位置和使用方法
3. **参数调节**：参数调节应谨慎进行，建议从小幅度开始
4. **环境安全**：在安全的环境中进行设备测试和使用
5. **数据保护**：避免在不安全的网络环境中传输设备数据

## 📄 开源协议

本项目采用 MIT 开源协议，详情请查看 [LICENSE](LICENSE) 文件。

## 🤝 贡献指南

欢迎提交 Issue 和 Pull Request 来改进项目：
1. Fork 本项目
2. 创建您的特性分支 (`git checkout -b feature/amazing-feature`)
3. 提交您的更改 (`git commit -m 'Add some amazing feature'`)
4. 推送到分支 (`git push origin feature/amazing-feature`)
5. 创建一个 Pull Request

## 📞 技术支持

如有技术问题或建议，请：
- 提交 GitHub Issue
- 查看项目 Wiki 文档
- 联系开发团队

---

**注意**：本应用仅供学习和研究使用，在实际医疗或康复应用中使用前，请确保通过相关的安全认证和医疗设备审批。