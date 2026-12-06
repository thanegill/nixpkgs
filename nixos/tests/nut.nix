{ pkgs, ... }:
let
  passwordFile = toString (pkgs.writeText "upsmon-password" "test-password");
in
{
  name = "nut";

  nodes.machine = {
    power.ups = {
      enable = true;
      mode = "netserver";
      ups.dummy = {
        driver = "dummy-ups";
        port = "dummy.dev";
      };
      users.upsmon = {
        inherit passwordFile;
        upsmon = "primary";
      };
      upsmon.monitor.dummy = {
        system = "dummy@localhost";
        user = "upsmon";
        inherit passwordFile;
        type = "primary";
      };
    };

    environment.etc."nut/dummy.dev".text = ''
      ups.status: OL
      battery.charge: 87
    '';
  };

  testScript = ''
    machine.wait_for_unit("upsdrv.service")
    machine.wait_for_unit("upsd.service")
    machine.wait_for_unit("upsmon.service")

    with subtest("upsd serves the dummy UPS"):
        machine.wait_until_succeeds("upsc dummy@localhost battery.charge | grep -Fx 87")

    with subtest("upsmon logs in to upsd"):
        machine.wait_until_succeeds("upsc -c dummy@localhost | grep -Ex '127\\.0\\.0\\.1|::1'")

    with subtest("systemd tracks the unprivileged upsmon process that holds the login"):
        main_pid = machine.succeed("systemctl show --property=MainPID --value upsmon.service").strip()
        pid_file_pid = machine.succeed("cat /run/upsmon.pid").strip()
        assert main_pid == pid_file_pid, f"MainPID {main_pid} is not {pid_file_pid} from /run/upsmon.pid"
        user = machine.succeed(f"ps -o user= -p {main_pid}").strip()
        assert user == "nutmon", f"MainPID {main_pid} runs as {user}, not nutmon"
  '';
}
