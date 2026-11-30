# Disable Hung Screen

Causes hung apps to get automatically get terminated, making the 'Hung program' screen to not show up. It's recommended to leave the timeouts at their default, see 'Windows Internals' section below for more details on each value.

![](https://github.com/nohuto/win-config/blob/main/system/images/hung-program.png?raw=true)

### Registry Values

Windows Internals says that the default of `WaitToKillServiceTimeout` is `20000` ("*The SCM's timeout value in milliseconds resides in the HKLM\SYSTEM\CurrentControlSet\Control\WaitToKillServiceTimeout registry value, and it defaults to 20 seconds.*"), while the value exists by default on W11 with the data of `5000`, when looking at the win32kbase driver it also shows a default of `5000`.

```c
"HKLM\\SYSTEM\\CurrentControlSet\\Control";
    "WaitToKillServiceTimeout" = 5000; // REG_SZ (ms), SCM timeout used by CSRSS while the SCM notifies services and waits for service cleanup

"HKCU\\Control Panel\\Desktop";
    "WaitToKillTimeout" = 5000; // REG_SZ (ms), time CSRSS waits for a console control handler/process to exit before showing the hung program screen
    "HungAppTimeout" = 5000; // REG_SZ (ms), time CSRSS waits for a GUI thread/process to exit after shutdown messages before seeing it as hung
    "AutoEndTasks" = 0; // REG_SZ,  1 disables the 'Hung program' screen
```

```c
// xxxUpdatePerUserSystemParameters (win32kfull, 23H2)

v239 = gdwHungAppTimeout;
v243 = &gdwWaitToKillTimeout;
v232 = 4;
v236 = 4;
v240 = 4;
v247 = &v82;
v229 = 200LL;
v230 = 0;
v233 = 618LL;
v234 = 0;
v237 = 621LL; // HungAppTimeout
v238 = 5000; // default
v241 = 622LL; // WaitToKillTimeout
v242 = 5000; // default
```

## [Windows Internals](https://github.com/nohuto/Windows-Books/releases/download/7th-Edition/Windows-Internals-E7-P2.pdf)

![](https://github.com/nohuto/win-config/blob/main/system/images/shutdown1.png?raw=true)
![](https://github.com/nohuto/win-config/blob/main/system/images/shutdown2.png?raw=true)
![](https://github.com/nohuto/win-config/blob/main/system/images/shutdown3.png?raw=true)

