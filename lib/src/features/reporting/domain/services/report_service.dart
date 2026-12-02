import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:loan_ranger/src/core/models/amortization_entry.dart';
import 'package:loan_ranger/src/core/models/loan_parameters_read_model.dart';
import 'package:loan_ranger/src/core/utils/formatters.dart';
import 'package:loan_ranger/src/features/calculator/application/states/loan_quote_state.dart';
import 'package:loan_ranger/src/features/reporting/domain/services/brand_header.dart';
import 'package:loan_ranger/src/features/reporting/domain/services/report_theme.dart';
import 'package:loan_ranger/src/features/settings/domain/providers/mlo_profile_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class ReportService {
  static final _currency = NumberFormat.simpleCurrency();

  static Future<Uint8List> generateLoanReport({
    required LoanParametersReadModel provider,
    MloProfileProvider? mloProfile,
    String? clientName,
    BrandInfo? brand,
  }) async {
    final doc = pw.Document();
    final reportTheme =
        await loadReportTheme() ??
        pw.ThemeData.withFont(
          base: pw.Font.helvetica(),
          bold: pw.Font.helveticaBold(),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: reportTheme,
        footer: brand == null ? null : (_) => buildBrandFooter(brand),
        build: (context) => [
          brand == null
              ? _buildHeader(clientName, mloProfile)
              : buildBrandHeader(brand, title: 'Mortgage Loan Summary'),
          if (brand != null &&
              clientName != null &&
              clientName.trim().isNotEmpty)
            pw.Text('Prepared for: $clientName'),
          pw.SizedBox(height: 20),
          _buildLoanSummary(provider),
          pw.SizedBox(height: 20),
          _buildMonthlyBreakdown(provider),
          pw.SizedBox(height: 20),
          _buildClosingCosts(provider),
          pw.SizedBox(height: 20),
          if (provider.amortizationData.isNotEmpty)
            _buildAmortizationSummary(provider.amortizationData),
          pw.Divider(),
          _buildDisclaimer(mloProfile),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildHeader(
    String? clientName,
    MloProfileProvider? mloProfile,
  ) {
    final hasMlo =
        mloProfile != null &&
        (mloProfile.mloName.trim().isNotEmpty ||
            mloProfile.mloCompany.trim().isNotEmpty ||
            mloProfile.mloNmls.trim().isNotEmpty);
    final contactParts = [
      if (mloProfile?.mloPhone.trim().isNotEmpty ?? false)
        mloProfile!.mloPhone.trim(),
      if (mloProfile?.mloEmail.trim().isNotEmpty ?? false)
        mloProfile!.mloEmail.trim(),
    ];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Mortgage Loan Summary',
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(DateFormat.yMMMd().format(DateTime.now())),
          ],
        ),
        if (hasMlo) ...[
          pw.SizedBox(height: 6),
          pw.Text(
            [
              if (mloProfile.mloName.trim().isNotEmpty)
                mloProfile.mloName.trim(),
              if (mloProfile.mloNmls.trim().isNotEmpty)
                'NMLS #${mloProfile.mloNmls.trim()}',
              if (mloProfile.mloCompany.trim().isNotEmpty)
                mloProfile.mloCompany.trim(),
            ].join(' | '),
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800),
          ),
          if (contactParts.isNotEmpty)
            pw.Text(
              contactParts.join(' | '),
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
        ],
        if (clientName != null) ...[
          pw.SizedBox(height: 5),
          pw.Text(
            'Prepared for: $clientName',
            style: const pw.TextStyle(fontSize: 14),
          ),
        ],
        pw.Divider(),
      ],
    );
  }

  static pw.Widget _buildLoanSummary(LoanParametersReadModel provider) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Loan Details',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _buildInfoColumn(
                'Loan Amount',
                _currency.format(provider.loanAmount ?? 0),
              ),
              _buildInfoColumn(
                'Interest Rate',
                CurrencyFormatter.formatPercent(
                  provider.interestRate,
                  decimals: 3,
                ),
              ),
              _buildInfoColumn(
                'Term',
                CurrencyFormatter.formatYears(provider.termYears),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _buildInfoColumn(
                'Purchase Price',
                _currency.format(provider.price ?? 0),
              ),
              _buildInfoColumn(
                'Down Payment',
                provider.downPayment != null
                    ? LoanQuoteState.formatDownPaymentDisplay(
                        price: provider.price,
                        downPayment: provider.downPayment!,
                      )
                    : _currency.format(0),
              ),
              _buildInfoColumn('LTV', _calculateLTV(provider)),
            ],
          ),
        ],
      ),
    );
  }

  static String _calculateLTV(LoanParametersReadModel provider) {
    if (provider.price == null ||
        provider.loanAmount == null ||
        provider.price == 0) {
      return '0%';
    }
    return CurrencyFormatter.formatPercent(
      (provider.loanAmount! / provider.price!) * 100,
      decimals: 3,
    );
  }

  static pw.Widget _buildInfoColumn(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
        ),
      ],
    );
  }

  static pw.Widget _buildMonthlyBreakdown(LoanParametersReadModel provider) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Monthly Payment Breakdown',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          children: [
            _buildTableRow(
              provider.isInterestOnly
                  ? 'Interest-Only Payment'
                  : 'Principal & Interest',
              provider.payment ?? 0,
            ),
            if (provider.propertyTax != null)
              _buildTableRow('Property Tax', provider.propertyTax! / 12),
            if (provider.homeInsurance != null)
              _buildTableRow('Home Insurance', provider.homeInsurance! / 12),
            if (provider.mortgageInsurance != null)
              _buildTableRow(
                'Mortgage Insurance (PMI)',
                provider.mortgageInsurance! / 12,
              ),
            if (provider.monthlyExpenses != null)
              _buildTableRow('HOA & Other', provider.monthlyExpenses!),
            _buildTableRow(
              'Total Monthly Payment',
              provider.pitiPayment,
              isTotal: true,
            ),
          ],
        ),
      ],
    );
  }

  static pw.TableRow _buildTableRow(
    String label,
    double value, {
    bool isTotal = false,
  }) {
    return pw.TableRow(
      decoration: isTotal
          ? const pw.BoxDecoration(color: PdfColors.grey100)
          : null,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(5),
          child: pw.Text(
            label,
            style: isTotal
                ? pw.TextStyle(fontWeight: pw.FontWeight.bold)
                : null,
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(5),
          child: pw.Text(
            _currency.format(value),
            textAlign: pw.TextAlign.right,
            style: isTotal
                ? pw.TextStyle(fontWeight: pw.FontWeight.bold)
                : null,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildClosingCosts(LoanParametersReadModel provider) {
    final costs = provider.closingCosts;
    final downPaymentDollars = LoanQuoteState.resolveDownPaymentDollars(
      price: provider.price,
      downPayment: provider.downPayment,
    );
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Closing Costs & Cash to Close',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          children: [
            _buildTableRow(
              'Loan Charges (Origination, Points, etc.)',
              costs.totalLoanCharges,
            ),
            _buildTableRow(
              'Services (Appraisal, Credit, etc.)',
              costs.totalServices,
            ),
            _buildTableRow('Title & Escrow', costs.totalTitleEscrow),
            _buildTableRow(
              'Prepaids (Interest, Taxes, Insurance)',
              costs.totalPrepaids,
            ),
            if (costs.otherFees > 0)
              _buildTableRow('Other Fees', costs.otherFees),
            _buildTableRow('Total Closing Costs', costs.total, isTotal: true),
            if (downPaymentDollars != null && downPaymentDollars > 0)
              _buildTableRow('Down Payment', downPaymentDollars),
            _buildTableRow(
              'Estimated Cash to Close',
              provider.cashToClose,
              isTotal: true,
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildAmortizationSummary(
    List<AmortizationEntry> amortization,
  ) {
    if (amortization.isEmpty) return pw.Container();

    final totalInterest = amortization.fold<double>(
      0,
      (sum, item) => sum + item.interest,
    );
    final totalPrincipal = amortization.fold<double>(
      0,
      (sum, item) => sum + item.principal,
    );
    final totalCost = totalInterest + totalPrincipal;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Amortization Summary',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _buildInfoColumn(
              'Total Principal',
              _currency.format(totalPrincipal),
            ),
            _buildInfoColumn('Total Interest', _currency.format(totalInterest)),
            _buildInfoColumn('Total Loan Cost', _currency.format(totalCost)),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildDisclaimer(MloProfileProvider? mloProfile) {
    final customDisclaimer = mloProfile?.disclaimerText.trim();
    final text = (customDisclaimer != null && customDisclaimer.isNotEmpty)
        ? customDisclaimer
        : 'Disclaimer: This report is for informational purposes only and does not constitute a loan offer or commitment. '
              'Actual rates, fees, and payments may vary based on creditworthiness, collateral, and market conditions. '
              'Consult with a qualified Mortgage Loan Officer for official estimates.';
    return pw.Text(
      text,
      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
      textAlign: pw.TextAlign.center,
    );
  }
}
