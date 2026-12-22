# Application Compatibility

Microsoft's policy templates misspelled `DisableAPISampling` as `DisableAPISamping` up to 25H2, 26H2 fixed the typo.

Disables Windows Application Experience telemetry and compatibility components, Microsoft Compatibility Appraiser (including its daily task and `CompatTelRunner.exe`) and the Application Experience tasks. It reduces telemetry, and some attack surface, but removes most automatic compatibility checks, upgrade assessments and some app related backup/recovery features.

`DisableAPISampling`, `DisableApplicationFootprint`, `DisableInstallTracing`, `DisableWin32AppBackup` will only work on 24H2+.

Currently disables all eight tasks in `\Microsoft\Windows\Application Experience\` (not every build has all of them):
```c
"\\Microsoft\\Windows\\Application Experience\\MareBackup",
"\\Microsoft\\Windows\\Application Experience\\Microsoft Compatibility Appraiser",
"\\Microsoft\\Windows\\Application Experience\\Microsoft Compatibility Appraiser Exp",
"\\Microsoft\\Windows\\Application Experience\\PcaPatchDbTask",
"\\Microsoft\\Windows\\Application Experience\\SdbinstMergeDbTask",
"\\Microsoft\\Windows\\Application Experience\\StartupAppTask",
"\\Microsoft\\Windows\\Application Experience\\AitAgent",
"\\Microsoft\\Windows\\Application Experience\\PcaWallpaperAppDetect"
```

The option doesn't set `DisableEngine` (Windows Server 2003 policy) or `SbEnable` (SwitchBack, W7), since no binary on W11 includes the names, neither do the W10 22H2. The only `AppCompat` policy that `kernel32.dll` & `basesrv.dll` still read is `VDMDisallowed`.

## [Windows Policies](https://noverse.dev/policies)

| Policy | Key Path | Value Name |
| --- | --- | --- |
| [Turn off Program Compatibility Assistant](https://noverse.dev/policies?p=AppCompat*AppCompatTurnOffProgramCompatibilityAssistant_2) | `HKLM\Software\Policies\Microsoft\Windows\AppCompat` | `DisablePCA` |
| [Turn off Install Tracing](https://noverse.dev/policies?p=AppDeviceInventory*TurnOffInstallTracing) | `HKLM\Software\Policies\Microsoft\Windows\AppCompat` | `DisableInstallTracing` |
| [Turn off API Sampling](https://noverse.dev/policies?p=AppDeviceInventory*TurnOffAPISampling) | `HKLM\Software\Policies\Microsoft\Windows\AppCompat` | `DisableAPISampling` |
| [Turn off Application Footprint](https://noverse.dev/policies?p=AppDeviceInventory*TurnOffApplicationFootprint) | `HKLM\Software\Policies\Microsoft\Windows\AppCompat` | `DisableApplicationFootprint` |
| [Turn off compatibility scan for backed up applications](https://noverse.dev/policies?p=AppDeviceInventory*TurnOffWin32AppBackup) | `HKLM\Software\Policies\Microsoft\Windows\AppCompat` | `DisableWin32AppBackup` |
| [Detect compatibility issues for applications and drivers](https://noverse.dev/policies?p=pca*DisablePcaUIPolicy) | `HKLM\Software\Policies\Microsoft\Windows\AppCompat` | `DisablePcaUI` |
| [Turn off Program Compatibility Assistant](https://noverse.dev/policies?p=AppCompat*AppCompatTurnOffProgramCompatibilityAssistant_1) | `HKCU\Software\Policies\Microsoft\Windows\AppCompat` | `DisablePCA` |

### DisablePcaUI

`DisablePcaUI = 1` = not configured, `PcaUtilityGetMachineGroupPolicy` (`pcasvc.dll`) returns 1 when the value is missing, and 1 is the policys enabled state, "the PCA is configured to detect failures". `DisablePCA = 1` disables the assistant off anyway, and the ADMX says this policy then has no effect.

```c
// PcaUtilityGetMachineGroupPolicy (23H2)

ValueW = RegGetValueW(
           HKEY_LOCAL_MACHINE,
           L"Software\\Policies\\Microsoft\\Windows\\AppCompat",
           L"DisablePcaUI",
           0x18u,
           0LL,
           &v4,
           &v5);
v2 = (unsigned int)v4;
if ( ValueW ) // value missing
  return 1;
return v2;
```

### DisableAPISampling

`APISamplingInternalInitialize` (`apisampling.dll`) reads `DisableAPISampling` first and only falls back to the typo `DisableAPISamping` if that read fails (e.g. value missing). 

Builds older than 26100.8737 (June 2026) only read `DisableAPISamping`:

```c
// APISamplingInternalInitialize (26100.10068)

  if ( (!RegGetValueW(
           HKEY_LOCAL_MACHINE,
           L"SOFTWARE\\Policies\\Microsoft\\Windows\\AppCompat",
           L"DisableAPISampling", // read first
           0x20000010u,
           0LL,
           &v4,
           &v5)
     || !Windows::Compat::Shared::RegistryKeyWrapper<-2147483646>::ReadDword(&v4)) // only called if read above fails
    && v4 == 1 )
  {
    return 2147943660LL; // 0x800704EC, ERROR_ACCESS_DISABLED_BY_POLICY
  }

// Windows::Compat::Shared::RegistryKeyWrapper<-2147483646>::ReadDword (26100.10068)

  result = RegGetValueW(
             HKEY_LOCAL_MACHINE,
             L"SOFTWARE\\Policies\\Microsoft\\Windows\\AppCompat",
             L"DisableAPISamping", // typo
             0x20000010u,
             0LL,
             a1,
             &v3);
```

```c
// APISamplingInternalInitialize (26100.8521)

  ValueW = RegGetValueW(
             HKEY_LOCAL_MACHINE,
             L"SOFTWARE\\Policies\\Microsoft\\Windows\\AppCompat",
             L"DisableAPISamping", // only name this build reads
             0x20000010u,
             0LL,
             &v6,
             &v7);

// -

  else
  {
    v1 = v6;
  }
  if ( v1 == 1 )
  {
    return 2147943660LL;
  }
```
