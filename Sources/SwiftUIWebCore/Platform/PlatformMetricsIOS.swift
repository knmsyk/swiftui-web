/// iOS overrides of the platform metrics, measured on the `ios/…` goldens (an iPhone SE
/// simulator on iOS 26, decision 0015; `Docs/elements/iOS.md`). Everything not set here keeps
/// macOS's value until an iOS fixture measures it.
extension PlatformMetricsTable {
    package static let iOS: PlatformMetricsTable = {
        let t = PlatformMetricsTable()
        t.disabledLabelOpacity = 0.24                                   // ios/toggle/basic `disabled`: 52 over the label's 215
        // Buttons (ios/button/basic): body labels, 12 pt sideways and 7 pt vertical padding in a capsule.
        t.buttonHorizontalPadding = 12
        t.buttonVerticalPadding = 7
        t.buttonHeight = 103.0 / 3                                      // iOS 27: the 20⅓ pt body line + 2 × 7 (38.5 on iOS 26)
        t.buttonFill = Color(storage: .system(.controlFill), opacityMultiplier: 41.0 / 255)
        // Control sizes and the disabled look (ios/button/looks): mini and small are 31 pt capsules
        // of a subheadline label 10 in; large and extra large 54.5 pt capsules of a body label
        // 20 in; a disabled prominent button wears the bordered fill with its label at 17 %,
        // a disabled plain one its label at 50 %.
        // iOS 27: the line is shorter, the padding the same (31 and 54.5 on iOS 26).
        t.buttonMiniHeight = 28
        t.buttonSmallHeight = 28
        t.buttonLargeHeight = 151.0 / 3
        t.buttonMiniFontSize = 15
        t.buttonSmallFontSize = 15
        t.buttonLargeFontSize = 17
        t.buttonMiniHorizontalPadding = 10
        t.buttonSmallHorizontalPadding = 10
        t.buttonLargeHorizontalPadding = 20
        t.buttonMiniVerticalPadding = 5                                  // the 21 pt subheadline line in 31
        t.buttonSmallVerticalPadding = 5
        t.buttonLargeVerticalPadding = 15
        t.buttonSmallUsesTextStyle = true
        t.buttonDisabledLabelAlpha = 0.24
        t.buttonProminentDisabledLabelAlpha = 0.17
        t.buttonProminentDisabledUsesPlainFill = true
        t.destructiveColor = RGBA(r: 255, g: 57, b: 59)
        t.dividerThickness = 0.5                                        // ios/layout/basics `divider`: a hairline
        // Toggle (ios/toggle/basic): iOS 26's switch fills its 66 × 30 frame at the row's trailing
        // edge, a 38 × 25 white pill knob 2.5 in (0.5 from the on end), green (52, 199, 89) when on.
        // iOS 27 (iPhone 17e): a 61 × 28 switch, its knob 23 tall (the green pill's pixels; knob width estimated).
        t.switchFrameSize = CGSize(width: 61, height: 28)
        t.switchSize = CGSize(width: 61, height: 28)
        t.switchKnobSize = CGSize(width: 36, height: 23)                 // iOS 27 golden: the off knob 36 × 23, 2.5 in
        // The off track (golden pixels read premultiplied: (18, 18, 19, 76)) is a grey (60, 60, 67)
        // at 0.3, 197 over white; the knob's shadow is a faint line under it.
        t.switchOffFill = RGBA(r: 60, g: 60, b: 67, a: 76.0 / 255)
        t.switchKnobShadowAlpha = 0.05
        t.switchKnobInset = 2.5
        t.switchLabelSpacing = 8
        // Slider (ios/slider/basic): 31 pt rows, the accent fill; painted with the iOS round knob.
        t.sliderHeight = 31
        t.sliderTrackHeight = 4
        t.sliderKnobSize = CGSize(width: 27, height: 27)
        t.sliderKnobInset = 13.5
        t.sliderTrackAlpha = 26.0 / 255
        t.sliderFillsWithAccent = true
        t.sliderKnobShadowAlpha = 0.15
        // Stepper (ios/stepper/basic): a 94 × 32 frame holding a 93 × 28 pill, − | + glyphs.
        t.stepperSize = CGSize(width: 94, height: 32)
        t.stepperPillInset = CGSize(width: 0.5, height: 2)
        t.stepperCornerRadius = 14
        t.stepperFill = 11.0 / 255
        t.stepperDisabledFill = 12.0 / 255
        t.stepperDividerAlpha = 75.0 / 255
        // TextField (ios/textfield/basic): 34 pt rounded border 0.5 pt inside, 4 pt corners; 26 pt plain.
        t.textFieldHeight = 34
        t.textFieldMultilinePadding = 8
        t.textFieldIdealInset = 0                                       // unmeasured
        t.textFieldHorizontalPadding = 7.5
        t.textFieldVerticalPadding = 4.75
        t.textFieldCornerRadius = 4
        t.textFieldBorderWidth = 0.5
        t.textFieldBorderAlpha = 0.2
        t.textFieldBorderInside = true
        t.textFieldTextOffset = 1.0 / 6                                 // ios/textfield/basic `rowLabel`: the text 7 pt down a 34 pt field (iOS 27)
        t.textCaretWidth = 2                                            // unverified: UIKit's insertion point
        t.textCaretUsesAccent = true
        t.textSelectionColor = RGBA(r: 0, g: 122, b: 255, a: 0.2)       // unverified: the tint at 20 %
        t.textFieldPlainExtraHeight = 5.0 / 3
        t.textFieldPlainEmptyExtraHeight = 5.0 / 3                      // ios/dark/controls `emptyField`: 22 with only the placeholder (iOS 27), like with text
        t.textFieldPlainTextOffset = -0.75
        t.textFieldPlaceholder = RGBA(r: 60, g: 60, b: 67, a: 0.3)        // placeholderText: 197, 197, 199 over white (iOS and iPadOS 27.3 captures)
        t.textFieldPlaceholderDark = RGBA(r: 235, g: 235, b: 245, a: 0.3)   // placeholderText; ios/dark/controls reads white at 25 %
        t.secureBulletDiameter = 7
        t.secureBulletPitch = 10.5
        t.secureBulletInset = 1.5
        t.secureBulletBaselineOffset = 6.75
        // Picker (ios/picker/basic): the menu is a borderless value + chevrons; the segmented control fills its width.
        t.popUpHeight = 103.0 / 3                                       // iOS 27: line + 2 × 7 (40.5 on iOS 26)
        t.popUpTextInset = 13.5
        t.popUpTextLeading = 12                                         // iOS 27: the value's ink 12 in (ios/picker/basic, a 17e capture), its chevrons where the width puts them
        // iOS 27 (ios/picker/basic and a form row capture): the chevrons 8.5 wide and 12 tall in
        // ink, 7 after the value's ink, a 1.33 stroke; the menu button 84.67 wide.
        t.popUpChevronGap = 14.5 / 3
        t.popUpChevronWidth = 7.17
        t.popUpChevronTrailing = 14.83
        t.popUpChevronRise = 2.9
        t.popUpChevronSeparation = 2.33
        t.popUpRowChevronTrailing = 2.67
        t.popUpChevronStroke = 1.33
        t.segmentedHeight = 31
        t.segmentedFill = 31.0 / 255
        t.segmentedCornerRadius = 16
        t.segmentedSelectedInset = CGSize(width: 2, height: 2)             // ios/picker/basic (iOS 26 and 27): the thumb 2 in from its segment
        t.segmentedSelectedIsWhite = true
        t.segmentedTextAlpha = 221.0 / 255
        t.segmentedSelectedTextAlpha = 216.0 / 255
        // iOS 27 (ios/picker/basic: "Medium" 47 wide unselected and 48 selected; iPhone 17e
        // captures at 3x): regular, the selected segment medium.
        t.segmentedFontWeight = 400
        t.segmentedSelectedFontWeight = 500
        t.segmentedPaintedExtra = 1                                    // iOS 27: drawn 32 tall from the 31 pt frame's top
        t.segmentedTextTop = 8.33                                       // iOS 27 (17e): label ink 11 below the control top
        // Lists and forms: inset grouped cards on a grey ground, 56 pt rows (ios/list/basic, ios/form/basic).
        t.listRowMinimumHeight = 56
        t.listGroupedRowHeight = 52                                     // iOS 27 (iPhone 17e): 52 pt rows
        // Label rows (ios/label/list): the icon at the large image scale, centred in a 24 pt slot
        // (overflowing it), 16 to the title.
        t.listLabelIconWidth = 24
        t.listLabelIconSpacing = 16
        t.listLabelIconScale = .large
        t.listFooterSlotHeight = 0                                     // iOS 27 (ios/list/footer): the slot is the footnote line
        t.listGroupedFooterBottom = 71.0 / 3                           // and the next card 23⅔ below it
        t.listLabelIconOverflows = true                                // iOS 27 (ios/label/list): the row is the title's line
        // An iPad's split view (iPadOS 27, iPad A16: ipad/splitview/*): a 320 pt sidebar column
        // from the window's edge, full height in its own grey, no line after it.
        t.sidebarDefaultWidth = 320
        t.sidebarPanelColor = RGBA(r: 231, g: 234, b: 238)
        t.sidebarDividerThickness = 0
        t.splitContentDefaultWidth = 340                               // iPadOS 27 (A16 portrait capture): the content column beside the detail
        t.splitColumnTakesIdeal = true
        t.controlsUsePlainSpacing = true                                // ios/layout/controls
        t.menuIsPlainLabel = true                                       // ios/menu/basic: "Options" is 62 wide, its body label
        t.menuDisabledLabelAlpha = 67.0 / 255
        // ProgressView (ios/progress/basic): a 4 pt accent bar on a (120, 120, 125) 20 % track, no
        // indeterminate segment, the label 4 above; the circular style is the 20 pt spinner even
        // with a value, its label below in the secondary colour.
        t.progressRowHeight = 4
        t.progressBarHeight = 4
        t.progressTrackColor = RGBA(r: 120, g: 120, b: 125, a: 51.0 / 255)
        t.progressFillsWithAccent = true
        t.progressIndeterminateSegment = 0
        t.progressLabelSpacing = 4
        t.progressCircularIsSpinner = true
        t.progressRingRegularDiameter = 20
        t.spinnerMaxAlpha = 98.0 / 255
        t.spinnerMinAlpha = 30.0 / 255
        t.listLinkChevronSize = CGSize(width: 5, height: 10.5)          // iOS 27 (ios/nav/basic pixels): a lighter, smaller chevron
        t.listLinkChevronStroke = 1.75
        t.listLinkChevronAlpha = 0.235
        t.listLinkChevronTrailing = 4
        t.spinnerInnerRadius = 4.5                                      // iOS 27 (ios/progress/basic): ink from 3.5 to 10 pt out
        t.spinnerOuterRadius = 9
        t.spinnerSpokeWidth = 2
        t.spinnerTakesTint = true
        t.listSeparatorAlpha = 25.0 / 255
        // Navigation bars (ios/nav/basic, ios/nav/inline): 116.5 with the large title, 64 inline.
        t.navigationBarLargeHeight = 116                               // iOS 27 (17e): 153 with the status band; 116.5 on iOS 26
        t.navigationBarInlineHeight = 64
        t.navigationLargeTitleCollapse = 52                             // ios/nav/scroll: the bars' difference (153 - 101 in iOS 27)
        t.navigationTitleInset = 16                                     // the large title starts 16 in (ios/nav/basic pixels)
        t.navigationLargeTitleTop = 67.83                               // iOS 27 (17e): the large title's baseline 2.33 lower than iOS 26 (ios/search/empty-list pixels)
        t.sheetNavigationBarTopInset = 5.5                              // ios/sheet/nav (iOS 27); a 17e's grid takes it down to 5.33
        // Sheets, alerts, dialogs, the tab bar, date pills and list selection (2026-09-18, the iPhone SE
        // simulator: ios/sheet/, ios/alert/, ios/dialog/, ios/tabs/, ios/datepicker/compact, ios/list/selection).
        t.sheetsFillWindow = true
        t.sheetsCentred = false
        t.sheetTopInset = 21
        t.sheetCornerRadius = 39
        t.sheetMediumHeightFraction = 351.0 / 667
        t.sheetMediumSideInset = 6
        t.sheetMediumBottomInset = 6
        t.presentationDimAlpha = 0.2
        t.presentationDarkDimAlpha = 0.48
        // iOS 27 alerts and dialogs (ios/alert/basic, ios/alert/stacked, ios/dialog/basic on the
        // iOS 27 simulator, 2026-10-11): a 320 pt glass panel (237) centred in the window, the
        // 17 pt bold title and 15 pt secondary message leading-aligned 31.5 in, 48 pt capsule
        // buttons (a row of two 20 in and 16 apart, otherwise stacked 16 in and 8 apart), 16 above
        // the bottom; the dialog a 241 pt white panel centred on its source with the same texts
        // and stacked buttons, no arrow, cancel buttons left out.
        t.alertWidth = 320
        t.alertCornerRadius = 34
        t.alertFill = RGBA(r: 237, g: 237, b: 237)
        t.alertInsets = EdgeInsets(top: 25, leading: 16, bottom: 16, trailing: 16)
        t.alertTextInset = 15.5
        t.alertTitleMessageGap = 10.5
        t.alertMessageButtonsGap = 21
        t.alertButtonHeight = 48
        t.alertButtonGap = 16
        t.alertStackedButtonGap = 8
        t.alertRowButtonInset = 4
        t.alertButtonFillAlpha = 31.0 / 255                             // (206) over 237
        t.alertDestructiveColor = RGBA(r: 216, g: 63, b: 56)
        t.alertTitleLineSpacing = 5
        t.alertCancelFilled = false
        t.alertPlainButtonColorIsAccent = false
        t.dialogsArePopovers = true
        t.dialogCentredOnSource = true
        t.dialogWidth = 241
        t.dialogCornerRadius = 32.5
        t.dialogInsets = EdgeInsets(top: 25, leading: 16.5, bottom: 16, trailing: 16.5)
        t.dialogTextInset = 15.5
        t.dialogMessageSize = 15
        t.dialogTitleMessageGap = 10.5
        t.dialogMessageButtonsGap = 21
        t.dialogButtonHeight = 48
        t.dialogButtonGap = 8
        t.dialogGlassFill = RGBA(r: 254, g: 254, b: 254)
        t.dialogButtonFillAlpha = 31.0 / 255                            // (223) over 254
        t.tabBarAtBottom = true
        // Search (ios/search, iOS 27 on the iPhone 17e): the field's band is 86 at rest and presented.
        t.searchBandHeight = 86
        t.searchPresentedBandHeight = 86
        t.searchPresentedTopInset = 36                                 // iOS 27: the content 36 below the status band, no scope bar
        t.searchShowsScopeBar = false
        t.unavailableTitleIsPrimary = true                             // ios/unavailable/basic: a black title
        // iOS 27.3 (iPhone 17e probe): the tray 67.33 x 49, the title (title2) 15 below it, the
        // description (subheadline) 3 below the title, the actions 20 below the text, and the column
        // centred with nothing more above than below it (iOS 27.0, the ios/unavailable goldens: a
        // 40.33 tray, title3, 20 and 24 beneath the description).
        t.unavailableIconSize = 49
        t.unavailableIconGap = 15
        t.unavailableTitleFont = .title2
        t.unavailableDescriptionFont = .subheadline
        t.unavailableDescriptionGap = 3
        t.unavailableDescriptionBottom = 0
        t.unavailableActionsGap = 20
        t.unavailableBottomPadding = 20
        // In a list row (ios/unavailable/in-list, basic `inList`): 16⅙ above, 16⅙ below actions,
        // 19⅙ below a title alone.
        t.unavailableListTopPadding = 97.0 / 6
        t.unavailableListActionsBottomPadding = 97.0 / 6
        t.unavailableListBottomPadding = 115.0 / 6
        t.unavailableIconIsSecondary = true
        t.unavailableTextMaxWidth = nil
        t.unavailableLabelActionsGap = nil
        t.unavailableDescriptionInset = 32                             // the description wraps 32 in from each side (289 of 390)
        t.searchFieldHeight = 146.0 / 3                                // iOS 27: 48.67 tall (17e captures; 48.5 on the 2x grid), 9.75 below the band's top
        t.searchFieldTop = 9.75
        // Presented without a keyboard (ios/search/active step 1), the capsule keeps its place: 28 in
        // and 9.75 down, narrowed by the 48 pt cancel circle 12 to its right.
        t.searchPresentedFieldInset = 28
        t.searchPresentedFieldTop = 9.75
        t.searchCancelGlyphSize = 22
        // iOS 27 (iPhone 17e captures): a black magnifier, the prompt in the secondary label
        // colour (151 over white) and a faint hairline rim.
        t.searchMagnifierIsPrimary = true
        t.searchPromptIsSecondary = true
        t.searchFieldRimAlpha = 0.1
        t.searchMagnifierInset = 14                                     // iOS 27 (ios/search/empty-list pixels): the magnifier 14 in, the text 41
        t.searchTextInset = 41
        t.searchTextLineHeight = 61.0 / 3                                // iOS 27: the body line (20.33), centred in the capsule
        // iOS 27 bar items (ios/search/empty-list): a 36 pt item in a 44 pt glass capsule with a
        // hairline rim; a disabled item's label about a third black, its glass unchanged.
        t.navigationBarGlassOutset = 4
        t.navigationBackButtonLeading = 16                             // iOS 27 (17e): in line with the bar's leading items
        // iOS 27 (ios/tabs/four): the tab capsule's hairline rim, its shadow nearly gone.
        t.tabBarShadowScale = 0.17
        t.glassRimSideAlpha = 0.25                                     // iOS 27 (17e captures): glass rims a quarter black at the sides
        t.tabBarRimAlpha = 0.11                                        // the tab capsule's rim along its top and bottom
        t.tabBarRimSideAlpha = 0.31                                    // and at its sides
        t.tabBarRimHighlight = 0.9
        t.navigationBarImageScale = .large
        t.navigationBarViewPadding = 6
        t.listGroupedContentInset = 20                                 // iOS 27.3 (iPhone 17e probe): a row's content 20 in from its card, in a navigation stack or not (iOS 27.0, the ios/list goldens: 16)
        t.listEmptyFooterHeight = 32.0 / 3                             // iOS 27 (17e capture): an empty footer stack, 45.67 to the next card
        t.listEmptyHeaderHeight = 8                                    // iOS 27 (17e capture): a first header of an empty stack, its card 28 below the title area
        // iOS 27 (17e, iPad A16): symbols 53 to 57 apart, 30 between their frames and 11.5 from the
        // capsule's ends; two framed 44 wide 58 apart in 109. Titles keep the room they had.
        t.navigationBarSharedItemSpacing = 15
        t.navigationBarSharedIconPadding = 7.5
        t.navigationBarSharedTitlePadding = 2
        t.navigationBarSharedInset = 0
        t.listEmptyShowsWindow = true                                  // ios/search/empty-list: white behind an empty grouped list
        // iOS 27.3 (17e, iPad A16): the rim lies outside the 44 pt glass, a third black at its
        // sides; inside, a white line along the top and bottom.
        t.navigationBarGlassRimAlpha = 0.1
        t.navigationBarGlassRimSideAlpha = 0.3
        t.navigationBarGlassHighlight = 0.9
        // Its shadow (17e): 252 below on white, gone 11 pt further, none above or beside it.
        t.navigationBarGlassShadowAlpha = 0.02
        t.navigationBarGlassShadowRadius = 6
        t.navigationBarGlassShadowOffset = 6
        t.navigationBackFill = RGBA(r: 246, g: 246, b: 246, a: 0.6)   // iOS 27.3 (17e): white → 249, 244 → 245, 248 → 246
        t.navigationBackFillDark = RGBA(r: 255, g: 255, b: 255, a: 0.1216)  // iOS 27 (17e): black → 31
        t.disabledBarItemLabelOpacity = 0.32
        t.disabledEditButtonLabelOpacity = 0.24                        // iOS 27 (ios/nav/bar-items): a disabled EditButton is lighter (179 over 243)
        t.searchFieldFill = RGBA(r: 252, g: 253, b: 255, a: 0.67)      // (248) over the grouped ground
        t.datePills = true
        t.datePillHeight = 103.0 / 3                                   // iOS 27: 34⅓ (38.5 on iOS 26)
        t.datePillCornerRadius = 103.0 / 6                             // iOS 27: a capsule (ios/datepicker/compact)
        t.dateTimePillHeight = 36                                      // iOS 27: 36 (40 on iOS 26)
        t.listSelectionInset = 0
        t.listSelectionCornerRadius = 0
        t.listSelectionFill = RGBA(r: 209, g: 209, b: 214)
        t.listEditLeadingInset = 40
        t.listEditGripWidth = 40
        return t
    }()
}
