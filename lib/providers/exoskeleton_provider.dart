import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart' as permission;
import '../services/ble_service.dart';

class ExoskeletonProvider extends ChangeNotifier {
  final ExoskeletonBleService bleService = ExoskeletonBleService();
  
  List<DiscoveredDevice> discoveredDevices = [];
  List<MotorData> motorData = [];
  AssistParameters params = AssistParameters.defaultValues();
  BleConnectionState connectionState = BleConnectionState.disconnected;
  bool isScanning = false;
  String? scanErrorMessage;
  
  StreamSubscription? _scanSubscription;
  StreamSubscription? _connectionStateSubscription;
  StreamSubscription? _motorDataSubscription;
  StreamSubscription? _paramsSubscription;
  
  ExoskeletonProvider() {
    _setupListeners();
  }
  
  void _setupListeners() {
    _connectionStateSubscription = bleService.connectionStateStream.listen((state) {
      connectionState = state;
      notifyListeners();
    });
    
    _motorDataSubscription = bleService.motorDataStream.listen((dataList) {
      motorData = dataList;
      notifyListeners();
    });
    
    _paramsSubscription = bleService.paramsStream.listen((newParams) {
      params = newParams;
      notifyListeners();
    });
  }

  Future<bool> requestPermissions() async {
    // 检测设备的Android版本，Android 12以上需要不同的权限
    bool hasPermissions = false;
    
    try {
      // 先检查位置服务是否开启
      if (!(await permission.Permission.location.serviceStatus.isEnabled)) {
        scanErrorMessage = "请开启位置服务，蓝牙扫描需要使用位置信息";
        notifyListeners();
        return false;
      }
      
      // 请求位置权限（Android所有版本都需要）
      if (!(await permission.Permission.location.status.isGranted)) {
        var locationStatus = await permission.Permission.location.request();
        if (!locationStatus.isGranted) {
          scanErrorMessage = "需要位置权限才能使用蓝牙功能";
          notifyListeners();
          return false;
        }
      }
      
      // 尝试请求Android 12特有的权限
      try {
        // 请求蓝牙扫描权限
        if (await permission.Permission.bluetoothScan.status.isDenied) {
          final status = await permission.Permission.bluetoothScan.request();
          if (status.isDenied) {
            debugPrint('蓝牙扫描权限被拒绝');
            scanErrorMessage = "请在设置中允许蓝牙扫描权限";
            notifyListeners();
            return false;
          }
        }
        
        // 请求蓝牙连接权限
        if (await permission.Permission.bluetoothConnect.status.isDenied) {
          final status = await permission.Permission.bluetoothConnect.request();
          if (status.isDenied) {
            debugPrint('蓝牙连接权限被拒绝');
            scanErrorMessage = "请在设置中允许蓝牙连接权限";
            notifyListeners();
            return false;
          }
        }
        
        // 如果代码执行到这里，说明可能是Android 12+并且所有权限已获取
        hasPermissions = true;
      } catch (e) {
        // 捕获可能是因为旧版Android不支持这些权限而导致的异常
        debugPrint('尝试请求新版Android蓝牙权限时出错: $e');
        // 尝试使用旧版权限
        var status = await permission.Permission.bluetooth.request();
        hasPermissions = status.isGranted;
      }
      
      if (!hasPermissions) {
        scanErrorMessage = "无法获取蓝牙所需权限，请在设置中手动开启";
        notifyListeners();
        return false;
      }
      
      return true;
    } catch (e) {
      debugPrint('权限请求过程出错: $e');
      scanErrorMessage = "权限请求失败: $e";
      notifyListeners();
      return false;
    }
  }
  
  // 添加连接成功回调
  Function? onConnectionSuccess;
  
  // 自动连接开关
  bool _autoConnectEnabled = true;
  
  // 设置自动连接开关
  void setAutoConnectEnabled(bool enabled) {
    _autoConnectEnabled = enabled;
    debugPrint('自动连接已${enabled ? "启用" : "禁用"}');
  }
  
  // 设置连接成功回调
  void setConnectionSuccessCallback(Function callback) {
    onConnectionSuccess = callback;
    debugPrint('已设置连接成功回调');
  }
  
  // 清除连接成功回调
  void clearConnectionSuccessCallback() {
    onConnectionSuccess = null;
    debugPrint('已清除连接成功回调');
  }
  
  // 打开系统设置，让用户手动授予权限
  Future<void> openSettings() async {
    await permission.openAppSettings();
  }
  
  Future<void> startScan() async {
    discoveredDevices = [];
    scanErrorMessage = null;
    
    bool hasPermissions = await requestPermissions();
    if (!hasPermissions) {
      return;
    }
    
    isScanning = true;
    notifyListeners();
    
    _scanSubscription?.cancel();
    _scanSubscription = bleService.scanForDevices().listen(
      (device) {
        debugPrint('发现设备: ${device.name} (${device.id}), RSSI: ${device.rssi}');
        
        // 检查是否已经存在相同ID的设备
        final deviceIndex = discoveredDevices.indexWhere((d) => d.id == device.id);
        
        // 更新或添加设备
        if (deviceIndex >= 0) {
          discoveredDevices[deviceIndex] = device;
        } else {
          discoveredDevices.add(device);
        }
        
        // 检查是否是目标外骨骼设备，如果是且自动连接已启用，则自动连接
        if (isTargetDevice(device) && _autoConnectEnabled) {
          debugPrint('发现目标外骨骼设备，开始自动连接: ${device.name} (${device.id})');
          stopScan(); // 停止扫描
          connectToDevice(device.id); // 自动连接
        }
        
        notifyListeners();
      },
      onError: (error) {
        debugPrint('扫描错误: $error');
        scanErrorMessage = "扫描出错: $error";
        isScanning = false;
        notifyListeners();
      },
      onDone: () {
        debugPrint('扫描完成');
        isScanning = false;
        notifyListeners();
      }
    );
    
    // 30秒后停止扫描
    await Future.delayed(const Duration(seconds: 30));
    await stopScan();
  }
  
  Future<void> stopScan() async {
    await _scanSubscription?.cancel();
    isScanning = false;
    notifyListeners();
  }
  
  Future<void> connectToDevice(String deviceId) async {
    await stopScan();
    
    // 创建一个Completer来等待连接完成
    final completer = Completer<void>();
    
    // 临时订阅连接状态
    StreamSubscription? tempConnectionSub;
    tempConnectionSub = bleService.connectionStateStream.listen((state) {
      debugPrint('连接状态变化: $state');
      if (state == BleConnectionState.connected) {
        // 连接成功
        debugPrint('设备连接成功，完成连接过程');
        tempConnectionSub?.cancel();
        if (!completer.isCompleted) completer.complete();
      } else if (state == BleConnectionState.error || state == BleConnectionState.disconnected) {
        // 连接失败
        debugPrint('设备连接失败: $state');
        tempConnectionSub?.cancel();
        if (!completer.isCompleted) completer.completeError('连接失败: $state');
      }
    });
    
    // 设置连接超时
    Timer(Duration(seconds: 15), () {
      if (!completer.isCompleted) {
        tempConnectionSub?.cancel();
        completer.completeError('连接超时');
      }
    });
    
    try {
      // 开始连接
      await bleService.connectToDevice(deviceId);
      
      // 等待连接完成或失败
      await completer.future;
      
      // 连接成功后等待一小段时间，然后在后台刷新参数
      if (isDeviceConnected()) {
        await Future.delayed(const Duration(milliseconds: 500));
        // 静默获取参数，不影响UI显示
        refreshParameters().catchError((e) {
          debugPrint('初始参数获取失败: $e');
        });
        
        // 尝试获取电机数据
        requestMotorData().catchError((e) {
          debugPrint('初始电机数据获取失败: $e');
        });
        
        // 设置定期刷新电机数据
        _setupPeriodicDataRefresh();
        
        // 如果设置了连接成功回调，则调用
        if (onConnectionSuccess != null) {
          debugPrint('调用连接成功回调');
          onConnectionSuccess!();
        }
      }
    } catch (e) {
      debugPrint('连接过程中出错: $e');
      tempConnectionSub?.cancel();
      rethrow;
    }
  }
  
  // 定期刷新数据定时器
  Timer? _periodicRefreshTimer;
  
  void _setupPeriodicDataRefresh() {
    // 取消已有的定时器
    _periodicRefreshTimer?.cancel();
    
    // 设置新的定时器，每2秒刷新一次电机数据
    _periodicRefreshTimer = Timer.periodic(Duration(seconds: 2), (timer) {
      if (isDeviceConnected()) {
        requestMotorData().catchError((e) {
          // 静默失败，不需要处理
        });
      } else {
        timer.cancel();
      }
    });
  }
  
  // 主动请求电机数据
  Future<void> requestMotorData() async {
    if (isDeviceConnected()) {
      try {
        await bleService.sendCommand('get_motor_data');
        debugPrint('已请求电机数据');
      } catch (e) {
        debugPrint('请求电机数据失败: $e');
        rethrow;
      }
    }
  }
  
  Future<void> disconnect() async {
    _periodicRefreshTimer?.cancel();
    await bleService.disconnect();
    notifyListeners();
  }
  
  Future<void> sendCommand(String command) async {
    await bleService.sendCommand(command);
  }
  
  Future<void> enableMotor(int motorId) async {
    await bleService.sendCommand('enable_motor,$motorId');
  }
  
  Future<void> disableMotor(int motorId) async {
    await bleService.sendCommand('disable_motor,$motorId');
  }
  
  Future<void> startAutoAdapt(int motorId) async {
    await bleService.sendCommand('start_auto_adapt,$motorId');
  }
  
  Future<void> stopAutoAdapt(int motorId) async {
    await bleService.sendCommand('stop_auto_adapt,$motorId');
  }
  
  // 判断设备是否符合目标条件
  bool isTargetDevice(DiscoveredDevice device) {
    return bleService.isTargetDevice(device);
  }
  
  // 判断是否有任何电机处于紧急停止状态
  bool isAnyMotorInEmergencyStop() {
    for (final motor in motorData) {
      if (motor.systemState == SystemState.emergencyStop) {
        return true;
      }
    }
    return false;
  }
  
  // 根据ID获取电机数据
  MotorData? getMotorDataById(int id) {
    try {
      return motorData.firstWhere((motor) => motor.id == id);
    } catch (e) {
      return null;
    }
  }
  
  // 紧急停止
  Future<void> emergencyStop() async {
    await bleService.sendCommand('emergency_stop');
  }
  
  // 解除紧急停止
  Future<void> resetEmergencyStop() async {
    await bleService.sendCommand('reset_emergency_stop');
  }
  
  // 刷新参数
  Future<void> refreshParameters() async {
    if (isDeviceConnected()) {
      await bleService.sendCommand('get_params');
      debugPrint('已请求参数数据');
    }
  }
  
  // 静默刷新参数（不显示错误）
  Future<void> silentRefreshParameters() async {
    if (isDeviceConnected()) {
      try {
        await bleService.sendCommand('get_params');
      } catch (e) {
        // 忽略错误
      }
    }
  }
  
  // 判断设备是否已连接
  bool isDeviceConnected() {
    return connectionState == BleConnectionState.connected;
  }
  
  @override
  void dispose() {
    _scanSubscription?.cancel();
    _connectionStateSubscription?.cancel();
    _motorDataSubscription?.cancel();
    _paramsSubscription?.cancel();
    _periodicRefreshTimer?.cancel();
    super.dispose();
  }
} 