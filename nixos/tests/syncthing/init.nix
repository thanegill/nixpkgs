{ lib, ... }:
let

  testId = "7CFNTQM-IMTJBHJ-3UWRDIU-ZGQJFR6-VCXZ3NB-XUH3KZO-N52ITXR-LAIYUAU";

in
{
  name = "syncthing-init";
  meta.maintainers = with lib.maintainers; [
    lassulus
    me-and
  ];

  containers.machine = {
    services.syncthing = {
      enable = true;
      settings.devices.testDevice = {
        id = testId;
      };
      settings.folders.testFolder = {
        path = "/tmp/test";
        devices = [ "testDevice" ];
      };
      settings.gui.user = "guiUser";
    };
  };

  containers.rejected = {
    services.syncthing = {
      enable = true;
      settings.options.reconnectionIntervalS = "not-a-number";
    };
  };

  testScript = ''
    machine.wait_for_unit("syncthing-init.service")
    config = machine.succeed("cat /var/lib/syncthing/.config/syncthing/config.xml")

    assert "testFolder" in config
    assert "${testId}" in config
    assert "guiUser" in config

    with subtest("syncthing-init fails when the API rejects a setting"):
        rejected.wait_until_succeeds("systemctl is-failed syncthing-init.service", timeout=120)
        rejected.succeed(
            "journalctl -b -u syncthing-init.service --no-pager"
            + " | grep -F 'cannot unmarshal string'"
        )
  '';
}
