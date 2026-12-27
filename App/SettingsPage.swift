import AppCore
import AppKit
import SearchKit
import WindowKit

@MainActor
struct SettingsPage {
    struct Context {
        let modules: ModuleManager?
        let hotKeys: LauncherHotKeys
        let rates: ExchangeRateFeed
        let recorder: HotKeyPopover
        let apps: AppHotKeys
        let radial: RadialMenuSettings
        let clipboardHistory: ClipboardHistorySettings
        let ignoredApps: AppListSettings
        let withoutExpansion: AppListSettings
        let fileFolders: FolderListSettings
        let inputKeys: InputSourceKeys
        let inputDefaults: AppInputDefaults
        let remaps: RemapsSettings
        let modifierKeys: ModifierKeysSettings
        let enterGuard: EnterGuardPage
        let addWidgets: @MainActor () -> Void
        let lyricsChanged: LyricsSettingsEditor.Change
        let dictationLanguages: DictationLanguageSettings
        let dictationWords: DictationWordsSettings
        let speechModels: SpeechModelSettings
        let colourKeys: ColourPickerKeysPage
        let statusItem: NSStatusItem?
        let menuBarAgenda: MenuBarAgendaItem
        let calendars: CalendarSettings
        let updates: Updates
        let showOnboarding: @MainActor () -> Void
        let permissionsPage: PermissionsPage
    }

    struct Tab {
        let title: String
        let sections: ((Context) -> [SettingsSection])?
    }

    static let all: [Self] = [
        Self("General", "gearshape") { general($0) },
        Self("Search", "magnifyingglass") { context in
            answers(context.modules, context.rates) + [context.fileFolders.section]
        },
        Self(
            "Widgets", "square.grid.2x2",
            module: module(
                Widgets.moduleID, "Widgets", enabled: true, uses: [.calendars, .location])
        ) { context in
            [
                SettingsSection(
                    "Layout",
                    [
                        .init("Placement", popUp(WidgetPlacement.self, context.modules)),
                        .init("Inside the panel", popUp(WidgetInlineStyle.self, context.modules)),
                        .init("Keep outside widgets while searching", keepOutsideWidgets(context)),
                    ]),
                SettingsSection(
                    "Mouse",
                    [
                        .init("Open a widget with", popUp(WidgetOpenGesture.self, context.modules)),
                        .init(
                            "Search a day clicked in Calendar",
                            SettingsSwitch(
                                read: { CalendarDayClick.searches(in: context.modules) },
                                write: { try CalendarDayClick.setSearches($0, in: context.modules) }
                            )),
                    ]),
                SettingsSection(
                    "Gallery",
                    [.init("Widgets on the empty query", galleryButton(context))]),
                WeatherSettings.section(context.modules),
            ]
        },
        Self("Media", "music.note") { context in
            LyricsSettings.sections(
                LyricsSettingsEditor(modules: context.modules, changed: context.lyricsChanged))
        },
        Self(
            "Clipboard", "clipboard",
            module: module("clipboard", "Clipboard history", enabled: true, uses: [.accessibility])
        ) { context in
            let hotkey = context.recorder.button(
                for: ClipboardHistory.commandID, named: "Open history")
            var history = context.clipboardHistory.section
            history.rows.insert(.init("Open history", hotkey), at: 0)
            return [
                history, context.ignoredApps.section, context.clipboardHistory.clearSection,
                context.withoutExpansion.section,
            ]
        },
        Self(
            "Windows", "rectangle.split.2x1",
            module: module(
                "windows", "Windows", enabled: true, uses: [.accessibility, .screenRecording]),
            tabs: [
                Tab(title: "Layouts") { context in
                    WindowLayouts.sections(recorder: context.recorder, modules: context.modules)
                },
                Tab(title: "Apps") { [$0.apps.section] },
                Tab(title: "Radial Menu") { $0.radial.sections },
                Tab(title: "Switcher") { context in
                    [
                        SwitcherSettings.section(context.modules)
                    ]
                },
                Tab(title: "Drag & Snap") { context in
                    [
                        SettingsSection(
                            "Gestures",
                            [
                                .init("Hold to move", WindowTrigger.move.button(context.modules)),
                                .init(
                                    "Hold to resize", WindowTrigger.resize.button(context.modules)),
                                .init("Move and resize", gestureTargetPopUp(context.modules)),
                            ], footer: WindowTrigger.footer, accessory: nil)
                    ]
                },
            ]),
        Self(
            "Keyboard", "keyboard",
            module: module("keyboard", "Keyboard", enabled: true, uses: [.accessibility]),
            tabs: [
                Tab(title: "Modifier Keys") { $0.modifierKeys.sections },
                Tab(title: "Input Sources") { $0.inputKeys.sections + [$0.inputDefaults.section] },
                Tab(title: "Enter Guard") { $0.enterGuard.sections },
                Tab(title: "Remaps") { $0.remaps.sections },
            ]),
        Self(
            "Voice", "mic",
            module: module(
                "dictation", "Dictation", enabled: false, uses: [.accessibility, .microphone])
        ) { context in
            [
                context.dictationLanguages.section,
                context.dictationWords.section,
                DictationLiveTextSettings.section(context.modules),
                DictationRecordingSettings.section(context.modules),
                context.speechModels.section,
            ]
        },
        Self("AI", "sparkle", module: module("ai", "AI", enabled: false)),
        Self(
            "Notes", "note.text",
            module: module(
                NotesModule.id, "Notes & calendar", enabled: true,
                uses: [.accessibility, .calendars])
        ) { context in
            [
                NotesSettings.section(context.recorder),
                context.calendars.section,
                MenuBarAgendaSettings.section(context.modules, context.menuBarAgenda),
                MeetingHUDSettings.section(context.modules),
            ]
        },
        Self(
            "Utilities", "bolt",
            module: module(
                "utilities", "Utilities", enabled: true, uses: [.screenRecording, .camera])
        ) { context in context.colourKeys.sections },
        Self("Extensions", "storefront"),
        Self("Shortcuts", "command"),
        Self("Permissions", "lock.shield") { $0.permissionsPage.sections },
        Self("Advanced", "gearshape.2") { _ in developer },
        Self("About", "person.crop.circle") { about($0.updates) },
    ]

    private static var developer: [SettingsSection] {
        #if DEBUG
            [
                SettingsSection(
                    "Developer",
                    [
                        .init(
                            "Keep launcher open when focus leaves",
                            SettingsSwitch(
                                read: { KeepLauncherOpen.isEnabled },
                                write: KeepLauncherOpen.setEnabled))
                    ])
            ]
        #else
            []
        #endif
    }

    let title: String
    let symbol: String
    let module: ModuleDescriptor?
    let tabs: [Tab]

    private init(
        _ title: String, _ symbol: String, module: ModuleDescriptor?, tabs: [Tab]
    ) {
        self.title = title
        self.symbol = symbol
        self.module = module
        self.tabs = tabs
    }

    private init(
        _ title: String, _ symbol: String, module: ModuleDescriptor? = nil,
        sections: @escaping (Context) -> [SettingsSection] = { _ in [] }
    ) {
        self.init(title, symbol, module: module, tabs: [Tab(title: title, sections: sections)])
    }

    static func popUp<Setting: LauncherSetting>(
        _: Setting.Type, _ modules: ModuleManager?
    ) -> SettingsPopUp {
        let popUp = SettingsPopUp {
            let current = Setting.load(from: modules)
            let choices = Setting.allCases.map { choice in
                SettingsPopUp.Choice(title: choice.title, isSelected: choice == current) {
                    try choice.save(to: modules)
                }
            }
            return [SettingsPopUp.Section(title: nil, choices: choices)]
        }
        popUp.isEnabled = modules != nil
        return popUp
    }

    private static func keepOutsideWidgets(_ context: Context) -> SettingsSwitch {
        SettingsSwitch(
            read: { OutsideWidgetsWhileSearching.stays(in: context.modules) },
            write: { stays in
                try OutsideWidgetsWhileSearching.setStays(stays, in: context.modules)
            })
    }

    private static func galleryButton(_ context: Context) -> SettingsButton {
        let button = SettingsButton("Add Widgets…") { context.addWidgets() }
        button.isEnabled = context.modules != nil
        return button
    }

    private static func gestureTargetPopUp(_ modules: ModuleManager?) -> SettingsPopUp {
        let popUp = SettingsPopUp {
            let current = GestureSettings.load(from: modules)
            let choices = GestureSettings.Target.allCases.map { target in
                SettingsPopUp.Choice(title: target.title, isSelected: target == current.target) {
                    var settings = GestureSettings.load(from: modules)
                    settings.target = target
                    settings.save(to: modules)
                }
            }
            return [SettingsPopUp.Section(title: nil, choices: choices)]
        }
        popUp.isEnabled = modules != nil
        return popUp
    }

    private static func module(
        _ id: String, _ name: String, enabled: Bool, uses permissions: Set<Permission> = []
    ) -> ModuleDescriptor {
        ModuleDescriptor(
            id: id, name: name, enabledByDefault: enabled, permissions: permissions,
            hasSettingsPage: true)
    }
}
