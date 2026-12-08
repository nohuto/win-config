# Alt-Tab App Tabs

Select the amount of recent tabs from apps in the alt+tab menu.

### Don't show tabs

![](https://github.com/nohuto/win-config/blob/main/visibility/images/0tabs.png?raw=true)

### 3 Tabs

![](https://github.com/nohuto/win-config/blob/main/visibility/images/3tabs.png?raw=true)

### 5 Tabs

![](https://github.com/nohuto/win-config/blob/main/visibility/images/5tabs.png?raw=true)

### 20 Tabs

![](https://github.com/nohuto/win-config/blob/main/visibility/images/20tabs.png?raw=true)

## Registry Values

```c
"HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\Advanced";
    "MultiTaskingAltTabFilter" = 2; // REG_DWORD
                                    // 0 = open windows and 20 most recent tabs
                                    // 1 = 5 tabs
                                    // 2 = 3 tabs
                                    // 3 = open windows only
                                    // 
                                    // Settings rejects 4+
```

```c
// WindowTabHost::UpdateAltTabFilterSetting (twinui.pcshell, 25H2)

  v11 = 0;
  v12 = 4;
  if ( (int)SHWindowsPolicyGetValue((__int64)&POLID_MultiTaskingAltTabFilter, (__int64)&v11, (__int64)&v12) >= 0 && v11 )
  {
    v5 = --v11; // policy 1-4 = preference 0-3
  }
```

## Classic Task Switcher

```c
"HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer";
    "AltTabSettings" = 0; // REG_DWORD
                          // 1 = classic task switcher
                          // 2 = new
                          // 0 = new unless debugger is attached
                          // missing/above 2 = 0
```

### New

![](https://github.com/nohuto/win-config/blob/main/visibility/images/taskswitchnew.png?raw=true)

### Classic

![](https://github.com/nohuto/win-config/blob/main/visibility/images/taskswitchold.png?raw=true)
