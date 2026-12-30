import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../core/modules/business_engines_module/business_engines_service.dart';
import '../core/modules/cash_register_module/cash_register_service.dart';
import 'segment_context_service.dart';

enum ExportFileFormat {
  csv,
  excel,
  pdf,
}

class ExportedReportArtifact {
  final ExportFileFormat format;
  final String filePath;
  final int sizeBytes;
  final String title;
  final DateTime generatedAt;

  const ExportedReportArtifact({
    required this.format,
    required this.filePath,
    required this.sizeBytes,
    required this.title,
    required this.generatedAt,
  });
}

class SegmentKpiReport {
  final String segmentId;
  final String segmentName;
  final double grossRevenue;
  final double netCashBalance;
  final double projectedMonthlyRevenue;
  final int activeOrdersOrCases;
  final int lowStockAlertsCount;
  final int appointmentsCount;
  final DateTime generatedAt;

  const SegmentKpiReport({
    required this.segmentId,
    required this.segmentName,
    required this.grossRevenue,
    required this.netCashBalance,
    required this.projectedMonthlyRevenue,
    required this.activeOrdersOrCases,
    required this.lowStockAlertsCount,
    required this.appointmentsCount,
    required this.generatedAt,
  });
}

/// Serviço 16 — Relatórios, KPIs, Indicadores Financeiros/Operacionais/Tributários e Projeções.
class RelatoriosMetricasService extends ChangeNotifier {
  final BusinessEnginesService _businessEngines;
  final CashRegisterService _cashRegister;
  final SegmentContextService _segmentContext;

  SegmentKpiReport? _lastReport;

  RelatoriosMetricasService({
    required BusinessEnginesService businessEngines,
    required CashRegisterService cashRegister,
    required SegmentContextService segmentContext,
  })  : _businessEngines = businessEngines,
        _cashRegister = cashRegister,
        _segmentContext = segmentContext;

  SegmentKpiReport? get lastReport => _lastReport;

  SegmentKpiReport buildCurrentReport({
    double extraRevenue = 0.0,
    int activeOrdersCount = 0,
  }) {
    final dre = _cashRegister.generateDre();
    final bi = _businessEngines.buildAnalyticsSnapshot();
    final gross = dre.grossRevenue + extraRevenue;
    final projection = dre.netProfit * 1.15;
    _lastReport = SegmentKpiReport(
      segmentId: _segmentContext.profile.segmentId,
      segmentName: _segmentContext.profile.displayName,
      grossRevenue: gross,
      netCashBalance: _cashRegister.currentDrawerBalance,
      projectedMonthlyRevenue: projection > 0 ? projection : gross,
      activeOrdersOrCases: activeOrdersCount,
      lowStockAlertsCount: bi.lowStockItemsCount,
      appointmentsCount: bi.totalAppointments,
      generatedAt: DateTime.now(),
    );
    notifyListeners();
    return _lastReport!;
  }

  Future<ExportedReportArtifact> exportReport({
    required ExportFileFormat format,
    required List<List<String>> rows,
    String title = 'Relatório Gerencial Matriz',
  }) async {
    final fullTitle = '$title • ${_segmentContext.profile.displayName}';
    const headers = ['Indicador', 'Valor', 'Observação'];
    final mappedRows = rows.map((row) {
      return <String, dynamic>{
        headers[0]: row.isNotEmpty ? row[0] : '',
        headers[1]: row.length > 1 ? row[1] : '',
        headers[2]: row.length > 2 ? row[2] : '',
      };
    }).toList();

    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    late final String ext;
    late final List<int> bytes;

    switch (format) {
      case ExportFileFormat.csv:
        ext = 'csv';
        bytes = utf8.encode(_businessEngines.exportReportCsv(mappedRows));
        break;
      case ExportFileFormat.excel:
        ext = 'xls';
        bytes = utf8.encode(
          _businessEngines.exportReportExcelXml(mappedRows, sheetName: 'Matriz'),
        );
        break;
      case ExportFileFormat.pdf:
        ext = 'pdf';
        bytes = _businessEngines.exportReportPdfBytes(fullTitle, mappedRows);
        break;
    }

    final filePath = '${dir.path}/relatorio_matriz_$stamp.$ext';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    return ExportedReportArtifact(
      format: format,
      filePath: filePath,
      sizeBytes: bytes.length,
      title: fullTitle,
      generatedAt: DateTime.now(),
    );
  }
}
