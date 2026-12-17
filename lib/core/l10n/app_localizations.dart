import 'package:flutter/material.dart';
import '../utils/arabic_digits.dart';

/// Complete bilingual localization for Rafiq (رفيق) v4 in Arabic (`ar`) and English (`en`).
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('ar'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [Locale('ar'), Locale('en')];

  bool get isArabic => locale.languageCode == 'ar';

  String digits(Object value) =>
      ArabicDigits.format(value, useArabic: isArabic);

  String _pick(String ar, String en) => isArabic ? ar : en;

  // ─── Brand & Landing ───
  String get brandName => _pick('رفيق', 'Rafiq');
  String get brandTagline => _pick('معك في كل مرحلة', 'With you every step');
  String get welcomeTitle => _pick('أهلاً بك في رفيق', 'Welcome to Rafiq');
  String get welcomeSubtitle => _pick(
    'مساعدك الشخصي يرافقك كل يوم\nلصحتك، راحتك، وطمأنينة من تحب.',
    'Your personal companion every day\nfor your health, comfort, and family peace of mind.',
  );
  String get landingVoiceTitle => _pick('مساعد صوتي', 'Voice\nAssistant');
  String get landingVoiceSub => _pick('تحدّث بسهولة', 'Speak naturally');
  String get landingMedsTitle => _pick('تذكير الدواء', 'Medication\nReminders');
  String get landingMedsSub => _pick('دواؤك في وقته', 'Right on time');
  String get landingFamilyTitle =>
      _pick('طمأنينة لعائلتك', 'Family\nReassurance');
  String get landingFamilySub => _pick('دائماً بالقرب منك', 'Always near you');
  String get landingLoginCta => _pick('تسجيل الدخول', 'Log In');
  String get landingRegisterCta =>
      _pick('إنشاء حساب جديد', 'Create New Account');
  String get quickStartAssistant => _pick(
    'ابدأ سريعاً · تعرّف على مساعدك',
    'Quick Start · Meet Your Assistant',
  );
  String get switchLanguageShort => isArabic ? 'EN' : 'عربي';

  // ─── Navigation ───
  String get back => _pick('رجوع', 'Back');
  String get homeTab => _pick('الرئيسية', 'Home');
  String get askAssistantTab => _pick('اسأل مساعدك', 'Ask Rafiq');
  String get accountTab => _pick('حسابي', 'Account');
  String get familyMedsTab => _pick('الأدوية', 'Medicines');
  String get familyRemindersTab => _pick('الأدوية', 'Medicines');
  String get familyAlertsTab => _pick('التنبيهات', 'Alerts');
  String get familyCircleTab => _pick('العائلة', 'Family');

  // ─── Auth Flows (v4 Phone-First) ───
  String get roleElder => _pick('كبير السن', 'Older Adult');
  String get roleElderSub =>
      _pick('أستخدم رفيق بنفسي', 'I use Rafiq for myself');
  String get roleFamily => _pick('فرد من العائلة', 'Family Member');
  String get roleFamilySub => _pick('أتابع من أحب', 'Care for a loved one');
  String get whoIsAccountFor =>
      _pick('لمن تُنشئ هذا الحساب؟', 'Who is this account for?');
  String get loginSubtitle => _pick(
    'رفيقك معك، خطوة بخطوة. سجّل الدخول برقم هاتفك.',
    'With you step by step. Sign in with your phone number.',
  );
  String get emailLabel => _pick('البريد الإلكتروني', 'Email Address');
  String get emailHint =>
      _pick('أدخل بريدك الإلكتروني', 'Enter your email address');
  String get phoneLabel => _pick('رقم الهاتف', 'Phone Number');
  String get phoneHint => _pick('0100 123 4567', '0100 123 4567');
  String get passwordLabel => _pick('كلمة المرور', 'Password');
  String get passwordHint => _pick('••••••••', '••••••••');
  String get passwordMinEightHint =>
      _pick('٨ أحرف على الأقل', 'At least 8 characters');
  String get showPassword => _pick('إظهار', 'Show');
  String get hidePassword => _pick('إخفاء', 'Hide');
  String get forgotPassword => _pick('نسيت كلمة المرور؟', 'Forgot Password?');
  String get signInButton => _pick('تسجيل الدخول', 'Log In');
  String get signingIn => _pick('جارٍ تسجيل الدخول…', 'Signing in...');
  String get orDivider => _pick('أو', 'or');
  String get continueWithGoogle =>
      _pick('المتابعة باستخدام Google', 'Continue with Google');
  String get newHereRegister =>
      _pick('ليس لديك حساب؟ إنشاء حساب', 'No account yet? Create Account');
  String get fillDemoAccount =>
      _pick('تعبئة بيانات التجربة السريعة', 'Fill Demo Credentials');
  String get noPasswordShareTitle =>
      _pick('مساعدة دون مشاركة كلمة المرور', 'Help without sharing passwords');
  String get noPasswordShareDesc => _pick(
    'يمكن لعائلتك الربط من تطبيقهم بكود دعوة دون مشاركة كلمة المرور.',
    'Trusted family can link from their own device using an invite code.',
  );

  // Register
  String get createAccountTitle => _pick('إنشاء حساب', 'Create Account');
  String get createAccountSub => _pick(
    'أنشئ حسابك في رفيق بخطوات بسيطة وواضحة.',
    'Create your Rafiq account in simple, clear steps.',
  );
  String get fullNameLabel => _pick('الاسم الكامل', 'Full Name');
  String get fullNameHint => _pick('الحجة نادية سعيد', 'Nadia Saeed');
  String get passwordPolicyHint => _pick(
    'استخدم ٨ أحرف على الأقل مع حروف وأرقام.',
    'Use at least 8 characters with letters and numbers.',
  );
  String get agreePrivacyTerms => _pick(
    'أوافق على شروط الاستخدام وسياسة الخصوصية',
    'I agree to the Terms of Use & Privacy Policy',
  );
  String get mustAcceptPrivacy => _pick(
    'يرجى الموافقة على شروط الاستخدام وسياسة الخصوصية',
    'Please accept the privacy policy and terms',
  );
  String get createAccountButton => _pick('إنشاء حساب', 'Create Account');
  String get creatingAccount =>
      _pick('جارٍ إنشاء الحساب…', 'Creating account...');
  String get registerWithGoogle =>
      _pick('إنشاء حساب باستخدام Google', 'Sign up with Google');
  String get alreadyHaveAccount => _pick(
    'لديك حساب بالفعل؟ تسجيل الدخول',
    'Already have an account? Log In',
  );

  // Validation messages
  String get errNameRequired =>
      _pick('يرجى إدخال الاسم الكامل', 'Please enter your full name');
  String get errPhoneRequired =>
      _pick('يرجى إدخال رقم الهاتف', 'Please enter your phone number');
  String get errEmailRequired =>
      _pick('يرجى إدخال البريد الإلكتروني', 'Please enter your email address');
  String get errEmailInvalid => _pick(
    'صيغة البريد الإلكتروني غير صحيحة',
    'Please enter a valid email address',
  );
  String get errPasswordRequired =>
      _pick('يرجى إدخال كلمة المرور', 'Please enter your password');
  String get errPasswordShort => _pick(
    'يجب أن تكون كلمة المرور ٨ أحرف على الأقل',
    'Password must be at least 8 characters',
  );
  String get errPhoneInvalid => _pick(
    'يرجى إدخال رقم هاتف صحيح (مثال: 01001234567)',
    'Please enter a valid phone number (e.g. 01001234567)',
  );
  String get errCodeInvalid => _pick(
    'يرجى إدخال رمز التحقق المكوّن من ٦ أرقام',
    'Please enter the 6-digit numeric verification code',
  );

  // Verify Phone Code (v4 `تأكيد رقم الهاتف`)
  String get verifyPhoneTitle =>
      _pick('تأكيد رقم الهاتف', 'Verify Phone Number');
  String get verifyEmailTitle =>
      _pick('تأكيد رقم الهاتف', 'Verify Phone Number');
  String verifyCodeSentSub(String target) => _pick(
    'أرسلنا رمز تحقق من ٦ أرقام في رسالة نصية إلى\n$target',
    'We sent a 6-digit SMS verification code to\n$target',
  );
  String get verifyCodeFieldLabel =>
      _pick('رمز التحقق · ٦ أرقام', 'Verification Code · 6 Digits');
  String get verifyCodeFieldDesc => _pick(
    'أدخل الرمز المرسل في الرسالة النصية.',
    'Enter the 6-digit SMS code.',
  );
  String get verifyCodeHint => _pick('482917', '482917');
  String get verifySubmit => _pick('تأكيد', 'Confirm');
  String get verifying => _pick('جارٍ التأكيد…', 'Verifying...');
  String get resendCode => _pick('إعادة إرسال الرمز', 'Resend Code');
  String resendInSeconds(String mmSs) =>
      _pick('إعادة الإرسال بعد $mmSs', 'Resend in $mmSs');
  String get changePhoneNumber =>
      _pick('تغيير رقم الهاتف', 'Change Phone Number');
  String get codeResentSnack => _pick(
    'تمت إعادة إرسال رمز التحقق في رسالة نصية',
    'SMS verification code resent successfully',
  );

  // Forgot Password (v4 Phone SMS OTP)
  String get forgotPasswordTitle =>
      _pick('استعادة كلمة المرور', 'Reset Password');
  String get forgotPasswordSub => _pick(
    'أدخل رقم هاتفك المسجّل وسنرسل لك رمز تحقق في رسالة نصية لإنشاء كلمة مرور جديدة.',
    'Enter your registered phone number and we will text you a 6-digit recovery code.',
  );
  String get sendResetCodeBtn =>
      _pick('إرسال رمز الاستعادة', 'Send Recovery Code');
  String get sendResetLink =>
      _pick('إرسال رمز الاستعادة', 'Send Recovery Code');
  String get resetLinkSentMsg => _pick(
    'تم إرسال رمز الاستعادة في رسالة نصية إلى هاتفك بنجاح.',
    'Recovery SMS code sent to your phone number.',
  );
  String get backToLogin => _pick('الرجوع لتسجيل الدخول', 'Back to Login');
  String get openResetSelfTitle =>
      _pick('احتفظ بالرمز لنفسك', 'Keep your code private');
  String get openResetSelfDesc => _pick(
    'لا تشارك رمز التحقق المرسل في الرسالة النصية مع أي شخص حفاظاً على أمان حسابك.',
    'Never share your SMS verification code with anyone.',
  );

  // Google Consent (kept for backwards compatibility)
  String get googleConsentTitle =>
      _pick('المتابعة باستخدام Google', 'Continue with Google');
  String get googleConsentSub => _pick(
    'نستخدم حساب Google لتسجيل دخولك بسرعة وأمان.',
    'We use your Google account for quick and secure sign-in.',
  );
  String get whatSharedWithRafiq =>
      _pick('ما الذي تتم مشاركته مع رفيق؟', 'What is shared with Rafiq?');
  String get basicProfileOnly => _pick(
    'بيانات أساسية فقط لإنشاء ملفك الشخصي',
    'Only basic profile fields to create your account',
  );
  String get sharedNameItem => _pick(
    'الاسم الكامل (مثال: الحجة نادية سعيد)',
    'Full name (e.g. Nadia Saeed)',
  );
  String get sharedEmailItem =>
      _pick('البريد الإلكتروني المرتبط بحسابك', 'Your Google email address');
  String get sharedPhotoItem =>
      _pick('صورة الملف الشخصي الأساسية', 'Basic profile photo');
  String get googlePasswordSafe => _pick(
    'كلمة مرور Google تبقى خاصة ولا يطّلع عليها تطبيق رفيق أبداً.',
    'Your Google password stays private and is never shared with Rafiq.',
  );
  String get continueToGoogleBtn =>
      _pick('المتابعة إلى Google', 'Continue with Google');
  String get cancel => _pick('إلغاء', 'Cancel');

  // Permissions
  String get permissionsTitle =>
      _pick('الأذونات والخصوصية', 'Permissions & Privacy');
  String get permissionsSub => _pick(
    'أنت تختار ما تسمح به، ويمكنك تغييره في أي وقت.',
    'You control what you allow, and you can change it anytime.',
  );
  String get optionalSettingsHeader =>
      _pick('إعدادات اختيارية لراحتك', 'Optional comfort settings');
  String get optionalBadge => _pick('اختياري', 'Optional');
  String get notifPermTitle =>
      _pick('الإشعارات للتذكير', 'Reminder Notifications');
  String get notifPermDesc => _pick(
    'تنبيهات لطيفة بمواعيد الأدوية والزيارات الطبية.',
    'Gentle reminders for medicines and clinic visits.',
  );
  String get locationPermTitle =>
      _pick('الموقع أثناء الاستخدام فقط', 'Location While Using App');
  String get locationPermDesc => _pick(
    'لمعرفة المستشفيات القريبة ومساعدتك في العودة للمنزل عند الطلب.',
    'Find nearby hospitals and guide you home when requested.',
  );
  String get trustedSharingTitle =>
      _pick('المشاركة مع شخص موثوق', 'Trusted Family Sharing');
  String get trustedSharingDesc => _pick(
    'لا تتم مشاركة أي بيانات صحية مع العائلة إلا بموافقتك الصريحة.',
    'Health updates are shared only with your explicit approval.',
  );
  String get trustedSharingCheckbox => _pick(
    'أريد اختيار شخص وما أشاركه معه',
    'I want to choose who receives my updates',
  );
  String get continueBtn => _pick('المتابعة', 'Continue');
  String get skipForNow => _pick('تخطّي الآن', 'Skip for Now');
  String get nextStepMeetAssistant =>
      _pick('التالي: تعرّف على مساعدك', 'Next: Meet Your Assistant');
  String get nextStepMeetAssistantSub => _pick(
    'اختر نبرة الصوت المريحة لك (دافئ ولطيف، واضح ومباشر، أو عائلي).',
    'Pick your preferred assistant voice tone (Warm, Clear, or Family).',
  );

  // Onboarding (Meet Your Assistant)
  String get meetAssistantTitle =>
      _pick('تعرّف على مساعدك', 'Meet Your Assistant');
  String get meetAssistantSub =>
      _pick('اختر صوتاً مريحاً لك.', 'Choose a comforting voice tone.');
  String get chooseAssistantStyle =>
      _pick('اختر أسلوب حديث مساعدك', 'Choose how your assistant speaks');
  String get recommendedBadge => _pick('موصى به', 'Recommended');
  String get voiceWarmTitle => _pick('دافئ ولطيف', 'Warm & Gentle');
  String get voiceWarmDesc =>
      _pick('هادئ وودود ومطمئن.', 'Calm, warm, and reassuring.');
  String get voiceClearTitle => _pick('واضح ومباشر', 'Clear & Direct');
  String get voiceClearDesc => _pick(
    'واضح ومختصر وسهل المتابعة.',
    'Crisp, concise, and easy to follow.',
  );
  String get voiceFamilyTitle =>
      _pick('أسلوب فرد من العائلة', 'Family Member Style');
  String get voiceFamilyDesc =>
      _pick('قريب ودافئ كأنه من العائلة.', 'Friendly and close like family.');
  String get playSample => _pick('استمع لعيّنة', 'Play Sample');
  String nowPlayingSample(String label) =>
      _pick('يعمل الآن: $label', 'Now playing: $label');
  String get canChangeToneLater => _pick(
    'يمكنك تغيير النبرة لاحقاً من الإعدادات',
    'You can change this tone anytime in Settings',
  );
  String get continueWarmBtn =>
      _pick('تابع بالأسلوب الدافئ واللطيف', 'Continue with Warm & Gentle');
  String get continueClearBtn =>
      _pick('تابع بالأسلوب الواضح والمباشر', 'Continue with Clear & Direct');
  String get continueFamilyBtn =>
      _pick('تابع بأسلوب فرد من العائلة', 'Continue with Family Style');

  // ─── Elder Home ───
  String elderGreeting(String firstName) =>
      _pick('أهلاً يا $firstName!', 'Hello, $firstName!');
  String get medicineNowLabel => _pick('الدواء الآن', 'Medicine Now');
  String get nextMedicineLabel => _pick('الدواء القادم', 'Next Medicine');
  String get markTakenBtn => _pick('تم أخذه ✓', 'Mark Taken ✓');
  String get takenUndoBtn =>
      _pick('تم أخذه بنجاح ✓ (اضغط للتراجع)', 'Taken ✓ (Tap to undo)');
  String get noScheduledMedsTitle =>
      _pick('كل أدوية اليوم مكتملة!', 'All today’s medicines are done!');
  String get noScheduledMedsSub => _pick(
    'يمكنك إضافة تذكير جديد من تبويب أدويتي أو عبر المساعد الصوتي.',
    'Add a reminder anytime in My Medicines or via voice.',
  );
  String get myMedsBtn => _pick('أدويتي', 'My Medicines');
  String get hospitalsBtn => _pick('المستشفيات', 'Hospitals');
  String get wayHomeBtn => _pick('ساعدني أرجع للبيت', 'Way Home');
  String get dailyCheckInBtn => _pick('طمّنا عليك', 'Daily Check-In');
  String get myFamilyBtn => _pick('عائلتي', 'My Family');
  String get nextVisitBtn => _pick('زيارتي القادمة', 'Next Visit');
  String get todayScheduleOnly => _pick('جدول اليوم', "Today's Schedule");
  String scheduleHeader(String name) =>
      _pick('$name · جدول اليوم', "$name · Today's Schedule");
  String get statusCompleted => _pick('مكتملة', 'Completed');
  String get statusSkipped => _pick('تم تخطيها', 'Skipped');
  String get statusDueNow => _pick('الآن', 'Now');
  String get statusPending => _pick('قيد الانتظار', 'Upcoming');
  String get statusMissed => _pick('فات موعدها', 'Missed');
  String get emergencyButton => _pick('أحتاج مساعدة', 'I Need Help');

  // ─── Voice Assistant ───
  String get voiceHeaderTitle => _pick('اسأل مساعدك', 'Ask Your Assistant');
  String get voiceTodayLabel => _pick('اليوم · ١٠:٣٠ ص', 'Today · 10:30 AM');
  String get badgeDoseLogged => _pick('✓ سُجّلت الجرعة', '✓ Dose Logged');
  String badgeFamilyCall(String contact) =>
      _pick('📞 اتصال بالعائلة · $contact', '📞 Calling Family · $contact');
  String get assistantThinking =>
      _pick('المساعد يفكّر…', 'Assistant is thinking…');
  String get listeningNow =>
      _pick('جارٍ الاستماع… تحدث الآن', 'Listening… speak now');
  String get listeningSendHint =>
      _pick('جارٍ الاستماع… اضغط للإرسال', 'Listening… tap to send');
  String get tapMicToSpeak =>
      _pick('اضغط على الميكروفون للتحدث', 'Tap the microphone to speak');
  String get youCanSay => _pick('يمكنك أن تقول:', 'You can say:');
  String get chipNearestHospital =>
      _pick('«أين أقرب مستشفى؟»', '“Nearest hospital?”');
  String get chipCallDaughter => _pick('«اتصل بابنتي»', '“Call my daughter”');
  String get chipTookMed => _pick('«أخذت حبة ميتفورمين»', '“I took Metformin”');
  String get orTypeQuestion => _pick('أو اكتب سؤالك', 'Or type your question');
  String get typeQuestionHint =>
      _pick('اكتب سؤالك أو طلبك هنا…', 'Type your question or command here…');
  String get sendBtn => _pick('إرسال', 'Send');
  String get speakBtn => _pick('تحدّث', 'Speak');
  String get nearbyHospitalsFoundLabel =>
      _pick('المستشفيات القريبة منك', 'Nearby Hospitals');
  String get voiceNoMatchingMedError => _pick(
    'لم أجد دواءً بهذا الاسم في جدولك. يمكنك اختيار الدواء من قائمة أدويتي.',
    'I could not find a matching medicine in your schedule. Please pick it in My Medicines.',
  );

  // ─── Medications ───
  String get medsTitle => _pick('أدويتي', 'My Medicines');
  String get segToday => _pick('اليوم', 'Today');
  String get segAllMeds => _pick('كل الأدوية', 'All Medicines');
  String get segLog => _pick('السجل', 'History');
  String get doseTakenPrimaryBtn => _pick('تم أخذها ✓', 'Taken ✓');
  String get skipDoseBtn => _pick('تخطي الجرعة', 'Skip Dose');
  String get otherMedsSection => _pick('أدوية أخرى', 'Other Medicines');
  String get addMedOrReminder =>
      _pick('إضافة دواء أو تذكير جديد', 'Add New Medicine or Reminder');
  String get noLoggedDosesYet =>
      _pick('لا توجد جرعات مسجّلة حتى الآن.', 'No logged doses yet.');
  String get deleteConfirmTitle => _pick('تأكيد الحذف', 'Confirm Delete');
  String deleteConfirmBody(String name) => _pick(
    'هل أنت متأكد من حذف "$name" من التذكيرات؟',
    'Are you sure you want to remove "$name"?',
  );
  String get deleteBtn => _pick('حذف', 'Delete');
  String get loggedByFamilyTag =>
      _pick('بمساعدة العائلة', 'Assisted by family');
  String get saveReminderBtn => _pick('حفظ التذكير ✓', 'Save Reminder ✓');

  // ─── Hospitals & Next Visit ───
  String get hospitalsTitle => _pick('المستشفيات المسجّلة', 'Saved Hospitals');
  String get hospitalsSub => _pick(
    'المستشفيات الخاصة التي سجّلتها عائلتك · اتصال واتجاهات',
    'Private hospitals saved by your family · Call & Directions',
  );
  String get hospitalSearchHint =>
      _pick('ابحث عن مستشفى أو تخصص…', 'Search hospital or specialty…');
  String get specAll => _pick('الكل', 'All');
  String get specGeneral => _pick('عام', 'General');
  String get specCardio => _pick('القلب', 'Cardiology');
  String get specEyes => _pick('العيون', 'Ophthalmology');
  String get specOrtho => _pick('العظام', 'Orthopedics');
  String get specDental => _pick('الأسنان', 'Dental');
  String get specDerm => _pick('الجلدية', 'Dermatology');
  String get nextVisitWhoAccompanies =>
      _pick('من يرافقني للطبيب؟', 'Who is accompanying me?');
  String get noMatchingHospitals => _pick(
    'لا توجد مستشفيات مطابقة لهذا البحث حالياً.',
    'No hospitals match this filter right now.',
  );
  String get directionsBtn => _pick('الاتجاهات', 'Directions');
  String get callBtn => _pick('اتصال', 'Call');
  String callingMsg(String name, String phone) =>
      _pick('📞 جارٍ الاتصال بـ $name ($phone)…', '📞 Calling $name ($phone)…');

  String get nextVisitTitle => _pick('زيارتي القادمة', 'Next Visit');
  String get nextVisitSub => _pick(
    'سجل عائلي · تفاصيل الزيارة والمرافق المحدد',
    'Family plan · Visit details and assigned companion',
  );
  String get upcomingVisitBadge => _pick('الزيارة القادمة', 'Upcoming Visit');
  String get familyRecordBadge => _pick('سجل عائلي', 'Family Record');
  String get placeLabel => _pick('المكان', 'Location');
  String get assignedCompanionLabel =>
      _pick('المرافق المحدد', 'Assigned Companion');
  String get noUpcomingVisitTitle =>
      _pick('لا توجد زيارات قادمة حالياً', 'No upcoming visits scheduled');
  String get noUpcomingVisitSub => _pick(
    'عندما تضيف عائلتك موعد زيارة جديداً سيظهر هنا مع اسم المرافق.',
    'When your family adds a visit plan, it will appear here with the companion.',
  );

  // ─── Elder Family & Emergency ───
  String get elderFamilyTitle => _pick('عائلتي', 'My Family');
  String get elderFamilySub => _pick(
    'ترتيب الاتصال عند الطوارئ وجهات الاتصال الموثوقة',
    'Emergency priority order and trusted contacts',
  );
  String priorityLabel(int n) =>
      _pick('الأولوية ${digits(n)}', 'Priority ${digits(n)}');
  String get editBtn => _pick('تعديل', 'Edit');
  String get addContactBtn => _pick('إضافة جهة اتصال', 'Add Contact');
  String get familyRequestsHeading => _pick(
    'طلبات ربط العائلة ومقدمي الرعاية',
    'Family & Caregiver Link Requests',
  );
  String caregiverRequestLine(String name, String role) => _pick(
    'طلب ربط عائلي · $name ($role)',
    'Caregiver Link Request · $name ($role)',
  );
  String get consentPrivacyNote => _pick(
    'لن تتم مشاركة بياناتك إلا بعد موافقتك.',
    'Your health data will only be shared after your approval.',
  );
  String get approveBtn => _pick('قبول', 'Approve');
  String get declineBtn => _pick('رفض', 'Decline');
  String get approvedTag => _pick('تم القبول ✓', 'Approved ✓');
  String get declinedTag => _pick('مرفوض', 'Declined');
  String get saveContactBtn => _pick('حفظ جهة الاتصال ✓', 'Save Contact ✓');
  String get relationLabel => _pick('صلة القرابة', 'Relationship');
  String get emergencyContactToggle =>
      _pick('الاتصال في حالات الطوارئ', 'Include in emergency calls');
  String get emergencyContactToggleSub => _pick(
    'يُدرج ضمن قائمة الاتصال المتسلسل عند طلب المساعدة',
    'Included in sequential priority calling during emergencies',
  );

  // Emergency Help & Help Is Coming
  String get emergencyHelpTitle => _pick('مساعدة الطوارئ', 'Emergency Help');
  String get emergencyHelpSub => _pick(
    'مساعدة فورية · تنبيه العائلة',
    'Immediate help · Notifying family',
  );
  String get helpComingTitle =>
      _pick('المساعدة في الطريق إليك', 'Help is on the way');
  String helpComingAckSub(String name) => _pick(
    '$name أكدت الاستجابة · ابقَ في مكان آمن',
    '$name confirmed response · Stay in a safe place',
  );
  String get helpComingCallingSub => _pick(
    'ابقَ مكانك · موقعك مُشارَك مع عائلتك',
    'Stay calm · Live location shared with your family',
  );
  String callingInSeconds(int sec) => _pick(
    'الاتصال خلال ${digits(sec)} ثانية…',
    'Calling in ${digits(sec)} seconds…',
  );
  String get autoEscalationHint => _pick(
    'سيتم الاتصال بعائلتك بالترتيب وإرسال موقعك تلقائياً.',
    'Calling your family in priority order with your live location.',
  );
  String get locationSharedTitle =>
      _pick('تمت مشاركة موقعك', 'Location Shared');
  String get callEmsBtn => _pick('اتصل بالطوارئ (١٢٣)', 'Call EMS (123)');
  String callPrimaryFamilyBtn(String name, String relation) => _pick(
    'اتصل بالعائلة ($name – $relation)',
    'Call Family ($name – $relation)',
  );
  String get imOkayCancelCountdown =>
      _pick('أنا بخير الآن. إلغاء', "I'm okay now. Cancel");
  String get imOkayCancelActive =>
      _pick('أنا بخير الآن · إلغاء', "I'm okay now · Cancel");
  String get escalationHeader => _pick(
    'ترتيب الاتصال · توقف التصعيد بعد الاستجابة',
    'Priority Escalation · Stops once answered',
  );
  String get nextContactTestBtn => _pick('التالي', 'Next');
  String get contactStatusNoAnswer => _pick('لا يردّ', 'No Answer');
  String get contactStatusCalling => _pick('جارٍ الاتصال…', 'Calling…');
  String get contactStatusWaiting => _pick('لم يُتصل بعد', 'Not Called Yet');
  String get contactStatusResponded => _pick('استجابت ✓', 'Responded ✓');
  String helpRespondedBanner(String name) => _pick(
    '$name استجابت وهي في الطريق إليك ✓',
    '$name responded and is on the way ✓',
  );
  String get emsFallbackWarning => _pick(
    'لم يرد أحد من العائلة حتى الآن — اضغط للاتصال بالطوارئ (١٢٣) فوراً.',
    'No family member answered yet — tap to call EMS (123) immediately.',
  );
  String get alertCancelledSnack => _pick(
    'تم إلغاء التنبيه وإبلاغ عائلتك أنك بخير الآن.',
    'Alert cancelled and your family has been notified.',
  );

  // ─── Way Home & Daily Check-In ───
  String get wayHomeTitle =>
      _pick('ساعدني أرجع للبيت', 'Help Me Find Way Home');
  String get wayHomeSub =>
      _pick('خطوة بخطوة إلى المنزل', 'Step-by-step guidance');
  String get startHomeGuidanceBtn =>
      _pick('ابدأ إرشادي للمنزل', 'Start Guidance Home');
  String get voiceGuidanceActiveBtn =>
      _pick('التوجيه الصوتي يعمل الآن', 'Voice Guidance Active');
  String get callMyFamilyBtn => _pick('اتصل بعائلتي', 'Call My Family');
  String get checkInTitle => _pick('طمّنا عليك', 'Daily Check-In');
  String get checkInSub => _pick(
    'الفحص اليومي اختياري · يمكنك تخطّيه',
    'Daily check-in is optional · Skip anytime',
  );
  String get howFeelToday => _pick('كيف تشعر اليوم؟', 'How do you feel today?');
  String get howDaySoFar =>
      _pick('كيف كان يومك حتى الآن؟', 'How is your day going?');
  String get submitCheckInBtn =>
      _pick('إرسال الفحص اليومي ✓', 'Send Daily Check-In ✓');
  String get checkInSavedSnack => _pick(
    '✓ تم إرسال الفحص اليومي وطمأنة عائلتك بنجاح',
    '✓ Daily check-in sent to reassure your family',
  );
  String get checkInErrorSnack => _pick(
    'تعذّر إرسال الفحص اليومي حالياً. حاول مرة أخرى.',
    'Could not submit check-in right now. Please try again.',
  );

  // ─── Profile & Settings ───
  String get profileTitle =>
      _pick('الملف الشخصي والإعدادات', 'Profile & Settings');
  String get profileSub => _pick(
    'تحكّم في المظهر، الخط، الصوت، وعائلتك',
    'Manage appearance, text size, voice, and family',
  );
  String get appearanceTitle => _pick('المظهر', 'Appearance');
  String get fontContrastTitle => _pick('الخط والتباين', 'Text & Contrast');
  String get voiceSpeechTitle => _pick('الصوت والكلام', 'Voice & Speech');
  String get medAlertsTitle => _pick('تنبيهات الدواء', 'Medicine Alerts');
  String get dailyCheckInSettingTitle =>
      _pick('الفحص اليومي', 'Daily Check-In');
  String get dailyCheckInSettingSub =>
      _pick('اختياري · يمكنك إيقافه', 'Optional · Disable anytime');
  String get languageTitle => _pick('اللغة / Language', 'Language / اللغة');
  String get languageValue => isArabic ? 'العربية (RTL)' : 'English (LTR)';
  String get switchToFamilyPortal =>
      _pick('فتح بوابة العائلة (فاطمة)', 'Switch to Family Portal (Fatima)');
  String get switchToElderMode =>
      _pick('التبديل لواجهة كبير السن', 'Switch to Elder View');
  String get signOutBtn => _pick('تسجيل الخروج', 'Sign Out');

  // Accessibility FAB Sheet
  String get a11yMenuTitle =>
      _pick('إجراءات سهولة الاستخدام', 'Accessibility Quick Actions');
  String get a11yTooltip =>
      _pick('إعدادات القراءة والوضوح', 'Accessibility Options');
  String get fontSize => _pick('حجم الخط', 'Font Size');
  String get textSpacing => _pick('تباعد النصوص', 'Text Spacing');
  String get contrastLabel => _pick('التباين', 'Contrast');
  String get highContrastMode =>
      _pick('وضع التباين العالي', 'High Contrast Mode');
  String get readAloud => _pick('القراءة الصوتية', 'Read Screen Aloud');
  String get readAloudActive =>
      _pick('القراءة الصوتية مفعّلة', 'Screen reader mode enabled');
  String get resetDefaults =>
      _pick('إعادة الضبط للافتراضي', 'Reset to Defaults');
  String get onLabel => _pick('مفعّل', 'On');
  String get offLabel => _pick('معطّل', 'Off');
  String get normalLabel => _pick('عادي', 'Normal');
  String get largeLabel => _pick('كبير', 'Large');
  String get extraLargeLabel => _pick('كبير جداً', 'Extra Large');

  // ─── Family Mobile Portal (v4 Rows 7, 7B, 7C) ───
  String get familyBrandSub => _pick('رفيق العائلة', 'Rafiq Family');
  String familyGreeting(String firstName) =>
      _pick('أهلاً يا $firstName', 'Hello, $firstName');
  String familyDateHeader(String date) => date;
  String followingElderLabel(String name) =>
      _pick('متابعة: $name', 'Following: $name');
  String get fineRightNow => _pick('بخير الآن', 'Safe right now');
  String get reassuranceTodayTitle =>
      _pick('طمأنينة اليوم', "Today's Reassurance");
  String get todayMoodLabel => _pick('مزاج اليوم', "Today's mood");
  String get moodHappy => _pick('سعيد', 'Happy');
  String get moodOkay => _pick('بخير', 'Fine');
  String get lastActive12m =>
      _pick('آخر نشاط: قبل ١٢ دقيقة', 'Last active: 12 min ago');
  String get dosesUnit => _pick('جرعات', 'doses');
  String get callToReassureBtn => _pick('اتصال للاطمئنان', 'Call to Check In');
  String get bentoMedicalVisits => _pick('الزيارات الطبية', 'Medical Visits');
  String get bentoManageMeds => _pick('إدارة الأدوية', 'Manage Meds');
  String get bentoWeeklyReport => _pick('تقرير الأسبوع', 'Weekly Report');
  String get bentoSafeLocation => _pick('الموقع الآمن', 'Safe Location');

  // Family Medications (`إدارة أدوية الوالد`)
  String get parentMedsTitle => _pick('أدوية الوالد', "Parent's Medicines");
  String get weeklyAdherenceTitle =>
      _pick('الالتزام هذا الأسبوع', 'Weekly Adherence');
  String get refillPackAction => _pick('تجديد العبوة', 'Refill Pack');
  String lowStockBannerText(String med, int left) => _pick(
    '$med أوشك على النفاد · متبقي ${digits(left)} حبات',
    '$med running low · ${digits(left)} pills left',
  );
  String get todayDosesHeading => _pick('جرعات اليوم', "Today's Doses");
  String get addNewMedicineBtn => _pick('إضافة دواء جديد', 'Add New Medicine');
  String get editMedicineTitle => _pick('تعديل الدواء', 'Edit Medicine');

  // Family Visits (`الزيارات الطبية` & `إضافة / تعديل زيارة طبية`)
  String get medicalVisitsTitle => _pick('الزيارات الطبية', 'Medical Visits');
  String get addEditVisitTitle =>
      _pick('إضافة / تعديل زيارة طبية', 'Add / Edit Medical Visit');
  String get segUpcoming => _pick('القادمة', 'Upcoming');
  String get segPast => _pick('السابقة', 'Past');
  String get pastVisitsLogHeading =>
      _pick('سجل الزيارات السابقة', 'Past Visits History');
  String get addNewVisitBtn => _pick('إضافة زيارة جديدة', 'Add New Visit');
  String get saveVisitBtn => _pick('حفظ الزيارة', 'Save Visit');
  String get assignCompanionHeading =>
      _pick('تعيين المرافق المسؤول', 'Assign Accompanying Family Member');
  String visitSyncNote(String firstName) => _pick(
    'تتزامن تلقائياً مع شاشة «زيارتي القادمة» عند $firstName',
    "Syncs automatically to $firstName's Next Visit screen",
  );
  String get remindBeforeVisitChip => _pick('ذكرني قبل الموعد', 'Remind Me');
  String get viewDetailsChip => _pick('عرض التفاصيل', 'Details');

  // Family Incoming SOS & Active SOS Coordination
  String get incomingSosChip => _pick('تنبيه طوارئ وارد', 'Incoming SOS Alert');
  String elderRequestedHelpNow(String name) =>
      _pick('$name طلب المساعدة الآن!', '$name requested help right now!');
  String get liveGpsChip => _pick('GPS مباشر', 'Live GPS');
  String currentEscalationTurn(String name) =>
      _pick('الدور الحالي: $name', 'Current turn: $name');
  String get respondedOnMyWayBtn =>
      _pick('استجبت — أنا في الطريق', 'I Responded — On My Way');
  String get callParentNowBtn =>
      _pick('اتصال فوري بالوالد', 'Call Parent Immediately');
  String get onWayToParentTitle =>
      _pick('في الطريق للوالد', 'On the Way to Parent');
  String escalationStoppedBanner(String elderName) => _pick(
    'تم إيقاف التصعيد — أنتِ في الطريق لـ $elderName',
    'Escalation stopped — You are on the way to $elderName',
  );
  String get escalationStoppedSub => _pick(
    'توقّف تنبيه باقي المرافقين — الاتصال بالإسعاف ١٢٣ يدوي عند الحاجة',
    'Other caregivers notified — Manual 123 EMS call available below',
  );
  String get familyNotifiedYouResponded => _pick(
    'تم إبلاغ طارق ومنى أنكِ استجبتِ ✓',
    'Tarek and Mona were notified that you responded ✓',
  );
  String get checkedOnParentCloseBtn =>
      _pick('تم الاطمئنان — إغلاق البلاغ', 'Checked In — Close SOS Alert');

  // Safe Location (`الموقع الآمن`)
  String get safeLocationTitle => _pick('الموقع الآمن', 'Safe Location');
  String get locationPrivacyBannerTitle => _pick(
    'الموقع يُشارك فقط بإذن الوالد أو عند الطوارئ',
    'Location is shared only with consent or during SOS',
  );
  String get locationPrivacyBannerSub => _pick(
    'لا تتبّع مستمر · يقدر والدك يوقف المشاركة في أي وقت',
    'Zero continuous tracking · Your parent can pause anytime',
  );
  String get homeZone150mChip =>
      _pick('نطاق المنزل · ١٥٠ م', 'Home Zone · 150 m');
  String get registeredHomeLocation =>
      _pick('موقع المنزل المسجّل', 'Registered Home Location');
  String get lastSeenAtHome =>
      _pick('آخر ظهور: في المنزل', 'Last seen: At Home');
  String get updateHomeAddressBtn =>
      _pick('تحديث عنوان المنزل', 'Update Home Address');

  // Weekly Report (`التقرير الأسبوعي للطمأنينة`)
  String get weeklyReportTitle =>
      _pick('التقرير الأسبوعي للطمأنينة', 'Weekly Reassurance Report');
  String get excellentChip => _pick('ممتاز', 'Excellent');
  String get moodTrendHeading => _pick('اتجاه المزاج', 'Mood Trend');
  String get hydrationMovementHeading =>
      _pick('الترطيب والحركة', 'Hydration & Movement');
  String get shareReportPdfBtn =>
      _pick('مشاركة التقرير مع الطبيب (PDF)', 'Share Report with Doctor (PDF)');

  // Family Priority, Linking, Medical Card & Account Settings
  String get organizeFamilyPrioritiesTitle =>
      _pick('تنظيم العائلة والأولويات', 'Family & Escalation Priorities');
  String get organizeFamilyPrioritiesSub => _pick(
    'رتّب من يُبلَّغ أولاً في الطوارئ',
    'Order who gets notified first during emergencies',
  );
  String get sharedPermissionsHeading =>
      _pick('صلاحيات المشاركة', 'Shared Permissions');
  String get linkParentAccountTitle =>
      _pick('ربط حساب الوالد', 'Link Parent Account');
  String get seniorMedicalCardTitle =>
      _pick('الملف الطبي للوالد', 'Senior Medical Card');
  String get editMedicalCardTitle =>
      _pick('تعديل الملف الطبي', 'Edit Medical Card');
  String get familyAccountSettingsTitle =>
      _pick('إعدادات حساب العائلة', 'Family Account Settings');

  // Legacy / Shared Family strings
  String get needsResponseBadge => _pick('يحتاج إلى ردك', 'Needs Response');
  String get viewAlertAndRespond =>
      _pick('عرض التنبيه والرد', 'View Alert & Respond');
  String get eldersLinkedKpi => _pick('كبار السن\nالمرتبطون', 'Linked\nElders');
  String get visitPlansKpi => _pick('خطط الزيارات', 'Visit\nPlans');
  String get doneRemindersKpi =>
      _pick('التذكيرات\nالمنفذة', 'Completed\nReminders');
  String get familyMembersHeading =>
      _pick('أفراد عائلتك', 'Your Family Members');
  String get todayRemindersHeading =>
      _pick('تذكيرات اليوم', "Today's Reminders");
  String get viewAll => _pick('عرض الكل', 'View All');
  String get nextVisitPlanHeading =>
      _pick('خطة الزيارة القادمة', 'Next Visit Plan');
  String get careToolsHeading => _pick('أدوات الرعاية', 'Care Tools');
  String get recentActivityHeading => _pick('النشاط الأخير', 'Recent Activity');
  String get addReminderScreenTitle =>
      _pick('إضافة دواء / تذكير', 'Add Medicine / Reminder');
  String get addReminderScreenSub => _pick(
    'دواء أو روتين لأحد كبار السن المرتبطين.',
    'Add a medicine or routine for a linked elder.',
  );
  String get selectElderLabel => _pick('كبير السن *', 'Elder *');
  String get categoryLabel => _pick('الفئة *', 'Category *');
  String get catMed => _pick('الدواء', 'Medicine');
  String get catActivity => _pick('النشاط', 'Activity');
  String get catRoutine => _pick('الروتين', 'Routine');
  String get reminderTitleInput =>
      _pick('عنوان التذكير / الدواء *', 'Reminder / Medicine Title *');
  String get timeInput => _pick('الوقت *', 'Time *');
  String get repeatInput => _pick('التكرار *', 'Repeat *');
  String get durationLabel => _pick('المدة', 'Duration');
  String get durationOngoing => _pick('يومياً مستمر', 'Daily Ongoing');
  String get durationSevenDays => _pick('لمدة 7 أيام', 'For 7 Days');
  String get dosageInstructionsInput =>
      _pick('الجرعة / التعليمات', 'Dosage / Instructions');
  String get saveReminderCta => _pick('حفظ الدواء', 'Save Medicine');
  String get respondNowBtn =>
      _pick('تأكيد الاستجابة (أنا في الطريق ✓)', 'Respond (On My Way ✓)');
  String get markResolvedBtn =>
      _pick('تم الاطمئنان وإنهاء التنبيه', 'Resolve Alert');
  String get markAssistedBtn =>
      _pick('تم التناول بمساعدة العائلة ✓', 'Mark Assisted Taken ✓');

  // ─── Connection Banner & Errors ───
  String get socketReconnecting => _pick(
    'جارٍ إعادة الاتصال بالتحديثات الحية…',
    'Reconnecting to live updates…',
  );
  String get socketError => _pick(
    'التحديثات الحية غير متاحة. اضغط إعادة المحاولة.',
    'Live updates unavailable. Tap Retry.',
  );
  String get retryBtn => _pick('إعادة المحاولة', 'Retry');
  String get errorGenericTitle =>
      _pick('حدث خطأ غير متوقع', 'Something went wrong');

  // ─── Unified v4 Family & Map Getters ───
  String get viewAllLink => viewAll;
  String get openInGoogleMaps =>
      _pick('فتح في خرائط جوجل', 'Open in Google Maps');
  String get saveChangesBtn => _pick('حفظ التغييرات', 'Save Changes');
  String get homeAddressLabel => _pick('عنوان المنزل', 'Home Address');
  String get famReassuranceTitle =>
      _pick('لوحة الطمأنينة', 'Reassurance Dashboard');
  String get famTodayReassurance => reassuranceTodayTitle;
  String get famCheckInCall => callToReassureBtn;
  String get famBentoMeds => bentoManageMeds;
  String get famBentoVisits => bentoMedicalVisits;
  String get famBentoSafeLoc => bentoSafeLocation;
  String get famBentoWeeklyReport => bentoWeeklyReport;
  String get famMedsTitle => parentMedsTitle;
  String get famWeeklyAdherence => weeklyAdherenceTitle;
  String famLowStockWarning(String med, int left) =>
      lowStockBannerText(med, left);
  String get famRefillBtn => refillPackAction;
  String get famVisitsTitle => medicalVisitsTitle;
  String get famVisitsUpcomingTab => segUpcoming;
  String get famVisitsPastTab => segPast;
  String get famAddVisitBtn => addNewVisitBtn;
  String get famRemindBeforeVisit => remindBeforeVisitChip;
  String get famAddVisitTitle => _pick('إضافة زيارة طبية', 'Add Medical Visit');
  String get famEditVisitTitle =>
      _pick('تعديل الزيارة الطبية', 'Edit Medical Visit');
  String get famDoctorNameLabel => _pick('اسم الطبيب', 'Doctor Name');
  String get famSpecialtyLabel => _pick('التخصص الطبي', 'Medical Specialty');
  String get famVisitDateLabel => _pick('تاريخ الزيارة', 'Visit Date');
  String get famVisitNotesLabel => _pick('ملاحظات العائلة', 'Family Notes');
  String get famSaveVisitBtn => saveVisitBtn;
  String get famIncomingSosTitle => incomingSosChip;
  String get famAckOnMyWayBtn => respondedOnMyWayBtn;
  String get famActiveSosTitle => onWayToParentTitle;
  String get famResolveSosBtn => checkedOnParentCloseBtn;
  String get famSafeLocTitle => safeLocationTitle;
  String get famSafeZonePrivacy => locationPrivacyBannerTitle;
  String get famUpdateHomeBtn => updateHomeAddressBtn;
  String get famWeeklyTitle => weeklyReportTitle;
  String get famSharePdfBtn => shareReportPdfBtn;
  String get famFilterAll => _pick('الكل', 'All');
  String get famFilterMeds => _pick('الأدوية', 'Meds');
  String get famFilterSos => _pick('الطوارئ', 'SOS');
  String get famFilterDaily => _pick('اليومي', 'Daily');
  String get famPriorityTitle => organizeFamilyPrioritiesTitle;
  String get famPriorityChainSub => organizeFamilyPrioritiesSub;
  String get famLinkTitle => linkParentAccountTitle;
  String get famLinkSub => _pick(
    'أدخل رمز ربط الوالد أو رقم هاتفه للمتابعة بموافقته',
    'Enter parent pairing code or phone number to link with consent',
  );
  String get famLinkCodeLabel =>
      _pick('رمز الربط أو رقم هاتف الوالد', 'Pairing Code or Parent Phone');
  String get famSendLinkBtn => _pick('إرسال طلب الربط', 'Send Link Request');
  String get famLinkSentBanner => _pick(
    'تم إرسال طلب الربط بنجاح بانتظار موافقة الوالد ✓',
    'Link request sent — awaiting parent approval ✓',
  );
  String get famMedicalCardTitle => seniorMedicalCardTitle;
  String get famEditMedicalCardTitle => editMedicalCardTitle;
  String get famBloodTypeLabel => _pick('فصيلة الدم', 'Blood Type');
  String get famAllergiesLabel => _pick('الحساسية الدوائية', 'Drug Allergies');
  String get famChronicLabel => _pick('الأمراض المزمنة', 'Chronic Conditions');
  String get famTreatingDoctorLabel =>
      _pick('الطبيب المعالج', 'Treating Physician');
  String get famSaveMedicalCardBtn =>
      _pick('حفظ البطاقة الطبية', 'Save Medical Card');
  String get famAccountSettingsTitle => familyAccountSettingsTitle;

  // ─── Figma Final & Updated Docs (v5) ───
  String get myRecordsTitle => _pick('سجلاتي', 'My Records');
  String get parentRecordsTitle => _pick('سجلات الوالد', "Parent's Records");
  String get tabMeds => _pick('الأدوية', 'Meds');
  String get tabWater => _pick('الماء', 'Water');
  String get tabMovement => _pick('الحركة', 'Movement');
  String get tabAppointments => _pick('المواعيد', 'Appointments');
  String get addWaterCupBtn => _pick('+ شربت كوب ماء', '+ Drank a Cup of Water');
  String get addWalk5MinBtn =>
      _pick('+ سجّلت 5 دقائق مشي', '+ Logged 5 Min Walk');
  String get undoBtn => _pick('تراجع', 'Undo');
  String waterRemainingLabel(int cups) =>
      _pick('متبقي ${digits(cups)} أكواب', '${digits(cups)} cups left');
  String walkRemainingLabel(int mins) =>
      _pick('متبقي ${digits(mins)} دقيقة', '${digits(mins)} min left');
  String get highContrastTogglePill => _pick('تباين عالٍ', 'High Contrast');
  String get elderMedicalCardTitle => _pick('ملفي الطبي', 'My Medical Card');
  String get readMedicalCardAloudBtn =>
      _pick('اقرأ بياناتي الطبية بصوت واضح', 'Read My Medical Card Aloud');
  String get stopReadingBtn => _pick('إيقاف القراءة', 'Stop Reading');
  String get replayReadingBtn => _pick('إعادة القراءة', 'Replay');
  String get scanMedBoxBtn =>
      _pick('مسح علبة الدواء بالكاميرا', 'Scan Medicine Box');
  String get scanMedBoxTitle => _pick('مسح علبة الدواء', 'Medicine Box Scanner');
  String get supportReportTitle =>
      _pick('الإبلاغ عن مشكلة للإدارة', 'Send Technical Support Report');
  String get supportReportSubmitBtn =>
      _pick('إرسال البلاغ للإدارة', 'Send Report to Admin');
  String get symptomGuidanceTitle =>
      _pick('إرشادات راحة منزلية آمنة', 'Safe Home Comfort Guidance');
  String get nearestSavedHospitalCta =>
      _pick('أقرب مستشفى محفوظ', 'Nearest Saved Hospital');
  String get sosCancelledTitle =>
      _pick('تم إلغاء الطوارئ بأمان', 'Emergency Cancelled Safely');
  String get sosExhaustedTitle =>
      _pick('لم يُجب أحد من العائلة', 'No Family Member Answered');
  String get retryFamilyCallBtn =>
      _pick('إعادة محاولة الاتصال بالعائلة', 'Retry Calling Family');
  String get wayHomeArrivedTitle =>
      _pick('الحمد لله على السلامة!', 'Arrived Safely Home!');
  String get incomingMedAlarmTitle =>
      _pick('حان موعد دوائك الآن', 'Time for Your Medicine');
  String get snooze10MinBtn =>
      _pick('ذكّرني بعد 10 دقائق (غفوة)', 'Snooze 10 Minutes');
  String get revokeCaregiverTitle =>
      _pick('إلغاء ربط مقدم رعاية', 'Revoke Caregiver Access');
  String get setNewPasswordTitle =>
      _pick('كلمة مرور جديدة', 'Set New Password');
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales.any(
    (l) => l.languageCode == locale.languageCode,
  );

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
