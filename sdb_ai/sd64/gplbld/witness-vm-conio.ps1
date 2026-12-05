# witness-vm-conio.ps1 - read another process's console, or type into it.  Run only by witness-vm-uilib.ps1's Invoke-ConIo, as a
# hidden child, because a process can be attached to one console at a time: this one frees its own and attaches to the target's.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File witness-vm-conio.ps1 -TargetPid <pid> -Mode read|type|keys|screen
#
#   read   prints the console's text from the top of its buffer to the cursor's line, one line per row, trailing blanks cut.
#   type   reads the text to type from STDIN (never the command line) and writes it into the console's input as key presses,
#          a key-down and a key-up per character; a carriage return is the Enter key.  Prints how many keys were written.
#   keys   as type, but {NAME} is a named key: {F1}..{F12}, {ESC}, {ENTER}, {TAB}, {BS}, {DEL}, {INS}, {HOME}, {END}, {PGUP},
#          {PGDN}, {UP}, {DOWN}, {LEFT}, {RIGHT}, each optionally prefixed CTRL-, SHIFT- or ALT- (one or more: {CTRL-SHIFT-F7}),
#          and {{ is a literal {.  The whole text is parsed before the first key is written; an unknown name types nothing.
#          Prints the keys written, by name.
#   screen prints the console's VISIBLE WINDOW (its rows top to bottom, whatever the cursor), with a first line
#          "WINDOW <cols>x<rows> at <left>,<top> cursor <x>,<y>"; one line per row, trailing blanks cut.  A full-screen page
#          paints rows below the cursor, so read cannot see it.
# Exit 0 done, 1 the console API refused (its error printed on stderr), 2 a refused argument.
#
# START-HISTORY:
# 05 Dec 26  New, with witness-vm-uilib.ps1 (finish-install.ps1's prompts on a clone; RELEASE_1.1 433).
# 05 Dec 26  Opus re-review N-b: every character is checked before the first is typed.
# 05 Dec 26  keys and screen (RELEASE_1.1 424, 456: the debugger's F7 and the master files page, driven at SD's own window).
# END-HISTORY

param([int]$TargetPid = 0, [ValidateSet('read', 'type', 'keys', 'screen')][string]$Mode = 'read')
if ($TargetPid -le 0) { [Console]::Error.WriteLine('conio: -TargetPid is required'); exit 2 }
$text = ''
if ($Mode -eq 'type' -or $Mode -eq 'keys') {
    # stdin is read as UTF-8 bytes; a byte-order mark is dropped, never typed (5 Dec 26: it arrived as 3 extra keys)
    $ms = New-Object IO.MemoryStream
    [Console]::OpenStandardInput().CopyTo($ms)
    $text = (New-Object Text.UTF8Encoding($false)).GetString($ms.ToArray()).TrimStart([char]0xFEFF)
}

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
namespace SdCon {
    public static class Io {
        [DllImport("kernel32.dll", SetLastError = true)] static extern bool FreeConsole();
        [DllImport("kernel32.dll", SetLastError = true)] static extern bool AttachConsole(uint pid);
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern IntPtr CreateFileW(string name, uint access, uint share, IntPtr sa, uint disp, uint flags, IntPtr tmpl);
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
        [StructLayout(LayoutKind.Sequential)] struct COORD { public short X; public short Y; }
        [StructLayout(LayoutKind.Sequential)] struct SMALL_RECT { public short L; public short T; public short R; public short B; }
        [StructLayout(LayoutKind.Sequential)] struct CSBI { public COORD Size; public COORD Cursor; public ushort Attr; public SMALL_RECT Win; public COORD Max; }
        [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetConsoleScreenBufferInfo(IntPtr h, out CSBI i);
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern bool ReadConsoleOutputCharacterW(IntPtr h, StringBuilder buf, uint len, COORD at, out uint read);
        [StructLayout(LayoutKind.Explicit, CharSet = CharSet.Unicode)]
        struct KEY_INPUT {
            [FieldOffset(0)] public ushort EventType;
            [FieldOffset(4)] public int bKeyDown;
            [FieldOffset(8)] public ushort wRepeatCount;
            [FieldOffset(10)] public ushort wVirtualKeyCode;
            [FieldOffset(12)] public ushort wVirtualScanCode;
            [FieldOffset(14)] public char UnicodeChar;
            [FieldOffset(16)] public uint dwControlKeyState;
        }
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern bool WriteConsoleInputW(IntPtr h, KEY_INPUT[] recs, uint n, out uint written);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern short VkKeyScanW(char c);
        [DllImport("user32.dll")] static extern uint MapVirtualKeyW(uint code, uint type);
        static KEY_INPUT Key(bool down, ushort vk, char c, uint state) {
            KEY_INPUT k = new KEY_INPUT();
            k.EventType = 1; k.bKeyDown = down ? 1 : 0; k.wRepeatCount = 1; k.wVirtualKeyCode = vk;
            k.wVirtualScanCode = (ushort)MapVirtualKeyW(vk, 0); k.UnicodeChar = c; k.dwControlKeyState = state;
            return k;
        }

        static IntPtr Open(string name) {
            IntPtr h = CreateFileW(name, 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
            if (h == new IntPtr(-1)) throw new Exception("CreateFile " + name + " error " + Marshal.GetLastWin32Error());
            return h;
        }
        public static void Attach(uint pid) {
            FreeConsole();
            if (!AttachConsole(pid)) throw new Exception("AttachConsole(" + pid + ") error " + Marshal.GetLastWin32Error());
        }
        public static string Read() {
            IntPtr h = Open("CONOUT$");
            try {
                CSBI i;
                if (!GetConsoleScreenBufferInfo(h, out i)) throw new Exception("GetConsoleScreenBufferInfo error " + Marshal.GetLastWin32Error());
                StringBuilder all = new StringBuilder();
                for (short y = 0; y <= i.Cursor.Y; y++) {
                    StringBuilder row = new StringBuilder(i.Size.X + 1);
                    uint got;
                    COORD at; at.X = 0; at.Y = y;
                    if (!ReadConsoleOutputCharacterW(h, row, (uint)i.Size.X, at, out got)) throw new Exception("ReadConsoleOutputCharacter error " + Marshal.GetLastWin32Error());
                    all.Append(row.ToString(0, (int)Math.Min(got, (uint)row.Length)).TrimEnd()).Append('\n');
                }
                return all.ToString();
            } finally { CloseHandle(h); }
        }
        // 5 Dec 26 - screen: the visible window, every row, whatever the cursor (a full-screen page paints below it)
        public static string Screen() {
            IntPtr h = Open("CONOUT$");
            try {
                CSBI i;
                if (!GetConsoleScreenBufferInfo(h, out i)) throw new Exception("GetConsoleScreenBufferInfo error " + Marshal.GetLastWin32Error());
                int cols = i.Win.R - i.Win.L + 1, rows = i.Win.B - i.Win.T + 1;
                StringBuilder all = new StringBuilder();
                all.Append("WINDOW " + cols + "x" + rows + " at " + i.Win.L + "," + i.Win.T + " cursor " + i.Cursor.X + "," + i.Cursor.Y + "\n");
                for (short y = i.Win.T; y <= i.Win.B; y++) {
                    StringBuilder row = new StringBuilder(cols + 1);
                    uint got;
                    COORD at; at.X = i.Win.L; at.Y = y;
                    if (!ReadConsoleOutputCharacterW(h, row, (uint)cols, at, out got)) throw new Exception("ReadConsoleOutputCharacter error " + Marshal.GetLastWin32Error());
                    all.Append(row.ToString(0, (int)Math.Min(got, (uint)row.Length)).TrimEnd()).Append('\n');
                }
                return all.ToString();
            } finally { CloseHandle(h); }
        }

        // 5 Dec 26 - keys: {NAME} tokens.  Each entry: the VK, the character it carries (0 for none), the control state, its name.
        static readonly System.Collections.Generic.Dictionary<string, ushort> Named = new System.Collections.Generic.Dictionary<string, ushort> {
            {"F1",0x70},{"F2",0x71},{"F3",0x72},{"F4",0x73},{"F5",0x74},{"F6",0x75},{"F7",0x76},{"F8",0x77},{"F9",0x78},{"F10",0x79},
            {"F11",0x7A},{"F12",0x7B},{"ESC",0x1B},{"ENTER",0x0D},{"TAB",0x09},{"BS",0x08},{"DEL",0x2E},{"INS",0x2D},{"HOME",0x24},
            {"END",0x23},{"PGUP",0x21},{"PGDN",0x22},{"UP",0x26},{"DOWN",0x28},{"LEFT",0x25},{"RIGHT",0x27}};
        // the keys a real keyboard marks ENHANCED_KEY (the grey block and the arrows)
        static readonly ushort[] Enhanced = { 0x2E, 0x2D, 0x24, 0x23, 0x21, 0x22, 0x26, 0x28, 0x25, 0x27 };
        struct Press { public ushort Vk; public char C; public uint State; public string Name; }
        static System.Collections.Generic.List<Press> Parse(string text) {
            System.Collections.Generic.List<Press> all = new System.Collections.Generic.List<Press>();
            int p = 0;
            while (p < text.Length) {
                char c = text[p];
                if (c == '{' && p + 1 < text.Length && text[p + 1] == '{') { all.Add(Plain('{')); p += 2; continue; }
                if (c != '{') { all.Add(Plain(c == '\n' ? '\r' : c)); p++; continue; }
                int e = text.IndexOf('}', p);
                if (e < 0) throw new Exception("a { at " + p + " has no }; nothing typed");
                string raw = text.Substring(p + 1, e - p - 1);
                string tok = raw.ToUpperInvariant();
                p = e + 1;
                uint state = 0;
                while (true) {
                    if (tok.StartsWith("CTRL-")) { state |= 0x0008; tok = tok.Substring(5); }
                    else if (tok.StartsWith("SHIFT-")) { state |= 0x0010; tok = tok.Substring(6); }
                    else if (tok.StartsWith("ALT-")) { state |= 0x0002; tok = tok.Substring(4); }
                    else break;
                }
                Press k = new Press();
                ushort vk;
                if (Named.TryGetValue(tok, out vk)) {
                    k.Vk = vk;
                    k.C = (vk == 0x1B) ? (char)0x1B : (vk == 0x0D) ? '\r' : (vk == 0x09) ? '\t' : (vk == 0x08) ? '\b' : '\0';
                } else if (tok.Length == 1 && tok[0] >= 'A' && tok[0] <= 'Z' && (state & 0x0008) != 0) {
                    k.Vk = (ushort)tok[0];
                    k.C = (char)(tok[0] - 0x40);          // Ctrl-letter carries the control code, as a keyboard sends it
                } else throw new Exception("unknown key {" + tok + "}; nothing typed");
                if (Array.IndexOf(Enhanced, k.Vk) >= 0) state |= 0x0100;
                k.State = state;
                k.Name = "{" + raw + "}";
                all.Add(k);
            }
            return all;
        }
        static Press Plain(char c) {
            Press k = new Press();
            k.C = c; k.Name = (c == '\r') ? "{ENTER}" : c.ToString();
            if (c == '\r') { k.Vk = 0x0D; return k; }
            short s = VkKeyScanW(c);
            if (s == -1) throw new Exception("no key on this keyboard layout for character code " + (int)c + "; nothing typed");
            k.Vk = (ushort)(s & 0xFF);
            if ((s & 0x100) != 0) k.State |= 0x0010;
            if ((s & 0x200) != 0) k.State |= 0x0008;
            if ((s & 0x400) != 0) k.State |= 0x0002;
            return k;
        }
        public static string Keys(string text) {
            System.Collections.Generic.List<Press> all = Parse(text);       // the whole text first: a bad token types nothing
            if (all.Count == 0) throw new Exception("no keys to type");
            IntPtr h = Open("CONIN$");
            try {
                StringBuilder names = new StringBuilder();
                foreach (Press k in all) {
                    System.Collections.Generic.List<KEY_INPUT> r = new System.Collections.Generic.List<KEY_INPUT>();
                    uint held = k.State & 0x001A;
                    // modifiers down in a keyboard's order, the key down and up, the modifiers up
                    if ((held & 0x0008) != 0) r.Add(Key(true, 0x11, '\0', 0x0008));
                    if ((held & 0x0002) != 0) r.Add(Key(true, 0x12, '\0', held & 0x000A));
                    if ((held & 0x0010) != 0) r.Add(Key(true, 0x10, '\0', held));
                    r.Add(Key(true, k.Vk, k.C, k.State));
                    r.Add(Key(false, k.Vk, k.C, k.State));
                    if ((held & 0x0010) != 0) r.Add(Key(false, 0x10, '\0', held & 0x000A));
                    if ((held & 0x0002) != 0) r.Add(Key(false, 0x12, '\0', held & 0x0008));
                    if ((held & 0x0008) != 0) r.Add(Key(false, 0x11, '\0', 0));
                    uint w;
                    if (!WriteConsoleInputW(h, r.ToArray(), (uint)r.Count, out w) || w != (uint)r.Count) throw new Exception("WriteConsoleInput error " + Marshal.GetLastWin32Error() + " after " + names.ToString());
                    names.Append(k.Name);
                    System.Threading.Thread.Sleep(15);
                }
                return all.Count + " key(s): " + names.ToString();
            } finally { CloseHandle(h); }
        }

        public static int Type(string text) {
            // Opus re-review N-b: every character is checked before the first is typed, so a refusal never leaves half an answer typed
            foreach (char k in text) {
                if (k != '\r' && k != '\n' && VkKeyScanW(k) == -1) throw new Exception("no key on this keyboard layout for character code " + (int)k + "; nothing typed");
            }
            IntPtr h = Open("CONIN$");
            try {
                int n = 0;
                foreach (char c0 in text) {
                    char c = c0;
                    ushort vk; uint state = 0;
                    if (c == '\r' || c == '\n') { c = '\r'; vk = 0x0D; }
                    else {
                        short s = VkKeyScanW(c);
                        // Opus review N5: a character this keyboard layout has no key for is refused, never typed as VK 0xFF
                        if (s == -1) throw new Exception("no key on this keyboard layout for character code " + (int)c);
                        vk = (ushort)(s & 0xFF);
                        if ((s & 0x100) != 0) state |= 0x0010;
                        if ((s & 0x200) != 0) state |= 0x0008;
                        if ((s & 0x400) != 0) state |= 0x0002;
                    }
                    // As a keyboard sends it: SHIFT down, the key down and up, SHIFT up.  Measured 5 Dec 26 in Read-Host
                    // -AsSecureString: 12 typed, 12 received, codes identical
                    System.Collections.Generic.List<KEY_INPUT> r = new System.Collections.Generic.List<KEY_INPUT>();
                    if ((state & 0x0010) != 0) r.Add(Key(true, 0x10, '\0', 0x0010));
                    r.Add(Key(true, vk, c, state));
                    r.Add(Key(false, vk, c, state));
                    if ((state & 0x0010) != 0) r.Add(Key(false, 0x10, '\0', 0));
                    uint w;
                    if (!WriteConsoleInputW(h, r.ToArray(), (uint)r.Count, out w) || w != (uint)r.Count) throw new Exception("WriteConsoleInput error " + Marshal.GetLastWin32Error());
                    n++;
                    System.Threading.Thread.Sleep(15);
                }
                return n;
            } finally { CloseHandle(h); }
        }
    }
}
'@

try {
    # stdout and stderr are pipes to the caller: touched before the attach, so .NET has taken those handles and not the console's
    [Console]::Out.Write(''); [Console]::Out.Flush(); [Console]::Error.Flush()
    [SdCon.Io]::Attach([uint32]$TargetPid)
    if ($Mode -eq 'read') { [Console]::Out.Write([SdCon.Io]::Read()) }
    elseif ($Mode -eq 'screen') { [Console]::Out.Write([SdCon.Io]::Screen()) }
    elseif ($Mode -eq 'keys') { [Console]::Out.Write('typed ' + [SdCon.Io]::Keys($text)) }
    else { [Console]::Out.Write('typed ' + [SdCon.Io]::Type($text) + ' key(s)') }
    exit 0
} catch {
    [Console]::Error.WriteLine('conio: ' + $_.Exception.Message)
    exit 1
}
