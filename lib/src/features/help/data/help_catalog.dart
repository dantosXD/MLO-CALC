import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/navigation/feature_catalog.dart';
import 'package:loan_ranger/src/features/help/domain/models/help_content.dart';

/// Complete in-app reference of How-To guides, FAQs, and shortcuts for MLO-Calc.
class HelpCatalog {
  const HelpCatalog._();

  static final List<HowToGuide> guides = <HowToGuide>[
    const HowToGuide(
      id: 'quick_start',
      category: HelpCategory.gettingStarted,
      title: 'Getting Started & Navigation',
      summary:
          'Move between the 5 primary tabs, specialized MLO tools, Voice AI, and Settings.',
      icon: Icons.rocket_launch_outlined,
      steps: <String>[
        'Use the bottom Navigation Bar on phones (or the left Navigation Rail on tablets, desktop, and web) to switch among Calculator, Amortization, Qualification, Analysis, and History.',
        'Use the top AppBar buttons for 1-tap Share Quote, Voice/Text AI Input (mic), How-To & FAQs (help), and the More menu.',
        'Open More -> Workspace Dashboard to jump straight to pinned workflows, scenario templates, and recent calculations.',
        'Open More -> Settings to configure your MLO Profile (Name, NMLS#, Company, Logo), default term/rate, calculator layout, AI model/features, and disclaimer.',
      ],
      proTips: <String>[
        'On wide web or tablet screens (900px+), the navigation bar automatically shifts to a collapsible side rail for faster side-by-side workflow access.',
      ],
      tags: <String>[
        'navigation',
        'dashboard',
        'tabs',
        'workspace',
        'start',
        'menu',
      ],
    ),
    const HowToGuide(
      id: 'modern_calculator',
      category: HelpCategory.calculator,
      title: 'Modern Calculator & 3-Way Purchase Triangle',
      summary:
          'Solve any missing loan variable automatically and auto-fill Price, Down Payment, or Loan Amount.',
      icon: Icons.calculate_outlined,
      featureId: FeatureCatalog.calculatorId,
      steps: <String>[
        'Core 4 Loan Solve: Tap any primary pill (L/A, Int, Term, Pmt), type a number, and press Enter/=. Once 3 of the 4 core values are present, tapping or completing inputs computes the 4th automatically.',
        '3-Way Purchase Triangle: Enter any 2 of Price, DnPmt, and L/A in the secondary strip and MLO-Calc automatically fills the 3rd (for example, enter Price + L/A to auto-fill DnPmt %, or Price + DnPmt to auto-fill L/A).',
        'Smart Down Payment Detection: In the DnPmt pill, entering a value <= 100 is treated as a percentage (e.g., 20 = 20%); entering > 100 is treated as a dollar amount (e.g., 80000 = \$80,000).',
        'Tap I/O to toggle Interest-Only P&I calculations, or use the arithmetic keypad (+, -, x, /) before storing a result into any pill.',
      ],
      proTips: <String>[
        'Tap AC (or press Esc on desktop/web) to clear the entire scenario, or backspace/clear inside a pill to adjust a single entry.',
      ],
      tags: <String>[
        'modern',
        'purchase price',
        'down payment',
        'loan amount',
        'interest',
        'term',
        'payment',
        'triangle',
        'interest only',
      ],
    ),
    const HowToGuide(
      id: 'piti_escrow_units',
      category: HelpCategory.calculator,
      title: 'PITI Breakdown, PMI & Monthly/Annual Units',
      summary:
          'Track Tax, Insurance, PMI, and HOA with instant /mo vs /yr conversion.',
      icon: Icons.pie_chart_outline,
      featureId: FeatureCatalog.calculatorId,
      steps: <String>[
        'Use the second row of escrow chips (Tax, Ins, PMI, HOA) to enter property tax, homeowners insurance, mortgage insurance (PMI/MIP), and HOA dues.',
        'Toggle the /mo | /yr pill at the right of the strip to switch all escrow chips at once between monthly and annual entry/display.',
        'Long-press any individual chip (Tax, Ins, PMI, or HOA) to switch only that field between /mo and /yr (defaults are Tax/Ins = /yr, PMI/HOA = /mo).',
        'Review the live P&I vs. Total PITI display at the top; values convert cleanly into monthly PITI and cash-to-close regardless of whether you typed monthly or annual figures.',
      ],
      proTips: <String>[
        'Escrow unit preferences are saved automatically on your device so your preferred workflow persists across sessions.',
      ],
      tags: <String>[
        'piti',
        'tax',
        'insurance',
        'pmi',
        'mip',
        'hoa',
        'monthly',
        'annual',
        'escrow',
        'long press',
      ],
    ),
    const HowToGuide(
      id: 'classic_calculator',
      category: HelpCategory.calculator,
      title: 'Classic Calculator Layout & Keyboard Mode',
      summary:
          'Traditional financial calculator workflow where you type a number first, then press a field button.',
      icon: Icons.dialpad_outlined,
      featureId: FeatureCatalog.calculatorId,
      steps: <String>[
        'Open Settings -> Calculator Layout to switch between Modern (pill-based) and Classic (keypad-first), or preview both side-by-side.',
        'In Classic mode, type a number on the keypad (or desktop/web keyboard) and tap Price, DnPmt, L/A, Int, Term, Pmt, Tax, Ins, or HOA to store it.',
        'Tap a blank core loan key after entering the other 3 variables to compute it, or double-tap any Classic field button to clear just that field.',
        'On desktop or web browsers, use keys 0-9, ., +, -, *, /, Enter/=, %, Backspace/Delete, and Esc.',
      ],
      proTips: <String>[
        'Like Modern mode, Classic mode also fills the missing leg of the Price / Down Payment / Loan Amount triangle once two legs are provided.',
      ],
      tags: <String>[
        'classic',
        'keyboard',
        'double tap',
        'shortcuts',
        'layout',
        'hp12c',
      ],
    ),
    const HowToGuide(
      id: 'amortization',
      category: HelpCategory.analysis,
      title: 'Amortization Schedule & CSV Export',
      summary:
          'Inspect month-by-month principal vs. interest, payoff milestones, and export CSV schedules.',
      icon: Icons.table_chart_outlined,
      featureId: FeatureCatalog.amortizationId,
      steps: <String>[
        'Set Loan Amount, Interest Rate, and Term in the Calculator tab, then switch to the Amortization tab.',
        'Tap Generate to build the full amortization schedule (with interactive principal/interest balance chart and summary totals).',
        'Switch between Monthly and Yearly views or scroll through milestones to inspect remaining balance, interest paid, and equity gained.',
        'Use the export/copy action to save a standard CSV file locally or copy the schedule for a borrower or spreadsheet.',
      ],
      proTips: <String>[
        'Re-run Generate whenever you change the loan amount, rate, or term on the Calculator tab so the table reflects the updated loan.',
      ],
      tags: <String>[
        'amortization',
        'schedule',
        'csv',
        'chart',
        'principal',
        'interest',
        'payoff',
      ],
    ),
    const HowToGuide(
      id: 'qualification',
      category: HelpCategory.qualification,
      title: 'Borrower Qualification & Max Affordability',
      summary:
          'Calculate max loan amount, max purchase price, and minimum income from DTI limits.',
      icon: Icons.person_outline,
      featureId: FeatureCatalog.qualificationId,
      steps: <String>[
        'Enter the borrower\'s Annual Income and Monthly Debt obligations in the Qualification tab.',
        'Select a Qualifying Ratio preset (such as Conventional, FHA, VA, or a custom ratio) to control front-end housing and back-end total DTI limits.',
        'Inspect Max Loan Amount, Max Purchase Price (incorporating your active rate, term, down payment %, and escrow costs), and Minimum Required Income.',
        'Customize or add new front-end/back-end ratio presets directly in Qualification to match lender overlays.',
      ],
      proTips: <String>[
        'Run the Income tool first when dealing with self-employed, bonus, rental, or student loan borrowers to compute accurate qualifying figures.',
      ],
      tags: <String>[
        'qualification',
        'dti',
        'max loan',
        'max price',
        'income',
        'debt',
        'fha',
        'va',
        'conventional',
      ],
    ),
    const HowToGuide(
      id: 'income',
      category: HelpCategory.qualification,
      title: 'Mortgage Income Calculator',
      summary:
          'Compute qualifying W-2, Self-Employed Schedule C, Variable, Rental, and Student Loan debt.',
      icon: Icons.payments_outlined,
      featureId: FeatureCatalog.incomeId,
      steps: <String>[
        'Open More -> Workspace Dashboard (or All Tools) -> Income.',
        'Enter Base monthly income, 2-year Self-Employed Schedule C inputs (Net Profit, Depreciation, Depletion, Business Use of Home, Amortization/Casualty, Nonrecurring), or Variable pay (Prior year, Recent year, YTD & months).',
        'Enter gross Rental income and PITIA to automatically apply the standard 75% net rental income/loss calculation.',
        'Choose a Student Loan agency rule (Fannie Mae, Freddie Mac, FHA, VA) along with loan balance/payment and other monthly debts to see total qualifying income & debt.',
      ],
      proTips: <String>[
        'If Schedule C recent-year income declines compared to the prior year, conservative underwriting typically averages or uses the lower recent trend — inspect both year lines carefully.',
      ],
      tags: <String>[
        'income',
        'self employed',
        'schedule c',
        'variable',
        'rental',
        'student loan',
        'fannie',
        'freddie',
        'fha',
        'va',
      ],
    ),
    const HowToGuide(
      id: 'analysis',
      category: HelpCategory.analysis,
      title: 'Analysis Tools, Closing Costs, ARM & PDF Reports',
      summary:
          'Model bi-weekly accelerated payoff, balloon balances, itemized closing costs, ARMs, and PDFs.',
      icon: Icons.analytics_outlined,
      featureId: FeatureCatalog.analysisId,
      steps: <String>[
        'Open the Analysis tab to review the Current Loan summary and Quick Affordability metrics.',
        'Use Bi-Weekly Comparison to see years saved and lifetime interest savings from accelerated payments, or Balloon Calculator to compute remaining balance at year N.',
        'Open Closing Costs to itemize origination, appraisal, title, prepaids, and initial escrow into your Cash-to-Close estimate.',
        'Launch ARM Wizard (under Advanced Tools) to configure initial rate/period, index, margin, initial/periodic/lifetime caps, and view worst-case schedules; tap Generate Loan Report to export a branded PDF.',
      ],
      proTips: <String>[
        'All exported PDFs are generated on your device and saved/downloaded locally rather than uploaded to any server.',
      ],
      tags: <String>[
        'analysis',
        'biweekly',
        'balloon',
        'closing costs',
        'cash to close',
        'arm',
        'pdf',
        'report',
      ],
    ),
    const HowToGuide(
      id: 'options',
      category: HelpCategory.scenarios,
      title: 'Member Loan Options Comparison Sheet',
      summary:
          'Compare Conventional, FHA, VA, USDA, and Piggyback side-by-side and export a branded sheet.',
      icon: Icons.view_column_outlined,
      featureId: FeatureCatalog.optionsId,
      steps: <String>[
        'Open Workspace Dashboard -> Options (pinned) to build a multi-program comparison for a single borrower.',
        'Enter Member Profile details (Name, Purchase Price, Cash Available, Income, Debt, Tax, Insurance, HOA) plus Veteran/Rural eligibility toggles.',
        'Enter your current quotes in the Rate Sheet across Conv 30, Conv 15, FHA 30, VA 30, USDA 30, and Piggyback 2nd Lien — rates auto-save locally.',
        'Compare cash-to-close, monthly PITI, and MI across all qualifying options, then export a branded Options Comparison PDF.',
      ],
      proTips: <String>[
        'Updating Tax/Ins/HOA or Member Price on Options lets you present 3-4 tailored loan programs in one clean borrower handout.',
      ],
      tags: <String>[
        'options',
        'comparison',
        'rate sheet',
        'member',
        'fha',
        'va',
        'usda',
        'piggyback',
        'pdf',
      ],
    ),
    const HowToGuide(
      id: 'loan_programs',
      category: HelpCategory.scenarios,
      title: 'Loan Programs Library & Custom Presets',
      summary:
          'Browse standard agency guidelines, customize presets, and apply rates/terms in one tap.',
      icon: Icons.account_balance_outlined,
      featureId: FeatureCatalog.loanProgramsId,
      steps: <String>[
        'Open More -> Loan Programs to browse built-in Conventional, FHA, VA, USDA, and Jumbo presets.',
        'Tap Apply on any program card to push its term, default rate, down payment rules, and MI assumptions into the active Calculator.',
        'Tap + (or the card menu) to create, duplicate, or edit custom Loan Programs with your own lender overlays or specialty products.',
      ],
      proTips: <String>[
        'Custom loan programs are stored locally on your device alongside your personal rate sheet.',
      ],
      tags: <String>[
        'loan programs',
        'presets',
        'conventional',
        'fha',
        'va',
        'usda',
        'jumbo',
        'custom',
      ],
    ),
    const HowToGuide(
      id: 'buydown',
      category: HelpCategory.scenarios,
      title: 'Temporary Buydowns (3-2-1, 2-1, 1-1, 1-0)',
      summary:
          'Show borrowers year-by-year discounted payments and total seller/lender subsidy cost.',
      icon: Icons.trending_down_outlined,
      featureId: FeatureCatalog.buydownId,
      steps: <String>[
        'Open Workspace Dashboard -> Buydown. Your active Calculator loan amount, note rate, and term pre-fill automatically.',
        'Choose 2-1, 1-0, 3-2-1, or 1-1 from the buydown structure selector.',
        'Review each year\'s effective interest rate, monthly P&I payment, monthly savings vs. the full note rate, and total escrow subsidy required at closing.',
      ],
      proTips: <String>[
        'Pair a 2-1 buydown quote with Seller Concession figures when helping buyers negotiate below-market payments in year 1-2.',
      ],
      tags: <String>[
        'buydown',
        '2-1',
        '3-2-1',
        '1-0',
        '1-1',
        'subsidy',
        'seller credit',
      ],
    ),
    const HowToGuide(
      id: 'refinance',
      category: HelpCategory.scenarios,
      title: 'Refinance Break-Even & Net Tangible Benefit',
      summary:
          'Evaluate monthly savings, closing cost recoupment months, and VA/FHA/Conv refi benefit.',
      icon: Icons.autorenew_outlined,
      featureId: FeatureCatalog.refinanceId,
      steps: <String>[
        'Open Workspace Dashboard -> Refinance (current Calculator loan values pre-fill as the existing baseline).',
        'Enter existing loan balance, current rate, remaining years, current MI, plus proposed new rate, new term, closing costs, and any cash-out amount.',
        'Select Conventional, FHA, or VA, then inspect monthly P&I/MI savings, new loan balance, break-even months, and net tangible benefit status.',
      ],
      proTips: <String>[
        'Use break-even months alongside the borrower\'s expected hold period to show when closing costs are recouped.',
      ],
      tags: <String>[
        'refinance',
        'refi',
        'break even',
        'net tangible benefit',
        'cash out',
        'irrrl',
      ],
    ),
    const HowToGuide(
      id: 'second_lien',
      category: HelpCategory.scenarios,
      title: 'Second Lien (Piggyback 80-10-10 & HELOC)',
      summary:
          'Compare avoiding PMI with a combo 2nd mortgage or calculate maximum HELOC equity capacity.',
      icon: Icons.layers_outlined,
      featureId: FeatureCatalog.secondLienId,
      steps: <String>[
        'Open Workspace Dashboard -> Second Lien and choose either the Piggyback or HELOC tab.',
        'In Piggyback, enter Home Price, 1st Lien %, 2nd Lien %, respective rates/terms, and single-loan PMI cost to compare an 80-10-10 (or 80-15-5) structure against one loan with PMI.',
        'In HELOC, enter Estimated Home Value, Current 1st Balance, Max CLTV %, and HELOC Rate to calculate maximum available credit line and interest-only draw payment.',
      ],
      proTips: <String>[
        'Piggyback scenarios are especially helpful near jumbo limits or when borrower credit tiers make standalone PMI expensive.',
      ],
      tags: <String>[
        'second lien',
        'piggyback',
        '80-10-10',
        'heloc',
        'cltv',
        'equity',
      ],
    ),
    const HowToGuide(
      id: 'rent_vs_buy',
      category: HelpCategory.scenarios,
      title: 'Rent vs. Buy Wealth & Cost Analyzer',
      summary:
          'Project cumulative net cost, home equity, appreciation, tax impact, and break-even year.',
      icon: Icons.home_work_outlined,
      featureId: FeatureCatalog.rentVsBuyId,
      steps: <String>[
        'Open More -> Rent vs Buy to compare renting vs. purchasing over a customizable horizon.',
        'Adjust Home Price, Down Payment %, Interest Rate, Term, Property Tax %, Insurance, HOA, Maintenance %, Closing Costs %, PMI %, Monthly Rent, Rent Growth %, Appreciation %, Investment Return %, and Marginal Tax Rate.',
        'Slide the Analysis Horizon years and inspect the break-even chart, net wealth comparison, and toggleable Methodology panel.',
      ],
      proTips: <String>[
        'Expand Show Methodology at the bottom to walk first-time buyers transparently through appreciation, opportunity cost, and equity build.',
      ],
      tags: <String>[
        'rent vs buy',
        'appreciation',
        'equity',
        'chart',
        'methodology',
        'break even',
      ],
    ),
    const HowToGuide(
      id: 'history_comparison',
      category: HelpCategory.scenarios,
      title: 'History & Side-by-Side Scenario Comparison',
      summary:
          'Search past quotes, restore any entry in one tap, or compare 2+ scenarios side-by-side.',
      icon: Icons.history_outlined,
      featureId: FeatureCatalog.historyId,
      steps: <String>[
        'Open the History tab to browse saved payment, loan amount, term, interest rate, and qualification runs.',
        'Filter by scenario type using the category chips or search by note/summary text.',
        'Tap Apply on any card to restore its numbers straight back into the Calculator.',
        'Turn on Comparison / Selection Mode, select two or more saved scenarios, and tap Compare to inspect differences side-by-side.',
      ],
      proTips: <String>[
        'Clean out scratch calculations periodically or export key scenarios via Share Quote before clearing History.',
      ],
      tags: <String>[
        'history',
        'compare',
        'comparison',
        'restore',
        'saved',
        'search',
      ],
    ),
    const HowToGuide(
      id: 'voice_nlp',
      category: HelpCategory.aiStudio,
      title: 'Voice & Natural Language Quick Input',
      summary:
          'Speak or type plain-English mortgage scenarios with instant offline support and optional Gemini AI.',
      icon: Icons.mic_outlined,
      featureId: FeatureCatalog.aiStudioId,
      steps: <String>[
        'Tap the Microphone icon in the top AppBar from any screen (or open AI Studio).',
        'Speak or type a natural-language query such as "Payment for 450k at 6.5% for 30 years" or "Max loan for 120k income and 500 debt".',
        'The built-in local rule engine works offline without any API key; when a Gemini API key is configured, Gemini handles nuanced multi-part requests.',
        'Review the extracted parameters (Price, Rate, Term, Down Payment, Tax/Ins/HOA) and tap Apply to load them into the Calculator.',
      ],
      proTips: <String>[
        'Check the Shortcuts tab right here in Help to copy tested voice & text prompt templates with one tap.',
      ],
      tags: <String>[
        'voice',
        'mic',
        'nlp',
        'natural language',
        'offline',
        'gemini',
      ],
    ),
    const HowToGuide(
      id: 'ai_agent',
      category: HelpCategory.aiStudio,
      title: 'AI Agent: Multimodal Setup & Chat',
      summary:
          'Chat with an AI agent or upload rate sheets & loan program images to configure the entire app automatically.',
      icon: Icons.smart_toy_outlined,
      featureId: FeatureCatalog.aiAgentId,
      steps: <String>[
        'Tap the Sparkles icon in the top AppBar (or open More -> AI Agent / AI Studio -> Agent tab).',
        'Attach screenshots or PDFs of lender rate sheets, loan program matrices, or your company logo, or type/paste a command in plain English.',
        'The agent immediately creates or updates Loan Programs, Options Rate Sheets, Share Templates, AI Skills, Qualifying Ratios, MLO Profile/Branding, Theme/Layout/Unit Settings, and Calculator quotes — streaming progress live via AG-UI.',
        'When presenting comparisons, scenario builders, or multi-field forms, the agent can render interactive A2UI cards with sliders, toggles, and buttons right inside the chat, and you can audit every event in the AG-UI Inspector.',
        'Review the Applied Actions card under the reply to jump straight to any modified screen, or tap Undo changes to revert the entire turn.',
      ],
      proTips: <String>[
        'Use 1-tap Undo changes on any assistant reply if you want to roll back an imported batch of programs or settings.',
      ],
      tags: <String>[
        'ai agent',
        'ag-ui',
        'a2ui',
        'chat',
        'image',
        'pdf',
        'rate sheet',
        'loan programs',
        'setup',
        'templates',
        'skills',
        'settings',
        'undo',
      ],
    ),
    const HowToGuide(
      id: 'ai_studio_skills',
      category: HelpCategory.aiStudio,
      title: 'AI Studio: Models, Feature Toggles, Prompt Lab & Agent Skills',
      summary:
          'Pick Gemini models, tune thinking/temperature/Search grounding, run MLO skills, and save your own.',
      icon: Icons.auto_awesome_outlined,
      featureId: FeatureCatalog.aiStudioId,
      steps: <String>[
        'Open More -> AI Studio & Skills (or Workspace Dashboard -> AI Studio).',
        'Model & Features Tab / Controls: Enter your personal Gemini API key (stored locally on your device), choose a Gemini model or refresh live available models, and toggle Temperature, Thinking Level, and Google Search Grounding.',
        'Skills Tab: Run built-in MLO Agent Skills across Client Comms, Underwriting, Strategy, and Calculator Agent categories — each skill automatically injects your live Calculator quote, Loan Programs, and MLO Profile.',
        'Prompt Lab Tab: Test system + user prompts with variables, evaluate the output, and tap Save as Skill whenever a prompt works well so you can reuse or pin it anytime.',
      ],
      proTips: <String>[
        'Skills marked Can Apply to Calculator can parse JSON loan updates directly back into your active Calculator scenario.',
      ],
      tags: <String>[
        'ai studio',
        'skills',
        'prompt lab',
        'gemini',
        'model',
        'thinking',
        'temperature',
        'google search',
        'grounding',
        'api key',
      ],
    ),
    const HowToGuide(
      id: 'sharing_branding',
      category: HelpCategory.sharing,
      title: 'Share Quotes, Templates, Branding & Settings',
      summary:
          'Send branded Quote Cards, SMS/Email summaries, manage custom templates, and customize MLO info.',
      icon: Icons.ios_share,
      opensSettings: true,
      steps: <String>[
        'On the Calculator tab, tap the Share icon in the top AppBar to open Share Quote.',
        'Choose Share Sheet, Text/SMS, Email, Copy Text, or Export Quote Card Image, and enter an optional Borrower Name & Scenario Label.',
        'Pick or customize a Share Template (with live tokens for P&I, PITI, Rate, Term, Down Payment, Cash to Close, and NMLS signature), and optionally tap Polish with AI if a Gemini key is set.',
        'Open More -> Settings to save your MLO Name, NMLS#, Company, Phone, Email, Apply Now URL, Brand Logo URL, Accent Color, and legal Disclaimer.',
      ],
      proTips: <String>[
        'Use the Quote Card image option for clean, screenshot-ready text message or social sharing with your MLO branding.',
      ],
      tags: <String>[
        'share',
        'quote',
        'sms',
        'email',
        'templates',
        'branding',
        'nmls',
        'logo',
        'disclaimer',
        'settings',
        'theme',
      ],
    ),
  ];

  static const List<FaqItem> faqs = <FaqItem>[
    FaqItem(
      id: 'faq_4_variables',
      category: HelpCategory.calculator,
      question: 'Why didn\'t a loan field calculate automatically?',
      answer:
          'The core mortgage solver needs 3 of the 4 variables: Loan Amount (L/A), Interest Rate (Int), Term (years), and Monthly P&I Payment (Pmt). Once at least 3 are entered, leave the 4th blank (or tap that target button after entering the 3rd value) and MLO-Calc solves the missing field.',
      tags: <String>['solve', 'missing', 'pmt', 'rate', 'term', 'loan amount'],
    ),
    FaqItem(
      id: 'faq_purchase_triangle',
      category: HelpCategory.calculator,
      question:
          'How does the Price / Down Payment / Loan Amount triangle work?',
      answer:
          'Enter any 2 of Price, DnPmt, and L/A and the 3rd auto-fills: Price + DnPmt computes L/A; Price + L/A computes DnPmt %; DnPmt (%) + L/A back-calculates Price = L/A / (1 - Down%). In Classic mode, double-tap a button or tap AC in Modern mode to clear a leg.',
      tags: <String>['price', 'down payment', 'loan amount', 'triangle'],
    ),
    FaqItem(
      id: 'faq_dnpnt_dollar_vs_percent',
      category: HelpCategory.calculator,
      question:
          'How does MLO-Calc know if my Down Payment is a percentage or dollars?',
      answer:
          'Any number <= 100 entered into DnPmt is treated as a percentage (e.g., 5 = 5%, 20 = 20%). Any number > 100 is treated as a dollar amount (e.g., 50000 = \$50,000) and automatically converted to the matching percentage when Purchase Price is present.',
      tags: <String>['down payment', 'percent', 'dollars', '100'],
    ),
    FaqItem(
      id: 'faq_escrow_units',
      category: HelpCategory.calculator,
      question:
          'How do I enter annual vs. monthly Tax, Insurance, PMI, and HOA?',
      answer:
          'In Modern Calculator, look at the second escrow chip row (Tax, Ins, PMI, HOA). Defaults are Tax (/yr), Ins (/yr), PMI (/mo), and HOA (/mo). Tap the /mo | /yr toggle pill to switch all 4 chips together, or long-press any individual chip (Tax, Ins, PMI, or HOA) to flip just that field\'s unit.',
      tags: <String>[
        'tax',
        'insurance',
        'pmi',
        'hoa',
        'monthly',
        'annual',
        'long press',
      ],
    ),
    FaqItem(
      id: 'faq_single_field_clear',
      category: HelpCategory.calculator,
      question: 'How do I clear just one field without wiping the whole loan?',
      answer:
          'In Modern Calculator, tap a chip to edit it and clear its input (or use Backspace). In Classic Calculator, double-tap any field button (Price, L/A, Int, Term, Pmt, Tax, Ins, HOA) to clear only that field.',
      tags: <String>['clear', 'double tap', 'single field', 'reset'],
    ),
    FaqItem(
      id: 'faq_pi_vs_piti',
      category: HelpCategory.calculator,
      question: 'What is the difference between P&I and PITI in the display?',
      answer:
          'P&I is Principal & Interest only (solved from Loan Amount, Rate, and Term). Total PITI adds monthly Property Tax, Homeowners Insurance, PMI/MIP, and HOA dues so you can quote the complete housing payment.',
      tags: <String>['pi', 'piti', 'escrow', 'hoa', 'pmi'],
    ),
    FaqItem(
      id: 'faq_interest_only',
      category: HelpCategory.calculator,
      question: 'What does the I/O toggle do?',
      answer:
          'Toggling Interest-Only (I/O) calculates monthly P&I strictly as Loan Amount x (Annual Rate / 12) instead of an amortizing principal-and-interest payment, and updates PITI and qualification ratios accordingly.',
      tags: <String>['interest only', 'io', 'amortizing'],
    ),
    FaqItem(
      id: 'faq_classic_vs_modern',
      category: HelpCategory.calculator,
      question:
          'How do I switch between Modern and Classic calculator layouts?',
      answer:
          'Go to More -> Settings -> Calculator Layout and pick Modern (interactive chips + live PITI/escrow strip) or Classic (HP/financial keypad where you type first then press the field key). You can also open Layout Preview there.',
      tags: <String>['modern', 'classic', 'layout', 'settings'],
    ),
    FaqItem(
      id: 'faq_qualifying_ratios',
      category: HelpCategory.qualification,
      question: 'Can I customize the DTI ratios in Qualification?',
      answer:
          'Yes. On the Qualification tab, switch between preset Conventional, FHA, VA, and custom DTI ratio pairs (front-end housing % / back-end total %), or create and save custom ratio presets tailored to specific AUS findings.',
      tags: <String>['dti', 'ratios', 'qualification', 'aus', 'custom'],
    ),
    FaqItem(
      id: 'faq_income_rules',
      category: HelpCategory.qualification,
      question:
          'How does the Income tool handle Student Loans and Self-Employed tax returns?',
      answer:
          'The Income calculator lets you pick Fannie Mae, Freddie Mac, FHA, or VA student loan monthly payment rules when payment is \$0 or deferred, sums 2-year Schedule C add-backs (depreciation, depletion, business use of home, amortization/casualty, minus nonrecurring income), computes variable averages, and applies the 75% net rental factor.',
      tags: <String>[
        'income',
        'student loans',
        'schedule c',
        'rental',
        'underwriting',
      ],
    ),
    FaqItem(
      id: 'faq_buydown_prefill',
      category: HelpCategory.scenarios,
      question:
          'Do Buydown, Refinance, and Amortization read my active Calculator loan?',
      answer:
          'Yes. Switching to Amortization, Analysis, Buydown, or Refinance automatically pulls your current Calculator Loan Amount, Interest Rate, and Term so you do not have to re-type them.',
      tags: <String>['prefill', 'buydown', 'refinance', 'amortization'],
    ),
    FaqItem(
      id: 'faq_compare_scenarios',
      category: HelpCategory.scenarios,
      question: 'How do I compare two loan scenarios side-by-side?',
      answer:
          'You have two dedicated ways: (1) Open the History tab, enable Selection Mode, select 2 or more saved runs, and tap Compare; or (2) Open Workspace Dashboard -> Options to build a multi-program Member Comparison Sheet across Conv 30/15, FHA, VA, USDA, and Piggyback 2nd Lien.',
      tags: <String>['compare', 'history', 'options', 'side by side'],
    ),
    FaqItem(
      id: 'faq_voice_without_key',
      category: HelpCategory.aiStudio,
      question: 'Does Voice & Natural Language input work without an API key?',
      answer:
          'Yes. MLO-Calc includes a fast built-in local mortgage parser that works offline and with zero API key for standard payment, qualification, rate, term, and amortization queries. Adding a personal Gemini API key enables AI Studio Agent Skills, Prompt Lab, AI quote polishing, and complex multi-step parsing.',
      tags: <String>['voice', 'offline', 'api key', 'nlp', 'gemini'],
    ),
    FaqItem(
      id: 'faq_ai_models_features',
      category: HelpCategory.aiStudio,
      question: 'How do I pick a Gemini model and enable/disable AI features?',
      answer:
          'Open AI Studio & Skills (or Settings -> AI & Voice Assistant). Select from the Gemini model catalog (or tap Refresh Models for live models unlocked by your key), then adjust Temperature, Thinking Level (off/low/medium/high), and Google Search Grounding per your preference or inside an individual Agent Skill.',
      tags: <String>[
        'model',
        'gemini',
        'thinking',
        'temperature',
        'google search',
        'features',
      ],
    ),
    FaqItem(
      id: 'faq_save_prompt_as_skill',
      category: HelpCategory.aiStudio,
      question: 'How do I turn a good prompt into a reusable Agent Skill?',
      answer:
          'In AI Studio -> Prompt Lab, write and test your prompt against the active Calculator scenario. Once the response looks right, tap Save as Skill to store its system prompt, template variables, model override, and feature flags in your local Skills library.',
      tags: <String>['prompt lab', 'agent skill', 'save', 'reusable'],
    ),
    FaqItem(
      id: 'faq_mlo_branding',
      category: HelpCategory.sharing,
      question:
          'How do I include my Name, NMLS#, Logo, and Disclaimer on quotes and PDFs?',
      answer:
          'Open More -> Settings, fill in your MLO Profile fields (Name, NMLS#, Company, Phone, Email, Apply Now URL, Brand Logo URL, Accent Color), and review the Compliance Disclaimer section. Every Share Quote, Quote Card image, Loan Report PDF, and Options Sheet automatically includes your branding.',
      tags: <String>['nmls', 'logo', 'branding', 'pdf', 'disclaimer'],
    ),
    FaqItem(
      id: 'faq_web_privacy_storage',
      category: HelpCategory.privacy,
      question:
          'On the Web version, where are my settings, API key, and calculations stored?',
      answer:
          'Everything stays 100% in your own browser on your own device (localStorage / WebCrypto IndexedDB). The web server only serves static app files and rejects write requests (HTTP 405). Nothing — no calculator inputs, borrower figures, custom skills, or Gemini API keys — is stored on the server.',
      tags: <String>[
        'web',
        'privacy',
        'localstorage',
        'server',
        'multi user',
        'api key',
      ],
    ),
    FaqItem(
      id: 'faq_web_multi_user',
      category: HelpCategory.privacy,
      question: 'Do different MLOs visiting the web URL overwrite each other?',
      answer:
          'No. Because all preferences, calculator history, rate sheets, custom loan programs, MLO profiles, and AI skills live exclusively inside each user\'s own browser storage, every visitor has an isolated workspace.',
      tags: <String>['web', 'users', 'isolated', 'shared', 'settings'],
    ),
    FaqItem(
      id: 'faq_web_exports',
      category: HelpCategory.privacy,
      question: 'Where do exported PDFs, CSVs, and Quote Card images save?',
      answer:
          'On the Web, files are generated completely in-browser and saved straight to your device\'s Downloads folder (or copied to your clipboard). On Android/desktop, native share sheets and local device storage are used.',
      tags: <String>['download', 'pdf', 'csv', 'image', 'files', 'local'],
    ),
    FaqItem(
      id: 'faq_clear_browser_data',
      category: HelpCategory.privacy,
      question:
          'What happens if I use Incognito mode or clear my browser site data?',
      answer:
          'Since nothing is stored on the server, clearing browser site data or closing an Incognito/Private window resets MLO-Calc back to defaults for that browser profile. Keep a copy of important Share Templates, custom prompts, or PDFs if you frequently wipe browser data.',
      tags: <String>['incognito', 'clear cache', 'reset', 'backup'],
    ),
    FaqItem(
      id: 'faq_closing_costs_cash',
      category: HelpCategory.analysis,
      question: 'How is Cash to Close calculated across the app?',
      answer:
          'Cash to Close starts with Down Payment plus itemized Closing Costs and Initial Escrow reserves. You can customize origination, third-party fees, prepaids, and initial escrow inside Analysis -> Closing Costs, or compare program-specific Closing Costs & Cash to Close in the Options tab.',
      tags: <String>['cash to close', 'closing costs', 'escrow', 'prepaids'],
    ),
    FaqItem(
      id: 'faq_updates_android_vs_web',
      category: HelpCategory.privacy,
      question: 'How do updates work on Web vs. Android?',
      answer:
          'The Web edition updates automatically whenever you refresh the page (hard-refresh if needed). On Android, open Settings -> App Updates -> Check Now (or tap the top update banner when a new GitHub release APK is available) to download and install the latest signed release.',
      tags: <String>['update', 'android', 'apk', 'web', 'refresh'],
    ),
  ];

  static const List<QuickShortcutItem> shortcuts = <QuickShortcutItem>[
    QuickShortcutItem(
      group: 'Modern Calculator',
      trigger: 'Long-press Tax / Ins / PMI / HOA',
      description: 'Toggle that single escrow chip between /mo and /yr.',
    ),
    QuickShortcutItem(
      group: 'Modern Calculator',
      trigger: 'Tap /mo | /yr pill',
      description:
          'Switch all 4 escrow chips (Tax, Ins, PMI, HOA) between monthly and annual units.',
    ),
    QuickShortcutItem(
      group: 'Modern Calculator',
      trigger: 'Any 2 of Price, DnPmt, L/A',
      description: 'Automatically fills the missing 3rd purchase field.',
    ),
    QuickShortcutItem(
      group: 'Modern Calculator',
      trigger: 'DnPmt <= 100 vs > 100',
      description:
          'Values <= 100 enter as % down; values > 100 enter as \$ down.',
    ),
    QuickShortcutItem(
      group: 'Modern Calculator',
      trigger: 'Tap I/O chip',
      description: 'Toggle Interest-Only P&I payment mode on or off.',
    ),
    QuickShortcutItem(
      group: 'Classic Calculator',
      trigger: 'Double-tap field key',
      description: 'Clears only that specific loan or escrow field.',
    ),
    QuickShortcutItem(
      group: 'Classic Calculator',
      trigger: 'Enter 3 values -> tap 4th key',
      description:
          'Solves the missing core loan variable (L/A, Int, Term, Pmt).',
    ),
    QuickShortcutItem(
      group: 'Desktop & Web Keyboard',
      trigger: '0-9  .',
      description: 'Type digits and decimals directly into the active display.',
    ),
    QuickShortcutItem(
      group: 'Desktop & Web Keyboard',
      trigger: '+  -  *  /  %',
      description: 'Run quick inline arithmetic before storing into a field.',
    ),
    QuickShortcutItem(
      group: 'Desktop & Web Keyboard',
      trigger: 'Enter or =',
      description: 'Evaluate math expression or commit input.',
    ),
    QuickShortcutItem(
      group: 'Desktop & Web Keyboard',
      trigger: 'Backspace / Delete',
      description: 'Remove the last entered digit.',
    ),
    QuickShortcutItem(
      group: 'Desktop & Web Keyboard',
      trigger: 'Esc',
      description: 'Clear display and reset active calculator scenario (AC).',
    ),
    QuickShortcutItem(
      group: 'Voice & Natural Language',
      trigger: 'Payment for 450k at 6.5% for 30 years',
      description: 'Quick P&I payment solve (tap copy icon to reuse).',
      copyable: true,
    ),
    QuickShortcutItem(
      group: 'Voice & Natural Language',
      trigger: '500k home, 20% down, 6.25% rate, 30 year fixed',
      description:
          'Sets Price, Down Payment %, L/A, Rate, Term, and solves P&I.',
      copyable: true,
    ),
    QuickShortcutItem(
      group: 'Voice & Natural Language',
      trigger: 'Max loan for 120k income and 500 monthly debt',
      description: 'Calculates max qualifying loan amount and affordability.',
      copyable: true,
    ),
    QuickShortcutItem(
      group: 'Voice & Natural Language',
      trigger: 'Amortization for 350k at 6.75% for 30 years',
      description: 'Populates loan parameters and opens schedule readiness.',
      copyable: true,
    ),
  ];
}
