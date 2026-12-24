import AppKit
import Carbon

// Carbon hotkeys work while a game has the keyboard, and need no Accessibility permission.

var hotkeyActions: [UInt32: () -> Void] = [:]

func registerHotkeys(_ o: Overlay) {
    let map: [(UInt32, Int, () -> Void)] = [
        (1, kVK_ANSI_Z, { o.gotIt() }),
        (2, kVK_ANSI_X, { o.missed() }),
        (3, kVK_ANSI_C, { o.advance() }),
        (4, kVK_ANSI_P, { o.togglePause() }),
    ]
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
        var hk = EventHotKeyID()
        GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                          nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
        DispatchQueue.main.async { hotkeyActions[hk.id]?() }
        return noErr
    }, 1, &spec, nil, nil)
    for (id, key, action) in map {
        hotkeyActions[id] = action
        var ref: EventHotKeyRef?
        RegisterEventHotKey(UInt32(key), UInt32(optionKey), EventHotKeyID(signature: OSType(0x464C5348), id: id),
                            GetApplicationEventTarget(), 0, &ref)
    }
}
