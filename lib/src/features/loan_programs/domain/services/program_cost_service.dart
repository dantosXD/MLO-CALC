import 'package:loan_ranger/src/core/math/government_fees.dart';
import 'package:loan_ranger/src/features/loan_programs/domain/models/loan_program.dart';

class BorrowerEligibility {
  const BorrowerEligibility({this.vaUse = VaUse.first, this.vaExempt = false});
  final VaUse vaUse;
  final bool vaExempt;
}

class ProgramCosts {
  const ProgramCosts({
    required this.baseLoan,
    required this.upfrontFee,
    required this.totalLoan,
    required this.annualMi,
    required this.miMonths,
    required this.exceedsLimit,
  });
  final double baseLoan;
  final double upfrontFee;
  final double totalLoan;
  final double annualMi; // annual dollars
  final int? miMonths;
  final bool exceedsLimit;
}

class ProgramCostService {
  const ProgramCostService();

  static const _fees = GovernmentFees();

  ProgramCosts compute({
    required LoanProgram program,
    required double price,
    required double downPayment,
    required double termYears,
    BorrowerEligibility eligibility = const BorrowerEligibility(),
  }) {
    final baseLoan = price - downPayment;
    final ltv = price > 0 ? baseLoan / price * 100 : 0.0;
    final downPct = price > 0 ? downPayment / price * 100 : 0.0;

    var upfrontPct = 0.0; // financed into the loan
    var annualPct = 0.0;
    int? months;

    final mi = program.miConfig;
    if (mi != null) {
      switch (program.type) {
        case LoanProgramType.fha:
          upfrontPct =
              mi.upfrontPercent ??
              (mi.autoCalculate ? _fees.fhaUpfrontMipRate() : 0.0);
          if (mi.cancelationLtvThreshold != null &&
              ltv <= mi.cancelationLtvThreshold!) {
            annualPct = 0.0;
          } else if (mi.annualPercent != null &&
              (!mi.autoCalculate ||
                  mi.annualPercent !=
                      DefaultLoanPrograms.defaultFhaAnnualMip)) {
            annualPct = mi.annualPercent!;
          } else if (mi.autoCalculate) {
            annualPct = _fees.fhaAnnualMipRate(
              baseLoan: baseLoan,
              ltv: ltv,
              termYears: termYears,
            );
          } else {
            annualPct = mi.annualPercent ?? 0.0;
          }
          months = mi.cancelationLtvThreshold != null
              ? null
              : _fees.fhaMipMonths(ltv: ltv);
        case LoanProgramType.va:
          if (eligibility.vaExempt) {
            upfrontPct = 0.0;
          } else if (mi.fundingFeePercent != null &&
              (!mi.autoCalculate ||
                  mi.fundingFeePercent !=
                      DefaultLoanPrograms.defaultVaFundingFee)) {
            upfrontPct = mi.fundingFeePercent!;
          } else if (mi.autoCalculate) {
            upfrontPct = _fees.vaFundingFeeRate(
              downPaymentPercent: downPct,
              use: eligibility.vaUse,
              purpose: VaPurpose.purchase,
              exempt: eligibility.vaExempt,
            );
          } else {
            upfrontPct = mi.fundingFeePercent ?? 0.0;
          }
          annualPct =
              (mi.cancelationLtvThreshold != null &&
                  ltv <= mi.cancelationLtvThreshold!)
              ? 0.0
              : (mi.annualPercent ?? 0.0);
        case LoanProgramType.usda:
          upfrontPct =
              mi.upfrontPercent ??
              (mi.autoCalculate ? _fees.usdaUpfrontRate() : 0.0);
          annualPct =
              (mi.cancelationLtvThreshold != null &&
                  ltv <= mi.cancelationLtvThreshold!)
              ? 0.0
              : (mi.annualPercent ??
                    (mi.autoCalculate ? _fees.usdaAnnualRate() : 0.0));
        case LoanProgramType.conventional ||
            LoanProgramType.custom ||
            LoanProgramType.jumbo ||
            LoanProgramType.nonQm:
          upfrontPct = mi.upfrontPercent ?? mi.fundingFeePercent ?? 0.0;
          final cancelLtv =
              mi.cancelationLtvThreshold ??
              ((program.type == LoanProgramType.conventional ||
                      program.type == LoanProgramType.custom)
                  ? 80.0
                  : null);
          annualPct = (cancelLtv != null && ltv <= cancelLtv)
              ? 0.0
              : (mi.annualPercent ?? 0.0);
      }
    }

    final fee = baseLoan * upfrontPct / 100;
    final total = baseLoan + fee;
    return ProgramCosts(
      baseLoan: baseLoan,
      upfrontFee: fee,
      totalLoan: total,
      annualMi: total * annualPct / 100,
      miMonths: months,
      exceedsLimit:
          program.maxLoanAmount != null && baseLoan > program.maxLoanAmount!,
    );
  }
}
