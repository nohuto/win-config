# Game Mode

Game Mode is a feature of the RM (Resource Manager) in `PsmServiceExtHost.dll`, whenever Windows identifies the FG process as a game (through `expandedResources`/GCS data, see '[Which Processes Register](https://noverse.dev/docs/win-config/system/game-mode/#which-processes-register)'), `twinui.pcshell.dll` registers it with RM, which then applies:

- Process priority class
- CPU sets
- GPU yield
- Memory budget targets
- Game Mode power profile 
- Global Game Mode active 

See '[Effects](https://noverse.dev/docs/win-config/system/game-mode/#effects)' for more on each.

Everything below is based on 23H2 pseudocode (see [diff](https://noverse.dev/diff?kind=pseudocode)), 25H2 differences are shown where they exist. Mistakes may exist, feel free to correct me.

The global state is `WNF_RM_GAME_MODE_ACTIVE` (`RM` prefix = '*Game Mode Resource Manager*'), [`RmpSystemPublishGlobalGameModeState`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/PsmServiceExtHost/-RmpSystemPublishGlobalGameModeState@@YAXK@Z.c) writes the PID of the active *Game Mode* process into it, the public [`HasExpandedResources`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/gamemode/HasExpandedResources.c) API reads the same state and returns true only when the value equals the current PID.

```c
// RmpSystemPublishGlobalGameModeState (23H2)

v3 = a1; // active game mode PID or 0 when no process is active
if ( (int)RtlPublishWnfStateData(WNF_RM_GAME_MODE_ACTIVE, 0LL, &v3, 4LL, 0LL) < 0
```

```c
// HasExpandedResources (23H2)

if ( (int)NtQueryWnfStateData(&WNF_RM_GAME_MODE_ACTIVE, 0LL, 0LL, &v6, &v4, &v5) >= 0 )
{
  LOBYTE(v1) = GetCurrentProcessId() == v4; // true only for the active game mode PID
  *hasExpandedResources = v1;
}
```

## Registry Values

The three `Gpu*Percentage` & `DisallowSystemAllowedCpuSets` are only used for game mode 3, see []().

```c
"HKCU\\Software\\Microsoft\\GameBar";
    "AutoGameModeEnabled" = 1; // REG_DWORD, 0 blocks registration
    "GpuGameMemoryBudgetPercentage" = 50; // REG_DWORD, game GPU memory budget percent
    "GpuDwmMemoryBudgetPercentage" = 30; // REG_DWORD, system compositor GPU memory budget percent
    "GpuYieldPercentage" = 2; // REG_DWORD, GPU yield percent, range 2-10
    "DisallowSystemAllowedCpuSets" = ?; // REG_DWORD, nonzero disallows system allowed CPU set policy, missing = taken from games GCS data

"HKLM\\Software\\Policies\\Microsoft\\Windows\\GameDVR";
    "AllowAutoGameMode" = 1; // REG_DWORD, 0 blocks registration (also blocks ReleaseExclusiveCpuSets API in gamemode.dll & removes 'Game Mode' page from Settings)
```

```c
// BroadcastDVRComponent::EvaluateAppForGameMode (23H2)

v29 = 0;
if ( (SHRegGetDWORD(
        HKEY_LOCAL_MACHINE,
        L"Software\\Policies\\Microsoft\\Windows\\GameDVR",
        L"AllowAutoGameMode",
        &v29) < 0
    || v29)
&& (SHRegGetDWORD(HKEY_CURRENT_USER, L"Software\\Microsoft\\GameBar", L"AutoGameModeEnabled", &v29) < 0 || v29) )
```

Note that this is a AND logic (`&&`), so both must either be `1` or not present. If one of them is `0`, the process doesn't register and nothing below happens.

`GetGameModeRequest` fills the request with the games GCS profile/HKCU values above, but for every game mode reason excluding `3` it resets the CPU count to `0` + GPU values to `10/50/30` before it returns. That reason `3` needs a staged feature (see '[Which Processes Register](https://noverse.dev/docs/win-config/system/game-mode/#which-processes-register)'), which also explains why no CPU set is ever shown for games when game mode is enabled.

```c
// BroadcastDVRComponent::GetGameModeRequest (23H2)

if ( a2 != 3 ) // a2 = Game Mode reason
{
  *(_DWORD *)(a4 + 4) = 0; // CPU count
  *v34 = 10; // GPU yield
  *(_DWORD *)(a4 + 20) = 50; // game GPU memory budget
  *(_DWORD *)(a4 + 24) = 30; // system compositor GPU memory budget
}
```

## Which Processes Register

`EvaluateAppForGameMode` runs whenever the active application/application view changes and when game mode gets enabled for the active window. After the two values above, it checks whether the active view has the `expandedResources` capability via [`BroadcastDVRComponent::IsExpandedResources`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/twinui-pcshell/-IsExpandedResources@BroadcastDVRComponent@@AEAAJPEAUIApplicationView@@PEA_N@Z.c) (separate from the public [`HasExpandedResources`](https://learn.microsoft.com/en-us/windows/win32/api/expandedresources/nf-expandedresources-hasexpandedresources) API in `gamemode.dll`), which is game mode reason `5`. 

Without it, [`IsGameModeGame`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/twinui-pcshell/-IsGameModeGame@BroadcastDVRComponent@@AEAA_NPEAUGameConfigInfo@@PEAW4GameModeReason@@@Z.c) gets it from the GCS (game config store) data filled by [`EvaluateIfViewIsGame`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/twinui-pcshell/-EvaluateIfViewIsGame@BroadcastDVRComponent@@AEAAXPEAUIApplicationView@@PEAUGameConfigInfo@@PEA_.c), if that returns false, the process doesn't register.

```c
// BroadcastDVRComponent::EvaluateAppForGameMode (23H2)

IsExpandedResources = BroadcastDVRComponent::IsExpandedResources(v6, a2, &v27); // v27 = has expandedResources

v12 = v27 ? 5 : 0; // reason 5
LODWORD(v30) = v12;
if ( !v27 ) // fallback to GCS
{
  if ( !BroadcastDVRComponent::IsGameModeGame(v11, v7, (enum GameModeReason *)&v30) )
    return; // not IsGameModeGame
  v12 = (unsigned int)v30; // game mode reason returned by IsGameModeGame
}
```

| Reason | Process |
| --- | --- |
| `1` | GCS game, game mode property state `2` |
| `2` | GCS game, game mode property state `3` |
| `3` | GCS game whose GCS number equals the payload of the staged `AutoGameMode` feature (variant `1`) |
| `4` | Any other GCS game, except state `1`, which doesn't register |
| `5` | Active view has the `expandedResources` capability |

The mentioned *game mode property state* is from GCS property `17` in [`GetAutoGameModeFromGameConfigStore`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/twinui-pcshell/-GetAutoGameModeFromGameConfigStore@IsGameManager@@AEAAJU_GUID@@PEAUGameConfigInfo@@@Z.c), `2` if the property is nonzero, plus `1` if a second GCS query for the same property returns nonzero (probably whether it was set explicitly), so state `1` is a property of `0` with that flag set.

```c
// IsGameManager::GetAutoGameModeFromGameConfigStore (23H2)

v13 = v29 != 0 ? 2 : 0; // property 17 nonzero

if ( v30 ) // second query for property 17
  ++v13;
*((_DWORD *)a3 + 2) = v13; // game mode property state
```

```c
// BroadcastDVRComponent::IsGameModeGame (23H2)

if ( *(_BYTE *)a2 ) // GCS game
{
  v6 = *((_DWORD *)a2 + 2); // game mode property state
  if ( (unsigned int)(v6 - 2) <= 1 && !*((_BYTE *)a2 + 1) )
  {
    LOBYTE(v3) = v6 == 3;
    *(_DWORD *)a3 = v3 + 1; // reason 1 (state 2) or 2 (state 3)
    return 1;
  }
}

if ( *(_BYTE *)a2 && *((_DWORD *)a2 + 2) != 1 ) // state 1 doesnt register
{
  if ( v8 // GCS number

  {
    *(_DWORD *)a3 = 3; // GCS number equals the staged AutoGameMode feature payload (variant 1)
  }
  else
  {
    *(_DWORD *)a3 = 4; // any other GCS game
  }
  return 1;
}
```

After that registration, [`ApplyGameRelatedForGameModeProcess`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/twinui-pcshell/-ApplyGameRelatedForGameModeProcess@BroadcastDVRComponent@@AEAAXKAEBV-$vector@U-$pair@KVString@I.c) compares the image names of the running processes against the related process list returned by the GCS/game manager. Matches would get registered as *related processes* via [`ApplyGameRelatedForRelatedProcess`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/twinui-pcshell/-ApplyGameRelatedForRelatedProcess@BroadcastDVRComponent@@AEAAXKGK@Z.c) and *paired* with the game (`RmGameModeRegisterPairedAuxiliaryProcess`).

### Unregistration

The values are only read when a process registers, means that you don't have to restart your PC/game when going from disabled to enabled (since it registers the PID when the game gets in FG), but you need to restart the game to get a new PID.

Registered game exits game mode when:

- Game Mode gets disabled for the active window (`RmGameModeDisableForRegisteredProcess`)
- the process exits, the service waits on its process handle and removes it together with its paired processes ([`RmpGameModeRecipientProcessTerminationCallback`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/PsmServiceExtHost/-RmpGameModeRecipientProcessTerminationCallback@@YAXPEAU_TP_CALLBACK_INSTANCE@@PEAXPEAU_TP_WAIT@.c))

## Effects

[`RmpGameModeAcquireAndApplyRecipientResources`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/PsmServiceExtHost/-RmpGameModeAcquireAndApplyRecipientResources@@YAXPEAU_RM_GAME_MODE_CONTEXT@@PEAU_RM_GAME_MODE_R.c) goes through a constant table (`.rdata`) of five resource policies:

```c
// PsmServiceExtHost.dll

0:000> dps 1800b40c0 L0n25
00000001`800b40c0  00000001`80087d30 PsmServiceExtHost!RmpGameModeAcquireCpuSetAllocation
00000001`800b40c8  00000001`80089730 PsmServiceExtHost!RmpGameModeTryApplyCpuSetAllocation
00000001`800b40d0  00000001`80089f30 PsmServiceExtHost!RmpGameModeUnapplyCpuSetAllocation
00000001`800b40d8  00000001`800893f0 PsmServiceExtHost!RmpGameModeReleaseCpuSetAllocation
00000001`800b40e0  00000000`00000001 // +0x20 = 1, needs global resource
00000001`800b40e8  00000000`00000000
00000001`800b40f0  00000001`80089cd0 PsmServiceExtHost!RmpGameModeTryApplyPriorityClass
00000001`800b40f8  00000001`8008a1d0 PsmServiceExtHost!RmpGameModeUnapplyPriorityClass
00000001`800b4100  00000000`00000000
00000001`800b4108  00000000`00000000
00000001`800b4110  00000000`00000000
00000001`800b4118  00000001`80089a90 PsmServiceExtHost!RmpGameModeTryApplyGraphicsPriority
00000001`800b4120  00000001`8008a040 PsmServiceExtHost!RmpGameModeUnapplyGraphicsPriority
00000001`800b4128  00000000`00000000
00000001`800b4130  00000000`00000100 // +0x21 = 1, global policy
00000001`800b4138  00000000`00000000
00000001`800b4140  00000001`80089c10 PsmServiceExtHost!RmpGameModeTryApplyPowerProfile
00000001`800b4148  00000001`8008a150 PsmServiceExtHost!RmpGameModeUnapplyPowerProfile
00000001`800b4150  00000000`00000000
00000001`800b4158  00000000`00000001 // +0x20 = 1, no acquire function
00000001`800b4160  00000000`00000000
00000001`800b4168  00000001`80089dd0 PsmServiceExtHost!RmpGameModeTryApplySystemExtensionPolicy
00000001`800b4170  00000001`8008a2a0 PsmServiceExtHost!RmpGameModeUnapplySystemExtensionPolicy
00000001`800b4178  00000000`00000000
00000001`800b4180  00000000`00000000
```

The last one is for the Xbox RM extension (API set `ext-ms-win-core-xbrm-l1-1-0`), which desktop Windows doesn't have.

### Process Priority Class

Game mode can temporarily change a registered process priority class if the request priority byte is nonzero (`2`/`6`/`3`, see below), which is the native `ProcessPriorityClass` value used by `NtSetInformationProcess`.

> "*Each thread has a base priority that is a function of its process priority class and its relative thread priority.*"
>
> "*Scheduling decisions are made based on the current priority.*"
>
> — Microsoft, [Windows Internals E7, P1: Chapter 4, Threads](https://github.com/nohuto/windows-books/releases/download/7th-Edition/Windows-Internals-E7-P1.pdf)

| Request byte | Public class | Thread base |
| --- | --- | --- |
| `0` | - | - |
| `2` | `NORMAL_PRIORITY_CLASS` | `8` |
| `6` | `ABOVE_NORMAL_PRIORITY_CLASS` | `10` |
| `3` | `HIGH_PRIORITY_CLASS` | `13` |

The accepted classes stay in the dynamic priority range, they obviously don't enter the RT (real time) range. For the primary game process, `GetGameModeRequest` sets priority byte `2`, so the primary game process is set to normal process priority class.

The current class is saved before a new one is written ([`RmpGameModeUnapplyPriorityClass`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/PsmServiceExtHost/-RmpGameModeUnapplyPriorityClass@@YAXPEAU_RM_GAME_MODE_CONTEXT@@PEAU_RM_GAME_MODE_RECIPIENT_PROC.c) restores it):

```c
// RmpGameModeTryApplyPriorityClass (23H2)

v2 = *((_BYTE *)a2 + 148); // requested priority class
if ( v2 )
{
  v4 = NtQueryInformationProcess(*((HANDLE *)a2 + 5), ProcessPriorityClass, &ProcessInformation, 2u, 0LL);
  if ( v4 >= 0 )
  {
    v5 = (void *)*((_QWORD *)a2 + 5);
    *((_WORD *)a2 + 84) = ProcessInformation; // saved, restored by RmpGameModeUnapplyPriorityClass
    HIBYTE(ProcessInformation) = v2; // new class, the low byte (Foreground) stays as queried
    v4 = NtSetInformationProcess(v5, ProcessPriorityClass, &ProcessInformation, 2u);
  }
}
```

Example with a game that sets itself to RT (there're probably any game devs who do that without thinking about the impact) priority before game mode registers it, the same goes for a class increased through IFEO `PerfOptions\CpuPriorityClass`/anything else:

1. Game starts as `REALTIME_PRIORITY_CLASS`
2. Game mode registers the primary game process
3. The service saves the old priority class
4. The service writes `NORMAL_PRIORITY_CLASS`
5. When game mode is removed, the service can restore the saved old class

#### Related Processes

Related processes (see '[Which Processes Register](https://noverse.dev/docs/win-config/system/game-mode/#which-processes-register)') can get normal, above normal, high process priority class:

```c
// BroadcastDVRComponent::ApplyGameRelatedForRelatedProcess (23H2)

if ( (a3 & 4) != 0 )
{
  BYTE4(v20) = 6; // above normal priority
}
else
{
  v14 = 2; // default normal priority
  if ( (a3 & 8) != 0 )
    v14 = 3; // high priority
  BYTE4(v20) = v14;
}
```

#### FG Boost with Game Mode

See '[PsPrioritySeparation (`1:0`)](https://noverse.dev/docs/win-config/system/priority-separation/#pspriorityseparation-10)' for more details on the FG process priority boosting.

You can test it by following the '[Watching the FG Priority Boost](https://noverse.dev/docs/win-config/system/priority-separation/#watching-the-fg-priority-boost)' guide while using the main game thread instead of the first CPUSTRES thread, get the instance name of a TID via e,g,:

```powershell
$TID = # add TID
Get-CimInstance Win32_PerfRawData_PerfProc_Thread | Where-Object { $_.IDThread -eq $TID } | Select-Object Name #, IDProcess, IDThread
```

> "*Whenever a thread in the foreground process completes a wait operation on a kernel object, the kernel boosts its current (not base) priority by the current value of PsPrioritySeparation.*"
>
> "*The windowing system is responsible for determining which process is considered to be in the foreground.*"
>
> — Microsoft, [Windows Internals E7, P1: Chapter 4, Threads](https://github.com/nohuto/windows-books/releases/download/7th-Edition/Windows-Internals-E7-P1.pdf)

`RmpGameModeTryApplyPriorityClass` writes the class back with the `Foreground` byte it queried (see above), but [`NtQueryInformationProcess`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/ntoskrnl/NtQueryInformationProcess.c) never fills that byte, so the write always passes `Foreground = 0`:

```c
// NtQueryInformationProcess (ntoskrnl, 23H2)

v177 = 0;

      if ( result >= 0 )
      {
        HIBYTE(v177) = *((_BYTE *)Object + 1463); // EPROCESS PriorityClass, low byte stays 0
        ObfDereferenceObjectWithTag(Object, 0x79517350u);
        *(_WORD *)v6 = v177;
```

24H2+ check `Feature_ForegroundBoost_ApiRemoval` in the `ProcessPriorityClass` case, which seems the fix for that.

```c
// ntoskrnl.exe (25H2)

0:000> u ntoskrnl!NtSetInformationProcess+0x70a L0n7
00000001`40aeb42a e8098a9cff      call    ntoskrnl!Feature_ForegroundBoost_ApiRemoval__private_IsEnabledDeviceUsageNoInline (00000001`404b3e38)
00000001`40aeb42f 488b4c2440      mov     rcx,qword ptr [rsp+40h]
00000001`40aeb434 85c0            test    eax,eax
00000001`40aeb436 0f85a8010000    jne     ntoskrnl!NtSetInformationProcess+0x8c4 (00000001`40aeb5e4) // feature enabled
00000001`40aeb43c 4533c0          xor     r8d,r8d
00000001`40aeb43f b201            mov     dl,1 // feature disabled (always foreground)
00000001`40aeb441 e89667f5ff      call    ntoskrnl!PspSetProcessForegroundBackgroundRequest (00000001`40a41bdc)
0:000> u ntoskrnl!NtSetInformationProcess+0x8c4 L0n2
00000001`40aeb5e4 e893450000      call    ntoskrnl!PspSetProcessPriorityByClassIgnoreForegroundBoost (00000001`40aefb7c)
00000001`40aeb5e9 e958feffff      jmp     ntoskrnl!NtSetInformationProcess+0x726 (00000001`40aeb446)
```

```c
// 25H2 dump

0: kd> dd nt!Feature_ForegroundBoost_ApiRemoval__private_featureState L0n1
fffff806`e9fc4818  00000057 // bit 0x10 set = cached, bit 0 = enabled
0: kd> u nt!Feature_ForegroundBoost_ApiRemoval__private_IsEnabledDeviceUsageNoInline L0n7
fffff806`e94b7a58 4883ec28        sub     rsp,28h
fffff806`e94b7a5c 488364243000    and     qword ptr [rsp+30h],0
fffff806`e94b7a62 8b05b0cdb000    mov     eax,dword ptr [nt!Feature_ForegroundBoost_ApiRemoval__private_featureState (fffff806`e9fc4818)]
fffff806`e94b7a68 89442430        mov     dword ptr [rsp+30h],eax
fffff806`e94b7a6c a810            test    al,10h
fffff806`e94b7a6e 7409            je      nt!Feature_ForegroundBoost_ApiRemoval__private_IsEnabledDeviceUsageNoInline+0x21 (fffff806`e94b7a79)
fffff806`e94b7a70 83e001          and     eax,1
```

##### 23H2 (Game)

I've done it using Overwatch, both times I switched the state between FG/BG:

![](https://github.com/nohuto/win-config/blob/main/system/images/gamemode-23H2-game.png?raw=true)

##### 23H2 (Other app)

Means that the missing FG boost only happens for processes that register with the game mode.

![](https://github.com/nohuto/win-config/blob/main/system/images/gamemode-23H2-app-off.png?raw=true)
![](https://github.com/nohuto/win-config/blob/main/system/images/gamemode-23H2-app-on.png?raw=true)

##### 25H2

The issue doesn't appear anymore on 25H2:

![](https://github.com/nohuto/win-config/blob/main/system/images/gamemode-25H2.png?raw=true)

### CPU Sets

> "*Game mode tries to kind of steer away the processors from your game so the system itself and all the kernel threads and stuff like that are not going to use some processors, so your game can use those processors exclusively.*"
>
> — Pavel Yosifovich, [Windows Internals](https://youtu.be/h6BXMcRqYhA?t=3251)

> "*You've seen how affinity (sometimes referred to as hard affinity) can limit threads to certain processors, which is always honored by the scheduler. The ideal processor mechanism tries to run threads on their ideal processors (sometimes referred to as soft affinity), generally expecting to have the thread's state be part of the processor's cache. The ideal processor may or may not be used, and it does not prevent the thread from being scheduled on other processors. Both these mechanisms don't work on system-related activity, such as system threads activity. Also, there is no easy way to set hard affinity to all processes on a system in one stroke. Even walking the process would not work. System processes are generally protected from external affinity changes because they require the PROCESS_SET_INFORMATION access right, which is not granted for protected processes.*
> *Windows 10 and Server 2016 introduce a mechanism called CPU sets. These are a form of affinity that you can set for use by the system as a whole (including system threads activity), processes, and even individual threads. For example, a low-latency audio application may want to use a processor exclusively while the rest of the system is diverted to use other processors. CPU sets provide a way to achieve that.*
> *The documented user mode API is somewhat limited at the time of this writing. [GetSystemCpuSetInformation](https://learn.microsoft.com/en-us/windows/win32/procthread/getsystemcpusetinformation) returns an array of [SYSTEM_CPU_SET_INFORMATION](https://learn.microsoft.com/en-us/windows/win32/api/winnt/ns-winnt-system_cpu_set_information) that contains data for each CPU set. In the current implementation, a CPU set is equivalent to a single CPU. This means the returned array's length is the number of logical processors on the system. Each CPU set is identified by its ID, which is arbitrarily selected to be 256 (0x100) plus the CPU index (0, 1, ...). These IDs are the ones that must be passed to [SetProcessDefaultCpuSets](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-setprocessdefaultcpusets) and [SetThreadSelectedCpuSets](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-setthreadselectedcpusets) functions to set default CPU sets for a process and a CPU set for a specific thread, respectively. An example for setting thread CPU set would be for an "important" thread that should not be interrupted if possible. This thread could have a CPU set that contains one CPU, while setting the default process CPU set to include all other CPUs. One missing function in the Windows API is the ability to reduce the system CPU set. This can be achieved by a call to the [NtSetSystemInformation](https://learn.microsoft.com/en-us/windows/win32/sysinfo/ntsetsysteminformation) system call. For this to succeed, the caller must have SeIncreaseBasePriorityPrivilege.*
>
> — Microsoft, [Windows Internals E7, P1: 'Chapter 4, Multiprocessor systems'](https://github.com/nohuto/windows-books/releases/download/7th-Edition/Windows-Internals-E7-P1.pdf)

Game mode only requests CPU sets for reason `3` (see '[Registry Values](https://noverse.dev/docs/win-config/system/game-mode/#registry-values)'), every other request has a CPU count of `0`:

```c
// RmpGameModeAcquireCpuSetAllocation (23H2)

v2 = *((_DWORD *)a2 + 29); // requested CPU count
if ( v2 )
{
  memset_0(&v17, 0, 0x10CuLL);
  v6 = *((_QWORD *)a2 + 15); // CPU set mask

  v5 = RmpCpuSetManagerAcquireCpuSets(a1[5], (struct _RM_CPU_SET_REQUEST_INFORMATION *)&v16, (v7 >> 6) & 1, &v14);

}
else
{
  v5 = 255; // CPU count 0 = skipped
}
```

Which also is the reason why `GetProcessDefaultCpuSets` showed `DefaultCpuSetCount=0` within Overwatch/CS2 even while game mode was active. Other games I tested were Forza Horizon 5/Cyberpunk 2077 which don't register with game mode at all.

### GPU scheduler & GPU memory budget

This also only applies with reason `3` as said in the beginning.

It can change graphics policy through D3DKMT calls (scheduler yield percentage with `D3DKMTSetYieldPercentage`, GPU memory budget target with `D3DKMTSetMemoryBudgetTarget`), this is a global policy (see the table in '[Effects](https://noverse.dev/docs/win-config/system/game-mode/#effects)').

| Part | Description |
| --- | --- |
| GPU yield percentage | Scheduler policy value passed to `D3DKMTSetYieldPercentage`, `10` for every reason except `3`. From my understanding a lower yield value means that the game yields less GPU scheduling time in relation to other work and the opposite. |
| Game GPU memory budget percentage | First budget target passed to `D3DKMTSetMemoryBudgetTarget`, `50` for every reason except `3`. Note that this is a "target". |
| System compositor GPU memory budget percentage | Second budget target passed to `D3DKMTSetMemoryBudgetTarget`, `30` for every reason except `3`. |

The values from the GCS GPU profile are used first here, the HKCU values in '[Registry Values](https://noverse.dev/docs/win-config/system/game-mode/#registry-values)' are only used if the game has no profile/invalid one.

### Game Mode Power Profile WNF State

WNF = Windows Notification Facility

> "*The Windows Notification Facility, or WNF, is the core underpinning of a modern registrationless publisher/subscriber mechanism*"
>
> "*The ability to define a state name that can be subscribed to, or published to by arbitrary processes*"
>
> "*The ability to associate such a state name with a payload of up to 4 KB*"
>
> "*The Power Manager and various related components use WNF to signal actions*"
>
> — Microsoft, [Windows Internals E7, P2: Chapter 8, System mechanisms](https://github.com/nohuto/windows-books/releases/download/7th-Edition/Windows-Internals-E7-P2.pdf)

That is why the game mode power part uses WNF, it writes `WNF_SEB_GAME_MODE` (updates through [`RmpSystemEnableDisableGameModePowerProfile`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/PsmServiceExtHost/-RmpSystemEnableDisableGameModePowerProfile@@YAJE@Z.c)), and the power/SEB side can get that state and apply the `GameMode` processor power profile.

MS also documents `GameMode` as a processor power management profile that OEMs can configure through provisioning packages.

> "*The power profiles are used by the power processor engine to adapt the performance and parking algorithm on various system use cases.*"
> "*GameMode profile is enabled when the 'Game Mode' setting toggle is turned on and the user is playing a game.*"
>
> — Microsoft, [Processor power management options](https://github.com/nohuto/win-config/blob/main/power/assets/reference/power-settings/configure-processor-power-management-options.md#power-profiles)

> "*Power profiles provide system wide configuration of processor power management, impacting all running workloads equally.*"
>
> — Microsoft, [Processor power management options](https://github.com/nohuto/win-config/blob/main/power/assets/reference/power-settings/configure-processor-power-management-options.md#quality-of-service)

When enabled, WNF uses low value `3`, when disabled, low value `1` (high value stays `0xFFFFFFFF`).

You can use [`gm_effects`](https://noverse.dev/docs/win-config/system/game-mode/#gm_effects) to see what value is set.

[`BroadcastDVRComponent::IsUsingPowerProfile`](https://github.com/nohuto/decompiled-pseudocode/blob/main/11-23H2/twinui-pcshell/-IsUsingPowerProfile@BroadcastDVRComponent@@AEAA_NAEBU_GUID@@@Z.c) reads whether the active power scheme is `GUID_MIN_POWER_SAVINGS` (High Performance), the request builder uses that as "already using a performance plan". 

Variant `0` of the `AutoGamePowerProfile` feature (default) asks the service for the GameMode power profile only when the current plan isn't High Performance (`GUID_MIN_POWER_SAVINGS` has `PROCTHROTTLEMIN`/`PROCTHROTTLEMIN1` at `100` by default), except for game mode reason `4` (see '[Which Processes Register](https://noverse.dev/docs/win-config/system/game-mode/#which-processes-register)'), which then uses variant `2` and always asks for it.

Means the power profile has no effect for game mode reasons `1`, `2`, `3`, `5` when the active scheme is `GUID_MIN_POWER_SAVINGS` or a modified version of that scheme (must be the GUID of `GUID_MIN_POWER_SAVINGS`, so not a copied version of it).

```c
// BroadcastDVRComponent::GetGameModeRequest (23H2)

Variant = wil::details::FeatureImpl<__WilFeatureTraits_Feature_AutoGamePowerProfile>::__private_GetVariant(&`wil::Feature<__WilFeatureTraits_Feature_AutoGamePowerProfile>::GetImpl'::`2'::impl);
if ( !Variant && a2 == 4 ) // reason 4
  Variant = 2;
IsUsingPowerProfile = BroadcastDVRComponent::IsUsingPowerProfile(v21, v20);
switch ( Variant )
{
  case 0:
    goto LABEL_26;
  case 1:
    *(_DWORD *)(a4 + 32) |= 8u; // power profile request bit
    break;
  case 2:
    *(_DWORD *)(a4 + 32) |= 8u; // without checking the plan

LABEL_26:
      *(_DWORD *)(a4 + 32) = *(_DWORD *)(a4 + 32) & 0xFFFFFFF7 | (8 * !IsUsingPowerProfile); // variant 0 (only when not High Performance)
```

```c
// BroadcastDVRComponent::IsUsingPowerProfile (23H2)

v2 = PowerGetActiveScheme(0LL, &v6) == 0;
if ( v7 )
  hMem = v6;
if ( v2 )
{
  v3 = *(_QWORD *)&hMem->Data1 - *(_QWORD *)&GUID_MIN_POWER_SAVINGS.Data1;
  if ( *(_QWORD *)&hMem->Data1 == *(_QWORD *)&GUID_MIN_POWER_SAVINGS.Data1 )
    v3 = *(_QWORD *)hMem->Data4 - *(_QWORD *)GUID_MIN_POWER_SAVINGS.Data4;
  v4 = v3 == 0;
}
```

### Other Components

MS also mentions that game mode causes WU to not install drivers, or to not send restart notifications, which isn't a part of the RM. 

Other components that read the global `WNF_RM_GAME_MODE_ACTIVE` state:

- Update Session Orchestrator (`usodocked.dll`) defers a restart in `Windows::Usage::RestartAcceptable` with "Defer reason: game active"
- Background transfer policy (`Windows.Networking.BackgroundTransfer.BackgroundManagerPolicy.dll`) denies background transfer tasks with "Background task: Denied by game mode"
- BITS (`qmgr.dll`) registers the state as a system event in `CreateSystemEventToNotifierMapping`

## gm_effects

I've created [`gm_effects.exe`](https://github.com/nohuto/utils/releases/download/0.1.0/gm_effects.exe), which reads the current foreground PID, active Game Mode PID, process default CPU sets (and CPU set IDs), and the Game Mode power profile WNF low value. You can either use the prebuild binary, or build it yourself from [source](https://github.com/nohuto/utils/tree/main/gm_effects):

```powershell
cmake -S . -B build
cmake --build build --config Release

.\build\Release\gm_effects.exe
```

If you want it to loop faster/slower, change `Sleep(1000)`, it also support a `--pid` argument which lets you track a single PID instead of the current foreground process.

### Example

```ini
; not in FG
Timestamp=20:47:10.665
FGPid=3996
GameModeActivePid=0
PowerProfileLowValue=1
TargetPid=9968
ProcessImage=Overwatch.exe
ProcessPath=C:\Program Files (x86)\Steam\steamapps\common\Overwatch\Overwatch.exe
DefaultCpuSetCount=0

; in FG
Timestamp=20:47:11.668
FGPid=9968
GameModeActivePid=9968
ProcessImage=Overwatch.exe
ProcessPath=C:\Program Files (x86)\Steam\steamapps\common\Overwatch\Overwatch.exe
DefaultCpuSetCount=0
PowerProfileLowValue=3
TargetPid=9968
ProcessImage=Overwatch.exe
ProcessPath=C:\Program Files (x86)\Steam\steamapps\common\Overwatch\Overwatch.exe
DefaultCpuSetCount=0

Timestamp=20:47:12.670
FGPid=9968
GameModeActivePid=9968
ProcessImage=Overwatch.exe
ProcessPath=C:\Program Files (x86)\Steam\steamapps\common\Overwatch\Overwatch.exe
DefaultCpuSetCount=0
PowerProfileLowValue=3
TargetPid=9968
ProcessImage=Overwatch.exe
ProcessPath=C:\Program Files (x86)\Steam\steamapps\common\Overwatch\Overwatch.exe
DefaultCpuSetCount=0

; not in FG
Timestamp=20:47:13.685
FGPid=3372
GameModeActivePid=0
PowerProfileLowValue=1
TargetPid=9968
ProcessImage=Overwatch.exe
ProcessPath=C:\Program Files (x86)\Steam\steamapps\common\Overwatch\Overwatch.exe
DefaultCpuSetCount=0
```
