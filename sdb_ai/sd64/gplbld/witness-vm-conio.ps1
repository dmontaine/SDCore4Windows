# witness-vm-conio.ps1 - read another process's console, or type into it.  Run only by witness-vm-uilib.ps1's Invoke-ConIo, as a
# hidden child, because a process can be attached to one console at a time: this one frees its own and attaches to the target's.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File witness-vm-conio.ps1 -TargetPid <pid> -Mode read|type
#
#   read   prints the console's text from the top of its buffer to the cursor's line, one line per row, trailing blanks cut.
#   type   reads the text to type from STDIN (never the command line) and writes it into the console's input as key presses,
#          a key-down and a key-up per character; a carriage return is the Enter key.  Prints how many keys were written.
# Exit 0 done, 1 the console API refused (its error printed on stderr), 2 a refused argument.
#
# START-HISTORY:
# 05 Dec 26  New, with witness-vm-uilib.ps1 (finish-install.ps1's prompts on a clone; RELEASE_1.1 433).
# 05 Dec 26  Opus re-review N-b: every character is checked before the first is typed.
# END-HISTORY

param([int]$TargetPid = 0, [ValidateSet('read', 'type')][string]$Mode = 'read')
if ($TargetPid -le 0) { [Console]::Error.WriteLine('conio: -TargetPid is required'); exit 2 }
$text = ''
if ($Mode -eq 'type') {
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
    else { [Console]::Out.Write('typed ' + [SdCon.Io]::Type($text) + ' key(s)') }
    exit 0
} catch {
    [Console]::Error.WriteLine('conio: ' + $_.Exception.Message)
    exit 1
}
