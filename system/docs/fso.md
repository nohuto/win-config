# FSO

FSO (fullscreen optimizations) let a game that asks for exclusive fullscreen run in a borderless flip model window instead, runtimes call it "maximized windowed" mode.

## Registry Values

`GameConfigStore` values below control it for DX9 apps (`d3d9.dll`) & for DXGI games that have a `GameConfigStore` entry (`dxgi.dll`). Per app checkbox works independently, see '[Compatibility Flags](#compatibility-flags)'.

Note that these values can't turn FSO off for every DXGI game, e.g. a game whose entry has flag `0x2` still uses it (use the compatibility checkbox for such a game if you want to disable it). The flags are in `HKCU\System\GameConfigStore\Children\<id>\Flags`.

```c
"HKCU\\System\\GameConfigStore";
    "GameDVR_FSEBehavior" = 0; // REG_DWORD, range 0-3, 2 = disables DX9 FSO with next two values
    "GameDVR_FSEBehaviorMode" = 2; // REG_DWORD, range 0-2, 0 = FSEBehaviorMode_Disabled, 1 = FSEBehaviorMode_AllowAlwaysEmulate
    "GameDVR_HonorUserFSEBehaviorMode" = 0; // REG_DWORD, range 0-1, 1 = DX9 follows GameDVR_FSEBehavior
    "GameDVR_DXGIHonorFSEWindowsCompatible" = 0; // REG_DWORD, range 0-1, 1 = DXGI uses entry's flag 0x2 instead of 0x200
    "GameDVR_EFSEFeatureFlags" = 0; // REG_DWORD, unused 
```

### ResourcePolicyServer

`ResourcePolicyServer.dll` has the global `GameConfigStore` values and passes them to the runtimes through `GetGlobalProperty`:

```c
// ExecutionModel::Data::GlobalPropertyInfo (ResourcePolicyServer.dll, 23H2)

0:000> dpu ResourcePolicyServer!ExecutionModel::Data::GlobalPropertyInfo L0n27
00000001`80023060  00000001`8001cce8 "GameDVR_Enabled" // name
00000001`80023068  00000000`00000004 // type (low dword = 4), min (high dword = 0)
00000001`80023070  00000000`00000001 // max (low dword = 1), default (high dword = 0)
00000001`80023078  00000001`8001cd08 "GameDVR_FSEBehavior"
00000001`80023080  00000000`00000004
00000001`80023088  00000000`00000003
00000001`80023090  00000001`8001cd30 "GameDVR_FSEBehaviorMode"
00000001`80023098  00000000`00000004
00000001`800230a0  00000000`00000002
00000001`800230a8  00000001`8001cd60 "Win32_AutoGameModeDefaultProfile"
00000001`800230b0  00000000`00000003
00000001`800230b8  00000000`00000000
00000001`800230c0  00000001`8001cda8 "Win32_GameModeRelatedProcesses"
00000001`800230c8  00000000`00000003
00000001`800230d0  00000000`00000000
00000001`800230d8  00000001`8001cdf0 "Win32_GameModeUserRelatedProcesses"
00000001`800230e0  00000000`00000007
00000001`800230e8  00000000`00000000
00000001`800230f0  00000001`8001ce40 "GameDVR_HonorUserFSEBehaviorMode"
00000001`800230f8  00000000`00000004
00000001`80023100  00000000`00000001
00000001`80023108  00000001`8001ce90 "GameDVR_DXGIHonorFSEWindowsCompatible"
00000001`80023110  00000000`00000004
00000001`80023118  00000000`00000001
00000001`80023120  00000001`8001cee0 "GameDVR_EFSEFeatureFlags"
00000001`80023128  00000000`00000004
00000001`80023130  00000000`ffffffff
```

### Compatibility Flags

Set via `Properties > Compatibility > Disable fullscreen optimizations` (machine in `Change settings for all users`):

```c
// User
HKCU\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers\<exe path> = "~ DISABLEDXMAXIMIZEDWINDOWEDMODE"

// Machine
HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers\<exe path> = "~ DISABLEDXMAXIMIZEDWINDOWEDMODE"
```
