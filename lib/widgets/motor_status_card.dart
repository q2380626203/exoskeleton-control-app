import 'package:flutter/material.dart';
import '../services/ble_service.dart';
import '../utils/app_styles.dart';

class MotorStatusCard extends StatelessWidget {
  final MotorData? motorData;
  final int motorId;
  final Function(int) onEnableMotor;
  final Function(int) onDisableMotor;
  final Function(int) onStartAutoAdapt;
  final Function(int) onStopAutoAdapt;
  final bool isConnected;

  const MotorStatusCard({
    Key? key,
    required this.motorData,
    required this.motorId,
    required this.onEnableMotor,
    required this.onDisableMotor,
    required this.onStartAutoAdapt,
    required this.onStopAutoAdapt,
    required this.isConnected,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final bool isEmergencyStop = motorData?.systemState == SystemState.emergencyStop;
    final bool isStandby = motorData?.systemState == SystemState.standby;
    final bool isAutoAdapt = motorData?.systemState == SystemState.autoAdapt;
    
    String activityText = "未知";
    Color activityBgColor = AppStyles.activityUnknownBg;
    Color activityTextColor = AppStyles.activityUnknownText;
    
    if (motorData != null) {
      switch (motorData!.detectedActivity) {
        case DetectedActivity.standstill:
          activityText = "静止";
          activityBgColor = AppStyles.activityStandstillBg;
          activityTextColor = AppStyles.activityStandstillText;
          break;
        case DetectedActivity.walking:
          activityText = "平地行走";
          activityBgColor = AppStyles.activityWalkingBg;
          activityTextColor = AppStyles.activityWalkingText;
          break;
        case DetectedActivity.climbing:
          activityText = "爬楼";
          activityBgColor = AppStyles.activityClimbingBg;
          activityTextColor = AppStyles.activityClimbingText;
          break;
        case DetectedActivity.climbingSteep:
          activityText = "大幅度爬楼";
          activityBgColor = AppStyles.activityClimbingSteepBg;
          activityTextColor = AppStyles.activityClimbingSteepText;
          break;
        default:
          activityText = "未知";
          activityBgColor = AppStyles.activityUnknownBg;
          activityTextColor = AppStyles.activityUnknownText;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '电机 $motorId 状态',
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
                    activityText, 
                    bgColor: activityBgColor, 
                    textColor: activityTextColor
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: _buildStatusItem(
                    context, 
                    '位置 (rad)',
                    motorData?.position.toStringAsFixed(2) ?? '0.00',
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: _buildStatusItem(
                    context, 
                    '电流 (A)',
                    motorData?.current.toStringAsFixed(2) ?? '0.00',
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: _buildStatusItem(
                    context, 
                    '助力 (Nm)',
                    motorData?.targetTorque.toStringAsFixed(2) ?? '0.00',
                    valueColor: AppStyles.primaryColor,
                    isBold: true,
                  ),
                ),
              ],
            ),
            SizedBox(height: 24),
            Text(
              '控制',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Divider(),
            SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: isConnected && !isEmergencyStop && isStandby
                        ? () => onEnableMotor(motorId)
                        : null,
                    child: Text('1. 使能电机'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade300,
                      foregroundColor: AppStyles.textSecondary,
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: isConnected && !isEmergencyStop && isStandby
                        ? () => onStartAutoAdapt(motorId)
                        : null,
                    child: Text('2. 启动自动模式'),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: isConnected && !isEmergencyStop && isAutoAdapt
                        ? () => onStopAutoAdapt(motorId)
                        : null,
                    child: Text('停止自动模式'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppStyles.dangerColor,
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: isConnected && !isEmergencyStop
                        ? () => onDisableMotor(motorId)
                        : null,
                    child: Text('失能电机'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade300,
                      foregroundColor: AppStyles.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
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