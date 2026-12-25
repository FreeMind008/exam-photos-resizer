/// Lightweight bilingual string lookup (English & Malayalam).
class AppStrings {
  const AppStrings(this.isMl);

  final bool isMl;

  String get appTitle => 'Exam Photos Resizer';
  String get appSubtitle =>
      isMl ? 'പരീക്ഷാ ഫോട്ടോ & ഒപ്പ് റീസൈസർ' : 'Photo, Signature & PDF Tool';
  String get offlineBadge =>
      isMl ? '100% ഓഫ്‌ലൈൻ • സുരക്ഷിതം' : '100% Offline • Private';
  String get privacyHint => isMl
      ? 'നിങ്ങളുടെ ഫോട്ടോകൾ ഫോണിനുള്ളിൽ തന്നെയാണ് പ്രോസസ്സ് ചെയ്യുന്നത്. സെർവറിലേക്ക് ഒന്നും അയക്കില്ല.'
      : 'Photos are processed entirely on your phone. Nothing is ever uploaded.';

  String get step1Preset =>
      isMl ? '1. പരീക്ഷ / ക്രൈറ്റീരിയ തിരഞ്ഞെടുക്കുക' : '1. Choose Exam / Criteria';
  String get presetDropdownLabel =>
      isMl ? 'ആപ്ലിക്കേഷൻ പ്രീസെറ്റ്' : 'Application Preset';
  String get managePresets => isMl ? 'പ്രീസെറ്റുകൾ' : 'Presets';
  String get verifyNotice => isMl
      ? 'അളവുകൾ മാറ്റാവുന്നതാണ്. അപ്‌ലോഡ് ചെയ്യുന്നതിന് മുമ്പ് പുതിയ ഔദ്യോഗിക വിജ്ഞാപനം പരിശോധിക്കുക.'
      : 'Values are editable. Always double-check the latest official notice before uploading.';

  String get step2Photo =>
      isMl ? '2. ഫോട്ടോ തിരഞ്ഞെടുക്കുക' : '2. Select Photo';
  String get gallery => isMl ? 'ഗാലറി' : 'Gallery';
  String get camera => isMl ? 'ക്യാമറ' : 'Camera';
  String get changePhoto => isMl ? 'ഫോട്ടോ മാറ്റുക' : 'Change Photo';
  String get cropAndZoom => isMl ? 'ക്രോപ്പ് / സൂം ചെയ്യുക' : 'Crop / Adjust';
  String get cropApplied => isMl ? 'ക്രോപ്പ് ചെയ്തു' : 'Cropped';
  String get pickPhotoHint => isMl
      ? 'ഗാലറിയിൽ നിന്നോ ക്യാമറയിൽ നിന്നോ ഫോട്ടോ, ഒപ്പ് അല്ലെങ്കിൽ ഡോക്യുമെന്റ് എടുക്കുക'
      : 'Pick a photo, signature, or document from Gallery or Camera';

  String get step3Criteria =>
      isMl ? '3. അളവും ഫോർമാറ്റും (മാറ്റാം)' : '3. Size, DPI & Output Format';
  String get width => isMl ? 'വീതി (Width)' : 'Width';
  String get height => isMl ? 'ഉയരം (Height)' : 'Height';
  String get unit => isMl ? 'യൂണിറ്റ്' : 'Unit';
  String get dpi => isMl ? 'DPI (റെസല്യൂഷൻ)' : 'DPI';
  String get minKb => isMl ? 'കുറഞ്ഞത് (KB)' : 'Min (KB)';
  String get maxKb => isMl ? 'കൂടിയത് (KB)' : 'Max (KB)';
  String get outputFormat => isMl ? 'ഔട്ട്പുട്ട് ഫോർമാറ്റ്' : 'Output Format';
  String get colorMode => isMl ? 'കളർ മോഡ്' : 'Color Mode';
  String get color => isMl ? 'കളർ' : 'Color';
  String get grayscale => isMl ? 'ഗ്രേസ്കെയിൽ' : 'Grayscale';
  String get blackWhite => isMl ? 'B&W (ഒപ്പിന്)' : 'B&W';
  String get saveAsPreset => isMl ? 'പ്രീസെറ്റ് സേവ് ചെയ്യുക' : 'Save as Preset';

  String get nameDateStamp =>
      isMl ? 'പേരും തീയതിയും ചേർക്കുക (Kerala PSC)' : 'Add Name & Date Stamp';
  String get nameDateHint => isMl
      ? 'ഫോട്ടോയ്ക്ക് താഴെ വെള്ള പട്ടയിൽ പേരും തീയതിയും'
      : 'White strip at bottom with name & photo date';
  String get editStamp => isMl ? 'എഡിറ്റ്' : 'Edit';
  String get fullName => isMl ? 'പേര് (Name)' : 'Candidate Name';
  String get photoDate => isMl ? 'ഫോട്ടോ എടുത്ത തീയതി' : 'Date of Photo';
  String get uppercase => isMl ? 'വലിയ അക്ഷരങ്ങളിൽ (UPPERCASE)' : 'UPPERCASE text';
  String get requiredTag => isMl ? 'ആവശ്യമാണ്' : 'Recommended';

  String get convertButton =>
      isMl ? 'കൺവെർട്ട് & പ്രിവ്യൂ കാണുക' : 'Convert & Preview';
  String get processing => isMl ? 'പ്രോസസ്സ് ചെയ്യുന്നു...' : 'Processing...';
  String get pickPhotoFirst =>
      isMl ? 'ദയവായി ആദ്യം ഒരു ഫോട്ടോ തിരഞ്ഞെടുക്കുക.' : 'Please select a photo first.';
  String get invalidDimensions => isMl
      ? 'ശരിയായ വീതി, ഉയരം, DPI എന്നിവ നൽകുക.'
      : 'Please enter valid width, height, and DPI values.';

  String get cropTitle => isMl ? 'ഫോട്ടോ ക്രോപ്പ് ചെയ്യുക' : 'Crop to Aspect Ratio';
  String get cropInstruction => isMl
      ? 'രണ്ട് വിരലുകൾ ഉപയോഗിച്ച് സൂം ചെയ്യുക, നീക്കി ശരിയായി വയ്ക്കുക.'
      : 'Pinch to zoom and drag to frame inside the box.';
  String get applyCrop => isMl ? 'ക്രോപ്പ് പ്രയോഗിക്കുക' : 'Apply Crop';
  String get reset => isMl ? 'റീസെറ്റ്' : 'Reset';

  String get resultTitle => isMl ? 'ഫലം തയ്യാറാണ്!' : 'Ready to Upload!';
  String get dimensions => isMl ? 'ഡയമെൻഷൻ' : 'Dimensions';
  String get fileSize => isMl ? 'ഫയൽ സൈസ്' : 'File Size';
  String get embeddedDpi => isMl ? 'DPI Metadata' : 'Embedded DPI';
  String get format => isMl ? 'ഫോർമാറ്റ്' : 'Format';
  String get jpegQuality => isMl ? 'JPEG ക്വാളിറ്റി' : 'JPEG Quality';
  String get saveToDevice => isMl ? 'ഫോണിൽ സേവ് ചെയ്യുക' : 'Save to Device';
  String get shareFile => isMl ? 'ഷെയർ / അപ്‌ലോഡ്' : 'Share / Open';
  String get savedSuccess => isMl ? 'ഫയൽ സേവ് ചെയ്തു:' : 'Saved to:';
  String get meetsCriteria => isMl ? 'എല്ലാ മാനദണ്ഡങ്ങളും ശരിയാണ്' : 'Meets all criteria';
  String get checkBelowMin => isMl
      ? 'ഫയൽ സൈസ് നിശ്ചിത Min KB-ൽ താഴെയാണ് (ഉയർന്ന ക്വാളിറ്റി ഉപയോഗിച്ചിട്ടുണ്ട്).'
      : 'File is below Min KB even at maximum quality (higher resolution helps).';
  String get checkOverMax => isMl
      ? 'ഈ ഫോർമാറ്റിൽ Max KB-നുള്ളിൽ കൊണ്ടുവരാനായില്ല. JPG അല്ലെങ്കിൽ PDF പരീക്ഷിക്കുക.'
      : 'Could not fit under Max KB in this format. Try JPG or PDF.';
  String get done => isMl ? 'ശരി' : 'Done';
  String get cancel => isMl ? 'റദ്ദാക്കുക' : 'Cancel';
  String get save => isMl ? 'സേവ്' : 'Save';
  String get delete => isMl ? 'കളയുക' : 'Delete';
  String get presetName => isMl ? 'പ്രീസെറ്റ് പേര്' : 'Preset Name';
  String get presetSaved => isMl ? 'പ്രീസെറ്റ് സേവ് ചെയ്തു!' : 'Custom preset saved!';
  String get customPresets => isMl ? 'നിങ്ങളുടെ പ്രീസെറ്റുകൾ' : 'Your Saved Presets';
  String get builtInPresets => isMl ? 'ബിൽറ്റ്-ഇൻ പ്രീസെറ്റുകൾ' : 'Built-in Exam Presets';
  String get noCustomPresets => isMl
      ? 'സേവ് ചെയ്ത കസ്റ്റം പ്രീസെറ്റുകൾ ഇല്ല. ഹോം സ്ക്രീനിൽ അളവുകൾ മാറ്റി സേവ് ചെയ്യാം.'
      : 'No saved custom presets yet. Adjust criteria on the home screen and tap "Save as Preset".';

  // Background correction
  String get bgCorrect => isMl ? 'ബാക്ക്ഗ്രൗണ്ട്' : 'Fix BG';
  String get bgApplied => isMl ? 'ബാക്ക്ഗ്രൗണ്ട് മാറ്റി' : 'BG Fixed';
  String get bgTitle =>
      isMl ? 'ബാക്ക്ഗ്രൗണ്ട് ശരിയാക്കുക' : 'Fix Background';
  String get bgWhite => isMl ? 'വെള്ള' : 'White';
  String get bgBrighten => isMl ? 'തിളക്കം കൂട്ടുക' : 'Brighten Wall';
  String get bgLightBlue => isMl ? 'ഇളം നീല' : 'Light Blue';
  String get bgLightGrey => isMl ? 'ഇളം ചാര' : 'Light Grey';
  String get bgOriginal => isMl ? 'ഒറിജിനൽ' : 'Original';
  String get bgStrength => isMl ? 'സെൻസിറ്റിവിറ്റി' : 'Strength';
  String get bgEdgeSoft => isMl ? 'എഡ്ജ് സ്മൂത്ത്' : 'Soft Edges';
  String get bgTapHint => isMl
      ? 'നിറം തിരഞ്ഞെടുക്കാൻ ബാക്ക്ഗ്രൗണ്ടിൽ ടാപ്പ് ചെയ്യാം. താരതമ്യം ചെയ്യാൻ 👁 അമർത്തിപ്പിടിക്കുക.'
      : 'Tap any spot on the background to re-sample color. Hold compare icon to view original.';
  String get bgApply =>
      isMl ? 'ബാക്ക്ഗ്രൗണ്ട് പ്രയോഗിക്കുക' : 'Apply Background';
  String get bgResetSeed => isMl ? 'ഓട്ടോ' : 'Auto';
  String get bgProcessing => isMl ? 'ശരിയാക്കുന്നു...' : 'Updating...';
  String get resetPhotoEdits => isMl ? 'എഡിറ്റ് റീസെറ്റ്' : 'Reset Edits';

  // Save location popup
  String get saveWhereTitle =>
      isMl ? 'എവിടെ സേവ് ചെയ്യണം?' : 'Where do you want to save?';
  String get saveDirectDownloads =>
      isMl ? 'Downloads-ൽ നേരിട്ട് സേവ് ചെയ്യുക' : 'Save directly to Downloads';
  String get saveDirectDownloadsSub => isMl
      ? 'Files → Downloads-ൽ ഉടൻ കാണാം, അപ്‌ലോഡ് ചെയ്യുമ്പോൾ എളുപ്പത്തിൽ കിട്ടും'
      : 'Appears immediately in Downloads & browser upload pickers';
  String get saveChooseFolder =>
      isMl ? 'ഫോൾഡർ തിരഞ്ഞെടുക്കുക (Save As)' : 'Choose folder & name (Save As)';
  String get saveChooseFolderSub => isMl
      ? 'നിങ്ങൾക്ക് ഇഷ്ടമുള്ള ഫോൾഡറും ഫയൽ പേരും തിരഞ്ഞെടുക്കാം'
      : 'Pick any folder (Downloads, Drive, Documents, etc.)';
  String get openDownloads => isMl ? 'Downloads തുറക്കുക' : 'Open Downloads';
  String get savedInLocation => isMl ? 'സേവ് ചെയ്ത സ്ഥലം:' : 'Saved at:';
}
