{ pkgs, inputs, ... }:
let
  secrets = inputs.secrets.secrets;
  rclone = "${pkgs.rclone}/bin/rclone";
in
{
  systemd.services.rclone-b2-sync = {
    description = "rclone encrypted sync to Backblaze B2";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    script = ''
      mkdir -p /run/rclone
      PASS=$(${rclone} obscure "${secrets.RCLONE_CRYPT_PASSWORD}")
      SALT=$(${rclone} obscure "${secrets.RCLONE_CRYPT_SALT}")

      cat > /run/rclone/rclone-b2.conf <<RCLONEEOF
      [b2]
      type = b2
      account = ${secrets.B2_ACCOUNT_ID}
      key = ${secrets.B2_ACCOUNT_KEY}

      [b2-crypt]
      type = crypt
      remote = b2:msi-backup-5d841ca7-4eac-455d-9f12-8ab57a33eb36
      filename_encryption = standard
      directory_name_encryption = true
      password = $PASS
      password2 = $SALT
      RCLONEEOF

      chmod 600 /run/rclone/rclone-b2.conf

      ${rclone} sync /home b2-crypt:home \
        --config /run/rclone/rclone-b2.conf --transfers 4 --log-level INFO
    '';

    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "36000";
    };
    restartIfChanged = false;
    stopIfChanged = false;
  };

  systemd.timers.rclone-b2-sync = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "weekly";
      Persistent = true;
    };
  };
}
