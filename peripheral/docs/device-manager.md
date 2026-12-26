# Device Manager

The `Clean Up` button removes non present devices via [`CM_Uninstall_DevNode`](https://learn.microsoft.com/en-us/windows/win32/api/cfgmgr32/nf-cfgmgr32-cm_uninstall_devnode), skipping devices with `ConfigFlags` bit 0 set (disabled).

## WAN Miniports

Currently works for present devices via `CM_Disable_DevNode` with `CM_DISABLE_PERSIST` to disable them and `CM_Enable_DevNode` to enable them.

If a miniport is non present (e.g. after a restart), WinConfig sets or clears `CONFIGFLAG_DISABLED` (`ConfigFlags` bit 0) directly under `HKLM\SYSTEM\CurrentControlSet\Enum\<instance ID>`.