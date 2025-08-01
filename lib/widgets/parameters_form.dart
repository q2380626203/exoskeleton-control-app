import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../providers/exoskeleton_provider.dart';
import '../services/ble_service.dart';
import '../utils/app_styles.dart';

class ParametersForm extends StatefulWidget {
  const ParametersForm({super.key});
  
  @override
  State<ParametersForm> createState() => _ParametersFormState();
}

class _ParametersFormState extends State<ParametersForm> {
  // 使用本地状态而不是直接引用Provider中的状态
  AssistParameters? _params;
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  bool _paramsError = false;
  bool _isLoadingParams = false; // 默认不显示加载状态
  
  // 添加订阅对象
  StreamSubscription? _paramsSubscription;
  Timer? _paramsTimeoutTimer;

  @override
  void initState() {
    super.initState();
    // 在下一帧初始化参数，确保context可用
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initParams();
      _subscribeToParamsUpdates();
    });
  }
  
  @override
  void dispose() {
    _paramsSubscription?.cancel();
    _paramsTimeoutTimer?.cancel();
    super.dispose();
  }
  
  void _subscribeToParamsUpdates() {
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    _paramsSubscription = provider.bleService.paramsStream.listen((newParams) {
      if (mounted) {
        setState(() {
          _params = newParams;
          _isLoadingParams = false;
          _paramsError = false;
        });
        _paramsTimeoutTimer?.cancel();
        debugPrint('参数已更新: ${newParams.walkThreshold}, ${newParams.climbThreshold}, ${newParams.steepThreshold}');
      }
    });
  }
  
  void _initParams() {
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    setState(() {
      _params = AssistParameters(
        walkThreshold: provider.params.walkThreshold,
        climbThreshold: provider.params.climbThreshold,
        steepThreshold: provider.params.steepThreshold,
        walkTorque: provider.params.walkTorque,
        climbTorque: provider.params.climbTorque,
        steepTorque: provider.params.steepTorque,
        smoothFactor: provider.params.smoothFactor,
        autoDisableEnabled: provider.params.autoDisableEnabled,
        intermittentEnabled: provider.params.intermittentEnabled,
        intermittentDuty: provider.params.intermittentDuty,
        intermittentReduction: provider.params.intermittentReduction,
      );
      _paramsError = false; // 清除可能的错误状态
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExoskeletonProvider>(context);
    
    // 如果参数还在加载中，显示加载指示器
    if (_isLoadingParams) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在从设备加载参数...')
          ],
        ),
      );
    }
    
    // 如果参数加载失败但设备已连接，显示错误信息和重试按钮
    if (_paramsError && provider.isDeviceConnected()) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            const Text('参数加载失败', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('无法从设备获取参数，请检查蓝牙连接'),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _isLoadingParams = true;
                  _paramsError = false;
                });
                
                // 设置新的超时
                _paramsTimeoutTimer?.cancel();
                _paramsTimeoutTimer = Timer(const Duration(seconds: 8), () {
                  if (_isLoadingParams && mounted) {
                    setState(() {
                      _isLoadingParams = false;
                      _paramsError = true;
                    });
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('参数加载超时，请再次尝试')),
                      );
                    }
                  }
                });
                
                // 尝试读取参数
                if (provider.bleService.connectedDeviceId != null) {
                  provider.bleService.readInitialParameters(provider.bleService.connectedDeviceId!);
                  
                  // 如果3秒内还没收到参数更新，尝试再次刷新
                  Future.delayed(const Duration(seconds: 3), () {
                    if (_isLoadingParams && mounted && provider.isDeviceConnected()) {
                      debugPrint('3秒内未收到参数更新，尝试再次刷新');
                      provider.refreshParameters().catchError((e) {
                        debugPrint('参数再次刷新失败: $e');
                      });
                    }
                  });
                }
              },
              child: const Text('重试'),
            )
          ],
        ),
      );
    }
    
    // 确保_params有值，如果没有则使用provider中的参数
    _params ??= AssistParameters(
      walkThreshold: provider.params.walkThreshold,
      climbThreshold: provider.params.climbThreshold,
      steepThreshold: provider.params.steepThreshold,
      walkTorque: provider.params.walkTorque,
      climbTorque: provider.params.climbTorque,
      steepTorque: provider.params.steepTorque,
      smoothFactor: provider.params.smoothFactor,
      autoDisableEnabled: provider.params.autoDisableEnabled,
      intermittentEnabled: provider.params.intermittentEnabled,
      intermittentDuty: provider.params.intermittentDuty,
      intermittentReduction: provider.params.intermittentReduction,
    );
    
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 添加刷新按钮
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: '从设备刷新参数',
                onPressed: provider.isDeviceConnected() 
                  ? () async {
                      setState(() {
                        _isLoadingParams = true;
                      });
                      
                      // 设置新的超时
                      _paramsTimeoutTimer?.cancel();
                      _paramsTimeoutTimer = Timer(const Duration(seconds: 8), () {
                        if (_isLoadingParams && mounted) {
                          setState(() {
                            _isLoadingParams = false;
                            _paramsError = true;
                          });
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('参数刷新超时，请再次尝试')),
                            );
                          }
                        }
                      });
                      
                      try {
                        await provider.refreshParameters();
                        
                        // 如果3秒内还没收到参数更新，尝试再次刷新
                        Future.delayed(const Duration(seconds: 3), () {
                          if (_isLoadingParams && mounted && provider.isDeviceConnected()) {
                            debugPrint('3秒内未收到参数更新，尝试再次刷新');
                            provider.refreshParameters().catchError((e) {
                              debugPrint('参数再次刷新失败: $e');
                            });
                          }
                        });
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('参数刷新失败: $e')),
                          );
                          setState(() {
                            _isLoadingParams = false;
                          });
                        }
                      }
                    }
                  : null,
              ),
            ],
          ),
          
          // 阈值设置
          _buildSectionTitle('活动检测阈值 (rad)'),
          _buildSliderFormField(
            label: '行走阈值',
            value: _params!.walkThreshold,
            min: 0.1,
            max: 1.0,
            divisions: 18,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(walkThreshold: value);
              });
              debugPrint('行走阈值已更改为: $value');
            },
          ),
          _buildSliderFormField(
            label: '爬楼阈值',
            value: _params!.climbThreshold,
            min: 0.2,
            max: 1.5,
            divisions: 26,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(climbThreshold: value);
              });
              debugPrint('爬楼阈值已更改为: $value');
            },
          ),
          _buildSliderFormField(
            label: '大幅爬楼阈值',
            value: _params!.steepThreshold,
            min: 0.5,
            max: 2.0,
            divisions: 30,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(steepThreshold: value);
              });
              debugPrint('大幅爬楼阈值已更改为: $value');
            },
          ),
          
          // 力矩设置
          _buildSectionTitle('助力力矩设置 (Nm)'),
          _buildSliderFormField(
            label: '行走力矩',
            value: _params!.walkTorque,
            min: 0.0,
            max: 5.0,
            divisions: 50,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(walkTorque: value);
              });
              debugPrint('行走力矩已更改为: $value');
            },
          ),
          _buildSliderFormField(
            label: '爬楼力矩',
            value: _params!.climbTorque,
            min: 0.0,
            max: 10.0,
            divisions: 100,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(climbTorque: value);
              });
              debugPrint('爬楼力矩已更改为: $value');
            },
          ),
          _buildSliderFormField(
            label: '大幅爬楼力矩',
            value: _params!.steepTorque,
            min: 0.0,
            max: 15.0,
            divisions: 150,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(steepTorque: value);
              });
              debugPrint('大幅爬楼力矩已更改为: $value');
            },
          ),
          
          // 高级设置
          _buildSectionTitle('高级设置'),
          _buildSliderFormField(
            label: '平滑系数',
            value: _params!.smoothFactor,
            min: 0.0,
            max: 0.5,
            divisions: 10,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(smoothFactor: value);
              });
              debugPrint('平滑系数已更改为: $value');
            },
            helpText: '值越大，力矩变化越平滑，但响应越慢',
          ),
          
          // 自动失能
          _buildSwitchFormField(
            label: '自动失能',
            value: _params!.autoDisableEnabled,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(autoDisableEnabled: value);
              });
              debugPrint('自动失能已更改为: $value');
            },
            helpText: '检测到静止时自动失能电机',
          ),
          
          // 间歇式输出
          _buildSectionTitle('间歇式辅助'),
          _buildSwitchFormField(
            label: '启用间歇式辅助',
            value: _params!.intermittentEnabled,
            onChanged: (value) {
              setState(() {
                _params = _createUpdatedParams(intermittentEnabled: value);
              });
              debugPrint('间歇式辅助已更改为: $value');
            },
            helpText: '周期性减少助力，防止肌肉依赖',
          ),
          
          if (_params!.intermittentEnabled) ...[
            _buildSliderFormField(
              label: '间歇占空比',
              value: _params!.intermittentDuty,
              min: 0.1,
              max: 0.9,
              divisions: 8,
              onChanged: (value) {
                setState(() {
                  _params = _createUpdatedParams(intermittentDuty: value);
                });
                debugPrint('间歇占空比已更改为: $value');
              },
              helpText: '高助力占整个周期的比例',
            ),
            _buildSliderFormField(
              label: '间歇减少系数',
              value: _params!.intermittentReduction,
              min: 0.0,
              max: 1.0,
              divisions: 10,
              onChanged: (value) {
                setState(() {
                  _params = _createUpdatedParams(intermittentReduction: value);
                });
                debugPrint('间歇减少系数已更改为: $value');
              },
              helpText: '低助力阶段减少的力矩比例',
            ),
          ],
          
          // 提交按钮
          const SizedBox(height: 24),
          ElevatedButton.icon(
            icon: const Icon(Icons.save),
            label: _isSaving 
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 16, 
                        height: 16, 
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        )
                      ),
                      SizedBox(width: 8),
                      Text('保存中...'),
                    ],
                  )
                : const Text('保存参数到设备'),
            onPressed: _isSaving || !provider.isDeviceConnected() ? null : () => _saveParameters(context),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.restore),
                label: const Text('重置所有参数'),
                onPressed: _isSaving ? null : () => _resetParameters(context),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
  
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Divider(),
        ],
      ),
    );
  }
  
  Widget _buildSliderFormField({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
    String? helpText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppStyles.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  value.toStringAsFixed(2),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppStyles.primaryColor,
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            activeColor: AppStyles.primaryColor,
          ),
          if (helpText != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                helpText,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
        ],
      ),
    );
  }
  
  Widget _buildSwitchFormField({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? helpText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
                    if (helpText != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          helpText,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeColor: AppStyles.primaryColor,
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  // 创建更新后的参数对象
  AssistParameters _createUpdatedParams({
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
      walkThreshold: walkThreshold ?? _params!.walkThreshold,
      climbThreshold: climbThreshold ?? _params!.climbThreshold,
      steepThreshold: steepThreshold ?? _params!.steepThreshold,
      walkTorque: walkTorque ?? _params!.walkTorque,
      climbTorque: climbTorque ?? _params!.climbTorque,
      steepTorque: steepTorque ?? _params!.steepTorque,
      smoothFactor: smoothFactor ?? _params!.smoothFactor,
      autoDisableEnabled: autoDisableEnabled ?? _params!.autoDisableEnabled,
      intermittentEnabled: intermittentEnabled ?? _params!.intermittentEnabled,
      intermittentDuty: intermittentDuty ?? _params!.intermittentDuty,
      intermittentReduction: intermittentReduction ?? _params!.intermittentReduction,
    );
  }
  
  // 保存参数
  Future<void> _saveParameters(BuildContext context) async {
    if (_params == null) return;
    
    setState(() {
      _isSaving = true;
    });
    
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    try {
      // 发送参数到设备
      // 因为我们不再有updateParameters方法，我们需要一个个发送每个参数
      await provider.bleService.sendParameter('walk_thresh', _params!.walkThreshold);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('climb_thresh', _params!.climbThreshold);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('steep_thresh', _params!.steepThreshold);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('walk_torque', _params!.walkTorque);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('climb_torque', _params!.climbTorque);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('steep_torque', _params!.steepTorque);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('smooth_factor', _params!.smoothFactor);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('auto_disable_enabled', _params!.autoDisableEnabled ? 1 : 0);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('intermittent_enabled', _params!.intermittentEnabled ? 1 : 0);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('intermittent_duty', _params!.intermittentDuty);
      await Future.delayed(const Duration(milliseconds: 100));
      
      await provider.bleService.sendParameter('intermittent_reduction', _params!.intermittentReduction);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('参数已成功保存到设备')),
        );
      }
      
      // 刷新参数以确认更改
      await Future.delayed(const Duration(milliseconds: 500));
      await provider.refreshParameters();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('参数保存失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
  
  // 重置所有参数到默认值
  Future<void> _resetParameters(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重置所有参数'),
        content: const Text('确定要将所有参数重置到默认值吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('重置'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
          ),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    setState(() {
      _isSaving = true;
    });
    
    final provider = Provider.of<ExoskeletonProvider>(context, listen: false);
    try {
      // 创建默认参数
      final defaultParams = AssistParameters.defaultValues();
      
      setState(() {
        _params = defaultParams;
      });
      
      // 发送默认参数到设备
      await provider.bleService.sendParameters(defaultParams);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('参数已重置为默认值')),
        );
      }
      
      // 刷新参数以确认更改
      await Future.delayed(const Duration(milliseconds: 500));
      await provider.refreshParameters();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('参数重置失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
} 