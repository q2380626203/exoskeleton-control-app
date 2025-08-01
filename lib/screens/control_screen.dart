import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/exoskeleton_provider.dart';
import '../utils/app_styles.dart';
import '../widgets/motor_status_card.dart';
import '../widgets/parameters_form.dart';
import '../services/ble_service.dart';  // 添加导入以获取SystemState和DetectedActivity枚举类型

class ControlScreen extends StatefulWidget {
  const ControlScreen({super.key});
  
  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _showEmergencyStopOverlay = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this); // 修改为2个标签页
    
    // 监听标签页切换事件
    _tabController.addListener(() {
      // 不需要在切换到参数设置页面时执行任何操作
      // 参数页面将直接使用Provider中已有的参数
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ExoskeletonProvider>(
      builder: (context, provider, child) {
        // 检查是否有紧急停止
        bool isAnyMotorInEmergencyStop = provider.isAnyMotorInEmergencyStop();
        
        if (isAnyMotorInEmergencyStop && !_showEmergencyStopOverlay) {
          setState(() {
            _showEmergencyStopOverlay = true;
          });
        } else if (!isAnyMotorInEmergencyStop && _showEmergencyStopOverlay) {
          setState(() {
            _showEmergencyStopOverlay = false;
          });
        }
        
        return Stack(
          children: [
            Scaffold(
              appBar: AppBar(
                title: const Text('外骨骼控制系统'),
                actions: [
                  // 添加刷新按钮
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: () {
                      if (provider.isDeviceConnected()) {
                        // 显示刷新提示
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('正在刷新数据...'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                        
                        // 刷新参数和电机数据
                        provider.silentRefreshParameters();
                        provider.requestMotorData();
                      }
                    },
                    tooltip: '刷新数据',
                  ),
                  
                  IconButton(
                    icon: const Icon(Icons.bluetooth),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('蓝牙连接'),
                          content: const Text('是否断开当前连接并返回搜索界面？'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('取消'),
                            ),
                            TextButton(
                              onPressed: () {
                                provider.disconnect();
                                Navigator.of(context).pop();
                                Navigator.of(context).pushReplacementNamed('/');
                              },
                              child: const Text('断开连接'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                bottom: TabBar(
                  controller: _tabController,
                  tabs: const [
                    Tab(text: '电机控制', icon: Icon(Icons.settings_applications)),
                    Tab(text: '参数设置', icon: Icon(Icons.tune)),
                  ],
                ),
              ),
              body: TabBarView(
                controller: _tabController,
                children: [
                  // 电机控制界面（合并电机1和电机2）
                  _buildCombinedMotorControlTab(context, provider),
                  
                  // 参数设置界面
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: ParametersForm(),
                  ),
                ],
              ),
              floatingActionButton: FloatingActionButton(
                onPressed: () {
                  provider.emergencyStop();
                },
                backgroundColor: AppStyles.dangerColor,
                child: const Icon(Icons.emergency),
                tooltip: '紧急停止',
              ),
            ),
            
            // 紧急停止覆盖层
            if (_showEmergencyStopOverlay)
              Container(
                color: Colors.black54,
                child: Center(
                  child: Card(
                    margin: const EdgeInsets.all(32),
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 64,
                            color: AppStyles.dangerColor,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '紧急停止已激活',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              color: AppStyles.dangerColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '所有电机已禁用',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: () => provider.resetEmergencyStop(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppStyles.successColor,
                              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                            ),
                            child: const Text('解除紧急停止'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // 新的合并电机控制界面
  Widget _buildCombinedMotorControlTab(BuildContext context, ExoskeletonProvider provider) {
    final isConnected = provider.isDeviceConnected();
    final motorData1 = provider.getMotorDataById(1);
    final motorData2 = provider.getMotorDataById(2);
    
    // 检查是否有紧急停止
    final bool isEmergencyStop = provider.isAnyMotorInEmergencyStop();
    
    // 获取电机1和电机2的状态
    final bool isMotor1Standby = motorData1?.systemState == SystemState.standby;
    final bool isMotor2Standby = motorData2?.systemState == SystemState.standby;
    final bool isMotor1AutoAdapt = motorData1?.systemState == SystemState.autoAdapt;
    final bool isMotor2AutoAdapt = motorData2?.systemState == SystemState.autoAdapt;
    
    // 获取两个电机的检测活动和助力值
    String activity1Text = "未知";
    String activity2Text = "未知";
    Color activity1BgColor = AppStyles.activityUnknownBg;
    Color activity2BgColor = AppStyles.activityUnknownBg;
    Color activity1TextColor = AppStyles.activityUnknownText;
    Color activity2TextColor = AppStyles.activityUnknownText;
    
    if (motorData1 != null) {
      switch (motorData1.detectedActivity) {
        case DetectedActivity.standstill:
          activity1Text = "静止";
          activity1BgColor = AppStyles.activityStandstillBg;
          activity1TextColor = AppStyles.activityStandstillText;
          break;
        case DetectedActivity.walking:
          activity1Text = "平地行走";
          activity1BgColor = AppStyles.activityWalkingBg;
          activity1TextColor = AppStyles.activityWalkingText;
          break;
        case DetectedActivity.climbing:
          activity1Text = "爬楼";
          activity1BgColor = AppStyles.activityClimbingBg;
          activity1TextColor = AppStyles.activityClimbingText;
          break;
        case DetectedActivity.climbingSteep:
          activity1Text = "大幅度爬楼";
          activity1BgColor = AppStyles.activityClimbingSteepBg;
          activity1TextColor = AppStyles.activityClimbingSteepText;
          break;
        default:
          activity1Text = "未知";
          activity1BgColor = AppStyles.activityUnknownBg;
          activity1TextColor = AppStyles.activityUnknownText;
      }
    }
    
    if (motorData2 != null) {
      switch (motorData2.detectedActivity) {
        case DetectedActivity.standstill:
          activity2Text = "静止";
          activity2BgColor = AppStyles.activityStandstillBg;
          activity2TextColor = AppStyles.activityStandstillText;
          break;
        case DetectedActivity.walking:
          activity2Text = "平地行走";
          activity2BgColor = AppStyles.activityWalkingBg;
          activity2TextColor = AppStyles.activityWalkingText;
          break;
        case DetectedActivity.climbing:
          activity2Text = "爬楼";
          activity2BgColor = AppStyles.activityClimbingBg;
          activity2TextColor = AppStyles.activityClimbingText;
          break;
        case DetectedActivity.climbingSteep:
          activity2Text = "大幅度爬楼";
          activity2BgColor = AppStyles.activityClimbingSteepBg;
          activity2TextColor = AppStyles.activityClimbingSteepText;
          break;
        default:
          activity2Text = "未知";
          activity2BgColor = AppStyles.activityUnknownBg;
          activity2TextColor = AppStyles.activityUnknownText;
      }
    }
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 全局控制按钮
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '电机控制',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Divider(),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isConnected && !isEmergencyStop && (isMotor1Standby || isMotor2Standby)
                              ? () {
                                  if (isMotor1Standby) provider.enableMotor(1);
                                  if (isMotor2Standby) provider.enableMotor(2);
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                          ),
                          child: const Text('开启电机'),
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isConnected && !isEmergencyStop && (isMotor1Standby || isMotor2Standby)
                              ? () {
                                  if (isMotor1Standby) provider.startAutoAdapt(1);
                                  if (isMotor2Standby) provider.startAutoAdapt(2);
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppStyles.primaryColor,
                          ),
                          child: const Text('启动辅助'),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isConnected && !isEmergencyStop
                              ? () {
                                  provider.disableMotor(1);
                                  provider.disableMotor(2);
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey.shade300,
                            foregroundColor: AppStyles.textSecondary,
                          ),
                          child: const Text('关闭电机'),
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isConnected && !isEmergencyStop && (isMotor1AutoAdapt || isMotor2AutoAdapt)
                              ? () {
                                  if (isMotor1AutoAdapt) provider.stopAutoAdapt(1);
                                  if (isMotor2AutoAdapt) provider.stopAutoAdapt(2);
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppStyles.dangerColor,
                          ),
                          child: const Text('关闭辅助'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          SizedBox(height: 16),
          
          // 电机状态显示
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '左腿电机状态',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Divider(),
                  SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: _buildStatusItem(
                          context, 
                          '检测活动',
                          activity1Text, 
                          bgColor: activity1BgColor, 
                          textColor: activity1TextColor
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: _buildStatusItem(
                          context, 
                          '助力 (Nm)',
                          motorData1?.targetTorque.toStringAsFixed(2) ?? '0.00',
                          valueColor: AppStyles.primaryColor,
                          isBold: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          SizedBox(height: 16),
          
          // 电机2状态显示
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '右腿电机状态',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Divider(),
                  SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: _buildStatusItem(
                          context, 
                          '检测活动',
                          activity2Text, 
                          bgColor: activity2BgColor, 
                          textColor: activity2TextColor
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: _buildStatusItem(
                          context, 
                          '助力 (Nm)',
                          motorData2?.targetTorque.toStringAsFixed(2) ?? '0.00',
                          valueColor: AppStyles.primaryColor,
                          isBold: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          SizedBox(height: 16),
          
          // 紧急停止按钮
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '紧急控制',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Divider(),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isConnected ? () {
                            provider.emergencyStop();
                          } : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppStyles.dangerColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text('紧急停止'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatusItem(BuildContext context, String label, String value, {
    Color? bgColor, 
    Color? textColor,
    Color? valueColor,
    bool isBold = false,
  }) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor ?? Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppStyles.textMuted,
            ),
          ),
          SizedBox(height: 4),
          bgColor != null
              ? Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    value,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                )
              : Text(
                  value,
                  style: TextStyle(
                    color: valueColor ?? AppStyles.textPrimary,
                    fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                    fontSize: 18,
                  ),
                ),
        ],
      ),
    );
  }
} 