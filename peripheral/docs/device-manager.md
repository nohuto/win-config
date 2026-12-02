# Device Manager

The `Clean Up` botton removes non present devices (`-PresentOnly:$false`/`Status -eq 'Unknown'`) via `/remove-device` ([`pnputil`](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax)).

## WAN Miniports

Currently work via `pnputil /disable-device`, which sets `CONFIGFLAG_DISABLED` (`ConfigFlags` bit 0) in `HKLM\SYSTEM\CurrentControlSet\Enum\SWD\MSRRAS\MS_*`. 

Miniports only exist while `RasMan` runs, means after a restart they are non present and `RasMan` can't start with reason "The Remote Access Connection Manager service depends on the Secure Socket Tunneling Protocol Service service which failed to start", which would cause `pnputil /enable-device` to fail (as it can't see a non present device), so its required to clear bit 0. 