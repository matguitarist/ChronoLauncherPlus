import Foundation

/// Maps macOS virtual key codes (`NSEvent.keyCode`) to SDL3 `SDL_GetScancodeName` strings
/// accepted by Egg of Time's `controls.ini`.
public enum SDLScancode {
    public static func sdlName(macKeyCode code: UInt16) -> String? { macToSDLName[code] }

    public static let modifierKeyCodes: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62]

    private static let macToSDLName: [UInt16: String] = [
        0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H", 34: "I",
        38: "J", 40: "K", 37: "L", 46: "M", 45: "N", 31: "O", 35: "P", 12: "Q", 15: "R",
        1: "S", 17: "T", 32: "U", 9: "V", 13: "W", 7: "X", 16: "Y", 6: "Z",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        36: "Return", 53: "Escape", 51: "Backspace", 48: "Tab", 49: "Space",
        27: "-", 24: "=", 33: "[", 30: "]", 42: "\\", 41: ";", 39: "'", 50: "`", 43: ",", 47: ".", 44: "/",
        57: "CapsLock",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12",
        114: "Insert", 115: "Home", 116: "PageUp", 117: "Delete", 119: "End", 121: "PageDown",
        124: "Right", 123: "Left", 125: "Down", 126: "Up",
        59: "Left Ctrl", 56: "Left Shift", 58: "Left Alt", 55: "Left GUI",
        62: "Right Ctrl", 60: "Right Shift", 61: "Right Alt", 54: "Right GUI",
    ]
}
