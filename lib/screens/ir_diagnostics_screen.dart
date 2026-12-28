import 'package:flutter/material.dart';

import '../services/ir_command_sender.dart';
import '../services/ir_diagnostic_service.dart';
import '../services/ir_hardware_service.dart';

class IrDiagnosticsScreen extends StatefulWidget {
  const IrDiagnosticsScreen({super.key});

  @override
  State<IrDiagnosticsScreen> createState() => _IrDiagnosticsScreenState();
}

class _IrDiagnosticsScreenState extends State<IrDiagnosticsScreen> {
  final IrDiagnosticService _diagnosticService = IrDiagnosticService();

  final IrHardwareService _hardwareService = IrHardwareService();

  late Future<IrHardwareCapabilities> _capabilitiesFuture;

  bool _isTransmitting = false;
  IrCommandSendResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _capabilitiesFuture = _hardwareService.getCapabilities();
  }

  Future<void> _transmitTestCommand() async {
    setState(() {
      _isTransmitting = true;
      _result = null;
      _error = null;
    });

    try {
      final capabilities = await _capabilitiesFuture;

      final result = await _diagnosticService.transmitProjectorPowerToggle(
        capabilities: capabilities,
      );

      if (!mounted) return;

      setState(() {
        _result = result;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isTransmitting = false;
        });
      }
    }
  }

  Widget _buildResultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCapabilitiesSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF303030),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Hardware Capabilities',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<IrHardwareCapabilities>(
            future: _capabilitiesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Detecting IR hardware...',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                );
              }

              if (snapshot.hasError) {
                return SelectableText(
                  'Hardware detection failed:\n${snapshot.error}',
                  style: const TextStyle(
                    color: Colors.redAccent,
                  ),
                );
              }

              if (!snapshot.hasData) {
                return const Text(
                  'No hardware information returned.',
                  style: TextStyle(color: Colors.white70),
                );
              }

              final capabilities = snapshot.data!;

              final emitterStatus = !capabilities.serviceAvailable
                  ? 'Unknown (service unavailable)'
                  : capabilities.hasIrEmitter
                      ? 'Detected'
                      : 'Not detected';

              final frequencyRanges = capabilities.carrierFrequencyRanges;

              final frequencyText = !capabilities.serviceAvailable
                  ? 'Unavailable'
                  : frequencyRanges.isEmpty
                      ? 'None reported'
                      : frequencyRanges
                          .map(
                            (range) => '${range.minFrequency}–'
                                '${range.maxFrequency} Hz',
                          )
                          .join(', ');

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildResultRow(
                    'IR service',
                    capabilities.serviceAvailable ? 'Available' : 'Unavailable',
                  ),
                  _buildResultRow(
                    'IR emitter',
                    emitterStatus,
                  ),
                  _buildResultRow(
                    'Carrier ranges',
                    frequencyText,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF222222),
        title: const Text(
          'IR Diagnostics',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      backgroundColor: const Color(0xFF222222),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildCapabilitiesSection(),
              const SizedBox(height: 24),
              const Text(
                'IR Transmission Test',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'This test loads the InFocus projector profile, '
                'encodes its POWER_TOGGLE command, and attempts '
                'to transmit the resulting IR signal.',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _isTransmitting ? null : _transmitTestCommand,
                icon: _isTransmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.wifi_tethering),
                label: Text(
                  _isTransmitting ? 'Transmitting...' : 'Transmit test command',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF454545),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              if (_result != null) ...[
                const SizedBox(height: 28),
                const Text(
                  'Transmission Result',
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _buildResultRow(
                  'Command',
                  _result!.commandName,
                ),
                _buildResultRow(
                  'Protocol',
                  _result!.protocol,
                ),
                _buildResultRow(
                  'Requested frequency',
                  '${_result!.requestedFrequency} Hz',
                ),
                _buildResultRow(
                  'Transmitted frequency',
                  '${_result!.transmittedFrequency} Hz',
                ),
                _buildResultRow(
                  'Pattern length',
                  '${_result!.patternLength} timings',
                ),
                _buildResultRow(
                  'Signal duration',
                  '${_result!.totalDuration} µs',
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 28),
                const Text(
                  'Transmission Failed',
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  _error!,
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
