import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/exoskeleton_provider.dart';
import 'control_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _autoConnectEnabled = true; // 默认启用自动连接
  
  @override
  void initState() {
    super.initState();
    // 初始化时就请求权限
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestPermissions();
      _setupConnectionCallback();
    });
  }

  void _setupConnectionCallback() {
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    provider.setConnectionSuccessCallback(() {
      debugPrint('ScanScreen: 连接成功回调被触发');
      // 确保在UI线程中执行导航
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          debugPrint('ScanScreen: 准备导航到控制页面');
          // 显示连接成功提示
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('连接成功！正在跳转到控制页面...'), duration: Duration(seconds: 1)),
          );
          
          // 导航到控制页面
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ControlScreen(),
            ),
          ).then((_) {
            // 页面返回后重新设置回调
            if (mounted) {
              _setupConnectionCallback();
            }
          });
        } else {
          debugPrint('ScanScreen: 组件已卸载，无法导航');
        }
      });
    });
  }

  @override
  void dispose() {
    // 清除连接成功回调
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    provider.clearConnectionSuccessCallback();
    super.dispose();
  }

  Future<void> _requestPermissions() async {
    await Provider.of<ExoskeletonProvider>(context, listen: false).requestPermissions();
  }

  void _startScan() {
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    provider.startScan();
  }

  void _stopScan() {
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    provider.stopScan();
  }

  void _connectToDevice(String deviceId) async {
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    try {
      // 显示连接中状态
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('正在连接到外骨骼设备...'), duration: Duration(seconds: 2)),
      );
      
      await provider.connectToDevice(deviceId);
      
      // 注意：连接成功后的导航逻辑已经移到回调函数中处理
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('连接失败: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExoskeletonProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('扫描外骨骼设备'),
      ),
      body: Column(
        children: [
          // 权限错误显示
          if (provider.scanErrorMessage != null)
            Container(
              margin: const EdgeInsets.all(8.0),
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: Colors.red.shade100,
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(color: Colors.red),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red),
                      SizedBox(width: 8.0),
                      Expanded(
                        child: Text(
                          provider.scanErrorMessage!,
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.0),
                  Text('蓝牙扫描需要位置和蓝牙权限，请确保已授予应用所需权限'),
                  SizedBox(height: 8.0),
                  ElevatedButton(
                    onPressed: () {
                      provider.openSettings();
                    },
                    child: Text('打开设置'),
                  ),
                  SizedBox(height: 8.0),
                  ElevatedButton(
                    onPressed: _requestPermissions,
                    child: Text('重试权限请求'),
                  ),
                ],
              ),
            ),

          // 自动连接开关
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: [
                Text('发现目标设备时自动连接:'),
                Switch(
                  value: _autoConnectEnabled,
                  onChanged: (value) {
                    setState(() {
                      _autoConnectEnabled = value;
                    });
                    
                    // 更新Provider中的自动连接设置
                    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
                    provider.setAutoConnectEnabled(_autoConnectEnabled);
                  },
                ),
              ],
            ),
          ),

          // 扫描控制按钮
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: provider.isScanning ? null : _startScan,
                  child: const Text('开始扫描'),
                ),
                const SizedBox(width: 16.0),
                ElevatedButton(
                  onPressed: provider.isScanning ? _stopScan : null,
                  child: const Text('停止扫描'),
                ),
              ],
            ),
          ),

          // 扫描状态指示
          provider.isScanning
              ? Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(width: 16.0),
                      Expanded(
                        child: Text(
                          _autoConnectEnabled 
                              ? '正在扫描设备，发现目标设备将自动连接...' 
                              : '正在扫描设备...'
                        ),
                      ),
                    ],
                  ),
                )
              : provider.discoveredDevices.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text('未发现设备，点击"开始扫描"查找设备'),
                    )
                  : const SizedBox(),

          // 设备列表
          Expanded(
            child: ListView.builder(
              itemCount: provider.discoveredDevices.length,
              itemBuilder: (context, index) {
                final device = provider.discoveredDevices[index];
                bool isTargetDevice = provider.isTargetDevice(device);
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  elevation: isTargetDevice ? 4 : 2,
                  color: isTargetDevice ? Colors.blue.shade50 : null,
                  child: ListTile(
                    leading: Icon(
                      Icons.bluetooth,
                      color: isTargetDevice ? Colors.blue : Colors.grey,
                    ),
                    title: Text(
                      device.name.isNotEmpty ? device.name : '未命名设备',
                      style: TextStyle(
                        fontWeight: isTargetDevice ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('设备ID: ${device.id}'),
                        Text('信号强度: ${device.rssi} dBm'),
                        if (isTargetDevice)
                          Text(
                            _autoConnectEnabled ? '★ 这是外骨骼设备，已自动连接' : '★ 这是外骨骼设备',
                            style: TextStyle(
                              color: Colors.blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                    trailing: ElevatedButton(
                      onPressed: () => _connectToDevice(device.id),
                      child: const Text('连接'),
                    ),
                    isThreeLine: isTargetDevice,
                  ),
                );
              },
            ),
          ),

          // 蓝牙故障排除提示
          Container(
            margin: const EdgeInsets.all(16.0),
            padding: const EdgeInsets.all(12.0),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(color: Colors.amber.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.amber.shade800),
                    SizedBox(width: 8.0),
                    Text(
                      '故障排除提示',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                SizedBox(height: 8.0),
                Text('• 确保蓝牙和位置服务均已开启'),
                Text('• 检查外骨骼设备是否已通电'),
                Text('• 如果设备已连接到其他手机，请先断开连接'),
                Text('• 尝试重启手机和外骨骼设备'),
              ],
            ),
          ),
        ],
      ),
    );
  }
} 