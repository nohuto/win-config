# Pointer Style

Windows has four main pointer styles in `Settings > Accessibility > Mouse pointer and touch`: `White`, `Black`, `Inverted` and `Custom color`. Settings stores the style in `CursorType` (`0` White, `1` Black, `2` Inverted, `6` Custom color) and copies the matching system scheme (`Windows Aero`, `Windows Black`, `Windows Inverted` in `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Control Panel\Cursors\Schemes`) to `HKCU\Control Panel\Cursors`, then reloads the cursors with `SPI_SETCURSORS`. 

Custom colors store the color in `CursorColor` as a Win32 [`COLORREF`](https://learn.microsoft.com/en-us/windows/win32/gdi/colorref) (`0x00bbggrr`, missing = `0xFFBF`) and point to per user cursor files under `%LOCALAPPDATA%\Microsoft\Windows\Cursors\*_eoa.cur`.

### Installing Custom Cursors

If you want a full custom cursor pack instead of Windows built in white, black, inverted, or recolored accessibility cursors, you can install one from different sources such as [vsthemes.org](https://vsthemes.org/en/cursors/).

Note that `Clear Installed Custom Cursors` can remove entire folders under `%SystemRoot%\Cursors`, which includes manually installed packs/other files in those folders.

1. Download and extract the pack
2. Copy the pack files into `%SystemRoot%\Cursors\<Pack Name>` if you want to keep them in the standard system cursor location
3. Open `main.cpl`, go to the `Pointers` tab, select a cursor role, click `Browse`, and pick the downloaded `.cur` or `.ani` file

#### Pointer Previews

| Name | Preview |
| --- | --- |
| Windows | ![](https://github.com/nohuto/win-config/blob/main/visibility/images/cursors/defaults.png?raw=true) |
| [Simplify Dot 2](https://vsthemes.org/en/cursors/static/47356-simplify-dot-2.html) | ![](https://github.com/nohuto/win-config/blob/main/visibility/images/cursors/simplify-dot-2.png?raw=true) |
| [Simplify Crosshair](https://vsthemes.org/en/cursors/static/67932-simplify-crosshair.html) | ![](https://github.com/nohuto/win-config/blob/main/visibility/images/cursors/simplify-crosshair.png?raw=true) |
| [Simplify Circle](https://vsthemes.org/en/cursors/colored/51619-simplify-circle-windows-cursors.html) | ![](https://github.com/nohuto/win-config/blob/main/visibility/images/cursors/simplify-circle.png?raw=true) |
| [Simplify Cross](https://vsthemes.org/en/cursors/static/45967-simplify-cross.html) | ![](https://github.com/nohuto/win-config/blob/main/visibility/images/cursors/simplify-cross.png?raw=true) |

### Pointer Style Captures

```c
// Main style
// Size 1: 0 = White, 1 = Black, 2 = Inverted
// Larger sizes: 3 = White, 4 = Black, 5 = Inverted (generated cursors)
// 6 = Custom color
HKCU\Software\Microsoft\Accessibility\CursorType	Type: REG_DWORD

// Custom color only (COLORREF format: 0x00bbggrr)
HKCU\Software\Microsoft\Accessibility\CursorColor	Type: REG_DWORD

// Standard styles use the built in system cursor sets
HKCU\Control Panel\Cursors\(Default)		Type: REG_SZ
HKCU\Control Panel\Cursors\Arrow		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\Help		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\AppStarting	Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\Wait		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\Crosshair	Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\IBeam		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\NWPen		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\No		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\SizeNS		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\SizeWE		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\SizeNWSE	Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\SizeNESW	Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\SizeAll		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\UpArrow	Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\Hand		Type: REG_EXPAND_SZ
HKCU\Control Panel\Cursors\Scheme Source	Type: REG_DWORD

// Custom colored styles use generated per user cursor files
HKCU\Control Panel\Cursors\Arrow // %LOCALAPPDATA%\Microsoft\Windows\Cursors\arrow_eoa.cur
HKCU\Control Panel\Cursors\AppStarting // %LOCALAPPDATA%\Microsoft\Windows\Cursors\busy_eoa.cur
HKCU\Control Panel\Cursors\Crosshair // %LOCALAPPDATA%\Microsoft\Windows\Cursors\cross_eoa.cur
HKCU\Control Panel\Cursors\Hand // %LOCALAPPDATA%\Microsoft\Windows\Cursors\link_eoa.cur
HKCU\Control Panel\Cursors\Help // %LOCALAPPDATA%\Microsoft\Windows\Cursors\helpsel_eoa.cur
HKCU\Control Panel\Cursors\IBeam // %LOCALAPPDATA%\Microsoft\Windows\Cursors\ibeam_eoa.cur
HKCU\Control Panel\Cursors\No // %LOCALAPPDATA%\Microsoft\Windows\Cursors\unavail_eoa.cur
HKCU\Control Panel\Cursors\NWPen // %LOCALAPPDATA%\Microsoft\Windows\Cursors\pen_eoa.cur
HKCU\Control Panel\Cursors\Person // %LOCALAPPDATA%\Microsoft\Windows\Cursors\person_eoa.cur
HKCU\Control Panel\Cursors\Pin // %LOCALAPPDATA%\Microsoft\Windows\Cursors\pin_eoa.cur
HKCU\Control Panel\Cursors\SizeAll // %LOCALAPPDATA%\Microsoft\Windows\Cursors\move_eoa.cur
HKCU\Control Panel\Cursors\SizeNESW // %LOCALAPPDATA%\Microsoft\Windows\Cursors\nesw_eoa.cur
HKCU\Control Panel\Cursors\SizeNS // %LOCALAPPDATA%\Microsoft\Windows\Cursors\ns_eoa.cur
HKCU\Control Panel\Cursors\SizeNWSE // %LOCALAPPDATA%\Microsoft\Windows\Cursors\nwse_eoa.cur
HKCU\Control Panel\Cursors\SizeWE // %LOCALAPPDATA%\Microsoft\Windows\Cursors\ew_eoa.cur
HKCU\Control Panel\Cursors\UpArrow // %LOCALAPPDATA%\Microsoft\Windows\Cursors\up_eoa.cur
HKCU\Control Panel\Cursors\Wait // %LOCALAPPDATA%\Microsoft\Windows\Cursors\wait_eoa.cur
HKCU\Control Panel\Cursors\CursorBaseSize	Type: REG_DWORD

// Used custom color DWORDs (these are the predefined ones from SystemSettings)
HKCU\Software\Microsoft\Accessibility\CursorColor = 16711871	// Purple (0x00FF00BF)
HKCU\Software\Microsoft\Accessibility\CursorColor = 65471		// Lime (0x0000FFBF)
HKCU\Software\Microsoft\Accessibility\CursorColor = 64250		// Yellow (0x0000FAFA)
HKCU\Software\Microsoft\Accessibility\CursorColor = 49151		// Gold (0x0000BFFF)
HKCU\Software\Microsoft\Accessibility\CursorColor = 12517631	// Pink (0x00BF00FF)
HKCU\Software\Microsoft\Accessibility\CursorColor = 16760576	// Turquoise (0x00FFBF00)
HKCU\Software\Microsoft\Accessibility\CursorColor = 12582656	// Green (0x00BFFF00)
```

When applying these manually via the registry the cursor can be refreshed using [SPI_SETCURSORS](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfoa), this only works for dark+light+inverted+custom, the color ones build `*_eoa.cur` files as said above which the function doesn't do (which is also kind of why the dropdown doesn't include colored cursors).

