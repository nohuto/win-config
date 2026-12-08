# HAGS

[HAGS](https://devblogs.microsoft.com/directx/hardware-accelerated-gpu-scheduling/) (*Hardware-accelerated GPU scheduling*) changes who handles high frequency GPU scheduling work, classic WDDM uses a high priority CPU scheduler thread, HAGS offloads much of that scheduling/context switch work to a GPU scheduling processor.

![](https://github.com/nohuto/win-config/blob/main/system/images/HwQueue.png?raw=true)

`HwSchOverrideBlockList` is only read on W10, W11 has no reader.

```c
"HKLM\\SYSTEM\\CurrentControlSet\\Control\\GraphicsDrivers";
    @values system/dxg-kernel-values HwSchMode HwSchOverrideBlockList HwSchTreatExperimentalAsStable

"HKLM\\SYSTEM\\CurrentControlSet\\Control\\GraphicsDrivers\\Scheduler";
    @values system/dxg-kernel-values HwSchThreadOffloadMode
    @values system/dxg-kernel-values HwQueuedRenderPacketGroupLimit HwQueuedRenderPacketGroupLimitPerNode HwQueuePacketCap
```

Query current states with the public symbols (same offsets on 23H2 & 25H2):

```c
0: kd> dd dxgkrnl!DpGlobals+0x38 L1
fffff806`7b04be78  00000000 // HwSchMode

0: kd> db dxgkrnl!DpGlobals+0x3c L2
fffff806`7b04be7c  01 00 // HwSchOverrideBlockList, HwSchTreatExperimentalAsStable

```

```c
// DpiInitializeGlobalState (23H2)

QueryTable.Name = L"HwSchMode";
QueryTable.EntryContext = &v24;
v26 = 1; // HwSchOverrideBlockList default
v25 = 0; // HwSchTreatExperimentalAsStable default
*(_QWORD *)&v42 = L"HwSchOverrideBlockList";
*((_QWORD *)&v42 + 1) = &v26;
v47 = L"HwSchTreatExperimentalAsStable";
v48 = (unsigned int *)&v25;
v6 = RtlQueryRegistryValuesEx(2u, L"GraphicsDrivers", &QueryTable, 0LL, 0LL);
if ( v6 >= 0 && v24 < 3 ) // HwSchMode range 0-2
{
  dword_1C01404B8 = v24;
  goto LABEL_19;
}
dword_1C01404B8 = 0; // default if missing/query failed/value >= 3
if ( v6 >= 0 )
{
LABEL_19:
  byte_1C01404BC = 0; // HwSchOverrideBlockList, no reader on Windows 11
  byte_1C01404BD = v25 != 0; // HwSchTreatExperimentalAsStable
  if ( !v26 ) // HwSchOverrideBlockList == 0
  {
    goto LABEL_21;
  }
}
byte_1C01404BC = 1; // query failed/HwSchOverrideBlockList nonzero (default)
```

`DXGK_FEATURE_SUPPORT_*` values are returned by the driver, these registry values are basically kind of "overrides" how dxgkrnl handles that support state.

| Value | Data | Meaning |
| --- | --- | --- |
| `HwSchMode` | `0` | W11 = same as `2` (stable & always on support), W10 = off |
| `HwSchMode` | `1` | Disable stable/experimental support (`DXGK_FEATURE_SUPPORT_ALWAYS_ON` would still turn it on) |
| `HwSchMode` | `2` | Enables stable & always on support |
| `HwSchTreatExperimentalAsStable` | `0` | Experimental stays experimental |
| `HwSchTreatExperimentalAsStable` | nonzero | Experimental = stable (used when driver returns `DXGK_FEATURE_SUPPORT_EXPERIMENTAL`, then it would be `DXGK_FEATURE_SUPPORT_STABLE`) |

## DXGK_FEATURE_SUPPORT

```c
// DXGK_FEATURE_SUPPORT constants

// When a driver doesn't support a feature, it doesn't call into QueryFeatureSupport with that feature ID.
// This value is provided for implementation convenience of enumerating possible driver support states
// for a particular feature.
#define DXGK_FEATURE_SUPPORT_ALWAYS_OFF ((UINT)0)

// Driver support for a feature is in the experimental state
#define DXGK_FEATURE_SUPPORT_EXPERIMENTAL ((UINT)1)

// Driver support for a feature is in the stable state
#define DXGK_FEATURE_SUPPORT_STABLE ((UINT)2)

// Driver support for a feature is in the always on state,
// and it doesn't operate without this feature enabled.
#define DXGK_FEATURE_SUPPORT_ALWAYS_ON ((UINT)3)
```

## DXGK_FEATURE_ID

There're more than that, but I only included these as [`DpQueryFeatureSupport`](https://github.com/nohuto/pseudocode/blob/main/11-23H2/dxgkrnl.sys/DpQueryFeatureSupport.c) applies the same `HwSchMode`/`HwSchTreatExperimentalAsStable` policy to them.

- [`HWFLIPQUEUE` | drivers/display/hardware-flip-queue](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/hardware-flip-queue)
- [`USER_MODE_SUBMISSION` | drivers/display/user-mode-work-submission](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/user-mode-work-submission)

```cpp
// For each feature in this enumeration, if the driver supports it,
// it must invoke the OS QueryFeatureSupport callback
// to report the level of support (experimental, stable, always on),
// and only enable the feature if the OS returned Enabled=TRUE.
// Drivers that don't support the feature don't have to call the OS to query its status.
//
typedef enum _DXGK_FEATURE_ID
{
    DXGK_FEATURE_HWSCH                          = DXGK_DEFINE_FEATURE_ID(DXGK_FEATURE_CATEGORY_DRIVER, DXGK_DRIVER_FEATURE_HWSCH),
    DXGK_FEATURE_HWFLIPQUEUE                    = DXGK_DEFINE_FEATURE_ID(DXGK_FEATURE_CATEGORY_DRIVER, DXGK_DRIVER_FEATURE_HWFLIPQUEUE), // A hardware flip queue allows multiple future frames to be submitted to the display controller queue. The CPU and parts of the GPU can transition to lower power states while the display controller is processing multiple queued frames, improving power efficiency of video playback scenarios on capable hardware.
    DXGK_FEATURE_USER_MODE_SUBMISSION           = DXGK_DEFINE_FEATURE_ID(DXGK_FEATURE_CATEGORY_DRIVER, DXGK_DRIVER_FEATURE_USER_MODE_SUBMISSION),
} DXGK_FEATURE_ID;
```

## Scheduler Values

These are related to (dxgmms2) scheduler [hardware queue](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/gpu-hardware-queue) behavior.

| Value | Default data | Description |
| --- | --- | --- |
| `HwSchThreadOffloadMode` (24H2+) | `2` | Decides whether staged HW queues are handled via `ProcessHwQueue` or by the scheduler thread |
| `HwQueuedRenderPacketGroupLimit` | `2`, minimum `1` | Per node render packet group token count |
| `HwQueuedRenderPacketGroupLimitPerNode` | `REG_BINARY` | Per node override for the value above |
| `HwQueuePacketCap` | driver default, clamped `1-14` | Max DMA packets allowed queued to a node |

### HwSchThreadOffloadMode

`HwSchThreadOffloadMode` decides where staged [hardware queues](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/gpu-hardware-queue) are getting handled.

- `0`/`>=3` handles all staged queues through `ProcessHwQueue` on current caller
- `1` moves (offloads) all staged HW queues to the scheduler list and wakes the scheduler thread (`VidSchiWorkerThread`)
- `2` (default) only moves queues marked with `VIDSCH_HW_QUEUE`, others get handled by `ProcessHwQueue`

`ProcessHwQueues` has no `HwSchThreadOffloadMode`/`KLOCK_QUEUE_HANDLE` argument in [23H2 and previous builds](https://noverse.dev/diff?kind=pseudocode&left=11-23H2&right=11-25H2&module=dxgmms2.sys&name=VidSchiReadGlobalConfiguration.c&mode=side-by-side), means it's very similar to the "other values" part of `HwSchThreadOffloadMode`.

```c
// HwQueueStagingList::ProcessHwQueues (25H2, reconstruction)

v6 = *(_DWORD *)(*(_QWORD *)this + 304LL); // HwSchThreadOffloadMode

if ( v6 == 1 )
{
  // move all staged HW queues to scheduler HW queue list
  goto LABEL_20;
}

if ( v6 == 2 ) // default
{
  if ( *((_BYTE *)v12 - 30) ) // VIDSCH_HW_QUEUE + 146
  {
    // move selected HW queue to same scheduler HW queue list
    v5 = 1;
  }
  if ( v5 )
  {
LABEL_20:
    *(_BYTE *)(*(_QWORD *)this + 296LL) = 0;
    *(_QWORD *)(*(_QWORD *)this + 1480LL) = MEMORY[0xFFFFF78000000320];
    KeSetEvent((PRKEVENT)(*(_QWORD *)this + 1448LL), 0, 0);
  }
}

// remaining queues
HwQueueStagingList::ProcessHwQueue(this, (HwQueueStagingList *)((char *)v18 - 176), a2);
```

## query_hwsch

`query_hwsch` calls `D3DKMTQueryAdapterInfo` (`KMTQAITYPE_WDDM_2_9_CAPS`/`KMTQAITYPE_WDDM_3_0_CAPS`) to get the `DriverSupportState`/`Enabled` bits, you can either use the [prebuild binary](https://github.com/nohuto/utils/releases/download/V0.1.1/query_hwsch.exe), or build it yourself from [source](https://github.com/nohuto/utils/tree/main/query_hwsch):

```powershell
cmake -S . -B build
cmake --build build --config Release
```

Example output:

```c
// HwSchMode = 2
\\.\DISPLAY1
  AdapterLuid=00000000:00007552 VidPnSourceId=0 hAdapter=1073741824
  WDDM_2_9 HWSCH DriverSupportState=2 Enabled=1
  WDDM_3_0 HWFLIPQUEUE DriverSupportState=2 Enabled=1 DisplayableSupported=1

// HwSchMode = 1
\\.\DISPLAY1
  AdapterLuid=00000000:0000759f VidPnSourceId=0 hAdapter=1073741824
  WDDM_2_9 HWSCH DriverSupportState=2 Enabled=0
  WDDM_3_0 HWFLIPQUEUE DriverSupportState=2 Enabled=0 DisplayableSupported=1
```

### dxdiag

You can practically also use dxdiag, but that won't show the enabled bit of e.g. `HWFLIPQUEUE` via:

```powershell
dxdiag /t .\dxdiag.txt
```

Then look for the `Display Devices` section which should include `Hardware Scheduling` & other details.

