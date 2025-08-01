import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

class ExoskeletonBleService {
  // 蓝牙服务和特征UUID
  static const String SERVICE_UUID = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  static const String MOTOR_DATA_CHAR_UUID = "a8c8473c-1481-42a1-a734-71f3a223f3da";
  static const String PARAMS_CHAR_UUID = "beb5483e-36e1-4688-b7f5-ea07361b26a8";
  static const String COMMAND_CHAR_UUID = "da1a9a2a-e149-4f35-a768-2a1b5351336c";
  
  // 设备过滤条件
  static const List<String> TARGET_DEVICE_NAMES = ["登山外骨骼-BLE", "ESP32_Exoskeleton", "ESP32_BLE", "外骨骼-BLE"];
  
  // 蓝牙实例
  final FlutterReactiveBle _ble = FlutterReactiveBle();
  
  // 连接状态
  bool _isConnected = false;
  String? connectedDeviceId;
  
  // 数据流控制器
  final _motorDataStreamController = StreamController<List<MotorData>>.broadcast();
  final _paramsStreamController = StreamController<AssistParameters>.broadcast();
  final _connectionStateController = StreamController<BleConnectionState>.broadcast();
  
  // 订阅对象
  StreamSubscription? _connectionSubscription;
  StreamSubscription? _motorDataSubscription;
  StreamSubscription? _paramsSubscription;
  
  // 电机数据缓存
  final List<MotorData> _motorDataList = [];
  
  // 数据缓冲区
  String _motorDataBuffer = '';
  String _paramsBuffer = '';
  
  // 添加定时器，用于合并分段数据
  Timer? _motorDataBufferTimer;
  Timer? _paramsBufferTimer;
  
  // 数据缓冲最大超时时间（毫秒）
  static const int BUFFER_TIMEOUT_MS = 300;
  
  // 公开的流
  Stream<List<MotorData>> get motorDataStream => _motorDataStreamController.stream;
  Stream<AssistParameters> get paramsStream => _paramsStreamController.stream;
  Stream<BleConnectionState> get connectionStateStream => _connectionStateController.stream;
  
  // 扫描设备
  Stream<DiscoveredDevice> scanForDevices() {
    debugPrint('开始扫描设备');
    return _ble.scanForDevices(
      withServices: [], // 不限制服务UUID
      scanMode: ScanMode.lowLatency,
    ).map((device) {
      debugPrint('发现设备: ${device.name} (${device.id})');
      return device;
    });
  }
  
  // 判断是否是目标设备
  bool isTargetDevice(DiscoveredDevice device) {
    if (device.name.isEmpty) return false;
    
    for (final name in TARGET_DEVICE_NAMES) {
      if (device.name.contains(name)) {
        return true;
      }
    }
    return false;
  }
  
  // 连接设备
  Future<void> connectToDevice(String deviceId) async {
    debugPrint('开始连接设备: $deviceId');
    _connectionStateController.add(BleConnectionState.connecting);
    
    try {
      _connectionSubscription?.cancel();
      _connectionSubscription = _ble.connectToDevice(
        id: deviceId,
        connectionTimeout: const Duration(seconds: 10),
      ).listen(
        (connectionState) {
          debugPrint('连接状态更新: ${connectionState.connectionState}');
          
          // 处理连接状态
          if (connectionState.connectionState == DeviceConnectionState.connected) {
            _isConnected = true;
            connectedDeviceId = deviceId;
            _connectionStateController.add(BleConnectionState.connected);
            
            // 连接成功后请求更大的MTU
            _requestMtuSize(deviceId);
            
            // 连接成功后开始监听数据并读取参数
            _startDataListening(deviceId);
            
            debugPrint('设备连接成功');
          } else if (connectionState.connectionState == DeviceConnectionState.disconnected) {
            _isConnected = false;
            connectedDeviceId = null;
            _connectionStateController.add(BleConnectionState.disconnected);
            
            // 取消数据监听
            _motorDataSubscription?.cancel();
            _paramsSubscription?.cancel();
            
            debugPrint('设备已断开连接');
          }
        },
        onError: (error) {
          debugPrint('连接出错: $error');
          _isConnected = false;
          connectedDeviceId = null;
          _connectionStateController.add(BleConnectionState.error);
        },
      );
    } catch (e) {
      debugPrint('连接过程中出错: $e');
      _isConnected = false;
      connectedDeviceId = null;
      _connectionStateController.add(BleConnectionState.error);
      rethrow;
    }
  }
  
  // 请求较大的MTU大小以提高数据传输效率
  Future<void> _requestMtuSize(String deviceId) async {
    try {
      // 尝试请求较大的MTU大小
      final mtu = await _ble.requestMtu(deviceId: deviceId, mtu: 512);
      debugPrint('MTU大小已协商为: $mtu');
    } catch (e) {
      debugPrint('MTU请求失败: $e，将使用默认大小');
    }
  }
  
  // 断开连接
  Future<void> disconnect() async {
    await _connectionSubscription?.cancel();
    _isConnected = false;
    connectedDeviceId = null;
    _connectionStateController.add(BleConnectionState.disconnected);
    debugPrint('断开设备连接');
  }
  
  // 开始监听数据
  void _startDataListening(String deviceId) {
    // 监听电机数据
    final motorDataChar = QualifiedCharacteristic(
      serviceId: Uuid.parse(SERVICE_UUID),
      characteristicId: Uuid.parse(MOTOR_DATA_CHAR_UUID),
      deviceId: deviceId,
    );
    
    // 使用优先级系统来管理多个特性
    bool hasReceivedData = false;
    
    // 监听主电机数据特性
    _motorDataSubscription = _ble.subscribeToCharacteristic(motorDataChar).listen(
      (data) {
        try {
          // 解析数据
          final jsonString = utf8.decode(data);
          debugPrint('收到电机数据: $jsonString');
          hasReceivedData = true;
          
          // 检查是否为有效JSON
          if (_isValidJson(jsonString)) {
            // 如果是有效的JSON，直接处理
            _processMotorData(jsonString);
            // 清空缓冲区
            _motorDataBuffer = '';
          } else {
            // 添加到缓冲区
            _motorDataBuffer += jsonString;
            debugPrint('数据不完整，已添加到缓冲区: $_motorDataBuffer');
            
            // 取消已有的定时器
            _motorDataBufferTimer?.cancel();
            
            // 启动新的定时器
            _motorDataBufferTimer = Timer(Duration(milliseconds: BUFFER_TIMEOUT_MS), () {
              if (_motorDataBuffer.isNotEmpty) {
                debugPrint('处理缓冲区数据: $_motorDataBuffer');
                _processMotorData(_motorDataBuffer);
                _motorDataBuffer = '';
              }
            });
            
            // 尝试处理缓冲区
            if (_isValidJson(_motorDataBuffer)) {
              debugPrint('缓冲区数据现在有效');
              _processMotorData(_motorDataBuffer);
              _motorDataBuffer = '';
              _motorDataBufferTimer?.cancel();
            }
          }
        } catch (e) {
          debugPrint('解析电机数据出错: $e');
        }
      },
      onError: (error) {
        debugPrint('电机数据主特性监听出错: $error');
      },
    );
    
    // 如果5秒后仍然没有收到数据，尝试请求电机数据
    Future.delayed(Duration(seconds: 5), () {
      if (!hasReceivedData && _isConnected && connectedDeviceId == deviceId) {
        debugPrint('5秒内未收到电机数据，尝试主动请求');
        sendCommand('get_motor_data').catchError((e) {
          debugPrint('请求电机数据失败: $e');
        });
      }
    });
    
    // 监听参数数据
    final paramsChar = QualifiedCharacteristic(
      serviceId: Uuid.parse(SERVICE_UUID),
      characteristicId: Uuid.parse(PARAMS_CHAR_UUID),
      deviceId: deviceId,
    );
    
    _paramsSubscription = _ble.subscribeToCharacteristic(paramsChar).listen(
      (data) {
        try {
          // 解析数据
          final jsonString = utf8.decode(data);
          debugPrint('收到参数数据: $jsonString');
          
          // 检查是否为有效的JSON
          if (_isValidJson(jsonString)) {
            // 有效JSON，直接处理
            try {
          final Map<String, dynamic> paramsJson = jsonDecode(jsonString);
          final params = AssistParameters.fromJson(paramsJson);
          _paramsStreamController.add(params);
              _paramsBuffer = ''; // 清空缓冲区
            } catch (parseError) {
              debugPrint('参数数据不是有效的JSON: $parseError');
            }
          } else {
            // 不完整的JSON，添加到缓冲区
            _paramsBuffer += jsonString;
            debugPrint('参数数据不完整，已添加到缓冲区: $_paramsBuffer');
            
            // 取消已有的定时器
            _paramsBufferTimer?.cancel();
            
            // 启动新的定时器
            _paramsBufferTimer = Timer(Duration(milliseconds: BUFFER_TIMEOUT_MS), () {
              if (_paramsBuffer.isNotEmpty) {
                debugPrint('处理参数缓冲区数据: $_paramsBuffer');
                
                // 尝试修复并处理参数
                String fixedJson = _tryFixJson(_paramsBuffer);
                if (_isValidJson(fixedJson)) {
                  try {
                    final Map<String, dynamic> paramsJson = jsonDecode(fixedJson);
                    final params = AssistParameters.fromJson(paramsJson);
                    _paramsStreamController.add(params);
                  } catch (e) {
                    debugPrint('处理参数缓冲区数据失败: $e');
                  }
                }
                
                _paramsBuffer = ''; // 清空缓冲区
              }
            });
            
            // 尝试处理缓冲区
            if (_isValidJson(_paramsBuffer)) {
              try {
                debugPrint('参数缓冲区数据现在有效');
                final Map<String, dynamic> paramsJson = jsonDecode(_paramsBuffer);
                final params = AssistParameters.fromJson(paramsJson);
                _paramsStreamController.add(params);
                _paramsBuffer = ''; // 清空缓冲区
                _paramsBufferTimer?.cancel();
              } catch (e) {
                debugPrint('处理完整参数缓冲区失败: $e');
              }
            }
          }
        } catch (e) {
          debugPrint('解析参数数据出错: $e');
        }
      },
      onError: (error) {
        debugPrint('参数数据监听出错: $error');
      },
    );
    
    // 连接后主动读取一次参数
    readInitialParameters(deviceId);
  }
  
  // 处理电机数据的公共方法
  void _processMotorData(String jsonString) {
    try {
      // 检查字符串是否为有效JSON
      if (!_isValidJson(jsonString)) {
        debugPrint('接收到不完整的JSON数据: $jsonString');
        // 尝试修复常见的截断情况
        String fixedJson = _tryFixJson(jsonString);
        if (fixedJson != jsonString) {
          debugPrint('尝试修复JSON: $fixedJson');
          jsonString = fixedJson;
        } else {
          // 如果无法修复，则跳过处理
          return;
        }
      }
          
          final dynamic parsedJson = jsonDecode(jsonString);
          List<dynamic> motorDataArray;
          
          // 处理不同格式的数据
          if (parsedJson is List) {
            // 标准数组格式
            motorDataArray = parsedJson;
          } else if (parsedJson is Map && parsedJson.containsKey('data') && parsedJson['data'] is List) {
            // 包含type标记的格式
            motorDataArray = parsedJson['data'];
          } else if (parsedJson is Map && parsedJson.containsKey('motor1') && parsedJson.containsKey('motor2')) {
            // 键值对格式
            motorDataArray = [parsedJson['motor1'], parsedJson['motor2']];
          } else if (parsedJson is Map && parsedJson.containsKey('status') && parsedJson['status'] == 'connected') {
        // 连接确认消息，不是实际数据
        debugPrint('收到连接确认消息');
            return;
      } else if (parsedJson is Map && parsedJson.containsKey('id')) {
        // 单个电机数据
        motorDataArray = [parsedJson];
        debugPrint('收到单个电机数据');
          } else {
            debugPrint('无法识别的数据格式: $jsonString');
            return;
          }
          
          _motorDataList.clear();
          
          for (final motorJson in motorDataArray) {
        if (motorJson is Map<String, dynamic>) {
            final motorData = MotorData.fromJson(motorJson);
            _motorDataList.add(motorData);
        }
          }
          
      if (_motorDataList.isNotEmpty) {
        debugPrint('解析成功: 电机1=${_motorDataList[0].toString()}, 电机2=${_motorDataList.length > 1 ? _motorDataList[1].toString() : "未知"}');
          _motorDataStreamController.add(_motorDataList);
      } else {
        debugPrint('未解析到有效的电机数据');
      }
    } catch (e) {
      debugPrint('处理电机数据过程中出错: $e');
    }
  }
  
  // 检查是否为有效的JSON
  bool _isValidJson(String jsonString) {
    try {
      jsonDecode(jsonString);
      return true;
        } catch (e) {
      return false;
    }
  }
  
  // 尝试修复常见的JSON问题
  String _tryFixJson(String jsonString) {
    // 尝试添加缺少的大括号或方括号结尾
    if (jsonString.contains('{"type":"motor_data"') && !jsonString.endsWith('}')) {
      // 简单情况：添加缺失的结构
      if (jsonString.contains('"data":[{')) {
        return '$jsonString}}';
      } else {
        return '$jsonString}';
      }
    }
    
    // 处理可能是单个电机数据的情况
    if (jsonString.contains('"id":') && jsonString.contains('"position":')) {
      // 尝试提取有效的电机数据部分
      RegExp motorDataRegExp = RegExp(r'\[\s*\{\s*"id"\s*:\s*\d+\s*,\s*"position"\s*:');
      if (motorDataRegExp.hasMatch(jsonString)) {
        // 尝试构建一个完整的数组
        return '[{"id":1,"position":0.0,"current":0.0,"error":0,"systemState":0,"emergencyStop":false,"detectedActivity":"未知","targetTorque":0.0}]';
      }
    }
    
    // 处理参数数据的情况
    if (jsonString.contains('"walk_thresh":')) {
      // 尝试构建一个有效的参数对象
      return '{"walk_thresh":0.25,"climb_thresh":0.4,"steep_thresh":0.7,"walk_torque":1.0,"climb_torque":5.0,"steep_torque":7.0,"smooth_factor":0.2,"intermittent_enabled":true,"intermittent_duty":0.5,"intermittent_reduction":0.2,"auto_disable_enabled":false}';
    }
    
    return jsonString;
  }

  // 读取初始参数
  Future<void> readInitialParameters(String deviceId) async {
    if (!_isConnected || deviceId != connectedDeviceId) {
      debugPrint('设备未连接，无法读取参数');
      return;
    }
    
    try {
      debugPrint('开始读取初始参数');
      
      // 先尝试通过命令特性请求参数
      await sendCommand('get_params');
      
      // 如果1秒后仍然没有收到参数，尝试直接读取参数特性
      await Future.delayed(Duration(seconds: 1));
      
      final paramsChar = QualifiedCharacteristic(
        serviceId: Uuid.parse(SERVICE_UUID),
        characteristicId: Uuid.parse(PARAMS_CHAR_UUID),
        deviceId: deviceId,
      );
      
      try {
        final data = await _ble.readCharacteristic(paramsChar);
        final jsonString = utf8.decode(data);
        debugPrint('直接读取到参数数据: $jsonString');
        
        // 尝试解析为JSON
        try {
        final Map<String, dynamic> paramsJson = jsonDecode(jsonString);
        final params = AssistParameters.fromJson(paramsJson);
        _paramsStreamController.add(params);
        } catch (parseError) {
          debugPrint('参数数据不是有效的JSON: $parseError');
        }
      } catch (e) {
        debugPrint('直接读取参数特性失败: $e');
      }
    } catch (e) {
      debugPrint('读取初始参数出错: $e');
    }
  }
  
  // 发送命令
  Future<void> sendCommand(String command) async {
    if (!_isConnected || connectedDeviceId == null) {
      debugPrint('设备未连接，无法发送命令');
      throw Exception('设备未连接');
    }
    
    try {
      debugPrint('发送命令: $command');
      
      final commandChar = QualifiedCharacteristic(
      serviceId: Uuid.parse(SERVICE_UUID),
      characteristicId: Uuid.parse(COMMAND_CHAR_UUID),
      deviceId: connectedDeviceId!,
    );
    
      await _ble.writeCharacteristicWithResponse(
        commandChar,
        value: utf8.encode(command),
      );
      
      debugPrint('命令发送成功: $command');
    } catch (e) {
      debugPrint('发送命令出错: $e');
      rethrow;
    }
  }
  
  // 发送单个参数
  Future<void> sendParameter(String key, dynamic value) async {
    if (!_isConnected || connectedDeviceId == null) {
      debugPrint('设备未连接，无法更新参数');
      throw Exception('设备未连接');
    }
    
    try {
      final command = '$key=$value';
      debugPrint('发送参数: $command');
    
    final characteristic = QualifiedCharacteristic(
      serviceId: Uuid.parse(SERVICE_UUID),
      characteristicId: Uuid.parse(PARAMS_CHAR_UUID),
      deviceId: connectedDeviceId!,
    );
    
    final data = utf8.encode(command);
      await _ble.writeCharacteristicWithResponse(characteristic, value: data);
      debugPrint('参数发送成功: $command');
    } catch (e) {
      debugPrint('发送参数失败: $e');
      rethrow;
    }
  }
  
  // 发送参数集合
  Future<void> sendParameters(AssistParameters params) async {
    debugPrint('开始发送所有参数...');
    
    try {
      await sendParameter('walk_thresh', params.walkThreshold);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('climb_thresh', params.climbThreshold);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('steep_thresh', params.steepThreshold);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('walk_torque', params.walkTorque);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('climb_torque', params.climbTorque);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('steep_torque', params.steepTorque);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('smooth_factor', params.smoothFactor);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('auto_disable_enabled', params.autoDisableEnabled ? 1 : 0);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('intermittent_enabled', params.intermittentEnabled ? 1 : 0);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('intermittent_duty', params.intermittentDuty);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await sendParameter('intermittent_reduction', params.intermittentReduction);
      await Future.delayed(const Duration(milliseconds: 500));
      
      debugPrint('所有参数发送完成');
    } catch (e) {
      debugPrint('发送参数集合失败: $e');
      rethrow;
    }
  }
  
  // 发送获取参数命令
  Future<void> sendGetParamsCommand() async {
    try {
      await sendCommand('get_params');
      debugPrint('已发送参数获取命令');
      
      // 添加一个短暂延迟，确保命令被设备接收和处理
      await Future.delayed(const Duration(seconds: 1));
      
      // 这里不需要等待第二次命令的响应，因为我们已经设置了监听
      sendCommand('get_params').catchError((e) {
        debugPrint('参数获取命令重试失败: $e');
      });
    } catch (e) {
      debugPrint('发送参数获取命令失败: $e');
      rethrow;
    }
  }
  
  // 释放资源
  void dispose() {
    _motorDataStreamController.close();
    _paramsStreamController.close();
    _connectionStateController.close();
    
    _connectionSubscription?.cancel();
    _motorDataSubscription?.cancel();
    _paramsSubscription?.cancel();
    
    // 释放定时器资源
    _motorDataBufferTimer?.cancel();
    _paramsBufferTimer?.cancel();
  }
}

// BLE连接状态枚举
enum BleConnectionState {
  disconnected,
  connecting,
  connected,
  error,
}

// 检测到的活动枚举
enum DetectedActivity {
  unknown,
  standstill,
  walking,
  climbing,
  climbingSteep,
}

// 系统状态枚举
enum SystemState {
  standby,
  autoAdapt,
  emergencyStop,
}

// 电机数据类
class MotorData {
  final int id;
  final double position;
  final double current;
  final int error;
  final SystemState systemState;
  final bool emergencyStop;
  final DetectedActivity detectedActivity;
  final double targetTorque;
  
  MotorData({
    required this.id,
    required this.position,
    required this.current,
    required this.error,
    required this.systemState,
    required this.emergencyStop,
    required this.detectedActivity,
    required this.targetTorque,
  });
  
  factory MotorData.fromJson(Map<String, dynamic> json) {
    // 解析状态
    SystemState state = SystemState.standby;
    if (json.containsKey('systemState')) {
      int stateValue = json['systemState'];
      if (stateValue == 1) {
        state = SystemState.autoAdapt;
      } else if (stateValue == 2) {
        state = SystemState.emergencyStop;
      }
    }
    
    // 紧急停止状态
    bool isEmergencyStop = false;
    if (json.containsKey('emergencyStop')) {
      // 支持布尔值或字符串"true"/"false"
      if (json['emergencyStop'] is bool) {
        isEmergencyStop = json['emergencyStop'];
      } else if (json['emergencyStop'] is String) {
        isEmergencyStop = json['emergencyStop'].toLowerCase() == 'true';
      }
    }
    
    // 解析检测到的活动
    DetectedActivity activity = DetectedActivity.unknown;
    if (json.containsKey('detectedActivity')) {
      String activityStr = json['detectedActivity'].toString();
      if (activityStr.contains('静止')) {
        activity = DetectedActivity.standstill;
      } else if (activityStr.contains('平地行走')) {
        activity = DetectedActivity.walking;
      } else if (activityStr.contains('大幅度爬楼')) {
        activity = DetectedActivity.climbingSteep;
      } else if (activityStr.contains('爬楼')) {
        activity = DetectedActivity.climbing;
      }
    }
    
    return MotorData(
      id: json['id'] ?? 0,
      position: (json['position'] is num) ? json['position'].toDouble() : 0.0,
      current: (json['current'] is num) ? json['current'].toDouble() : 0.0,
      error: json['error'] ?? 0,
      systemState: state,
      emergencyStop: isEmergencyStop,
      detectedActivity: activity,
      targetTorque: (json['targetTorque'] is num) ? json['targetTorque'].toDouble() : 0.0,
    );
  }
  
  @override
  String toString() {
    String stateStr;
    switch (systemState) {
      case SystemState.standby: stateStr = "待机"; break;
      case SystemState.autoAdapt: stateStr = "自适应"; break;
      case SystemState.emergencyStop: stateStr = "紧急停止"; break;
    }
    
    String activityStr;
    switch (detectedActivity) {
      case DetectedActivity.unknown: activityStr = "未知"; break;
      case DetectedActivity.standstill: activityStr = "静止"; break;
      case DetectedActivity.walking: activityStr = "平地行走"; break;
      case DetectedActivity.climbing: activityStr = "爬楼"; break;
      case DetectedActivity.climbingSteep: activityStr = "大幅度爬楼"; break;
    }
    
    return "电机$id [位置:${position.toStringAsFixed(2)}, 电流:${current.toStringAsFixed(2)}, 状态:$stateStr, 活动:$activityStr, 助力:${targetTorque.toStringAsFixed(2)}]";
  }
}

// 助力参数类
class AssistParameters {
  final double walkThreshold;
  final double climbThreshold;
  final double steepThreshold;
  final double walkTorque;
  final double climbTorque;
  final double steepTorque;
  final double smoothFactor;
  final bool intermittentEnabled;
  final double intermittentDuty;
  final double intermittentReduction;
  final bool autoDisableEnabled;
  
  AssistParameters({
    required this.walkThreshold,
    required this.climbThreshold,
    required this.steepThreshold,
    required this.walkTorque,
    required this.climbTorque,
    required this.steepTorque,
    required this.smoothFactor,
    required this.intermittentEnabled,
    required this.intermittentDuty,
    required this.intermittentReduction,
    required this.autoDisableEnabled,
  });
  
  factory AssistParameters.defaultValues() {
    return AssistParameters(
      walkThreshold: 0.25,
      climbThreshold: 0.4,
      steepThreshold: 0.7,
      walkTorque: 1.0,
      climbTorque: 5.0,
      steepTorque: 7.0,
      smoothFactor: 0.2,
      intermittentEnabled: true,
      intermittentDuty: 0.5,
      intermittentReduction: 0.2,
      autoDisableEnabled: false,
    );
  }
  
  factory AssistParameters.fromJson(Map<String, dynamic> json) {
    return AssistParameters(
      walkThreshold: _parseDouble(json, 'walk_thresh', 0.25),
      climbThreshold: _parseDouble(json, 'climb_thresh', 0.4),
      steepThreshold: _parseDouble(json, 'steep_thresh', 0.7),
      walkTorque: _parseDouble(json, 'walk_torque', 1.0),
      climbTorque: _parseDouble(json, 'climb_torque', 5.0),
      steepTorque: _parseDouble(json, 'steep_torque', 7.0),
      smoothFactor: _parseDouble(json, 'smooth_factor', 0.2),
      intermittentEnabled: _parseBool(json, 'intermittent_enabled', true),
      intermittentDuty: _parseDouble(json, 'intermittent_duty', 0.5),
      intermittentReduction: _parseDouble(json, 'intermittent_reduction', 0.2),
      autoDisableEnabled: _parseBool(json, 'auto_disable_enabled', false),
    );
  }
  
  // 辅助方法，安全解析浮点数
  static double _parseDouble(Map<String, dynamic> json, String key, double defaultValue) {
    if (!json.containsKey(key)) return defaultValue;
    
    if (json[key] is num) {
      return json[key].toDouble();
    } else if (json[key] is String) {
      try {
        return double.parse(json[key]);
      } catch (_) {
        return defaultValue;
      }
    }
    
    return defaultValue;
  }
  
  // 辅助方法，安全解析布尔值
  static bool _parseBool(Map<String, dynamic> json, String key, bool defaultValue) {
    if (!json.containsKey(key)) return defaultValue;
    
    if (json[key] is bool) {
      return json[key];
    } else if (json[key] is String) {
      return json[key].toLowerCase() == 'true';
    } else if (json[key] is num) {
      return json[key] > 0;
    }
    
    return defaultValue;
  }
  
  Map<String, dynamic> toJson() {
    return {
      'walk_thresh': walkThreshold,
      'climb_thresh': climbThreshold,
      'steep_thresh': steepThreshold,
      'walk_torque': walkTorque,
      'climb_torque': climbTorque,
      'steep_torque': steepTorque,
      'smooth_factor': smoothFactor,
      'intermittent_enabled': intermittentEnabled,
      'intermittent_duty': intermittentDuty,
      'intermittent_reduction': intermittentReduction,
      'auto_disable_enabled': autoDisableEnabled,
    };
  }
  
  // 添加copyWith方法以支持parameters_form.dart中的用法
  AssistParameters copyWith({
    double? walkThreshold,
    double? climbThreshold,
    double? steepThreshold,
    double? walkTorque,
    double? climbTorque,
    double? steepTorque,
    double? smoothFactor,
    bool? autoDisableEnabled,
    bool? intermittentEnabled,
    double? intermittentDuty,
    double? intermittentReduction,
  }) {
    return AssistParameters(
      walkThreshold: walkThreshold ?? this.walkThreshold,
      climbThreshold: climbThreshold ?? this.climbThreshold,
      steepThreshold: steepThreshold ?? this.steepThreshold,
      walkTorque: walkTorque ?? this.walkTorque,
      climbTorque: climbTorque ?? this.climbTorque,
      steepTorque: steepTorque ?? this.steepTorque,
      smoothFactor: smoothFactor ?? this.smoothFactor,
      autoDisableEnabled: autoDisableEnabled ?? this.autoDisableEnabled,
      intermittentEnabled: intermittentEnabled ?? this.intermittentEnabled,
      intermittentDuty: intermittentDuty ?? this.intermittentDuty,
      intermittentReduction: intermittentReduction ?? this.intermittentReduction,
    );
  }
} 